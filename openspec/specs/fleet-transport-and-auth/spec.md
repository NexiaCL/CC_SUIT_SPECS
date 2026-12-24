# fleet-transport-and-auth Specification

## Purpose
TBD - created by archiving change pos-fleet-status-contract. Update Purpose after archive.
## Requirements
### Requirement: Outbound socket carries heartbeats and hints
The contract SHALL define that a node opens an outbound connection to the cloud and keeps it, that
heartbeats go up it as `heartbeat` frames and hints come down it as `hint` frames, and that the receiver
answers each heartbeat with a `heartbeat-ack` or a `heartbeat-rejected` frame carrying the message id.

#### Scenario: Heartbeat acknowledged
- **WHEN** terminal `T-03` sends a valid heartbeat with message id `m-1` on the socket
- **THEN** the receiver SHALL answer a `heartbeat-ack` with message id `m-1` and its own receive time

#### Scenario: Heartbeat rejected
- **WHEN** a heartbeat fails schema validation
- **THEN** the receiver SHALL answer `heartbeat-rejected` with the message id and code `SCHEMA_INVALID`, and SHALL NOT echo the body

#### Scenario: Hint travels down the same connection
- **WHEN** the gateway has a new latest seq 124 for store `S-01`
- **THEN** it SHALL send one `hint` frame on the connection of that store and SHALL NOT open a connection to the store

#### Scenario: No inbound port
- **WHEN** the contract conformance test inspects the connection direction
- **THEN** every connection SHALL be opened by the node, and no operation of the contract SHALL require the cloud to open a connection to a node

### Requirement: HTTP fallback for the heartbeat
The contract SHALL define the same heartbeat over HTTP for a node whose socket is not available:
`POST /k9/v1/heartbeats` with one heartbeat and `POST /k9/v1/heartbeats:batch` with several, and the
responses 202, 401, 403, 413, 422, 426 and 429.

#### Scenario: Single heartbeat over HTTP
- **WHEN** a node posts a valid heartbeat with a valid credential
- **THEN** the response SHALL be 202 with the acknowledgement body

#### Scenario: Invalid body
- **WHEN** the body fails the schema
- **THEN** the response SHALL be 422 with code `SCHEMA_INVALID` and no echo of the body

#### Scenario: Oversized body
- **WHEN** the body is larger than the limit
- **THEN** the response SHALL be 413 with code `TOO_LARGE` and the body SHALL NOT be parsed

#### Scenario: Unsupported schema version
- **WHEN** the version is outside the supported range
- **THEN** the response SHALL be 426 with the supported versions

#### Scenario: The hint has no HTTP fallback
- **WHEN** the socket is down
- **THEN** the contract SHALL provide no HTTP delivery of hints and SHALL state that the node polls instead

### Requirement: Relay by a branch server
A branch server SHALL forward the heartbeat of each of its terminals unchanged and with the terminal's
own credential, MAY batch them, and SHALL NOT buffer a heartbeat across an outage.

#### Scenario: Relay without changes
- **WHEN** the branch server relays the heartbeat of `T-03`
- **THEN** the receiver SHALL see the exact message and credential that `T-03` created

#### Scenario: Batch limit
- **WHEN** a relay posts a batch of 101 heartbeats, and in another test 100
- **THEN** the first SHALL be rejected with `TOO_LARGE` and the second SHALL be accepted

#### Scenario: Partial batch
- **WHEN** a batch of 3 contains one invalid heartbeat
- **THEN** the response SHALL list one result per message in order, two accepted and one rejected with its code, and the two valid ones SHALL be stored

#### Scenario: No stale heartbeats after an outage
- **WHEN** the uplink of the store returns after 10 minutes
- **THEN** the relay SHALL send only the latest heartbeat of each terminal, not the missed ones

#### Scenario: Store with no branch server
- **WHEN** terminal `T-02` has no branch server
- **THEN** it SHALL open its own connection or use the HTTP fallback with its own credential

### Requirement: Authentication by device credential and tenant scoping
The receiver SHALL authenticate every heartbeat with the device credential of the node that created it,
SHALL take the tenant and the node from the verified credential, and SHALL reject a body whose
`tenantId`, `storeId` or `nodeId` differs.

#### Scenario: No credential
- **WHEN** a heartbeat arrives with no credential
- **THEN** the response SHALL be 401 `UNAUTHENTICATED` and the body SHALL NOT be parsed

#### Scenario: Body disagrees with the credential
- **WHEN** a credential for tenant `T-A`, terminal `T-03` is used with a body that names tenant `T-B`
- **THEN** the response SHALL be 403 `CREDENTIAL_MISMATCH` and nothing SHALL be stored

#### Scenario: Another node's body
- **WHEN** the credential of `T-03` is used with a body for `T-04`
- **THEN** the response SHALL be 403 `CREDENTIAL_MISMATCH`

#### Scenario: Relay cannot speak for a terminal
- **WHEN** the branch server presents its own credential with the body of terminal `T-03`
- **THEN** the response SHALL be 403 `CREDENTIAL_MISMATCH`

#### Scenario: Expired or revoked credential
- **WHEN** the credential has expired or its node is revoked
- **THEN** the response SHALL be 401

#### Scenario: The credential is never logged
- **WHEN** any rejection is produced
- **THEN** the credential and the body SHALL NOT appear in the response or in the test log capture

### Requirement: Rate and size limits
The receiver SHALL enforce the heartbeat size limit before parsing, SHALL enforce a minimum interval per
node, and SHALL answer an early message with 429 and `Retry-After` on HTTP or `TOO_FREQUENT` on the socket.

#### Scenario: Too frequent
- **WHEN** the same node sends two heartbeats 0.4 seconds apart with a minimum interval of 1 second
- **THEN** the second SHALL be rejected with `TOO_FREQUENT` and the stored state SHALL still be the first

#### Scenario: Another node is not affected
- **WHEN** node `T-04` sends within the same second
- **THEN** it SHALL be accepted

#### Scenario: Cursor change is coalesced
- **WHEN** the cursor of a node changes twice within the minimum interval
- **THEN** the simulator node SHALL send one heartbeat at the next allowed time with the latest cursor

### Requirement: Duplicates and ordering are harmless
The receiver SHALL treat a heartbeat with a message id it has just seen as a duplicate, and the latest
accepted heartbeat of a node SHALL win by receive order.

#### Scenario: Duplicate message id
- **WHEN** the same message is delivered twice
- **THEN** the stored state SHALL equal the state after one delivery and both deliveries SHALL be acknowledged

#### Scenario: Reordered delivery
- **WHEN** a relay delivers heartbeat B (sent-at later) before heartbeat A
- **THEN** the stored state SHALL be that of the last received message, and the node SHALL correct it with its next heartbeat

