# Tasks: POS terminal tender and receipts (P10)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L8, wave 2 (after P09 in the lane). Reports go to `openspec/changes/pos-terminal-tender-and-receipts/reports/` of the specs workspace.
No Docker. `pos-core` and `store-sqlite` tests use Jest (`--maxWorkers=2`), the terminal uses Vitest through `ng test`. Tests that run `git` drop every `GIT_*` variable. No real network and no real device: the printer, drawer and card terminal are the E4 fakes; the fiscal gateway is an adapter over `createTestSigner()` of `@cc-suit/test-signer` in tests only. No card number, PIN or credential is written in any file or report (the card-like strings in tests are the standard test number `4111 1111 1111 1111`).
SQLite tables: Liquibase does not apply; the migration runner and the `tender` conformance block of E4 are the equivalent.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L8 that the factory worktree provides (P09 is already merged there); outside the factory create `feature/pos-terminal-tender-and-receipts` from the P09 branch. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change
- [x] 0.3 Confirm the inputs: `vendor/fiscal-port` with `test-signer` and `assertFiscalGrade` (E7 copy), P01 (`completeSale`, `verifyDocumentAgainstSale`, `buildDocumentDraft`, `FiscalGateway` and its default), P09 (`appendSaleMovement`, `assertTillOpen`), P01 (`formatDecimal` and `format-vectors.json`), E4 (`tender.sqlite.ts` stub, pre-created `src/adapter/repositories.ts`, journal states `REQUESTED` | `IN_DOUBT` | `ANSWERED`). If the vendor copy is missing, stop and report

## 1. Tender capture (specs/tender-capture)

- [x] 1.1 Write failing tests for cash (exact 9,705; change 295; partial 5,000 leaves 4,705; rounding step 10 `HALF_UP` equals the library result and gives adjustment 5 and change 290; no step gives adjustment 0; reference length 38 and not card-like; drawer failure keeps the tender; fault at write 2 leaves nothing and no drawer call); implement `cash.ts`, `capture.ts` (record plus `appendSaleMovement` in one transaction); make pass
- [x] 1.2 Write failing tests for the external card (approved, declined, amount above remaining refused before asking, card-like reference recorded with null and the event `tender.reference.dropped`, 65-character reference); implement; make pass
- [x] 1.3 Write failing tests for split, the 10-tender limit, wrong states, closed till, wrong minor digits, pre-flight (`NO_SIGNING_SERVICE` with the default gateway, skipped after a first tender, back to the cart with 0 tenders); implement `preflight.ts`; make pass
- [x] 1.4 Write the failing static test (no `parseFloat`, `toFixed`, amount operators in `payments`); make pass

## 2. Document request flow (specs/document-request-flow)

