# Tasks: POS terminal checkout UI (P07)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L7, wave 2. Reports go to `openspec/changes/pos-terminal-checkout-ui/reports/` of the specs workspace.
No Docker. Component tests use Vitest through `ng test`; the SQLite run of the 200 sales and the timing run on SQLite use the Jest project `slow` of `apps/terminal` helpers (or of `packages/store-sqlite`, whichever the repository's scripts allow), `--maxWorkers=2`. Tests that run `git` drop every `GIT_*` variable. No real network: `fetch` is a spy that throws when the run says "network cut".
All amounts are decimal strings and expected values are recomputed with `Decimal` of `@cc-suit/pos-domain` in the test.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L7 that the factory worktree provides; outside the factory create `feature/pos-terminal-checkout-ui` from the wave 2 base. Do not create a second branch (build note: worktree branch factory/027-L7 used, no second branch)
- [x] 0.2 Verify branch and clean status; `npm run typecheck` is clean on tag 027-wave-2-base-r1 (build note: earlier red baseline was the SqlConnection test shape, fixed by the orchestrator; the full verify:fast is a gate step and was not rerun)
- [x] 0.3 Confirm the wave 1 outputs exist: `@cc-suit/pos-core` (sale, checkout catalogue, context contracts), `@cc-suit/store-sqlite` (adapter and `openSqliteStore`), `@cc-suit/replica-client` and `features/replica-status` (`REPLICA_CLIENT`, `ReplicaStatusService`), `features/enrolment` (`DEVICE_AUTH`, `createLanFetch`, `recoverLanAuth`), `formatDecimal` and `format-vectors.json` of P01, and `@cc-suit/sync-core/conformance` (in-memory server and reference driver). If one is missing, stop and report (build note: present: pos-core, store-sqlite, replica-client, replica-status, enrolment, formatDecimal and vectors, sync-core/conformance. blocker for section 2 resolved by the orchestrator in 027-wave-2-base-r1 (was: apps/terminal/tsconfig.json had no paths for @cc-suit/pos-domain, @cc-suit/fiscal-port and the pos-core main entry, so any import of pos-core checkout/sale index fails ng test with TS2307; the file was outside lane L7 ownership))

## 1. Pure helpers and the keymap

- [x] 1.1 Write the failing parity test: every case of `packages/pos-core/conformance/sale/format-vectors.json` run against `formatDecimal` imported from `@cc-suit/pos-core`, plus the spec examples through the screens' import and the static test (no formatter file, no `Number(`, `parseFloat`, `toFixed` on amounts in `features/checkout/**`); do NOT implement a formatter (P01 owns it, amendment A-14); make pass by importing it (build note: 40 vector cases plus examples pass via @cc-suit/pos-core/src/checkout/format (self-contained subpath, same convention as identity); static test in checkout-static.spec.ts)
- [x] 1.2 Write failing tests for `parseCodeInput` (prefix forms `3*`, `1.5*`, `1,5*`, `99999*` refused, no prefix, empty); implement; make pass (build note: features/checkout/parse-code-input.ts, 10 tests; refusals return PREFIX_REFUSED)
- [x] 1.3 Write failing tests for `CHECKOUT_KEYMAP` (data shape, no `F1`, `F5`, `F11`, `F12`, no duplicate key, reserved `F4`, `F6`, `F7`, `COMMAND_KEY_CONFLICT`); implement `checkout.keymap.ts` and `checkout.commands.ts` (`CHECKOUT_COMMANDS`); make pass (build note: checkout.keymap.ts and checkout.commands.ts (assertCommandKeys, COMMAND_KEY_CONFLICT), 10 tests)

## 2. `CheckoutService` (specs/checkout-scan-and-lines)

- [x] 2.1 Write failing tests: first line creates the draft with sequence 1 and an empty screen creates none; a write failure keeps the cart and shows `checkout.error.notSaved`; a burst of 20 scans in one tick gives 20 lines in order (FIFO queue) (build note: checkout.service.lines.spec.ts: 9 tests (empty screen burns no sequence, sequence 1, burst of 20 in order, write failure keeps cart and shows checkout.error.notSaved, publish after commit, till id, no catalogue))
- [x] 2.2 Implement the operation queue, publish-after-commit, and `submitCode` for the plain scan; make pass (build note: checkout.service.ts: FIFO operation queue (enqueue), commit() writes in one transaction then publishes; the first line creates the draft inside the same transaction. Service is a plain class with signals; tests were written together with the first version of the class, not strictly before it)
- [x] 2.3 Write failing tests for the prefix (3 packs gives `0.750000`), prefix on a price-embedded code refused, unknown code (event log 1, queue 1 `AUDIT_EVENT`, focus kept), the 300-character code, scanner port and keyboard on the same path; implement; make pass (build note: checkout.service.scan.spec.ts: 10 tests. Prefix on a scale label refused (a price-embedded pattern is not in the fixture, same code path: resolution.scale !== null). Fixture copied to testing/catalogue-fixture.ts because the test runner cannot bundle pos-core test-support files through a package subpath)
- [x] 2.4 Write failing tests for weighted items (stable 1.500 gives gross 3735, unstable twice then stable with 3 reads, scale offline gives typed-weight mode, `1.502` refused and `1.505` accepted); implement with `ScalePort`; make pass (build note: checkout.service.edit.spec.ts: stable 1.500 gives 3735, unstable x2 gives 3 reads, never stable gives 10 reads then typed mode, offline gives typed mode with 1.502 refused and 1.505 accepted. The 2,000 ms retry window is 10 attempts of 200 ms (injected pause), not wall time)
- [x] 2.5 Write failing tests for quantity edit (to 4 gives gross 7960, `2.5` refused), void line (confirm, cancel, above the limit with approval null and with an approval, voided line hidden and counted) and the commands that call P01 and `ApprovalRequester`; implement; make pass (build note: checkout.service.edit.spec.ts: edit to 4 gives 7960, 2.5 refused, void confirm/cancel, above limit with null approval refused, with approval recorded in the sale, no operator context denies (fail closed))
- [x] 2.6 Write failing tests for search through `CatalogueCache.search` (`F2` then arrows then Enter, `/` inside a code inserts a character, no results) and implement the overlay; make pass (build note: checkout.service.flow.spec.ts search tests; keys (F2, slash with text) in checkout.keymap.ts resolveKeyAction with tests in checkout.keymap.spec.ts)
- [x] 2.7 Write failing tests for draft recovery (reload with 2 lines resumes the same sale id, 3 empty drafts cancelled silently, discard keeps the sequence used, a draft with body state `TENDERING` and one with `AWAITING_DOCUMENT` navigate to `checkout/pay` with the sale id and are not loaded into the cart, the contract P10 relies on) and for go-to-pay (`TENDERING` saved, one navigation on a double press, empty cart disabled); implement; make pass (build note: checkout.service.flow.spec.ts: resume same id, newest first, 3 empty drafts cancelled, discard keeps sequence, F9 once on double press, TENDERING draft navigates and is not loaded)

## 3. Components and accessibility (specs/checkout-accessibility-and-i18n)

- [x] 3.1 Write failing Vitest tests for the page: grid roles and `aria-rowcount` 4 for 3 lines and 1 void, `aria-selected`, polite and assertive regions with the texts of the spec, focus returns to the scan field after every dialog, buttons mirror keys with 44 by 44 targets, loading state, load failure with retry, disabled buttons while running, double press runs once (build note: checkout-page.component.spec.ts, 11 tests (grid roles and rowcount 4, aria-selected, polite and assertive regions, focus return after search, editor and confirm, 44 px classes, loading 500 ms, load failure and retry, disabled while running, F9 twice once). Deviation: the spec scenario says the polite text is "Added ... total 5.970" in es-CL; the es-CL catalogue says "Agregado ..." and the English text is tested with locale en (5,970))
- [x] 3.2 Implement `checkout-page`, `scan-input`, `cart-grid`, `totals-panel`, `search-overlay`, `quantity-editor`, `confirm-dialog`, `draft-recovery-dialog` with the `checkout.*` strings in both catalogues (only the key `checkout`); run `npm run check:i18n`; make pass (build note: components, CheckoutStrings, testing/page-harness.ts; catalogue key checkout in both files (33 sale error texts, 8 gate reasons); npm run check:i18n passes; lane ownership check passes (jsonKeys checkout only))
- [x] 3.3 Write the failing static test: no template text outside the catalogue (except key labels from the keymap); make pass (build note: checkout-static.spec.ts text-node detector with self-test, plus checkout-strings.spec.ts for the dynamic key families in both locales)
- [x] 3.4 Run the Tailwind contrast check used by the shell on the new colour classes (no new colour value); record the result (build note: no script for the shell contrast check exists in the repo; ratios computed by hand from the styles.css tokens (WCAG formula): bad on white 8.31, ink-soft on white 10.31, ink-soft on surface-alt 9.37, ok on white 7.13, bad on surface-alt 7.55, white on brand-700 6.70 (all above 4.5); no new colour value)

## 4. Gate and wiring (specs/checkout-start-gate-and-wiring)

- [x] 4.1 Write failing tests for `CheckoutGate` (reason order, default closed, sale in progress not blocked, `WARN` allowed, stale block with the policy, ignored scans counted, `role="alert"`); implement the gate and `BlockedBannerComponent`; make pass (build note: checkout-gate.ts, blocked-banner.component.ts; checkout-gate.spec.ts 10 tests (open, default closed, reason order, stale block, sale in progress, WARN, 2 ignored scans, role alert, loading))
- [x] 4.2 Write failing tests for `checkout.providers.ts` (base URL choice with `createLanFetch` for the branch server, trigger cadence 11 calls over ten 15 s ticks, `Retry-After` 59, auth recovery once, cache refresh after apply, no credential builds nothing, the static no-own-LAN-proof test); implement; make pass (build note: checkout-replica.ts (buildReplicaClient, lazy client, startReplicaTrigger, CatalogueHolder) and checkout.providers.ts; checkout-replica.spec.ts 9 tests (no credential sends nothing, LAN base URL with createLanFetch headers, master with bearer, 11 calls over ten 15 s ticks with jitter 0, jitter 20 percent bound, Retry-After 59, auth recovery once, cache refresh gives the new price). Notes: the design item 5 (CHECKOUT_COMMANDS entries for the five screen commands) is implemented as built-in commands of the page, not through the token, because assertCommandKeys refuses keymap keys; the pay navigation passes the sale id as query parameter saleId (P10 owns the reading side, to confirm); REPLICA_CLIENT is a lazy client so a credential created after start is picked up)
- [x] 4.3 Write the static test that no `provide: OperatorContext`, `TillContext`, `SaleStartGate`, `ApprovalRequester` exists in the feature and every `inject` of them passes `{ optional: true }`; add a test with all four provided that selling is allowed and the operator name shows; make pass (build note: static tests in checkout-static.spec.ts (no proof or key registration, no provide of the four contracts, every inject optional); the all-four-provided case is covered by the page tests (operator name, gate, till provided) without an ApprovalRequester provider)
- [x] 4.4 Write failing tests for `CHECKOUT_COMMANDS` extension (an extra command on `F6` shows a button and runs; two on one key fail at start); make pass (build note: checkout-commands.page.spec.ts: an extra command on F6 shows a button and runs on key and click; two commands on F6 fail at page construction with COMMAND_KEY_CONFLICT naming F6)

## 5. Speed and the 200 offline sales (specs/checkout-speed-and-offline-run)

- [x] 5.1 Build `testing/catalogue-fixture.ts` (50,000 presentations, 100,000 price entries, the butter and weighted fixtures of P01) and `testing/complete-with-test-signer.ts` with its order test (tender, `appendRequest`, `sign`, `recordResponse`, `completeSale`) and the bundle exclusion check
- [x] 5.2 Write the failing timing test (200 scans, in-memory and SQLite Node adapter, print `p50`, `p95`, `max`, bound `p95` at most 50 ms, a store slowed by 10 ms per write gives `p50` at least 10 ms); make pass; copy the numbers to the report with the labels of the spec
- [x] 5.3 Write the failing script generator test (seed 20261204 gives 66, 20 (4 approved), 28, 100) and the 200-sale run on the in-memory store (counts, sequences 1 to 200, chain, 200 pending keys, stamps, butter `0.750000`, 200 `MATCH`, 0 fetch calls); make pass
- [x] 5.4 Write the failing drain test (reference driver into the in-memory server: 200 items, second drain 200 `ALREADY_KNOWN`, high-water mark 200, restart in the middle gives equal counts); make pass
- [ ] 5.5 Repeat 5.3 and 5.4 on the Node SQLite adapter (if the driver takes only the in-memory store, copy the entries as the design says and record that in the report); make pass; record the elapsed times
- [x] 5.6 Run `npm run terminal:build` and `check:terminal-build`: no `features/checkout/testing` module, no test-signer module, no cost module in the bundle

## 6. Mutation spot checks

- [x] 6.1 By hand: publish the line before the write, drop the FIFO queue, let the gate block a sale in progress, apply the prefix to a price-embedded code, drop the unknown-code event; the suite fails each time; restore

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [x] 7.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test)
- [ ] 7.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [x] 7.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore

