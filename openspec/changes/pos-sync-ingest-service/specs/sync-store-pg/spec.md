# Capability: sync-store-pg

`packages/sync-store-pg`: the PostgreSQL receiver of sync-v1 (cloud role) with the acceptance matrix of E5 in SQL terms, the four tenant tables and the alert records. It is the second implementation of `SyncServerUnderTest` and must pass the same suite. Design D4 to D6, D10. Scenarios tagged `[suite]` are the E5 conformance ids and are not restated: they run through `runSyncConformance` and are listed in the report.

## ADDED Requirements

### Requirement: The cloud receiver passes the sync-v1 suite
`packages/sync-store-pg/conformance/pg-sync-factory.ts` SHALL build a `SyncServerUnderTest` over PostgreSQL (database `pos_sync`, role `pos_sync_app`) with every hook and the same options as `createInMemorySyncServer` (including `bodyValidator`), and one test file SHALL call `runSyncConformance('pg-cloud', factory, {role: 'CLOUD'})`. The recall routes SHALL answer 404 `NOT_SUPPORTED`. All registered tests SHALL pass with 0 failures and 0 skipped, including both chaos transports over 200 scripted sales and the kill sweep.

#### Scenario: [suite] Full run in role CLOUD
- **WHEN** the database test project runs the suite file with `--runInBand`
- **THEN** every id of `CONFORMANCE_TEST_IDS` for role `CLOUD` SHALL pass and the report SHALL list the count

#### Scenario: Chaos over 200 sales ends with exactly 200 rows
- **WHEN** the reference driver uploads 200 scripted sales through the chaos transport (drop, duplicate, reorder, kill) on each of the 20 seeds
- **THEN** `SELECT count(*) FROM sync_item WHERE tenant_id = $1 AND kind = 'SALE'` SHALL be 200 for each seed, the mark SHALL be 200 and `sync_gap` SHALL hold 0 rows in state `OPEN`

#### Scenario: Layer L5 proof
- **WHEN** `runLayerProof('L5', 'CLOUD', factory)` of `duplicate-layers.json` runs
- **THEN** it SHALL pass against PostgreSQL

### Requirement: Four tenant tables with forced row-level security
The changelog folder `services/sync/db/changelog/core/` SHALL create `sync_terminal`, `sync_item`, `sync_gap` and `sync_alert` (D4) from the tenant-table template, with `ENABLE` and `FORCE ROW LEVEL SECURITY`, a policy for `pos_sync_app` and one for `pos_migrator` bound to `app.tenant_id`, a rollback, and registration in the isolation harness. `sync_item` SHALL grant only `SELECT` and `INSERT` to the application role and SHALL refuse UPDATE and DELETE by trigger.

#### Scenario: Cross-tenant read returns nothing
- **WHEN** the harness inserts one `sync_item` row for `TEN_A` and a transaction with `app.tenant_id` = `TEN_B` selects all rows of the 4 tables
- **THEN** each select SHALL return 0 rows and the harness SHALL report 4 of 4 tables isolated

#### Scenario: Insert with another tenant's id
- **WHEN** a transaction for `TEN_B` inserts a row with `tenant_id` `TEN_A`
- **THEN** the insert SHALL fail with a row-level security violation

#### Scenario: Items are immutable
- **WHEN** the application role runs `UPDATE sync_item SET body_sha256 = ...` and `DELETE FROM sync_item`
- **THEN** both SHALL fail and the row SHALL be unchanged

#### Scenario: Changelog hygiene
- **WHEN** `npm run check:service-changelogs` runs
- **THEN** it SHALL pass with the 4 files `0001` to `0004` in range 0001 to 0199, each with a rollback and an id equal to its file name, and `db:migrate` run twice SHALL change nothing

#### Scenario: Shared header
- **WHEN** a test reads the four files
- **THEN** each SHALL start with `-- shared: sync-store-pg` and contain no object other than its table, its indexes, its policies, its grants and (for `sync_item`) its trigger function

### Requirement: Acceptance matrix in one transaction per request
A request SHALL run in one `withTenant` transaction. The receiver SHALL lock each distinct terminal of the batch with `pg_advisory_xact_lock` in ascending terminal id order before evaluating items, SHALL evaluate items in order with the steps of design D4, SHALL insert with `ON CONFLICT DO NOTHING RETURNING` and re-evaluate once when the insert returns no row, and SHALL answer after `COMMIT`.

