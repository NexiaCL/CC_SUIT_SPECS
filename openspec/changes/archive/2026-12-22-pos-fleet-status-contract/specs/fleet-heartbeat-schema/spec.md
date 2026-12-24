# Capability: fleet-heartbeat-schema

Example data: tenants `T-A` and `T-B`, store `S-01`, branch server `B-01`, terminals `T-01` to `T-06`
(identifiers are UUIDs in the schema, these labels stand for them). Numbers are examples, not requirements.

## ADDED Requirements

### Requirement: Heartbeat content
A heartbeat SHALL carry `type`, `schemaVersion`, `messageId`, `nodeId`, `tenantId`, `storeId`, `nodeType`,
`connectivityState`, `feedCursor` (`seq`, `schemaVersion`, `appliedAt`), `queue` (`depth`,
`oldestAgeSeconds`), `signingLevel`, `packageVersion`, `clockOffsetMs` and `sentAt`, and SHALL validate
against a closed JSON Schema in `contracts/k9/` with at least one golden example per node type.

#### Scenario: Terminal heartbeat is valid
- **WHEN** terminal `T-03` of store `S-01` sends type `heartbeat`, version 1, state `S0`, cursor 123 with schema version 1 applied at 2026-12-03T10:00:00Z, queue depth 2 with oldest age 14, signing level `N0`, package version `1.4.2`, clock offset 120 and sent-at 2026-12-03T10:00:05Z
- **THEN** the message SHALL validate

#### Scenario: Branch server heartbeat is valid
- **WHEN** branch server `B-01` sends a heartbeat with node type `branch_server`, state `S0`, cursor 123 and queue depth 0
- **THEN** the message SHALL validate

#### Scenario: Missing required field
- **WHEN** a heartbeat omits `tenantId`, or `feedCursor`, or `signingLevel`
- **THEN** each message SHALL fail validation

#### Scenario: Extra property rejected
- **WHEN** a heartbeat contains any property that the schema does not define, such as `online` or `userName`
- **THEN** the message SHALL fail validation

#### Scenario: Enumerations
- **WHEN** the connectivity state is `S6`, the signing level is `N3`, or the node type is `server`
- **THEN** each message SHALL fail validation

#### Scenario: Cursor never applied
- **WHEN** a new terminal that has applied nothing sends cursor `seq` 0 and `appliedAt` null, and clock offset null
- **THEN** the message SHALL validate

### Requirement: Node type constrains the state
A branch server SHALL report only `S0` or `S1`. A terminal SHALL be able to report `S0` to `S5`.

#### Scenario: Branch server reports a terminal-only state
- **WHEN** a heartbeat with node type `branch_server` has state `S4`
- **THEN** it SHALL fail validation

#### Scenario: Terminal in a store with no server
- **WHEN** terminal `T-02` reports state `S4` and later `S5`
- **THEN** both messages SHALL validate

### Requirement: A node never reports itself online or offline
The schema SHALL define no field through which a node states that it is online or offline.

#### Scenario: Self-reported liveness
- **WHEN** a heartbeat carries `online` true or `status` `offline`
- **THEN** it SHALL fail validation as an unknown property

### Requirement: Hint content carries only a sequence number
A hint SHALL carry `type`, `schemaVersion`, `tenantId`, `storeId`, `feed`, `latestSeq` and `sentAt`, and
nothing else, under a closed schema.

#### Scenario: Valid hint
- **WHEN** the gateway sends type `hint`, version 1, tenant `T-A`, store `S-01`, feed `k4`, latest seq 124 and sent-at 2026-12-03T10:00:07Z
- **THEN** the message SHALL validate

#### Scenario: A hint cannot carry data
- **WHEN** a hint also contains `price`, `data`, `entries` or `rows`
- **THEN** it SHALL fail validation

#### Scenario: Unknown feed
- **WHEN** the feed is `prices`
- **THEN** the hint SHALL fail validation (only `k4` exists in version 1)

### Requirement: Size limits
A heartbeat SHALL be at most 2,048 bytes and a hint at most 512 bytes when serialised, and every string
field SHALL have a maximum length or a fixed pattern.

#### Scenario: Oversized heartbeat
- **WHEN** a heartbeat serialises to 2,049 bytes
- **THEN** the size check SHALL reject it with code `TOO_LARGE`

#### Scenario: Package version pattern
- **WHEN** the package version is `1.4.2` and, in another message, `1.4.2; rm`
- **THEN** the first SHALL validate and the second SHALL fail

#### Scenario: Typical heartbeat is far below the limit
- **WHEN** the golden terminal heartbeat is serialised
- **THEN** its size SHALL be below 1,024 bytes so that the limit has headroom

### Requirement: No personal data and no secrets
No schema or example SHALL define or contain a property that can carry personal data, a sale, a price, a
cost, a credential or a secret.

#### Scenario: Property name scan
- **WHEN** the scan test walks every schema and every example
- **THEN** it SHALL find no property named like email, name, address, phone, user, token, secret, password, price, cost or sale

#### Scenario: A leaking schema is detected
- **WHEN** a test-only schema adds a property `email`
- **THEN** the scan test SHALL fail naming the property

### Requirement: Schema version
Every message SHALL carry `schemaVersion`, and the receiver SHALL read it before any other field.

#### Scenario: Unsupported version
- **WHEN** a heartbeat has `schemaVersion` 3 and the receiver supports 1
- **THEN** it SHALL be rejected with code `UNSUPPORTED_SCHEMA_VERSION` without validating the rest

#### Scenario: Previous version inside the window
- **WHEN** a test-only version 2 is current and a heartbeat of version 1 arrives inside the window
- **THEN** it SHALL be accepted, and after the window it SHALL be rejected with `UNSUPPORTED_SCHEMA_VERSION`
