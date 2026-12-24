# Capability: fleet-ingestion

Example data: tenants `T-A` and `T-B`, store `S01` of `T-A` with branch server `B-01` and enrolled terminals
`T-01` to `T-06`. Example parameters: N 30 seconds, M 2, minimum interval 1 second (examples, not requirements).

## ADDED Requirements

### Requirement: HTTP ingestion of K9 heartbeats
The unit SHALL accept `POST /k9/v1/heartbeats` (one heartbeat) and `POST /k9/v1/heartbeats:batch` (up to 100)
with a device credential, SHALL apply the wire rules of contract K9 in the order size, credential, schema,
version, agreement with the credential, minimum interval, and SHALL answer 202 with the acknowledgement.

#### Scenario: Valid heartbeat
- **WHEN** terminal `T-03` of `S01` posts a valid heartbeat with its credential
- **THEN** the response SHALL be 202 with an acknowledgement carrying the message id and the receive time, and one `fleet_node_state` row for `T-03` SHALL hold the reported values

#### Scenario: Batch with one invalid heartbeat
- **WHEN** a relay posts 3 heartbeats of which the second has an unknown field
- **THEN** the response SHALL list three ordered results, 202 for two and 422 `SCHEMA_INVALID` for the second, and the two valid ones SHALL be stored

#### Scenario: Batch above the limit
- **WHEN** 101 heartbeats are posted in one batch
- **THEN** the response SHALL be 413 `TOO_LARGE` and none SHALL be stored

#### Scenario: Rejections follow the contract
- **WHEN** a body is oversized, has version 3, has an unknown field, arrives too soon, or has no credential
- **THEN** the responses SHALL be 413, 426, 422, 429 with `Retry-After`, and 401, with the codes of K9

#### Scenario: Transport-neutral ingestion
- **WHEN** the ingestion function is called directly with claims and a message (as the Phase 2 socket gateway will)
- **THEN** it SHALL apply the same rules and produce the same stored state as the HTTP path

### Requirement: Tenant and node come from the credential
The unit SHALL take the tenant and node from the verified device credential, SHALL write only under that
tenant, and SHALL reject a body that names another tenant, store or node.

#### Scenario: Body names another tenant
- **WHEN** the credential is for `T-A` and the body names `T-B`
- **THEN** the response SHALL be 403 `CREDENTIAL_MISMATCH` and no row of either tenant SHALL change

#### Scenario: Relay cannot speak for a terminal
- **WHEN** the branch server credential is presented with the body of terminal `T-03`
- **THEN** the response SHALL be 403 `CREDENTIAL_MISMATCH`

#### Scenario: Terminal must be enrolled
- **WHEN** a credential is valid but its terminal is `retired` in the registry, or `pending_enrolment`
- **THEN** the response SHALL be 403 and nothing SHALL be stored

#### Scenario: Branch server learned from its first heartbeat
- **WHEN** the first valid heartbeat of branch server `B-01` arrives
- **THEN** a `fleet_node_state` row with node type `branch_server` SHALL be created and the store SHALL from then on expect it

#### Scenario: Cross-tenant isolation
- **WHEN** tenant `T-A` reads the node states
- **THEN** it SHALL see no row of `T-B`

### Requirement: Latest heartbeat wins, duplicates are harmless
Each accepted heartbeat SHALL replace the node's stored state, and a heartbeat with the message id of the
last stored one SHALL be acknowledged without any change.

#### Scenario: Replace
- **WHEN** `T-03` reports cursor 123 and then cursor 124
- **THEN** one row SHALL exist for `T-03` with cursor 124

#### Scenario: Duplicate message id
- **WHEN** the same message is posted twice
- **THEN** both SHALL be acknowledged and the state, `run_count` and transitions SHALL equal those after one

#### Scenario: Reordered delivery
- **WHEN** a relay delivers an older heartbeat after a newer one
- **THEN** the stored state SHALL be that of the last received message, and the next heartbeat of the node SHALL correct it

### Requirement: Ingestion never depends on the master
Ingestion SHALL NOT call the master and SHALL work while the master is unavailable.

#### Scenario: Master down
- **WHEN** the master feed port is told to fail and a heartbeat arrives with an advanced cursor
- **THEN** the heartbeat SHALL be accepted with 202 and a pending propagation sample SHALL be written

### Requirement: No personal data and no raw heartbeat history
The unit SHALL store only the fields of the schema, SHALL keep no raw heartbeat beyond the latest state,
and SHALL NOT log a body or a credential.

#### Scenario: Log scan
- **WHEN** a rejected and an accepted heartbeat are processed and the captured logs are scanned
- **THEN** no credential and no body SHALL appear, only message id, node id, tenant id and the code

#### Scenario: One row per node
- **WHEN** a node sends 1,000 heartbeats
- **THEN** `fleet_node_state` SHALL hold one row for it

## ADDED Requirements

### Requirement: A revoked credential never verifies again
The unit SHALL accept a heartbeat only when the generation of the credential equals the current credential generation of the terminal and the credential carries a key binding.

#### Scenario: Old generation after a new enrolment
- **WHEN** terminal `T-03` enrolled (generation 1), was reissued and enrolled again (generation 2), and a heartbeat arrives with the generation 1 credential
- **THEN** the response SHALL be 401 and no state SHALL change

#### Scenario: Credential without key binding
- **WHEN** a credential has no `cnf` claim
- **THEN** the response SHALL be 401
