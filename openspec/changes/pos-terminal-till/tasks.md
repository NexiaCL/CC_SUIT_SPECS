# Tasks: POS terminal till (P09)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L8, wave 2 (first change of the lane). Reports go to `openspec/changes/pos-terminal-till/reports/` of the specs workspace.
No Docker. `pos-core` and `store-sqlite` tests use Jest (`--maxWorkers=2`), the terminal uses Vitest through `ng test`. Tests that run `git` drop every `GIT_*` variable. SQLite files live in a temporary directory removed after each test. SQLite tables: Liquibase does not apply; the migration runner and the `till` conformance block of E4 are the equivalent.
Amounts are decimal strings; expected values are recomputed with `Decimal` of `@cc-suit/pos-domain`. The worked numbers of the design (float 50,000, expected 175,000, variances -500, -1,500, -15,000, 0) are test data.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L8 that the factory worktree provides; outside the factory create `feature/pos-terminal-till` from the wave 2 base. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change (left open: `verify:fast` is not green on the integration base, steps outside this lane; see the report)
- [x] 0.3 Confirm the inputs: P01 (`evaluatePermission` with the limit mapping, `recordUploadedEventIn`, `TillContext`, `ApprovalRequester`), P02 (runner), E4 (`till.sqlite.ts` stub and the pre-created `src/adapter/repositories.ts`, `till` conformance block, the `list` order guarantee), P01 (`formatDecimal`, `format-vectors.json`). If `recordUploadedEventIn` is missing, stop and report

## 1. Kinds, amounts and the expected-cash formula (pure)

- [x] 1.1 Write failing tests for amount validation at the currency's minor digits (`"50000.5"` with 0 digits, `"-1"`, `"100000000"`, `"abc"`, a 2-digit currency `"10.50"`), the kind patterns, and `MOVEMENT_SIGN`; implement `kinds.ts` and `errors.ts`; make pass
- [x] 1.2 Write failing tests for `expectedCash` and `totalsByKind` (the worked example gives 175,000 and the listed sums; a card movement does not count; empty list gives the float); implement `expected.ts`; make pass
- [x] 1.3 Write the failing static test (no `parseFloat`, `toFixed`, operators on amount variables in `pos-core/src/till`); make pass

## 2. Open, movements, close (specs/till-domain)

- [x] 2.1 Write failing tests for `openTill` (open with events and queue key, second till twice including after reopen, bad floats, fault at write 2); implement `open.ts`; make pass
- [x] 2.2 Write failing tests for `recordCashMovement` (cash in, cash out sign, above the limit with null and with a supervisor approval, drawer would go negative, closed till, reason invalid); implement `movements.ts` including `appendSaleMovement` and `appendRefundMovement` for P10 and P11; make pass
- [x] 2.3 Write failing tests for the close decision (within the limit -500, above without approval, with approval and no reason, with both, beyond the supervisor and with a manager, over and short, exact count, self approval); implement `close.ts` decision part; make pass
- [x] 2.4 Write failing tests for blindness (`mustCloseBlind` by role; the expected string absent from a blind wizard DOM is tested in the terminal group 5) and for the sale-in-progress checks (open sale blocks, suspended does not, race re-check in the transaction); implement; make pass
- [x] 2.5 Write failing tests for the frozen close (snapshot content with 4 sales (cash 50,000, 40,000, 30,000 and card 20,000) gives `salesCount` 4, `salesGross` 140,000, `movementCount` 6; late movement refused and body byte-equal; second close; `assertTillOpen`; note not uploaded; fault at write 2 leaves the till open); implement the closing transaction; make pass
- [x] 2.6 Refactor: one function reads the movements and sums them; no duplicated decimal code

## 3. Provisional close (specs/till-provisional-close)

