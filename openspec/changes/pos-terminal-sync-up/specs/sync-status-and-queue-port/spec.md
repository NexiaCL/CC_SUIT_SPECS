# Capability: sync-status-and-queue-port

The status the client computes, the `QueueStatus` port that P18 reads, the event-log entries the client writes, and the scheduling of cycles. `packages/sync-core/src/client/{status,events,sync-up}.ts`. Design D3, D9, D11.

## ADDED Requirements

### Requirement: Status states and reasons
`status()` SHALL return a `SyncStatus` with the state `UPDATE_REQUIRED` when a 426 was seen and not cleared; otherwise `BLOCKED` when a reason `DEFECT`, `CONFIG`, `AUTH` or `CONTRACT` holds; otherwise `BEHIND` when `consecutiveFailures` is at least 3, the oldest level-0 entry is at least 120 s old, the oldest level-1 entry is at least 600 s old, or `quarantined` is at least 1; otherwise `OK`. `reasons` SHALL list every reason that holds. An empty queue with no failure SHALL be `OK`. The thresholds are placeholders in `config` (OQ-P14-1). `status()` SHALL never throw and SHALL be computed after every cycle.

#### Scenario: Idle and empty
- **WHEN** the queue is empty and no request failed
- **THEN** the state SHALL be `OK`, `reasons` empty, `depth` 0 and `oldestAgeSeconds` 0

#### Scenario: Behind by age
- **WHEN** the oldest level-0 entry was enqueued 119 s ago, then 120 s ago
- **THEN** the state SHALL be `OK` then `BEHIND` with reason `OLDEST_PENDING`

#### Scenario: Behind by failures
- **WHEN** 2 then 3 consecutive requests fail
- **THEN** the state SHALL be `OK` (age permitting) then `BEHIND` with reason `TRANSIENT_FAILURES`

#### Scenario: Level 1 is tolerated longer
- **WHEN** a level-1 entry is 599 s old, then 600 s old
- **THEN** the state SHALL be `OK` then `BEHIND` with reason `AWAITING_CLOUD`

#### Scenario: Quarantine
- **WHEN** one entry is quarantined and the queue is otherwise empty
- **THEN** the state SHALL be `BEHIND` with reason `QUARANTINED`

#### Scenario: Precedence
- **WHEN** a 426 is held, a defect block exists and 5 entries are old
- **THEN** the state SHALL be `UPDATE_REQUIRED` and `reasons` SHALL contain `DEFECT` and `OLDEST_PENDING`

#### Scenario: Recovery
- **WHEN** the block is cleared and a request answers 200
- **THEN** the state SHALL return to `OK` once the queue is below the thresholds, and `lastSuccessAt` SHALL be the time of that answer

#### Scenario: Store failure while computing
- **WHEN** `counts()` rejects
- **THEN** `status()` SHALL return the previous value with a new `updatedAt` and the failure SHALL be logged by code

### Requirement: Queue figures for the heartbeat
`queueStatus.snapshot()` SHALL be synchronous and return `{depth, oldestAgeSeconds}` from the last cycle, where `depth` is `pending + inFlight + awaitingCloud` (quarantined entries are not counted) and `oldestAgeSeconds` is the age in whole seconds, never negative, of the earliest `enqueuedAt` among the heads of `PENDING` level 0 (`oldestPendingAt()`), `list('PENDING', {limit: 1, ackLevel: 1})` and `list('IN_FLIGHT', {limit: 1})`, and 0 when `depth` is 0. It SHALL NOT read the store itself. Both numbers SHALL be integers at or above 0 so that they pass the K9 heartbeat schema `queue` member.

#### Scenario: Figures of the heartbeat example
- **WHEN** the queue has 3 pending at level 0, 1 in flight, 4 at level 1 and 2 quarantined, the oldest pending is 30 s old and the oldest level-1 entry is 90 s old
- **THEN** `snapshot()` SHALL return `{depth: 8, oldestAgeSeconds: 90}`

#### Scenario: Empty
- **WHEN** the queue holds only level-2 entries
- **THEN** `snapshot()` SHALL return `{depth: 0, oldestAgeSeconds: 0}`

#### Scenario: Fresh within one idle period
- **WHEN** a sale is enqueued and `kick()` is called
- **THEN** `snapshot().depth` SHALL include it after the cycle resolves

