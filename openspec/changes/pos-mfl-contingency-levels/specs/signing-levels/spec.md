# Capability: signing-levels

`packages/mfl-core/src/levels/`. The diagram of doc 3 section 7.8 after round 7 as a pure function. N0 and N1 are an analyst proposal not validated with the tax authority or an accountant (UNCONFIRMED); the stability time and the supervisor warning are configuration. Detail in `design.md` D1 to D4.

## ADDED Requirements

### Requirement: Transitions follow the diagram and nothing else
`nextLevelState` SHALL implement the table of `design.md` D2. N0 SHALL go to N1 when the local instance is not ready and a standby or the cloud is ready, and to BLOCKED when none is. N1 SHALL go to N0 only after the local instance has been ready continuously for `stabilitySeconds` (default 120). BLOCKED SHALL go to N0 when the local instance is ready and to N1 when only a fallback is ready.

#### Scenario: Each edge
- **WHEN** a test drives each of the 6 edges of the diagram (N0 to N1, N1 to N0, N1 to BLOCKED, N0 to BLOCKED for a store without a server, BLOCKED to N1, BLOCKED to N0)
- **THEN** each SHALL produce the target phase and `since` SHALL equal the observation time

#### Scenario: Stability boundary
- **WHEN** the local instance becomes ready at t and observations arrive at t + 119 s and t + 120 s
- **THEN** the phase SHALL be N1 at 119 s and N0 at 120 s

#### Scenario: A degraded local is not ready
- **WHEN** the local answer is `degraded`
- **THEN** the phase SHALL move to N1 if a fallback is ready, and `localHealthySince` SHALL be null

#### Scenario: In doubt local
- **WHEN** the local instance is `in_doubt` and the cloud is ready
- **THEN** the phase SHALL be N1

#### Scenario: Standby counts only when ready
- **WHEN** the local instance is down, the standby is `degraded` (not promoted) and the cloud is ready
- **THEN** the phase SHALL be N1 because of the cloud, and with the cloud down it SHALL be BLOCKED

#### Scenario: Anti-flapping
- **WHEN** the local instance alternates `ready` and `down` every 30 seconds for 10 minutes with the cloud ready
- **THEN** the phase SHALL change from N0 to N1 once and SHALL not return to N0

#### Scenario: Store without a branch server
- **WHEN** `hasLocalInstance` is false, and the cloud is ready, then down
- **THEN** the phases SHALL be N0 then BLOCKED and N1 SHALL never occur

### Requirement: Reporting never says N2
`reportedSigningLevel` SHALL return `N0` for N0, `N1` for N1 and `N1` for BLOCKED. `canSign` SHALL be false only for BLOCKED. `warnSupervisor` SHALL be true for N1 and BLOCKED.

#### Scenario: Table
- **WHEN** the three phases are reported
- **THEN** the results SHALL be (`N0`, true, false), (`N1`, true, true) and (`N1`, false, true) for (level, canSign, warn)

#### Scenario: K9 value set
- **WHEN** the reported value is checked against the enum excerpt of `heartbeat.v1.schema.json` kept in `tests/fixtures/k9-signing-level.json` (with the sibling commit id)
- **THEN** it SHALL be a member of the enum and SHALL differ from `N2`

### Requirement: No document when nothing is reachable
While the phase is BLOCKED the module SHALL report `canSign` false. A scripted scenario with the three instances down SHALL show the failing health answers mapped to `down`, `NO_INSTANCE` as the only client outcome and no document issued.

#### Scenario: Everything down
- **WHEN** the health fakes of local, standby and cloud answer `unavailable`, a timeout and a connection error
- **THEN** all three SHALL map to `down`, the phase SHALL be BLOCKED, and the scripted sign attempt SHALL end with `NO_INSTANCE` and zero stored documents

#### Scenario: Recovery
- **WHEN** the cloud returns to `ok`
- **THEN** the phase SHALL become N1 and `canSign` true, and when the local instance has been ready for 120 s it SHALL become N0

### Requirement: Health mapping
`observationFromHealth` SHALL map `ok` to `ready`, `degraded` to `degraded`, `unavailable`, HTTP 5xx, timeouts and transport errors to `down`.

#### Scenario: Mapping
- **WHEN** the six inputs of the requirement are mapped
- **THEN** the outputs SHALL be `ready`, `degraded`, `down`, `down`, `down`, `down`

### Requirement: Meters
`LevelMeter` SHALL accumulate seconds per phase and count transitions from a sequence of states.

#### Scenario: Totals
- **WHEN** a day is simulated with 6 hours at N1 and 30 minutes BLOCKED
- **THEN** the meter SHALL report `n1Seconds` 21,600, `blockedSeconds` 1,800 and `n0Seconds` the remainder of 86,400

### Requirement: Vectors
`levels.vectors.v1.json` SHALL hold 14 scenarios and SHALL equal the output of the module. Its path SHALL be `packages/mfl-core/src/levels/vectors/levels.v1.json`, because acceptance P23 reads it from the sibling repository; the POS repository SHALL hold no copy.

#### Scenario: Stable path
- **WHEN** a test resolves the vector file by the path above
- **THEN** it SHALL exist, parse, hold 14 scenarios with the members `config`, `observations` and the expected `phase`, `reported`, `canSign` and `warn`, and its `$comment` SHALL name the consumer P23 and say that the file is read from the sibling and never copied

#### Scenario: Regeneration
- **WHEN** the generator test rebuilds the file
- **THEN** it SHALL be byte-equal to the committed file, and a changed stability time SHALL change it