#### Scenario: Parallel uploads of the same keys
- **WHEN** two requests upload the same 50 sale keys at the same time from two connections
- **THEN** the answers together SHALL hold 50 `ACCEPTED` and 50 `ALREADY_KNOWN`, and `sync_item` SHALL hold 50 rows

#### Scenario: No deadlock between batches
- **WHEN** one batch holds terminals `T1` then `T2` and another holds `T2` then `T1`, run 100 times in parallel
- **THEN** every request SHALL answer 200 and 0 deadlock errors SHALL be logged

#### Scenario: Commit failure leaves nothing
- **WHEN** `failNextCommit` is armed and a batch of 10 new items is uploaded
- **THEN** the answer SHALL be 503 `UNAVAILABLE`, `storedCount` SHALL be 0 and a retry of the same batch SHALL answer 10 `ACCEPTED`

#### Scenario: Restart keeps keys, mark and gaps
- **WHEN** sequences 1 to 3 and 7 are accepted, the receiver is restarted over the same database and sequence 5 arrives
- **THEN** sequence 5 SHALL be `ACCEPTED` and fill part of the gap range 4 to 6 (ranges 4 and 6 remain `OPEN`)

#### Scenario: Row 4 across kinds
- **WHEN** a `TILL_EVENT` is stored with UUID `U9` and a `SALE` of another terminal arrives with `U9`
- **THEN** the sale SHALL be `REJECTED` `UUID_REUSED_DIFFERENT_KEY` and one MEDIUM alert SHALL exist

#### Scenario: Row 3 wins over row 4
- **WHEN** an item has a known (kind, terminal, sequence) with another UUID, and its own UUID is also known under a third key
- **THEN** the answer SHALL be `UUID_MISMATCH` and the alert details SHALL contain `alsoUuidReused` 1

### Requirement: Gap ranges
Gaps SHALL be stored as ranges. `applyToRanges` SHALL be a pure function with no database access. After any sequence of accept, confirm and fill operations the ranges of a terminal SHALL be sorted, non-overlapping, and adjacent ranges of equal state SHALL be merged.

#### Scenario: One row for a large jump
- **WHEN** sequence 1,000,001 arrives for a terminal with mark 1
- **THEN** `sync_gap` SHALL hold 1 row `(2, 1000000, OPEN)` and the answer SHALL carry `missingCount` 999,999 and 1 range

#### Scenario: Property test against a per-number model
- **WHEN** 1,000 seeded random operations (accept sale at a random sequence in 1 to 60, confirm with a random resolution, fill) run on `applyToRanges` and on a naive model that keeps one state per number
- **THEN** after each operation the expanded ranges SHALL equal the model, the invariants SHALL hold, and a deliberately overlapping insert SHALL be caught by the invariant check

#### Scenario: Answer lists at most 20 ranges
- **WHEN** a terminal has 25 open gap ranges
- **THEN** an `ACCEPTED_WITH_GAP` answer and `getHighWaterMark` SHALL list the first 20 in ascending order, with `missingCount` and `openGapCount` counting all 25

### Requirement: Alerts are durable, deduplicated and free of bodies
Alert rows SHALL be inserted in the request transaction with `ON CONFLICT (tenant_id, code, dedup_key) DO NOTHING`. `dedup_key` SHALL be the key string, or the terminal id for `COUNTER_ROLLBACK`, or `terminalId:sequence` for `LOST_SEQUENCE`. After commit the `AlertNotifier` SHALL be called once per new row; a failing notifier SHALL leave `notified_at` null and `flushAlerts()` SHALL retry until it succeeds once. `details` SHALL hold strings of at most 128 characters and numbers and never a body, a body hash, a token or a credential.

#### Scenario: Deduplication
- **WHEN** the same row 3 case is replayed 50 times
- **THEN** `sync_alert` SHALL hold 1 row and the notifier SHALL have been called once

#### Scenario: Notifier failure
- **WHEN** the notifier rejects once and `flushAlerts()` runs twice
- **THEN** the answer of the rejected item SHALL still be `REJECTED`, the notifier SHALL have succeeded once in total, and `notified_at` SHALL be set

