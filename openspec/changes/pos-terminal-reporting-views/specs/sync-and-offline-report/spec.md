# Capability: sync-and-offline-report

`packages/pos-core/src/reporting/sync-report.ts`. Design D7.

## ADDED Requirements

### Requirement: Queue, quarantine and journal sections
`syncReport` SHALL return the queue counts, the oldest pending entry and its age in seconds, the first 100 quarantined entries with kind, key, origin, code and time, the number and age of entries at level 1, and the unanswered journal entries split by state (`requested`, `inDoubt`) with the oldest of each and the `inDoubtReason` codes with counts.

#### Scenario: Counts
- **WHEN** the queue holds 3 pending at level 0, 2 at level 1, 1 in flight, 1 quarantined and 4 acknowledged
- **THEN** the report SHALL show those counts with the E4 meaning of each member

#### Scenario: Oldest pending age
- **WHEN** the oldest level-0 entry was enqueued 125 s before now
- **THEN** the age SHALL be 125 seconds and level-1 entries SHALL not affect it

#### Scenario: Quarantine reason parsed
- **WHEN** an entry has reason `CLOUD:UUID_MISMATCH` and another `LOCAL:ITEM_TOO_LARGE`
- **THEN** the report SHALL show origin `CLOUD` and code `UUID_MISMATCH`, and origin `LOCAL` and code `ITEM_TOO_LARGE`

#### Scenario: More than 100 quarantined
- **WHEN** 130 entries are quarantined
- **THEN** the list SHALL hold 100, the total SHALL read 130 and `truncated` SHALL be true

#### Scenario: Unanswered journal
- **WHEN** 2 journal entries have no response, one `REQUESTED` and one `IN_DOUBT` with `inDoubtReason` `WAIT_EXPIRED`
- **THEN** the report SHALL show 2 in total, `requested` 1, `inDoubt` 1, the age of the older one and the reason code with count 1, and no request or response body

#### Scenario: No bodies
- **WHEN** the report object is serialised
- **THEN** it SHALL contain no queue entry `body`, no journal request or response body and no verifier

### Requirement: Offline approvals
The report SHALL list the `APPROVAL_GRANTED` events of the lookback whose scope is `OFFLINE` with time, approver, requester, permission, context, amount or percent and sale id, and the count of the last 24 hours.

#### Scenario: Two offline and one online
- **WHEN** 3 approval events exist, 2 with scope `OFFLINE`
- **THEN** the list SHALL hold the 2 and the 24-hour count SHALL reflect only those inside 24 hours

#### Scenario: Nothing sensitive
- **WHEN** an entry is shown
- **THEN** it SHALL hold no PIN, no verifier and no approval token

### Requirement: State lines
The report SHALL show the replica status (P03: applied sequence, age, level, behind, update required), the device lease (P04), the operator snapshot state (P06) and the credential status (P04), each with its text and level.

#### Scenario: All healthy
- **WHEN** the replica is `FRESH`, the lease `VALID`, the snapshot `VALID` and the credential `OK`
- **THEN** the four lines SHALL show their healthy texts

#### Scenario: Degraded
- **WHEN** the lease is `EXPIRING` and the snapshot `EXPIRED`
- **THEN** the lines SHALL show the warning and error texts with icons

### Requirement: Offline periods when recorded
The event `CONNECTIVITY_CHANGED` with `{from, to}` is written by P18 on every connectivity state change (decision of the S-3 pass) and this report only reads it. When such events exist in the lookback the report SHALL list the periods spent offline from the branch server and from the cloud with start, end and duration; otherwise it SHALL show `reports.offline.notRecorded`.

#### Scenario: Two periods
- **WHEN** events show the cloud offline from 10:00 to 10:42 and from 14:05 to 14:10
- **THEN** the report SHALL list 42 minutes and 5 minutes and a total of 47 minutes

#### Scenario: Still offline
- **WHEN** the last event is a change to offline with no return
- **THEN** the last period SHALL be open with its duration so far

#### Scenario: Not recorded
- **WHEN** no such event exists in the lookback (the fallback only)
- **THEN** the text SHALL show and no period SHALL be invented

### Requirement: Each section reads once and fails alone
`syncReport` SHALL read each source at most once per call, and a failure of one section (a store error) SHALL be reported for that section while the others are returned.

#### Scenario: Journal read fails
- **WHEN** `listUnanswered` rejects
- **THEN** the journal section SHALL carry `error` with the code and the other sections SHALL be present

#### Scenario: Single read
- **WHEN** the report runs with spies
- **THEN** each repository method SHALL be called at most once, except the paged scans
