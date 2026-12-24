# Capability: feed-contract

Contract K4 (master to POS catalogue and price feed) and K7 (price evaluation rules as data, tax
category mapping, part of K4), kept as a schema in the repository of the provider unit.

## ADDED Requirements

### Requirement: Contract schema in the repository
The repository SHALL contain `contracts/k4/feed.v1.schema.json`, a closed JSON Schema (no additional
properties) for snapshot pages, delta pages, entity payloads, tombstones, hash, cursor and error
responses, and example fixtures. A schema change SHALL require a new fixture and a recorded version.

#### Scenario: Responses validate against the schema
- **WHEN** a snapshot page and a delta page produced by the service are validated against the schema
- **THEN** both SHALL be valid

#### Scenario: Unknown property rejected
- **WHEN** a payload carries a property not in the schema
- **THEN** schema validation SHALL fail

#### Scenario: Schema change without fixture
- **WHEN** the schema file changes and the fixtures are not updated
- **THEN** the contract test SHALL fail

### Requirement: K7 data travels in the feed
The feed SHALL carry the tax category mapping (tax categories, tax rates, product tax assignment), the
country profile with its current and next version (currency, rounding method, rounding point), and the
price-resolution parameters held as data (price horizon and the precedence settings defined by the
price engine), so a terminal can quote a price offline.

#### Scenario: Country profile in the snapshot
- **WHEN** a Chile-profile store requests a snapshot
- **THEN** it SHALL contain the Chile country profile in its current version and, if one exists, the next version

#### Scenario: Tax mapping present
- **WHEN** a product has a tax assignment
- **THEN** the snapshot SHALL contain the assignment, its tax category and rate

### Requirement: Schema version and compatibility window (C10)
Every response SHALL carry a `schemaVersion`. A client SHALL state the highest version it understands
in the header `X-Feed-Max-Schema-Version`. The master SHALL serve the highest version it still serves
that is not above the client's maximum. The master SHALL serve the current version and, during the
compatibility window, the previous version.

#### Scenario: Client below the current version
- **WHEN** the master serves versions 1 and 2 (test fixture) and a client states a maximum of 1
- **THEN** it SHALL receive version 1 responses

#### Scenario: Version beyond the client is not served
- **WHEN** the current version is 2 and a client states a maximum of 1
- **THEN** no response SHALL be in version 2 format

#### Scenario: Previous version still served in the window
- **WHEN** version 2 has been published and the window has not elapsed
- **THEN** version 1 SHALL still be served

#### Scenario: Previous version withdrawn after the window
- **WHEN** the window has elapsed and a client states a maximum of 1
- **THEN** the master SHALL respond 426 `UPGRADE_REQUIRED` with the range of served versions

#### Scenario: Header missing
- **WHEN** a client sends no maximum version
- **THEN** the master SHALL reject the request with a validation error naming the header

### Requirement: Decimal encoding
The schema SHALL type every amount, quantity and factor as a string with a decimal pattern (or an
integer of the minor scale where stated) and SHALL define no JSON number for them.

#### Scenario: Fixture scan
- **WHEN** all fixtures and generated responses are scanned for JSON numbers with a fractional part
- **THEN** none SHALL be found

### Requirement: Consumer-driven contract tests
The repository SHALL contain consumer expectation files under `contracts/k4/consumer/` describing what
a terminal needs (entities, fields, types, the apply rule inputs). The provider pipeline SHALL verify
every expectation against real responses. The same fixtures SHALL be importable by the consumer
pipeline of the POS unit.

#### Scenario: Provider satisfies the consumer expectations
- **WHEN** the provider verification runs over all consumer expectation files
- **THEN** every expectation SHALL pass against live responses

#### Scenario: Removing a field a consumer needs
- **WHEN** a required field is removed from a serializer
- **THEN** the provider verification SHALL fail naming the expectation

#### Scenario: Adding a field breaks the closed schema
- **WHEN** a serializer adds a property not in the schema
- **THEN** the contract test SHALL fail

### Requirement: Mock terminal client
The test suite SHALL contain a mock terminal client that holds a local store in memory, pulls
snapshot and delta, verifies hashes, applies pages in one transaction under the apply rule, retries
within a bound, handles `SNAPSHOT` replies and version negotiation, and reports its cursor and
version for the heartbeat.

#### Scenario: Full cycle
- **WHEN** the mock client starts empty, pulls a snapshot of a seeded tenant, then three changes are made on the master and it pulls the delta
- **THEN** its rows and `row_version` values SHALL equal those of the master for the store

#### Scenario: Mock client has no network dependency on cost
- **WHEN** the mock client store is inspected after a full cycle on a tenant with costs
- **THEN** it SHALL hold no cost, supplier or audit record

### Requirement: Contract C6 enforced as a test
A contract test SHALL fail if any terminal output contains cost, supplier or audit data.

#### Scenario: Seeded sensitive data
- **WHEN** a fixture tenant has cost events, a preferred supplier with last purchase price 7,200 and audit entries, and a full snapshot plus delta are produced
- **THEN** a scan of every page for those values, for the keys named cost, supplier, purchase and audit, and for entity types outside the allowlist SHALL find nothing

#### Scenario: A developer adds a cost field to a presentation
- **WHEN** a serializer returns a property with `cost` in its name
- **THEN** the contract test SHALL fail
