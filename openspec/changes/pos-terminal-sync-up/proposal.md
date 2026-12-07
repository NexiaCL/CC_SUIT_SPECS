# POS terminal sync up (P14): upload queue client, ack levels, backoff with jitter, quarantine view, counter recovery, status display

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P14 of `architecture.md`. Roadmap increment 2.4 (sync up: sale, journal, till, idempotency, acknowledgement, status display; size L; acceptance "replay and kill tests of criterion 2"). Written late by the S-2 pass because group B did not produce it; it follows `spec-brief.md`.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.4.
- **Wave**: 3, lane L9, **first change of the lane** (order P14, P18, P06). Docker: none (it uses the conformance in-memory server of E5 and fake ports).
- **Size**: L.
- **Depends on** (`architecture.md` row P14): E5 `pos-sync-upload-contract`, P01 `pos-terminal-sale-domain`, P02 `pos-terminal-local-store-sqlite`. Also E4 `pos-terminal-store-contract`, E3 `pos-terminal-scaffold` (stub folders, `STATUS_SLOT`, route stub `sync-status`, i18n key `sync`) and P04 `pos-terminal-enrolment-and-identity` (`createLanFetch`, `DeviceAuth`), which the row implies through E5, P01 and P02.
- **Depended on by**: P18 (reads `QueueStatus`), P19 (reads the quarantine list, the sync event names and links to the quarantine route), P09 (the close label `ATTENTION` points at the quarantine view), P23 (R-3 chaos run, criterion 2 full run), P24 and P09 indirectly (their entries travel through this client).
- **Frozen inputs** (consumed, never edited here):
  - `openspec/changes/pos-sync-upload-contract` (E5): design D1 (headers `X-Sync-Api-Version`, `X-Sync-Max-Api-Version`, 426), D2 (routes 1 to 4: `uploadBatch`, `queryUploadStatus`, `getHighWaterMark`, `confirmGaps`; routes 5 to 9 are not used here), D3 (`CallerContext`), D4 (kinds, key string, `UploadItem`), D5 (answers `ACCEPTED`, `ALREADY_KNOWN`, `ACCEPTED_WITH_GAP`, `REJECTED`, nine reject codes, ack level wire names), D6 (status query, level-1 semantics), D7 (quarantine reason regex, 20 strings), D8 (high-water mark, counter recovery, gap confirmation table), D10 (limits, `RETRY_CLASS`, backoff constants), D11 (error codes); `src/contract` exports `keyString`, `parseKeyString`, `SYNC_KINDS`, `REJECT_CODES`, `ackLevelToWire`, `ackLevelFromWire`, `RETRY_POLICY`, `retryCeilingMs`, `classifyHttpOutcome`, `parseQuarantineReason`; `contracts/sync-v1/routes.json` and `schemas/*.schema.json` (read in tests only); `@cc-suit/sync-core/conformance` (`createInMemorySyncServer`, `createChaosTransport`, `CONFORMANCE_TEST_IDS`).
  - `openspec/changes/pos-terminal-store-contract` (E4): `LocalStore.transaction`, `UploadQueueRepository` (`claimBatch`, `markAcknowledged`, `scheduleRetry`, `quarantine`, `releaseInFlight`, `purgeAcknowledged`, `list` with `ackLevel` and its order, `counts()`, `oldestPendingAt()`), `SaleRepository` (`getSequenceState`, `findByKey`), `EventLogRepository.append`, `canonicalJson`, `Sha256Hex`, `createInMemoryStore` with `reopen`, ports `HttpPort`, `ClockPort`, `SecureRandomPort`.
  - `openspec/changes/pos-terminal-scaffold` (E3): folder `packages/sync-core/src/client/` (stub), `apps/terminal/src/app/features/sync-status/` (providers and routes stubs), token `STATUS_SLOT`, i18n top-level key `sync`, lane check `L9`.
  - `openspec/changes/pos-terminal-sale-domain` (P01): `saleKeyString`, `recoverSequenceFloor(store, deps, terminalId, highWaterMark)` (one transaction: `raiseSequenceFloor` plus the event `sale.sequence.recovered`), `evaluatePermission`, permission `report.sync`, `OperatorContext` and `NO_OPERATOR_CONTEXT`.
  - `openspec/changes/pos-terminal-enrolment-and-identity` (P04): `createLanFetch`, `DeviceAuth` (`cloudHeaders`, `lanHeaders`, `recoverLanAuth`, `state`), amendment A-2. This change builds no LAN proof and calls no key registration.
  - `openspec/changes/pos-branch-server-sync-relay` (P15) and `openspec/changes/pos-sync-ingest-service` (P12): the receivers; read for routes, ack level 1 at the branch and level 2 at the cloud. Not imported.
  - `docs/pos-platform/02-technical-architecture.md` sections 6.2, 6.3, 6.5, 6.8, 6.9, 6.10; `docs/pos-platform/04-roadmap.md` increment 2.4; `s1-review.md` amendments A-1, A-2, A-7, A-8, A-12.
