# Tasks: POS terminal returns and credit notes (P11)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L8, wave 2 (after P10 in the lane). Reports go to `openspec/changes/pos-terminal-returns-credit-notes/reports/` of the specs workspace.
No Docker. `pos-core` tests use Jest (`--maxWorkers=2`), the terminal uses Vitest through `ng test`. Tests that run `git` drop every `GIT_*` variable. No real network or device. Original sales for the tests are produced by the real P10 flow with the test signer. All amounts are decimal strings; expected values are recomputed with `Decimal`.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the branch of lane L8 that the factory worktree provides (P09 and P10 are already merged there); outside the factory create `feature/pos-terminal-returns-credit-notes` from the P10 branch. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change
- [ ] 0.3 Confirm the inputs: P10 (`requestDocument` with `credit_note`, `buildReceiptModel`, `renderReceipt`, the manual card adapter), P09 (`appendRefundMovement`), P01 (`formatDecimal`, `SaleLine.source` `RETURN`, `DocumentState.kind` and `issuedAt`, `suspend` fields), the vendored `credit_note` kind in the test signer, `STANDARD_CREDIT_NOTE_REASON_CODES` in the vendored fiscal port (amendment A-15), the E5 `SALE` body `kind` `SALE` | `RETURN` (amendment A-12). If P01 lacks `source` `RETURN` or `DocumentState.kind`, stop: update P01 first (documents first) and report

## 1. Lookup and eligibility (specs/return-lookup-and-eligibility)

- [ ] 1.1 Write failing tests for `findSale` (by document, by sale number, recent 50 of 60, other terminal gives `NOT_ON_THIS_TERMINAL` with no network call, 2,001 back not found, a return is not offered as an original); implement `lookup.ts`; make pass
- [ ] 1.2 Write failing tests for returnable quantities (3 packs; after 1 returned gives 2; fully returned not selectable; voided line hidden; weighted 1.500 minus 0.500 gives `"1.000"` and `1.002` refused; more than returnable; return of a return); implement `eligibility.ts`; make pass
- [ ] 1.3 Write failing tests for the window (90 days exactly allowed, 90 days and 1 ms refused, instance time wins) with a fake clock; implement; make pass
- [ ] 1.4 Write failing tests for the retired product (retired butter accepted with the approver permission and flagged, amounts equal to an active product, no permission, unknown presentation) and for permission and limit (cashier needs approval, supervisor 100,000 and 100,001, no requester); implement; make pass

## 2. Credit note pricing (specs/credit-note-pricing)

- [ ] 2.1 Write failing tests for `repriceFromQuote` (full return reproduces 5,970 / 5,017 / 953; price changed since the sale still 1,990; manual discount kept 5,373 / 4,515 / 858; tax rate changed uses the stamp); implement `reprice.ts` with the synthetic snapshot; make pass
- [ ] 2.2 Write failing tests for the remainder rule (three single returns 1,990 / 1,672 / 318, 1,990 / 1,672 / 318, 1,990 / 1,673 / 317; weighted 1,245 then 2,490; document-level rounding within 1 unit per group); implement `build.ts`; make pass
- [ ] 2.3 Write the failing property test (1,000 generated lines, 1 to 4 random portions, seeded; cumulative never above the original and equal at the end); make pass
- [ ] 2.4 Write failing tests for the credit note totals and the port (200 generated returns signed as `credit_note` all `MATCH`, five equalities, no negative amount) and the static no-floating-point check; make pass

## 3. Refund and document (specs/return-refund-and-document)

