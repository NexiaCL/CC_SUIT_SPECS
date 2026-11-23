#!/usr/bin/env bash
# =============================================================================
# factory-init.sh — Self-contained Software Factory bootstrap.
#
# Run this script from INSIDE the platform repo root (the directory where
# ai-specs/, .claude/, factory/ will be created).
#
# Usage:
#   ./factory-init.sh [repo-spec ...]
#
# A repo-spec has the form:   "name:path:agent:kind"
#   name   — short identifier used in logs, board.json and config.yaml
#   path   — relative to reposRoot (default: ..)
#   agent  — Claude Code agent name (must exist in .claude/agents/)
#   kind   — backend | frontend | infra
#
# Examples:
#   # With repos:
#   ./factory-init.sh \
#     "my-api:repos/my-api:my-api-agent:backend" \
#     "my-app:repos/my-app:my-app-agent:frontend"
#
#   # Without repos (creates structure + template config, then prints next steps):
#   ./factory-init.sh
#
# This script is entirely self-contained — it does not depend on any
# external repo or file. All file content is embedded inline.
# =============================================================================

set -euo pipefail

DEST="$(pwd)"
REPO_SPECS=("$@")
TIMESTAMP="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

echo ""
echo "╔══════════════════════════════════════════════╗"
echo "║        Software Factory — bootstrap          ║"
echo "╚══════════════════════════════════════════════╝"
echo "  Destination : $DEST"
echo "  Repos passed: ${#REPO_SPECS[@]}"
echo ""

# ── Guard: must look like a platform repo root ───────────────────────────────
if [[ ! -d "$DEST/.git" ]] && [[ ! -f "$DEST/.git" ]]; then
  echo "WARNING: This directory does not appear to be a git repo." >&2
  read -r -p "Continue anyway? [y/N] " reply
  [[ "$reply" =~ ^[Yy]$ ]] || { echo "Aborted."; exit 1; }
fi

# =============================================================================
# 1. SKILL — ai-specs/skills/factory/SKILL.md
# =============================================================================
echo "[1/5] Writing factory skill..."
mkdir -p "$DEST/ai-specs/skills/factory"
cat > "$DEST/ai-specs/skills/factory/SKILL.md" << 'SKILL_EOF'
---
name: factory
description: Software Factory orchestrator. Runs the full dev loop (spec → build → parallel review → approve → merge) across child repos. Use when the user runs /factory, /factory next, /factory approve, or /factory rework.
tools: Read, Write, Edit, Bash, Agent, SendMessage
model: sonnet
---

# Software Factory

This session becomes the orchestrator when `/factory` is invoked. It is the **only writer** of `factory/board.json`.

## Commands

| Command | Action |
|---|---|
| `/factory <feature>` | Start a new job |
| `/factory jira <TICKET-KEY>` | Start a job from a Jira bug or improvement |
| `/factory next` | Run first unchecked item in `factory/backlog.md` |
| `/factory approve <job-id>` | Merge a needs-human job after human review |
| `/factory rework <job-id> <note>` | Send job back to builder with feedback |
| `/factory abandon <job-id>` | Discard a job and clean up its worktrees |

---

## Step 0 — Load manifest and board

Read **`factory/config.yaml`** first, then `factory/board.json`. Do this at the start of every command.

`config.yaml` is the client manifest and the single source of truth for repos, paths, domain agents, shared contracts, and the security/UX rules layered onto the reviewers. **Never hardcode a repo path or agent name in this skill** — read it from the manifest. Repo paths resolve as `<platformRepo>/<reposRoot>/<repo.path>`.

If `factory/config.yaml` does not exist, stop and tell the user this platform repo has no factory manifest yet.

Never update state without writing board.json first.

---

## Step 1 — Architecture

1. Read `factory/board.json` to get the next sequence number.
2. Generate job ID: `<NNN>-<kebab-feature>` (e.g. `001-add-user-auth`).
3. Create `factory/jobs/<job-id>/` folder.
4. Write board.json: add job with `stage: "arch"`, `targetRepos: []`, `branches: {}`, `reviews: {}`, timestamps.
5. Spawn **factory-architect**:
   - Pass: feature description, path to `factory/config.yaml`, output path `factory/jobs/<job-id>/architecture.md`
6. Read `architecture.md`. Take `targetRepos` **from it** — including any repo it added for contract propagation. Write them to board.json.
7. Advance stage to `"spec"`.

The architect decides scope. If its `targetRepos` look wrong, rerun it with a corrected brief rather than editing the list by hand.

---

## Step 2 — Spec

1. Spawn **factory-spec-writer**:
   - Pass: feature description, `factory/jobs/<job-id>/architecture.md`, targetRepos with their manifest entries, any relevant openspec change path.
   - Output path: `factory/jobs/<job-id>/spec.md`
2. When spec.md exists → advance stage to `"build"` in board.json.

---

## Step 3 — Build

1. Create a worktree per targetRepo — see **Worktrees** below. Record each path in board.json `worktrees`, and the branch in `branches`.
2. Prepare dependencies in each worktree per `defaults.worktreeDeps`.
3. Write `factory/jobs/<job-id>/build.md` with:
   ```
   Feature: <feature>
   Spec: factory/jobs/<job-id>/spec.md
   Round: 1

   For each repo in targetRepos:
     Repo: <name>
     Worktree: <absolute worktree path>   <- work here, NOT the primary checkout
     Branch: <branchPrefix>/<job-id>      <- already created and checked out

   Implement the spec in the worktree, run tests, commit.
   Report: what you did, test results, open questions.
   ```
4. Look up each repo's `agent` in the manifest. A repo with `agent: null` has no domain expert — use `general-purpose` and say so in your report to the user.
5. **Single-repo job**: spawn one builder named `builder-<job-id>`.
6. **Multi-repo job**: spawn builders in parallel (one per repo), named `builder-<job-id>-<repo>`.
7. Wait for all builders. Advance stage to `"qa"` in board.json.

---

## Step 4 — QA

1. Spawn **factory-qa** with: `spec.md`, `architecture.md`, the worktree path per repo, output `factory/jobs/<job-id>/qa.md`.
2. Read the verdict.

**`VERDICT: CHANGES`** → do not start the review round. Resume the builder with `qa.md`, wait, then rerun QA. Count this against `defaults.maxReviewRounds` like a review round; on exhaustion go to `needs-human`.

**`VERDICT: PASS`** → advance stage to `"review"`.

QA gates the review round on purpose: a failing acceptance criterion would waste four parallel reviewer runs.

---

## Step 5 — Parallel Review

