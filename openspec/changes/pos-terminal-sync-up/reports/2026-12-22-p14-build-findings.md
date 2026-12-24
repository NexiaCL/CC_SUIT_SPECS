# P14 build findings (lane par-p14, sections 0 to 9)

## 0.3 Inputs confirmed (worktree `par/p14`, base `077741f`)

| Input | Found | Difference and handling |
|---|---|---|
| E5 `src/contract` exports | `keyString`, `parseKeyString`, `SYNC_KINDS`, `REJECT_CODES`, `ackLevelToWire`, `ackLevelFromWire`, `RETRY_POLICY`, `retryCeilingMs`, `fullJitterDelayMs`, `classifyHttpOutcome`, `parseQuarantineReason`, `quarantineReason`, `SYNC_LIMITS`, `ERROR_CODES`, `UUID_V4`, `ISO_TIMESTAMP` | none |
| `@cc-suit/sync-core/conformance` | `createInMemorySyncServer` is exported; **`createChaosTransport` is not** (it lives in `conformance/chaos-transport.ts`, absent from the barrel) | tests import it by relative path (`../../../conformance/chaos-transport`); the conformance folder is not edited |
| E4 `LocalStore`, queue, sale, event log | as D1; `EventLogRepository.append` input is `NewEventLogEntry {eventId, type, at, payload, chained}` (F-9 confirmed, same shape as P01) | none |
| E4 `UploadListOptions` | has `afterEntryId` (exclusive tie-break after `afterEnqueuedAt`) | D7 and task 6.4 assumed it did not; `pageByEnqueuedAt` is built on the real cursor (see "Spec edits") |
| P01 `recoverSequenceFloor` | returns `{raised:false,lastSequence} \| {raised:true,from,to}`, not `{raised, from, to}` | the port `SequenceRecoveryPort.recover` returns `{raised: boolean}`, which the union satisfies |
| P04 `createLanFetch`, `DeviceAuth`, `loadTerminalConfig` | in `packages/pos-core/src/identity/` (`lan.ts`, `device-auth.ts`, `config.ts`); tokens `DEVICE_AUTH` and `HTTP_FETCH` in `apps/terminal/src/app/features/enrolment/device-auth.token.ts`; `DeviceAuth.cloudHeaders()` answers `{ok:true,value:{Authorization}} \| {ok:false,state}` | `createCloudFetch` declares the minimal `cloudHeaders` shape itself (sync-core never imports pos-core) |
| E3 `STATUS_SLOT` | `apps/terminal/src/app/core/status-slot.ts`: `StatusSlot {id, component, errorLabel?}` | section 10 is out of this session |
| `HttpPort` | `AbortSignalLike` signal member is optional in `HttpRequestInit`; the client's `AbortHandle.signal` is always set | none |

## 0.4 A-26 facts

`src/client/__tests__/store-facts.test.ts`: 4 assertions, all pass against `createInMemoryStore` (no stop needed).

## Spec edits made first (CLAUDE.md section 7)

See the end of the report for the list as the build goes on.

## 5.6 Skew table (R-4): the 7 scenarios of `sync-backoff-and-failure-handling`

Test file `packages/sync-core/src/client/__tests__/failures.test.ts`, describe `version skew holds the upload (R-4)` (and one in the header requirement, see 9.7).

| Scenario | Test name |
|---|---|
| 426 on upload | a 426 on upload holds: UPDATE_REQUIRED, entries untouched, one event, nothing at the receiver |
| Selling continues | selling continues: more entries queue, no upload is sent and the depth is 15 |
| Probe only | while held, the only traffic is a probe to route 3 on the backoff schedule (at most 300,000 ms apart) |
| Receiver upgraded | resumes after the receiver is upgraded: the entries are sent once and the state change is written |
| 426 that excludes version 1 | a 426 that excludes version 1 keeps the state while the probe keeps answering 426 |
| Newer receiver that still speaks 1 | ignores X-Sync-Max-Api-Version above 1 and unknown members of a 200 answer |
| Header on every request | `counter.test.ts`: puts the version header and the api version on every route of a run (R-4) (routes 1, 2, 3 and 4 in one run) |

## Design differences found by the build (all recorded in the artifacts first)

- The mark check (route 3) does not reset the failure counters by itself: an upload that fails again while the mark check works must keep growing its backoff, so the counters go back to 0 after a processed upload or after a cycle that ended with nothing failing (`recordSuccess`). The 426 probe is the mark check (it lifts the hold at once). Spec text of the backoff requirement ("reset after any processed answer of any route") is kept for uploads and for a clean cycle.

## Sections 8 and 9 (second session of lane par-p14)

Spec and design edits made first (CLAUDE.md section 7):

- `sync-status-and-queue-port`: the "81-character key string" holds for a 2-digit sequence only (the key is 79 characters plus the digits); the scenario now says so (test uses sequence 42). The idle-cadence scenario now says "no request after the mark check of the first cycle" (the first cycle asks route 3 once, D8).
- `sync-upload-drain`, no identity: the first status now reads the identity, so the state is `BLOCKED` from the start and no state-change event (a store write) is written; code change in `startSyncUp` (`state.noIdentity` set before the first status). The test failed first (an `eventLog.append`), then passed.
- D13 and `sync-exactly-once-verification`: (1) the adapter returns the answers of an upload in the order of the client's request (a reordered batch changed what the receiver saw, not the exchange); without it the real client refuses every reordered batch and never progresses (the first chaos run, 0 of 200 acknowledged after 2,000 requests); (2) the E5 guard `conformance/mutants/outside-src.test.ts` forbids a non-`.test.ts` file under `src` to import `conformance/` and any file under `src` to name `createInMemorySyncServer`, and the browser profile (`tsconfig.browser.json`, run by `src/contract/browser-boundary`) compiles every `src` file not named `*.test.ts` or `*test-support.ts`: the support files import nothing from `conformance/`, `pos-core` or `node:*` (receiver built by the test file with `createInMemoryUnderTest`; `routes.json` mirrored as a table that the adapter test compares with the file; the P01 sale helpers live in `sales.test-support.ts`, the world in `world.test-support.ts`).

Differences found by the build:

- 8.x: most of the section-8 code already existed from the earlier commit; the tests of 8.1 to 8.6 passed on first run except the no-identity case (above). No code was broken to fake a red step.
- 9.5: the dry run counts 69 port calls (cloud) and 160 (branch) for 20 sales that arrive in 4 waves of 5, not 20 sales at once (a single batch gives 37 calls, below the 40 of the spec). Mutation check: applying the answers without a transaction makes the sweep fail on 16 runs of each role.
- 9.3: sales arrive in 40 waves of 5, each wave followed by a cycle 300,001 ms later, so that every seed makes enough upload calls (seed 1 draws no duplicate in its first 12 calls). The run step moves the fake clock to the armed timer and awaits `drainOnce()` (a timer-driven step raced the 30,000 ms request timer).
- Exact event type list "during the whole verification suite": Jest isolates modules per file, so `events.test.ts` produces all 6 types and asserts the set, and the privacy run asserts every type it sees is one of `SYNC_EVENT_TYPES`.
