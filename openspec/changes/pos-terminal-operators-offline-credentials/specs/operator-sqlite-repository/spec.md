# Capability: operator-sqlite-repository

`packages/store-sqlite/src/repositories/operator.sqlite.ts`, migrations `identity/650-operator.sql` and `651-operator-attempt.sql`. Design D9.

## ADDED Requirements

### Requirement: Tables and constraints
Migration 650 SHALL create the `STRICT` tables `operator_snapshot` (one row), `operator`, `operator_revoked` and `operator_role`; migration 651 SHALL create `operator_attempt`. Constraints SHALL be as in design D9.

#### Scenario: Schema
- **WHEN** the runner applies the identity folder after P04's file 600
- **THEN** `schema.identity` SHALL be 651 and the five tables SHALL exist

#### Scenario: Range
- **WHEN** `npm run check:store-migrations` runs
- **THEN** it SHALL exit 0 with files 650 and 651 inside the identity range (650 to 699 owned by L9) and no clash with 600

#### Scenario: Wiring untouched
- **WHEN** `git diff --stat <wave base> -- packages/store-sqlite/src/adapter/repositories.ts` runs at the end of this change
- **THEN** it SHALL show no change, and the SQLite store SHALL return the real operator repository

#### Scenario: Constraints
- **WHEN** a raw connection inserts `active` 2, a negative `failures` or a second row in `operator_snapshot`
- **THEN** each SHALL fail

### Requirement: The `operator` conformance block passes
`operator.sqlite.ts` SHALL replace the E4 stub in place (amendment A-10; the wiring file `src/adapter/repositories.ts` of E4 SHALL NOT be edited) and implement `replaceSnapshot` (with `roleDefinitions`), `getSnapshotMeta`, `getOperator`, `listOperators`, `getRoleDefinitions`, `isRevoked`, `getAttemptState`, `recordFailedAttempt` and `clearAttempts`, and the `operator` block of `runStoreConformance` SHALL pass against SQLite.

#### Scenario: Conformance
- **WHEN** the block runs
- **THEN** every test SHALL pass with 0 skipped

#### Scenario: Replace is atomic
- **WHEN** `replaceSnapshot` is called inside a transaction that then throws
- **THEN** the previous operators, revoked ids and meta SHALL be intact

#### Scenario: Replace swaps everything
- **WHEN** a snapshot of 5 operators replaces one of 3
- **THEN** `listOperators` SHALL return the 5 and no row of the old 3 that is not in the new set

#### Scenario: Verifier text is kept as received
- **WHEN** an operator with a verifier of 89 characters is stored and read
- **THEN** the read value SHALL be equal

#### Scenario: Restart
- **WHEN** the store is reopened
- **THEN** the snapshot meta, the operators, the revoked ids and the attempt state SHALL be unchanged

### Requirement: Role definitions are stored with the snapshot
`replaceSnapshot` SHALL store `roleDefinitions` in the same transaction step as the operators, the revoked ids and the meta, and `getRoleDefinitions()` SHALL return them as copies (an empty array when none). No reserved replica record SHALL be written by this change.

#### Scenario: Write and read
- **WHEN** a snapshot with 2 role definitions is stored and the store is reopened
- **THEN** `getRoleDefinitions()` SHALL return the 2 definitions with their `permissions` and `limits` unchanged

#### Scenario: Swap
- **WHEN** a second snapshot with 1 definition replaces the first
- **THEN** `getRoleDefinitions()` SHALL return that 1 definition only, and a replace that throws inside its transaction SHALL leave the 2 old ones

#### Scenario: Fresh store
- **WHEN** `getRoleDefinitions()` runs before any snapshot
- **THEN** it SHALL return an empty array

#### Scenario: No reserved record
- **WHEN** a snapshot is stored
- **THEN** the replica repository SHALL hold no record whose `entityType` starts with `REPLICA_`