- **Owned paths** (lane L9, `parallel-plan.md` section 6, P14 part only): `packages/sync-core/src/client/**`, `apps/terminal/src/app/features/sync-status/**`, and the i18n top-level key `sync` (`sync.*`) in `apps/terminal/src/assets/i18n/{es-CL,en}.json`. `packages/sync-core/src/hint/**` is P18's, `packages/pos-core/src/operators/**` is P06's. No other path is written. The barrel `packages/sync-core/src/index.ts` already exports `./client` (E3 created it) and is not edited.

## Why

Exactly-once sales (risk R-3, acceptance criterion 2 of increment 2) cross three hops built by three lanes. E5 fixed the wire and a conformance suite for the receivers. Nothing yet sends a sale: the terminal has a queue (E4, P01 enqueues into it) and no client that drains it. Without this change a completed sale stays on the terminal forever, a restored terminal cannot find out that its counter went back (R-9), a rejected record has no owner, and the cashier cannot see whether the store is behind.

## What Changes

- **Upload client** in `packages/sync-core/src/client/` (browser-safe: no `node:*`, no Ajv, no timers of its own, every dependency a port): claim a batch in sequence order, build E5 `UploadItem`s from queue entries without changing a key or a body, post to the branch server (LAN, through P04 `createLanFetch`) or, in a store without one, straight to the cloud sync service with the device access token, and act on each per-key answer (accepted and already-known acknowledge at the level given, rejected quarantines with `<origin>:<CODE>`, accepted-with-gap triggers the gap confirmation).
- **Ack level 1 to 2**: entries at level 1 are never uploaded again; they are polled with the status query (route 2) on `scheduleRetry` times (30 s default) until level 2, or quarantined as `CLOUD:<code>` when the cloud refused them.
- **Backoff with full jitter** from `RETRY_POLICY` (1,000 ms base, factor 2, cap 300,000 ms, reset on any processed answer), drawn from `SecureRandomPort`; whole-request failures follow the E5 retry classes (`TRANSIENT`, `REFRESH`, `HOLD`, `DEFECT`).
- **426 `UNSUPPORTED_API_VERSION`**: uploading stops, the state is `UPDATE_REQUIRED`, selling and queueing go on, nothing is quarantined, and a light probe resumes the upload when the receiver is upgraded (R-4).
- **Counter recovery**: before the first upload of a session and after every reconnection the client asks the high-water mark (route 3) with its local last sequence; when the mark is higher it calls P01 `recoverSequenceFloor` (floor raised and the event-log record written in one transaction). Open gaps listed by the receiver are answered with route 4 from local facts.
- **Entry points** `startSyncUp(deps)` returning a handle with `drainOnce()`, `kick()`, `stop()`, `status()`, `subscribe()`, and the `QueueStatus` port that P18 reads (`snapshot()` returns `{depth, oldestAgeSeconds}`).
- **Terminal feature `sync-status`**: a component in `STATUS_SLOT` (queue depth, oldest age, awaiting-cloud count, last success time, state `OK`, `BEHIND`, `BLOCKED`, `UPDATE_REQUIRED`), the route `sync-status` (summary) and `sync-status/quarantine` (the quarantine view for a supervisor: list, reason in plain words, no editing, no re-send, an "export entry" text for support), providers that start and stop the client, es-CL and en text under `sync.*`, keyboard-first and `aria-live` state announcements.
- **Event-log entries** written by the client (local diagnostics, not uploaded): `SYNC_UPLOAD_STATE_CHANGED`, `SYNC_ENTRY_QUARANTINED`, `SYNC_UPDATE_REQUIRED`, `SYNC_UPLOAD_DEFECT`, `SYNC_GAP_CONFIRMED`, `SYNC_LEVEL1_UNKNOWN`. P18 writes `CONNECTIVITY_CHANGED`, P01 writes `sale.sequence.recovered`.
- **Tests**: unit tests with fake ports, hand-written response validators proved against the E5 schemas (Ajv in test code only), the chaos run of the E5 transport faults against this client (R-3), the 200 offline sales count (criterion 2, unit level), the kill sweep at every port call, version skew (R-4), a privacy scan, and a Playwright spec written for wave 6.

