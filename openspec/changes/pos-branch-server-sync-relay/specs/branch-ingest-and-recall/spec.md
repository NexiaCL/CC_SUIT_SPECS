# Capability: branch-ingest-and-recall

The sync-v1 routes at role `BRANCH` over PostgreSQL, the level-1 acknowledgement, the recall claim and the high-water mark with the cloud mark. Design D5, D7. Scenarios tagged `[suite]` are E5 conformance ids and run through `runSyncConformance`, not restated.

## ADDED Requirements

### Requirement: The branch receiver passes the sync-v1 suite in role BRANCH
`services/branch-server/tests/conformance/pg-branch-factory.ts` SHALL build a `SyncServerUnderTest` over `pos_branch` with every hook, including `drainRelay(cloud)`, and one test file SHALL call `runSyncConformance('pg-branch', factory, {role: 'BRANCH'})` with all blocks including `recall`, and the layer proof L4 of `duplicate-layers.json`. The in-memory server of E5 SHALL serve as the `cloud` argument of `drainRelay`.

#### Scenario: [suite] Full run in role BRANCH
- **WHEN** the database test project runs the file with `--runInBand`
- **THEN** every id of `CONFORMANCE_TEST_IDS` for role `BRANCH` SHALL pass with 0 failures and 0 skipped

#### Scenario: [suite] Chaos over 200 sales ends with exactly 200 records at the branch and at the cloud
- **WHEN** the reference driver uploads 200 scripted sales through the chaos transport to the branch and the relay drains to the in-memory cloud on each of the 20 seeds
- **THEN** both sides SHALL hold exactly 200 sale records per seed and the terminal queue of the driver SHALL end with 200 entries at level 2

#### Scenario: Body kind rejected at the branch
- **WHEN** a terminal uploads a `SALE` item with body `{"kind":"REFUND"}` and another with no `kind`
- **THEN** both answers SHALL be `REJECTED` with `BODY_KIND_INVALID` and `ackLevel` `NOT_ACKNOWLEDGED`, `sync_item` and `relay_item` SHALL hold 0 rows for them, and a later corrected upload of the same key with `kind` `RETURN` SHALL be `ACCEPTED` at level 1

#### Scenario: Return accepted at level 1 and relayed
- **WHEN** a `SALE`-kind item with body `kind` `RETURN` takes the next sequence after a sale
- **THEN** it SHALL be `ACCEPTED` without a gap, a `relay_item` row `PENDING` SHALL exist in the same transaction, and the status query SHALL show `BRANCH_ACKNOWLEDGED` until the cloud accepts it

#### Scenario: Layer L4 proof
- **WHEN** `runLayerProof('L4', 'BRANCH', factory)` runs
- **THEN** it SHALL pass

### Requirement: Level-1 acknowledgement is durable and carries the relay row
A newly stored item SHALL be inserted into `sync_item` and `relay_item` (state `PENDING`) in one transaction before the answer `ACCEPTED` with `ackLevel` `BRANCH_ACKNOWLEDGED` is sent. A key whose relay row is DONE SHALL be answered `ALREADY_KNOWN` with `ackLevel` `CLOUD_ACKNOWLEDGED`.

#### Scenario: Commit failure
- **WHEN** `failNextCommit` is armed and 5 new items are uploaded
- **THEN** the answer SHALL be 503, `sync_item` and `relay_item` SHALL hold 0 rows for them and no `ACCEPTED` SHALL have been sent

#### Scenario: Replay after the cloud acknowledged
- **WHEN** an item was relayed and its `relay_item` is DONE, then the terminal uploads it again
- **THEN** the answer SHALL be `ALREADY_KNOWN` at `CLOUD_ACKNOWLEDGED` and no new `relay_item` row SHALL exist

#### Scenario: Status after a cloud rejection
- **WHEN** the cloud rejected a relayed key with `VALIDATION_FAILED` and the terminal asks the status
- **THEN** the state SHALL be `REJECTED` with `rejectedBy` `CLOUD` and code `VALIDATION_FAILED`

