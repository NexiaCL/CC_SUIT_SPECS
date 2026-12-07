# Capability: local-store-ports

`packages/store-ports` (`@cc-suit/store-ports`). Rules from `docs/pos-platform/02-technical-architecture.md` sections 6.2, 6.3, 6.7 and 6.8. Every scenario below is a repository conformance test: it runs against the in-memory fake in this change and against every adapter that lands later. Scenario numbers use fixed values so a second implementation cannot read them differently.

## ADDED Requirements

### Requirement: Browser-safe package boundaries
`@cc-suit/store-ports` SHALL depend only on `@cc-suit/device-ports`, SHALL compile for `src/` with `lib: ["ES2022"]` and `types: []`, and SHALL NOT import `node:*`, `window`, `document`, `@cc-suit/pos-core` or `vendor/**` from `src/`. Its value types SHALL be `IsoTimestamp` (UTC, milliseconds, `Z`), `DecimalString` (`^-?\d+(\.\d+)?$`), `Uuid` (lowercase v4) and `JsonValue`.

#### Scenario: Browser profile compiles
- **WHEN** `tsc -p packages/store-ports/tsconfig.browser.json --noEmit` runs
- **THEN** it SHALL exit 0 with 0 diagnostics

#### Scenario: Forbidden import
- **WHEN** a lint fixture in `packages/store-ports/src` imports `node:fs`
- **THEN** `npm run lint` SHALL fail with the restricted-import rule

#### Scenario: Timestamp validation
- **WHEN** `parseIsoTimestamp` receives `2026-12-04T10:00:00.000Z`, `2026-12-04T10:00:00Z`, `2026-12-04 10:00:00.000Z` and `2026-12-04T10:00:00.000+01:00`
- **THEN** it SHALL accept the first and reject the other three with `INVALID_ARGUMENT`

#### Scenario: Canonical JSON equals the K4 function
- **WHEN** the test serialises 20 sample objects (nested, unsorted keys, `undefined` members, unicode) with `canonicalJson` of this package and with `canonicalJson` of `vendor/k4/src/feed/canonical.ts`
- **THEN** the 20 pairs SHALL be equal strings

### Requirement: LocalStore with serialised single-writer transactions
`LocalStore` SHALL expose `repositories`, `transaction(work)`, `encryptionStatus()`, `schemaInfo()`, `wipe(options)` and `close()`. `transaction` calls SHALL run first-in first-out, one at a time. A rejection of `work` SHALL roll back every write of the transaction and SHALL rethrow the same error. A `transaction` call inside `work` SHALL reject with `NESTED_TRANSACTION`. After `close`, every call SHALL reject with `STORE_CLOSED`. Reads outside a transaction SHALL see the last committed state.

#### Scenario: Rollback leaves nothing
- **WHEN** a transaction creates 3 sale drafts and a till, then `work` throws an `Error('boom')`
- **THEN** the caller SHALL receive that same error object, and afterwards `sale.listByStatus('DRAFT', {limit: 100})` SHALL return 0 items and `till.getOpenTill` SHALL return `null`

#### Scenario: Sequence not consumed by a rolled-back transaction
- **WHEN** a transaction creates draft 1 for terminal `T1` and commits, a second transaction creates a draft and throws, and a third creates a draft
- **THEN** the third draft SHALL have `sequence` 2 (the rolled-back allocation left no gap)

#### Scenario: Writers are serialised
- **WHEN** 50 `transaction` calls are started without waiting, each creating one draft for terminal `T1`
- **THEN** the 50 drafts SHALL have the sequences 1 to 50 each exactly once, in the order the calls were started

#### Scenario: Nested transaction
- **WHEN** `work` calls `store.transaction(...)` again
- **THEN** the inner call SHALL reject with `NESTED_TRANSACTION` and the outer transaction SHALL still be able to roll back

#### Scenario: Reads see committed state only
- **WHEN** a transaction has written a draft but not finished, and `store.repositories.sale.listByStatus('DRAFT', ...)` is called from outside
- **THEN** the outside read SHALL NOT include that draft

#### Scenario: Closed store
- **WHEN** `close()` has resolved and `store.repositories.sale.get(...)` is called
- **THEN** it SHALL reject with `STORE_CLOSED`

#### Scenario: Restart keeps committed data
- **WHEN** a committed draft exists and `hooks.reopen()` returns a new store over the same backing data
- **THEN** the new store SHALL return the same draft and the same last sequence

### Requirement: LocalStore.wipe deletes every aggregate and refuses unsynced data
`LocalStore.wipe(options: { allowUnsynced: boolean }): Promise<void>` SHALL delete every aggregate (all 9 repositories) and SHALL leave the schema (`schemaInfo()` unchanged). When `allowUnsynced` is `false` and the upload queue holds any entry whose `ackLevel` is not 2, or any `QUARANTINED` entry, `wipe` SHALL throw `UNSYNCED_DATA` and delete nothing. With `allowUnsynced` `true` it SHALL delete regardless. The key store aliases are not touched by `wipe`: the caller deletes them through `KeyStorePort.deleteKey` and `deleteSecret`. After `close`, `wipe` SHALL reject with `STORE_CLOSED`.