Out of scope: any receiver (P12, P15), the recall and suspended-sale routes 5 to 9 (P08 owns that client), the hint, heartbeat and poll timer (P18), the signing journal and till producers (P24, P09 call `recordUploadedEvent`), operators (P06), re-sending or editing a quarantined record (E4 and E5 give no such operation, see design D9), the full 200-sale end-to-end run (P23), failover of the upload target when the branch server is down (default: none, OQ-P14-4).

## Capabilities

### New Capabilities

- `sync-upload-drain`: claim, item building, per-key answers, ordering, durability, lifecycle (start, stop, kill recovery).
- `sync-backoff-and-failure-handling`: retry classes, jitter, authentication refresh, defect and contract errors, 426 hold (R-4).
- `sync-ack-level-polling`: level 1 to level 2 status polling, cloud rejection, purge after retention.
- `sync-counter-and-gap-recovery`: high-water mark at start and reconnection, counter recovery, gap confirmation.
- `sync-status-and-queue-port`: status computation, the `QueueStatus` port, the event-log entries, the client handle.
- `sync-status-display`: the `STATUS_SLOT` component, summary route, i18n, accessibility.
- `sync-quarantine-view`: the supervisor list, reasons, export text, no resolve-by-editing.
- `sync-exactly-once-verification`: chaos run (R-3), 200 offline sales (criterion 2), kill sweep, two hops, skew (R-4), privacy.

### Modified Capabilities

None.

## Impact

- No dependency is added. The browser profile of `sync-core` (`tsconfig.browser.json`) must compile `src/client`; tests under `src/client/__tests__/` are excluded from it because they import the conformance suite (outside `src/`).
- No table is created and no migration is added (the queue is E4's, its SQLite code is P02's).
- The 20-second price budget is not touched. The upload path adds no request to the K4 feed.
- Tax and SII statements: none. No document, folio or fiscal rule is read or written here.
- Security: no secret in logs, no body in logs or events, no card data (the client never opens a tender), the device key is never touched (P04 signs).

## Open questions (defaults in `design.md`)

OQ-P14-1 thresholds of `BEHIND`; OQ-P14-2 retention of acknowledged entries; OQ-P14-3 cloud sync base URL (resolved by amendment A-27: `TerminalConfig.cloudSyncBaseUrl` of P04); OQ-P14-4 no failover to the cloud when a branch server exists but is down; OQ-P14-5 no retry of quarantined records; OQ-P14-6 a level-1 entry the branch no longer knows; OQ-P14-7 how a new sale wakes the drain loop; OQ-P14-8 `createdAt` of an item; OQ-P14-9 who may open the quarantine view; OQ-P14-10 the 426 probe schedule; OQ-P14-11 the shape of `StatusSlot`; OQ-P14-12 gap numbers per cycle.
