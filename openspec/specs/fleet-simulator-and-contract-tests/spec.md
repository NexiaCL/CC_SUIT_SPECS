# fleet-simulator-and-contract-tests Specification

## Purpose
TBD - created by archiving change pos-fleet-status-contract. Update Purpose after archive.
## Requirements
### Requirement: Deterministic node simulator
The repository SHALL provide a node simulator in `test-support/k9/` that builds a fleet from a
description, runs on a virtual clock, and emits K9 messages to a sink, to an in-memory reference receiver
or to an HTTP client, with no dependency on application code.

#### Scenario: Reference fleet
- **WHEN** the simulator builds 4 stores of 6 terminals with a branch server in 3 of them
- **THEN** it SHALL emit heartbeats for 24 terminals and 3 branch servers, each valid against the schema

#### Scenario: Deterministic
- **WHEN** the same description and the same seed are run twice
- **THEN** both runs SHALL produce identical message sequences

#### Scenario: Virtual clock
- **WHEN** the clock is advanced by 60 seconds
- **THEN** no real time SHALL pass and every node SHALL have sent heartbeats at its interval

#### Scenario: Scripted silence
- **WHEN** terminal `T-03` is scripted silent from 100 to 160 seconds
- **THEN** it SHALL send no heartbeat in that window and SHALL resume at 160

#### Scenario: Scripted lagging cursor
- **WHEN** a terminal is scripted to apply seq 124 after a 7 second delay from its hint
- **THEN** its heartbeats SHALL show cursor 123 until the delay passes and cursor 124 with `appliedAt` set to the apply time afterwards, and it SHALL send a heartbeat at the next allowed time after the change

#### Scenario: Scripted signing level and state
- **WHEN** a terminal is scripted to move from `S0` and `N0` to `S2` and `N1`
- **THEN** its next heartbeat SHALL carry `S2` and `N1`

#### Scenario: Clock offset
- **WHEN** a node is scripted with a clock 2,000 milliseconds ahead
- **THEN** its heartbeat SHALL report a clock offset near 2,000 after the first acknowledgement and null before it

#### Scenario: Deliberately invalid traffic
- **WHEN** the simulator is asked for an invalid heartbeat of each kind (missing field, extra property, oversize, wrong tenant, bad state)
- **THEN** each SHALL be rejected by the reference receiver with its documented code

#### Scenario: Duplicates and reordering
- **WHEN** the simulator is asked to duplicate and reorder a delivery
- **THEN** the reference receiver SHALL end in the same stored state as for the in-order delivery

### Requirement: Golden examples
The repository SHALL contain golden examples for the terminal heartbeat, the branch server heartbeat, the
hint, the acknowledgement and the rejection, each validated by the schema in the test suite.

#### Scenario: Examples validate
- **WHEN** the contract test validates every file in `contracts/k9/examples/`
- **THEN** all SHALL pass, and a terminal heartbeat example without `tenantId` SHALL fail

#### Scenario: Schema change without example change
- **WHEN** a schema file changes and no example changes
- **THEN** the drift test SHALL fail (the hash of the schema is stored with the examples)

### Requirement: Consumer-driven expectations in both directions
The repository SHALL hold consumer expectation files for the fleet read model and for the hint gateway,
and SHALL verify them against the simulator and the examples (provider side) and against the schema
(consumer side).

#### Scenario: Provider verification
- **WHEN** the verification runs every expectation against the simulator output
- **THEN** every field and enumeration value named by an expectation SHALL be present and valid

#### Scenario: Consumer expects a field the schema lacks
- **WHEN** an expectation file names a field that the schema does not define
- **THEN** the consumer-side test SHALL fail naming the expectation and the field

#### Scenario: Provider drops a field
- **WHEN** the schema removes `signingLevel`
- **THEN** the verification SHALL fail naming the read model expectation

#### Scenario: Hint gateway expectation
- **WHEN** the hint gateway expectation is verified
- **THEN** it SHALL accept exactly the hint fields of the schema and no data field

### Requirement: Reference receiver for wire conformance
The test support SHALL include an in-memory reference receiver that implements the wire rules of the
contract (authentication through a fake verifier, scoping, limits, minimum interval, duplicates), so that
the HTTP fallback and the socket frames are tested without a service.

#### Scenario: Receiver applies every wire rule
- **WHEN** the conformance suite runs all scenarios of `fleet-transport-and-auth` against the reference receiver
- **THEN** all SHALL pass

#### Scenario: Receiver is not production code
- **WHEN** the production build is created
- **THEN** it SHALL NOT include `test-support/k9/`

### Requirement: Handoff to the POS producer
The repository SHALL document how the POS repository imports the schemas, examples, liveness vectors and
the simulator, and SHALL extend the shared drift check to cover them.

#### Scenario: Drift detected
- **WHEN** the copy of the schema in a consumer checkout differs from `contracts/k9/`
- **THEN** the drift check SHALL exit non-zero naming the file

