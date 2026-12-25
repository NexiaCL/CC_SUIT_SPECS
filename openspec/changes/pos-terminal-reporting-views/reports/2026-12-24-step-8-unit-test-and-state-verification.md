# Step 8 Report - Unit Tests and State Verification

- Date: 2026-12-24
- Change: pos-terminal-reporting-views (P19)
- Agent: cc-pos-agent (run 7, lane rep, worktree `.factory-worktrees/par7/rep/CC_SUIT_POS`, branch `par7/rep`, base `qa` cc603aa)
- Commits: 4830b3c (scan, till list, row, variance, reconciliation), 30ccbc4 (sync report), ba93f18 (attention), 434beab (slip), b7e4b67 (screens), 1838008 (skeleton test), 6d1d598 (time offset).

## Step 0.3 inputs found
P09 `closeBody` and `closeConfirmation`; P06 `APPROVAL_GRANTED` (`scope`, `requesterId`, `context`, `saleId`, `amount` or `percent`) and `snapshotState`; P04 `evaluateLease`, `credentialStatus`; P03 `ReplicaStatus` (members read through `ReplicaStatusInput`); P10 `encodeCp858` (`receipt/cp858.ts`); P01 `formatDecimal`; E4 journal `state`, `inDoubtAt`, `inDoubtReason`; P18 `CONNECTIVITY_CHANGED` `{from, to}` in `sync-core/src/hint/connectivity-recorder.ts`; P24 and P25 `SIGNING_EVENT_TYPES`, `RegistrationView`, `Level`. P14 writes no sync-side event this report needs.

## Commands Executed
`npm run test:unit --workspace @cc-suit/pos-core`, `npm run terminal:test` (baseline and final), `npm run typecheck`, `npm run lint`, `npm run check:i18n`, `check-node-major`, `check:secrets`, `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:shared-drift` (all exit 0), `npm run check:ownership`, root Jest unit run, `npm run terminal:build`, `npm run check:terminal-build`, `node scripts/check-lane-ownership.mjs L15 --base cc603aa`. No Docker, no database (8.1), no AWS.

## Unit Test Results
- `pos-core` workspace run: 73 suites, 988 tests, 987 passed; the reporting folder holds 12 test files and 74 tests, all passing (last focused run). One unrelated timing test (`checkout/catalogue/search.test.ts`, 50 ms per query) failed once with the machine at load 76 and passed alone (9 of 9); not touched by this change.
- Terminal (`ng test`): the base cc603aa was not run; 713 = 747 minus the 34 added. Final: 82 files, 747 passed, 0 failed, 0 skipped (tills page 12, variance page 5, sync page 4, attention page 7, catalogue 3, providers 3).
- Typecheck exit 0. Lint exit 0 (the one old warning in `replica-status-slot.component.spec.ts`). `check:i18n` consistent. `terminal:build` exit 0 (the initial bundle budget warning is about the initial chunk, the pages are lazy). `check:terminal-build` ok.
- Root Jest unit run (`tests/**`): 3 failed first: the two known reds (`tests/shared/shared-files.test.ts`, `tests/scaffold/workspaces.test.ts`, same as the base) and `tests/terminal/structure.test.ts`, which expected empty route arrays for `reports` and `supervisor`; `BUILT_ROUTES` of that test now lists them (the precedent of commit cc603aa for `sync-status`) and its 46 tests pass. Final: only the two known reds. `check:ownership` exit 0, `lint` exit 0.
- Slip golden files: `till-slip-48` and `till-slip-32` (`.bin` and `.txt`), reviewed by eye once, no defect.

## Mutation spot checks (6.1 and 7.3), each caught by the suite and restored
1. Closed row recomputed from the stored sales instead of copied from `closeBody` (till-report test fails).
2. `>` replaced by `>=` at the 15 minute threshold (attention test fails).
3. Open tills included in the variance sums (variance test fails).
4. The slip shows the expected cash to a blind operator (print test fails).
5. The print runs before the audit write (slip-print test fails).
6. The integrity check ignores returns (till-report test fails).
7. The scan starts at the found sequence, not one page earlier (clock-jump test failed only after the test was strengthened: the first version of it did not catch this mutant; the data now makes the plain search skip seq 1480 to 1499).
8. `notInCloud` leaves out the level-0 entries (reconciliation test fails).

