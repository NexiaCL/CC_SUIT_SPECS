# Steps 13 to 15 Report - curl shim, Playwright N/A, documentation (lane par4-c14)

- Date: 2026-12-23
- Change: pos-terminal-sync-up (P14); worktree `.factory-worktrees/par/c14/CC_SUIT_POS`, branch `par/c14`, base `824b20e`.

## 13.1 Manual endpoint testing: N/A for the change, shim run instead
This change adds no HTTP server and no route; it is the client of the four routes of `sync-v1` that P12 and P15 implement (real HTTP against them is P23's).

Run done: a throw-away script kept outside the repository (bundled with the repo's `esbuild`, no file written under the checkout) starts a loopback HTTP server on `127.0.0.1:18741` (port from the environment variable `SHIM_PORT`, default 18741) over the E5 in-memory cloud receiver through the test adapter, then runs the real `startSyncUp` over node `fetch` against it with the fake clock: 3 sales of P01 were sold and uploaded. Result: `{"pending":0,"inFlight":0,"awaitingCloud":0,"quarantined":0,"acknowledged":3}`. The client's own requests, as the shim saw them (token replaced):

```
GET  /sync/v1/terminals/10000000-0000-4000-8000-000000000001/high-water-mark?localLastSequence=0
     x-sync-api-version: 1 | authorization: <redacted> | accept: */* | host: 127.0.0.1:18741
POST /sync/v1/uploads
     x-sync-api-version: 1 | content-type: application/json | authorization: <redacted> | content-length: 4530
```

The client against a cloud target uses routes 3 and 1 only (route 2 polls level 1 entries of a branch, route 4 runs when the mark lists gaps), so the four shapes were then observed with `curl -i` against the same shim (headers `X-Sync-Api-Version: 1`, `Authorization: Bearer <redacted>`; the bodies are the vendored examples of `contracts/sync-v1/examples/`):

| Route | Request | Answer |
|---|---|---|
| 1 `POST /sync/v1/uploads` | `upload-request.valid-1.json` | 200, `content-type: application/json`, body with `receiver: CLOUD` and one answer per item (the example hashes are not real, so the answers are `REJECTED`: the shape is what was checked) |
| 2 `POST /sync/v1/uploads/status` | `status-request.valid-1.json` | 200, `answers[0] = {state: KNOWN, ackLevel: CLOUD_ACKNOWLEDGED}` |
| 3 `GET /sync/v1/terminals/{id}/high-water-mark?localLastSequence=3` | none | 200, `highWaterMark: 3, acceptedSales: 3, openGapCount: 0` |
| 4 `POST /sync/v1/terminals/{id}/gap-confirmations` | `gap-confirmation-request.valid-1.json` | 200, outcomes `NOT_A_GAP` for sequences 4 and 5 |

Response headers seen by `curl -i`: `content-type: application/json`, `Date`, `Connection`, `Keep-Alive`, `Transfer-Encoding` (the shim forwards `x-sync-api-version` and `retry-after` when the receiver sets them; none was set). The shim process (PID 51106) was stopped by PID; `curl` to the port then failed (closed). The script and its bundle are in the lane scratch folder, not in the repository.

## 14 Playwright: N/A in this lane
No lane runs Playwright before wave 6 (`parallel-plan.md` section 1), and the worktree has no Playwright configuration (`apps/terminal` has no `playwright.config.*` and no `e2e` folder). The spec of task 10.7 is not written (it is a screen line and waits for the design rework), so 14.1 (which says it is "written and committed") stays open; so do 14.2 (the component tests of section 10 that cover loading, error and disabled states do not exist yet) and 14.3 (no configuration exists to check `trace: 'off'` and `screenshot: 'only-on-failure'`). The planned run is wave 6, after the screens.

## 15.2 Ports whose owners must provide something
- P04: `DEVICE_AUTH` and `HTTP_FETCH` tokens (found in `apps/terminal/src/app/features/enrolment/device-auth.token.ts`), `createLanFetch`, `DeviceAuth.cloudHeaders()` and `loadTerminalConfig` with `branchServerBaseUrl` and `cloudSyncBaseUrl` (A-27). The client declares the minimal `cloudHeaders` shape itself (`createCloudFetch`), so sync-core never imports pos-core.
- P01: `recoverSequenceFloor` (exported; one integration test runs it over `createInMemoryStore`; its answer is a union with `raised` and the port only needs `{raised}`).
- E3: `STATUS_SLOT` and the `StatusSlot {id, component, errorLabel?}` shape (read from `apps/terminal/src/app/core/status-slot.ts`; the E3 spec names the token, not the interface).
- E4: the A-26 queue facts (checked by `store-facts.test.ts`, 4 assertions, all pass) and `UploadListOptions.afterEntryId`, which `pageByEnqueuedAt` uses.
- E5: `fullJitterDelayMs`, `RETRY_POLICY`, `classifyHttpOutcome`, `parseQuarantineReason` are imported by the client and by P18 (`src/hint/backoff.ts` imports from `src/contract`, not from the client); `createChaosTransport` is not in the `@cc-suit/sync-core/conformance` barrel, the tests import it by relative path.
- P18: reads `queueStatus.snapshot()` (synchronous, no store read).
- P19: the six event names (`SYNC_UPLOAD_STATE_CHANGED`, `SYNC_ENTRY_QUARANTINED`, `SYNC_UPDATE_REQUIRED`, `SYNC_UPLOAD_DEFECT`, `SYNC_GAP_CONFIRMED`, `SYNC_LEVEL1_UNKNOWN`) and the route `/sync-status/quarantine` (a screen, open).
- P09: a quarantined entry cannot be resolved on the terminal in v1; the close label `ATTENTION` should point to a support case with the exported text (finding F-6). P09 is not edited by this change: pending reword for the orchestrator.

## 15.3 Differences with `design.md`
No new difference was found in this session (it only added the README, the verification and the reports). The differences of the build sessions are in `2026-12-22-p14-build-findings.md` (spec edits first, section "Design differences found by the build" and "Sections 8 and 9"): the mark check does not reset the failure counters, the `81 characters` key text holds for a 2-digit sequence, the first status reads the identity, the receiver adapter answers in request order and the test support files import nothing from `conformance/`. None of them touches `contracts/sync-v1` or `vendor/**` (the ownership check lists 0 paths outside the lane; only OpenSpec artifacts of this change and files of `src/client` changed). The gate says to continue after the orchestrator confirms that; that confirmation is asked in the report to the orchestrator.

## 15.4 Findings F-1 to F-10 and what was done
| # | State |
|---|---|
| F-1 | Resolved by A-26; relied on; task 0.4 asserts the four facts (pass) |
| F-2 | No `HttpPort` over the E5 server: a test-only adapter (`__tests__/support/receiver-http.ts`), not bundled (a test guards it) |
| F-3 | Resolved by A-27; `loadTerminalConfig` members; the terminal side (providers) is section 10, open |
| F-4 | `StatusSlot` read from the E3 stub (OQ-P14-11); the registration is section 10, open |
| F-5 | No re-send and no way out of quarantine: not offered (OQ-P14-5); level 1 entries the branch lost are only reported (OQ-P14-6, `SYNC_LEVEL1_UNKNOWN` after 10 polls) |
| F-6 | Pending reword in P09 (see 15.2) |
| F-7 | A 5 s idle poll plus `kick()`; no change notification from E4 (OQ-P14-7); tested ("a new sale is picked up by the idle poll within 5.5 s") |
| F-8 | Deleted by A-25 (the client imports `fullJitterDelayMs`, a static test guards it) |
| F-9 | `EventLogRepository.append` input is `NewEventLogEntry {eventId, type, at, payload, chained}`, same shape as P01; used with `chained: false` |
| F-10 | `QueueStatus.snapshot()` is synchronous from a cache (tested: 1,000 reads make 0 store calls) |

## 15.5 Residual risks for P23
1. R-9: a restored terminal that completes a draft with an old number before its first connection: the receiver rejects it as `UUID_MISMATCH` (HIGH alert) and the entry is quarantined; blocking the start of a sale until the first check would break offline-first and is not done (test: `quarantines the residual case`).
2. OQ-P14-6: a level 1 entry that the branch lost stays at level 1, is reported once as `SYNC_LEVEL1_UNKNOWN` and polled forever; there is no re-upload route in E4/E5.
3. The 200-sale run through real SQLite, real HTTP and Docker; the unit suite uses the in-memory store and the in-memory receiver (kill sweep of 69 and 160 port calls, chaos 20 seeds of each receiver).
4. The bundle (`terminal:build`, `check:terminal-build`, task 10.8) was not built here: no Ajv and no `receiver-http` text in the bundle is checked by the browser-profile compile and the source guards only.

## 15.1 README
`packages/sync-core/src/client/README.md` written (commit `47f7de0`). The README of the `sync-status` feature (chip, summary, quarantine view) waits with the screens; the line stays open.
