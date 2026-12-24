# master-tenant-data-access Specification

## Purpose
TBD - created by archiving change pos-master-tenant-store-registry. Update Purpose after archive.
## Requirements
### Requirement: Tenant is set at transaction level from a verified source
The master SHALL run every database access to a tenant table inside `withTenant(tenantId, fn)`, which opens a transaction, sets the tenant value local to that transaction and commits or rolls back. The tenant id SHALL come from the verified token (API) or the verified event envelope (consumers), never from a request body.

#### Scenario: Tenant value does not survive the transaction
- **WHEN** `withTenant(T-A, fn)` completes and the same pooled connection is used next without `withTenant`
- **THEN** the session tenant value is unset and a `SELECT` on `tenant_ref` returns zero rows

#### Scenario: Unset tenant fails closed
- **WHEN** a statement runs against a tenant table with no tenant value set
- **THEN** it reads zero rows and any `INSERT` is rejected by the policy

#### Scenario: Body tenant id is ignored
- **WHEN** an API request authenticated as tenant T-A carries a body field `tenantId` of T-B
- **THEN** the master SHALL use T-A and SHALL NOT read the body value

### Requirement: Forced row-level security on every tenant table
Every tenant-owned table SHALL have `tenant_id` as first column of its primary key, every unique constraint, every foreign key and every index, and SHALL have row-level security enabled and forced with a policy comparing `tenant_id` to the transaction tenant value, for both reads and writes.

#### Scenario: Cross-tenant read returns nothing
- **WHEN** tenant T-A rows exist in `tenant_ref`, `store_ref` and `processed_event` and a transaction runs `withTenant(T-B, ...)` selecting from each table
- **THEN** each query SHALL return zero rows

#### Scenario: Cross-tenant write rejected
- **WHEN** a transaction under `withTenant(T-B)` inserts a `store_ref` row with `tenant_id` T-A
- **THEN** the database SHALL reject the insert

#### Scenario: Table owner is also subject to the policy
- **WHEN** the table owner role runs a query under no tenant value
- **THEN** it SHALL read zero rows from forced tables

#### Scenario: Structural rule is checked automatically
- **WHEN** the schema check runs over the database catalogue
- **THEN** it SHALL fail for any table with a `tenant_id` column that lacks forced RLS or whose primary key does not start with `tenant_id`

### Requirement: Least-privilege database roles
The database SHALL define `maestra_owner`, `maestra_app` and `maestra_consumer`, none with `BYPASSRLS` or superuser rights. `maestra_app` SHALL have no grant on `rejected_event`.

#### Scenario: App role cannot read the rejection record
- **WHEN** `maestra_app` selects from `rejected_event`
- **THEN** the database SHALL deny the statement

#### Scenario: No role bypasses RLS
- **WHEN** the role check queries `pg_roles` for the three roles
- **THEN** `rolbypassrls` and `rolsuper` SHALL be false for all of them

### Requirement: Reusable cross-tenant test harness
The repository SHALL provide a helper that, given a table name, seeds one row for tenant T-A and asserts that tenant T-B sees none through SQL and, where a read endpoint exists, through the API.

#### Scenario: Harness fails on a table without RLS
- **WHEN** the harness runs against a deliberately created table without RLS
- **THEN** the harness SHALL report a failure

