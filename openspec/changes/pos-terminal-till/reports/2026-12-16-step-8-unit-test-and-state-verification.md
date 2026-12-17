# Unit tests and state verification (sections 6 to 12)

Date: 2026-12-16. Node 22.22.3. Lane L8, worktree `.factory-worktrees/027-L8/CC_SUIT_POS`, branch `factory/027-L8`, merged into `factory/027-phase2-pos-and-signing` (merge commits `47fd5f1`, `da9008d`, `e1fa13c`) with one integrator commit (`6b4954e`). Nothing was pushed.

## Results

| Check | Result |
|---|---|
| `npm run test:unit --workspace @cc-suit/pos-core` (8.2) | 40 suites, 592 tests passed, 0 skipped (of which `src/till/`: 8 files, 109 tests) |
| `npm run test:conformance --workspace @cc-suit/store-sqlite` (8.3) | 1 suite, 71 tests passed, 0 skipped (the `till` block is 4 of them) |
| `jest --selectProjects unit` in `packages/store-sqlite` | 35 suites, 300 tests passed (till: schema 7, repository 4) |
| `npm run check:store-migrations` | ok, 300 and 301 inside the till range, 320 to 339 free for P10 |
| `npm run terminal:test` (8.4) | 40 files, 417 tests passed, 0 skipped (feature `till`: 8 files, 114 tests) |
| `tsc --noEmit` of `pos-core`, `store-sqlite`, `apps/terminal` (app and spec) | no error |
| ESLint (boundaries config) on `src/till`, `till.sqlite.ts`, `features/till` | no error |
| `npm run check:i18n` | consistent |
| `npm run terminal:build` and `check:terminal-build` | ok |
| `check-lane-ownership L8 --base factory/027-phase2-pos-and-signing` (12.1) | `21 paths checked, 0 outside`, exit 0 |
| Integration branch after the merges | `pos-core` 592, `store-sqlite` 300, terminal 417, all passed |

## `verify:fast` (8.5): not green on this branch, for reasons outside this change

`npm run verify:fast` stops at the first failing step. Run step by step on the L8 worktree:

| Step | Result | Cause |
|---|---|---|
| `typecheck` | fails in `services/gateway` | `@aws-sdk/client-apigatewaymanagementapi` and the types of `ws` are not installed in the shared `node_modules` |
| `lint` | 170 errors | `services/*/dist/**` build output and `services/gateway/src`, plus one unused directive in `replica-status-slot.component.spec.ts` |
| `check:secrets` | fails | `packages/cloud-kit/src/lambda/api-handler.test.ts:85` and `enrolment-page.component.spec.ts:220` |
| `check:ownership` | 1 test fails | `device-credential.sqlite.test.ts` is owned by both L1 and L2 in `ownership.json` |
| `test:unit` (root `tests/`) | 10 suites fail (15 tests) | lockfile, workspaces, serverless, vendor copies, shared files, changelogs, `verify-chain`, and `tests/terminal/structure.test.ts` (it expects empty route stubs; `enrolment` and `checkout` already fill theirs) |
| the other `check:*` steps and `check:i18n` | pass | |

None of the paths above is in the diff of L8. `verify` (Docker) was not run: the lane has no Docker slot.

## Mutation spot checks (6.1, 7.3), by hand, the file restored each time

| Mutation | Result |
|---|---|
| `CASH_OUT` stored as positive (`movements.ts`) | 6 tests fail |
| a negative variance never needs approval (`close.ts`) | 12 tests fail |
| the domain check of a closed till on a movement removed (`movements.ts`) | **survives** (108 pass): the store refuses the same movement with `TILL_CLOSED`. The store layer is the guard: see the next row |
| the SQLite closed-till trigger disabled (`301-till-movement.ts`) | 1 test fails |
| the provisional flag ignores the time bound (`confirmation.ts`) | 1 test fails |
| a blind session renders the expected cash (`till.service.ts`) | 3 tests fail (service, page, wizard) |

Not mutated: "compute `provisional` after the close event" has no one-line form (the flag is computed before the body is built); the calm-close test (all acknowledged gives `false`) would fail if the event of the close itself were counted.

## Scenario map (7.2)

