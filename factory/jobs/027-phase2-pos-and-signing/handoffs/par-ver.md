# Handoff par-ver: ceremony of built changes (P02, P03, P01, leftovers of P07 and P10)

Worktree `.factory-worktrees/par/ver/CC_SUIT_POS`, branch `par/ver`, HEAD `4d2594d`, 6 commits, clean. Writes only docs and tests. Ownership check against one lane does not apply: the files belong to L1, L2, L7 and L8 (new files only in `features/checkout/` and `features/receipt/`).

## Done
Commits: `a5565dc` the missing scenario tests of P01 to P03, `b8a95e3` the docs (`packages/store-sqlite/docs/adapter.md`, `packages/replica-client/docs/replica-client.md`, `packages/pos-core/conformance/sale/README.md`, `apps/terminal/.../replica-status/README.md`), `44866a2` two files saved unverified (now verified), `af3b113` a probe file removed, `324b452` a terminal spec (a signal is assignable to `ReadSignal<T>`), `4d2594d` a receipt spec (a sale that is not COMPLETED is refused; it kills the one surviving mutant). Ticked in the specs workspace: P02 10.1 to 10.3, 11.1 to 11.4, 11.6, 11.7, 12.1, 13.1, 14.1 to 14.3; P03 7.1 to 7.3, 8.1 to 8.3, 8.5, 8.6, 9.1, 10.1, 10.2, 11.1 to 11.3; P01 9.1 to 9.3, 10.1, 10.2, 10.4, 10.5, 11.1, 12.1, 13.1 to 13.3; checkout-ui 7.2 and 8.1; tender 7.2, 9.1, 9.2, 9.6. Each change has a report `reports/2026-12-22-*.md` with its scenario map.

## Verified (by the agent)
`store-sqlite` unit 41 suites, 349 tests; conformance 78; stub-fails 3; crash 8 passed and 1 failed (the known `migrate-kill`). `replica-client` 8 suites, 139 tests. `pos-core` 913 of 914 (`search.test.ts`, a 50 ms bound exceeded at load average 74; 9 of 9 alone, twice). Terminal 53 files, 508 tests. Typecheck 0 errors, lint 0 errors (1 warning in a P03 spec). Mutation checks: 7 in P02 (one caught only by conformance, one equivalent), 7 in P03, 7 in P01, 5 of 6 in tender.

## Left to do
P02 11.5, 11.8; P03 8.4, 8.7; P01 10.3, 10.6; checkout 8.4, 8.7; tender 9.5, 9.8: these need `verify:fast` green, which stays red on the base at `check:shared-drift` and `check:ownership` (the L1/L2 overlap on `device-credential.sqlite.test.ts`). Checkout 5.5 and tender 6.3 wait for P24 (`fiscal-journal.sqlite.ts` was a stub). Checkout 8.3: there is no `test:slow` script, tied to 5.5 in its text. Last sections of P02 (15), P03 (12) and P01 (14): the orchestrator's lane ownership check.

## Spec edits (artifacts first)
Four scenarios across two changes pinned old schema numbers (`till 0`, `identity 0`) or a consumer re-export that no longer exists (Schema info, Partial migration, Fresh store, Consumer parity); each now has a note with what the base reports.

## Not checked
The 391 scenario-to-test maps are by name; only the rows marked `~` were read against the WHEN and THEN text. Nine root unit suites fail on the base (12 tests), none in files this branch changed; only the `.nvmrc` sibling and the gateway functions were diagnosed. `lan-surface` did not fail here (not investigated). `apps/terminal/dist` and the android assets were generated during the runs and left (git-ignored).

## Resume
After the orchestrator fixes the two red base steps: tick the `verify:fast` boxes, and run the lane ownership checks.