#### Scenario: Wipe of a synced store
- **WHEN** the store holds a device credential, 3 replica records, 2 sales, and 2 upload entries at `ackLevel` 2, and `wipe({allowUnsynced: false})` runs
- **THEN** it SHALL resolve, every repository SHALL be empty (`deviceCredential.get()` `null`, `replica.count()` 0, `sale.listByStatus('COMPLETED', {limit: 100})` 0 items, `uploadQueue.counts()` all 0) and `schemaInfo()` SHALL return the same numbers as before

#### Scenario: Unsynced entry blocks the wipe
- **WHEN** the queue holds one entry at `ackLevel` 1 (or 0) and `wipe({allowUnsynced: false})` runs
- **THEN** it SHALL throw `UNSYNCED_DATA` and every aggregate SHALL be unchanged

#### Scenario: Quarantined entry blocks the wipe
- **WHEN** the queue holds only entries at `ackLevel` 2 and one `QUARANTINED` entry, and `wipe({allowUnsynced: false})` runs
- **THEN** it SHALL throw `UNSYNCED_DATA` and nothing SHALL be deleted

#### Scenario: Forced wipe
- **WHEN** the queue holds 3 entries at `ackLevel` 0 and `wipe({allowUnsynced: true})` runs
- **THEN** it SHALL resolve and `uploadQueue.counts()` SHALL report 0 in every field

#### Scenario: Wipe error details carry no data
- **WHEN** `wipe({allowUnsynced: false})` throws `UNSYNCED_DATA`
- **THEN** the `details` SHALL hold at most numbers (counts of blocking entries) and no body, key or idempotency key

#### Scenario: Wipe on a closed store
- **WHEN** `close()` has resolved and `wipe({allowUnsynced: true})` is called
- **THEN** it SHALL reject with `STORE_CLOSED`

### Requirement: Area registry with reserved migration ranges
`AREAS` SHALL list 7 areas with fixed inclusive migration number ranges: `replica` 100 to 199, `sale` 200 to 299, `till` 300 to 399 (till and tender), `log` 400 to 499, `queue` 500 to 599, `identity` 600 to 699 (device credential and operator), `fiscal` 700 to 799. `LocalStore.schemaInfo()` SHALL return the highest applied migration number per area, 0 when none.

#### Scenario: Registry content
- **WHEN** the test reads `AREAS`
- **THEN** it SHALL contain exactly the 7 names and ranges above, with no overlap between ranges

#### Scenario: Fresh store
- **WHEN** `schemaInfo()` runs on a fresh in-memory store
- **THEN** each of the 7 areas SHALL report 0

### Requirement: ReplicaRepository applies a record only when newer
`ReplicaRepository.putIfNewer(record)` SHALL apply a record when no row is held for `(entityType, entityId)` or when `rowVersion` is strictly above the held one, and SHALL return `APPLIED`; otherwise it SHALL return `STALE` and change nothing. A retired record SHALL be kept as a tombstone (`retired: true`) so an older version cannot resurrect it. `clear()` SHALL remove every record and the cursor state. `ReplicaCursorState` SHALL carry `appliedSeq: number` (integer 0 or more), the greatest K4 feed sequence applied; `setCursorState` SHALL require it and reject a missing, negative or non-integer value with `INVALID_ARGUMENT`. A fresh store SHALL have `getCursorState() === null`; a reader that needs a number uses 0.

#### Scenario: Newer applies, equal and older are stale
- **WHEN** `putIfNewer` receives a `PRODUCT` `p1` with `rowVersion` 3, then `rowVersion` 3 again, then `rowVersion` 2, then `rowVersion` 4
- **THEN** the results SHALL be `APPLIED`, `STALE`, `STALE`, `APPLIED` and `get('PRODUCT','p1')` SHALL return version 4

#### Scenario: Tombstone blocks resurrection
- **WHEN** `p1` is applied at version 5, retired at version 6, and a record at version 5 arrives again
- **THEN** the third call SHALL return `STALE`, `get` SHALL return `retired: true` at version 6, and `list('PRODUCT', {limit: 10})` SHALL NOT include `p1` while `includeRetired: true` SHALL include it

#### Scenario: Page and cursor are one atomic step
- **WHEN** a transaction applies 500 records and then `setCursorState` with cursor `c-500`, and the 250th `putIfNewer` is made to fail by `faults.failOnWriteNumber(250)`
- **THEN** `count()` SHALL be 0 and `getCursorState()` SHALL return its previous value (`null` on a fresh store)

#### Scenario: Applied sequence is stored
- **WHEN** `setCursorState` receives a state with `appliedSeq` 57, then `getCursorState()` is read, then `hooks.reopen()` returns a new store and it is read again, then `setCursorState` receives `appliedSeq` 60
- **THEN** both reads of the first state SHALL return `appliedSeq` 57 and the last read SHALL return 60

#### Scenario: Applied sequence is required
- **WHEN** `setCursorState` receives a state without `appliedSeq`, then one with `appliedSeq` -1, then one with `appliedSeq` 1.5
- **THEN** each call SHALL reject with `INVALID_ARGUMENT` and `getCursorState()` SHALL keep its previous value (`null` on a fresh store)

