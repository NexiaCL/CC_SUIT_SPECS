# Capability: sync-upload-drain

The drain loop of the terminal upload client: claim, item building, request, per-key answers, ordering, durability, lifecycle. `packages/sync-core/src/client/{sync-up,drain,items,transport,validators}.ts`. Design D1 to D5. All tests use fake ports, a fake clock and the E5 in-memory receiver through the test adapter of design D13. Keys in examples: terminal `T1` is `10000000-0000-4000-8000-000000000001`.

## ADDED Requirements

### Requirement: Entry points and lifecycle
`startSyncUp(deps)` SHALL call `releaseInFlight()` once, compute a first status, run a first cycle and arm the idle timer, and SHALL return a handle with `drainOnce`, `kick`, `stop`, `status`, `subscribe`, `queueStatus` and `quarantine`. It SHALL NOT throw for a store, network or contract error (they become status and events). `drainOnce` SHALL run exactly one cycle and SHALL share the promise of a cycle already running. `stop()` SHALL be idempotent, SHALL abort the request in flight, clear the timer, wait for the running cycle to reach a point between two store calls and resolve; after it resolves no store, http or timer call SHALL be made.

#### Scenario: Crash recovery at start
- **WHEN** the store holds 3 `IN_FLIGHT` entries with `attempts` 2 and `startSyncUp` runs
- **THEN** `releaseInFlight()` SHALL have been called once before the first claim, the entries SHALL be claimed again with `attempts` still 2, and the receiver SHALL answer them once each

#### Scenario: Single flight
- **WHEN** `drainOnce()` is called 50 times at the same moment on a queue of 10 entries
- **THEN** exactly one request SHALL reach the receiver, all 50 promises SHALL resolve to the same `DrainResult`, and `claimBatch` SHALL have been called once

#### Scenario: Stop during a request
- **WHEN** `stop()` is called while the fake fetch has not answered
- **THEN** the abort signal SHALL fire, `stop()` SHALL resolve, no store write SHALL happen afterwards, the 10 claimed entries SHALL stay `IN_FLIGHT` (the next start releases them), and a later `drainOnce()` SHALL resolve `STOPPED` without a call

#### Scenario: Stop twice
- **WHEN** `stop()` is called twice
- **THEN** both calls SHALL resolve and the second SHALL do nothing

#### Scenario: No identity
- **WHEN** `identity()` returns null at the start of a cycle
- **THEN** the cycle SHALL resolve `IDLE`, no request and no store write SHALL happen (the first status already reads the identity, so the state is `BLOCKED` from the start and no state-change event is written), and the status reasons SHALL contain `AUTH`

#### Scenario: A new sale is picked up by the idle poll
- **WHEN** the client is idle, a sale is enqueued, and the fake clock advances 5,500 ms
- **THEN** a request carrying that sale SHALL have been sent

### Requirement: Target selection
Each cycle SHALL read `endpoints()` and choose the target: the branch server when `branchBaseUrl` is set (through `fetchBranch`), otherwise the cloud sync service when `cloudBaseUrl` is set (through `fetchCloud`), otherwise a `BLOCKED` status with reason `CONFIG` and no request. A terminal with a branch server SHALL NOT upload to the cloud when the branch server is unreachable (OQ-P14-4).

#### Scenario: Branch server set
- **WHEN** both base URLs are set
- **THEN** the request URL SHALL start with the branch base URL and `fetchCloud` SHALL not be called

#### Scenario: Store without a branch server
- **WHEN** `branchBaseUrl` is null and `cloudBaseUrl` is set
- **THEN** the request SHALL go through `fetchCloud` to `<cloudBaseUrl>/sync/v1/uploads` and the receiver role SHALL be `CLOUD`

#### Scenario: Nothing configured
- **WHEN** both base URLs are null
- **THEN** no request SHALL be sent, the status SHALL be `BLOCKED` with reason `CONFIG` and the queue SHALL be unchanged

#### Scenario: Branch down does not fail over
- **WHEN** the branch fetch fails with a network error and `cloudBaseUrl` is also set
- **THEN** `fetchCloud` SHALL not be called and the entries SHALL return to `PENDING` with a retry time

### Requirement: Claim, order and head rule
Before each claim the client SHALL read `list('PENDING', {limit: 1, ackLevel: 0})`. If there is no entry the upload phase SHALL end. If the head has a `nextRetryAt` after now the phase SHALL end with outcome `BACKOFF` and `nextWakeMs` equal to the head's time, even though `claimBatch` would return later entries. Otherwise it SHALL call `claimBatch({now, limit})` with `limit = min(100, X-Sync-Max-Batch-Items last seen)` and SHALL send the claimed entries in the order returned (`enqueuedAt` ascending, ties by `entryId`).

