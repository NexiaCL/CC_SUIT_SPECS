# Capability: chile-numbering-and-offline

`packages/country-cl/src/numbering/` and `src/offline/`. Implements `NumberingPolicy` and `OfflinePolicy` of `pos-mfl-fiscal-port` D8. Detail in `design.md` D3, D6.

## ADDED Requirements

### Requirement: Numbering is a pure leased-range policy
`numberingPolicy.model` SHALL be `leased_range`. `next` SHALL return the lowest unassigned number of the lease, `LEASE_EXPIRED` when there is no lease or `now` is at or after `expiresAt`, and `LEASE_EXHAUSTED` after `last`. It SHALL return series `null`, SHALL never return a number outside `[first, last]` and SHALL never lower `lastAssigned`. `checkLeaseSet` SHALL return a violation naming both ids for any two overlapping leases of one kind.

#### Scenario: Property test
- **WHEN** 1,000 seeded random sets of non-overlapping leases (seeds 1 to 1,000, 2 to 6 leases per set, ranges of 1 to 50 numbers) are driven through `next` until exhaustion
- **THEN** no number SHALL be produced twice across the set, every number SHALL lie in its lease, and `checkLeaseSet` SHALL return no violation

#### Scenario: Mutation case
- **WHEN** one lease of a set is widened to overlap its neighbour by one number
- **THEN** `checkLeaseSet` SHALL return a violation and the property test SHALL fail for that set (the test asserts the failure)

#### Scenario: Expiry boundary
- **WHEN** `now` equals `expiresAt`
- **THEN** `next` SHALL return `LEASE_EXPIRED`

#### Scenario: Last number
- **WHEN** `lastAssigned` equals `last - 1`, then `last`
- **THEN** the first call SHALL return `last` and the second SHALL return `LEASE_EXHAUSTED`

#### Scenario: Low balance
- **WHEN** a lease has `first` 1, `last` 100 and `lastAssigned` 90, and the threshold is 10
- **THEN** `isLowBalance` SHALL be true, and false for `lastAssigned` 89

### Requirement: Offline policy refuses or issues, nothing else
`decide(situation)` SHALL return `refuse` with `CLOCK_ANOMALY` when `now` is before `lastSignatureAt` or differs from `lastTrustedTime` by more than `maxClockSkewSeconds`; else `LEASE_EXPIRED` when there is no lease or it is expired; else `LEASE_EXHAUSTED` when `remaining` is 0 or less; else `INSTANCE_UNAVAILABLE` when `maxOfflineSeconds` is set and exceeded; else `issue_now` with the constraint `submission_deadline_days`. No other mode SHALL exist.

#### Scenario: Order of checks
- **WHEN** the lease is expired and `now` is also before `lastSignatureAt`
- **THEN** the decision SHALL be `CLOCK_ANOMALY`

#### Scenario: No lease
- **WHEN** `lease` is null
- **THEN** the decision SHALL be `refuse` with `LEASE_EXPIRED`

#### Scenario: Issue with constraint
- **WHEN** the lease is active, `remaining` is 5 and the clock is consistent
- **THEN** the decision SHALL be `issue_now` and the constraint value SHALL equal the configured `submissionDeadlineDays` (default `30`, UNCONFIRMED, from the user's round 3 statement)

#### Scenario: No deferral and no N2
- **WHEN** a test enumerates the values `decide` returns over 10,000 random situations
- **THEN** the set SHALL be `{issue_now, refuse}` and no `mode` or code SHALL contain `N2` or `defer`