| Spec | Scenario | Test file (name) |
|---|---|---|
| till-domain | Open | `open.test.ts` (opens a till with the float, writes TILL_OPENED and queues one TILL_EVENT entry) |
| | Second till | `open.test.ts` (refuses a second till twice, also after the store is reopened) |
| | Bad floats | `open.test.ts` (it.each `-1`, `100000000`, `50000.5`, `abc`) |
| | Fault between till and event | `open.test.ts` (leaves no till and no event when the store fails at write 2) |
| | Cash in | `movements.test.ts` (records cash in with its amount and reason) |
| | Cash out sign | `movements.test.ts` (stores cash out with a minus sign) |
| | Above the cashier limit | `movements.test.ts` (refuses above the cashier limit; does not ask at the limit itself; refuses an approval by the operator themself) |
| | Drawer would go negative | `movements.test.ts` (refuses a cash out that would make the drawer negative) |
| | Closed till | `movements.test.ts` (answers TILL_CLOSED for a closed till and TILL_NOT_FOUND) |
| | Reason required | `movements.test.ts` (it.each reasons) |
| | The worked example | `expected.test.ts` (gives 175,000 for the worked example) |
| | No floating point | `expected.test.ts` (does not lose exactness), `till-static.test.ts` |
| | Sign function guards | `kinds.test.ts` (refuses an amount of the wrong sign), `movements.test.ts` (throws MOVEMENT_SIGN) |
| | Within the limit | `close.test.ts` (evaluateClose it.each, counted 174500) |
| | Above the limit without approval | `close.test.ts` (refuses above the limit without an approval) |
| | Above the limit with approval and no reason | `close.test.ts` (refuses an approval with no reason) |
| | Above the limit with both | `close.test.ts` (accepts the approval and the reason), `closing.test.ts` (records the approval and the reason) |
| | Beyond the supervisor | `close.test.ts` (refuses a supervisor approval beyond the supervisor limit and accepts a manager one) |
| | Over and short are both variances | `close.test.ts` (treats an over count like a short one) |
| | Exact count | `close.test.ts` (evaluateClose it.each, counted 175000) |
| | Blind session never sees the expected cash | `till.service.spec.ts` (blindness), `till-close-wizard.component.spec.ts` (never renders the expected cash for a blind cashier), `till-page.component.spec.ts` |
| | Reviewer sees it | `till-close-wizard.component.spec.ts` (shows the expected cash and the difference to a reviewer) |
| | Self approval | `close.test.ts` (refuses the approval of the closing operator) |
| | Open sale | `closing.test.ts` (blocks the close while a draft of this till is open) |
| | Suspended sale | `closing.test.ts` (does not block for a suspended sale or a draft of another till) |
| | Race | `closing.test.ts` (reads the drafts again inside the close) |
| | Snapshot content | `closing.test.ts` (freezes the numbers of the shift: salesCount 4, salesGross 140000, movementCount 6) |
| | Late movement | `closing.test.ts` (refuses a late movement and leaves the close body as it was, byte for byte) |
| | Second close | `closing.test.ts` (refuses a second close with TILL_CLOSED) |
| | Late sale | `closing.test.ts` (assertTillOpen) |
| | Note is not uploaded | `closing.test.ts` (the event carries `hasNote`, not the text) |
| | Fault at the event | `closing.test.ts` (leaves the till open and no event when the store fails at write 2) |
| till-provisional-close | Unsynced sales | `confirmation.test.ts` (close provisional flag; provisionalAt level 0) |
| | Everything acknowledged | `confirmation.test.ts` (false for an empty queue and for entries all at level 2) |
| | Branch-acknowledged is not enough | `confirmation.test.ts` (true for entries at level 0 and for entries at level 1 only) |
| | The close's own event does not count | `confirmation.test.ts` (close provisional flag, calm close is false) |
| | Quarantined entry | `confirmation.test.ts` (true while one entry is quarantined) |
| | Confirms by acknowledgement | `confirmation.test.ts` (goes from PROVISIONAL to CONFIRMED with the close body byte-equal) |
| | Entries after the close do not count | `confirmation.test.ts` (does not count the entries enqueued after the close) |
| | Purged entries | `confirmation.test.ts` (treats a purged entry as acknowledged) |
| | Attention | `confirmation.test.ts` (stays ATTENTION while an entry up to the close is quarantined) |
| | Query count | `confirmation.test.ts` (makes at most 4 list calls and no write) |
| | Label change | `till-summary.component.spec.ts` (provisional label; confirmed label with the numbers unchanged) |
| till-screens | Open by keyboard | `till-page.component.spec.ts` (opens the till from the keyboard) |
| | Float with grouping | `till-page.component.spec.ts` (accepts a grouped paste), `till-amount-input.spec.ts` |
| | Status for a blind operator | `till-page.component.spec.ts` (hides the expected cash from a cashier) |
| | Store error | `till-page.component.spec.ts` (shows an error with a retry that recovers; loading state) |
| | Cash out | `till-page.component.spec.ts` (records a cash out with its reason) |
| | Over the limit | `till-page.component.spec.ts` (keeps the dialog open with the text of the refusal) |
| | Double Enter | `till-page.component.spec.ts` (runs once on a double Enter; records once on a double Enter) |
| | Keyboard only | `till-close-wizard.component.spec.ts` (closes within the limit using the keyboard only) |
| | Reason and approval | `till-close-wizard.component.spec.ts` (keeps the confirm button disabled until the approval and the reason are given) |
| | Blocked by a sale | `till-close-wizard.component.spec.ts` (is blocked by an open sale and says so) |
| | Summary of a closed till | `till-summary.component.spec.ts` (shows the numbers frozen in the close body) |
| | Attention text and no action | `till-summary.component.spec.ts` (says the confirmation waits and offers no way to resolve it) |
| | Check (strings) | `till-static.spec.ts` (renders no literal text node with letters), `npm run check:i18n` |
| | Focus | `till-page.component.spec.ts` (moves focus into the dialog and gives it back) |
| | Follows the till | `till.providers.spec.ts` (follows the open and the close of the till) |
| | Parity with the P01 vectors | `till-format-parity.spec.ts` |
| | No second formatter | `till-static.spec.ts` (adds no formatter file) |
| till-sqlite-repository | Schema | `tests/schema/till-schema.test.ts` (creates both tables, the index and the four triggers) |
| | Range | `npm run check:store-migrations` |
| | One open till in the database | `till-schema.test.ts` (refuses a second OPEN session) |
| | Append only | `till-schema.test.ts` (TILL_MOVEMENT_APPEND_ONLY) |
| | Closed till | `till-schema.test.ts` (refuses a movement for a closed till and any update) |
| | Conformance | `tests/conformance/sqlite.conformance.test.ts` (block `till`, registered by the integrator) |
| | Movement order | `tests/repositories/till.sqlite.test.ts` (lists movements in append order) |
| | Restart | `till.sqlite.test.ts` (keeps an open till, its movements and the signed amounts across a restart) |
| | Close body round trip | `till.sqlite.test.ts` (round-trips a close body of about 2 KB) |

