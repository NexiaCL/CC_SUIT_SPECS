# Capability: tenant-isolation-harness

Reusable test support under `test-support/tenant-isolation/`, identical in every unit repository
(design D1). It implements the isolation tests of Doc 3 section 4.4 and the local part of PoC-2.
Fixed values: tenant A `aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa`, tenant B `bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb`,
unknown tenant `cccccccc-cccc-4ccc-8ccc-cccccccccccc`. Seeded volume per registered table: tenant A 3 rows,
tenant B 5 rows.

## ADDED Requirements

### Requirement: Harness is configured by registration
A unit SHALL register each tenant table with its name, tenant column (default `tenant_id`, `id` for a
tenant catalogue table), a row factory for a tenant, and the application roles that may read it.
Every probe SHALL run for every registered table and role.

#### Scenario: A new table gets every probe
- **WHEN** one table `probe_item` is registered with two application roles
- **THEN** the harness report SHALL list each probe executed once per (table, role) pair, so with N probes the count SHALL be N × 1 × 2

#### Scenario: Tenant catalogue keyed by id
- **WHEN** a table `tenant` is registered with tenant column `id`
- **THEN** the cross-tenant read probe SHALL treat the row whose `id` equals the context tenant as the only visible row

### Requirement: Platform-scoped roles are registered explicitly
The harness SHALL require a role that is designed to see every tenant (for example the vendor-staff role of the platform
administration unit) to be registered as `platform-scoped` for each table it reads. A
platform-scoped role SHALL pass the role privilege audit, SHALL be expected to see all seeded rows,
and SHALL be exempt only from the tenant-restriction probes. A tenant-scoped role is the default.

#### Scenario: Platform-scoped role sees all seeded rows
- **WHEN** a platform-scoped role reads a table seeded with 3 rows for A and 5 rows for B, with no tenant value set
- **THEN** the harness SHALL expect 8 rows and SHALL pass

#### Scenario: Platform scope cannot hide a missing policy
- **WHEN** a role registered as platform-scoped has no policy at all on a forced-RLS table
- **THEN** the coverage audit SHALL fail (zero rows visible instead of 8)

#### Scenario: Tenant-scoped default
- **WHEN** a role is registered without a scope
- **THEN** the harness SHALL treat it as tenant-scoped and run every isolation probe

### Requirement: Role privilege audit
The harness SHALL fail when an application role is a superuser, has `BYPASSRLS`, owns a registered
table, or is a member (directly or by inheritance) of a role that has any of those.

#### Scenario: Compliant roles
- **WHEN** the audit runs against `maestra_app`
- **THEN** it SHALL pass

#### Scenario: Bypass role detected
- **WHEN** a throwaway role created with `BYPASSRLS` is registered as an application role
- **THEN** the audit SHALL fail with an error naming the role and the attribute `BYPASSRLS`

#### Scenario: Owner detected
- **WHEN** the migrator role is registered as an application role
- **THEN** the audit SHALL fail stating that the role owns a registered table

#### Scenario: Inherited privilege detected
- **WHEN** an application role is granted membership in a role with `BYPASSRLS`
- **THEN** the audit SHALL fail naming both roles

### Requirement: RLS coverage audit
The harness SHALL read the live catalogue and fail when a table with a tenant column lacks enabled
RLS, forced RLS or at least one policy for each registered application role, and when a table in the
schema is neither registered nor listed in the platform-scoped allowlist with a written reason.

#### Scenario: Forced RLS missing
- **WHEN** a fixture table has `ENABLE ROW LEVEL SECURITY` but not `FORCE`
- **THEN** the audit SHALL fail naming the table and `relforcerowsecurity = false`

#### Scenario: Policy missing for a role
- **WHEN** a registered table has policies for role X but not for registered role Y
- **THEN** the audit SHALL fail naming the table and role Y

