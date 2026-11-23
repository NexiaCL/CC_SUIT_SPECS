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
