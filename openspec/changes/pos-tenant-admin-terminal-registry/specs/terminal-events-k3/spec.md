# Capability: terminal-events-k3

The pattern is that of `pos-tenant-admin-store-registry` (capability `store-events-k3`), with its own
table and its own per-tenant sequence for terminal events.

## ADDED Requirements

### Requirement: Event envelope and schemas
Every terminal event SHALL carry `eventId`, `eventType`, `tenantId`, `occurredAt`, `version`,
`schemaVersion` 1 and `data`, and SHALL validate against a JSON Schema in `contracts/k3/` with at least
one golden example per event type.

#### Scenario: Created event content
- **WHEN** `T-A` creates terminal `C01` named `Lane 1` in store `S01`
- **THEN** a `terminal-created` event SHALL have `version` 1 and `data` with `terminalId`, `storeId`, `code` `C01`, `name` `Lane 1` and `status` `pending_enrolment`

#### Scenario: Changed event carries full state
- **WHEN** `C01` is renamed, and in another case enrolled
- **THEN** each `terminal-changed` event SHALL carry `terminalId`, `storeId`, `code`, `name` and the current `status`, with versions 2 and 2 respectively

#### Scenario: Retired event
- **WHEN** `C01` is retired at version 3
- **THEN** a `terminal-retired` event with `version` 3 SHALL carry `terminalId` and `storeId`

#### Scenario: Return to pending after reissue
- **WHEN** an enrolled terminal is reissued
- **THEN** a `terminal-changed` event SHALL carry `status` `pending_enrolment`

#### Scenario: No secret in any event
- **WHEN** every event and every golden example is scanned
- **THEN** none SHALL contain a PIN, a hash, a public key, a credential or a generation number

#### Scenario: Schema and examples agree
- **WHEN** the contract test validates every file in `contracts/k3/examples/` for terminals
- **THEN** all SHALL pass, and a `terminal-created` example without `storeId` SHALL fail

### Requirement: One event per accepted change, written transactionally
The unit SHALL write exactly one `terminal_event` row for each accepted create, change of code, name or
status, and retire, in the same transaction as the change and the audit record, and none for rejected or
no-op requests or for a reissue that changes no payload field.

#### Scenario: One event per creation
- **WHEN** a terminal is created
- **THEN** `terminal_event` SHALL contain exactly one `terminal-created` row for it

#### Scenario: Rollback leaves nothing
- **WHEN** the transaction fails after the event row is written
- **THEN** no terminal, event or audit row SHALL remain

#### Scenario: Rejected request writes no event
- **WHEN** a creation is refused with `TERMINAL_LIMIT_REACHED` or `STORE_CLOSED`
- **THEN** `terminal_event` SHALL be unchanged

#### Scenario: Reissue on a pending terminal
- **WHEN** a pending terminal's PIN is reissued
- **THEN** `terminal_event` SHALL be unchanged

#### Scenario: Separate sequence without gaps
- **WHEN** `T-A` creates a store, then a terminal, then renames the terminal, and `T-B` creates one terminal
- **THEN** the terminal events of `T-A` SHALL have `tenant_seq` 1 and 2, the event of `T-B` SHALL have `tenant_seq` 1, and the store events SHALL keep their own sequence unchanged

#### Scenario: Version per terminal
- **WHEN** two terminals are created and one is renamed
- **THEN** the second terminal's `terminal-created` SHALL have `version` 1 and the rename of the first SHALL have `version` 2

### Requirement: At-least-once publication, idempotent on event id
The relay SHALL publish unpublished terminal events in `tenant_seq` order per tenant, SHALL mark an event
published only after the publisher returns, and SHALL re-publish the same `eventId` after a failure
between publish and mark.

#### Scenario: Publish and mark
- **WHEN** the relay runs with 2 unpublished terminal events of one tenant
- **THEN** the publisher SHALL receive them in order and both SHALL have `published_at` set

#### Scenario: Crash between publish and mark
- **WHEN** the publisher succeeds and the mark fails
- **THEN** the next run SHALL publish the event again with identical `eventId` and content

#### Scenario: Relay role is narrow
- **WHEN** the relay role tries to read `terminal`, update `data` of `terminal_event` or delete a row
- **THEN** each SHALL be refused by the database

#### Scenario: Consumer replay kit
- **WHEN** the replay kit delivers the golden `terminal-created` example twice to a test consumer that records `eventId`
- **THEN** the kit SHALL expose both deliveries so that "state after two deliveries equals state after one" can be asserted

#### Scenario: Consumer meets a terminal before its store
- **WHEN** the kit delivers a terminal event whose store event has not been applied
- **THEN** the documented consumer behaviour SHALL be to hold and retry, and the kit SHALL provide that case as an example

### Requirement: Replayable event log
The unit SHALL keep every `terminal_event` row permanently, SHALL serve them in order from a cursor, and
SHALL re-publish a range with the original event ids on operator request.

#### Scenario: Pull from a cursor
- **WHEN** a service caller reads `GET /k3/tenants/{T-A}/terminal-events?after=1&limit=10` and `T-A` has 3 terminal events
- **THEN** the response SHALL contain the events with `tenant_seq` 2 and 3 in order with original `eventId`, and `next_after` 3

#### Scenario: Re-publish a range
- **WHEN** `k3:replay --family terminal --tenant T-A --from 1 --to 3` runs
- **THEN** the publisher SHALL receive the 3 stored events with identical `eventId`, no new row SHALL exist, and one audit record `k3.replayed` SHALL be written

#### Scenario: Replay of an empty range
- **WHEN** the range matches no event
- **THEN** the command SHALL exit non-zero and publish nothing

#### Scenario: Events are never deleted
- **WHEN** the application role runs `DELETE` or an update of the payload on `terminal_event`
- **THEN** the database SHALL refuse it

#### Scenario: Tenant isolation of the feed
- **WHEN** the feed of `T-A` is read
- **THEN** it SHALL contain no event of `T-B`

#### Scenario: Feed authentication
- **WHEN** the call has no or a wrong service key, or a tenant access token
- **THEN** the response SHALL be 401 and the key SHALL not appear in logs
