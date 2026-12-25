# Step 8 Report - Unit Tests and State Verification (lane L15)

- Date: 2026-12-24
- Change: pos-terminal-simulated-fiscal-gateway (P26), lane L15 (sections 4 and 5, tasks 6.2, 11.2, 12.2)
- Agent: cc-pos-agent (run 10, lane fis, worktree `.factory-worktrees/par10/fis/CC_SUIT_POS`, branch `par10/fis`, base `par9/integration` 9c30524)
- Commits: `e1e0121` (pos-core: config member, `simulated.ts`, sync section, attention items, till count), `2273a35` (terminal: provider, banner, close, pages), plus two test and docs commits. Nothing pushed.

## Decisions recorded first (CLAUDE.md section 7)
1. Banner (S3): at the base `app.ts` hides the status bar and menu on `/checkout*`, so a `STATUS_SLOT` cannot show on `/checkout/pay`. Spec `fiscal-mode-switch` (requirement "The permanent banner") and design D10 amended: the shell renders the banner on every route; the slot only shows `Fiscal: MFL`.
2. `fiscal.mode` absent validates to an object without the member (not `null`), so every existing equality on a validated configuration holds; readers use `mode ?? null`. Spec scenario "Values" amended.
3. Close on switch: the event payload holds `closedAt`, so a repeat with another time under the same deterministic id is refused by the event log; the close looks for an existing close event first (D10 amended). It runs in an `APP_BOOTSTRAP_LISTENER` (a native store is opened by an initializer that merges after this feature).

## Commands executed
`npm run typecheck` (exit 0), `npm run lint` (exit 0, one old warning in `replica-status-slot.component.spec.ts`), `npm run check:i18n`, `npm run check:design-tokens`, `npm run terminal:build` (exit 0), `npm run check:terminal-build` (ok), `ng test --no-watch`, `npm run test:unit --workspace @cc-suit/pos-core`, `npx jest --selectProjects unit --maxWorkers=2`, `node scripts/check-lane-ownership.mjs L15 --base 9c30524`.

## Unit test results
- Terminal: 108 files, 1,052 tests, 0 failed (the last run before the close-once test was tightened; that file alone: 7 passed).
- `pos-core`: 94 suites, 1,160 tests: 1,159 passed, 1 failed in the full run (`checkout/catalogue/search.test.ts`, a 50 ms timing bound, 57.9 ms while three other lanes loaded the machine); the file alone passes (9 tests). Baseline of the run: 93 suites, 1,138 tests.
- Root Jest unit project (`verify:fast` stops at the first red, so it was run whole): 56 suites, 54 passed, 2 failed: `tests/scaffold/workspaces.test.ts` and `tests/shared/shared-files.test.ts` (the known worktree-layout reds, a missing sibling `.nvmrc`). No other red; the scripts, claude-md and verify-chain suites are green at this base.
- Static specs: `reporting-static.test.ts` and `read-only.test.ts` pass (the close writes live in the terminal, not in `pos-core/reporting`).

## State verification (8.1, 8.6)
No migration added, nothing under `vendor/**` changed, the tests write no `localStorage` key (a fake storage per test), no store file left (in-memory stores only), no child process.

## Manual endpoint testing (9.1)
N/A: no endpoint, no server, no network call.

## Ownership (12.2)
`check-lane-ownership.mjs L15 --base 9c30524` exits 1 for 3 of 34 paths: `packages/pos-core/src/identity/config.ts` and `config.test.ts` (design D13/D14, expected) and `apps/terminal/src/app/app.ts` (one import and one line, `<app-fiscal-mode-banner />`, needed so the banner shows on `/checkout/pay`; same precedent as the par8 customer-facing till change in `app.ts`). Gap for the orchestrator: none of these paths is in the `ownership.json` row of L15.

## Mutation spot checks (6.2), each caught and restored
| Mutation | Result |
|---|---|
| count the answers of the test signer (drop the simulator check) | `simulated.test.ts` fails |
| omit `FISCAL_SIMULATED` at count 0 | `attention.test.ts` fails |
| write the close event twice (no look-up) | `fiscal-mode-close.spec.ts` fails (the first version of the test survived this mutation because both starts used the same clock; the second start now uses a later time) |
| make the banner dismissible (add a button) | `fiscal-mode-banner.spec.ts` fails |
| resolve a stored `SIMULATED` on a non-development build (`developmentBuild: true`) | `fiscal-mode.provider.spec.ts` fails |

## Scenario map (7.2)
| Scenario | Test file | Test |
|---|---|---|
| Values of `fiscal.mode` | `identity/config.test.ts` | accepts SIMULATED/MFL, reads absent as not configured, refuses TEST |
| Default on a development build; simulation on a production build | `supervisor/fiscal-mode.provider.spec.ts`; `supervisor/fiscal-mode-assembly.spec.ts` | defaults to SIMULATED; refuses SIMULATED on a non-development build (provider and whole app assembly) |
| Banner on the pay screen; refused simulation | `supervisor/fiscal-mode-banner.spec.ts` | always shows in SIMULATED on `/other`, `/checkout`, `/checkout/pay`; refusal with `role="alert"`; `Fiscal: MFL` only in the bar |
| Switch writes the close once; nothing is submitted; answered sale not stranded; no close without a switch | `supervisor/fiscal-mode-close.spec.ts` | completes the answered sale with no gateway call; repeat start gives one event and one queue entry; no event for SIM-SIM, MFL-MFL, null-MFL |
| Before and after a close; mixed events | `reporting/simulated.test.ts` | simulatedStateOf; 7 + 2 + 1 + 1 UNKNOWN + 3 test signer answers |
| Section shown; section error | `reporting/sync-report.test.ts`; `reports/sync-page.component.spec.ts` | 10 pending shown under id `simulated`; own error and retry with the queue intact |
| Till with simulated sales | `reporting/till-report.test.ts`; `reports/tills-page.component.spec.ts` | 22 simulated records, close figures unchanged |
| Item at count zero; MFL mode; keyboard | `reporting/attention.test.ts`; `supervisor/attention-page.component.spec.ts` | FISCAL_SIMULATED at 0 and N0 SIMULATED; neither item in MFL; Enter goes to `reports/sync#simulated` |
| End to end cash sale without MFL (user request) | `supervisor/fiscal-mode-assembly.spec.ts` | real `core/providers.ts`: SIM39 document, number = sequence, journal `ANSWERED`, `SIGN_REQUESTED` and `SIGN_ANSWERED` queued, receipt model and printed bytes carry `SIMULADO - SIN VALOR TRIBUTARIO`; a production build stays blocked |

## E2E scenarios for P23 (10.1)
Unchanged from the L8 report (`simulated-banner-every-route`, `switch-to-mfl-closes-simulation`, `supervisor-simulated-counts` are the ones this lane enables). Traces must not hold the PIN or the credential.

## Findings
- `saveAddresses` (`features/enrolment/enrolment-config.ts`, outside L15) rewrites the whole configuration without `fiscal.mode`: re-saving the addresses of a terminal resets a stored `MFL` to the development default `SIMULATED`. The enrolment owner should keep the member.
- The e2e test stubs `CHECKOUT_RUNTIME` (identity and catalogue cache) and the ports; every other provider is the real merged list.
- F-1 to F-5 unchanged (see the L8 report).