#### Scenario: Fresh store has no cursor
- **WHEN** `getCursorState()` runs on a fresh store
- **THEN** it SHALL return `null` (not a state with `appliedSeq` 0)

#### Scenario: Barcode lookup
- **WHEN** 3 `BARCODE` records with `data.normalizedCode` `7801234567890` (one retired) and 1 with `7800000000001` are applied
- **THEN** `findBarcodes('7801234567890')` SHALL return the 2 non-retired records and `findBarcodes('0')` SHALL return an empty array

#### Scenario: Paging
- **WHEN** 120 `PRODUCT` records `p001` to `p120` exist and `list('PRODUCT', {limit: 50})` is followed by `afterId` of the last item twice
- **THEN** the pages SHALL hold 50, 50 and 20 items in ascending `entityId` order with `next` `null` on the last page

#### Scenario: Clear
- **WHEN** `clear()` runs on a replica holding 10 records and a cursor with `appliedSeq` 57
- **THEN** `count()` SHALL be 0 and `getCursorState()` SHALL be `null`

#### Scenario: Limit bounds
- **WHEN** `list` is called with `limit` 0 or 1001
- **THEN** it SHALL reject with `INVALID_ARGUMENT`

### Requirement: SaleRepository allocates the sequence atomically with the sale
`SaleRepository.createDraft` SHALL allocate `sequence = last + 1` for the terminal (first value 1) inside the transaction that inserts the sale, SHALL never reuse a number (a cancelled draft keeps its number), SHALL reject a duplicate `saleId` with `SALE_EXISTS`, and SHALL keep `(terminalId, sequence)` unique. A `COMPLETED` sale SHALL be immutable: `complete` on it SHALL throw `SALE_ALREADY_COMPLETED` and every other write SHALL throw `SALE_IMMUTABLE`. `raiseSequenceFloor(terminalId, highWaterMark)` SHALL set the last sequence to the larger of the current value and `highWaterMark` and return it.

#### Scenario: Thousand sequential drafts
- **WHEN** 1,000 drafts are created for `T1` in 1,000 separate transactions
- **THEN** the sequences SHALL be 1 to 1,000 strictly increasing with no gap, and `getSequenceState('T1')` SHALL return `lastSequence` 1000

#### Scenario: Terminals are independent
- **WHEN** drafts are created alternately for `T1` and `T2`, 5 each
- **THEN** each terminal SHALL have sequences 1 to 5

#### Scenario: Cancelled number is not reused
- **WHEN** draft 3 of `T1` is cancelled and a new draft is created
- **THEN** the new draft SHALL have sequence 4 and `findByKey('T1', 3)` SHALL still return the cancelled sale with status `CANCELLED`

#### Scenario: Duplicate UUID
- **WHEN** `createDraft` is called twice with the same `saleId`
- **THEN** the second call SHALL throw `SALE_EXISTS` and `getSequenceState` SHALL show the sequence was not consumed

#### Scenario: Completing twice
- **WHEN** a draft is completed and `complete` is called again with a different body
- **THEN** the second call SHALL throw `SALE_ALREADY_COMPLETED` and `get` SHALL return the body of the first completion

#### Scenario: Completed sale is immutable
- **WHEN** `updateDraft`, `suspend`, `resume` and `cancel` are each called on a completed sale
- **THEN** each SHALL throw `SALE_IMMUTABLE`

#### Scenario: Suspend and resume
- **WHEN** a draft is suspended and then resumed
- **THEN** its status SHALL be `SUSPENDED` after the first call and `DRAFT` after the second, `listByStatus('SUSPENDED', ...)` SHALL list it only between the two, and its sequence SHALL be unchanged

#### Scenario: Counter recovery rule
- **WHEN** the local last sequence is 40 and `raiseSequenceFloor('T1', 57)` runs, then a draft is created
- **THEN** the call SHALL return 57 and the new draft SHALL have sequence 58; with `raiseSequenceFloor('T1', 10)` afterwards the call SHALL return 58 (never lower)

#### Scenario: Unknown sale
- **WHEN** `complete` is called with an unknown `saleId`
- **THEN** it SHALL throw `SALE_NOT_FOUND`

#### Scenario: Crash between sequence and sale
- **WHEN** `faults.failOnWriteNumber(2)` makes the second write of a `createDraft` transaction fail
- **THEN** neither the sale row nor the incremented counter SHALL exist afterwards

### Requirement: TillRepository and TenderRepository are single-writer and append-only
`TillRepository.openTill` SHALL throw `TILL_ALREADY_OPEN` when the terminal has an open till. Movements SHALL be append-only and SHALL be refused on a closed till with `TILL_CLOSED`. `TenderRepository.record` SHALL be append-only, SHALL validate `method` (`^[A-Z][A-Z0-9_]{1,31}$`), `currency` (`^[A-Z]{3}$`) and `amount` as a `DecimalString`, SHALL reject a `referenceText` longer than 64 characters with `INVALID_ARGUMENT`, and SHALL reject card-like text with `CARD_DATA_REJECTED`.

