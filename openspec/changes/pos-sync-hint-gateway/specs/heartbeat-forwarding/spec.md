# Capability: heartbeat-forwarding

The `$default` route: heartbeat frames from a node, forwarded to the TENANT_ADMIN K9 ingest. Design D5. The ingest is a fake HTTP server built from the K9 reference receiver rules; the golden heartbeat examples come from `vendor/k9`.

## ADDED Requirements

### Requirement: Frame checks before any forwarding
For each frame the gateway SHALL, in this order: refuse a frame over 2,048 bytes with a `heartbeat-rejected` frame (`TOO_LARGE`, `messageId` null) before parsing; apply the minimum interval of 1,000 ms per connection with a single conditional update and answer `TOO_FREQUENT` without calling the ingest; refuse an expired token with `UNAUTHENTICATED` and close the connection; refuse a frame whose `type` is not `heartbeat` with `SCHEMA_INVALID`; then forward.

#### Scenario: Oversize
- **WHEN** a frame of 2,049 bytes arrives
- **THEN** the answer frame SHALL validate against `heartbeat-rejected.v1.schema.json` with code `TOO_LARGE` and `messageId` null, and the ingest SHALL receive 0 requests

#### Scenario: Too frequent
- **WHEN** two frames arrive 400 ms apart on one connection
- **THEN** the second SHALL be answered `TOO_FREQUENT` with its `messageId` and the ingest SHALL have received 1 request

#### Scenario: Exactly one second
- **WHEN** two frames arrive 1,000 ms apart
- **THEN** both SHALL be forwarded

#### Scenario: Expired token
- **WHEN** a frame arrives after `token_exp`
- **THEN** the answer SHALL be `UNAUTHENTICATED`, the connection SHALL be closed and the ingest SHALL receive 0 requests

#### Scenario: Wrong type
- **WHEN** a frame has `type` `hint`
- **THEN** the answer SHALL be `heartbeat-rejected` `SCHEMA_INVALID` and the ingest SHALL receive 0 requests

### Requirement: Forward with the node's own identity
The gateway SHALL post the frame text unchanged to `K9_INGEST_URL/k9/v1/heartbeats` with `Authorization: Bearer <unsealed token>`, `Content-Type: application/json` and a timeout of 3,000 ms, and SHALL send the answer body back as one frame when the status is 202 (a `heartbeat-ack`) or 4xx (a `heartbeat-rejected`). Validation of the schema and of the scope (`CREDENTIAL_MISMATCH`) SHALL remain in the ingest.

#### Scenario: Accepted heartbeat
- **WHEN** the golden terminal heartbeat is sent
- **THEN** the ingest SHALL receive the identical text with the node's token, and the node SHALL receive the ack frame the ingest returned, validating against `heartbeat-ack.v1.schema.json`

#### Scenario: Scope mismatch is the ingest's answer
- **WHEN** the heartbeat names another store than the token
- **THEN** the node SHALL receive the `heartbeat-rejected` `CREDENTIAL_MISMATCH` frame produced by the ingest and the gateway SHALL not have inspected the store member

#### Scenario: Ingest down
- **WHEN** the ingest answers 503, or does not answer in 3,000 ms
- **THEN** the node SHALL receive no frame, the failure counter SHALL increase, and no retry or queue SHALL exist for that heartbeat

#### Scenario: Latest wins, nothing is buffered
- **WHEN** the ingest is down for 30 s while the node sends 3 heartbeats, and then recovers
- **THEN** the ingest SHALL receive only the heartbeats sent after it recovered

### Requirement: Token sealing
The token SHALL be stored only as `nonce || ciphertext || tag` of AES-256-GCM with additional data `tenantId|connectionId` and the key `GATEWAY_TOKEN_SEAL_KEY`, and SHALL be deleted with the row.

#### Scenario: Round trip
- **WHEN** a token is sealed and unsealed with the same connection id
- **THEN** the text SHALL be equal, and the stored bytes SHALL not contain the token text

#### Scenario: Wrong additional data
- **WHEN** the sealed bytes are unsealed with another connection id or another tenant
- **THEN** unsealing SHALL fail

#### Scenario: Wrong key or short key
- **WHEN** the key is 31 bytes, or a different 32-byte key is used to unseal
- **THEN** the loader SHALL refuse the 31-byte key naming `GATEWAY_TOKEN_SEAL_KEY` and the other key SHALL fail to unseal

#### Scenario: Fresh nonce
- **WHEN** the same token is sealed twice
- **THEN** the two stored values SHALL differ

### Requirement: Tenant and connection scope
A frame SHALL be processed with the tenant of its own connection row (from `gateway_connection_tenant`), and SHALL never use another connection's token.

#### Scenario: Two tenants interleaved
- **WHEN** frames of tenant A and tenant B connections interleave 100 times
- **THEN** each forward SHALL carry the token of its own connection, checked by the fake ingest
