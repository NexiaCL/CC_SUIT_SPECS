# store-events-k3 Specification

## Purpose
TBD - created by archiving change pos-tenant-admin-store-registry. Update Purpose after archive.
## Requirements
### Requirement: Event envelope and schemas
Every K3 event SHALL carry `eventId`, `eventType`, `tenantId`, `occurredAt`, `version`, `schemaVersion` 1
and `data`, and SHALL validate against a JSON Schema in `contracts/k3/` that has at least one golden
example per event type.

#### Scenario: Created event content
- **WHEN** `T-A` creates store `S01` named `Centro`
- **THEN** a `store-created` event SHALL have `version` 1 and `data` with `storeId`, `code` `S01`, `name` `Centro`, `countryCode` `CL` and `legalEntityRef` `null`

#### Scenario: Changed event carries full state
- **WHEN** `S01` is renamed to `Centro Norte`
- **THEN** a `store-changed` event with `version` 2 SHALL carry `storeId`, `code`, the new `name`, `countryCode` and `legalEntityRef`

#### Scenario: Closed event
- **WHEN** `S01` is closed
- **THEN** a `store-closed` event with `version` 3 SHALL carry `storeId`

#### Scenario: Schema and examples agree
- **WHEN** the contract test validates every file in `contracts/k3/examples/` against its schema
- **THEN** all SHALL pass, and a `store-created` example without `countryCode` SHALL fail

#### Scenario: Contains no personal data
- **WHEN** any event is serialised
- **THEN** it SHALL contain no email, token or secret

### Requirement: One event per accepted change, written transactionally
The unit SHALL write exactly one `store_event` row for each accepted create, change and close, in the
same transaction as the change and the audit record, and none for rejected or no-op requests.

#### Scenario: One event per creation
- **WHEN** a store is created
- **THEN** `store_event` SHALL contain exactly one `store-created` row for it

#### Scenario: Rollback leaves nothing
- **WHEN** the transaction fails after the event row is written
- **THEN** no store, event or audit row SHALL remain

#### Scenario: Rejected request writes no event
- **WHEN** a creation is refused with `STORE_LIMIT_REACHED`
- **THEN** `store_event` SHALL be unchanged

#### Scenario: Per-tenant sequence without gaps
- **WHEN** `T-A` performs create, change and close and `T-B` creates one store in between
- **THEN** the events of `T-A` SHALL have `tenant_seq` 1, 2, 3 and the event of `T-B` SHALL have `tenant_seq` 1

#### Scenario: Version per store
- **WHEN** two stores of one tenant are created and one is renamed
- **THEN** the second store's `store-created` SHALL have `version` 1 and the rename of the first SHALL have `version` 2

### Requirement: At-least-once publication, idempotent on event id
The relay SHALL publish unpublished events in `tenant_seq` order per tenant, SHALL mark an event
published only after the publisher returns, and SHALL re-publish the same `eventId` after a failure
between publish and mark.

#### Scenario: Publish and mark
- **WHEN** the relay runs with 2 unpublished events of one tenant
- **THEN** the publisher SHALL receive them in order and both SHALL have `published_at` set

#### Scenario: Publisher failure
- **WHEN** the publisher throws on the first event
- **THEN** no event SHALL be marked and the next run SHALL publish the same event with the same `eventId`

#### Scenario: Crash between publish and mark
- **WHEN** the publisher succeeds and the mark fails
- **THEN** the next run SHALL publish the event again with identical `eventId` and content

#### Scenario: Ordering per tenant
- **WHEN** events of two tenants are interleaved in the table
- **THEN** the events of each tenant SHALL be published in increasing `tenant_seq`

#### Scenario: Relay role is narrow
- **WHEN** the relay role tries to read `store`, update `data` of `store_event` or delete a row
- **THEN** each SHALL be refused by the database

#### Scenario: Consumer replay kit
- **WHEN** the replay kit delivers the golden `store-created` example twice to a test consumer that records `eventId`
- **THEN** the kit SHALL expose both deliveries so that "state after two deliveries equals state after one" can be asserted (the master's increment 1.1 uses it)

### Requirement: Replayable event log
The unit SHALL keep every `store_event` row permanently, SHALL serve them in order from a cursor, and
SHALL re-publish a range with the original event ids on operator request.

#### Scenario: Pull from a cursor
- **WHEN** a service caller reads `GET /k3/tenants/{T-A}/events?after=1&limit=10` and `T-A` has 3 events
- **THEN** the response SHALL contain the events with `tenant_seq` 2 and 3, in order, with their original `eventId`, and `next_after` 3

#### Scenario: Empty page
- **WHEN** the cursor is at the last sequence
- **THEN** the response SHALL be 200 with no events and the same `next_after`

#### Scenario: Re-publish a range
- **WHEN** `k3:replay --tenant T-A --from 1 --to 3` runs
- **THEN** the publisher SHALL receive the 3 stored events again with identical `eventId`, no new `store_event` row SHALL exist, and one audit record `k3.replayed` SHALL be written

#### Scenario: Replay of a range with no events
- **WHEN** the range matches no event
- **THEN** the command SHALL exit with a non-zero code and publish nothing

#### Scenario: Events are never deleted
- **WHEN** the application role runs `DELETE` or `UPDATE` of payload on `store_event`
- **THEN** the database SHALL refuse it

#### Scenario: Tenant isolation of the feed
- **WHEN** the feed of `T-A` is read
- **THEN** it SHALL contain no event of `T-B`

#### Scenario: Feed authentication
- **WHEN** the call has no or a wrong service key, or a tenant access token
- **THEN** the response SHALL be 401 and the key SHALL not appear in logs

