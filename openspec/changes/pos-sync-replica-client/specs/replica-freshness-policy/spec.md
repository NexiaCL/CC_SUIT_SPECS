# Capability: replica-freshness-policy

`packages/replica-client/src/freshness`. Age, versions behind, levels, `canSell`. Design D6. Acceptance criterion 10.

## ADDED Requirements

### Requirement: Levels from age and policy
`evaluateFreshness` SHALL return `NEVER_SYNCED` when `getCursorState()` is null or the state has `mode` `SNAPSHOT` with `appliedSeq` 0 (a first snapshot that has not finished), `BLOCK` when `blockAfterSeconds` is set and the age is at least that, `WARN` when the age is at least `warnAfterSeconds`, otherwise `FRESH`. Age SHALL be the injected clock minus `appliedAt`, in whole seconds, never negative.

#### Scenario: Boundaries with the default policy
- **WHEN** the ages are 0, 86,399 and 86,400 seconds with `{warnAfterSeconds: 86400, blockAfterSeconds: null}`
- **THEN** the levels SHALL be `FRESH`, `FRESH` and `WARN`

#### Scenario: Block policy
- **WHEN** the policy is `{warnAfterSeconds: 86400, blockAfterSeconds: 172800}` and the ages are 172,799 and 172,800
- **THEN** the levels SHALL be `WARN` and `BLOCK`

#### Scenario: Never synced
- **WHEN** the store is empty, and when a first snapshot is at page 2 of 3
- **THEN** both SHALL be `NEVER_SYNCED` with `ageSeconds` null

#### Scenario: Clock behind the stored time
- **WHEN** the clock is 5 minutes earlier than `appliedAt`
- **THEN** `ageSeconds` SHALL be 0 and `status().clockSkew` SHALL be true

### Requirement: `canSell` follows the level
`canSell` SHALL be true for `FRESH` and `WARN` and false for `BLOCK` and `NEVER_SYNCED`. `updateRequired` SHALL not change it.

#### Scenario: Truth table
- **WHEN** the four levels are evaluated with and without `updateRequired`
- **THEN** `canSell` SHALL be true, true, false, false in both cases

#### Scenario: Stale replica with the policy set
- **WHEN** the replica is 3 days old and the tenant policy blocks after 2 days
- **THEN** `canSell` SHALL be false and the reason SHALL be `REPLICA_TOO_OLD`

#### Scenario: Stale replica with no block policy
- **WHEN** the replica is 3 days old and `blockAfterSeconds` is null
- **THEN** `canSell` SHALL be true and the level SHALL be `WARN`

### Requirement: Versions behind the head
`checkHead()` SHALL read the head, never write, and `status().behind` SHALL be `max(0, latestSeq - appliedSeq)` or null when no head was read.

#### Scenario: Behind by 7
- **WHEN** the head says `latestSeq` 130 and `appliedSeq` is 123
- **THEN** `behind` SHALL be 7

#### Scenario: Head unreachable
- **WHEN** the head request fails
- **THEN** `behind` SHALL be null, the outcome SHALL be `TRANSIENT` or `AUTH_REQUIRED`, and nothing SHALL be written

#### Scenario: Ahead of the head
- **WHEN** `appliedSeq` is above `latestSeq`
- **THEN** `behind` SHALL be 0

### Requirement: Heartbeat fields
`report()` SHALL return `{cursor: appliedSeq, schemaVersion, reportedAt}` with `reportedAt` from the injected clock, the three fields of the K4 heartbeat, and nothing else.

#### Scenario: Shape
- **WHEN** `report()` is called after the applied sequence is 123
- **THEN** it SHALL have exactly the keys `cursor`, `schemaVersion`, `reportedAt` and `cursor` SHALL be 123
