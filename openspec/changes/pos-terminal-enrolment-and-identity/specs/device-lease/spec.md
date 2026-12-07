# Capability: device-lease

`pos-core/src/identity/lease.ts`. The terminal-side lease of doc 3 section 8.5. Design D8. UNCONFIRMED values are placeholders.

## ADDED Requirements

### Requirement: Lease evaluation
`evaluateLease({cursorState, enrolledAt, now, leaseSeconds, expiringWithinSeconds})` SHALL measure the lease from `cursorState.appliedAt` when a cursor state exists, otherwise from `enrolledAt`, SHALL return `VALID`, `EXPIRING` (at most `expiringWithinSeconds` remain) or `EXPIRED` (zero or less remain) with `expiresAt` and `remainingSeconds`, and SHALL use 604,800 s and 86,400 s as the defaults.

#### Scenario: Boundaries with the defaults
- **WHEN** the reference is 0 s, 518,399 s, 518,400 s, 604,799 s and 604,800 s before `now`
- **THEN** the states SHALL be `VALID`, `VALID`, `EXPIRING`, `EXPIRING` and `EXPIRED`

#### Scenario: Remaining time
- **WHEN** the reference is 100,000 s before `now`
- **THEN** `remainingSeconds` SHALL be 504,800 and `expiresAt` SHALL be the reference plus 604,800 s

#### Scenario: Just enrolled
- **WHEN** no cursor state exists and `enrolledAt` is 1 hour ago
- **THEN** the state SHALL be `VALID` with 601,200 s remaining

#### Scenario: A poll renews it
- **WHEN** P03's client confirms a poll at `now`
- **THEN** a fresh evaluation SHALL be `VALID` with 604,800 s remaining

#### Scenario: Clock behind the reference
- **WHEN** `now` is earlier than the reference
- **THEN** `remainingSeconds` SHALL be 604,800, the state `VALID` and `clockSkew` true

### Requirement: Start of a sale depends on the lease, finishing does not
`canStartSale(lease)` SHALL be false only when the state is `EXPIRED`. Nothing in this change SHALL stop an open sale, a tender, a document request or a receipt from finishing, and nothing SHALL delete data.

#### Scenario: Truth table
- **WHEN** the three states are evaluated
- **THEN** `canStartSale` SHALL be true, true and false

#### Scenario: Message
- **WHEN** the state is `EXPIRED`
- **THEN** the reason text key SHALL be `enrolment.lease.expired`, present in both catalogues

#### Scenario: Open sale
- **WHEN** a sale is in `TENDERING` and the lease expires
- **THEN** no function of this change SHALL refuse the sale's next step

### Requirement: Configuration
`deviceLeaseSeconds` and `expiringWithinSeconds` SHALL be configuration values with the defaults above, SHALL be validated as positive integers with `expiringWithinSeconds` below `deviceLeaseSeconds`, and SHALL be labelled placeholders in the code and in the report.

#### Scenario: Bad values
- **WHEN** `deviceLeaseSeconds` is 0, negative, fractional or below `expiringWithinSeconds`
- **THEN** configuration loading SHALL fail naming the setting