- [x] 2.1 Build `testing/test-signer-gateway.ts` (a `FiscalGateway` over `createTestSigner().port` with the fault control exposed to tests only; not exported from any barrel) and `testing/stub-gateway.ts` (scripted answers, one-unit-off totals)
- [x] 2.2 Write failing tests for the order of effects (spy: transition, `appendRequest`, `sign`, `recordResponse`, `completeSale`), totals match, incomplete tender, second call returns `COMPLETED` without a gateway call; implement `request-document.ts` happy path; make pass
- [x] 2.2a Write failing tests for the two `SIGNING_JOURNAL` events (order, atomic with the journal write, no personal data for an invoice); implement through `recordUploadedEventIn`; make pass
- [x] 2.3 Write failing tests for the frozen request (retry after `NO_INSTANCE` carries the same `issuedAt`, journal holds 1 entry; crash after the response; crash after the request), simulating a stop after each of the 6 effects; implement the journal reuse; make pass
- [x] 2.4 Write failing tests for the mismatch (blocked, response kept, event content, no print, retry gives the same); implement; make pass
- [x] 2.5 Write failing tests for the classifier (every code of the vendored E7 catalogue with origin `instance` or `client` covered; unknown code by status class) and for retryable and definite outcomes; implement `error-classes.ts`; make pass
- [x] 2.6 Write failing tests for the unknown outcome (`dropResponseAfterCommit` gives consult `signed` and 1 number; `TRANSPORT_ERROR` before commit gives `not_found` and 1 number; `known_elsewhere`; hash differs); implement the consult path; make pass
- [x] 2.7 Write failing tests for the production guard (`NON_FISCAL_REFUSED` with the event and no completion; development completes) and for the default gateway (`RETRYABLE` `NO_INSTANCE`, 0 completed, 0 `SALE` entries); implement; make pass
- [x] 2.8 Write the failing 1,000-basket run through `requestDocument` (P01's generator, 500 per rounding point, cash tender) and make it pass; record the elapsed time

## 3. Receipt (specs/receipt-rendering)

- [x] 3.1 Write failing tests for `encodeCp858` (the 14 samples, unmapped characters become `3F` with 2 warnings, round trip of `80` to `FF` against the test's copy of the Unicode CP850 mapping with the euro at `D5`); implement `cp858.ts`; make pass
- [x] 3.2 Write failing tests for `buildReceiptModel` (two-line sale with the exact texts, voided line absent, discount, instance time wins, nothing forbidden, English); implement `model.ts`; make pass
- [x] 3.3 Write failing tests for `renderReceipt` (first 5 and last 4 bytes, widths at 48 and 32, long description wrap, no `1B 70`, deterministic, no forbidden imports); implement `escpos.ts` and `render.ts`; make pass
- [x] 3.4 Write failing tests for the barcode (QR store and print commands, PDF417 store and print, text barcode, image form warning with no binary bytes, verification text) and the marks (banner twice, copy lines, fiscal grade no banner); implement; make pass
- [x] 3.5 Create the golden files for 48 and 32 columns in `src/receipt/__golden__/`, write the failing comparison tests and make them pass; review the golden text by eye once and record that in the report

## 4. Printing, reprint, screens (specs/receipt-reprint-and-screens)

- [x] 4.1 Write failing tests for `printReceipt` (paper out result and retry, job ids) and `reprintReceipt` (offline after reopen with 0 gateway calls, audit first, permission, no document, not completed); implement `reprint.ts`; make pass
- [x] 4.2 Write failing Vitest tests for the manual card adapter (approve with `AUTH4821`, decline, 16 digits refused, provider override of `PAYMENT_TERMINAL_PORT`); implement; make pass
- [x] 4.3 Write failing Vitest tests for the pay page (keyboard-only cash sale, no signing service banner and disabled fields, retry loop with a fake timer every 5 s up to 12, persistent errors with `role="alert"`, double Enter, invoice with receiver) and implement `tender-page.component.ts`; make pass
- [x] 4.4 Write failing Vitest tests for the receipt page (change 295 and document shown, one job, `R` reprint with the audit entry, Enter navigates to an empty cart) and implement it; add the `tender.*` and `receipt.*` strings (only those two keys); run `npm run check:i18n`; make pass

## 5. SQLite (specs/tender-sqlite-repository)

- [x] 5.1 Write `till/320-tender.sql` and failing tests (schema, range, append only, constraints)
- [x] 5.2 Run the `tender` conformance block; implement `tender.sqlite.ts` with the card-data guard; make pass; add tests for a card-like reference, record order and a negative amount
- [x] 5.3 Verify that `src/adapter/repositories.ts` is unchanged by this change (git diff empty, amendment A-10; only `tender.sqlite.ts` is replaced) and that the lane check passes with no orchestrator line to apply

## 6. 200 sales with tender and receipt (design D8)

- [x] 6.1 Re-implement the seeded 200-sale script generator in `packages/pos-core` test support (same rules and constants as P07; lane L8 cannot import lane L7's helpers, so the repetition is left on purpose and flagged in the report) and write the failing run on the in-memory store: tender mix by `i % 4`, `requestDocument` through the test signer gateway, receipts to `FakePrinter`
- [x] 6.2 Assert: 200 `COMPLETED`, 200 print jobs each with the document number and total, signer numbers 1 to 200 without gaps, 200 answered journal entries and 0 unanswered, movement sums equal tenders per method, expected cash equals float plus cash movements, every tender passes the card guard, the 200 upload bodies carry their tenders; make pass
- [ ] 6.3 Run the same on the Node SQLite adapter; make pass; record elapsed times **Open (blocked upstream):** the tender half runs on SQLite (200 sales, tenders, till movements, restart; `store-sqlite/tests/store/payments-200.sqlite.test.ts`), but the document half cannot: `fiscal-journal.sqlite.ts` is still a `NOT_IMPLEMENTED` stub (aggregate of P24, migration area `fiscal`), so `requestDocument` rejects on SQLite. A test in that file fails the day the journal exists; then run the whole script there and tick this task.
- [x] 6.4 Write the failing fault runs (`dropResponseAfterCommit`, `TRANSPORT_ERROR` before commit, `NO_INSTANCE` three times, one-unit-off echo, `nonFiscal` under `requireFiscalGrade`) and make them pass

## 7. Gate input

- [x] 7.1 Run `npm run terminal:build` and `check:terminal-build`: no test-signer module, no `testing/` module, no cost module in the bundle, and the default gateway is the unavailable one (a bundle test asserts that a build with no gateway provider cannot complete a sale)
- [x] 7.2 Mutation spot checks by hand: print before the journal response, rebuild the draft on retry, complete on `MISMATCH`, drop the audit write of a reprint, record a card reference without the guard; the suite fails each time; restore (par-ver 2026-12-22: reports/2026-12-22-step-9-leftovers.md)

## 8. Review and Update Existing Unit Tests (MANDATORY)

- [x] 8.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test)
- [x] 8.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [x] 8.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore

## 9. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [x] 9.1 Prepare: record the list of files in the temporary store directory used by the tests (expected: empty) and the baseline of `schema_migrations` of a fresh store (expected: 0 rows) (par-ver 2026-12-22: reports/2026-12-22-step-9-leftovers.md)
- [x] 9.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/pos-core`; record passed, failed, skipped (0 skipped expected) (par-ver 2026-12-22: reports/2026-12-22-step-9-leftovers.md)
- [x] 9.3 Run targeted tests: `npm run test:conformance --workspace @cc-suit/store-sqlite`; record passed, failed, skipped (0 skipped expected)
- [x] 9.4 Run targeted tests: `npm run terminal:test`; record passed, failed, skipped (0 skipped expected)
- [ ] 9.5 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime
- [x] 9.6 Verify the post-test state equals the baseline (no leftover store file, no leftover child process, no change under `vendor/**`); restore if not (par-ver 2026-12-22: reports/2026-12-22-step-9-leftovers.md)
- [x] 9.7 Create `openspec/changes/pos-terminal-tender-and-receipts/reports/YYYY-MM-DD-step-9-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 8.2
- [ ] 9.8 Mark this step complete only after the tests pass and the report exists

## 10. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [x] 10.1 Record N/A in the report: this change adds no endpoint or server. It is a client of the fiscal port, tested with the test signer in process (the signer's HTTP handler is exercised by its own conformance suite in the MFL repository). No `curl` is run

## 11. E2E Testing with Playwright MCP (written here, run in P23)

- [x] 11.1 List in the report the Playwright scenarios this change needs (one line per screen scenario, by name from `specs/*/spec.md`); write the spec files under `apps/terminal/e2e/` only if that folder is inside the lane's owned paths, otherwise leave them to P23. No lane runs Playwright before wave 6 (`parallel-plan.md` section 1)
- [x] 11.2 Record in the report that the specs are written but not run, and that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment)

## 12. Update Technical Documentation (MANDATORY)

- [x] 12.1 Write `apps/terminal/src/app/features/tender/README.md` and `features/receipt/README.md`: order of effects, outcomes and what each means for the cashier, the manual card adapter, the receipt format and the golden files, how P24 and P25 provide the gateway
- [x] 12.2 List in the report the Playwright scenarios of design D9 for P23 and the open items OQ-P10-4 and OQ-P10-5
- [x] 12.3 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report

## 13. Lane gate

- [x] 13.1 `node scripts/check-lane-ownership.mjs L8 --base <wave base>` exits 0; paste its output in the report
- [x] 13.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Resolved by S-1 amendments and remaining notes" list of `design.md`, updated with what the build found)
