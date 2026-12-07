# Capability: sqlite-repositories

`packages/store-sqlite/src/repositories/{replica,sale,event-log,upload-queue}.sqlite.ts` and the migrations of design D4. The adapter must behave exactly as the in-memory store of E4.

## ADDED Requirements

### Requirement: The conformance suite passes on SQLite for the four aggregates
`runStoreConformance('sqlite', factory)` SHALL pass for the blocks `transactions`, `replica`, `sale`, `event-log`, `upload-queue` and `encryption-status`, with `hooks.reopen` closing and reopening the same file and `hooks.corruptEventPayload` changing a row through a raw connection. The run SHALL select those blocks by test name and a test SHALL assert that the selection matches at least as many ids as `CONFORMANCE_TEST_IDS` has for those six prefixes.

#### Scenario: Blocks green
- **WHEN** `npm run test:conformance --workspace @cc-suit/store-sqlite` runs
- **THEN** every selected test SHALL pass, 0 SHALL be skipped, and the number run SHALL equal the number of ids with the six prefixes

#### Scenario: Selection cannot be empty
- **WHEN** the id list of E4 is read and the pattern is applied to it
- **THEN** the count SHALL be above 0 for each of the six prefixes

#### Scenario: Same answers as the fake
- **WHEN** a differential test replays 500 scripted operations (seeded, 125 per aggregate) against the in-memory store and the SQLite store
- **THEN** every return value and thrown code SHALL be equal

### Requirement: Sale sequence and sale row are one transaction
`createDraft` SHALL allocate `sequence = last + 1` (first is 1) with an upsert on `sale_sequence` and insert the `sale` row in the same transaction; a rollback SHALL undo both; a cancelled draft SHALL keep its number; `raiseSequenceFloor(terminalId, mark)` SHALL set `last_sequence` to the maximum of the two and return it.

#### Scenario: Rollback releases nothing
- **WHEN** a transaction creates a draft and then throws
- **THEN** the next draft SHALL have the same sequence the rolled-back one would have had, and `sale` SHALL hold no row for it

#### Scenario: Two terminals
- **WHEN** drafts are created alternately for terminals A and B, 10 each
- **THEN** each terminal's sequences SHALL be 1 to 10 without gaps

#### Scenario: Completed sale is immutable
- **WHEN** `complete` runs twice, then `updateDraft` runs on the completed sale
- **THEN** the second `complete` SHALL throw `SALE_ALREADY_COMPLETED` and the update SHALL throw `SALE_IMMUTABLE`

#### Scenario: Unique pair
- **WHEN** a raw connection inserts a second row with the same terminal and sequence
- **THEN** the database SHALL refuse it

### Requirement: The event log is append-only in the database
`event_log` SHALL have triggers that abort `UPDATE` and `DELETE`. `append` SHALL compute the chain hash as in E4, `verifyChain()` SHALL detect a changed payload, and appending a known `eventId` with another type or payload SHALL throw `KEY_REUSED_DIFFERENT_PAYLOAD`.

#### Scenario: Raw update refused
- **WHEN** a raw connection runs `UPDATE event_log SET payload = '{}'` and then `DELETE FROM event_log`
- **THEN** both SHALL fail with the abort text `EVENT_LOG_APPEND_ONLY`

#### Scenario: Chain detects tampering
- **WHEN** `hooks.corruptEventPayload(3)` changes entry 3 of 5 chained entries
- **THEN** `verifyChain()` SHALL return `{ok: false, brokenAtSeq: 3}`

#### Scenario: Same event again
- **WHEN** an event is appended twice with equal type and payload
- **THEN** the second call SHALL return the existing entry and the table SHALL hold one row for it

#### Scenario: Sequence under serial writers
- **WHEN** 50 appends are issued concurrently through 50 separate `transaction` calls
- **THEN** the sequences SHALL be 1 to 50 each used once and the chain SHALL verify