#### Scenario: One open till per terminal
- **WHEN** `openTill` runs twice for `T1` without closing
- **THEN** the second call SHALL throw `TILL_ALREADY_OPEN` and a till for `T2` SHALL open

#### Scenario: Movements after close
- **WHEN** a till is closed and `appendMovement` is called
- **THEN** it SHALL throw `TILL_CLOSED` and `listMovements` SHALL keep its earlier items in insertion order

#### Scenario: Movement list is ordered
- **WHEN** 3 movements `CASH_IN` 100.00, `CASH_OUT` 20.50 and `CASH_IN` 5 are appended
- **THEN** `listMovements` SHALL return them in that order with amounts `100.00`, `20.50`, `5` unchanged (decimal strings are not reformatted)

#### Scenario: Tender with reference text
- **WHEN** `record` receives method `CARD_EXTERNAL`, amount `12990.00`, currency `CLP`, `referenceText` `AUTH 884213` for a sale
- **THEN** it SHALL succeed and `listBySale` SHALL return it

#### Scenario: Card number refused
- **WHEN** `record` receives `referenceText` `4111 1111 1111 1111`
- **THEN** it SHALL throw `CARD_DATA_REJECTED`, nothing SHALL be stored, and the error `details` SHALL NOT contain the text

#### Scenario: Long non-Luhn digit run accepted
- **WHEN** `referenceText` is `1234567890123456` (16 digits, fails the Luhn check)
- **THEN** it SHALL be accepted (OQ-E4-3: the guard rejects Luhn-valid runs only)

#### Scenario: Reference too long
- **WHEN** `referenceText` has 65 characters
- **THEN** `record` SHALL throw `INVALID_ARGUMENT`

#### Scenario: Tender is immutable
- **WHEN** the test inspects the object returned by `store.repositories.tender`
- **THEN** it SHALL have no member named `update` or `delete`

### Requirement: EventLogRepository is append-only and hash-chained for fiscal events
`EventLogRepository.append` SHALL assign `seq` 1, 2, 3 in order, SHALL give `hash` `null` to an entry with `chained: false`, and for `chained: true` SHALL set `hash = sha256Hex(prevChainHash + "\n" + canonicalJson({seq, eventId, type, at, payload}))`, with `prevChainHash` the hash of the previous chained entry or 64 zero characters for the first. The repository SHALL have no update and no delete member. `verifyChain()` SHALL return `{ok: true, checked}` or `{ok: false, brokenAtSeq}`.

#### Scenario: Sequence and chain
- **WHEN** 5 entries are appended with `chained` true, false, true, true, false
- **THEN** `seq` SHALL be 1 to 5, the hash of entries 2 and 5 SHALL be `null`, entry 3 SHALL chain from entry 1, entry 4 from entry 3, and `verifyChain()` SHALL return `{ok: true, checked: 3}`

#### Scenario: First chained hash
- **WHEN** the first chained entry has seq 1, a fixed `eventId`, type `FISCAL_REQUEST`, a fixed `at`, and payload `{"k":1}`
- **THEN** its hash SHALL equal the SHA-256 hex of `"0"*64 + "\n" + canonicalJson({...})` computed independently in the test

#### Scenario: Tamper detection
- **WHEN** `hooks.corruptEventPayload(3)` changes the payload of chained entry 3 after the fact
- **THEN** `verifyChain()` SHALL return `{ok: false, brokenAtSeq: 3}`

#### Scenario: Read in order
- **WHEN** 250 entries exist and `readFrom(1, 100)`, `readFrom(101, 100)` and `readFrom(201, 100)` are called
- **THEN** they SHALL return 100, 100 and 50 entries in ascending `seq`, and `lastSeq()` SHALL be 250

#### Scenario: No mutation members
- **WHEN** the test lists the function members of `store.repositories.eventLog`
- **THEN** none SHALL be named `update`, `delete`, `remove`, `edit` or `truncate`

#### Scenario: Duplicate event id
- **WHEN** `append` is called twice with the same `eventId`
- **THEN** the second call SHALL return the first entry unchanged when the content is the same, and throw `KEY_REUSED_DIFFERENT_PAYLOAD` when the type or payload differs

