# Capability: till-provisional-close

`packages/pos-core/src/till/confirmation.ts`. A close with data not yet in the cloud is provisional; the state is derived. Design D5 item 5 and D6.

## ADDED Requirements

### Requirement: Provisional at close
The close SHALL set `closeBody.provisional` true when, just before the transaction, an upload entry enqueued up to that moment is not at ack level 2 or is quarantined, and false otherwise.

#### Scenario: Unsynced sales
- **WHEN** 3 `SALE` entries are pending at level 0 and the till is closed
- **THEN** `provisional` SHALL be true

#### Scenario: Everything acknowledged
- **WHEN** all entries are at level 2
- **THEN** `provisional` SHALL be false

#### Scenario: Branch-acknowledged is not enough
- **WHEN** the entries are at level 1 (branch server only)
- **THEN** `provisional` SHALL be true

#### Scenario: The close's own event does not count
- **WHEN** everything else is acknowledged and the close writes its `TILL_CLOSED` entry
- **THEN** `provisional` SHALL still be false (it is computed before the transaction)

#### Scenario: Quarantined entry
- **WHEN** one entry is quarantined
- **THEN** `provisional` SHALL be true

### Requirement: Confirmation is derived
`closeConfirmation(store, till)` SHALL return `CONFIRMED` when no entry enqueued at or before `closedAt` is below level 2 or in flight or quarantined, `PROVISIONAL` when one is below level 2 or in flight, and `ATTENTION` when the oldest offender is quarantined, using at most 4 queries and never writing, and SHALL rely on the E4 guarantee that `list` returns the oldest `enqueuedAt` first (ties by `entryId`).

#### Scenario: Confirms by acknowledgement
- **WHEN** a close made with 3 pending entries is followed by acknowledgement of the 3 at level 2
- **THEN** `closeConfirmation` SHALL change from `PROVISIONAL` to `CONFIRMED` and `closeBody` SHALL be byte-equal to before

#### Scenario: Entries after the close do not count
- **WHEN** a sale is enqueued after `closedAt` and stays pending
- **THEN** the close SHALL be `CONFIRMED` once the earlier entries are at level 2

#### Scenario: Purged entries
- **WHEN** the acknowledged entries were purged after retention
- **THEN** the close SHALL be `CONFIRMED`

#### Scenario: Attention
- **WHEN** an entry enqueued before the close is quarantined
- **THEN** the state SHALL be `ATTENTION` and SHALL stay `ATTENTION` while the entry is quarantined: in v1 E4 and E5 give no way out of quarantine, so the confirmation waits, the till stays provisional-closed (the fallback) and the screen tells the supervisor to open a support case; this change SHALL NOT offer or call any resolve, release or requeue action

#### Scenario: Query count
- **WHEN** the function runs with a spy over the repository
- **THEN** it SHALL call `list` at most 4 times and no write method

### Requirement: The label shows both facts
The summary screen SHALL show the state at the close (`provisional` true or false) and the derived state now, with text and an icon, and an `aria-live="polite"` announcement when the derived state changes while the screen is open.

#### Scenario: Label change
- **WHEN** the derived state changes from `PROVISIONAL` to `CONFIRMED` while the summary is open
- **THEN** the label SHALL change and the live region SHALL announce it once
