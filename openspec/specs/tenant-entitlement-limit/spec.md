# tenant-entitlement-limit Specification

## Purpose
TBD - created by archiving change pos-tenant-admin-store-registry. Update Purpose after archive.
## Requirements
### Requirement: Tenant snapshot fed by K1 events
The unit SHALL keep one `tenant_ref` row per tenant from K1 events, SHALL apply an event only when its
`version` is greater than the stored `last_k1_version`, SHALL be idempotent on event id, and SHALL record
rejected events.

#### Scenario: Activation creates the snapshot
- **WHEN** a `tenant-activated` event for `T-A` with country `CL`, profile version 1 and `max_stores` 4 is consumed
- **THEN** one `tenant_ref` row SHALL exist with status `active`, `max_stores` 4, `last_k1_version` 1 and `event_seq` 0

#### Scenario: Duplicate delivery
- **WHEN** the same event is delivered twice
- **THEN** the state after two deliveries SHALL equal the state after one and one `processed_event` row SHALL exist

#### Scenario: Stale event ignored
- **WHEN** a `tenant-entitlements-changed` event with version 2 was applied and one with version 2 or lower arrives again with another event id
- **THEN** the snapshot SHALL be unchanged and the outcome SHALL be recorded as stale

#### Scenario: Limit change
- **WHEN** `tenant-entitlements-changed` version 2 carries `max_stores` 5
- **THEN** `max_stores` SHALL be 5 and `entitlements_version` SHALL follow the event

#### Scenario: Suspension and reinstatement
- **WHEN** `tenant-suspended` then `tenant-reinstated` are consumed
- **THEN** the status SHALL be `suspended` and then `active`

#### Scenario: Unknown tenant
- **WHEN** a `tenant-suspended` event arrives for a tenant with no snapshot
- **THEN** it SHALL be written to `rejected_event` with reason `UNKNOWN_TENANT` and no `tenant_ref` row SHALL be created

#### Scenario: Unsupported schema version
- **WHEN** an event has `schema_version` 2
- **THEN** it SHALL be rejected and recorded with reason `UNSUPPORTED_SCHEMA_VERSION`

### Requirement: Store limit enforced at creation
The unit SHALL refuse to create a store when the number of `active` stores of the tenant equals or
exceeds `max_stores`, SHALL count `closed` stores as free, and SHALL serialise the check and the insert
per tenant.

#### Scenario: Fifth store refused
- **WHEN** `T-A` (`max_stores` 4) has 4 active stores and posts a fifth
- **THEN** the response SHALL be 409 `STORE_LIMIT_REACHED` with the limit 4 in the message, no store SHALL be created and no event SHALL be written

#### Scenario: Closing frees a place
- **WHEN** one of the 4 stores is closed and a new store is created
- **THEN** the response SHALL be 201

#### Scenario: Raised limit allows creation
- **WHEN** a `tenant-entitlements-changed` event sets `max_stores` 5 and `T-A` with 4 active stores posts a fifth
- **THEN** the response SHALL be 201

#### Scenario: Limit lowered below the count
- **WHEN** `max_stores` becomes 2 while `T-A` has 4 active stores
- **THEN** all 4 SHALL stay `active` and a new creation SHALL be 409 `STORE_LIMIT_REACHED`

#### Scenario: Concurrent creation at the boundary
- **WHEN** `T-A` has 3 active stores and 5 creation requests with different codes run concurrently
- **THEN** exactly one SHALL answer 201, the other four SHALL answer 409 `STORE_LIMIT_REACHED`, and the tenant SHALL have 4 active stores

#### Scenario: Limit is per tenant
- **WHEN** `T-A` is at its limit and `T-B` has 0 stores
- **THEN** `T-B` SHALL be able to create a store

### Requirement: The limit never blocks reading or selling
The unit SHALL keep all read endpoints and the K3 feed working when the limit is reached or the tenant is
suspended, and SHALL expose no operation that a sale depends on.

#### Scenario: Reads at the limit
- **WHEN** `T-A` is at its limit
- **THEN** `GET /v1/stores` and `GET /k3/tenants/{T-A}/stores` SHALL answer 200 with all 4 stores

#### Scenario: Reads when suspended
- **WHEN** the snapshot status is `suspended`
- **THEN** reads SHALL answer 200

### Requirement: Writes refused for suspended or unknown tenants
The unit SHALL refuse create, change and close with 403 `TENANT_SUSPENDED` when the snapshot is
`suspended`, and with 409 `TENANT_NOT_PROVISIONED` when no snapshot exists.

#### Scenario: Suspended
- **WHEN** a `tenant_admin` of a suspended tenant posts a store
- **THEN** the response SHALL be 403 `TENANT_SUSPENDED` and nothing SHALL be written

#### Scenario: No snapshot
- **WHEN** a valid token of tenant `T-C` is used and no K1 event for `T-C` was consumed
- **THEN** a create SHALL answer 409 `TENANT_NOT_PROVISIONED`