### Requirement: UploadQueueRepository deletes only acknowledged entries
`UploadQueueRepository` SHALL keep entries with `ackLevel` 0, 1 or 2, SHALL let the level only rise, SHALL claim only `PENDING` entries with `ackLevel` 0 whose `nextRetryAt` is `null` or not after `now` ordered by `enqueuedAt` ascending, ties by `entryId` ascending, and mark them `IN_FLIGHT` (an entry at level 1 is never claimed: the branch server holds it and it waits for the cloud), and SHALL delete an entry only through `purgeAcknowledged({olderThan})`, which removes entries with `ackLevel` 2 and `acknowledgedAt` before `olderThan`, in any state but `QUARANTINED`, and nothing else. `markAcknowledged(entryId, level, at)` SHALL set the level (never lower), set `acknowledgedAt` to `at`, and return an `IN_FLIGHT` entry to `PENDING` (so a level-1 entry rests as `PENDING`, never claimed again, and a level-2 entry waits for purge); it SHALL NOT change a `QUARANTINED` entry's state. `quarantine(entryId, reason, at)` SHALL work from `PENDING` or `IN_FLIGHT` at any level, SHALL keep the `ackLevel`, and SHALL set `state` `QUARANTINED` and `quarantineReason`. `scheduleRetry(entryId, {attempts, nextRetryAt})` SHALL work at any level: on an `IN_FLIGHT` entry at level 0 it returns the entry to `PENDING` with the new `attempts` and `nextRetryAt`, and on a level-1 entry it only sets the time of the next status query (S-1 amendment A-26). `releaseInFlight()` SHALL keep `attempts` and `nextRetryAt`. `list(state, {afterEnqueuedAt?, limit, ackLevel?})` SHALL filter by `ackLevel` when given, SHALL return entries ordered by `enqueuedAt` ascending with ties by `entryId` ascending (the order `claimBatch` uses), and SHALL treat `afterEnqueuedAt` as exclusive. `counts()` SHALL return `{pending, inFlight, awaitingCloud, quarantined, acknowledged}` where `pending` is `PENDING` at level 0, `awaitingCloud` is `PENDING` at level 1, `acknowledged` is level 2 not yet purged, and `quarantined` is `QUARANTINED` at any level; `oldestPendingAt()` SHALL consider `PENDING` entries at level 0 only. `enqueue` with a known `idempotencyKey` and the same canonical body SHALL return the existing entry, and with a different body SHALL throw `KEY_REUSED_DIFFERENT_PAYLOAD`.

#### Scenario: Purge keeps unacknowledged entries
- **WHEN** the queue holds 3 entries with ack level 0, 1 entry with level 1, 2 entries with level 2 acknowledged at `2026-01-01T00:00:00.000Z`, and 1 quarantined entry, and `purgeAcknowledged({olderThan: '2099-01-01T00:00:00.000Z'})` runs
- **THEN** it SHALL return 2 and `counts()` SHALL report `pending` 3, `awaitingCloud` 1, `quarantined` 1 and `acknowledged` 0

#### Scenario: Retention is respected
- **WHEN** two level-2 entries are acknowledged at `2026-01-01T00:00:00.000Z` and `2026-06-01T00:00:00.000Z` and `purgeAcknowledged({olderThan: '2026-03-01T00:00:00.000Z'})` runs
- **THEN** it SHALL return 1 and the later entry SHALL remain

#### Scenario: Ack level cannot fall
- **WHEN** an entry at level 2 receives `markAcknowledged(entryId, 1, at)`
- **THEN** it SHALL throw `ACK_LEVEL_DECREASE` and the level SHALL stay 2

#### Scenario: Claim skips level-1 entries
- **WHEN** entries A (level 0), B (level 1, `PENDING`), C (level 0) are enqueued in that order and `claimBatch({now, limit: 10})` runs
- **THEN** it SHALL return A and C only, and B SHALL stay `PENDING` at level 1 with its `attempts` unchanged

#### Scenario: Branch acknowledgement rests the entry
- **WHEN** a claimed entry receives `markAcknowledged(entryId, 1, at)`
- **THEN** its `state` SHALL be `PENDING`, `ackLevel` 1 and `acknowledgedAt` `at`, `counts()` SHALL report `awaitingCloud` 1 and `pending` 0, `claimBatch` SHALL NOT return it, and `oldestPendingAt()` SHALL ignore it

#### Scenario: Quarantine keeps the level
- **WHEN** an entry at level 1 is quarantined with reason `CLOUD:VALIDATION_FAILED`
- **THEN** its `state` SHALL be `QUARANTINED`, its `ackLevel` SHALL stay 1, `purgeAcknowledged({olderThan: '2099-01-01T00:00:00.000Z'})` SHALL NOT delete it, and `counts()` SHALL report `quarantined` 1 and `awaitingCloud` 0

#### Scenario: List filters by level
- **WHEN** the queue holds 2 `PENDING` entries at level 0 and 3 at level 1, and `list('PENDING', {limit: 10, ackLevel: 1})` runs, then `list('PENDING', {limit: 10})`
- **THEN** the first call SHALL return the 3 level-1 entries in `enqueuedAt` order and the second SHALL return all 5

#### Scenario: List order and exclusive cursor
- **WHEN** 5 `PENDING` entries are enqueued with `enqueuedAt` `T1`, `T2`, `T2`, `T3`, `T3` (the two `T2` entries have `entryId` `b` and `a`, the two `T3` entries `d` and `c`), and `list('PENDING', {limit: 10})` runs, then `list('PENDING', {limit: 10, afterEnqueuedAt: T2})`
- **THEN** the first call SHALL return the entries in the order `T1`, `a`, `b`, `c`, `d` and the second SHALL return `c`, `d` only (`afterEnqueuedAt` is exclusive)

#### Scenario: Claim uses the list order
- **WHEN** the entries of the previous scenario are all claimable and `claimBatch({now, limit: 10})` runs
- **THEN** it SHALL return them in the same order `T1`, `a`, `b`, `c`, `d`

#### Scenario: List limit
- **WHEN** `list('PENDING', {limit: 2})` runs on the 5 entries of the order scenario
- **THEN** it SHALL return the first 2 in that order