### Requirement: The queue follows the level-1 rules of E4
`claimBatch` and `list` SHALL return entries in `enqueued_at` ascending order with ties by `entry_id` ascending (amendment A-7; the conformance scenarios that prove it are E4's and this adapter only has to pass them), `list` with `afterEnqueuedAt` exclusive. `claimBatch` SHALL return only `PENDING` entries at ack level 0 that are due, and mark them `IN_FLIGHT`; `markAcknowledged` SHALL return an `IN_FLIGHT` entry to `PENDING` at level 1 and finish it at level 2; the level SHALL never decrease; `quarantine` SHALL work at any level and keep it; `purgeAcknowledged` SHALL delete only level-2 entries older than the cut-off and never a quarantined one; `releaseInFlight` SHALL return every `IN_FLIGHT` entry to `PENDING`.

#### Scenario: Level 1 is not claimed again
- **WHEN** an entry is claimed, acknowledged at level 1, and `claimBatch` runs again
- **THEN** it SHALL not be returned, and `list('PENDING', {ackLevel: 1})` SHALL return it

#### Scenario: Purge keeps what matters
- **WHEN** entries exist at level 0, level 1, level 2 (old), level 2 (recent) and quarantined at level 2 (old), and `purgeAcknowledged` runs with a cut-off after the old ones
- **THEN** only the level-2 old non-quarantined entry SHALL be deleted and the function SHALL return 1

#### Scenario: Counts
- **WHEN** the five entries above exist before the purge runs (a quarantined entry counts only as quarantined)
- **THEN** `counts()` SHALL equal `{pending: 1, inFlight: 0, awaitingCloud: 1, quarantined: 1, acknowledged: 2}` with the E4 meaning of each member

#### Scenario: Restart after a crash
- **WHEN** two entries are `IN_FLIGHT`, the store is reopened and `releaseInFlight()` runs
- **THEN** it SHALL return 2 and both SHALL be `PENDING`

#### Scenario: Known key, same body
- **WHEN** `enqueue` is called twice with the same key and an equal canonical body
- **THEN** the second call SHALL return the first entry; with a different body it SHALL throw `KEY_REUSED_DIFFERENT_PAYLOAD`

### Requirement: The store wipes every aggregate and refuses unsynced data
`createSqliteStore(...).wipe({allowUnsynced})` SHALL, inside one `BEGIN IMMEDIATE` transaction after the FIFO queue, delete every row of every table except `schema_migrations` (so aggregates of other lanes are included), leave the schema (`schemaInfo()` unchanged), re-create the `event_log` append-only triggers it dropped to delete, and reset the `event_log` sequence. When `allowUnsynced` is `false` and `upload_entry` holds a row with `ack_level` below 2 or a `QUARANTINED` row it SHALL throw `UNSYNCED_DATA` and delete nothing. After the commit it SHALL checkpoint the WAL and vacuum a file database. It SHALL NOT touch the key store.

#### Scenario: Wipe of synced data
- **WHEN** the store holds 3 replica records, 2 sales, 5 event log entries and 2 upload entries at level 2, and `wipe({allowUnsynced: false})` runs
- **THEN** every table except `schema_migrations` SHALL be empty, `schemaInfo()` SHALL equal the value before, and the next draft SHALL have sequence 1 and the next event log entry sequence 1

#### Scenario: Unsynced entry blocks the wipe
- **WHEN** the queue holds one entry at level 1 and `wipe({allowUnsynced: false})` runs, and then the same with one `QUARANTINED` entry at level 2
- **THEN** both calls SHALL throw `UNSYNCED_DATA` and every table SHALL be unchanged

#### Scenario: Forced wipe
- **WHEN** the queue holds 3 entries at level 0 and `wipe({allowUnsynced: true})` runs
- **THEN** it SHALL complete and the queue SHALL be empty

#### Scenario: Triggers survive
- **WHEN** a wipe has completed, and when a wipe has failed
- **THEN** `sqlite_master` SHALL still hold `event_log_no_update` and `event_log_no_delete`, and a raw `DELETE FROM event_log` after the wipe SHALL abort with `EVENT_LOG_APPEND_ONLY`

#### Scenario: Failure is atomic
- **WHEN** a raw connection adds a `BEFORE DELETE` trigger on one table that raises, and `wipe({allowUnsynced: true})` runs
- **THEN** it SHALL reject and every aggregate SHALL still hold its rows

#### Scenario: Free pages do not keep the data
- **WHEN** a file store holding a marker string in a sale body is wiped and the file bytes are scanned
- **THEN** the marker SHALL NOT be present in the database file or its WAL file

#### Scenario: Closed store
- **WHEN** `close()` has resolved and `wipe({allowUnsynced: true})` is called
- **THEN** it SHALL reject with `STORE_CLOSED`

### Requirement: The adapter is built around the pre-created wiring file and exposes the shared repository types
`createSqliteStore` SHALL obtain the repository factories through `src/adapter/repositories.ts` created by E4 (amendment A-10) and SHALL NOT create, edit or duplicate it. `repositories.fiscalJournal` SHALL have the E4 type, including `markInDoubt` and the state `IN_DOUBT` (amendment A-6); until P24 replaces `fiscal-journal.sqlite.ts` its methods reject with `NOT_IMPLEMENTED`.

#### Scenario: Wiring file untouched
- **WHEN** `git diff --stat <wave base> -- packages/store-sqlite/src/adapter/repositories.ts` runs at the end of this change
- **THEN** it SHALL show no change and the file SHALL still have exactly 9 import lines

#### Scenario: Stubs of the other five aggregates
- **WHEN** a method of `till`, `tender`, `deviceCredential`, `operator` or `fiscalJournal` (including `markInDoubt`) is called on a SQLite store
- **THEN** it SHALL reject with `NOT_IMPLEMENTED` until its owner replaces its own file

#### Scenario: Replica cursor carries the applied sequence
- **WHEN** `setCursorState` receives `appliedSeq` 57, the store is reopened, and then `setCursorState` receives no `appliedSeq`
- **THEN** the read after reopen SHALL return `appliedSeq` 57, the call without it SHALL throw `INVALID_ARGUMENT`, and a fresh store SHALL return `null` from `getCursorState()`

### Requirement: The replica applies by version and keeps tombstones
`putIfNewer` SHALL apply a record only when the held version is lower, return `APPLIED` or `STALE`, keep a retired record as a tombstone, write the cursor state in the same transaction as the page when the caller asks, and `findBarcodes` SHALL return only non-retired `BARCODE` records through the partial index.

#### Scenario: Stale and equal
- **WHEN** a record of version 5 is held and versions 4, 5 and 6 are applied in that order
- **THEN** the results SHALL be `STALE`, `STALE`, `APPLIED`

#### Scenario: Tombstone blocks resurrection
- **WHEN** a record is retired at version 7 and an upsert of version 6 arrives
- **THEN** the result SHALL be `STALE` and `get` SHALL still show it retired

#### Scenario: Page and cursor together
- **WHEN** a transaction applies 500 records and sets the cursor, with a fault at write 250 (the in-memory fault plan has no SQL equivalent, so the test throws inside `work` after 250 writes)
- **THEN** the replica SHALL hold none of the 500 and the cursor SHALL be the previous one

#### Scenario: Paging
- **WHEN** 120 records of one type exist and `list` is called with limit 50 three times
- **THEN** the pages SHALL have 50, 50 and 20 records in `entity_id` order with no repeat

#### Scenario: Limit bounds
- **WHEN** `list` is called with limit 0 and with limit 1,001
- **THEN** both SHALL throw `INVALID_ARGUMENT`

### Requirement: Queries use their indexes
`findBarcodes`, `claimBatch`, `list(state)`, `listByStatus` and `getSequenceState` SHALL use the index named in design D4.

#### Scenario: Query plans
- **WHEN** a test runs `EXPLAIN QUERY PLAN` for the five queries on a store with 10,000 rows in each table
- **THEN** each plan SHALL name the expected index and none SHALL contain `SCAN` of the table, and the plans of `claimBatch` and `list(state)` SHALL NOT contain `USE TEMP B-TREE FOR ORDER BY` (the order of amendment A-7, `enqueued_at` then `entry_id`, comes from `upload_by_state`)
