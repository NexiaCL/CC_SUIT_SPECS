# Tasks: POS terminal reporting views (P19)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L15, wave 4 (last of P24, P25, P19). Reports go to `openspec/changes/pos-terminal-reporting-views/reports/` of the specs workspace.
No Docker. `pos-core` tests use Jest (`--maxWorkers=2`), the terminal uses Vitest through `ng test`. Tests that run `git` drop every `GIT_*` variable. Data for the tests comes from the real P09 and P10 functions on `createInMemoryStore`. All amounts are decimal strings; expected values are recomputed with `Decimal`.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L15 that the factory worktree provides (P24 and P25 are already merged there); outside the factory create `feature/pos-terminal-reporting-views` from the P25 branch. Do not create a second branch Build note: worktree `.factory-worktrees/par7/rep/CC_SUIT_POS`, branch `par7/rep`, base `qa` cc603aa (P24 and P25 already in the base).
- [x] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change Build note: `verify:fast` on the base is red only on the two known reds (`workspaces`, `shared-files`) in the root Jest run; the chain stops there.
- [x] 0.3 Confirm the inputs: P09 (`closeBody`, `closeConfirmation`, event types), P06 (`APPROVAL_GRANTED`, `snapshotState`), P04 (`evaluateLease`, `credentialStatus`), P03 (`ReplicaStatusService`), P10 (`encodeCp858`), P24 and P25 exports for the signing level, P01 (`formatDecimal`, `format-vectors.json`), E4 journal fields `state`, `inDoubtAt`, `inDoubtReason`. Record in the report which names were found. Check that P18 writes `CONNECTIVITY_CHANGED` `{from, to}` and P14 its sync-side entries; the "not recorded" text is only the fallback when no such event exists Build note: found P09 `closeBody` and `closeConfirmation`, P06 `APPROVAL_GRANTED` (payload with `scope`, `requesterId`, `context`) and `snapshotState`, P04 `evaluateLease` and `credentialStatus`, P03 `ReplicaStatus` (passed in as `ReplicaStatusInput`), P10 `encodeCp858`, P01 `formatDecimal`, E4 journal `state`, `inDoubtAt`, `inDoubtReason`. P18 writes `CONNECTIVITY_CHANGED` `{from, to}` with K9 states (`sync-core` `connectivity-recorder.ts`); K9 mapping recorded in design D7. P24 and P25 export `SIGNING_EVENT_TYPES` and `RegistrationView`; the report takes a plain `SigningInput` instead (no import of fiscal-client).

## 1. Event scan and till list (specs/till-report-and-variance)

- [x] 1.1 Write failing tests for `scanEvents` (binary search on a generated log, start one page early, clock jump of 1 hour, 100,000 events in under 2,000 ms, at most 17 entries read for the search); implement `event-scan.ts`; make pass Build note: the clock-jump test uses a jump that makes the plain search land at seq 1540 so that dropping the early page fails it.
- [x] 1.2 Write failing tests for `listTills` (3 tills in the window, a till opened before and closed inside, an open till, `MISSING_LOCALLY`); implement `till-list.ts`; make pass
- [x] 1.3 Write failing tests for the row (closed numbers copied from `closeBody` after an inserted late sale, confirmation now `CONFIRMED` after acknowledgement, open till computed); implement `till-report.ts`; make pass
- [x] 1.4 Write failing tests for the integrity check (4 sales 50,000 / 40,000 / 30,000 / 20,000 gives 4 and 140,000, an extra 10,000 sale gives 5 and 150,000 and false, returns counted separately, open till has none); implement; make pass Build note: the close of P09 counts every completed record of the till, so `matches` compares with sales plus returns (design D4 and the returns scenario amended first).
- [x] 1.5 Write failing tests for `varianceSummary` (the four closes, open excluded, periods with inclusive start and exclusive end, by operator adding up); implement `variance.ts`; make pass
- [x] 1.6 Write failing tests for `reconciliation` (4 / 3 / 2 / 1 split gives 4, 8, 1; nothing waiting gives 0); implement `reconciliation.ts`; make pass
- [x] 1.7 Write the failing write-spy and static no-floating-point tests; make pass Build note: write spy over every repository (reads recorded, writes asserted none) and the static scan are in `read-only.test.ts`.

## 2. Sync and offline report (specs/sync-and-offline-report)

- [x] 2.1 Write failing tests for the queue, quarantine and journal sections (counts, oldest age 125 s, reason parsing, 130 quarantined truncated to 100 with the total, unanswered journal split into `requested` and `inDoubt` with reason codes, no bodies in the serialised report); implement `sync-report.ts`; make pass
- [x] 2.2 Write failing tests for the offline approvals (2 of 3 listed, the 24-hour count, nothing sensitive) and the state lines (healthy and degraded); implement; make pass
- [x] 2.3 Write failing tests for offline periods (42 and 5 minutes with a total of 47, still offline, not recorded) and for section isolation and single reads; implement; make pass Build note: K9 mapping `S1`, `S3`, `S5` cloud offline and `S2`, `S3` branch offline from `deriveState`; a period without a recorded start is not listed.

## 3. Attention view (specs/supervisor-attention-view)

