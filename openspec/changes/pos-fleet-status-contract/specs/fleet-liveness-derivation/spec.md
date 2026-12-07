# Capability: fleet-liveness-derivation

Example parameters used by the tests (examples, not requirements): heartbeat interval H 10 seconds,
offline after N 30 seconds, online again after M 2 consecutive heartbeats.

## ADDED Requirements

### Requirement: Online or offline is derived from a missing heartbeat
The contract SHALL define that a node is offline when more than N seconds passed since the receive time of
its last heartbeat, measured on the receiver's clock, and that a node never reports itself offline.

#### Scenario: Within N
- **WHEN** the last heartbeat was received at 20 seconds and the time is 45 seconds
- **THEN** the node SHALL be online (25 is not more than 30)

#### Scenario: Beyond N
- **WHEN** the time is 51 seconds
- **THEN** the node SHALL be offline (31 is more than 30)

#### Scenario: Exactly N
- **WHEN** the time is 50 seconds
- **THEN** the node SHALL be online (30 is not more than 30)

#### Scenario: Never seen
- **WHEN** a registered node has sent no heartbeat
- **THEN** its liveness SHALL be `never_seen`, which is not online

#### Scenario: Node clock is not used
- **WHEN** a heartbeat has a sent-at 10 minutes in the past and is received at 20 seconds
- **THEN** liveness SHALL be computed from 20 seconds

### Requirement: Hysteresis on the way back
After an offline period a node SHALL stay offline until M heartbeats arrive in a row, each received within
N seconds of the previous one.

#### Scenario: Recovery needs two
- **WHEN** a node is offline and heartbeats arrive at 60 and 70 seconds
- **THEN** it SHALL be offline at 60 and online at 70

#### Scenario: A gap resets the run
- **WHEN** after an offline period heartbeats arrive at 60, then at 100 (gap 40), then at 110
- **THEN** the node SHALL be offline at 60, still offline at 100 (the run restarts) and online at 110

#### Scenario: A node that was never offline needs no run
- **WHEN** a node sent heartbeats at 0 and 10 and was never beyond N
- **THEN** it SHALL be online from its first heartbeat

#### Scenario: One late heartbeat does not flap
- **WHEN** heartbeats arrive at 0, 10, 35 (gap 25), 45
- **THEN** the node SHALL be online throughout

### Requirement: Parameters are configuration and are validated
H, N and M SHALL be configuration, and a configuration with N less than 2 times H or M less than 1 SHALL be rejected.

#### Scenario: N too small
- **WHEN** H is 10 and N is 15
- **THEN** the configuration SHALL be rejected as invalid

#### Scenario: M below one
- **WHEN** M is 0
- **THEN** the configuration SHALL be rejected as invalid

#### Scenario: Override per tenant is possible
- **WHEN** a tenant has N 60 while the default is 30
- **THEN** the reference function SHALL use 60 for that tenant's nodes

### Requirement: One reference function and shared vectors
The contract SHALL include a pure reference function and `contracts/k9/liveness-vectors.json`, and every
implementation SHALL pass the same vectors.

#### Scenario: Vectors pass the reference function
- **WHEN** the reference function is run over every vector
- **THEN** every expected liveness at every listed time SHALL match

#### Scenario: A different implementation is caught
- **WHEN** a test implementation uses `at least N` instead of `more than N`
- **THEN** the vectors SHALL fail on the exact-N case

#### Scenario: Pure function
- **WHEN** the reference function is called twice with the same history, time and parameters
- **THEN** it SHALL return the same result and SHALL read no clock, database or network

### Requirement: Store-level silence is visible
The contract SHALL state that when all nodes of a store go silent together the receiver cannot tell a
store uplink failure (state S1) from a power failure, and SHALL expose the last reported state with the age
of the last heartbeat.

#### Scenario: Whole store silent
- **WHEN** all 7 nodes of `S-01` stop at 100 seconds
- **THEN** at 131 seconds all SHALL be offline, each with its last reported state and a last-heard age of 31 seconds

#### Scenario: Terminal still reports while the server is silent
- **WHEN** the branch server stops and terminal `T-02` keeps sending state `S2` directly over HTTP
- **THEN** `B-01` SHALL be offline and `T-02` SHALL be online with state `S2`
