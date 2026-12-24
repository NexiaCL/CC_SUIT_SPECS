# Run 6: functional POS terminal (decision of 2026-12-24)

The user decided: a working POS first, with the screens as the existing code styles them; the visual redesign comes at the very end; nothing may depend on MFL (signing) for now. Rules: `briefs/par2-rules.md` (never push or merge, no AWS, do not touch the user's main POS checkout, handoff of at most 20 lines). Node 22: `export PATH=/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin:$PATH`. Base `qa` = `19e76d6`. Conventional Commits in English with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. Strict TDD. If you find a difference between artifact and build, update the artifacts first (CLAUDE.md section 7) and name it in the report. Reports in each change's `reports/` per `docs/openspec-tasks-mandatory-steps.md`. Tick tasks with build notes. Before the handoff run `python3 factory/jobs/027-phase2-pos-and-signing/glossary/build.py` in the specs repo; do not edit `in-progress.json`, do not publish, do not commit in the specs repo. The terminal web build keeps its store in memory.

"No MFL" means: when a task needs a signed fiscal document, use the fiscal port as already built (the request stays pending / in doubt, shown honestly), do not add an MFL dependency, and write the task as "blocked by MFL" in `tasks.md` with a one-line note instead of faking it. A screen is functional (labels, the real data, keyboard, states, errors) and plain; no new visual design.

Gate per lane: `npm run terminal:test` (or the lane's workspace tests), typecheck, lint, `npm run terminal:build`; `node scripts/check-lane-ownership.mjs <LANE> --base 19e76d6`. No Docker unless the change says so (then `COMPOSE_PROJECT_NAME=par6-<lane>`, `db:destroy` at the end).

## Lane nav (worktree `.factory-worktrees/par6/nav/CC_SUIT_POS`, branch `par6/nav`)
Change `pos-terminal-navigation-menu`, all groups. Handoff `handoffs/par6-nav.md`.

## Lane p08 (worktree `.factory-worktrees/par6/p08/CC_SUIT_POS`, branch `par6/p08`, lane L7)
Change `pos-terminal-discounts-suspend-recall` (P08), whole change. Register your screens' entries with the `NAV_ITEM` token only if `pos-terminal-navigation-menu` is already in your base; otherwise leave a note for the integration. Handoff `handoffs/par6-p08.md`.

## Lane scr (worktree `.factory-worktrees/par6/scr/CC_SUIT_POS`, branch `par6/scr`, lane L9)
The open screen tasks of `pos-terminal-sync-up` (P14 section 10), `pos-terminal-hint-heartbeat-client` (P18 section 4 and 9.3 as far as it is a test) and `pos-terminal-operators-offline-credentials` (P06 "tareas de pantalla"). Read each tasks.md and do every open task that is a screen or its test and does not need MFL. Handoff `handoffs/par6-scr.md`.