- [ ] 3.1 Write failing tests for `startReturn` (own sequence and UUID, `reference` content, keys differ, original without a document refused); implement; make pass
- [ ] 3.2 Write failing tests for cash and card refunds (movement and tender in one transaction, expected cash 173,010 after a 1,990 refund, drawer too small, card refund within the card payment, card refund above it refused, declined records nothing, sum must equal the credit gross); implement `refund.ts`; make pass
- [ ] 3.3 Write failing tests for the document and completion (credit note with the linked reference, upload body `kind` `RETURN` with positive lines and `total` and negative tenders per amendment A-28, a fixture-shape test that rejects a `RETURN` fixture with a negative `total` or a positive tender, `RETURN_CREATED` event, mismatch blocks, no instance with the pre-flight refusing before cash leaves, three returns sum to 5,970 and a fourth refused, reason text); implement `reference.ts` and `completeReturn`; make pass
- [ ] 3.4 Write the failing 200-return run on the in-memory store and on SQLite (all `MATCH`, movements equal refunds, no cumulative above an original); make pass; record elapsed times

## 4. Credit note receipt and screens (specs/return-screens)

- [ ] 4.1 Write failing tests for the reference block in the receipt model (original label, original time, reason label, refund tender labels) and the golden bytes at 48 columns; implement `receipt/reference-block.ts`; create the golden file; make pass
- [ ] 4.2 Write failing Vitest tests for the reason list (exactly the codes of the imported `STANDARD_CREDIT_NOTE_REASON_CODES`, each of the five accepted by the `ZZ` test plug-in) and for the find step (focus, `series-number`, sale number, recent list, not found text), the select step (columns, Space, `F8`, nothing returnable), the review step (approval disabled, cancelled approver, retired notice), the refund step and the receipt; implement the components and the `returns.*` strings (only the key `returns`); run `npm run check:i18n`; make pass
- [ ] 4.3 Write failing Vitest tests for keyboard-only completion, double Enter, drawer error text, focus restore and reprint with no gateway call; make pass
- [ ] 4.4 Run `npm run terminal:build` and `check:terminal-build`

## 5. Mutation spot checks

- [ ] 5.1 By hand: read the current price for the credit amount, skip the remainder rule, count a voided line as returnable, allow a card refund above the card payment, skip the window check; the suite fails each time; restore

## 6. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 6.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test)
- [ ] 6.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [ ] 6.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore

## 7. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 7.1 Prepare: record the list of files in the temporary store directory used by the tests (expected: empty) and the baseline of `schema_migrations` of a fresh store (expected: 0 rows)
- [ ] 7.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/pos-core`; record passed, failed, skipped (0 skipped expected)
- [ ] 7.3 Run targeted tests: `npm run terminal:test`; record passed, failed, skipped (0 skipped expected)
- [ ] 7.4 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime
- [ ] 7.5 Verify the post-test state equals the baseline (no leftover store file, no leftover child process, no change under `vendor/**`); restore if not
- [ ] 7.6 Create `openspec/changes/pos-terminal-returns-credit-notes/reports/YYYY-MM-DD-step-7-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 6.2
- [ ] 7.7 Mark this step complete only after the tests pass and the report exists

## 8. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 8.1 Record N/A in the report: this change adds no endpoint or server. It is a client of the fiscal port tested with the test signer in process. No `curl` is run

## 9. E2E Testing with Playwright MCP (written here, run in P23)

- [ ] 9.1 List in the report the Playwright scenarios this change needs (one line per screen scenario, by name from `specs/*/spec.md`); write the spec files under `apps/terminal/e2e/` only if that folder is inside the lane's owned paths, otherwise leave them to P23. No lane runs Playwright before wave 6 (`parallel-plan.md` section 1)
- [ ] 9.2 Record in the report that the specs are written but not run, and that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment)

## 10. Update Technical Documentation (MANDATORY)

- [ ] 10.1 Write `apps/terminal/src/app/features/returns/README.md`: the lookup limits, the window, the remainder rule with the worked example, the permissions, the upload shape and what downstream consumers must check
- [ ] 10.2 List in the report the Playwright scenarios of design D10 for P23 and findings 1 to 4 of the design for the orchestrator
- [ ] 10.3 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report

## 11. Lane gate

- [ ] 11.1 `node scripts/check-lane-ownership.mjs L8 --base <wave base>` exits 0; paste its output in the report
- [ ] 11.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Resolved by S-1 amendments and remaining notes" list of `design.md`, updated with what the build found)