#### Scenario: Severity and content
- **WHEN** each of the 7 alert codes is raised once
- **THEN** the 3 HIGH and 4 MEDIUM severities SHALL match `ALERT_SEVERITY` and no row SHALL contain the probe text `body-probe-31`

### Requirement: Terminal to store binding and caller scope
The first accepted item of a terminal SHALL insert the `sync_terminal` row with the batch `storeId`. A terminal caller SHALL upload and read only its own terminal id; a branch caller SHALL act for any terminal of its store.

#### Scenario: Store mismatch
- **WHEN** `T1` is bound to `STORE_1` and a branch of `STORE_2` uploads an item of `T1` with `storeId` `STORE_2`
- **THEN** the item SHALL be `REJECTED` `TERMINAL_STORE_MISMATCH` and one HIGH alert SHALL exist

#### Scenario: Terminal reads another terminal
- **WHEN** terminal `T1` asks the high-water mark of `T2`
- **THEN** the answer SHALL be 403 `FORBIDDEN`

### Requirement: Hook for accepted items
`createPgSyncReceiver` SHALL accept an optional `onAccepted(tx, items)` port called inside the request transaction for items that were newly stored (not `ALREADY_KNOWN`), after the insert and before the commit. The default SHALL do nothing. A hook that throws SHALL roll back the whole request (503 `UNAVAILABLE`).

#### Scenario: Hook sees only new items
- **WHEN** a batch of 5 items with 2 already known is uploaded with a recording hook
- **THEN** the hook SHALL receive 3 items and the same transaction handle that inserted them

#### Scenario: Hook failure rolls back
- **WHEN** the hook throws for a batch of 4 new items
- **THEN** the answer SHALL be 503, `sync_item` SHALL hold 0 rows for them and a retry with a working hook SHALL accept all 4

### Requirement: Confirmation hook
`createPgSyncReceiver` SHALL accept an optional `onConfirmed(tx, confirmation)` port, added on 2026-12-23 after finding F-10 of `pos-branch-server-sync-relay`. It SHALL be called inside the transaction of a gap confirmation (route 4) when the confirmation was newly recorded (`RECORDED`), after the gap is updated and before the commit, with the same transaction handle and `{terminalId, sequence, resolution}`. It SHALL NOT be called for `NOT_A_GAP` or `ALREADY_RESOLVED`. The default SHALL do nothing. A hook that throws SHALL roll back the whole request (503 `UNAVAILABLE`) and leave the gap open, so a resend records it again.

#### Scenario: Hook sees only a new confirmation
- **WHEN** a gap is confirmed `CANCELLED` with a recording hook, then the same confirmation is sent again, then a sequence that is no gap is confirmed
- **THEN** the hook SHALL be called once, with the transaction handle that updated the gap, and not for the second and third requests

#### Scenario: Confirmation hook failure rolls back
- **WHEN** the hook throws while a gap is confirmed
- **THEN** the answer SHALL be 503, the gap SHALL stay open and a retry with a working hook SHALL record it and call the hook once

### Requirement: Sale body validator
`createBodyValidator()` SHALL be the default `bodyValidator` of `createPgSyncReceiver` and of the service composition. For an item of kind `SALE` it SHALL first require the body root member `kind` to be the string `SALE` or `RETURN` (`SALE_BODY_KINDS` of `@cc-suit/sync-core`, case sensitive) and otherwise reject with `BODY_KIND_INVALID` (S-1 amendment A-12). It SHALL then reject with `VALIDATION_FAILED` an item whose body root has a member `saleId`, `terminalId` or `sequence` that differs from the key part (`uuid`, `terminalId`, `sequence`) of the same item, and SHALL accept other absent members. For the other three kinds only the identity rule SHALL apply and `kind` SHALL NOT be read. It SHALL run after rows 2 to 4 and before rows 1 and 5, a rejected item SHALL store nothing and raise no alert, and it SHALL be replaceable by composition.

#### Scenario: Sale and return accepted
- **WHEN** a terminal uploads a `SALE` item with body `{"kind":"SALE","total":"1000.00"}` (sequence 1) and a `SALE` item with body `{"kind":"RETURN","total":"-300.00"}` (sequence 2)
- **THEN** both answers SHALL be `ACCEPTED`, the mark SHALL be 2 and no gap SHALL exist