#### Scenario: Status of an unknown key
- **WHEN** the terminal asks for a key with a known terminal id and sequence but another UUID
- **THEN** the state SHALL be `UNKNOWN` and no alert SHALL be raised

### Requirement: Caller scope on the LAN
A terminal caller SHALL upload and read only its own terminal id; the request `storeId` SHALL equal the server's store (403 `STORE_MISMATCH`); a batch SHALL be limited to 100 items and 1,048,576 bytes (413 `BATCH_TOO_LARGE`).

#### Scenario: Another terminal's items
- **WHEN** terminal `T1` uploads an item whose key terminal is `T2`
- **THEN** the item SHALL be `REJECTED` `TERMINAL_NOT_IN_SCOPE`

#### Scenario: Wrong store
- **WHEN** the batch `storeId` is another store
- **THEN** the answer SHALL be 403 `STORE_MISMATCH` and 0 rows SHALL be written

### Requirement: High-water mark with the cloud mark
`getHighWaterMark` SHALL answer `max(own mark, cloud mark)` where the cloud mark is read through the relay client with a 1,500 ms timeout and cached for 60 s per terminal in `relay_cloud_mark`. When the cloud cannot be reached in time the own mark SHALL be returned. `COUNTER_ROLLBACK` SHALL be raised at the branch only against its own mark.

#### Scenario: Cloud is ahead
- **WHEN** the branch mark of `T1` is 40, the cloud answers 55 and the terminal reports `localLastSequence` 50
- **THEN** the answer SHALL carry `highWaterMark` 55, and no `COUNTER_ROLLBACK` alert SHALL be raised at the branch

#### Scenario: Cloud slow
- **WHEN** the cloud takes 2,000 ms
- **THEN** the answer SHALL carry the own mark within 1,700 ms of the request

#### Scenario: Rollback at the branch
- **WHEN** the own mark is 40 and the terminal reports 30
- **THEN** one MEDIUM alert `COUNTER_ROLLBACK` SHALL exist

#### Scenario: Cache
- **WHEN** two requests for the same terminal arrive within 60 s
- **THEN** the cloud SHALL be called once

### Requirement: Recall claim on PostgreSQL
The five recall routes SHALL implement `pos-sync-upload-contract` design D12 with tables `suspended_sale` and `suspended_sale_claim`: publish with version rule, list (at most 200, ordered by `suspendedAt` then `saleId`), claim with a lease of 900 s where the first claim wins and the second answer is 409 `DENIED` with the holder, release and complete by the holder only. A partial unique index SHALL allow one live claim per sale. Claims SHALL survive a restart.

#### Scenario: [suite] Recall block
- **WHEN** the `recall` block of the suite runs
- **THEN** every `[recall]` scenario SHALL pass

#### Scenario: Two terminals claim at the same time
- **WHEN** two connections claim the same sale at once, 20 times
- **THEN** each round SHALL yield exactly 1 `GRANTED` and 1 `DENIED` and 1 live claim row

#### Scenario: Lease expiry
- **WHEN** the clock passes `leaseExpiresAt` and another terminal claims
- **THEN** the claim SHALL be `GRANTED` and the old claim state SHALL be `EXPIRED`

### Requirement: Behaviour while the cloud is unreachable
With every cloud call failing, the LAN sync routes SHALL keep answering with level-1 acknowledgements, `relay_item` rows SHALL accumulate, and queue depth and oldest age SHALL be readable by the runtime for the heartbeat of P17.

#### Scenario: One hour of outage
- **WHEN** the cloud client fails for 3,600 simulated seconds while 120 sales arrive
- **THEN** all 120 SHALL be `ACCEPTED` at `BRANCH_ACKNOWLEDGED`, `depth` SHALL be 120 and `oldestAgeSeconds` SHALL equal the age of the first item, and after the cloud returns all 120 SHALL reach level 2 with 120 records at the cloud
