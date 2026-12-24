# local-database-and-migrations Specification

## Purpose
TBD - created by archiving change pos-platform-dev-environment. Update Purpose after archive.
## Requirements
### Requirement: Local PostgreSQL through Docker Compose
Each scaffolded repository SHALL start a PostgreSQL 16 database with `npm run db:up`, wait for its
healthcheck, and expose it on a host port that does not clash with the other repository
(ADMIN 55432, MAESTRA 55433, TENANT_ADMIN 55434).

#### Scenario: Database becomes healthy
- **WHEN** `npm run db:up` runs on a clean machine with Docker
- **THEN** within 60 seconds `pg_isready` on the mapped port SHALL succeed and the command SHALL exit 0

#### Scenario: Both repositories at once
- **WHEN** `db:up` runs in `CC_SUIT_ADMIN`, `CC_SUIT_MAESTRA` and `CC_SUIT_TENANT_ADMIN`
- **THEN** the three databases SHALL be reachable on ports 55432, 55433 and 55434

#### Scenario: Optional pooler profile
- **WHEN** `docker compose --profile pooler up -d` runs
- **THEN** PgBouncer SHALL listen on 56432 (ADMIN), 56433 (MAESTRA) or 56434 (TENANT_ADMIN) in `pool_mode=transaction` with `default_pool_size=4`

### Requirement: Role bootstrap with no bypass
On first start the database SHALL contain the migrator role and the application roles of design D5,
each with `LOGIN`, `NOSUPERUSER`, `NOBYPASSRLS`, `NOCREATEROLE`, `NOCREATEDB`, and only the migrator
SHALL own schema objects.

#### Scenario: Role attributes in ADMIN
- **WHEN** a test reads `pg_roles` for `admin_migrator`, `admin_app_platform` and `admin_app_tenant`
- **THEN** all three SHALL have `rolsuper = false` and `rolbypassrls = false`, and only `admin_migrator` SHALL own the schema `public` objects

#### Scenario: Role attributes in MAESTRA
- **WHEN** a test reads `pg_roles` for `maestra_migrator` and `maestra_app`
- **THEN** both SHALL have `rolsuper = false` and `rolbypassrls = false`

#### Scenario: Role attributes in TENANT_ADMIN
- **WHEN** a test reads `pg_roles` for `tadmin_migrator` and `tadmin_app`
- **THEN** both SHALL have `rolsuper = false` and `rolbypassrls = false`, and only `tadmin_migrator` SHALL own the schema `public` objects

#### Scenario: Application role cannot create objects
- **WHEN** `admin_app_tenant` runs `CREATE TABLE x (id int)`
- **THEN** PostgreSQL SHALL reject it with a permission error (SQLSTATE 42501)

### Requirement: Liquibase project layout and changelog convention
Each repository SHALL hold `db/changelog/db.changelog-root.yaml`, `db/changelog/changes/NNNN-slug.sql`
and `db/templates/tenant-table.sql`, and `npm run check:changelog` SHALL enforce the convention of
design D9.

#### Scenario: Gapless numbering
- **WHEN** the changes folder holds `0001-baseline.sql` and `0003-x.sql`
- **THEN** `check:changelog` SHALL exit 1 naming the missing number 0002

#### Scenario: Duplicate number
- **WHEN** two files start with `0002-`
- **THEN** `check:changelog` SHALL exit 1

#### Scenario: Id must match the file
- **WHEN** `0002-tenant-table.sql` declares `--changeset admin:0002-other`
- **THEN** `check:changelog` SHALL exit 1 naming the file

#### Scenario: Rollback is mandatory
- **WHEN** a changeset has no `--rollback` line
- **THEN** `check:changelog` SHALL exit 1 naming the changeset

#### Scenario: Destructive change needs the contract label
- **WHEN** a changeset contains `DROP COLUMN` and no `labels:contract`
- **THEN** `check:changelog` SHALL exit 1 explaining expand then contract

#### Scenario: Compliant changelog
- **WHEN** the baseline changeset is the only file and is compliant
- **THEN** `check:changelog` SHALL exit 0

### Requirement: Migrations run as the migrator only and are repeatable
`npm run db:migrate` SHALL apply pending changesets as the migrator role, apply none on a second run,
and SHALL fail when pointed at an application role.

#### Scenario: Second run applies nothing
- **WHEN** `db:migrate` runs twice on a fresh database
- **THEN** the second run SHALL report 0 changesets applied and the row count of `databasechangelog` SHALL be unchanged

#### Scenario: Application role refused
- **WHEN** `db:migrate` runs with the credentials of `admin_app_tenant`
- **THEN** it SHALL fail with a permission error and the schema SHALL be unchanged

#### Scenario: Seeds are not loaded by default
- **WHEN** `db:migrate` runs with default contexts
- **THEN** no changeset with context `test-seed` SHALL be applied

### Requirement: Reset gives a known state
`npm run db:reset` SHALL drop and recreate the local database from the bootstrap and re-apply all
changesets, leaving every tenant table empty.

#### Scenario: Reset empties data
- **WHEN** a test inserts 3 rows in a fixture table and `db:reset` runs
- **THEN** the table SHALL be absent or hold 0 rows and the changelog SHALL be fully re-applied

### Requirement: Tenant table pattern
The template `db/templates/tenant-table.sql` SHALL create a tenant table with a `tenant_id uuid NOT
NULL` column, `ENABLE ROW LEVEL SECURITY`, `FORCE ROW LEVEL SECURITY`, one policy per application
role and one for the migrator role (used for seeding and backfills, still bound to the tenant value) with both `USING` and `WITH CHECK` on `tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid`,
explicit grants, and a rollback.

#### Scenario: Template output passes the harness
- **WHEN** the template is instantiated for `probe_item` and the isolation harness runs
- **THEN** the RLS coverage audit and the cross-tenant probes SHALL pass

#### Scenario: Template without FORCE fails the harness
- **WHEN** a variant of the template omits `FORCE ROW LEVEL SECURITY`
- **THEN** the RLS coverage audit SHALL fail naming the table (see capability `tenant-isolation-harness`)