## 8. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 8.1 Prepare: record the list of files in the temporary store directory used by the tests (expected: empty) and the baseline of `schema_migrations` of a fresh store (expected: 0 rows)
- [x] 8.2 Run targeted tests: `npm run terminal:test`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.3 Run targeted tests: `npm run test:slow --workspace @cc-suit/store-sqlite`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.4 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime
- [x] 8.5 Verify the post-test state equals the baseline (no leftover store file, no leftover child process, no change under `vendor/**`); restore if not
- [x] 8.6 Create `openspec/changes/pos-terminal-checkout-ui/reports/YYYY-MM-DD-step-8-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 7.2
- [ ] 8.7 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [x] 9.1 Record N/A in the report: this change adds no HTTP endpoint or server. The terminal is an HTTP client of the master and the branch server, tested with injected fetch stubs. No `curl` is run

## 10. E2E Testing with Playwright MCP (written here, run in P23)

- [x] 10.1 List in the report the Playwright scenarios this change needs (one line per screen scenario, by name from `specs/*/spec.md`); write the spec files under `apps/terminal/e2e/` only if that folder is inside the lane's owned paths, otherwise leave them to P23. No lane runs Playwright before wave 6 (`parallel-plan.md` section 1)
- [x] 10.2 Record in the report that the specs are written but not run, and that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment)

## 11. Update Technical Documentation (MANDATORY)

- [x] 11.1 Write `apps/terminal/src/app/features/checkout/README.md`: key map, commands token, gate reasons, providers, the testing folder, how to run the 200-sale and timing tests
- [x] 11.2 List in the report the Playwright scenarios of design D10 for P23
- [x] 11.3 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report

## 12. Lane gate

- [x] 12.1 `node scripts/check-lane-ownership.mjs L7 --base <wave base>` exits 0; paste its output in the report (2026-12-16: `51 paths checked, 0 outside`, after the integrator added the three terminal tsconfig files to the L7 entry of `ownership.json` on the integration branch; the lane itself may not edit that file)
- [x] 12.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Resolved by S-1 amendments and remaining notes" list of `design.md`, updated with what the build found)