#### Scenario: Retry returns an in-flight entry to pending
- **WHEN** an entry at level 0 is claimed (`IN_FLIGHT`), then `scheduleRetry(entryId, {attempts: 3, nextRetryAt})` runs
- **THEN** it SHALL be `PENDING` at level 0 with `attempts` 3 and that `nextRetryAt`, and `claimBatch` at a `now` before `nextRetryAt` SHALL NOT return it

#### Scenario: Release keeps the retry time
- **WHEN** an `IN_FLIGHT` entry has `attempts` 2 and `nextRetryAt` T, and `releaseInFlight()` runs
- **THEN** the entry SHALL be `PENDING` with `attempts` 2 and `nextRetryAt` T

#### Scenario: Retry time at level 1
- **WHEN** `scheduleRetry(entryId, {attempts: 2, nextRetryAt})` runs for an entry at level 1
- **THEN** it SHALL store both values, keep level 1 and state `PENDING`

#### Scenario: Claim order and retry time
- **WHEN** entries A, B, C are enqueued in that order, B has `nextRetryAt` after `now`, and `claimBatch({now, limit: 10})` runs
- **THEN** it SHALL return A and C in that order, mark them `IN_FLIGHT`, and leave B `PENDING`

#### Scenario: Release after a crash
- **WHEN** 3 entries are `IN_FLIGHT` and `releaseInFlight()` runs
- **THEN** it SHALL return 3 and the entries SHALL be `PENDING` with their `attempts` unchanged

#### Scenario: Same key, same body
- **WHEN** `enqueue` is called twice with the same `idempotencyKey` and the same body
- **THEN** the second call SHALL return the first entry and `counts()` SHALL show 1 pending

#### Scenario: Same key, different body
- **WHEN** `enqueue` is called with the same `idempotencyKey` and a different body
- **THEN** it SHALL throw `KEY_REUSED_DIFFERENT_PAYLOAD` and the stored body SHALL be unchanged

#### Scenario: Oldest pending
- **WHEN** pending entries were enqueued at `2026-12-04T10:00:00.000Z` and `2026-12-04T10:05:00.000Z`
- **THEN** `oldestPendingAt()` SHALL return the first, and `null` when none is pending

#### Scenario: No delete member
- **WHEN** the test lists the function members of `store.repositories.uploadQueue`
- **THEN** the only member that removes entries SHALL be `purgeAcknowledged`

### Requirement: Identity repositories hold credentials and verifiers without logging them
`DeviceCredentialRepository` SHALL hold at most one record with `terminalId`, `storeId`, `tenantId`, `nodeType` (`terminal`), `generation` (integer, 1 or more as issued by `pos-device-credential-k2-extension`), `credential` (opaque string), `credentialId` and `credentialExpiresAt` (each nullable), `deviceKeyAlias`, `deviceKeyJkt` (43 base64url characters), `lanServerPin` (nullable, 43 characters) and `enrolledAt`; it SHALL hold no private key and no access token. `OperatorRepository.replaceSnapshot` SHALL replace the operator rows, the revocation list, the role definitions and the snapshot meta in one step. `OperatorSnapshot` SHALL carry `roleDefinitions: RoleDefinition[]` with `RoleDefinition { roleId: string; permissions: string[]; limits: Record<string, string> }`; limit names SHALL match `^[a-z][a-zA-Z0-9]{1,31}$` and limit values SHALL be `DecimalString`, otherwise `replaceSnapshot` rejects with `INVALID_ARGUMENT`. `OperatorRepository.getRoleDefinitions(): Promise<RoleDefinition[]>` SHALL return the stored definitions, and an empty array when none are stored. No error, `toJSON` or log text produced by these repositories SHALL contain a `credential` or a `verifier` value.

#### Scenario: Single credential
- **WHEN** `put` runs twice with different `terminalId` values
- **THEN** `get()` SHALL return the second record only, and `clear()` SHALL make `get()` return `null`

#### Scenario: Credential shape of E1
- **WHEN** `put` receives a record with `generation` 0, or `deviceKeyJkt` of 42 characters, or a member named `d` or `accessToken`
- **THEN** it SHALL reject with `INVALID_ARGUMENT` and `get()` SHALL return the previous record

#### Scenario: Credential survives restart
- **WHEN** `put` commits and `hooks.reopen()` returns a new store
- **THEN** `get()` SHALL return the same record

#### Scenario: Snapshot replacement is atomic
- **WHEN** a snapshot with 12 operators is replaced by a snapshot with 8 operators and 2 revoked ids, and the 5th write is made to fail
- **THEN** `listOperators()` SHALL still return the 12 operators and the old meta

#### Scenario: Role definitions are stored with the snapshot
- **WHEN** a snapshot with 2 role definitions (`cashier` with permissions `sale.create`, `sale.complete` and limits `{maxDiscountPercent: "10"}`, and `supervisor` with 1 permission and no limits) is replaced and `getRoleDefinitions()` is read, then `hooks.reopen()` returns a new store and it is read again
- **THEN** both reads SHALL return the 2 definitions unchanged (limit values are not reformatted)