- [x] 3.1 Write failing tests for each row of the D8 table (thresholds 14 and 16 minutes, 4 and 6 minutes for `REQUESTED` entries, `JOURNAL_IN_DOUBT` from the explicit state regardless of age, integrity mismatch, close states, expiries, the three signing items of P25, information items, never N2) and the sort order and the empty list; implement `attention.ts`; make pass Build note: the signing level data enters as `SigningInput`; `level` outside `N0` and `N1` becomes null (never `N2`). The signing events are read by their own type from the event log (assumed shape, see design build notes).

## 4. Slip (specs/report-screens-and-print)

- [x] 4.1 Write failing tests for `renderTillSlip` (first 5 and last 4 bytes, content of the example close, provisional line, widths at 48 and 32, blind operator has no expected cash); implement `slip.ts` using `encodeCp858` of P10; make pass
- [x] 4.2 Write the failing static test that no formatter file exists in `reporting/**`, `features/reports/**` or `features/supervisor/**` and that the slip text equals `formatDecimal` of P01 for the same inputs (amendment A-14); make pass by importing it. Create the golden files in `src/reporting/__golden__/` and the comparison tests; review the text by eye once and record that; make pass Build note: golden files `till-slip-48.bin/.txt` and `till-slip-32.bin/.txt` reviewed by eye once: header, float, kinds, expected, counted, variance (bold), reason, approver, state, cut; no defect.
- [x] 4.3 Write failing tests for printing (audit first and refusal on audit failure, printer failure with `PAPER_OUT` and retry); implement; make pass

## 5. Screens (specs/report-screens-and-print, specs/supervisor-attention-view)

- [x] 5.1 Write failing Vitest tests for permissions (cashier denied with the approval offer and no data requested, supervisor sees the numbers, approval is single use); implement the guard and the denied view; make pass Build note: the gate (`ReportGate`) lives in each page, so leaving the route drops the approval.
- [x] 5.2 Write failing Vitest tests for `reports/tills` and `reports/variance` (list and detail, integrity text, period keys `D` `W` `M` with announcement, empty state, loading, error with retry); implement the pages; make pass
- [x] 5.3 Write failing Vitest tests for `reports/sync` (sections, per-section error) and for the supervisor page (all clear, order, Enter opens the explaining report, `R` refreshes with an announcement, denied for a cashier, per-source error); implement; make pass
- [x] 5.4 Add the `reports.*` and `supervisor.*` strings (only those two keys) to both catalogues; run `npm run check:i18n`; run the table-role and severity (icon plus text) tests; make pass
- [x] 5.5 Run `npm run terminal:build` and `check:terminal-build` Build note: `terminal:build` exit 0 (initial bundle budget warning, lazy pages not in it) and `check:terminal-build` ok.

## 6. Mutation spot checks

- [x] 6.1 By hand: recompute a closed till instead of copying `closeBody`, compare `>` with `>=` at a threshold, include open tills in the variance sums, let the slip include the expected cash for a blind operator, print before the audit write; the suite fails each time; restore Build note: 8 mutations, each caught and restored (report 7.3 lists them).

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [x] 7.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test)
- [x] 7.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [x] 7.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore Build note: see the step 8 report.

## 8. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [x] 8.1 Prepare: no database is used by this change; record that fact. The Docker slot script is not needed
- [x] 8.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/pos-core`; record passed, failed, skipped (0 skipped expected)
- [x] 8.3 Run targeted tests: `npm run terminal:test`; record passed, failed, skipped (0 skipped expected)
- [x] 8.4 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime Build note: `verify:fast` pieces run separately (see report); no `verify` (no Docker).
- [x] 8.5 Verify the post-test state equals the baseline (no change under `vendor/**`, no leftover process); restore if not
- [x] 8.6 Create `openspec/changes/pos-terminal-reporting-views/reports/YYYY-MM-DD-step-8-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 7.2
- [x] 8.7 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [x] 9.1 Record N/A in the report: this change adds no endpoint or server. All reports read local data. No `curl` is run

## 10. E2E Testing with Playwright MCP (written here, run in P23)

- [x] 10.1 List in the report the Playwright scenarios this change needs (one line per screen scenario, by name from `specs/*/spec.md`); write the spec files under `apps/terminal/e2e/` only if that folder is inside the lane's owned paths, otherwise leave them to P23. No lane runs Playwright before wave 6 (`parallel-plan.md` section 1) Build note: `apps/terminal/e2e/` is not an owned path; scenarios listed in the report, specs left to P23.
- [x] 10.2 Record in the report that the specs are written but not run, and that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment)

## 11. Update Technical Documentation (MANDATORY)

- [x] 11.1 Write `apps/terminal/src/app/features/reports/README.md` and `features/supervisor/README.md`: the sources of every number, the integrity check, the attention table with thresholds (placeholders), permissions, the slip
- [x] 11.2 List in the report the Playwright scenarios of design D10 for P23 and the findings of the design for P14 and P20
- [x] 11.3 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report

## 12. Lane gate

- [x] 12.1 `node scripts/check-lane-ownership.mjs L15 --base <wave base>` exits 0; paste its output in the report Build note: output pasted in the report; the lane reports 4 paths outside L15 (two i18n `nav` keys, `core/nav-strings.spec.ts`, `tests/terminal/structure.test.ts`).
- [x] 12.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Resolved by S-1 amendments and remaining notes" list of `design.md`, updated with what the build found)
