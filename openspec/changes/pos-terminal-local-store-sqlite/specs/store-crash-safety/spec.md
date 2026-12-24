# Capability: store-crash-safety

Kill tests of the adapter. Design D7. Risks R-3 and R-9; PoC-8 default gate.

## ADDED Requirements

### Requirement: A killed writer leaves a consistent sale path
A child process SHALL create, update and complete sales (sale, event log entry and queue entry in one transaction) and print `C <n>` after each commit. The parent SHALL kill it with `SIGKILL` at seeded delays and check the invariants of design D7, 100 times.

#### Scenario: Invariants after each of 100 kills
- **WHEN** the 100 runs with seed 20261204 finish
- **THEN** in every run `integrity_check` SHALL be `ok`, the completed sales SHALL number `c` or `c + 1`, every completed sale SHALL have exactly one queue entry and one `sale.completed` event and no other entry SHALL exist, `sale_sequence.last_sequence` SHALL equal the maximum sale sequence, `verifyChain()` SHALL be `ok`, and the next draft SHALL have `last_sequence + 1`

#### Scenario: The kill lands inside transactions
- **WHEN** the markers `B` and `E` of the 100 runs are counted
- **THEN** at least 20 runs SHALL have been killed between a `B` and its `E`, otherwise the test SHALL fail and the delay range SHALL be widened

#### Scenario: Printed commits are durable
- **WHEN** any run printed `C 37`
- **THEN** after reopening, the 37th completed sale SHALL exist

### Requirement: A killed page apply leaves a valid cursor
A child SHALL apply pages of 500 replica records with the cursor in one transaction. After 50 kills the replica SHALL hold either the previous state or the new one, never a mix.

#### Scenario: Cursor and records agree
- **WHEN** a run is killed
- **THEN** the cursor SHALL be the previous cursor with the previous record count, or the new cursor with the previous count plus 500

#### Scenario: Reopen and continue
- **WHEN** the store is reopened after each kill and the same page is applied again
- **THEN** it SHALL end at the new cursor with the previous count plus 500 and no duplicate record

### Requirement: A killed first open completes on the next open
A child SHALL open an empty file and run the migration runner. After 50 kills a second `migrate()` SHALL finish the remaining files without a checksum error.

#### Scenario: Partial migration
- **WHEN** a run is killed while migrating
- **THEN** `schemaInfo()` SHALL equal the highest numbers of the files whose transactions committed, and a following `migrate()` SHALL apply the rest and report schema replica 102, sale 202, log 401, queue 501 (the numbers of this change alone; the registry of the base also holds till 301 to 320 and identity 601 to 651, so `tests/crash/migrate-kill.test.ts`, which lists only the files of this change, fails on the base and is to be updated by the lane that owns the till and identity files)

### Requirement: Crash tests are in the gate
The crash tests SHALL run in a Jest project named `crash` with `--runInBand`, SHALL be part of `npm run verify`, SHALL need no Docker, and SHALL leave no child process and no temporary file.

#### Scenario: Cleanup
- **WHEN** the crash project ends
- **THEN** the temporary directory SHALL be empty and no child of the test process SHALL remain
