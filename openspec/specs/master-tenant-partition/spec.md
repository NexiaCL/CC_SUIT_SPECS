# master-tenant-partition Specification

## Purpose
TBD - created by archiving change pos-master-tenant-store-registry. Update Purpose after archive.
## Requirements
### Requirement: Tenant partition created from the K1 tenant-activated event
On a valid `tenant-activated` event the master SHALL, in one transaction, insert one `tenant_ref` row (tenant id, country code, country profile version, entitlement snapshot, activation time, source event id), insert one `tenant_change_counter` row with value 0, run the registered partition-created hooks, and write the inbox row.

#### Scenario: First activation creates the partition
- **WHEN** a `tenant-activated` event for tenant T-A with `country_code` CL, `country_profile_version` 1 and `entitlements.max_stores` 2 (K1 wire names) is consumed
- **THEN** exactly one `tenant_ref` row for T-A SHALL exist with country CL and profile version 1
- **AND** exactly one `tenant_change_counter` row for T-A SHALL exist with value 0
- **AND** one inbox row for the event id SHALL exist

#### Scenario: Replay creates no second partition
- **WHEN** the same `tenant-activated` event (same event id) is consumed twice
- **THEN** the second consumption SHALL return `DUPLICATE`, the row counts of `tenant_ref`, `tenant_change_counter` and `processed_event` for T-A SHALL stay at 1, and no hook SHALL run a second time

#### Scenario: Another event id for an existing tenant changes nothing
- **WHEN** a `tenant-activated` event with a new event id arrives for a tenant that already has a `tenant_ref` row
- **THEN** the master SHALL change no row except writing an inbox row with outcome `IGNORED_EXISTING` and SHALL log a WARN

#### Scenario: Failure inside a hook leaves no partial partition
- **WHEN** a registered hook throws while the partition for T-B is created
- **THEN** no `tenant_ref`, `tenant_change_counter` or inbox row for T-B SHALL exist and the event SHALL be reported as failed for retry

#### Scenario: Hooks run in registration order inside the transaction
- **WHEN** two hooks are registered and a partition is created
- **THEN** each hook SHALL receive the tenant id and the open transaction, in registration order

### Requirement: Per-tenant change counter
The master SHALL provide `nextRowVersion(tenantId)` that atomically increments and returns the tenant counter. Values are strictly increasing per tenant and independent between tenants. Gaps are allowed.

#### Scenario: Strictly increasing per tenant
- **WHEN** `nextRowVersion(T-A)` is called three times and `nextRowVersion(T-B)` once in between
- **THEN** T-A SHALL receive 1, 2, 3 (or any strictly increasing values) and T-B SHALL receive 1

#### Scenario: Concurrent calls never return the same value
- **WHEN** 20 concurrent transactions call `nextRowVersion(T-A)`
- **THEN** the 20 returned values SHALL be distinct

#### Scenario: Unknown tenant has no counter
- **WHEN** `nextRowVersion` is called for a tenant with no partition
- **THEN** it SHALL fail with `TENANT_NOT_FOUND`

### Requirement: Event for an unknown tenant is rejected and recorded
Any non-K1-activation event whose tenant has no `tenant_ref` row SHALL be rejected with reason `UNKNOWN_TENANT` and recorded in `rejected_event`, and SHALL NOT create or change any tenant data.

#### Scenario: Store event before activation
- **WHEN** a `store-created` event arrives for tenant T-X that was never activated
- **THEN** the result SHALL be `REJECTED` with reason `UNKNOWN_TENANT`, one `rejected_event` row SHALL exist for the event id, and no `store_ref` row SHALL exist

### Requirement: Partition isolation
`tenant_ref` and `tenant_change_counter` SHALL be tenant-scoped under forced RLS.

#### Scenario: Cross-tenant read of tenant_ref
- **WHEN** T-A and T-B are both activated and a transaction under T-B selects from `tenant_ref`
- **THEN** only the T-B row SHALL be returned