#### Scenario: Items in sequence order
- **WHEN** 5 `SALE` entries with sequences 1 to 5 were enqueued in that order and a cycle runs
- **THEN** the request `items` SHALL be sequences 1, 2, 3, 4, 5

#### Scenario: Failed head stops the queue
- **WHEN** entry 1 has `nextRetryAt` 30 s in the future and entries 2 and 3 are due
- **THEN** the cycle SHALL send nothing, SHALL resolve `BACKOFF` with `nextWakeMs` 30,000, and `claimBatch` SHALL not have been called

#### Scenario: Batch limit
- **WHEN** 250 entries are due and the receiver advertises no limit
- **THEN** the first request SHALL carry 100 items, the second 100, the third 50, in order, and the cycle SHALL resolve `PROGRESS` until the third answer

#### Scenario: Advertised limit lowers the batch
- **WHEN** a response carries `X-Sync-Max-Batch-Items: 40`
- **THEN** the next claim SHALL use `limit` 40, and a value above 100 SHALL never raise it above 100

#### Scenario: Request size limit
- **WHEN** 30 entries of about 60,000 bytes each are claimed
- **THEN** no request body SHALL exceed 1,048,576 bytes, the entries SHALL be split into requests in order, and every item SHALL be sent once

#### Scenario: Payload too large answered by the receiver
- **WHEN** a request of 8 items answers 413
- **THEN** the chunk SHALL be split in half and resent at once (4 and 4), and no entry SHALL be quarantined

### Requirement: Items are built without changing keys or bodies
An `UploadItem` SHALL be built from the entry: `kind` and `key` from `parseKeyString(entry.idempotencyKey)` (the entry `kind` SHALL equal it), `createdAt` equal to `entry.enqueuedAt`, `body` equal to the stored body, and `bodySha256` equal to `sha256(canonicalJson(body))`. The request SHALL be `{apiVersion: "1", batchId, storeId, items}` with `batchId` from `SecureRandomPort.uuid()` and `storeId` from the identity, header `X-Sync-Api-Version: 1`, to `POST {base}/sync/v1/uploads`. The client SHALL NOT create a key, edit a body or send an entry at level 1 or 2.

#### Scenario: Golden item
- **WHEN** the entry has key `SALE:<T1>:42:00000000-0000-4000-8000-000000000042` and a body of 2 members
- **THEN** the item SHALL have `kind` `SALE`, key `{terminalId: <T1>, sequence: 42, uuid: 00000000-0000-4000-8000-000000000042}`, `bodySha256` equal to the 64-hex hash of `canonicalJson(body)`, and a body that is deeply equal to the stored body

#### Scenario: Key string vectors
- **WHEN** the key vectors of `contracts/sync-v1/vectors/keys.json` are parsed into items
- **THEN** every vector SHALL give the kind and parts the file lists

#### Scenario: Resend uses a new batch id and the same keys
- **WHEN** a request is lost and the same entries are sent again
- **THEN** the second request SHALL carry a different `batchId` and items equal to the first request's items

#### Scenario: Level 1 entries never go through route 1
- **WHEN** the queue holds 3 entries at level 1 and 2 at level 0
- **THEN** the request SHALL contain the 2 level-0 entries only

#### Scenario: Kind disagrees with the key
- **WHEN** an entry has kind `TILL_EVENT` and a key string that starts with `SALE:`
- **THEN** it SHALL be quarantined with reason `LOCAL:BODY_INVALID` and SHALL not be sent

### Requirement: Local checks before sending
An entry whose canonical body is longer than 262,144 UTF-8 bytes SHALL be quarantined with reason `LOCAL:ITEM_TOO_LARGE`. An entry whose body cannot be canonicalised, is not a JSON object, or whose key does not parse SHALL be quarantined with reason `LOCAL:BODY_INVALID`. In both cases the quarantine and the event `SYNC_ENTRY_QUARANTINED` SHALL be written in one transaction, the entry SHALL not leave the terminal, and the other entries of the batch SHALL be sent.

#### Scenario: Body of 262,144 bytes
- **WHEN** an entry body canonicalises to exactly 262,144 bytes
- **THEN** it SHALL be sent

#### Scenario: Body of 262,145 bytes
- **WHEN** an entry body canonicalises to 262,145 bytes
- **THEN** it SHALL be quarantined with `LOCAL:ITEM_TOO_LARGE`, one event `SYNC_ENTRY_QUARANTINED` SHALL exist, and the next entry SHALL be sent in the same request

#### Scenario: Multi-byte characters count as bytes
- **WHEN** a body holds 100,000 characters of 3 UTF-8 bytes each
- **THEN** the size SHALL be computed as 300,000 plus the structure and the entry SHALL be quarantined

