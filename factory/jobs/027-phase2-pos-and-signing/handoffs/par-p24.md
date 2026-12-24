# Handoff par-p24: fiscal journal client (`pos-terminal-signing-journal-client`)

Worktree `.factory-worktrees/par/p24/CC_SUIT_POS`, branch `par/p24`, HEAD `93514cc`, 6 commits, clean. Owned paths: `packages/fiscal-client/**`, the fiscal journal of `store-sqlite` (migration `fiscal/700-fiscal-journal.ts`). Ownership check `L15`: 41 paths, 0 outside.

## Done
Sections 0, 1, 3, 5 and 6, plus 2.1, 2.3 and 4.1 to 4.3: client core with bounded sign and consult and the version window (`4cb0c21`), probe and readiness (`5396e4d`), the SQLite journal with migration 700, the conformance block and a kill test (`854f423`), tests moved under `src/tests/` (`25bbbea`), journal recovery by key, in-doubt events and the window reconcile (`1262341`), and the "no key on the terminal" checks (dependency graph, scans, heap snapshot, bundle; `93514cc`).

## Verified (by the agent)
`fiscal-client` unit: 18 suites, 158 tests, 0 failures. Typecheck and lint of `fiscal-client` and `store-sqlite`: exit 0. `store-sqlite` unit on the branch alone: 4 suites fail (5 tests), exactly the four suites that need the integration patch. With the patch in a scratch copy: `test:conformance` 94 of 94; `store-sqlite` unit 1 failed, 364 passed (the failure needs real git history, passes in the worktree).

## Left to do
2.2 (cadence and on-demand probe in the terminal provider: every scenario depends on the pay and checkout screens opening, which the terminal rework defines; D4 puts the timer in the provider; P10 has not declared `FISCAL_POLICY`). 2.4 (the status slot) and 4.4 (the signing page): UI, wait for the design rework. Sections 7 to 12 (ceremony).

## Integration lines for the orchestrator (task 3.4)
`openspec/changes/pos-terminal-signing-journal-client/reports/3.4-integration.patch` (7 files: `wipe.ts` adds `'fiscal_journal'` to the trigger list, `sqlite-store.test.ts`, `wipe.test.ts`, `payments-200.sqlite.test.ts`, `conformance-blocks.ts`, `conformance-pattern.test.ts` and the `test:conformance` pattern of `package.json`) and the drop-in test `reports/wipe-fiscal-journal.test.ts` for `packages/store-sqlite/tests/store/`. The `conformance-pattern.test.ts` line was not in the original 3.4 text: `tasks.md` and `design.md` difference 3 were edited. Real defect without the patch: a wipe of a store with a journal row fails with `FISCAL_JOURNAL_APPEND_ONLY`. Full report: `reports/2026-12-22-sections-0-6-closure.md`.

## Risks and notes
`migrate-kill.test.ts` fails on the base and stops the `store-sqlite` `test:unit` chain before the unit project: run the unit project directly. The terminal holds no key, certificate, CAF or signing library; the static check of section 5 enforces it.

## Resume
After the orchestrator applies the patch: a new agent for 2.2, 2.4, 4.4 and sections 7 to 12 once the design rework and P10's `FISCAL_POLICY` exist. P25 (failover) and P19 (reporting views) follow this lane.