All 69 scenarios map to a test. The `Race` scenario is covered by sequence (the caller reads the till, a draft appears, the close still sees it), not by two concurrent transactions: the in-memory store has no interleaving.

## State (8.1, 8.6)

The tests of `store-sqlite` create their database in a temporary directory and remove it: 0 `p02-*` directories left in `os.tmpdir()`, 0 test process running. A fresh store now holds 13 rows in `schema_migrations` (10 before, plus 2 of the till area and 1 of the device credential of lane L1). No change under `vendor/**` is in the diff of L8. `terminal:build` leaves `apps/terminal/dist`, `apps/terminal/android/app/src/main/assets` and a changed `capacitor.settings.gradle`: all removed or restored after the build, because the root test `lan-surface.test.ts` scans the built `.js`.

## Findings

1. The first commit of the README swept in 72 compiled `.js` files that `verify:fast` leaves next to the sources (no ignore rule covers them). The commit was local and unpublished: it was redone with the three intended files and the files were removed.
2. A first conformance registration inside the lane (`tests/conformance/till.conformance.test.ts`) was replaced by the integrator registration of the block, since `tests/support/conformance-blocks.ts` is not a lane path.
3. Four store tests of other lanes encoded the till stub or the schema numbers (`log-schema`, `sqlite-store`, `wipe`, `conformance-pattern`); `awaiting-aggregates` also had to drop `transactions.rollback-leaves-nothing`, which now passes. They were fixed on the integration branch.
4. The wipe of the SQLite store could not delete `till_movement` rows (append-only trigger). `adapter/wipe.ts` now drops and restores that trigger like the event log's, and a wipe test with a closed till holding a movement covers it.

## 9. Manual endpoint testing (N/A)

This change adds no endpoint and no server. The till is local; its events travel through the sync queue (tested with the in-memory server by P07 and P23). No `curl` was run.

## 10. Playwright scenarios (written in P23, not run here)

`open-till-with-float`, `cash-in-and-out`, `blind-close-within-limit`, `blind-close-needs-supervisor`, `close-blocked-by-open-sale`, `provisional-close-then-confirmed`, `closed-till-is-frozen` (design D9). `apps/terminal/e2e/` is not inside the lane paths, so no spec file was written; no lane runs Playwright before wave 6. Traces must not hold credentials: the PIN and the credential are never typed in a recorded step (use the fake enrolment).

## 11. Documentation

`apps/terminal/src/app/features/till/README.md` written (kinds and signs, the formula, limits, blind close, provisional states, what P10 and P11 call). `design.md` updated: D5.5 (flag computed inside the transaction), D7 (two steps plus the summary route), D8 (TypeScript migrations, extra index), and note 8 of "Resolved by S-1 amendments and remaining notes".

## 12. Lane gate

`node scripts/check-lane-ownership.mjs L8 --base factory/027-phase2-pos-and-signing`: `21 paths checked, 0 outside`, exit 0. Two test paths were added to the L8 ownership by the integrator (`tests/repositories/till.sqlite.test.ts`, `tests/schema/till-schema.test.ts`), the same way as for lane L1.

Contracts, ports and paths this change needed beyond the S-1 rows: (a) the sale body must carry `tillId` and `totals.gross` (P10 writes them); (b) `assertTillOpen(tx, tillId)` for P10 and P01; (c) the integrator edits of finding 3 and 4; (d) reads of `CheckoutStrings` and `TrapFocusDirective` from the checkout feature. Not done and left open: the failing steps of other lanes in `verify:fast` listed above, the L5 ownership flags of 3 paths, and OQ-P09-1 to OQ-P09-7 (placeholders).