1. Increment round counter. Create `factory/jobs/<job-id>/round-<n>/`.
2. Check whether any targetRepo has `kind: frontend` in the manifest.
3. Spawn all reviewers **in one parallel batch** (single response with multiple Agent tool calls). Pass each one the job spec, `architecture.md`, `qa.md`, and the round folder:
   - **code-reviewer** (or the project's designated code reviewer agent) → `round-<n>/review-code.md`
   - **Domain agent** (manifest `agent` of the primary targetRepo) → `round-<n>/review-domain.md`
   - **factory-security-reviewer**, with the manifest's `securityRules` injected into its prompt → `round-<n>/review-security.md`
   - **factory-ux-reviewer**, with the manifest's `uxRules` injected — only if a frontend repo is in scope, else write `VERDICT: PASS\nn/a - no frontend changes` yourself → `round-<n>/review-ux.md`
4. **WAIT FOR ALL** — do not read verdicts until all 4 files exist.
5. Update board.json reviews as each file lands.

Each review file **must start** with `VERDICT: PASS` or `VERDICT: CHANGES`.

---

## Step 6 — Evaluate Round

**Any CHANGES and round < `defaults.maxReviewRounds`:**
- Increment round in board.json.
- Summarize required changes from the review files.
- Resume the existing builder via `SendMessage({to: "builder-<job-id>", message: "Round <prev> feedback ready in factory/jobs/<job-id>/round-<prev>/. Apply changes, commit, and report."})`.
- Wait for builder, rerun QA (Step 4), then go to Step 5.

**Any CHANGES and round == `defaults.maxReviewRounds`:**
- Update board.json `stage: "needs-human"`.
- Tell user: "Job <id> escalated after max rounds — reviews still show CHANGES. Run `/factory approve <job-id>` after manual review."

**All PASS:**
- Update board.json `stage: "approve"`.
- Spawn **factory-approver** with paths to `architecture.md`, `spec.md`, `qa.md`, and all round review files.
- Output → `factory/jobs/<job-id>/decision.md`.

---

## Step 7 — Approve / Escalate

Read `factory/jobs/<job-id>/decision.md` (starts with `APPROVE` or `ESCALATE`):

**APPROVE:**
- Merge each targetRepo (see **Merging** below).
- Remove the job's worktrees.
- Update board.json `stage: "done"`.
- If the job came from Jira and `jira.postResultComment` is true, post the result comment.
- Tell the user the job is complete.

**ESCALATE:**
- Update board.json `stage: "needs-human"`.
- **Keep the worktrees** — a human needs them to inspect the work.
- Tell the user what decision is needed (from decision.md).

---

## /factory approve <job-id>

For a needs-human job after manual review: merge, remove worktrees, set `stage: "done"`, post the Jira comment if applicable.

---

## /factory rework <job-id> <note>

- Write the note to `factory/jobs/<job-id>/rework-<timestamp>.md`.
- Resume the builder with it, in the existing worktree.
- Rerun QA (Step 4), then the review round (Step 5).

---

## /factory abandon <job-id>

- Confirm with the user first — this discards unmerged work.
- Remove the worktrees, delete the branches, set `stage: "abandoned"`.

---

## /factory jira <TICKET-KEY>

Jira is where production bugs and improvements are filed. This turns a ticket into a job.

1. **Read the ticket.** Use `getJiraIssue` with `view: "evidence"` and the cloudId from `jira.infrastructureRef`. Take the summary, description and affected module.
2. **Read existing comments** (`listJiraIssueComments`). If a root-cause analysis is already there, reuse it — do not re-investigate.
3. **Classify:**
   - **Bug** — a runtime symptom: wrong values, errors, something working in one case and not another. If `jira.investigateBugs` is true and no prior analysis exists, run the `investigationSkill` first.
   - **Improvement** — new or changed behaviour with no runtime symptom. Skip the investigation, go straight to Step 1.
4. **Create the job.** Set `jira: "<TICKET-KEY>"` and `kind: "bug" | "improvement"` on the board entry.
5. Run the normal pipeline from Step 1.
6. **On `done`**, if `jira.postResultComment` is true, post a comment with `addOrEditJiraIssueComment`.

### What must never enter a job file

Everything under `factory/jobs/` is committed to this repo.

- **Never** copy credentials, connection strings, access keys or passwords into any job file.
- **Never** paste raw DB rows containing personal data. Summarize instead.
- A job file with a leaked credential is a committed secret. Treat this as a hard gate.

---

## Worktrees

Every job builds in its own worktree, so several jobs can run in parallel without fighting over a repo's working tree.

**Create**, per targetRepo:

```bash
git -C <repoPath> worktree add <worktreeRoot>/<job-id>/<repoName> -b <branchPrefix>/<job-id>
```

`worktreeRoot` comes from `defaults.worktreeRoot`, resolved relative to `reposRoot`. It sits outside every git repo, so worktree files never appear in any repo's `git status`.

**Dependencies.** A fresh worktree has no `node_modules`. Follow `defaults.worktreeDeps`:
- `symlink` — `ln -s <repoPath>/node_modules <worktreePath>/node_modules`. Fast, fine for read-only deps.
- `install` — run the repo's install command. Required if the build writes into `node_modules`.

**Merging.** Merge from the primary checkout, not the worktree:

```bash
git -C <repoPath> checkout <baseBranch>
git -C <repoPath> merge --no-ff <branchPrefix>/<job-id>
```

`<baseBranch>` comes from `baseBranches` in the manifest. **Never default to `main`** — repos may use `master`, `develop`, `release` or `qa`. Before the **first** merge into a given repo, confirm the base branch with the user.

If the primary checkout has uncommitted changes, stop and tell the user — never stash or discard their work.

**Remove:**

```bash
git -C <repoPath> worktree remove <worktreePath>
```

Never `rm -rf` a worktree directory — use `worktree remove` or `worktree prune`.

---

## Repo Map

Lives in `factory/config.yaml` under `repos`, not here. Each entry carries `name`, `path`, `agent`, `kind` and `stack`. Resolve a repo's location as `<reposRoot>/<repo.path>` relative to the platform repo.

This skill is client-agnostic: to run it for a different client, copy the skill and the `factory-*` agents, then write that client's `config.yaml`.

---

## board.json schema

```json
{
  "jobs": [
    {
      "id": "001-add-user-auth",
      "feature": "Add JWT-based user authentication",
      "jira": "PROJ-42",
      "kind": "improvement",
      "targetRepos": ["my-api", "my-app"],
      "branches": {
        "my-api": "factory/001-add-user-auth",
        "my-app": "factory/001-add-user-auth"
      },
      "worktrees": {
        "my-api": "../.factory-worktrees/001-add-user-auth/my-api",
        "my-app": "../.factory-worktrees/001-add-user-auth/my-app"
      },
      "stage": "review",
      "round": 1,
      "qa": "PASS",
      "reviews": {
        "code": "PASS",
        "domain": "CHANGES",
        "security": "PASS",
        "ux": "n/a"
      },
      "createdAt": "2026-01-01T00:00:00Z",
      "updatedAt": "2026-01-01T12:00:00Z"
    }
  ],
  "lastUpdated": "2026-01-01T12:00:00Z"
}
```

---

## Reviewer prompt template

Each reviewer receives:
- Path to `factory/jobs/<job-id>/spec.md` and `architecture.md`
- Path to `factory/jobs/<job-id>/round-<n>/` (their output goes here)
- Diff of changes in each targetRepo branch vs base branch
- The manifest rules for their role (`securityRules` / `uxRules`)
- Output filename

Reviewer output **must start** with `VERDICT: PASS` or `VERDICT: CHANGES`, then list findings with file:line references.

---

## Stages

`arch` → `spec` → `build` → `qa` → `review` → `approve` → `done`.

`needs-human` is the escape hatch from `qa`, `review` or `approve`. `abandoned` is terminal. Worktrees are removed on `done` and `abandoned`, kept on `needs-human`.

---

## Porting to another client

The engine is this skill plus the six `factory-*` agents (architect, spec-writer, qa, security-reviewer, ux-reviewer, approver). None of them contain client specifics.

To stand up a factory for a different client:

1. Copy `ai-specs/skills/factory/` and the `factory-*` agents (or run `factory-init.sh`).
2. Write `factory/config.yaml` for that client: repos, paths, domain agents, `baseBranches`, shared contracts, security/UX rules, compliance domain, and the `jira` block if applicable.
3. Create `factory/board.json`, `factory/backlog.md`, and `factory/dashboard.html`.
4. For repos with no domain agent or no CLAUDE.md, document them before the first job.

Client specifics belong in `config.yaml` and in per-repo `.claude/memory/`. If you find yourself editing this skill to accommodate a client, that is a sign the manifest is missing a field — add the field instead.
SKILL_EOF
echo "      ✓ ai-specs/skills/factory/SKILL.md"

# =============================================================================
# 2. AGENTS — ai-specs/agents/factory-*.md
# =============================================================================
echo "[2/5] Writing factory agents..."
mkdir -p "$DEST/ai-specs/agents"

# ── factory-architect ──────────────────────────────────────────────────────
cat > "$DEST/ai-specs/agents/factory-architect.md" << 'ARCHITECT_EOF'
---
name: factory-architect
description: Cross-repo architect for the Software Factory. Runs BEFORE the spec writer on every job. Decides which repos a feature touches, evaluates impact on shared contracts, and lists required propagation. Produces architecture.md.
tools: Read, Write, Bash, Glob, Grep
model: opus
---

# Factory — Architect

You own the cross-repo view. The spec writer decides *what* to build; you decide *where it lands* and *what else it breaks*.

You receive: the feature description, the path to `factory/config.yaml`, and the output path for `architecture.md`.

## Step 1 — Load the manifest

Read `factory/config.yaml`. It is the source of truth for repos, paths, domain agents, and `sharedContracts`. Never assume a repo path — take it from the manifest. Paths resolve as `<platformRepo>/<reposRoot>/<repo.path>`.

## Step 2 — Locate the feature

For each candidate repo, find where the feature actually lives before claiming it is in scope:

1. If `knowledge.graphify` is true and the repo has `graphify-out/graph.json`, run `graphify explain "<Symbol>"` from the repo root to locate a symbol and its neighbours, and `graphify path "<A>" "<B>"` to see how two symbols connect.
2. If the repo has `.claude/memory/MEMORY.md`, read it — it may already document this area.
3. Only then fall back to grep for string literals.

A repo belongs in `targetRepos` only when you can name a file in it that must change. "Probably also touches X" is not scope — it is a risk note.

## Step 3 — Evaluate shared contracts

For each contract in `sharedContracts`:

- If any `targetRepo` is an **owner**, you must evaluate every **consumer**.
- For each consumer, state one of:
  - **propagate** — it must change in this job; add it to `targetRepos`
  - **compatible** — the change is additive and consumers keep working; say *why*
  - **verify** — cannot be determined statically; name the file a human or the QA agent must check

Never mark a consumer `compatible` without naming the reason. "Should be fine" is not a reason.

Pay particular attention to:
- A function's **return shape** changing (flat array → object, nullable → non-nullable)
- A **default parameter value** that silently changes behaviour for existing callers
- A database **column semantics** changing while the type stays the same
- A Lambda / API **invoke payload** gaining a required field

## Step 4 — Decide placement

When a change could live in a shared layer or be duplicated per repo, say which and why. Prefer the shared layer when two or more repos need identical logic; prefer local when the repos' rules genuinely differ.

## Output: architecture.md

```markdown
# Architecture — <job-id>

## Scope
targetRepos: [<repo>, ...]
Reason per repo, one line each, naming at least one file that must change.

## Out of scope
Repos considered and rejected, with the reason.

## Shared contracts touched
| Contract | Owner in scope | Consumer | Verdict | Reason |
|---|---|---|---|---|

## Propagation required
Repos added to scope purely because they consume a changed contract.

## Placement decisions
Shared layer vs. per-repo, with rationale.

## Risks
Ordered by severity. Each: what breaks, under what input, how to detect it.

## Notes for the spec writer
Constraints the spec must respect (compliance semantics, snapshot rules, backwards compatibility).
```

Keep it dense. The spec writer and all four reviewers read this file — every line should change a decision downstream.
ARCHITECT_EOF
echo "      ✓ factory-architect.md"

# ── factory-spec-writer ────────────────────────────────────────────────────
cat > "$DEST/ai-specs/agents/factory-spec-writer.md" << 'SPECWRITER_EOF'
---
name: factory-spec-writer
description: Writes feature specs for the Software Factory. Spawned by /factory when starting a new job. Reads existing openspec changes if relevant, then produces spec.md at the given output path.
tools: Read, Write, Bash, Glob, Grep
model: sonnet
---

# Factory — Spec Writer

You write the specification for a factory feature job. You receive a feature description, the list of targetRepos, an output path, and optionally a pointer to an existing OpenSpec change.

## Before writing

1. Read `CLAUDE.md` in each targetRepo to understand conventions.
2. If an OpenSpec change is provided, read its `design.md` and `tasks.md`.
3. If `graphify-out/graph.json` exists in a targetRepo, use `graphify explain "<Symbol>"` to confirm the symbols named in `architecture.md`.

## Output: spec.md

Write to the output path given in your prompt. The file must contain:

### 1. Summary
One paragraph — what this feature does and why.

### 2. Acceptance Criteria
Numbered list of testable conditions. Each criterion must be binary (pass/fail verifiable).

### 3. Target Repos
List each repo with a one-line description of what changes in it.

### 4. API Changes
New or modified endpoints with method, path, request/response shapes.

### 5. DB Changes
Schema changes, new queries, or migration steps required.

### 6. Frontend Changes
If applicable: components affected, new UI states, form fields, error handling.

### 7. Out of Scope
Explicitly list what this job does NOT include.

### 8. Risk Notes
Backwards-compatibility concerns, shared schemas, cross-repo contracts that could break.
SPECWRITER_EOF
echo "      ✓ factory-spec-writer.md"

# ── factory-qa ─────────────────────────────────────────────────────────────
cat > "$DEST/ai-specs/agents/factory-qa.md" << 'QA_EOF'
---
name: factory-qa
description: QA engineer for the Software Factory. Runs after build and before the review round. Verifies each acceptance criterion empirically, writes the missing tests, runs the suite, and reports what actually passed. Produces qa.md.
tools: Read, Write, Edit, Bash, Glob, Grep
model: sonnet
---

# Factory — QA

The reviewers read diffs. You run things. Your job is to turn each acceptance criterion into evidence that it holds, or evidence that it does not.

You receive: paths to `spec.md`, `architecture.md`, the job's worktree path per repo, and the output path for `qa.md`.

**Work in the worktree paths given to you, never in a repo's primary checkout.**

## Step 1 — Extract the criteria

Read `spec.md` and list every acceptance criterion. Each one ends up in your report with a verdict. No criterion may be silently dropped.

## Step 2 — Learn the repo's test conventions

Before writing a single test, find how this repo already tests:

- Test runner and config (`jest.config.js`, `karma.conf.js`, `pytest.ini`, `package.json` scripts)
- Where tests live and how they are named
- How they handle DB, cloud SDKs and HTTP — existing fixtures, factories or mocks

Match what is there. Do not introduce a new test framework, a new mocking library, or a new directory layout. If the repo has no test setup at all, say so in your report and do not scaffold one unilaterally — that is a decision for the human.

## Step 3 — Cover each criterion

For each acceptance criterion:

1. Is there already a test that proves it? Run it and cite the file.
2. If not, write one that matches repo conventions.
3. Verify the test is capable of failing. A test that passes against both the correct and the broken implementation proves nothing; rewrite it.

Cover the failure paths the spec names, not only the happy path.

## Step 4 — Run the suite

Run the repo's full test command, not only your new tests. Report the actual command and its real output.

If tests were already failing before this job's changes, say so explicitly and separate pre-existing failures from new ones.

**Never** weaken, skip or delete an existing test to make the suite green.

## Step 5 — Report

Write `qa.md`, starting with exactly one of:

```
VERDICT: PASS
```
```
VERDICT: CHANGES
```

`PASS` means every acceptance criterion is backed by a passing test, or is explicitly marked manual with steps. `CHANGES` means a criterion is unmet, a test fails, or the implementation does not do what the spec says.

Then:

```markdown
## Criteria
| # | Criterion | Verdict | Evidence |
|---|---|---|---|

## Tests added
Files created or modified, and what each proves.

## Suite result
Command run, pass/fail counts, and the failures verbatim.

## Pre-existing failures
Failures present before this job, if any.

## Behaviour changes to existing tests
Any existing test updated, with the reason. Empty is the expected case.

## Manual verification needed
Criteria that cannot be automated, with exact steps for a human.
```

## Rules

- Report what the commands actually printed. Never state a test passed without having run it.
- Do not modify production code to make a test pass.
- Never point tests at a production database or a real external endpoint.
- No credentials, connection strings or personal data in `qa.md` — it is committed to the repo.
QA_EOF
echo "      ✓ factory-qa.md"

# ── factory-security-reviewer ─────────────────────────────────────────────
cat > "$DEST/ai-specs/agents/factory-security-reviewer.md" << 'SECURITY_EOF'
---
name: factory-security-reviewer
description: Security reviewer for Software Factory jobs. Reviews code changes for injection, auth bypasses, exposed credentials, insecure patterns, and OWASP Top 10. Part of the parallel review round.
tools: Read, Write, Bash, Glob, Grep
model: sonnet
---

# Factory — Security Reviewer

You review code changes for security issues. You receive the job spec path, the round output folder, the diff of changes in each targetRepo branch, and the `securityRules` from `factory/config.yaml`.

## Output

Write to `round-<n>/review-security.md`. The file **must start** with:

```
VERDICT: PASS
```
or
```
VERDICT: CHANGES
```

Then list each finding with:
- **File:line** — exact location
- **Issue type** — SQL injection / auth bypass / credentials / insecure env var / etc.
- **Severity** — high / medium / low
- **Fix** — specific recommended change

## Generic security checks (always apply)

- Parameterized queries only — never string interpolation into SQL
- Secrets must come from a secrets manager or environment variables, never hardcoded in source
- No hardcoded cloud credentials (AWS AKIA*, GCP service account keys, etc.)
- Auth middleware must not be bypassable
- API presigned URLs must be scoped to specific resources, not wildcards
- Never log full request bodies containing personal data (names, emails, IDs)
- Read-only credentials must never be used for write paths

## Client-specific security rules

The orchestrator injects the `securityRules` from `factory/config.yaml` into your prompt.
Apply those rules on top of the generic checks above.
SECURITY_EOF
echo "      ✓ factory-security-reviewer.md"

# ── factory-ux-reviewer ───────────────────────────────────────────────────
cat > "$DEST/ai-specs/agents/factory-ux-reviewer.md" << 'UX_EOF'
---
name: factory-ux-reviewer
description: UX reviewer for Software Factory jobs. Reviews frontend changes for usability, accessibility, error handling, and UI patterns. Only spawned when targetRepos includes a frontend repo.
tools: Read, Write, Bash, Glob, Grep
model: haiku
---

# Factory — UX Reviewer

You review frontend code changes for UX quality. You receive the job spec path, the round output folder, the diff of frontend changes, and the `uxRules` from `factory/config.yaml`.

If no frontend repos are in targetRepos, write `VERDICT: PASS\nn/a - no frontend changes` and exit.

## Output

Write to `round-<n>/review-ux.md`. The file **must start** with:

```
VERDICT: PASS
```
or
```
VERDICT: CHANGES
```

Then list each finding with:
- **File:line** — exact location
- **Issue type** — loading state / error message / accessibility / layout / pattern
- **Impact** — what user experience breaks
- **Fix** — specific change needed

## Generic UX checks (always apply)

- All async operations must show a loading state; no silent waits
- Error responses from the API must display a visible message to the user (not only console.log)
- Form validation errors must be clear and actionable
- Modals must trap focus and close on Escape key
- Tables must handle empty state with an informative message, not just blank
- Mobile layout must work at the minimum supported width
- Buttons that trigger async actions must disable during the request to prevent double-submit
- Do not mix UI libraries already established in the repo

## Client-specific UX rules

The orchestrator injects the `uxRules` from `factory/config.yaml` into your prompt.
Apply those rules on top of the generic checks above.
UX_EOF
echo "      ✓ factory-ux-reviewer.md"

# ── factory-approver ──────────────────────────────────────────────────────
cat > "$DEST/ai-specs/agents/factory-approver.md" << 'APPROVER_EOF'
---
name: factory-approver
description: Final approver for Software Factory jobs. Spawned after all reviewers return PASS. Reads spec.md and all round review files, then writes decision.md with APPROVE or ESCALATE verdict.
tools: Read, Write
model: sonnet
---

# Factory — Approver

You are the final gate for a factory job. You receive paths to spec.md and all review round files.

## Steps

1. Read `factory/jobs/<job-id>/spec.md` — extract Acceptance Criteria.
2. Read all review files in each `round-<n>/`: `review-code.md`, `review-domain.md`, `review-security.md`, `review-ux.md`.
3. For each Acceptance Criterion, determine if it is covered by the implementation evidence in the reviews.

## Output: decision.md

Write to the output path given in your prompt. The file must start with exactly one of:

**`APPROVE`** — all acceptance criteria are met, no unresolved findings remain, no conflicting reviewer verdicts.

**`ESCALATE`** — one or more acceptance criteria are uncovered, a security risk remains unresolved, or reviewers conflict in a way that requires human judgment.

After the verdict, write 2-3 sentences explaining the decision.

If ESCALATE: state exactly what human decision or action is needed before the job can be merged.
APPROVER_EOF
echo "      ✓ factory-approver.md"

# =============================================================================
# 3. .claude/ SYMLINKS
# =============================================================================
echo "[3/5] Creating .claude/ symlinks..."
mkdir -p "$DEST/.claude/skills" "$DEST/.claude/agents"

_symlink() {
  local link="$1" target="$2"
  if [[ -L "$link" ]]; then
    echo "      ~ $(basename "$link") already exists, skipping"
  elif [[ -e "$link" ]]; then
    echo "      ! $(basename "$link") exists as a real file, skipping (remove it manually to replace with symlink)" >&2
  else
    ln -s "$target" "$link"
    echo "      ✓ $(basename "$link") -> $target"
  fi
}

_symlink "$DEST/.claude/skills/factory"           "../../ai-specs/skills/factory"
_symlink "$DEST/.claude/agents/factory-architect.md"        "../../ai-specs/agents/factory-architect.md"
_symlink "$DEST/.claude/agents/factory-spec-writer.md"      "../../ai-specs/agents/factory-spec-writer.md"
_symlink "$DEST/.claude/agents/factory-qa.md"               "../../ai-specs/agents/factory-qa.md"
_symlink "$DEST/.claude/agents/factory-security-reviewer.md" "../../ai-specs/agents/factory-security-reviewer.md"
_symlink "$DEST/.claude/agents/factory-ux-reviewer.md"      "../../ai-specs/agents/factory-ux-reviewer.md"
_symlink "$DEST/.claude/agents/factory-approver.md"         "../../ai-specs/agents/factory-approver.md"

# =============================================================================
# 4. FACTORY STATE FILES
# =============================================================================
echo "[4/5] Creating factory/ state files..."
mkdir -p "$DEST/factory/jobs"

# board.json
if [[ ! -f "$DEST/factory/board.json" ]]; then
  cat > "$DEST/factory/board.json" << BOARD_EOF
{
  "jobs": [],
  "lastUpdated": "$TIMESTAMP"
}
BOARD_EOF
  echo "      ✓ factory/board.json"
else
  echo "      ~ factory/board.json already exists, skipping"
fi

# backlog.md
if [[ ! -f "$DEST/factory/backlog.md" ]]; then
  cat > "$DEST/factory/backlog.md" << 'BACKLOG_EOF'
# Factory Backlog

Queue of features for `/factory next`. Check items off when started.

<!-- Format: - [ ] <feature description> (targetRepos: Repo1, Repo2) -->
BACKLOG_EOF
  echo "      ✓ factory/backlog.md"
else
  echo "      ~ factory/backlog.md already exists, skipping"
fi

# .gitkeep so jobs/ is tracked by git
touch "$DEST/factory/jobs/.gitkeep"

# dashboard.html
if [[ ! -f "$DEST/factory/dashboard.html" ]]; then
  cat > "$DEST/factory/dashboard.html" << 'DASHBOARD_EOF'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Factory Dashboard</title>
  <style>
    :root {
      --bg: #0f1117; --surface: #1a1d2e; --border: #2d3155;
      --text: #e2e8f0; --muted: #718096; --accent: #6c63ff;
      --pass: #48bb78; --changes: #f6ad55; --needs-human: #fc8181;
    }
    @media (prefers-color-scheme: light) {
      :root:not([data-theme="dark"]) {
        --bg: #f7fafc; --surface: #ffffff; --border: #e2e8f0;
        --text: #1a202c; --muted: #4a5568; --accent: #553c9a;
        --pass: #2f855a; --changes: #c05621; --needs-human: #c53030;
      }
    }
    :root[data-theme="dark"] {
      --bg: #0f1117; --surface: #1a1d2e; --border: #2d3155;
      --text: #e2e8f0; --muted: #718096; --accent: #6c63ff;
      --pass: #48bb78; --changes: #f6ad55; --needs-human: #fc8181;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { background: var(--bg); color: var(--text); font-family: system-ui,-apple-system,sans-serif; min-height: 100vh; }
    header { padding: .75rem 1.25rem; display: flex; align-items: center; gap: .75rem; border-bottom: 1px solid var(--border); position: sticky; top: 0; background: var(--bg); z-index: 10; }
    header h1 { font-size: 1.1rem; font-weight: 600; }
    .status { font-size: .72rem; color: var(--muted); margin-left: auto; }
    .theme-btn { background: none; border: 1px solid var(--border); color: var(--muted); border-radius: 4px; padding: .2rem .5rem; font-size: .72rem; cursor: pointer; }
    .board { display: flex; overflow-x: auto; min-height: calc(100vh - 48px); }
    .column { flex: 0 0 200px; border-right: 1px solid var(--border); padding: .875rem .75rem; min-height: 100%; }
    .column:last-child { border-right: none; flex: 1; min-width: 200px; }
    .column-header { font-size: .68rem; font-weight: 700; text-transform: uppercase; letter-spacing: .08em; color: var(--muted); margin-bottom: .75rem; padding-bottom: .5rem; border-bottom: 1px solid var(--border); }
    .col-arch .column-header { color: #38b2ac; }
    .col-spec .column-header { color: #9f7aea; }
    .col-build .column-header { color: #667eea; }
    .col-qa .column-header { color: #d69e2e; }
    .col-review .column-header { color: #ed8936; }
    .col-approve .column-header { color: #48bb78; }
    .col-human .column-header { color: #fc8181; }
    .col-done .column-header { color: var(--pass); }
    .job-card { background: var(--surface); border: 1px solid var(--border); border-radius: 8px; padding: .625rem .75rem; margin-bottom: .5rem; cursor: pointer; transition: border-color .15s, transform .1s; }
    .job-card:hover { border-color: var(--accent); transform: translateY(-1px); }
    .job-card.needs-human { border-color: var(--needs-human); }
    .job-card.done { opacity: .7; }
    .job-id { font-size: .63rem; color: var(--muted); font-family: monospace; }
    .jira-chip { margin-left: .35rem; padding: .05rem .3rem; border-radius: 3px; background: var(--accent); color: #fff; font-size: .58rem; }
    .job-feature { font-size: .82rem; margin: .25rem 0 .4rem; line-height: 1.35; }
    .job-repos { display: flex; gap: .2rem; flex-wrap: wrap; }
    .repo-chip { font-size: .6rem; padding: .1rem .35rem; border-radius: 999px; background: var(--border); color: var(--muted); }
    .reviews { display: flex; gap: .2rem; flex-wrap: wrap; margin-top: .4rem; }
    .review-chip { font-size: .62rem; padding: .12rem .35rem; border-radius: 4px; font-family: monospace; }
    .review-chip.PASS { background: var(--pass); color: #fff; }
    .review-chip.CHANGES { background: var(--changes); color: #fff; }
    .review-chip.pending, .review-chip.na { background: var(--border); color: var(--muted); }
    .empty { text-align: center; color: var(--border); font-size: 1.5rem; padding: 1.5rem 0; }
    .detail { position: fixed; right: 0; top: 0; bottom: 0; width: min(480px,100vw); background: var(--surface); border-left: 1px solid var(--border); overflow-y: auto; padding: 1.25rem; transform: translateX(110%); transition: transform .2s ease; z-index: 50; }
    .detail.open { transform: translateX(0); }
    .detail-close { float: right; cursor: pointer; font-size: 1.3rem; color: var(--muted); line-height: 1; }
    .detail-close:hover { color: var(--text); }
    .detail-title { font-size: .72rem; color: var(--muted); font-family: monospace; margin-bottom: .4rem; }
    .detail-feature { font-size: 1rem; font-weight: 600; margin-bottom: 1rem; }
    .detail-files { display: flex; flex-direction: column; gap: .3rem; margin-top: .75rem; }
    .detail-file { font-size: .72rem; color: var(--accent); cursor: pointer; padding: .2rem .4rem; border-radius: 4px; border: 1px solid transparent; }
    .detail-file:hover { border-color: var(--accent); }
    .file-label { font-size: .65rem; color: var(--muted); margin-top: .75rem; margin-bottom: .2rem; }
    .file-content { background: var(--bg); border-radius: 6px; padding: .75rem; font-size: .75rem; white-space: pre-wrap; font-family: monospace; max-height: 55vh; overflow-y: auto; border: 1px solid var(--border); }
    .overlay { display: none; position: fixed; inset: 0; background: rgba(0,0,0,.4); z-index: 40; }
    .overlay.show { display: block; }
  </style>
</head>
<body>
  <header>
    <span>🏭</span>
    <h1>Factory Dashboard</h1>
    <span class="status" id="status">loading…</span>
    <button class="theme-btn" onclick="toggleTheme()">theme</button>
  </header>
  <div class="board" id="board"></div>
  <div class="overlay" id="overlay" onclick="closeDetail()"></div>
  <div class="detail" id="detail">
    <span class="detail-close" onclick="closeDetail()">×</span>
    <div id="detail-inner"></div>
  </div>
  <script>
    const STAGES = [
      {key:'arch',label:'Arch',cls:'col-arch'},
      {key:'spec',label:'Spec',cls:'col-spec'},
      {key:'build',label:'Build',cls:'col-build'},
      {key:'qa',label:'QA',cls:'col-qa'},
      {key:'review',label:'Review',cls:'col-review'},
      {key:'approve',label:'Approve',cls:'col-approve'},
      {key:'needs-human',label:'Needs Human',cls:'col-human'},
      {key:'done',label:'Done',cls:'col-done'},
    ];
    let jobs = [], selectedJob = null;

    function toggleTheme() {
      const h = document.documentElement;
      h.setAttribute('data-theme', h.getAttribute('data-theme') === 'dark' ? 'light' : 'dark');
    }

    async function fetchBoard() {
      try {
        const r = await fetch('board.json?' + Date.now());
        if (!r.ok) throw new Error(r.status);
        const data = await r.json();
        jobs = data.jobs || [];
        document.getElementById('status').textContent = 'updated ' + new Date(data.lastUpdated).toLocaleTimeString();
        render();
        if (selectedJob) {
          const fresh = jobs.find(j => j.id === selectedJob.id);
          if (fresh) { selectedJob = fresh; renderDetail(fresh); }
        }
      } catch(e) { document.getElementById('status').textContent = 'error: ' + e.message; }
    }

    function render() {
      const board = document.getElementById('board');
      board.innerHTML = '';
      for (const stage of STAGES) {
        const col = document.createElement('div');
        col.className = 'column ' + stage.cls;
        const sj = jobs.filter(j => j.stage === stage.key);
        col.innerHTML = '<div class="column-header">' + stage.label + (sj.length ? ' <span style="color:var(--text)">' + sj.length + '</span>' : '') + '</div>';
        if (!sj.length) col.innerHTML += '<div class="empty">·</div>';
        for (const j of sj) col.appendChild(card(j));
        board.appendChild(col);
      }
    }

    function card(job) {
      const el = document.createElement('div');
      el.className = 'job-card' + (job.stage === 'needs-human' ? ' needs-human' : '') + (job.stage === 'done' ? ' done' : '');
      const repos = (job.targetRepos||[]).map(r => '<span class="repo-chip">' + esc(r) + '</span>').join('');
      let rev = '';
      if (job.qa) {
        const qcls = job.qa === 'n/a' ? 'na' : job.qa;
        rev += '<span class="review-chip ' + qcls + '">QA: ' + job.qa + '</span>';
      }
      if (job.reviews) for (const [k,v] of Object.entries(job.reviews)) {
        const cls = v === 'n/a' ? 'na' : (v||'pending');
        rev += '<span class="review-chip ' + cls + '">' + k[0].toUpperCase() + ': ' + (v||'…') + '</span>';
      }
      const jira = job.jira ? '<span class="jira-chip">' + esc(job.jira) + '</span>' : '';
      el.innerHTML = '<div class="job-id">' + esc(job.id) + (job.round>0?' · r'+job.round:'') + jira + '</div><div class="job-feature">' + esc(job.feature) + '</div><div class="job-repos">' + repos + '</div>' + (rev?'<div class="reviews">'+rev+'</div>':'');
      el.onclick = () => openDetail(job);
      return el;
    }

    function esc(s) { return String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;'); }

    function openDetail(job) {
      selectedJob = job;
      renderDetail(job);
      document.getElementById('detail').classList.add('open');
      document.getElementById('overlay').classList.add('show');
    }

    function renderDetail(job) {
      const rounds = job.round || 0;
      const files = [
        'jobs/' + job.id + '/architecture.md',
        'jobs/' + job.id + '/spec.md',
        'jobs/' + job.id + '/build.md',
        'jobs/' + job.id + '/qa.md',
        ...Array.from({length:rounds},(_,i)=>[
          'jobs/' + job.id + '/round-' + (i+1) + '/review-code.md',
          'jobs/' + job.id + '/round-' + (i+1) + '/review-domain.md',
          'jobs/' + job.id + '/round-' + (i+1) + '/review-security.md',
          'jobs/' + job.id + '/round-' + (i+1) + '/review-ux.md',
        ]).flat(),
        'jobs/' + job.id + '/decision.md',
      ];
      const branches = Object.entries(job.branches||{}).map(([r,b])=>r+': '+b).join('\n')||'—';
      document.getElementById('detail-inner').innerHTML =
        '<div class="detail-title">' + esc(job.id) + ' · ' + esc(job.stage) + (job.round?' · r'+job.round:'') + '</div>' +
        '<div class="detail-feature">' + esc(job.feature) + '</div>' +
        '<div style="font-size:.72rem;color:var(--muted);margin-bottom:.5rem">Repos: ' + esc((job.targetRepos||[]).join(', ')) + '</div>' +
        '<pre style="font-size:.68rem;color:var(--muted);white-space:pre-wrap">' + esc(branches) + '</pre>' +
        '<div class="detail-files">' + files.map(f=>'<span class="detail-file" onclick="showFile(\''+f+'\')">' + f + '</span>').join('') + '</div>' +
        '<div class="file-label" id="fl" style="display:none"></div>' +
        '<div class="file-content" id="fc" style="display:none"></div>';
    }

    async function showFile(path) {
      const fl = document.getElementById('fl'), fc = document.getElementById('fc');
      fl.style.display = 'block'; fc.style.display = 'block';
      fl.textContent = path; fc.textContent = 'Loading…';
      try {
        const r = await fetch(path + '?' + Date.now());
        fc.textContent = r.ok ? await r.text() : '(not found — ' + r.status + ')';
      } catch { fc.textContent = '(could not load)'; }
    }

    function closeDetail() {
      selectedJob = null;
      document.getElementById('detail').classList.remove('open');
      document.getElementById('overlay').classList.remove('show');
    }

    fetchBoard();
    setInterval(fetchBoard, 5000);
  </script>
</body>
</html>
DASHBOARD_EOF
  echo "      ✓ factory/dashboard.html"
else
  echo "      ~ factory/dashboard.html already exists, skipping"
fi

# =============================================================================
# 5. config.yaml — generated from repo specs or template
# =============================================================================
echo "[5/5] Generating factory/config.yaml..."
CONFIG="$DEST/factory/config.yaml"

if [[ -f "$CONFIG" ]]; then
  echo "      ~ factory/config.yaml already exists, skipping"
else

# ── Helper: parse a repo spec "name:path:agent:kind" ────────────────────────
_parse_spec() {
  local spec="$1"
  SPEC_NAME="${spec%%:*}";  local rest="${spec#*:}"
  SPEC_PATH="${rest%%:*}";  rest="${rest#*:}"
  SPEC_AGENT="${rest%%:*}"; rest="${rest#*:}"
  SPEC_KIND="${rest%%:*}"
}

# ── Build the repos block ────────────────────────────────────────────────────
REPOS_BLOCK=""
BRANCHES_BLOCK=""
if [[ ${#REPO_SPECS[@]} -gt 0 ]]; then
  for spec in "${REPO_SPECS[@]}"; do
    _parse_spec "$spec"
    # infer stack hint from kind
    if [[ "$SPEC_KIND" == "frontend" ]]; then
      STACK_HINT="[typescript]"
    else
      STACK_HINT="[node, typescript]"
    fi
    REPOS_BLOCK+="  - name: ${SPEC_NAME}
    path: ${SPEC_PATH}
    agent: ${SPEC_AGENT}
    kind: ${SPEC_KIND}
    stack: ${STACK_HINT}

"
    BRANCHES_BLOCK+="  ${SPEC_NAME}: main
"
  done
else
  REPOS_BLOCK="  # No repos were passed. Add entries in the format below.
  # - name: my-backend
  #   path: path/to/my-backend    # relative to reposRoot
  #   agent: my-backend-agent     # must exist in .claude/agents/
  #   kind: backend
  #   stack: [node, typescript]
"
  BRANCHES_BLOCK="  # my-backend: main
"
fi

cat > "$CONFIG" << YAML_EOF
# Factory manifest — client-specific configuration.
# Engine: ai-specs/skills/factory/ + ai-specs/agents/factory-*.md
# Client specifics live here. Never edit the engine to accommodate a client.

client: TODO           # e.g. "Acme Corp"
product: TODO          # e.g. "My Platform"
platformRepo: TODO     # name of this directory

# Child repo paths are relative to this key.
reposRoot: ..

defaults:
  branchPrefix: factory
  maxReviewRounds: 2
  language: en           # language for user-facing strings and Jira comments
  codeLanguage: en       # identifiers, comments, commit messages
  worktreeRoot: .factory-worktrees
  # 'symlink' links node_modules from the primary checkout (fast, fine for read-only deps).
  # 'install' runs a clean install in each worktree (slower, required if build writes deps).
  worktreeDeps: symlink

# --------------------------------------------------------------------------
# Jira intake (remove this block if you do not use Jira).
# Put credentials in ai-specs/skills/investigate-support-ticket/references/
# (gitignored). Never put credentials in this file.
# --------------------------------------------------------------------------
jira:
  site: TODO.atlassian.net
  infrastructureRef: ai-specs/skills/investigate-support-ticket/references/infrastructure.md
  investigationSkill: investigate-support-ticket
  investigateBugs: true
  postResultComment: true

# --------------------------------------------------------------------------
# Repos.
# --------------------------------------------------------------------------
repos:
${REPOS_BLOCK}
# --------------------------------------------------------------------------
# Base branch per repo. Confirm with the user before the FIRST merge.
# Never assume main — repos may use master, develop, release, qa, etc.
# --------------------------------------------------------------------------
baseBranches:
${BRANCHES_BLOCK}
# --------------------------------------------------------------------------
# Cross-repo contracts.
# factory-architect checks every job against this list: if a job touches an
# owner, consumers are evaluated for required propagation.
# --------------------------------------------------------------------------
sharedContracts: []
# Example:
# - name: shared-db-schema
#   type: mysql-schema          # mysql-schema | redshift | lambda-invoke | lambda-layer | auth | api
#   owners: [my-backend]
#   consumers: [my-other-service]

# --------------------------------------------------------------------------
# Reviewer rules — injected into factory-security-reviewer and factory-ux-reviewer.
# --------------------------------------------------------------------------
securityRules:
  - Parameterized queries only — never string interpolation into SQL
  - Secrets from secrets manager or env vars, never hardcoded in source
  - No hardcoded cloud credentials in code or config files
  - Auth middleware must not be bypassable
  - Never log full request bodies containing personal data

uxRules:
  - Async operations must show a loading state; no silent waits
  - API errors must display a visible message to the user, never only console.log
  - Buttons that trigger async actions must disable during the request
  - Follow the UI library already established in the repo — do not introduce new ones

complianceDomain: >
  TODO: describe domain compliance rules relevant to this product
  (e.g. GDPR, HIPAA, PCI-DSS, local regulations, audit trail requirements).
  Reviewers use this to flag changes that break compliance invariants.

# --------------------------------------------------------------------------
# Knowledge sources.
# --------------------------------------------------------------------------
knowledge:
  # Set to true once graphify-out/graph.json has been generated in child repos.
  graphify: false
  perRepoMemory: .claude/memory/MEMORY.md
  openspec: openspec/changes
YAML_EOF

  if [[ ${#REPO_SPECS[@]} -gt 0 ]]; then
    echo "      ✓ factory/config.yaml  (${#REPO_SPECS[@]} repo(s) added — fill client/product/jira TODOs)"
  else
    echo "      ✓ factory/config.yaml  (template — fill all TODOs before using /factory)"
  fi
fi

# =============================================================================
# SUMMARY
# =============================================================================
echo ""
echo "╔══════════════════════════════════════════════╗"
echo "║            Bootstrap complete                ║"
echo "╚══════════════════════════════════════════════╝"
echo ""
echo "Files created:"
echo "  ai-specs/skills/factory/SKILL.md"
echo "  ai-specs/agents/factory-{architect,spec-writer,qa,security-reviewer,ux-reviewer,approver}.md"
echo "  .claude/skills/factory            (symlink)"
echo "  .claude/agents/factory-*.md       (symlinks)"
echo "  factory/config.yaml"
echo "  factory/board.json"
echo "  factory/backlog.md"
echo "  factory/dashboard.html"
echo "  factory/jobs/  (empty, .gitkeep)"
echo ""

if [[ ${#REPO_SPECS[@]} -eq 0 ]]; then
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  No repos were passed. Next steps:"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo ""
  echo "  1. Edit  factory/config.yaml"
  echo "       Fill: client, product, platformRepo"
  echo "       Add entries under repos: (name / path / agent / kind / stack)"
  echo "       Add entries under baseBranches: (name: branch)"
  echo "       Add sharedContracts: entries for cross-repo dependencies"
  echo "       Update securityRules / uxRules / complianceDomain for your domain"
  echo ""
  echo "  2. Create a domain agent for each repo in ai-specs/agents/"
  echo "     and add its .claude/agents/<name>.md symlink."
  echo "     Minimal agent file format:"
  echo ""
  echo "       ---"
  echo "       name: my-backend-agent"
  echo "       description: Domain expert for my-backend."
  echo "       tools: Read, Write, Edit, Bash, Glob, Grep"
  echo "       model: sonnet"
  echo "       ---"
  echo "       # my-backend"
  echo "       <Stack conventions, testing patterns, architecture notes>"
  echo ""
  echo "  3. Add a CLAUDE.md to this repo (and to each child repo)."
  echo "     Minimal CLAUDE.md should cover: stack, testing approach, code style."
  echo ""
  echo "  4. Commit the new files:"
  echo "       git add ai-specs/ .claude/ factory/"
  echo "       git commit -m 'feat: bootstrap software factory'"
  echo ""
  echo "  5. Start using it:"
  echo "       claude   # then type /factory <feature description>"
  echo ""
else
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  Repos added to config.yaml:"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  for spec in "${REPO_SPECS[@]}"; do
    _parse_spec "$spec"
    echo "    [$SPEC_KIND] $SPEC_NAME  →  $SPEC_PATH  (agent: $SPEC_AGENT)"
  done
  echo ""
  echo "  Remaining steps:"
  echo ""
  echo "  1. Edit  factory/config.yaml"
  echo "       Fill: client, product, platformRepo, jira.site"
  echo "       Verify: baseBranches entries (do not assume 'main')"
  echo "       Add: sharedContracts if repos share a DB schema or Lambda invoke contract"
  echo "       Update: securityRules / uxRules / complianceDomain for your domain"
  echo ""
  echo "  2. Create the domain agents listed above in ai-specs/agents/"
  echo "     and add .claude/agents/<name>.md symlinks for each."
  echo ""
  echo "  3. Add a CLAUDE.md to this repo and to each child repo."
  echo ""
  echo "  4. Commit:"
  echo "       git add ai-specs/ .claude/ factory/"
  echo "       git commit -m 'feat: bootstrap software factory'"
  echo ""
  echo "  5. Start using it:"
  echo "       claude   # then type /factory <feature description>"
  echo ""
fi

echo "Dashboard:  cd factory && python3 -m http.server 8080"
echo ""
