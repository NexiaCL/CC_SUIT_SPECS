# master-event-consumption Specification

## Purpose
TBD - created by archiving change pos-master-tenant-store-registry. Update Purpose after archive.
## Requirements
### Requirement: Event envelope validation
Every consumed event SHALL be validated against the envelope (event id, type, tenant id, occurred-at, version, schema version, data). Only schema version 1 is supported. Invalid events SHALL be rejected and recorded, never applied.

#### Scenario: Missing field
- **WHEN** an envelope has no `eventId`
- **THEN** the result SHALL be `REJECTED` with reason `INVALID_ENVELOPE` and the raw payload SHALL be recorded under a generated key

#### Scenario: Unsupported schema version
- **WHEN** an envelope has `schemaVersion` 2
- **THEN** the result SHALL be `REJECTED` with reason `UNSUPPORTED_SCHEMA_VERSION` and no tenant data SHALL change

#### Scenario: Unknown event type
- **WHEN** an envelope has a type outside `tenant-activated`, `store-created`, `store-changed`, `store-closed`
- **THEN** the result SHALL be `REJECTED` with reason `INVALID_ENVELOPE`

### Requirement: Inbox idempotency
The consumer SHALL record each applied event in `processed_event` keyed on tenant id and event id, in the same transaction as its effect, so that at-least-once delivery produces one effect.

#### Scenario: Effect and inbox row are atomic
- **WHEN** applying a `store-created` event fails after the `store_ref` insert
- **THEN** neither the `store_ref` row nor the inbox row SHALL exist

#### Scenario: Concurrent duplicates
- **WHEN** the same event is delivered by two concurrent consumers
- **THEN** exactly one SHALL apply it and the other SHALL return `DUPLICATE`, with one `store_ref` row and one inbox row

#### Scenario: Same event id in two tenants
- **WHEN** two different tenants receive events with the same event id value
- **THEN** both SHALL be processed independently (the inbox key includes the tenant)

### Requirement: Rejection record
Each rejected event SHALL be recorded once per event id in `rejected_event` with reason, claimed tenant id, event type, attempt count and first and last rejection time, and SHALL be readable only by operations roles.

#### Scenario: Repeated rejection increments attempts
- **WHEN** the same invalid event is delivered three times
- **THEN** exactly one `rejected_event` row SHALL exist with `attempts` 3

#### Scenario: Rejected events are not acknowledged as processed
- **WHEN** an event is rejected for `UNKNOWN_STORE`
- **THEN** it SHALL NOT appear in `processed_event`

### Requirement: Batch handling
The Lambda handler SHALL process each record of an SQS batch independently and report only the failed records as batch item failures. A rejected (domain) event SHALL be acknowledged and not retried, except `UNKNOWN_STORE` and `UNKNOWN_TENANT`, which SHALL be reported as failures so they are retried until the dead-letter limit.

#### Scenario: One poison message
- **WHEN** a batch of three records contains one malformed JSON body
- **THEN** the other two SHALL be applied and the response SHALL list only the malformed record id as a batch item failure or acknowledge it as rejected according to the table above

#### Scenario: Transient database error
- **WHEN** the database is unavailable while applying a valid event
- **THEN** the record SHALL be reported as a batch item failure and nothing SHALL be written

### Requirement: Test doubles of the K1 and K3 contracts and consumer-side contract
The repository SHALL contain simulators, as test doubles of the real K1 contract (provider `CC_SUIT_ADMIN`) and K3 contract (provider `CC_SUIT_TENANT_ADMIN`), that build valid and invalid envelopes for tests, a consumer-driven contract test that validates the simulator output against the consumer-side schema copy, and a contract test that validates the provider's golden examples against the same copy.

#### Scenario: Simulator output is valid
- **WHEN** the simulators build one event of each supported type
- **THEN** each SHALL validate against the consumer-side schema

#### Scenario: Provider examples satisfy the consumer copy
- **WHEN** the golden examples of `CC_SUIT_TENANT_ADMIN/contracts/k3/examples/` (`store-created`, `store-changed`, `store-closed`) are validated against the consumer-side K3 schema copy
- **THEN** all SHALL pass, and a field-name or type difference SHALL fail the test and be listed in `contracts/consumed/OPEN_ITEMS.md`

#### Scenario: Simulator equals the provider example
- **WHEN** the K3 simulator builds an event with the values of a provider golden example
- **THEN** the two SHALL be equal field by field

#### Scenario: Schema drift detected
- **WHEN** the consumer-side schema copy is changed to require a new field without changing the simulators
- **THEN** the contract test SHALL fail

### Requirement: No secrets in logs or records
Logs and rejection records SHALL NOT contain tokens, credentials or connection strings.

#### Scenario: Log inspection
- **WHEN** an event is rejected and logged
- **THEN** the log line SHALL contain event id, type, tenant id and reason, and SHALL NOT contain any `Authorization` value or database credential