- [x] 3.1 Write failing tests for `provisional` at close (3 pending at level 0, all level 2, level 1 only, the close's own event, one quarantined); implement; make pass
- [x] 3.2 Write failing tests for `closeConfirmation` (acknowledging 3 entries changes `PROVISIONAL` to `CONFIRMED` with the close body byte-equal, entries after the close do not count, purged entries, `ATTENTION` that stays `ATTENTION` with no call to any resolve operation (none exists in v1), at most 4 `list` calls and no write); implement `confirmation.ts`; make pass

## 4. SQLite (specs/till-sqlite-repository)

- [x] 4.1 Write the migration files 300 and 301 and failing tests (schema, range, one open till in the database, append only, closed till triggers)
- [x] 4.2 Run the `till` conformance block against SQLite; implement `till.sqlite.ts` with the error mapping; make pass
- [x] 4.3 Write failing tests for movement order, restart with an open till, and a 2 KB close body round trip; make pass
- [x] 4.4 Verify that `src/adapter/repositories.ts` is unchanged by this change (git diff empty, amendment A-10; only `till.sqlite.ts` is replaced) and that the lane check passes with no orchestrator line to apply

## 5. Screens (specs/till-screens)

- [x] 5.1 Write the failing parity test: every case of `packages/pos-core/conformance/sale/format-vectors.json` run against `formatDecimal` imported from `@cc-suit/pos-core`, and a static test that this change adds no formatter file (no `payments/format.ts`); do NOT implement a formatter (P01 owns it, amendment A-14); make pass by importing it in the till screens
- [x] 5.2 Write failing Vitest tests for the open form and the status page (keyboard open, grouped paste, blind status, loading, error with retry); implement; add `till.*` strings (only the key `till`); make pass
- [x] 5.3 Write failing Vitest tests for the movement dialog (cash out, over the limit, double Enter, announcements); implement; make pass
- [x] 5.4 Write failing Vitest tests for the close wizard and the `ATTENTION` summary (the text says the confirmation waits and the supervisor opens a support case, the till stays provisional-closed, no resolve or release control exists in the DOM; keyboard only, reason and approval step with the disabled confirm, blocked by a sale with its text, summary with both states, blind DOM check for `175.000` and `175,000`, reviewer sees the expected cash); implement; make pass
- [x] 5.5 Write failing tests for `TillContext` (follows open and close, default before the provider); implement `till.providers.ts`; make pass
- [x] 5.6 Run `npm run check:i18n`, `npm run terminal:build` and `check:terminal-build`

## 6. Mutation spot checks

- [x] 6.1 By hand: count `CASH_OUT` as positive, compare the variance with the limit as signed, let a blind session render the expected cash, allow a movement after the close, compute `provisional` after the close event; the suite fails each time; restore

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [x] 7.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test)
- [x] 7.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [x] 7.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore

## 8. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [x] 8.1 Prepare: record the list of files in the temporary store directory used by the tests (expected: empty) and the baseline of `schema_migrations` of a fresh store (expected: 0 rows)
- [x] 8.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/pos-core`; record passed, failed, skipped (0 skipped expected)
- [x] 8.3 Run targeted tests: `npm run test:conformance --workspace @cc-suit/store-sqlite`; record passed, failed, skipped (0 skipped expected)
- [x] 8.4 Run targeted tests: `npm run terminal:test`; record passed, failed, skipped (0 skipped expected)
- [x] 8.5 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime (run: it stops at steps outside this lane, see the report)
- [x] 8.6 Verify the post-test state equals the baseline (no leftover store file, no leftover child process, no change under `vendor/**`); restore if not
- [x] 8.7 Create `openspec/changes/pos-terminal-till/reports/YYYY-MM-DD-step-8-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 7.2
- [x] 8.8 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [x] 9.1 Record N/A in the report: this change adds no endpoint or server. The till is local; its events travel through the sync queue (tested with the in-memory server by P07 and P23). No `curl` is run

## 10. E2E Testing with Playwright MCP (written here, run in P23)

- [x] 10.1 List in the report the Playwright scenarios this change needs (one line per screen scenario, by name from `specs/*/spec.md`); write the spec files under `apps/terminal/e2e/` only if that folder is inside the lane's owned paths, otherwise leave them to P23. No lane runs Playwright before wave 6 (`parallel-plan.md` section 1)
- [x] 10.2 Record in the report that the specs are written but not run, and that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment)

## 11. Update Technical Documentation (MANDATORY)

- [x] 11.1 Write `apps/terminal/src/app/features/till/README.md`: movement kinds and signs, the expected-cash formula, limits (placeholders), blind close, provisional states, what P10 and P11 must call
- [x] 11.2 List in the report the Playwright scenarios of design D9 for P23
- [x] 11.3 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report

## 12. Lane gate

- [x] 12.1 `node scripts/check-lane-ownership.mjs L8 --base <wave base>` exits 0; paste its output in the report
- [x] 12.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Resolved by S-1 amendments and remaining notes" list of `design.md`, updated with what the build found)