## Scenario map (7.2)
| Scenario | Test file | Test |
|---|---|---|
| Three tills in the window | `till-list.test.ts` | lists the 3 tills of the window newest first |
| Closed inside, opened before | `till-list.test.ts` | lists a till opened 40 days ago and closed 2 days ago |
| Open till | `till-list.test.ts` | gives an open till the state OPEN |
| Restored database | `till-list.test.ts` | lists a till that the store does not hold as MISSING_LOCALLY |
| Scale | `event-scan.test.ts` | finds the window of 100,000 events in under 2,000 ms with at most 17 reads |
| Clock jump | `event-scan.test.ts` | still lists every entry after a clock jump of 1 hour backwards |
| Frozen | `till-report.test.ts` | copies the closed numbers from closeBody and keeps them after a late sale |
| Confirmation now | `till-report.test.ts` | derives the confirmation now |
| Matches / Extra sale / Returns / Open till | `till-report.test.ts` | integrity check (4 tests) |
| Four closes / Open excluded / Periods / By operator | `variance.test.ts` | the four closes, open till, period boundaries, by operator |
| After a restart with a backlog / Nothing waiting | `reconciliation.test.ts` | splits 4 / 3 / 2 / 1; gives 0, 0 and 0 |
| Write spy / Static check | `read-only.test.ts` | call no write method; no parseFloat, Number( or .toFixed( |
| Counts / Oldest age / Reason parsed / 130 quarantined / Unanswered journal / No bodies | `sync-report.test.ts` | queue, quarantine and journal sections |
| Two offline and one online / Nothing sensitive | `sync-report.test.ts` | offline approvals |
| All healthy / Degraded | `sync-report.test.ts` | state lines |
| Two periods / Still offline / Not recorded | `sync-report.test.ts` | offline periods |
| Journal read fails / Single read | `sync-report.test.ts` | sections read once and fail alone (the single-read test exempts the event-log scan and `uploadQueue.list`, which is called twice: the level-1 oldest entry and the quarantine list) |
| Each row of the D8 table, sort, quiet, thresholds, in doubt, never N2 | `attention.test.ts` | 13 tests (quiet, order, thresholds, in doubt, integrity, close states, expiries, signing, N0 and N1, information, replica, sort, failing source) |
| Slip content / Provisional / Widths / Blind operator | `slip.test.ts` | renderTillSlip tests |
| Golden bytes | `slip-golden.test.ts` | equals the committed bytes and view at 48 and 32 columns |
| Audit first / Printer failure | `slip-print.test.ts`, `tills-page.component.spec.ts` | audit failure refuses the print; PAPER_OUT then retry |
| Amounts use the shared formatter | `slip.test.ts`, `reporting-static.test.ts` | vectors 5970 and -5000; no formatter file or function |
| Cashier / Supervisor sees the numbers / Approval is single use | `tills-page.component.spec.ts` | permissions tests |
| List and detail / Integrity text / Empty / loading and retry | `tills-page.component.spec.ts` | list and detail tests |
| Period keys | `variance-page.component.spec.ts` | W, M and D with the announcement |
| Sections / Section error | `sync-page.component.spec.ts` | renders every section; one section fails alone |
| Cashier denied / Supervisor / Keyboard / Refresh / Store error | `attention-page.component.spec.ts` | focus, Enter to `reports/sync#quarantine`, R reloads once, one source fails |
| Severity not by colour only | `attention-page.component.spec.ts` | icon and text on each item |
| Check (strings) | `reports-catalogue.spec.ts`, `check-i18n` | every run-time key in both catalogues |

## Differences between artifacts and build (fixed in the artifacts first)
1. D4 integrity: the close of P09 counts every completed record of the till (no `kind` filter), so `matches` compares with sales plus returns; the returns scenario of `till-report-and-variance` gained the `matches` clause. A finding for P09 and P11.
2. D7 connectivity: the K9 mapping of `S0` to `S5` to branch and cloud offline is written into the design (source `deriveState`).
3. D3: row field `closedBy`; D1 layout gained `slip-print.ts`, `json.ts`.
4. Build notes 1 to 6 added to `design.md` (attention result shape, `SigningInput` and `REPORT_SIGNING`, print permission, route of `/reports`).

5. Test data: completed sales are written through the sale repository (`createDraft` and `complete`) with the `SaleBody` members that both the close of P09 and the report read (`kind`, `tillId`, `totals.gross`), not through the P10 flow, which needs a fiscal gateway; tills, movements, closes and approvals use the real P09 functions.
6. Times: the till pages, the sync page and the slip show and print the time at the offset of the terminal (`-new Date().getTimezoneOffset()` as the receipt feature does); the golden files use offset 0. A spec covers UTC-3.

## State verification
Worktree clean after the last commit (nothing under `vendor/**`, no probe files, no process left). The mutation script lives only in the session scratch folder `/private/tmp/claude-501/rep` (outside the repo).

## Ownership (12.1)
`node scripts/check-lane-ownership.mjs L15 --base cc603aa`: `apps/terminal/src/app/core/nav-strings.spec.ts: not owned`; `apps/terminal/src/assets/i18n/en.json: json key nav`; `apps/terminal/src/assets/i18n/es-CL.json: json key nav`; `56 paths checked, 4 outside` (the fourth: `tests/terminal/structure.test.ts: not owned`, the `BUILT_ROUTES` line). Same precedent as lane `nav` of run 6: the integration allows the `nav` key and the updated key list of `nav-strings.spec.ts` (`label, reports, sale, supervisor, sync, till`). `ownership.json` untouched.

## Contracts or paths this change needed that no S-1 contract provides (12.2)
- The signing level and registrations of P24 and P25 need the app wiring in `supervisor.providers.ts` (open in the P24 and P25 lanes); until then `REPORT_SIGNING` is absent and the attention list omits the signing level and `SIGNING_NOT_REGISTERED`. Not an MFL dependency.
- The event-log type and payload of the signing events (`SIGN_PAIR_SUSPECTED`, `SIGN_UNCHECKED` with `payload.signingKey`) is assumed from the journal event names; confirm when the recording wiring is built.
- E4 still has no list of tills or query by event type (the scan covers it). The sale repository has no filter by till (the reports read the completed sales of the terminal page by page).
- Findings for P14 and P20 (11.2): P14 may link its quarantine view from `reports/sync` (it does: `/sync-status/quarantine`); P20 holds the cloud half of the reports, no number here claims to be the cloud's.

## Outcome
- Step 8 status: PASS
- Blocking issues: none. Nothing blocked by MFL.

## Step 9 (curl): N/A
This change adds no endpoint or server; all reports read local data. No `curl` was run.

## Step 10 Playwright (written here, run in P23)
Scenarios (names from the specs, one per screen scenario): `till-list-and-detail`, `variance-summary`, `sync-report-with-quarantine`, `supervisor-attention-list`, `till-slip-print`, `report-denied-for-cashier` (design D10). No spec file written: `apps/terminal/e2e/` is not an owned path of lane L15, so they are left to P23. Not run (no Playwright before wave 6). Traces must not hold credentials: the PIN and the credential are never typed into a recorded step (use the fake enrolment).
