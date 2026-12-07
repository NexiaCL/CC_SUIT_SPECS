# Capability: instance-pg-store

`packages/mfl-core/src/pg/`, `services/local-instance/db/changelog/{core,audit}/`. Detail in `design.md` D3. The `SigningStore` conformance suite (16 cases) of E6 is the acceptance.

## ADDED Requirements

### Requirement: The PostgreSQL store passes the same suite as the fake
`PgSigningStore` SHALL pass the 16 cases SS-1 to SS-16 of E6, including cases that start transactions in the same tick, and SHALL fail the five mutants of the suite when the same mutations are applied to it (as SQL or adapter variants).

#### Scenario: Suite
- **WHEN** `runSigningStoreConformance` runs against the PostgreSQL adapter (database test)
- **THEN** all 16 cases SHALL pass

#### Scenario: Mutants
- **WHEN** the adapter is run with `noRollback`, `overrun`, `dupKeys`, `unlinkedAudit` and `racyCounter` variants
- **THEN** each SHALL make at least one case fail

### Requirement: The counter is one atomic statement
`takeNextNumber` SHALL be a single `UPDATE ... RETURNING` that increments only when the lease is active, not expired and not exhausted, and SHALL classify a zero-row result into `no_lease`, `lease_expired` or `lease_exhausted`. No sequence SHALL be used.

#### Scenario: Never past the lease
- **WHEN** 500 concurrent takes run on a lease of 100 numbers
- **THEN** exactly 100 SHALL succeed with distinct numbers 1 to 100 and 400 SHALL return `lease_exhausted`

#### Scenario: Expiry boundary
- **WHEN** `now` equals `expires_at`
- **THEN** the take SHALL return `lease_expired`

#### Scenario: Rollback restores the counter
- **WHEN** a transaction takes a number and rejects
- **THEN** the next take SHALL return the same number

### Requirement: Lease install rules
`installLease` SHALL reject an overlap with `LeaseOverlapError`, and a new lease whose first number is not greater than the last number ever assigned in a lease it overlaps. Two active leases of one kind and series SHALL be refused by the partial unique index.

#### Scenario: Overlap
- **WHEN** a lease 1 to 100 exists and a lease 100 to 200 is installed
- **THEN** it SHALL be rejected with `LeaseOverlapError`

#### Scenario: Backward lease after restore
- **WHEN** the last number ever assigned is 57 and a lease 40 to 100 is installed
- **THEN** it SHALL be rejected

#### Scenario: Constraints without the adapter
- **WHEN** raw SQL inserts two documents with one number, or a lease with `last_assigned` above `last`
- **THEN** both SHALL fail with SQLSTATE 23505 and 23514

### Requirement: Schema is canonical and tenant-isolated
The six tables SHALL come from the canonical files under `src/pg/schema/`, SHALL have `tenant_id` and forced row-level security from the tenant-table template, SHALL be registered in the isolation harness, and the changelog ranges SHALL be `core/` 0001 to 0099 and `audit/` 0100 to 0199.

#### Scenario: Harness
- **WHEN** the isolation suite runs on `mfl_local`
- **THEN** every table SHALL pass and the audit SHALL find no unregistered table

#### Scenario: Canonical parity
- **WHEN** `assertSchemaEqualsCanonical` compares the migrated `mfl_local` schema with the canonical files
- **THEN** columns, constraints, indexes and policies SHALL be equal

#### Scenario: Liquibase twice
- **WHEN** `db:migrate` runs twice
- **THEN** the second run SHALL apply nothing and `check:service-changelogs` SHALL pass
