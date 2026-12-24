# P24 sections 0 to 6: closure and integration lines (task 3.4)

Branch `par/p24`, six commits over `par/base` (93514cc, 1262341, 25bbbea, 854f423, 5396e4d, 4cb0c21). Closing session made no new commit in the repo.

## Open lines
- 2.2 (cadence timer and on-demand probe in `supervisor.providers.ts`): not built. Every scenario depends on the checkout and pay screens opening and closing and on the pay screen waiting at most 2,000 ms; those signals belong to the terminal design rework. The package would also have to own the timer, which D4 rules out ("a timer owned by the terminal provider, not by the package"). `FISCAL_POLICY` is not declared by P10 yet.
- 2.4 (status slot) and 4.4 (signing page): screens, wait for the design rework.

## A-10 check
`git diff par/base -- packages/store-sqlite/src/adapter/repositories.ts` is empty. Migration 700 reaches the runner through `src/migrations/fiscal/index.ts` (lane-owned manifest), so no registry outside the lane needs a line.

## Integration lines for the orchestrator (files of other lanes)
`reports/3.4-integration.patch` (7 files, `git apply --check` passes on `par/p24`) and `reports/wipe-fiscal-journal.test.ts` (new file, drop into `packages/store-sqlite/tests/store/`).
1. `src/adapter/wipe.ts`: `fiscal_journal` added to the `tbl_name IN (...)` list of the triggers it drops and restores. One word is enough, because the restore reads each trigger's SQL from `sqlite_master`, so all three journal triggers come back. Real defect: without it a wipe with a journal row fails with `FISCAL_JOURNAL_APPEND_ONLY`.
2. `tests/store/sqlite-store.test.ts`: `fiscal: 700`, 17 migrations, the stub test replaced by one that reads the real journal.
3. `tests/store/wipe.test.ts`: 17 migrations.
4. `tests/store/payments-200.sqlite.test.ts`: the "document half still waits" test replaced by the whole 200-sale script.
5. `tests/support/conformance-blocks.ts`: `fiscal-journal` in `IMPLEMENTED_BLOCKS`, `AWAITING_OTHER_AGGREGATES` empty (the case `transactions.wipe-of-a-synced-store` now passes, so `awaiting-aggregates.test.ts` fails until it is removed).
6. `tests/conformance/conformance-pattern.test.ts`: `fiscal-journal` in its `IMPLEMENTED` list (not in the original 3.4 list).
7. `packages/store-sqlite/package.json`: `fiscal-journal` in the `test:conformance` name pattern.

## Runs (real)
- Defect test, scratch copy of `par/p24` HEAD without the wipe line: `1 failed, 1 total`, error `FISCAL_JOURNAL_APPEND_ONLY`. Same scratch with the line: `1 passed, 1 total`. Not run inside the lane (the file is not lane-owned).
- Scratch copy with the whole patch: store-sqlite unit `Test Suites: 1 failed, 41 passed; Tests: 1 failed, 364 passed`. The one failure is "leaves the E4 wiring file unchanged", which needs a real git history that the scratch lacks (it passes in the worktree). `npm run test:conformance`: `Tests: 94 passed, 94 total`.
- Worktree, without the patch: fiscal-client unit `18 suites, 158 tests passed`; typecheck and lint of both packages exit 0; store-sqlite unit `Test Suites: 4 failed, 37 passed; Tests: 5 failed, 343 passed`: exactly the four suites the patch fixes (awaiting-aggregates, payments-200, sqlite-store, wipe). `tests/crash/migrate-kill.test.ts` fails on the base too (not this lane's).
