# master-store-ref-replica Specification

## Purpose
TBD - created by archiving change pos-master-tenant-store-registry. Update Purpose after archive.
## Requirements
### Requirement: store_ref is fed only by K3 store events
The master SHALL keep `store_ref` (tenant id, store id, code, name, country code, legal entity ref, status, source version, row version, timestamps) as a replica of the store registry, written only by the store event consumer. The master SHALL NOT create stores by any other path.

#### Scenario: Store-created produces one row
- **WHEN** a `store-created` event (version 1) for active tenant T-A with `storeId` S-1, code "S01", name "Store One", country CL is consumed
- **THEN** exactly one `store_ref` row (T-A, S-1) SHALL exist with status `ACTIVE`, source version 1 and a `row_version` taken from the T-A counter

#### Scenario: Duplicate event changes nothing
- **WHEN** the same `store-created` event is consumed a second time
- **THEN** the result SHALL be `DUPLICATE`, the row SHALL be byte-identical including `row_version` and `updated_at`, and the T-A counter SHALL not advance

#### Scenario: No write route exists
- **WHEN** a client sends `POST`, `PUT`, `PATCH` or `DELETE` to `/v1/stores` or `/v1/stores/{storeId}`
- **THEN** the API SHALL answer 404 or 405 and no row SHALL change

### Requirement: Store identity is immutable
`tenant_id` and `store_id` of a `store_ref` row SHALL never change. The `country_code` of a store SHALL NOT change after creation. These rules SHALL hold in the service and in the database.

#### Scenario: Database rejects an id update
- **WHEN** a direct SQL `UPDATE store_ref SET store_id = <new id>` runs against an existing row
- **THEN** the database SHALL reject it

#### Scenario: Country change rejected and recorded
- **WHEN** a `store-changed` event (version 2) for S-1 carries `countryCode` MX while the row has CL
- **THEN** the result SHALL be `REJECTED` with reason `IMMUTABLE_FIELD_CHANGE`, the row SHALL keep CL and version 1, and a `rejected_event` row SHALL exist

### Requirement: Store changes apply by source version
A store-changed event SHALL replace name, code and legal entity ref only when its `version` is greater than the stored source version. Events carry the full new state.

#### Scenario: Newer change applies
- **WHEN** S-1 is at version 1 and a `store-changed` event (version 2) sets name "Store One Renamed"
- **THEN** the row SHALL show the new name, source version 2 and a higher `row_version`

#### Scenario: Out-of-order delivery ends in the same state
- **WHEN** events version 1 (created), 2 (renamed "B") and 3 (renamed "C") for S-1 are consumed in the order 1, 3, 2
- **THEN** the final name SHALL be "C" with source version 3, and the version-2 event SHALL be recorded with outcome `IGNORED_STALE`

#### Scenario: Store-changed before store-created
- **WHEN** a `store-changed` event arrives for a store with no row
- **THEN** the result SHALL be `REJECTED` with reason `UNKNOWN_STORE`, recorded in `rejected_event`, and not written to the inbox
- **AND WHEN** the `store-created` event is applied and the same `store-changed` event is redelivered
- **THEN** it SHALL be applied and the rejection record SHALL show it as resolved

#### Scenario: Code conflict
- **WHEN** a `store-created` event for S-2 uses code "S01" already held by S-1 in the same tenant
- **THEN** the result SHALL be `REJECTED` with reason `CODE_CONFLICT` and no row for S-2 SHALL exist

#### Scenario: Same code in two tenants is accepted
- **WHEN** tenants T-A and T-B each receive a `store-created` event with code "S01"
- **THEN** both rows SHALL exist

### Requirement: Closed stores are retired, never removed
A `store-closed` event SHALL set `status` to `RETIRED` and keep the row (contract C4). A retired store SHALL stay readable by id.

#### Scenario: Store closed
- **WHEN** a `store-closed` event (version 3) for S-1 is consumed
- **THEN** the row SHALL have status `RETIRED`, `GET /v1/stores/S-1` SHALL still return it, and no row SHALL be deleted

#### Scenario: Change for a retired store
- **WHEN** a `store-changed` event with a higher version arrives for a retired store
- **THEN** the result SHALL be `REJECTED` with reason `STORE_RETIRED`

### Requirement: Entitlements never block the replica or selling
The master SHALL apply a valid store event even when the active store count exceeds the entitlement snapshot, and SHALL log a structured warning. The master SHALL NOT enforce store limits.

#### Scenario: Third store with a limit of two
- **WHEN** T-A has `entitlements.max_stores` 2 with two active stores and a `store-created` event for a third store is consumed
- **THEN** the third `store_ref` row SHALL exist and one WARN log `ENTITLEMENT_EXCEEDED_OBSERVED` with count 3 and limit 2 SHALL be written

#### Scenario: Catalogue reads are unaffected
- **WHEN** a tenant is over its store limit
- **THEN** `GET /v1/stores` SHALL still return all rows with status 200

### Requirement: Store directory port
The master SHALL expose `StoreDirectory.getStore` and `assertStoreAssignable` for later increments. `assertStoreAssignable` SHALL succeed only for an `ACTIVE` store of the calling tenant.

#### Scenario: Store exists
- **WHEN** `assertStoreAssignable(T-A, S-1)` is called and S-1 is active in T-A
- **THEN** it SHALL succeed

#### Scenario: Unknown store id
- **WHEN** `assertStoreAssignable(T-A, S-UNKNOWN)` is called
- **THEN** it SHALL fail with `STORE_NOT_FOUND`

#### Scenario: Store of another tenant looks unknown
- **WHEN** `assertStoreAssignable(T-B, S-1)` is called and S-1 belongs to T-A
- **THEN** it SHALL fail with `STORE_NOT_FOUND`, the same error as an unknown id

#### Scenario: Retired store is not assignable
- **WHEN** `assertStoreAssignable(T-A, S-1)` is called and S-1 is retired
- **THEN** it SHALL fail with `STORE_RETIRED`

### Requirement: Read-only store API
`GET /v1/stores` and `GET /v1/stores/{storeId}` SHALL return replica rows of the authenticated tenant with `{ data, message }`, and errors as `{ message, code }`.

#### Scenario: List stores
- **WHEN** an authenticated T-A user calls `GET /v1/stores`
- **THEN** the response SHALL be 200 with T-A rows only, ordered by code, with a cursor for the next page when more rows exist

#### Scenario: Filter by status
- **WHEN** the user calls `GET /v1/stores?status=RETIRED`
- **THEN** only retired stores SHALL be returned

#### Scenario: Cross-tenant read by id fails
- **WHEN** a T-B user calls `GET /v1/stores/S-1` where S-1 belongs to T-A
- **THEN** the response SHALL be 404 with code `NOT_FOUND`

#### Scenario: Missing or invalid token
- **WHEN** the request has no valid token or lacks the read scope
- **THEN** the response SHALL be 401 or 403 and no data SHALL be returned

### Requirement: store_ref isolation
`store_ref` SHALL be tenant-scoped under forced RLS and SHALL allow the same `store_id` in two tenants without conflict (no cross-tenant unique constraint).

#### Scenario: Cross-tenant read by SQL
- **WHEN** a transaction under T-B selects from `store_ref` while T-A has stores
- **THEN** zero T-A rows SHALL be returned

