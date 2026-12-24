# Capability: sync-ack-level-polling

Entries acknowledged at level 1 (branch) wait for level 2 (cloud) by status query, never by re-upload; acknowledged entries are purged after the retention window. `packages/sync-core/src/client/level-one.ts`. Design D7. E5 D6, E4 level-1 semantics.

## ADDED Requirements

### Requirement: Level 1 entries are polled with the status query
When the target is the branch server, each cycle SHALL read the level-1 entries that are due (`list('PENDING', {ackLevel: 1, limit: 500})` pages, `nextRetryAt` null or not after now) and send `POST {base}/sync/v1/uploads/status` with `{apiVersion: "1", keys}` of at most 500 keys per request, each key `{kind, terminalId, sequence, uuid}` from `parseKeyString`. The whole answer SHALL be checked (same length and order, same keys, states and levels inside their enums) before any write. `KNOWN` at `CLOUD_ACKNOWLEDGED` SHALL call `markAcknowledged(entryId, 2, at)`. `KNOWN` at `BRANCH_ACKNOWLEDGED` and `UNKNOWN` SHALL call `scheduleRetry(entryId, {attempts: attempts + 1, nextRetryAt: now + 30,000 ms, jittered by plus or minus 10 percent})`. The client SHALL NOT send a level-1 entry through route 1.

#### Scenario: Cloud confirms
- **WHEN** 10 entries are at level 1, the branch has relayed them and a status query answers `KNOWN` at `CLOUD_ACKNOWLEDGED` for all 10
- **THEN** the 10 entries SHALL be at level 2, `counts()` SHALL report `awaitingCloud` 0 and `acknowledged` 10, and no request to route 1 SHALL have been sent for them

#### Scenario: Cloud not yet reached
- **WHEN** the branch answers `KNOWN` at `BRANCH_ACKNOWLEDGED` for the 10 entries
- **THEN** each entry SHALL stay at level 1 and `PENDING` with `attempts` plus 1 and `nextRetryAt` between 27,000 and 33,000 ms after now, and the next poll SHALL happen only after that time

#### Scenario: Not due yet
- **WHEN** a cycle runs 10 s after the poll above
- **THEN** no status request SHALL be sent

#### Scenario: Two polls per minute
- **WHEN** the fake clock runs 120 s with the cloud unreachable from the branch
- **THEN** between 3 and 5 status requests SHALL have been sent for the 10 entries and `storedWriteCount()` of the receiver SHALL be unchanged

#### Scenario: Keys per request
- **WHEN** 1,200 entries are due
- **THEN** the requests SHALL carry 500, 500 and 200 keys in `enqueuedAt` order

#### Scenario: Cloud target needs no polling
- **WHEN** the target is the cloud and every answer is at level 2
- **THEN** no status request SHALL ever be sent

#### Scenario: Status query fails
- **WHEN** the status request answers 503
- **THEN** the entries SHALL be unchanged except for `scheduleRetry` times and the failure SHALL follow the backoff rules

### Requirement: A cloud rejection seen at the branch quarantines the entry
A status answer `REJECTED` with `rejectedBy` and `code` SHALL call `quarantine(entryId, "<rejectedBy>:<code>", at)` and append `SYNC_ENTRY_QUARANTINED` in the same transaction. The entry SHALL keep its level 1.

#### Scenario: Cloud refused after the branch accepted
- **WHEN** the branch answers `REJECTED`, `rejectedBy` `CLOUD`, `code` `VALIDATION_FAILED` for one of 4 level-1 entries and `KNOWN` at level 2 for the others
- **THEN** that entry SHALL be `QUARANTINED` with reason `CLOUD:VALIDATION_FAILED`, `ackLevel` 1, the other 3 SHALL be at level 2, and `counts()` SHALL report `quarantined` 1

#### Scenario: Never purged
- **WHEN** `purgeAcknowledged` runs with a far future `olderThan`
- **THEN** the quarantined entry SHALL remain

### Requirement: An entry unknown to the branch is reported, not re-sent
An entry whose status is `UNKNOWN` in 10 consecutive polls SHALL write one `SYNC_LEVEL1_UNKNOWN {count, oldestEnqueuedAt}` event (again only when the set of such entries changes), SHALL show the status reason `AWAITING_CLOUD` once its age reaches 600 s (the age rule of `sync-status-and-queue-port`, no separate flag), SHALL keep being polled, and SHALL NOT be uploaded again (E4 never lowers a level and `claimBatch` never returns level 1; open question OQ-P14-6).

#### Scenario: Branch lost the entries
- **WHEN** a branch answers `UNKNOWN` for 3 level-1 entries in 10 consecutive polls
- **THEN** one `SYNC_LEVEL1_UNKNOWN` event with `count` 3 SHALL exist, polling SHALL continue every 30 s, and no request to route 1 SHALL carry those keys

#### Scenario: Branch recovers the entries
- **WHEN** after the event the branch answers `KNOWN` at level 2 for the 3 entries
- **THEN** they SHALL be at level 2 and the reason `AWAITING_CLOUD` SHALL clear

### Requirement: Paging of the level-1 list tolerates equal timestamps
The client SHALL page `list` with the E4 tie-break cursor `{afterEnqueuedAt: last.enqueuedAt, afterEntryId: last.entryId}` (E4 `UploadListOptions` carries `afterEntryId`, so entries that share a millisecond are neither skipped nor repeated). It SHALL read at most 5 pages (2,500 entries) per cycle and SHALL continue with a rotating cursor in the next cycle, wrapping after the last.

#### Scenario: Entries share a millisecond
- **WHEN** 7 level-1 entries have the same `enqueuedAt` and the page limit is 3
- **THEN** all 7 SHALL be polled exactly once in the cycle

#### Scenario: More entries than the page budget
- **WHEN** 3,000 level-1 entries are due
- **THEN** the first cycle SHALL poll the first 2,500, the next cycle SHALL poll the remaining 500 and then wrap, and no entry SHALL wait more than 2 cycles beyond its due time

#### Scenario: One page with equal timestamps longer than the limit
- **WHEN** a page of 500 entries all share one millisecond and more follow
- **THEN** the cursor SHALL move past the last entry read, no entry of that millisecond SHALL be skipped or read twice, and the cycle SHALL not loop

### Requirement: Purge after the retention window
After a cycle and at most once per 3,600,000 ms of monotonic time the client SHALL call `purgeAcknowledged({olderThan: now minus ACK_RETENTION_MS})` with `ACK_RETENTION_MS` defaulting to 30 days (UNCONFIRMED, OQ-P14-2; fallback 30 days). Only the queue repository deletes (level 2, not quarantined).

#### Scenario: Old acknowledged entries are removed
- **WHEN** 5 entries were acknowledged at level 2 31 days ago, 5 at level 2 29 days ago, 2 are at level 1 and 1 is quarantined
- **THEN** `purgeAcknowledged` SHALL be called with `olderThan` 30 days before now, 5 entries SHALL be deleted, and 8 SHALL remain

#### Scenario: Not more than once an hour
- **WHEN** 10 cycles run within 10 minutes
- **THEN** `purgeAcknowledged` SHALL be called once

#### Scenario: Retention is configurable
- **WHEN** `config.ackRetentionMs` is 7 days
- **THEN** `olderThan` SHALL be 7 days before now

#### Scenario: A purge failure does not stop the drain
- **WHEN** `purgeAcknowledged` rejects
- **THEN** the cycle SHALL still resolve with the result of the upload phase and the failure SHALL be logged by code only
