# Capability: till-sqlite-repository

`packages/store-sqlite/src/repositories/till.sqlite.ts`, migrations `till/300-till-session.sql` and `till/301-till-movement.sql`. Design D8.

## ADDED Requirements

### Requirement: Tables and database rules
The migrations SHALL create the `STRICT` tables `till_session` and `till_movement` of design D8, a partial unique index that allows one `OPEN` till per terminal, append-only triggers on movements, a trigger that refuses a movement for a closed till with `TILL_CLOSED`, and a trigger that refuses any update of a closed session.

#### Scenario: Schema
- **WHEN** the runner applies the till folder
- **THEN** `schema.till` SHALL be 301 and the tables, the index and the 4 triggers SHALL exist

#### Scenario: Range
- **WHEN** `npm run check:store-migrations` runs
- **THEN** it SHALL exit 0 with 300 and 301 inside the till range, leaving 320 to 339 free for P10

#### Scenario: One open till in the database
- **WHEN** a raw connection inserts a second `OPEN` session for the same terminal
- **THEN** it SHALL fail

#### Scenario: Append only
- **WHEN** a raw connection updates or deletes a movement
- **THEN** it SHALL fail with `TILL_MOVEMENT_APPEND_ONLY`

#### Scenario: Closed till
- **WHEN** a raw connection inserts a movement for a closed till, or updates a closed session
- **THEN** each SHALL fail

### Requirement: The `till` conformance block passes
`till.sqlite.ts` SHALL replace the E4 stub in place (no edit to `src/adapter/repositories.ts`, which E4 pre-created) and implement `openTill`, `getOpenTill`, `getTill`, `appendMovement`, `listMovements` and `closeTill`, mapping the aborts to `TILL_CLOSED` and `TILL_ALREADY_OPEN`, and the `till` block of `runStoreConformance` SHALL pass against SQLite.

#### Scenario: Conformance
- **WHEN** the block runs
- **THEN** every test SHALL pass with 0 skipped

#### Scenario: Movement order
- **WHEN** 5 movements are appended with out-of-order timestamps
- **THEN** `listMovements` SHALL return them in append order

#### Scenario: Restart
- **WHEN** the store is reopened with an open till
- **THEN** `getOpenTill` SHALL return it and `openTill` SHALL throw `TILL_ALREADY_OPEN`

#### Scenario: Close body round trip
- **WHEN** a close body of 2 KB is stored and read
- **THEN** it SHALL be equal as canonical JSON
