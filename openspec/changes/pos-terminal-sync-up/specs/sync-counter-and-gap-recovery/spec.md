# Capability: sync-counter-and-gap-recovery

The high-water-mark check (route 3), the counter recovery rule of doc 3 section 6.3, and the gap confirmation (route 4). `packages/sync-core/src/client/counter.ts`. Design D8. E5 D8, risk R-9. The recovery call is P01 `recoverSequenceFloor`, bound by the provider through the `sequenceRecovery` port.

## ADDED Requirements

### Requirement: The mark is read before the first upload of a session
Before the first upload of a session, and again after any cycle that follows a failed one, the client SHALL send `GET {base}/sync/v1/terminals/{terminalId}/high-water-mark?localLastSequence=<n>` with `n = sale.getSequenceState(terminalId).lastSequence` (0 for a terminal that never allocated one). The answer SHALL be validated (`terminalId` equal to ours, non-negative integers, at most 20 gap ranges, `apiVersion` `"1"`). No upload SHALL happen in a session until this call has succeeded once. There SHALL be no option that skips it. The client SHALL use the mark of its own target only.

#### Scenario: First cycle asks first
- **WHEN** a client starts with 5 entries due
- **THEN** the first request SHALL be the GET with `localLastSequence` equal to the store's last sequence, and the upload SHALL follow only after its 200

#### Scenario: Mark query fails
- **WHEN** the GET answers 503
- **THEN** no upload request SHALL be sent in that cycle, the failure SHALL follow the backoff rules, and the next cycle SHALL repeat the GET

#### Scenario: Reconnection
- **WHEN** a cycle failed with 503 and the next one succeeds
- **THEN** the client SHALL call route 3 again before it uploads

#### Scenario: Steady state
- **WHEN** 10 consecutive cycles succeed
- **THEN** route 3 SHALL be called once

#### Scenario: No bypass
- **WHEN** the type test inspects `SyncUpDeps` and `config`
- **THEN** it SHALL find no member that disables the counter check

#### Scenario: Mismatched terminal in the answer
- **WHEN** the answer carries another `terminalId`
- **THEN** it SHALL be a contract error and the counter SHALL not change

### Requirement: Counter recovery after a restore
If `highWaterMark` is greater than the local last sequence the client SHALL call `sequenceRecovery.recover(terminalId, highWaterMark)`, which the provider binds to P01 `recoverSequenceFloor`: one transaction that raises the floor with `raiseSequenceFloor` and appends the event `sale.sequence.recovered {from, to}`. When the mark is not greater, nothing SHALL be written. If the call fails the session SHALL stay unchecked and nothing SHALL be uploaded.

#### Scenario: Restored terminal
- **WHEN** the local last sequence is 25, the receiver mark is 30, and 15 more sales are completed after the recovery
- **THEN** `raiseSequenceFloor` SHALL have been called with 30, one `sale.sequence.recovered {from: 25, to: 30}` event SHALL exist, the 15 new sales SHALL have sequences 31 to 45, and the receiver SHALL hold no `UUID_MISMATCH` alert

#### Scenario: Receiver alert
- **WHEN** the same restore runs against the in-memory receiver
- **THEN** the receiver alert list SHALL hold one `COUNTER_ROLLBACK` (raised by the receiver, not by the client)

#### Scenario: Mark equal or lower
- **WHEN** the local last sequence is 40 and the mark is 38 (drafts were cancelled)
- **THEN** no floor change and no event SHALL be written

#### Scenario: Fresh terminal
- **WHEN** the local last sequence is 0 and the mark is 0
- **THEN** nothing SHALL be written

#### Scenario: Recovery fails
- **WHEN** the recovery transaction fails with `INJECTED_FAULT`
- **THEN** no upload SHALL be sent in the session, the next cycle SHALL repeat the mark check and recovery, and the floor SHALL be raised once and the event written once after the retry

#### Scenario: Old entries of the restored terminal
- **WHEN** the restored queue holds entries 1 to 25 with the same sale ids the receiver already holds
- **THEN** the receiver SHALL answer `ALREADY_KNOWN` and the entries SHALL be acknowledged

#### Scenario: Residual risk is documented
- **WHEN** a restored terminal completes a draft with sequence 27 and a new sale id before it connects
- **THEN** the receiver SHALL answer `REJECTED` `UUID_MISMATCH`, the entry SHALL be quarantined with `BRANCH:UUID_MISMATCH` or `CLOUD:UUID_MISMATCH`, and the case SHALL be listed in the report as the R-9 residual risk for the acceptance run

### Requirement: Gaps are answered from local facts
When an answer was `ACCEPTED_WITH_GAP`, or the last route 3 answer had `openGapCount` above 0, the client SHALL read route 3 (when gaps are dirty), expand `openGaps` ascending to at most 500 numbers per cycle, and send them in requests of at most 100 to `POST {base}/sync/v1/terminals/{terminalId}/gap-confirmations` with `{apiVersion: "1", confirmations: [{sequence, resolution}]}`. The resolution SHALL be: `LOST` when `sale.findByKey(terminalId, n)` is null; `CANCELLED` for status `CANCELLED`; `NOT_COMPLETED` for `DRAFT` or `SUSPENDED`; `QUARANTINED` for `COMPLETED` when the sale key string is in the quarantine set; `QUEUED` for any other `COMPLETED` sale. A request SHALL write one `SYNC_GAP_CONFIRMED` event with counts per resolution only. Gaps SHALL NOT block uploads.

#### Scenario: Cancelled draft leaves a gap
- **WHEN** sequences 1, 2 and 4 are uploaded, sequence 3 is a `CANCELLED` draft, and the receiver answers sequence 4 `ACCEPTED_WITH_GAP`
- **THEN** the client SHALL send one confirmation `{sequence: 3, resolution: 'CANCELLED'}`, the answer `RECORDED` SHALL be accepted, one `SYNC_GAP_CONFIRMED {cancelled: 1}` event SHALL exist, and a later route 3 answer SHALL list no open gap

#### Scenario: Each resolution
- **WHEN** open gaps are 10 (cancelled), 11 (draft), 12 (suspended), 13 (completed and quarantined), 14 (completed and queued), 15 (no row)
- **THEN** the resolutions SHALL be `CANCELLED`, `NOT_COMPLETED`, `NOT_COMPLETED`, `QUARANTINED`, `QUEUED`, `LOST`

#### Scenario: Lost sequence alert
- **WHEN** a gap number has no local row
- **THEN** the receiver SHALL raise `LOST_SEQUENCE` for it (receiver side) and the confirmation outcome SHALL be `RECORDED`

#### Scenario: Large jump
- **WHEN** the receiver lists the range 1,000 to 1,000,000
- **THEN** the first gap cycle SHALL confirm 500 numbers in 5 requests of 100, the cycle SHALL resolve `PROGRESS`, and the next cycle SHALL confirm the next 500

#### Scenario: Already resolved
- **WHEN** the receiver answers `ALREADY_RESOLVED` or `NOT_A_GAP` for a number
- **THEN** the cycle SHALL continue without error

#### Scenario: Gaps never block
- **WHEN** 3 gaps are open and 10 entries are due
- **THEN** the 10 entries SHALL be uploaded in the same cycle

#### Scenario: Counts only in the event
- **WHEN** `SYNC_GAP_CONFIRMED` is written
- **THEN** its payload SHALL hold exactly the five counters and nothing else

#### Scenario: Confirmation request fails
- **WHEN** the confirmation request answers 503
- **THEN** the gaps SHALL be asked again after the backoff and no entry SHALL change
