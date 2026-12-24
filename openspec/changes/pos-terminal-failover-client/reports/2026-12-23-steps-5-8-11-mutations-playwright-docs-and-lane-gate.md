# Report - hand mutations (5.3), curl (8.1), Playwright list (9), documentation (10) and lane gate (11)

- Date: 2026-12-23
- Change: pos-terminal-failover-client (P25)
- Agent: cc-pos-agent, lane `par4-c24`
- Worktree `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/par/c24/CC_SUIT_POS`, branch `par/c24`, base `824b20e` (POS `qa`, which already holds `par/p25`)

## Test count (the note of the step-7 report)
The step-7 report of 2026-12-22 says 290 tests, "285 before the review fix `43c738f`, which added 5". At `824b20e`, `npm run test:unit --workspace @cc-suit/fiscal-client` gives **28 suites, 289 tests passed, 0 failed, 0 skipped** (278 s on a loaded machine). The review commit added 2 test declarations and removed 1 (`git diff 730dcc8 43c738f` on `src/tests`), so the "5" and the 290 were a miscount. The real number is 289. With the 2 tests of P24's `cadence-constants.test.ts` added by this lane the package has 291 (final run in the P24 report). The step-7 report is a dated record and is not rewritten; this paragraph corrects it.

## Task 5.3: hand mutations on the gateway
Each applied to `packages/fiscal-client/src/failover.ts` with `sed`, the failover, matrix-case, order and counter tests run (79 tests: `failover.sign`, `failover.indoubt`, `matrix/cases`, `matrix/cases-registry`, `order`, `counters`; the 100 s property run is not in this set), then `git checkout -- packages/fiscal-client/src/failover.ts`. The tree was clean after each.

| Mutation | Result |
|---|---|
| M1 resend before consulting: after an unknown outcome the loop goes on to the next candidate instead of returning for P10 to consult | 18 failed |
| M2 the `inDoubt` flag dropped (request flag, suspect and journal state all ignored) | 14 failed |
| M3 sticky clears at 60 s (`stabilitySeconds * 500`) | 4 failed |
| M4 the cloud's `UNAUTHENTICATED` treated as fallbackable (`kind !== 'cloud'` removed) | 1 failed |
| M5 `SIGN_UNCHECKED` written for a request that was not in doubt | 1 failed |

Task 5.3 is ticked on these runs, not on the earlier ones of 6.3. Section 5 otherwise stays open: 5.1 and 5.2 need the provider (below).

## Why 5.1 and 5.2 stay open
`apps/terminal/src/app/features/supervisor/supervisor.providers.ts` still exports `[]`. Providing the failover gateway needs (a) the probe timer, owned by the provider and driven by the checkout and pay screens opening and closing (P24 task 2.2, which stays open with the design rework), without which `probeAll()` is never called and the level reads `BLOCKED`; (b) a cloud client for `fetchCentral` (no such port exists in the terminal yet); (c) the `recordEvent` wiring over `recordUploadedEventIn` (task 1.6). A provider without (a) would hide a working `UNAVAILABLE_FISCAL_GATEWAY` behind a gateway that always reads blocked. Task 5.2 follows 5.1; `npm run terminal:build` and `check:terminal-build` were run once on the unchanged terminal and pass (`check-terminal-build: ok`), and `no-key.bundle.test.ts` passes 9 of 9 against that dist.

## Task 8.1: curl
N/A for this session. The MFL local instance (port 3401) is not running, no registration code was issued by the fiscal console and no dev container was started (the lane starts no Docker). No `curl` was run and no code or token was written. The task stays open.

## Task 9: Playwright (9.1, 9.2)
`apps/terminal/e2e/` is not inside the owned paths of lane L15, so no spec file was written. Scenarios for P23 (design D9), none written and none run here; before wave 6 no lane runs Playwright, and the screens wait for the design rework:

| Scenario | Spec scenario it drives |
|---|---|
| `failover-to-standby-n1` | failover-ordering-and-stickiness "Primary down by a fresh probe", the level `N1` and the supervisor warning |
| `lost-answer-resolved-by-consult` | in-doubt-resolution "Signed on the primary" and "After an unknown outcome" (matrix S3) |
| `signed-elsewhere-fetched` | in-doubt-resolution "Consult the named instance" and "Central fetch" (matrix S4) |
| `no-instance-blocks-sale` | in-doubt-resolution "All stopped" and "Restored" (matrix S10) |
| `register-with-local-instance` | device-registration-and-lease "Success", "Code normalisation", "Keyboard only", "Cashier" (screen `supervisor/register`, task 3.3) |
| `registration-expired-uses-cloud` | device-registration-and-lease "Expired" and "Re-register", level `N1` through the cloud |

Traces must not hold credentials: the PIN, the credential and the registration code are never typed into a recorded step; use the fake enrolment.

## Task 10: documentation
- 10.1: `packages/fiscal-client/docs/failover.md` (commit `a2955d1`): the order, the sticky rule, the protocol per case, the counters, the limits of the shim.
- 10.2 (open): the provider part of `supervisor/README.md` exists (commit `ca67dfd`, written under P24); the registration screen and failover screen sections wait for the design rework.
- 10.3: findings 1 to 6 of the design (its list "Resolved by S-1 amendments and remaining notes"): (1) the registration summary is kept in key store secrets because E4 has no registration repository (a `DeviceRegistrationRepository` would be cleaner); (2) the instance addresses are `TerminalConfig.fiscal` of P04 (A-27), no configuration object here; (3) the multi-instance `consult` is the terminal's reading of the registry rule, no contract change; (4) the `KEY_SIGNED_ELSEWHERE` details and `fetchDocumentBySigningKey` are read as E7 D7.2 and E7b describe them, M10 is the producer; (5) the counters are read by P19, whose attention view needs `SIGNING_UNCHECKED` and `SIGNING_PAIR_SUSPECTED`; (6) another terminal's journal is not visible, pairs across terminals are the central registry's. The list also holds 7 (A-1, A-2, A-5 registration), 8 (A-6 the in-doubt flag), 9 (first reason wins) and 10 (`recoverOn401` false for every local instance call). The Playwright scenarios of D9 are in the table above.
- 10.4: `design.md` gained the section "Differences found by the build" (five items): three differences found by lane p25 and not written before (`markInDoubt` failures swallowed, `recordEvent` failures never fail a call, the synchronous SHA-256 of the matrix harness), the corrected test count, and the open wiring. Written before this report.

## Task 11: lane gate
- 11.1: `node scripts/check-lane-ownership.mjs L15 --base 824b20e` printed `4 paths checked, 0 outside` and exited 0 (commits `686ab40`, `ca67dfd`, `a2955d1`).
- 11.2: contracts, ports and paths this change needed that no S-1 contract or section 6 row provides:
  1. `FiscalClient.consultOnce` and the widened `JournalEvent.type` (P24 files edited by lane p25, additive, listed in `2026-12-22-p25-build-findings.md`); neither is a frozen contract.
  2. A registration repository (design note 1): the summary lives in key store secrets under `fiscal:registration:<kind>`.
  3. A cloud client for `fetchCentral` (`fetchDocumentBySigningKey` with the device bearer token): the vendored terminal API describes the operation, but the terminal has no client for it yet.
  4. The provider timer and the status slot depend on the screens of the design rework (P24 2.2, 2.4).
  5. The matrix lives under `src/tests/matrix/` (the package tsconfig covers `src`), imported by relative path from other packages' test support.
  No vendored contract was edited and nothing under `vendor/**` changed.

## State
`git status` clean after the commits, no change under `vendor/**`, no process left, no Docker used.