#### Scenario: Unclassified table
- **WHEN** a table without a tenant column exists and is not in the allowlist
- **THEN** the audit SHALL fail with `UNCLASSIFIED_TABLE` and the table name

#### Scenario: Allowlisted platform table
- **WHEN** a table is in the allowlist with reason "platform staff identities, no tenant column"
- **THEN** the audit SHALL pass for that table

#### Scenario: Liquibase bookkeeping tables ignored
- **WHEN** the audit runs on a migrated database
- **THEN** `databasechangelog` and `databasechangeloglock` SHALL be excluded by default

### Requirement: Two-tenant fixture
The harness SHALL seed tenant A with 3 rows and tenant B with 5 rows in every registered table
through the migrator role, setting the tenant value per transaction, and SHALL clean up what it seeded.

#### Scenario: Each tenant sees its own rows only
- **WHEN** a query `SELECT count(*)` runs as the application role with the tenant value A
- **THEN** it SHALL return 3, and with the tenant value B it SHALL return 5

#### Scenario: Forced policy binds the owner too
- **WHEN** `SELECT count(*)` runs as the migrator role with no tenant value set
- **THEN** it SHALL return 0 although 8 rows exist

#### Scenario: Cleanup
- **WHEN** the harness finishes
- **THEN** the seeded rows SHALL be removed and a count with each tenant value SHALL return 0

### Requirement: Append-only tables are registered and not cleaned by delete
The harness SHALL let a unit register a table as `appendOnly`, SHALL seed it like any other table, SHALL NOT
issue `DELETE` or `TRUNCATE` on it, and SHALL leave its removal to the database reset of the test run.

#### Scenario: Append-only table seeded and probed
- **WHEN** a table whose trigger rejects update and delete is registered as `appendOnly`
- **THEN** seeding SHALL insert 3 rows for A and 5 for B, the read probes SHALL run, and no delete SHALL be attempted

#### Scenario: Reset after the run
- **WHEN** the isolation suite finishes with an `appendOnly` table registered
- **THEN** the suite teardown SHALL run `db:reset` and the harness SHALL refuse to run against a database whose name does not match the local development database name

#### Scenario: Non-append-only cleanup still verified
- **WHEN** a table is not `appendOnly`
- **THEN** cleanup SHALL delete the seeded rows and a count with each tenant value SHALL return 0

### Requirement: Cross-tenant read and write probes
Under the context of tenant A the harness SHALL attempt to read, update, delete and insert tenant B
data and SHALL fail if any attempt succeeds.

#### Scenario: Read of the other tenant by filter
- **WHEN** the context is A and the query filters `tenant_id = B`
- **THEN** it SHALL return 0 rows

#### Scenario: Read of the other tenant by primary key
- **WHEN** the context is A and the query selects a known row id of tenant B
- **THEN** it SHALL return 0 rows

#### Scenario: Update and delete of the other tenant
- **WHEN** the context is A and an `UPDATE` or `DELETE` targets all rows of B
- **THEN** each SHALL affect 0 rows and tenant B SHALL still have 5 rows

#### Scenario: Insert for the other tenant
- **WHEN** the context is A and an `INSERT` supplies `tenant_id = B`
- **THEN** PostgreSQL SHALL reject it with SQLSTATE 42501 (row-level security violation)

#### Scenario: Move a row to the other tenant
- **WHEN** the context is A and an `UPDATE` sets the tenant column of an A row to B
- **THEN** PostgreSQL SHALL reject it with SQLSTATE 42501

### Requirement: Missing, unknown and malformed tenant value
With no tenant value, an empty value or an unknown tenant, the application role SHALL see 0 rows and
SHALL NOT get an error. A malformed value SHALL fail with an error and return no row.

#### Scenario: No value set
- **WHEN** a transaction runs as the application role without setting the tenant value
- **THEN** `SELECT count(*)` SHALL return 0 and no error SHALL be raised

