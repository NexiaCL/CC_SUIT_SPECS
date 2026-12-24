# Step 8 to 10 Report - recheck on the new base, documentation, lane gate (lane par4-c14)

- Date: 2026-12-23
- Change: pos-terminal-hint-heartbeat-client (P18); worktree `.factory-worktrees/par/c14/CC_SUIT_POS`, branch `par/c14`, base `824b20e`; commit of this session `579164b` (`src/hint/README.md`).
- The pure-code build, its scenario map (`2026-12-22-scenario-test-map.md`) and its mutation check were done on `par/p18` (base `6c923bb`). This report only rechecks them on the base of lane c14 and adds the documentation lines. No code of `src/hint` changed.

## Recheck of the scenario map on this base
Every test name of `2026-12-22-scenario-test-map.md` was looked up by script in `packages/sync-core/src/**/__tests__/*.ts` of this worktree: all present (the only name written with a format placeholder, `refuses a heartbeat interval of %s naming HEARTBEAT_INTERVAL_SECONDS`, is an `it.each` title). `src/hint`: 15 suites, 244 tests passed, 0 failed, 0 skipped (5.7 s). The whole `sync-core` unit project (79 suites, 1,066 tests) and the root steps of `verify:fast` are in the P14 report of this date (`pos-terminal-sync-up/reports/2026-12-23-step-12-unit-test-and-db-verification.md`); `tsc -p packages/sync-core/tsconfig.browser.json --noEmit` exits 0, which compiles `src/hint`.
Scenarios still OPEN in the map: all of `terminal-connectivity-status-ui`, the error text `fleet.config.error`, the `appliedCursor()` adapter, `chained: false` in the event-log adapter and the real bundle grep (section 4).

## Mutation recheck on this base (three of the four of the first report, by hand, file restored after each, `git diff --stat` empty)
| Rule changed | File | Result |
|---|---|---|
| pull trigger without the coalescing flag | `pull-trigger.ts` | killed: `gives at most 2 pulls for a burst of 3 hints in 100 ms with pulls of 300 ms` |
| constructor ignores the budget result | `config.ts` | killed: `refuses a poll of 9 s in LAN mode naming K4_POLL_SECONDS with a shortfall of 1, and accepts it in direct mode` |
| token appended to the socket URL | `cloud-socket-loop.ts` | killed: `opens with the token in the subprotocol and no query string in the url` |

## 8.2 and 8.3
- 8.2: no loading, retry or button state exists in this feature to cover: the spec of the chip says it has no click action and takes no focus, and the only visible error (`fleet.config.error`, task 4.6) belongs to section 4, which is open. The lane's unit tests run with Jest (`src/hint`, 244 tests) and the terminal's Vitest suite is green (53 files, 508 tests) without a test of this feature, because the feature files do not exist yet. N/A with that reason.
- 8.3: left open: the worktree has no Playwright configuration (`apps/terminal/playwright.config.*` and `e2e` do not exist), so `trace: 'off'` and `screenshot: 'only-on-failure'` cannot be checked. 8.1 (the specs) waits with the screens and the design rework.

## 9.1 Documentation
`packages/sync-core/src/hint/README.md` written: modes, the six states, the budget rule and defaults, backoff and clock offset, the ports and what each owner provides. The "short section in the terminal docs for the chip" waits with the chip (section 4): 9.1 stays open for that half.

## 9.2 Ports whose owners must provide something
- F-4 (K9 ingest has no browser CORS): the cloud gateway must allow the terminal origin for `POST /k9/v1/heartbeats` and the socket; not solved here.
- F-3, resolved by A-27: `TerminalConfig` gives `branchServerBaseUrl` and `gatewayUrl`; nothing more is asked of P04.
- F-1 and F-2, resolved by A-2 and A-3: P04 `createLanFetch` and P03 `appliedCursor()` over `ReplicaCursorState.appliedSeq` (the adapter is section 4).
- P04 `DeviceAuth` has no forced renewal: the adapter maps `forceRefresh` to `accessToken()` and the client backs off 30 s after a second 401 (the specified outcome).
- P17 literals (task 0.4): the six rows of D1 of P17 and D1a here agree word for word; the P23 parity test is the guard.

## 9.3 Differences with `design.md`
Recorded in the first report and in `design.md` D1 "Build differences" (clock port without `nowMs`, random port over `randomUnit`, reused P14 types, `forceRefresh`, async `appliedCursor()`, abort port). They touch no file of `contracts/` or `vendor/` (the ownership check lists 0 paths outside the lane). No new difference in this session. The orchestrator's confirmation required by the line is asked in the report to the orchestrator.

## 9.4 Inputs needed that no frozen contract provides (design D8) and what was done
| # | Input | Done |
|---|---|---|
| F-1 | LAN proof builder | Resolved by A-1, A-2: P04 `createLanFetch`; this change builds none (a scan test proves it) |
| F-2 | numeric applied feed sequence | Resolved by A-3: `appliedCursor()` port over `appliedSeq` |
| F-3 | URLs | Resolved by A-27 |
| F-4 | CORS of the K9 ingest | Open: noted in D4 and in 9.2, to be solved at the gateway |
| F-5 | propagation budget | Resolved by A-13: `propagationBudget` imported, vector file run by a test |
| F-6 | Ajv cannot run under the CSP | Hand-written validators, proven against Ajv in test code only (60 generated variants) |
| F-7 | owner of the terminal poll timer | This change (`poll-scheduler.ts`) |

## 10.1 Lane gate
`node scripts/check-lane-ownership.mjs L9 --base 824b20e` exits 0 (`2 paths checked, 0 outside`, the two README files; the P14 commit of this session was checked in the same run). `git status` clean, no untracked file.
## 10.2
Left open: `verify:fast` does not end green in a worktree because of the 2 known failing root suites (`workspaces`, `shared-files`); every other step was run and passed (P14 report of this date).
