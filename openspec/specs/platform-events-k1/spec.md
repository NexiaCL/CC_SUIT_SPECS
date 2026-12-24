# platform-events-k1 Specification

## Purpose
TBD - created by archiving change pos-admin-tenant-lifecycle. Update Purpose after archive.
## Requirements
### Requirement: Event envelope and schemas
Every K1 event SHALL carry `event_id`, `event_type`, `schema_version` 1, `tenant_id`, `version`
(per-tenant, monotonic from 1) and `occurred_at`, and SHALL validate against a JSON Schema file in
`contracts/k1/` that has at least one golden example.

#### Scenario: Activation event content
- **WHEN** tenant `acme-demo` (plan `standard-example`, country `CL`, profile version 1) is activated
- **THEN** the event SHALL have type `tenant-activated`, `version` 1, `country_code` `CL`, `country_profile_version` 1, `entitlements_version` 1 and entitlements `max_stores` 4, `max_terminals` 24, `module.product_master` true, `module.pos` true
- **AND** it SHALL contain no email

#### Scenario: Schema and examples agree
- **WHEN** the contract test validates every file in `contracts/k1/examples/` against its schema
- **THEN** all SHALL pass, and an example missing `country_profile_version` for `tenant-activated` SHALL fail

#### Scenario: Version per tenant increases by one
- **WHEN** a tenant is activated, edited (entitlements), suspended and reinstated
- **THEN** the four events SHALL carry versions 1, 2, 3, 4 in that order

#### Scenario: Versions are independent per tenant
- **WHEN** two tenants are activated
- **THEN** each SHALL have its first event with `version` 1

### Requirement: One event per lifecycle change, written transactionally
The unit SHALL write exactly one outbox event for each of activation, suspension, reinstatement and
accepted entitlement edit of an `active` or `suspended` tenant, in the same transaction as the change.

#### Scenario: One event per activation
- **WHEN** a tenant is activated
- **THEN** `outbox_event` SHALL contain exactly one `tenant-activated` row for it

#### Scenario: Rolled-back change leaves no event
- **WHEN** a transaction that wrote an outbox row is rolled back
- **THEN** no event row SHALL remain

#### Scenario: Edit of a pending tenant is silent
- **WHEN** entitlements of a `pending` tenant are edited
- **THEN** no event SHALL be written

#### Scenario: Entitlement edit event
- **WHEN** `max_stores` is changed from 4 to 5 on an active tenant
- **THEN** a `tenant-entitlements-changed` event SHALL carry `entitlements_version` 2 and `max_stores` 5 together with all other keys

#### Scenario: Suspension event
- **WHEN** a tenant is suspended with reason code `NON_PAYMENT_NOTICE`
- **THEN** a `tenant-suspended` event SHALL carry `reason_code` `NON_PAYMENT_NOTICE`

### Requirement: At-least-once publication, idempotent on event id
The relay SHALL publish unpublished events in order, SHALL mark an event published only after the
publisher returns, and SHALL re-publish the same `event_id` after a failure between publish and mark.

#### Scenario: Publish and mark
- **WHEN** the relay runs with 2 unpublished events
- **THEN** the publisher SHALL receive them in `version` order and both SHALL have `published_at` set

#### Scenario: Publisher failure
- **WHEN** the publisher throws on the first event
- **THEN** no event SHALL be marked and the next run SHALL publish the same event with the same `event_id`

#### Scenario: Crash between publish and mark
- **WHEN** the publisher succeeds and the mark fails
- **THEN** the next run SHALL publish the event again with an identical `event_id` and identical content

#### Scenario: Consumer replay kit
- **WHEN** the replay kit delivers the golden `tenant-activated` example twice to a test consumer that records `event_id`
- **THEN** the kit SHALL expose the two deliveries so that the consumer assertion "state after two deliveries equals state after one" can be written (the master's increment 1.1 uses it)

#### Scenario: Ordering per tenant
- **WHEN** events of two tenants are interleaved in the outbox
- **THEN** the events of each tenant SHALL be published in increasing `version`

### Requirement: Pull endpoint for current state
The unit SHALL serve `GET /k1/tenants` and `GET /k1/tenants/{id}` to authenticated service callers,
returning for each tenant the status, country code, pinned profile version, entitlements,
`entitlements_version` and `last_event_version`.

#### Scenario: Full state
- **WHEN** a service caller reads an active tenant
- **THEN** the response SHALL include `status` `active`, `last_event_version` equal to the highest published or unpublished event version of that tenant and all entitlement keys

#### Scenario: Pending tenants hidden
- **WHEN** a service caller lists tenants
- **THEN** `pending` tenants SHALL not appear

#### Scenario: Pagination
- **WHEN** 120 active tenants exist and the page size is 100
- **THEN** the first page SHALL have 100 items and a cursor, and the second page SHALL have 20

#### Scenario: No service key
- **WHEN** the call has no or a wrong service key
- **THEN** the response SHALL be 401 and the key SHALL not appear in logs

#### Scenario: Tenant token cannot read K1
- **WHEN** a tenant access token is used on `/k1/tenants`
- **THEN** the response SHALL be 401

