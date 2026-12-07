# Capability: supervisor-attention-view

`packages/pos-core/src/reporting/attention.ts` and `features/supervisor`. Design D8.

## ADDED Requirements

### Requirement: The attention list
`attentionItems` SHALL return the items of design D8 with severity, count and detail, omit an item with count zero, and sort by severity (`HIGH`, `MEDIUM`, `INFO`) then code.

#### Scenario: Everything quiet
- **WHEN** nothing needs attention
- **THEN** the list SHALL be empty and the page SHALL show `supervisor.allClear`

#### Scenario: Quarantine and a stuck sale
- **WHEN** one entry is quarantined and one sale is `AWAITING_DOCUMENT`
- **THEN** the list SHALL start with `QUARANTINED_ITEMS` and `SALE_AWAITING_DOCUMENT` (alphabetical inside `HIGH`)

#### Scenario: Thresholds
- **WHEN** the oldest pending entry is 14 minutes old, then 16 minutes old, and a `REQUESTED` journal entry is 4 minutes old, then 6 minutes old
- **THEN** `OLD_PENDING` SHALL appear only for 16 minutes and `JOURNAL_UNANSWERED` only for 6 minutes

#### Scenario: In doubt is explicit
- **WHEN** one journal entry has state `IN_DOUBT` (set by `markInDoubt`) and is 1 minute old, and one `REQUESTED` entry is 1 minute old
- **THEN** `JOURNAL_IN_DOUBT` (HIGH) SHALL appear with count 1 and the entry's `inDoubtReason` in its detail, and `JOURNAL_UNANSWERED` SHALL NOT appear, so the in-doubt item does not depend on age

#### Scenario: Integrity mismatch
- **WHEN** a till of the lookback has an integrity mismatch
- **THEN** `TILL_INTEGRITY_MISMATCH` SHALL appear with the till id in its detail

#### Scenario: Close states
- **WHEN** one close is `PROVISIONAL` and one `ATTENTION`
- **THEN** `TILL_CLOSE_PROVISIONAL` and `TILL_CLOSE_ATTENTION` SHALL appear with counts 1

#### Scenario: Expiries
- **WHEN** the lease is `EXPIRING`, the snapshot `EXPIRING` and the credential `EXPIRED`
- **THEN** `LEASE_EXPIRING`, `SNAPSHOT_EXPIRING` and `CREDENTIAL_EXPIRING` SHALL appear

#### Scenario: Signing events
- **WHEN** the event log holds a `SIGN_PAIR_SUSPECTED`, a `SIGN_UNCHECKED` and a registration in state `EXPIRED`
- **THEN** `SIGNING_PAIR_SUSPECTED` (HIGH), `SIGNING_UNCHECKED` (MEDIUM) and `SIGNING_NOT_REGISTERED` (MEDIUM) SHALL appear with their counts and the signing keys' last 8 characters in the detail

#### Scenario: Information only
- **WHEN** a 426 outcome is the last replica outcome and 2 offline approvals occurred in 24 hours
- **THEN** `UPDATE_REQUIRED` and `OFFLINE_APPROVALS` SHALL appear with severity `INFO`

#### Scenario: Never N2
- **WHEN** the signing level data is shown
- **THEN** only `N0` and `N1` SHALL be possible values and no item SHALL mention `N2`

### Requirement: The page
The supervisor page SHALL need `report.till` or `report.sync`, SHALL list the items with an icon and text per severity, SHALL open the explaining report on Enter, SHALL refresh on a button and on `F5`-free key `R`, and SHALL show a loading state and an error with retry.

#### Scenario: Cashier denied
- **WHEN** a cashier opens the route
- **THEN** the page SHALL show `supervisor.denied` and the approval offer, and the list SHALL not load before an approval

#### Scenario: Supervisor
- **WHEN** a supervisor opens it
- **THEN** the list SHALL load and the first item SHALL have focus

#### Scenario: Keyboard
- **WHEN** a test presses ArrowDown, Enter on `QUARANTINED_ITEMS`
- **THEN** the router SHALL go to the sync report section of the quarantine

#### Scenario: Refresh
- **WHEN** `R` is pressed
- **THEN** the list SHALL reload once and the live region SHALL announce the new count

#### Scenario: Store error
- **WHEN** a source fails
- **THEN** the page SHALL show the error for that source with a retry and still show the others
