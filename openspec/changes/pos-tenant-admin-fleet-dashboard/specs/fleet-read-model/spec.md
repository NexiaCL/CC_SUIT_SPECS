# Capability: fleet-read-model

Example parameters: N 30, M 2 (examples, not requirements). Receive times are in seconds on the
receiver's clock.

## ADDED Requirements

### Requirement: Liveness derived from a missing heartbeat
The unit SHALL derive the liveness of a node at read time as `never_seen`, `online` or `offline` with the
rule and the vectors of contract K9, using the receiver's clock only.

#### Scenario: Online within N
- **WHEN** the last heartbeat of `T-03` was received at 20 and the time is 45
- **THEN** its liveness SHALL be `online`

#### Scenario: Offline beyond N
- **WHEN** the time is 51
- **THEN** its liveness SHALL be `offline`

#### Scenario: Registered terminal never heard
- **WHEN** an enrolled terminal has sent nothing
- **THEN** its liveness SHALL be `never_seen` and no node state row SHALL be required

#### Scenario: Shared vectors
- **WHEN** the shared liveness vectors of K9 are replayed through ingestion and read
- **THEN** every expected liveness SHALL match

#### Scenario: Stored-state derivation equals the reference function
- **WHEN** random heartbeat histories are replayed through ingestion
- **THEN** the liveness read at every probe time SHALL equal the pure reference function of K9

### Requirement: Hysteresis on the way back
After an offline period a node SHALL stay offline until M heartbeats arrive in a row, each within N of the previous one.

#### Scenario: Recovery needs two
- **WHEN** `T-03` was offline and heartbeats arrive at 60 and 70
- **THEN** it SHALL be offline at 60 and online at 70

#### Scenario: Late heartbeat does not flap
- **WHEN** heartbeats arrive at 0, 10, 35 and 45
- **THEN** the node SHALL be online throughout and no transition SHALL be recorded

### Requirement: Transitions for flap history
The unit SHALL write a transition when a node goes offline and when it is online again, at ingest only, and
SHALL expose an offline node that has not returned as an open period.

#### Scenario: Offline and back
- **WHEN** `T-03` sends at 0 and 10, is silent, sends at 60 and 70
- **THEN** transitions SHALL be recorded as `online` to `offline` at 40 and `offline` to `online` at 70

#### Scenario: Never returns
- **WHEN** `T-03` sends at 0 and 10 and nothing after
- **THEN** no transition SHALL be recorded, and the history of `T-03` read at 100 SHALL show an open offline period since 40

#### Scenario: Flap count
- **WHEN** a node has 3 offline periods in the last hour
- **THEN** its `flaps_last_hour` SHALL be 3

### Requirement: Per-tenant parameters
N, the heartbeat interval and M SHALL come from configuration with an optional per-tenant override, and an
invalid override SHALL be refused.

#### Scenario: Override
- **WHEN** tenant `T-A` sets N to 60
- **THEN** its nodes SHALL be derived with 60 and tenant `T-B` with the default

#### Scenario: Invalid override
- **WHEN** N is set to 15 with a heartbeat interval of 10, or M to 0
- **THEN** the response SHALL be 422 `VALIDATION_FAILED` and nothing SHALL change

#### Scenario: Role required
- **WHEN** a user without role `tenant_admin` writes the settings
- **THEN** the response SHALL be 403

### Requirement: Retention
The unit SHALL delete transitions and samples older than the history retention and node state not heard
for the node retention, per tenant, with a command.

#### Scenario: History retention
- **WHEN** `fleet:cleanup --tenant T-A` runs with a history retention of 30 days
- **THEN** transitions and samples older than 30 days SHALL be deleted and newer ones SHALL remain

#### Scenario: Node retention
- **WHEN** a node has not been heard for 91 days with a retention of 90
- **THEN** its state row SHALL be deleted and an enrolled terminal SHALL still appear as `never_seen`

#### Scenario: Other tenants untouched
- **WHEN** the command runs for `T-A`
- **THEN** no row of `T-B` SHALL change

### Requirement: Tenant isolation on every table
The unit SHALL enable and force row-level security with a tenant policy on `fleet_node_state`,
`fleet_liveness_transition`, `fleet_propagation_sample`, `fleet_store_head` and `fleet_setting`.

#### Scenario: Cross-tenant probes
- **WHEN** the isolation harness reads and writes the five tables as tenant A against tenant B's rows
- **THEN** every probe SHALL return zero rows or be refused

#### Scenario: No tenant setting
- **WHEN** a connection has no tenant setting
- **THEN** it SHALL see zero rows of the five tables
