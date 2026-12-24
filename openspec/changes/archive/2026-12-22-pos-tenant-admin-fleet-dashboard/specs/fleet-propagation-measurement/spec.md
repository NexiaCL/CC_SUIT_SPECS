# Capability: fleet-propagation-measurement

Measures the 20 second price propagation target of `02-technical-architecture.md` section 6.12 from
heartbeats and the master's commit time. Example: feed entry 124 committed at receiver time 1000 seconds.

## ADDED Requirements

### Requirement: A sample is created when a node's cursor advances
When an accepted heartbeat advances the cursor of a node, the unit SHALL write one sample for the node and
the new cursor with `pending` outcome, recording the applied time converted to the receiver clock.

#### Scenario: Cursor advances
- **WHEN** terminal `T-03` reported cursor 123 and now reports cursor 124 with `appliedAt` 1007.5 on its clock and a clock offset of 500 ms
- **THEN** one sample for `(T-03, 124)` SHALL exist with applied time 1007.0 on the receiver clock

#### Scenario: Cursor unchanged
- **WHEN** a heartbeat repeats cursor 124
- **THEN** no new sample SHALL be written

#### Scenario: Duplicate delivery
- **WHEN** the same advancing heartbeat is delivered twice
- **THEN** one sample SHALL exist

### Requirement: Lag is computed from the master's commit time
The unit SHALL obtain the commit time of the new cursor `seq` from the master through a port, lazily, and SHALL
compute `lag_ms` as the applied time on the receiver clock minus the commit time.

#### Scenario: Measured lag
- **WHEN** entry 124 was committed at 1000 and `T-03` applied it at 1007.0 on the receiver clock, online throughout
- **THEN** the sample SHALL be `measured` with a lag of 7,000 ms

#### Scenario: Lazy resolution
- **WHEN** the propagation report is read with 3 pending samples and the master answers
- **THEN** the 3 SHALL be resolved in that call, bounded by the per-call limit

#### Scenario: Master unavailable
- **WHEN** the master port fails during resolution
- **THEN** the report SHALL still answer 200 with the pending count, and the samples SHALL stay pending until a later call

#### Scenario: Unresolved after retention
- **WHEN** a pending sample is older than the history retention
- **THEN** it SHALL become `unavailable`

### Requirement: Exclusions are counted by reason
A sample SHALL be excluded, never dropped silently, when the node was offline in the window, its clock
offset is unusable, or the terminal was not enrolled at the commit time.

#### Scenario: Offline in the window
- **WHEN** entry 124 was committed at 1000, `T-04` sent at 990 and next at 1045 with cursor 124
- **THEN** the sample SHALL be `excluded_offline` (silent for 45 seconds from the later of 990 and 1000, more than N of 30)

#### Scenario: Online throughout
- **WHEN** `T-04` sent at 1000, 1010 and 1020 and reports cursor 124 at 1020
- **THEN** the sample SHALL be `measured`

#### Scenario: Clock offset unusable
- **WHEN** the clock offset is null, or 1,500 ms with a limit of 1,000 ms, or the lag would be negative
- **THEN** the sample SHALL be `excluded_clock`

#### Scenario: Not enrolled at commit
- **WHEN** the terminal was enrolled after the commit time
- **THEN** the sample SHALL be `excluded_not_enrolled`

### Requirement: Report
`GET /v1/fleet/propagation?store_id=&window=` SHALL return the number of samples per outcome and, for
measured samples, the share within 20 seconds, p50, p95 and the maximum lag, for the store or the tenant.

#### Scenario: Report over measured samples
- **WHEN** 10 measured samples have lags 3, 4, 4, 5, 6, 7, 8, 9, 12 and 25 seconds
- **THEN** the report SHALL show 10 measured, 9 within 20 seconds (share 0.9), a maximum of 25 seconds, and the p50 and p95 by the nearest-rank method (p50 6 seconds, p95 25 seconds)

#### Scenario: Exclusions listed
- **WHEN** there are 2 `excluded_offline`, 1 `excluded_clock` and 3 `pending`
- **THEN** the report SHALL list those counts beside the measured figures

#### Scenario: Empty window
- **WHEN** there are no samples
- **THEN** the response SHALL be 200 with zero counts and null statistics

#### Scenario: Per-tenant authorization
- **WHEN** a user of `T-A` asks for the propagation of a store of `T-B`
- **THEN** the response SHALL be 404

### Requirement: The measurement is of the mechanism, not a pass line
This change SHALL report the lag and SHALL NOT fail a build or raise an alert on the 20 second target.

#### Scenario: Target is not enforced here
- **WHEN** a simulated node applies an entry after 25 seconds
- **THEN** the sample SHALL be recorded as measured with 25,000 ms and no error SHALL occur
