# Capability: branch-server-database

The PostgreSQL schema of the branch server (database `pos_branch`, role `pos_branch_app`), its Liquibase folder, ranges, isolation and the parity of the shared ingest DDL. Design D11 and D12. Only the DDL-level requirements are here; behaviour is in the other capabilities.

## ADDED Requirements

### Requirement: Changesets in the folders and ranges that E3 created
`services/branch-server/db/changelog/core/` SHALL hold the four shared ingest changesets `0001` to `0004` and `services/branch-server/db/changelog/relay/` SHALL hold the eleven own changesets `0200-relay-item` to `0210-jwks-cache` (the order of design D11), inside the ranges of the E3 `ranges.json` (`core` 0001 to 0199, `relay` 0200 to 0299). This change SHALL NOT edit the master or `ranges.json` and SHALL NOT add a migration or changelog-check script: `npm run check:service-changelogs` (root, covers `services/branch-server`, S-1 amendment A-21) enforces name, range, duplicate, id and rollback rules and `npm run db:migrate` (root, covers `pos_branch`) applies them.

#### Scenario: Layout test
- **WHEN** a test lists the changeset files of the service
- **THEN** it SHALL find 15 files, 4 in `core` and 11 in `relay`, every number inside the range of its folder, every id equal to its file name and every file with a rollback, and no other folder

#### Scenario: Range violation caught by the root check
- **WHEN** a temporary copy adds `relay/0100-x.sql`
- **THEN** `npm run check:service-changelogs` SHALL exit 1 naming the file, the folder `relay` and the range 0200 to 0299

#### Scenario: Clean run
- **WHEN** the root check runs on the delivered folders
- **THEN** it SHALL exit 0 and `db:migrate` for `pos_branch` SHALL apply 15 changesets on an empty database

### Requirement: Fifteen tenant tables with forced row-level security
Each of `sync_terminal`, `sync_item`, `sync_gap`, `sync_alert`, `relay_item`, `relay_confirmation`, `relay_cloud_mark`, `k4_page`, `k4_state`, `suspended_sale`, `suspended_sale_claim`, `lan_device_key`, `operator_snapshot_cache`, `device_revocation` and `jwks_cache` SHALL have a `tenant_id` column, `ENABLE` and `FORCE ROW LEVEL SECURITY`, a policy for `pos_branch_app` and one for `pos_migrator` bound to `app.tenant_id`, a rollback, and a registration in the isolation harness of the service. Every transaction SHALL use `withTenant` with the tenant of the identity file.

#### Scenario: Cross-tenant read
- **WHEN** the harness inserts a row of `TEN_A` into each table and reads as `TEN_B`
- **THEN** every table SHALL return 0 rows and the harness SHALL report 15 of 15 isolated

#### Scenario: Wrong tenant in a token
- **WHEN** a token carries a `tenant_id` different from the identity tenant
- **THEN** the LAN layer SHALL refuse it before any query (`WRONG_STORE`-class reason `TOKEN_INVALID`) and 0 connections SHALL be opened

#### Scenario: Application role limits
- **WHEN** `pos_branch_app` tries `CREATE TABLE`, and `UPDATE` or `DELETE` on `sync_item`
- **THEN** all three SHALL fail

### Requirement: Column and constraint rules of the own tables
`relay_item` SHALL have the primary key `(tenant_id, kind, terminal_id, sequence)`, `state` in `PENDING`, `IN_FLIGHT`, `DONE`, `REJECTED`, `cloud_ack_level` 0 or 2, and an index on `(tenant_id, state, terminal_id, sequence)`. `k4_page` SHALL be unique on `(tenant_id, store_id, kind, request_key, schema_version)`. `suspended_sale_claim` SHALL have a partial unique index on `(tenant_id, sale_id)` where `state = 'LIVE'`. `lan_device_key` SHALL be unique on `(tenant_id, jkt)` and refuse a JWK with a member `d` by a check on the stored JSON. `jwks_cache` SHALL hold one row per tenant.

#### Scenario: Duplicate relay row
- **WHEN** two inserts use the same `(kind, terminal, sequence)`
- **THEN** the second SHALL fail with a unique violation

#### Scenario: Private key refused at the database
- **WHEN** an insert into `lan_device_key` has `public_jwk` with `d`
- **THEN** the check constraint SHALL reject it

#### Scenario: Two live claims
- **WHEN** a second `LIVE` claim row is inserted for the same sale
- **THEN** the insert SHALL fail

### Requirement: Shared ingest DDL is a verified copy
`db/changelog/core/0001` to `0004` SHALL be byte copies of the four files of `services/sync/db/changelog/core/` with three textual replacements (`pos_sync_app` to `pos_branch_app`, `${appRole}` to `pos_branch_app`, `${migratorRole}` to `pos_migrator`, because the branch master of E3 defines no Liquibase property and is not edited here), produced by `scripts/copy-shared-ddl.mjs`, and a test SHALL compare them.

#### Scenario: Parity
- **WHEN** the parity test applies the replacements to the cloud files and compares with the branch files
- **THEN** all 4 SHALL be equal

#### Scenario: Drift is caught
- **WHEN** a temporary copy of a cloud file changes one character
- **THEN** the parity test SHALL fail naming the file

#### Scenario: Missing sibling file
- **WHEN** the cloud folder is not present (a lone checkout)
- **THEN** the test SHALL fail with a message unless `CONTRACTS_REQUIRED` is unset, in which case it SHALL skip with a visible warning, as the shared drift scripts do

### Requirement: Migrations run through the root script
`npm run db:migrate` SHALL apply the master of `pos_branch` (the E3 script, memory limits of E3 kept), and running it twice SHALL change nothing. Tests of this change SHALL call the root script, not their own.

#### Scenario: Idempotent migrate
- **WHEN** the root `db:migrate` runs twice on an empty `pos_branch`
- **THEN** the second run SHALL apply 0 changesets for `pos_branch`

#### Scenario: Rollback of the last changeset
- **WHEN** the last changeset (`relay/0210-jwks-cache`) is rolled back and applied again
- **THEN** the schema SHALL return to the same table and index list
