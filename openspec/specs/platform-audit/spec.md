# platform-audit Specification

## Purpose
TBD - created by archiving change pos-admin-tenant-lifecycle. Update Purpose after archive.
## Requirements
### Requirement: Audit record for every staff action and lifecycle change
The unit SHALL write one audit record, in the same transaction as the change, for each of: tenant
creation, change-request opening and decision, tenant activation, suspension and reinstatement,
entitlement edit, invitation issue, reissue and acceptance, platform user creation and bootstrap,
staff sign-in failure, key rotation, and support-grant events.

#### Scenario: Record content
- **WHEN** `ana` creates tenant `acme-demo` with correlation id `corr-1`
- **THEN** the audit record SHALL contain `actor_id` of `ana`, `actor_type` `staff`, action `tenant.created`, the tenant id, `correlation_id` `corr-1` and `occurred_at`

#### Scenario: Atomic with the change
- **WHEN** the audit insert fails during an entitlement edit
- **THEN** the edit SHALL be rolled back and `entitlements_version` SHALL be unchanged

#### Scenario: Acceptance is atomic with its audit
- **WHEN** the audit insert fails while an invitation is being accepted
- **THEN** no `identity_user` row SHALL exist, the invitation SHALL stay `pending` and the response SHALL be 500

#### Scenario: Before and after values
- **WHEN** `max_stores` changes from 4 to 5
- **THEN** `changes` SHALL contain the field name `max_stores`, old 4 and new 5

#### Scenario: No sensitive content
- **WHEN** a test scans the `changes`, `reason` and `target_id` columns of all audit rows produced by the whole suite
- **THEN** none SHALL contain a password, a token, a private key marker or an email address

### Requirement: Audit store is append-only
The audit table SHALL accept inserts and reads for the platform role, inserts only (for the current
tenant) for the tenant role, and SHALL reject updates, deletes and truncation from every role including
the owner.

#### Scenario: Update rejected
- **WHEN** `admin_app_platform` runs `UPDATE platform_audit SET action = 'x'`
- **THEN** the statement SHALL fail

#### Scenario: Delete rejected
- **WHEN** `admin_app_platform` runs `DELETE FROM platform_audit`
- **THEN** the statement SHALL fail and the row count SHALL be unchanged

#### Scenario: Owner cannot rewrite
- **WHEN** `admin_migrator` runs `UPDATE`, `DELETE` or `TRUNCATE` on the table
- **THEN** each SHALL fail through the trigger

#### Scenario: Tenant role has no access
- **WHEN** `admin_app_tenant` runs `SELECT`, `UPDATE` or `DELETE` on `platform_audit`
- **THEN** each statement SHALL fail with a permission error (SQLSTATE 42501)

#### Scenario: Tenant role may only append rows of its own tenant
- **WHEN** `admin_app_tenant` inside a transaction for tenant A inserts an audit row for tenant A, and then one for tenant B and one with no tenant
- **THEN** the first insert SHALL succeed and the other two SHALL fail with SQLSTATE 42501

### Requirement: Audit query
The unit SHALL let staff holding `audit.read` query audit records by tenant, action and time range with
a cursor and a page size of at most 100, newest first.

#### Scenario: Filter by tenant
- **WHEN** 5 records exist for tenant A and 3 for tenant B and the filter is tenant A
- **THEN** the response SHALL contain 5 records

#### Scenario: Role without permission
- **WHEN** `ana` (sales) queries the audit
- **THEN** the response SHALL be 403 `FORBIDDEN`

#### Scenario: Ordering and paging
- **WHEN** 120 records exist and the page size is 100
- **THEN** the first page SHALL hold the 100 newest in descending time order and the second the remaining 20

### Requirement: Audit tenant column follows the isolation pattern
The audit table SHALL have forced RLS with a policy for the platform role, an insert-only policy for the tenant role (plus the owner policy that the isolation harness requires to seed rows; the owner can neither update nor delete them).

#### Scenario: Harness registration
- **WHEN** the isolation harness runs with `platform_audit` registered for the platform role as platform-scoped
- **THEN** the coverage audit SHALL pass and `admin_app_tenant` SHALL see no row