#### Scenario: No role definitions
- **WHEN** `getRoleDefinitions()` runs on a fresh store, and after a snapshot with `roleDefinitions: []`
- **THEN** both calls SHALL return an empty array

#### Scenario: Role definitions are replaced with the snapshot
- **WHEN** a snapshot with 3 role definitions is replaced by a snapshot with 1 role definition
- **THEN** `getRoleDefinitions()` SHALL return that 1 definition only

#### Scenario: Role definitions share the snapshot transaction
- **WHEN** a snapshot with 2 role definitions replaces one with 3 and the 5th write is made to fail
- **THEN** `getRoleDefinitions()` SHALL still return the 3 old definitions

#### Scenario: Invalid role limit
- **WHEN** `replaceSnapshot` receives a limit named `Discount` (upper-case first letter), or a limit value `10%`
- **THEN** it SHALL reject with `INVALID_ARGUMENT` and the previous snapshot SHALL remain

#### Scenario: Revocation list
- **WHEN** the snapshot lists `op-7` as revoked
- **THEN** `isRevoked('op-7')` SHALL be true and `isRevoked('op-8')` SHALL be false

#### Scenario: Attempt state is stored, not decided
- **WHEN** `recordFailedAttempt('op-1', {at, lockedUntil: null})` runs 3 times and then `clearAttempts('op-1')`
- **THEN** `getAttemptState` SHALL report `failures` 3 before the clear and 0 with `lockedUntil` `null` after

#### Scenario: Secrets absent from errors
- **WHEN** an invalid `put` (negative `generation`) throws `INVALID_ARGUMENT` with a record whose `credential` is `cred-probe-9f3a`
- **THEN** `JSON.stringify(error)` and `error.message` SHALL NOT contain `cred-probe-9f3a`

#### Scenario: Verifier absent from errors
- **WHEN** `replaceSnapshot` rejects a snapshot whose operator has `verifier` `ver-probe-77c1` and an empty `operatorId`
- **THEN** the error text SHALL NOT contain `ver-probe-77c1`

### Requirement: FiscalJournalRepository is append-only and keyed by the idempotency key
`FiscalJournalRepository.appendRequest` SHALL store the request before it is sent, SHALL return `{entry, outcome: 'CREATED'}` for a new key and `{entry, outcome: 'EXISTING'}` for a known key with the same canonical request body, and SHALL throw `KEY_REUSED_DIFFERENT_PAYLOAD` for a known key with a different body. `FiscalJournalEntry.state` SHALL be `REQUESTED`, `IN_DOUBT` or `ANSWERED`, with `inDoubtAt: IsoTimestamp | null` and `inDoubtReason: string | null` (a code of 1 to 64 characters). `markInDoubt(idempotencyKey, {at, reason})` SHALL move `REQUESTED` to `IN_DOUBT`; the same call again SHALL be a no-op; on an `ANSWERED` entry it SHALL throw `RESPONSE_ALREADY_RECORDED`; on an unknown key it SHALL throw `ENTRY_NOT_FOUND`. `recordResponse` SHALL be accepted once per key, from `REQUESTED` and from `IN_DOUBT`; the same response again SHALL be a no-op and a different one SHALL throw `RESPONSE_ALREADY_RECORDED`. `listUnanswered()` SHALL return the `REQUESTED` and `IN_DOUBT` entries, oldest `requestedAt` first. The request body and the response body SHALL be opaque `JsonValue`; this repository SHALL NOT interpret fiscal port fields.

#### Scenario: Create then existing
- **WHEN** `appendRequest` runs twice with key `K1` and bodies `{"a":1,"b":2}` and `{"b":2,"a":1}`
- **THEN** the outcomes SHALL be `CREATED` then `EXISTING` (canonical comparison ignores key order) and 1 entry SHALL exist

#### Scenario: Different payload under the same key
- **WHEN** `appendRequest` runs with key `K1` and body `{"a":2}` after `{"a":1}`
- **THEN** it SHALL throw `KEY_REUSED_DIFFERENT_PAYLOAD` and the stored request SHALL still be `{"a":1}`

#### Scenario: Response once
- **WHEN** `recordResponse('K1', R)` runs twice with the same `R`, then once with a different `R2`
- **THEN** the second call SHALL be a no-op and the third SHALL throw `RESPONSE_ALREADY_RECORDED`

#### Scenario: Unanswered list
- **WHEN** 4 requests exist and 1 has a response
- **THEN** `listUnanswered()` SHALL return the 3 others in `requestedAt` order

#### Scenario: Marked in doubt
- **WHEN** a `REQUESTED` entry `K1` receives `markInDoubt('K1', {at, reason: 'TIMEOUT'})`
- **THEN** `get('K1')` SHALL return `state` `IN_DOUBT`, `inDoubtAt` `at`, `inDoubtReason` `TIMEOUT`, and `response` `null`

#### Scenario: Marking twice is a no-op
- **WHEN** `markInDoubt('K1', {at, reason: 'TIMEOUT'})` runs twice with the same arguments
- **THEN** the second call SHALL resolve and the entry SHALL be unchanged