#### Scenario: Not an object
- **WHEN** an entry body is the JSON array `[1]`
- **THEN** it SHALL be quarantined with `LOCAL:BODY_INVALID`

#### Scenario: Quarantine reason is valid
- **WHEN** any local quarantine happens
- **THEN** the reason SHALL match the E5 regex of `parseQuarantineReason`

### Requirement: Per-key answers are applied atomically
A 200 response SHALL be parsed by a closed hand-written validator (unknown response members ignored) and checked as a whole before any write: `apiVersion` `"1"`, `batchId` equal to the request's, `answers` of the same length as `items`, and for every index the same `kind` and `key`, `status` and `ackLevel` inside their enums, a `REJECTED` answer with a code of `REJECT_CODES`, a non-rejected answer with a level above `NOT_ACKNOWLEDGED`. If the check passes, one `store.transaction` SHALL apply every answer: `ACCEPTED` and `ALREADY_KNOWN` call `markAcknowledged(entryId, ackLevelFromWire(ackLevel), at)`; `ACCEPTED_WITH_GAP` does the same and marks the gaps dirty; `REJECTED` calls `quarantine(entryId, "<receiver>:<code>", at)` and appends `SYNC_ENTRY_QUARANTINED` in the same transaction. If the check fails, nothing SHALL be applied (capability `sync-backoff-and-failure-handling`).

#### Scenario: Accepted at the cloud
- **WHEN** a cloud receiver answers 3 items `ACCEPTED` at `CLOUD_ACKNOWLEDGED`
- **THEN** the 3 entries SHALL be at level 2 and `PENDING`, `acknowledgedAt` SHALL be the time of the call, and `counts()` SHALL report `acknowledged` 3

#### Scenario: Accepted at the branch
- **WHEN** a branch receiver answers 3 items `ACCEPTED` at `BRANCH_ACKNOWLEDGED`
- **THEN** the 3 entries SHALL be at level 1 and `PENDING`, `counts()` SHALL report `awaitingCloud` 3 and `pending` 0, and a following cycle SHALL not send them through route 1

#### Scenario: Already known at a higher level
- **WHEN** a branch answers `ALREADY_KNOWN` at `CLOUD_ACKNOWLEDGED` for an entry claimed at level 0
- **THEN** the entry SHALL be at level 2

#### Scenario: Rejected is quarantined with the receiver as origin
- **WHEN** a cloud receiver answers one of 5 items `REJECTED` with code `VALIDATION_FAILED`
- **THEN** that entry SHALL be `QUARANTINED` with reason `CLOUD:VALIDATION_FAILED`, the other 4 SHALL be acknowledged, one `SYNC_ENTRY_QUARANTINED` event SHALL exist with the key string, and the queue SHALL continue with the next entry in the same cycle

#### Scenario: Each reject code
- **WHEN** a receiver answers one item for each of the 9 codes of `REJECT_CODES`
- **THEN** the 9 entries SHALL be quarantined with the 9 strings `<receiver>:<code>`, each matching the E5 regex

#### Scenario: Atomic application
- **WHEN** the store fails (`INJECTED_FAULT`) at the 40th write of the transaction that applies 100 answers
- **THEN** none of the 100 entries SHALL be acknowledged or quarantined, the claim SHALL be released, and the next cycle SHALL resend them and apply 100 `ALREADY_KNOWN` answers

#### Scenario: Kill between the response and the write
- **WHEN** the client is killed after the response and before the transaction
- **THEN** after a restart the same keys SHALL be sent again, the receiver SHALL answer `ALREADY_KNOWN`, and the receiver SHALL hold each key once

#### Scenario: Answer for another key
- **WHEN** the response answers item 3 with the key of item 4
- **THEN** no entry SHALL be changed (see `sync-backoff-and-failure-handling`)

### Requirement: Acknowledgement needs an answer
An entry SHALL be marked acknowledged only because an answer for its own key said so, and SHALL be quarantined only because a `REJECTED` answer or a local check said so. The client SHALL NOT delete an entry; only `purgeAcknowledged` does.

#### Scenario: Missing answer
- **WHEN** a response has 4 answers for 5 items
- **THEN** no entry SHALL be acknowledged

#### Scenario: Transient failure never quarantines
- **WHEN** 20 consecutive requests fail with status 503
- **THEN** no entry SHALL be quarantined and `counts()` SHALL be unchanged except for `attempts` and retry times

#### Scenario: Nothing deleted by the client
- **WHEN** a full run of 200 sales finishes
- **THEN** the queue SHALL still hold 200 entries at level 2 until `purgeAcknowledged` runs