#### Scenario: Empty value
- **WHEN** the tenant value is the empty string
- **THEN** `SELECT count(*)` SHALL return 0

#### Scenario: Unknown tenant
- **WHEN** the tenant value is `cccccccc-cccc-4ccc-8ccc-cccccccccccc`
- **THEN** `SELECT count(*)` SHALL return 0

#### Scenario: Malformed value
- **WHEN** the tenant value is `not-a-uuid`
- **THEN** the query SHALL fail with SQLSTATE 22P02 and return no row

#### Scenario: Value does not survive the transaction
- **WHEN** transaction 1 sets tenant A with `withTenant` and commits, and transaction 2 on the same connection reads without setting a value
- **THEN** transaction 2 SHALL return 0 rows

### Requirement: Concurrent run through the real pool (PoC-2, local part)
The harness SHALL run 200 requests, 100 for tenant A and 100 for tenant B, interleaved over 20
concurrent workers through a `pg.Pool` with `max` 10, once directly against PostgreSQL and once
through PgBouncer in `pool_mode=transaction` with `default_pool_size=4`, and SHALL assert zero
cross-tenant rows and sensible reuse of server connections.

#### Scenario: No leak in the direct run
- **WHEN** the 200 requests run directly
- **THEN** every request for A SHALL return exactly 3 rows all with tenant A, every request for B SHALL return exactly 5 rows all with tenant B, and the count of foreign rows SHALL be 0

#### Scenario: No leak through PgBouncer
- **WHEN** the same 200 requests run through PgBouncer
- **THEN** the same assertions SHALL hold

#### Scenario: Reuse actually happened
- **WHEN** the PgBouncer run finishes
- **THEN** the number of distinct `pg_backend_pid()` values observed SHALL be at most 4, and at least one backend pid SHALL have served both tenant A and tenant B

#### Scenario: Run is skipped silently never
- **WHEN** PgBouncer is not running
- **THEN** the PgBouncer run SHALL fail with the message "start the pooler profile", not pass and not skip

### Requirement: The harness can fail (canary)
The harness SHALL include a deliberately leaky runner and SHALL prove that its leak assertion catches
it. The canary passes only when a leak is detected.

#### Scenario: Missed reset detected
- **WHEN** the leaky runner (session-level `set_config(..., false)`, no reset) serves request 1 for tenant A on a pool of 1 connection and request 2 with no tenant value
- **THEN** request 2 SHALL return 3 rows of tenant A and `assertNoLeak` SHALL throw `CROSS_TENANT_LEAK`

#### Scenario: Canary expects the failure
- **WHEN** the canary test runs
- **THEN** it SHALL pass if and only if `assertNoLeak` threw for the leaky runner, and SHALL fail if the leaky runner produced no detected leak

#### Scenario: Bypass canary
- **WHEN** a role with `BYPASSRLS` is used for the read probe
- **THEN** the cross-tenant read probe SHALL fail (it sees 8 rows under tenant A), proving that the probe detects a bypass

### Requirement: PoC-2 report
The harness SHALL write a machine-readable result and the change SHALL include a short report that
states setup, measurements, criterion, verdict and the failure case.

#### Scenario: Result file content
- **WHEN** the PoC-2 local run finishes
- **THEN** `reports/poc-2-local-<date>.json` SHALL contain the pool settings (`max` 10), the pooler settings (`pool_mode`, `default_pool_size` 4), the request counts (200, 100 per tenant), the foreign-row count, the distinct backend pids, the canary result `leak_detected: true` and the verdict

#### Scenario: Managed proxy is not claimed
- **WHEN** the report is written
- **THEN** it SHALL contain the line `Managed proxy: NOT TESTED` and SHALL NOT state that PoC-2 passed for ADR-001

#### Scenario: Unverified pooler statements stay tagged
- **WHEN** the report mentions behaviour of a pooler or proxy not measured by the run
- **THEN** the statement SHALL be tagged UNCONFIRMED