#### Scenario: Marking an answered entry
- **WHEN** `K1` has a response and `markInDoubt('K1', {at, reason: 'TIMEOUT'})` runs
- **THEN** it SHALL throw `RESPONSE_ALREADY_RECORDED` and the entry SHALL stay `ANSWERED`

#### Scenario: Marking an unknown key
- **WHEN** `markInDoubt('K9', {at, reason: 'TIMEOUT'})` runs and no entry `K9` exists
- **THEN** it SHALL throw `ENTRY_NOT_FOUND`

#### Scenario: Reason bounds
- **WHEN** `markInDoubt` receives a `reason` of 0 characters, then one of 65 characters
- **THEN** each call SHALL reject with `INVALID_ARGUMENT` and the entry SHALL stay `REQUESTED`

#### Scenario: Response recorded from the in-doubt state
- **WHEN** `K1` is `IN_DOUBT` and `recordResponse('K1', R)` runs
- **THEN** the entry SHALL be `ANSWERED` with `response` `R`, the same `R` again SHALL be a no-op and a different `R2` SHALL throw `RESPONSE_ALREADY_RECORDED`

#### Scenario: Unanswered list holds both states
- **WHEN** 4 requests exist with `requestedAt` order `K1`, `K2`, `K3`, `K4`, `K3` is `IN_DOUBT`, `K2` is `ANSWERED` and `K1`, `K4` are `REQUESTED`
- **THEN** `listUnanswered()` SHALL return `K1`, `K3`, `K4` in that order

#### Scenario: In-doubt state survives restart
- **WHEN** `markInDoubt` commits and `hooks.reopen()` returns a new store
- **THEN** the entry SHALL still be `IN_DOUBT` with the same `inDoubtAt` and `inDoubtReason`

#### Scenario: Found by sale
- **WHEN** two requests exist for sale `S1` (original and a retry under another key) and one for `S2`
- **THEN** `findBySale('S1')` SHALL return 2 entries

#### Scenario: Request exists before the response
- **WHEN** `appendRequest` commits and the store is reopened before any response
- **THEN** the entry SHALL exist with state `REQUESTED`, `response` `null`, `inDoubtAt` `null` and `inDoubtReason` `null`

### Requirement: SQLite adapter stubs and migration folders exist
`packages/store-sqlite` SHALL contain, for the 9 aggregates (`replica`, `sale`, `till`, `tender`, `event-log`, `upload-queue`, `device-credential`, `operator`, `fiscal-journal`), a file `src/repositories/<aggregate>.sqlite.ts` whose factory returns an object whose every method rejects with code `NOT_IMPLEMENTED`; the wiring file `src/adapter/repositories.ts`, created by this change with one import per aggregate stub file (9 import lines) and never edited again (the SQLite adapter of change P02 is built around it, and an aggregate owner replaces only its own `*.sqlite.ts` file); the 7 folders `src/migrations/{replica,sale,till,log,queue,identity,fiscal}/` each with a `README.md` naming the range and the owner lane; and `scripts/check-store-migrations.mjs`.

#### Scenario: Stub rejects
- **WHEN** any method of any of the 9 stubs is called
- **THEN** it SHALL reject with an error whose `code` is `NOT_IMPLEMENTED`

#### Scenario: Wiring file exists with 9 imports
- **WHEN** the test reads `packages/store-sqlite/src/adapter/repositories.ts`
- **THEN** it SHALL contain exactly 9 import lines, one for each file `src/repositories/<aggregate>.sqlite.ts`, and `tsc --noEmit` of `packages/store-sqlite` SHALL exit 0 with the file present

#### Scenario: Wiring file reaches the stubs
- **WHEN** the test imports `src/adapter/repositories.ts` and calls one method of each of the 9 factories it wires
- **THEN** each call SHALL reject with `NOT_IMPLEMENTED` (the file wires the stubs, nothing else)

#### Scenario: Migration inside its range
- **WHEN** a test adds `src/migrations/sale/210-create-sale.sql` in a temporary copy
- **THEN** `check-store-migrations` SHALL exit 0

#### Scenario: Migration outside its range
- **WHEN** a test adds `src/migrations/sale/310-x.sql`
- **THEN** the check SHALL exit 1 naming the file, the area `sale` and the range 200 to 299

#### Scenario: Duplicate number across areas
- **WHEN** a test adds `till/301-a.sql` and `identity/301-b.sql`
- **THEN** the check SHALL exit 1 naming both files

#### Scenario: Bad file name
- **WHEN** a test adds `replica/101_Create.sql`
- **THEN** the check SHALL exit 1 naming the file and the pattern `NNN-lower-kebab.sql`

### Requirement: Error model without secrets
`StoreError` SHALL carry one of the 18 codes of the design and a `details` record of strings and numbers only. No `details` value SHALL be a body, a credential, a verifier or a key.

#### Scenario: Code list
- **WHEN** the test reads `STORE_ERROR_CODES`
- **THEN** it SHALL contain exactly 18 codes (the 17 of the first version and `UNSYNCED_DATA`), each unique and in `UPPER_SNAKE_CASE`

#### Scenario: Details are primitives
- **WHEN** every error thrown by the scenarios above is collected
- **THEN** each `details` value SHALL be a string or a number of at most 128 characters
