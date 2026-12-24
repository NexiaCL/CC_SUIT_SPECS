---
name: factory
description: Software Factory orchestrator for Kiro. Runs the full dev loop (architecture → spec → build → QA → parallel review → approve → merge) across the child repos listed in factory/config.yaml, delegating each stage to the factory-* and domain custom agents. Use when the user runs /factory, /factory next, /factory jira, /factory approve, /factory rework or /factory abandon, or asks to delegate a feature to the factory.
---

# Software Factory — Kiro adapter

The engine is shared with Claude Code. **Read `ai-specs/skills/factory/SKILL.md` in full and follow it
as the procedure.** It is the canonical definition of commands, stages, board.json, worktrees,
merging and Jira intake. Do not copy its steps here; this file only translates Claude Code mechanics
to Kiro. If the two disagree on *what* to do, the canonical skill wins; this file only decides *how*.

The text the user typed after `/factory` is the command and its arguments (`<feature>`, `next`,
`jira <KEY>`, `approve <job-id>`, `rework <job-id> <note>`, `abandon <job-id>`).

## Preflight (every command)

1. Read `factory/config.yaml` and `factory/board.json` (canonical Step 0).
2. Confirm every agent the job needs exists in `.kiro/agents/`: the six `factory-*` agents plus each
   repo's `agent` from the manifest. If one is missing or stale, run
   `ai-specs/scripts/sync-kiro-agents.sh` from the repo root and tell the user you did.

## Translation table

| Canonical (Claude Code) | Kiro |
|---|---|
| "Spawn **<agent>**" / Agent tool | `invoke_sub_agent` with `name: "<agent>"` (the custom agents in `.kiro/agents/`) |
| Spawn several agents "in one parallel batch" | Several `invoke_sub_agent` calls in the **same** response |
| `general-purpose` (repo with `agent: null`) | `general-task-execution` |
| `code-reviewer` (code review in Step 5) | `general-task-execution`, using the reviewer prompt template below with the role "code reviewer: correctness, readability, error handling, tests, adherence to the repo's CLAUDE.md conventions" |
| `SendMessage` to resume `builder-<job-id>` | Not available. Kiro sub-agents are not resumable. **Re-invoke the same domain agent** with a full brief (see "Builder briefs") |
| `getJiraIssue`, `listJiraIssueComments`, `addOrEditJiraIssueComment` | Atlassian MCP: `tool_load` the `atlassian::` tools, then `tool_call`. Get the cloudId once with `atlassian::getAccessibleAtlassianResources` if the manifest does not give one |
| Model pins (`opus`, `sonnet`, `haiku`) | Ignored. Kiro agents use the session model |

## Sub-agents start with no context

A Kiro sub-agent sees none of this conversation. Every prompt you send must be self-contained:

- Absolute paths to every input file (`config.yaml`, `architecture.md`, `spec.md`, `qa.md`, round
  folder) and the exact output path it must write.
- For anything that runs code: the absolute worktree path and branch per repo, with the instruction
  "work only in this worktree, never in the repo's primary checkout".
- For reviewers: the diff. Produce it yourself with
  `git -C <worktree> diff <baseBranch>...HEAD` and paste it, or give the exact command to run.
- The manifest rules for the role (`securityRules`, `uxRules`, `complianceDomain`), pasted verbatim.

Worktrees and child repos live outside this workspace (`reposRoot: ..`). Workspace-scoped search
tools do not reach them, so tell every sub-agent to use shell commands (`git`, `rg`, `ls`, `cat`)
for paths under the worktrees and child repos.

## Builder briefs

The builder for a repo is its manifest `agent` (e.g. `cc-suite-services-agent`). Multi-repo jobs:
one `invoke_sub_agent` per repo, all in the same response.

**First build:** pass the contents of `factory/jobs/<job-id>/build.md` plus the paths to `spec.md`
and `architecture.md`. Ask for a final report: what changed, commits made, test commands run and
their real output, open questions.

**Every later round** (QA `CHANGES`, review `CHANGES`, `/factory rework`): invoke the same agent
again with `build.md`, the round number, and the feedback file paths (`qa.md`,
`round-<prev>/review-*.md`, or `rework-<timestamp>.md`). State that earlier rounds' commits are
already on the branch in the worktree and it must continue from them, not start over.

After each builder returns, append its report to `factory/jobs/<job-id>/build.md` under
`## Round <n> — <repo> builder report`. That file replaces the builder's memory across rounds and
across Kiro sessions. Leave credentials and personal data out of it (canonical "What must never
enter a job file").

## Reviewer prompt template

Use for every Step 5 reviewer:

```
You are the <role> for factory job <job-id>, round <n>.
Inputs:
  Spec:          <abs>/factory/jobs/<job-id>/spec.md
  Architecture:  <abs>/factory/jobs/<job-id>/architecture.md
  QA report:     <abs>/factory/jobs/<job-id>/qa.md
  Worktrees:     <repo> → <abs worktree path> (branch <branch>, base <baseBranch>)
  Diff:          <pasted diff, or: run `git -C <worktree> diff <baseBranch>...HEAD`>
  Rules:         <securityRules / uxRules / complianceDomain, verbatim>
Write your review to <abs>/factory/jobs/<job-id>/round-<n>/review-<kind>.md.
The file MUST start with exactly `VERDICT: PASS` or `VERDICT: CHANGES`, then findings with
file:line, issue, severity/impact and fix. Do not modify any code.
```

The domain reviewer (`review-domain.md`) is the primary repo's manifest `agent`, invoked with this
template and told explicitly that this is a review, not a build.

## Gates you keep from the canonical skill

- You are the only writer of `factory/board.json`. Sub-agents never touch it.
- Do not read verdicts until every review file of the round exists. If a sub-agent returns
  without writing its file, re-invoke it once; if it fails again, set `needs-human`.
- Ask the user before: the first merge into each repo (confirm the base branch), `/factory abandon`,
  and any merge when the primary checkout has uncommitted changes (stop instead).
- Never `rm -rf` a worktree; use `git worktree remove` / `git worktree prune`.