#### Scenario: Other kind value rejected
- **WHEN** a `SALE` item has body `{"kind":"REFUND"}`
- **THEN** the answer SHALL be `REJECTED` with `code` `BODY_KIND_INVALID` and `ackLevel` `NOT_ACKNOWLEDGED`, `sync_item` SHALL hold 0 rows for it and `sync_alert` SHALL hold 0 rows

#### Scenario: Missing, lower-case or non-string kind
- **WHEN** three `SALE` items carry the bodies `{"total":"1.00"}`, `{"kind":"sale"}` and `{"kind":1}`
- **THEN** the three answers SHALL be `REJECTED` with `BODY_KIND_INVALID`

#### Scenario: Kind not read for other kinds
- **WHEN** a `TILL_EVENT` item has body `{"kind":"OPENED"}`
- **THEN** the item SHALL be accepted

#### Scenario: Rejected kind leaves no hole in the answer to a corrected resend
- **WHEN** a `SALE` item with body `{"kind":"REFUND"}` is rejected and the same key is uploaded again with body `{"kind":"RETURN"}`
- **THEN** the first answer SHALL be `REJECTED` `BODY_KIND_INVALID` and the second `ACCEPTED`

#### Scenario: Replay is answered before the validator
- **WHEN** a stored `SALE` item is replayed after the validator has been replaced by one that refuses every body
- **THEN** the answer SHALL be `ALREADY_KNOWN`

#### Scenario: Identity members disagree
- **WHEN** a `SALE` item with key sequence 5 carries a body `{"kind":"SALE","sequence":6}`
- **THEN** the answer SHALL be `REJECTED` `VALIDATION_FAILED` and nothing SHALL be stored

#### Scenario: Members absent
- **WHEN** the body is `{"kind":"SALE","lines":[]}`
- **THEN** the item SHALL be accepted

#### Scenario: Same rules as the conformance fixture
- **WHEN** the A-12 scenarios of E5 (`saleKindValidator`) run against `createBodyValidator()` over the same bodies
- **THEN** every answer SHALL equal the answer of `saleKindValidator`

### Requirement: Receiver and verifier extension points
`createPgSyncReceiver` SHALL accept `role` (`CLOUD` or `BRANCH`, default `CLOUD`), an `ackLevelReader` port (given tenant and keys, returns per key the acknowledgement level and, when a downstream receiver rejected the key, `rejectedBy` and the code; the default answers `CLOUD_ACKNOWLEDGED` for a known key) and a `recall` port (the default answers 404 `NOT_SUPPORTED` for the 5 recall operations). In role `BRANCH` a newly stored item SHALL be answered `BRANCH_ACKNOWLEDGED` unless the reader says otherwise. The matrix, gaps, alerts and status logic SHALL be the same code for both roles. This is the extension surface that P15 uses; nothing else in this package is role specific.

#### Scenario: Default cloud behaviour unchanged
- **WHEN** the receiver is built with defaults
- **THEN** a new item SHALL be answered `CLOUD_ACKNOWLEDGED` and the recall operations SHALL answer 404 `NOT_SUPPORTED`

#### Scenario: Branch role answers level 1
- **WHEN** the receiver is built with `role: 'BRANCH'` and a reader that knows no downstream state, and a new item is uploaded
- **THEN** the answer SHALL be `ACCEPTED` at `BRANCH_ACKNOWLEDGED`, and a replay with a reader that reports level 2 SHALL answer `ALREADY_KNOWN` at `CLOUD_ACKNOWLEDGED`

#### Scenario: Reader reports a downstream rejection
- **WHEN** the reader reports `rejectedBy` `CLOUD` with code `VALIDATION_FAILED` for a key
- **THEN** the status query SHALL answer `REJECTED`, `rejectedBy` `CLOUD`, code `VALIDATION_FAILED`

#### Scenario: Recall port is used
- **WHEN** a recall port that records calls is injected in role `BRANCH` and `listSuspendedSales` is called
- **THEN** the port SHALL be called once with the caller context and its answer SHALL be returned