#### Scenario: No store access
- **WHEN** `snapshot()` is called 1,000 times with a store that counts calls
- **THEN** the store SHALL receive 0 calls

#### Scenario: Schema fit
- **WHEN** `snapshot()` output is validated against the K9 heartbeat `queue` sub-schema in a test (Ajv in test code only)
- **THEN** it SHALL be valid for the 4 scenarios above

### Requirement: Event-log entries
The client SHALL append unchained event-log entries (`chained: false`) of exactly these types with exactly these payloads: `SYNC_UPLOAD_STATE_CHANGED {from, to, reasons}` when the state changes, `SYNC_ENTRY_QUARANTINED {entryId, kind, key, reason}` in the transaction of every quarantine, `SYNC_UPDATE_REQUIRED {supportedMajorVersions}` once per hold, `SYNC_UPLOAD_DEFECT {status, code}`, `SYNC_GAP_CONFIRMED {cancelled, notCompleted, queued, quarantined, lost}` and `SYNC_LEVEL1_UNKNOWN {count, oldestEnqueuedAt}`. The `eventId` SHALL come from `SecureRandomPort.uuid()`. A failed append outside a quarantine transaction SHALL be logged by code and ignored. These entries SHALL NOT be enqueued for upload. The client SHALL NOT write `CONNECTIVITY_CHANGED` (P18) or `sale.sequence.recovered` (P01 through the recovery port).

#### Scenario: State change is written once
- **WHEN** the state goes `OK`, `BEHIND`, `BEHIND`, `OK` over four cycles
- **THEN** two `SYNC_UPLOAD_STATE_CHANGED` events SHALL exist: `OK` to `BEHIND` and `BEHIND` to `OK`

#### Scenario: Quarantine is never silent
- **WHEN** an entry is quarantined and the event append fails inside the transaction
- **THEN** the quarantine SHALL be rolled back and the entry SHALL be handled again in the next cycle

#### Scenario: Not uploaded
- **WHEN** the six event types have been written
- **THEN** the upload queue SHALL hold no entry for them

#### Scenario: Exact type list
- **WHEN** a test collects every `type` the client appends during the whole verification suite
- **THEN** the set SHALL be exactly the 6 types above

#### Scenario: Payload privacy
- **WHEN** a queue body contains the canary `CANARY-7731` and every event type is produced
- **THEN** no payload SHALL contain the canary or any member named `body`, `token`, `authorization`, `pan` or `name`

#### Scenario: Key string in the quarantine payload
- **WHEN** a `SALE` entry is quarantined
- **THEN** `key` SHALL be the key string of the entry (79 characters plus the digits of the sequence, so 81 for sequence 42) and `reason` the quarantine string

### Requirement: Cycle scheduling
After a cycle the next wake SHALL be: immediately after `PROGRESS`; `IDLE_POLL_MS` (5,000 ms, jittered plus or minus 10 percent) after `IDLE`; the backoff delay after `BACKOFF` or `HOLD`; and `IDLE_POLL_MS` after a defect `BLOCKED` (only to observe identity and target changes, nothing is sent). `kick()` and `drainOnce()` SHALL clear a pending timer and run at once. No code in `src/client` SHALL call the global timer functions; only the `timers` port.

#### Scenario: Idle cadence
- **WHEN** the queue is empty and the fake clock runs 60 s
- **THEN** between 10 and 14 cycles SHALL have run and no request SHALL have been sent after the mark check of the first cycle (the one request an empty queue makes, D8)

#### Scenario: Progress runs again at once
- **WHEN** 250 entries are due
- **THEN** the three batches SHALL be sent without waiting for the idle timer

#### Scenario: Kick
- **WHEN** `kick()` is called 1 s after a cycle
- **THEN** a cycle SHALL run at once and the pending timer SHALL be cleared

#### Scenario: Defect block observes changes
- **WHEN** the status is `BLOCKED` with reason `DEFECT`, and the target URL changes
- **THEN** the next idle cycle SHALL clear the block and send the queue

#### Scenario: No global timers
- **WHEN** `src/client` is scanned outside `__tests__`
- **THEN** there SHALL be 0 uses of `setTimeout`, `setInterval`, `Date.now`, `new Date(` and `Math.random`
