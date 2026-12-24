# Tasks: POS terminal local store on SQLite (P02)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L2, wave 1. Reports go to `openspec/changes/pos-terminal-local-store-sqlite/reports/` of the specs workspace.
No Docker and no PostgreSQL: SQLite files live in a temporary directory created by each test (`fs.mkdtemp` under the OS temporary folder) and removed in `afterEach`. Jest runs with `--maxWorkers=2`, the crash project with `--runInBand`. Tests that run `git` drop every `GIT_*` variable.
Tables are SQLite tables: Liquibase and PostgreSQL tenant isolation do not apply; the equivalents are the migration runner tests and the conformance suite of E4. The terminal holds one tenant's data (see P04 for the binding to a tenant).

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L2 that the factory worktree provides; outside the factory create `feature/pos-terminal-local-store-sqlite` from the wave 1 base. Do not create a second branch (build S1: worktree branch factory/027-L2)
- [x] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change (build S1: verify:fast green at the start)
- [x] 0.3 Confirm `packages/store-ports` conformance is green on the in-memory store, the SQLite stubs of E4 exist (`createNotImplemented`), `packages/store-sqlite/src/adapter/repositories.ts` exists with its 9 import lines (A-10; read-only for this change), `LocalStore.wipe`, `UNSYNCED_DATA` and `ReplicaCursorState.appliedSeq` are in the E4 types, and `packages/store-sqlite/scripts/check-store-migrations.mjs` runs

## 1. Spike and driver port

- [x] 1.1 Spike (time-boxed, 1 hour): in a scratch test open a file with `node:sqlite`, set WAL, open a second connection, read a committed snapshot while a transaction is open on the first, use `RETURNING`, and kill a child mid-write; record the Node version and the result in the report; if any step fails, use `better-sqlite3` behind the same port and say so (OQ-P02-1) (build S1 result: node:sqlite passed on Node 22.22.3: WAL, second-connection snapshot, RETURNING, SIGKILL mid-write; no new dependency, `tests/spike/node-sqlite.spike.test.ts`; Node prints an ExperimentalWarning)
- [x] 1.2 Write failing tests for the `SqlDriver` contract: pragmas of both connections, reader does not see uncommitted rows, bound parameters, `exec` of several statements, `close` rejects later calls
- [x] 1.3 Implement `SqlConnection`, `SqlDriver` and `node-sqlite.driver.ts`; make 1.2 pass
- [x] 1.4 Write the failing static tests: no template literal with `${` in `run`, `all`, `get` calls; `src/browser.ts` import graph has no `node:*`, no `node-sqlite.driver.ts`, no `fs-source.ts` (build S1: `tests/static-checks.test.ts`; the import graph is read by regex, a control proves it sees `node:sqlite`)
- [x] 1.5 Create `src/browser.ts` and the Node-only files; make 1.4 pass; add the lint fixture to the E3 boundaries config only if the lane check allows (otherwise write the test as a Jest test that reads the files) (build S1: written as a Jest test that reads the files, no lint fixture added)

## 2. Migration runner

- [x] 2.1 Write failing tests: fresh store, second run, changed file, missing file, late file, failing file with no SQL in the error, other lanes' folders, `schema_migrations` content
- [x] 2.2 Implement `MigrationSource`, `createFsMigrationSource`, `createMigrationRunner`; make 2.1 pass (build S1: migrations are TypeScript modules `NNN-name.ts` exporting `{ id, sql }` (E4 D5 amendment), not `.sql` files: `createBundledMigrationSource(migrations)` maps the id to its area by the E4 ranges; `createFsMigrationSource` reads `<area>/NNN-name.sql` for tests and lives in `src/runner/fs-source.ts` because the range checker allows only `index.ts` and `migration.ts` at the top of `src/migrations`)
- [x] 2.3 Write the failing lint test for migration files (no `DROP TABLE`, no `IF NOT EXISTS` on a table, every table `STRICT`, name pattern, range) and run `check:store-migrations` (build S1: rules in `tests/support/migration-lint.ts`, applied to every migration of the central list)
- [x] 2.4 Write failing tests for `scripts/bundle-migrations.mjs` (same list as the fs source, deterministic), the `.gitignore` entry and the `prebuild` npm script of the workspace; implement the script, the script entry and `createBundledMigrationSource`; make pass (E3 `terminal:build` runs the `prebuild`, nothing else is needed) (build S1: NOT built as written. With TypeScript modules the compiler bundles the migrations, so `scripts/bundle-migrations.mjs`, `bundle.generated.ts`, the `.gitignore` entry and the `prebuild` script have no purpose, and `packages/store-sqlite/scripts/**` is outside lane L2 ownership. Done: `createBundledMigrationSource` and its test that both sources give the same list for the same content. The spec text on the generated bundle should be amended at the ceremony)

## 3. Replica repository (migrations 100 to 102)

- [x] 3.1 Write the three migration files and a failing test that the fresh schema has the tables (`replica_cursor` with `applied_seq`), the partial index and `schema` replica 102
- [x] 3.2 Run the `replica` conformance block against the SQLite store (it fails: the stub throws); implement `replica.sqlite.ts` (`getCursorState`, `setCursorState`, `putIfNewer`, `get`, `list`, `findBarcodes`, `count`, `clear`) including the `applied_seq` column; make the block pass (build S1: needed the store core, so `createSqliteStore` (transaction FIFO, nesting, close, reads on the reader, writes in an implicit transaction, fault source for the conformance hooks) was written here; `wipe` stays NOT_IMPLEMENTED for 7.2a. `SqliteDatabase` gained an optional `access` so the E4 stubs and the stub-fails proof still compile. The test list of the conformance run is `tests/support/conformance-blocks.ts`, widened in 7.3)
- [x] 3.3 Write failing tests: cursor state with `appliedSeq` round trip and reopen, missing, negative and fractional `appliedSeq` give `INVALID_ARGUMENT`, fresh store gives null; stale and equal versions, tombstone blocks resurrection, page and cursor with an error after 250 of 500 writes, paging 120 as 50, 50, 20, limit bounds 0 and 1,001; make pass
- [x] 3.4 Write the failing `EXPLAIN QUERY PLAN` test for `findBarcodes` over 10,000 rows (names `replica_barcode_lookup`, no `SCAN`); make pass (build S1: the plan test EXPLAINs the statement the repository really ran, recorded by a driver wrapper)

## 4. Sale repository (migrations 200 to 202)

- [x] 4.1 Write the three migration files and a failing schema test
- [x] 4.2 Run the `sale` conformance block; implement `sale.sqlite.ts` (`createDraft` with the upsert and `RETURNING`, `get`, `findByKey`, `updateDraft`, `suspend`, `resume`, `complete`, `cancel`, `listByStatus`, `getSequenceState`, `raiseSequenceFloor`); make the block pass (build S1: conformance block `sale` enabled in `tests/support/conformance-blocks.ts`)
- [x] 4.3 Write failing tests: rollback releases nothing, two terminals without gaps, completed twice and updated, unique pair refused by a raw connection, error mapping (`SALE_EXISTS`, `SALE_NOT_FOUND`, `SALE_IMMUTABLE`); make pass
- [x] 4.4 Write the failing `EXPLAIN QUERY PLAN` test for `listByStatus` and `getSequenceState`; make pass

## 5. Event log repository (migrations 400 and 401)

- [x] 5.1 Write the two migration files (table and triggers) and the failing tests: raw `UPDATE` and `DELETE` abort with `EVENT_LOG_APPEND_ONLY` (build S2: migrations 400 and 401, trigger tests in tests/schema/log-schema.test.ts)
- [x] 5.2 Run the `event-log` conformance block; implement `event-log.sqlite.ts` (`append` with the chain hash inside the transaction, `readFrom`, `lastSeq`, `verifyChain`, same-event idempotence, `KEY_REUSED_DIFFERENT_PAYLOAD`); make pass (build S2: event-log conformance block green, tests/repositories/event-log.sqlite.test.ts)
- [x] 5.3 Write failing tests: tampered payload through `hooks.corruptEventPayload(3)` gives `brokenAtSeq` 3, 50 concurrent appends give sequences 1 to 50 and a verified chain; make pass (build S2: covered by the event-log tests and the conformance hooks)

## 6. Upload queue repository (migrations 500 and 501)

- [x] 6.1 Write the two migration files and the failing schema test (build S2: migrations 500 and 501, tests/schema/queue-schema.test.ts)
- [x] 6.2 Run the `upload-queue` conformance block; implement `upload-queue.sqlite.ts` with the level-1 rules of E4 (claim only level 0, level 1 rests as `PENDING`, level never decreases, quarantine keeps the level, purge only level 2 and never quarantined, `releaseInFlight`, `counts`, `oldestPendingAt`); make pass (build S2: upload-queue conformance block green)
- [x] 6.3 Write failing tests for the scenarios of the spec (level 1 not claimed again, purge keeps what matters, counts `{1, 0, 1, 1, 2}`, restart after a crash, known key same and different body); make pass (build S2: tests/repositories/upload-queue.sqlite.test.ts)
- [x] 6.4 Write the failing `EXPLAIN QUERY PLAN` test for `claimBatch` and `list(state)` (index `upload_by_state` and no `USE TEMP B-TREE FOR ORDER BY`, the A-7 order); make pass. The list-order conformance scenarios are E4's: run them in the `upload-queue` block and do not duplicate them (build S2: tests/repositories/query-plans.test.ts)

## 7. The store, the conformance run and the differential test

- [x] 7.1 Write the failing test that `createSqliteStore` runs the runner, exposes `schemaInfo()`, serialises transactions FIFO, rethrows the same error object, refuses nesting with `NESTED_TRANSACTION`, rejects with `STORE_CLOSED` after `close`, and keeps the five other aggregates (including `fiscalJournal.markInDoubt`) as `NOT_IMPLEMENTED` stubs, and that `git diff` of `src/adapter/repositories.ts` is empty (build S2: tests/store/sqlite-store.test.ts and src/adapter/repositories.test.ts)
- [x] 7.2 Implement `createSqliteStore` around the E4 file `src/adapter/repositories.ts` (never edit it; design D6); make pass (build S2: src/adapter/sqlite-store.ts; wiring file untouched)
- [x] 7.2a Write the failing `wipe` tests of the spec (synced data wiped and sequences restart, level 1 and quarantined block, forced wipe, triggers survive wipe and failed wipe, atomic failure through a raising trigger, marker not left in the file and WAL, `STORE_CLOSED`); implement `wipe` (design D6: FIFO queue, one transaction, tables from `sqlite_master`, trigger drop and re-create, `sqlite_sequence`, then checkpoint and `VACUUM`); make pass (build S2: src/adapter/wipe.ts, tests/store/wipe.test.ts and wipe-faults.test.ts)
- [x] 7.3 Write `tests/conformance/sqlite.conformance.test.ts` with `hooks.reopen` and `hooks.corruptEventPayload`; add the npm script `test:conformance` with the name pattern for the six blocks, and the test that the pattern matches the expected number of ids; make the run green (build S2: tests/conformance/sqlite.conformance.test.ts, 57 conformance tests green, pattern test in conformance-pattern.test.ts)
- [x] 7.4 Write the differential test (500 seeded operations, 125 per aggregate, same answers and codes in the in-memory store and the SQLite store); fix any difference in the adapter, never in E4 (build S2: tests/conformance/differential.test.ts, green)
- [x] 7.5 Mutation spot check by hand: `>` to `>=` in `putIfNewer`, remove the `ack_level = 0` filter, remove the rollback; the conformance run fails each time; restore (build S3 re-run by hand on the conformance and differential subset (127 tests): `>` to `>=` in putIfNewer failed 3, removing `ack_level = 0` in claimBatch failed 7, removing the rollback failed 16; all restored)
- [x] 7.6 Refactor: one helper for row mapping and one for error mapping; no duplicated SQL text across repositories (build S2: row-mapping.ts, guards.ts, tests/repositories/no-duplicate-sql.test.ts)

## 8. Encryption binding (specs/store-encryption-binding)

- [x] 8.1 Write failing tests for `openSqliteStore` with the Node adapter (production policy throws and closes, development policy opens), with the fake plugin (one `keyFor`, one key to the plugin, status, policy passes), and with the key store down (no file created) (build S2: tests/encryption/open-sqlite-store.test.ts)
- [x] 8.2 Implement `capacitor-sqlite.driver.ts`, `CapacitorSqlitePlugin`, `tests/support/fake-capacitor-plugin.ts` and `openSqliteStore`; make pass (build S2: capacitor driver, fake plugin and openSqliteStore; see the build decision in design.md)
- [x] 8.3 Write the failing scans: the three encodings of the key absent from every file of the store directory, from the serialised errors and from the captured log lines; make pass (build S2: tests/encryption/no-key-at-rest.test.ts)
- [x] 8.4 Run the driver contract tests of 1.2 against the Capacitor adapter over the fake plugin; make pass; write the PoC-8 handover note in the report (what to run on a device: open encrypted, kill a write, scan the file for the key) (build S2: tests/driver/capacitor-sqlite.driver.test.ts; the PoC-8 device handover note goes into the gate report)

## 9. Crash tests (specs/store-crash-safety)

- [x] 9.1 Write `tests/crash/child-writer.mjs` and the failing test `kill.test.ts` for the sale path (100 runs, seed 20261204, markers `B`, `C <n>`, `E`); first run it against a deliberately broken child that completes a sale and enqueues in two transactions, and confirm the invariants catch it (build S3: child-writer.mjs, kill.test.ts; the split-transaction child is caught by the checker (first test))
- [x] 9.2 Make the sale-path test pass with the real adapter; confirm at least 20 of 100 runs were killed inside a transaction; widen the delay range if not; record the numbers in the report (build S3 numbers: 100 runs seed 20261204, 98 killed inside a transaction, 4503 sales committed and printed, delay range 20 to 200 ms)
- [x] 9.3 Write `child-replica.mjs` and the 50-run page and cursor test; make pass (build S3: child-replica.mjs, replica-kill.test.ts: 50 runs, 49 killed inside a transaction, 47 with at least one page committed)
- [x] 9.4 Write `child-migrate.mjs` and the 50-run first-open test; make pass (build S3: child-migrate.mjs, migrate-kill.test.ts: 50 runs, all killed before completion, stopped after 0 to 10 files)
- [x] 9.5 Add the Jest project `crash` (`--runInBand`), add it to `verify`, and write the cleanup test (no child process, empty temporary directory) (build S3: Jest project `crash` in jest.config.cjs; `test:crash` is chained into the workspace `test:unit` so `verify` runs it; cleanup.test.ts; check-store-migrations test updated for the new script chain. test:crash 9 passed in 56 s)

## 10. Review and Update Existing Unit Tests (MANDATORY)

- [x] 10.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test) (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)
- [x] 10.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)
- [x] 10.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)

## 11. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [x] 11.1 Prepare: record the list of files in the temporary store directory used by the tests (expected: empty) and the baseline of `schema_migrations` of a fresh store (expected: 0 rows) (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)
- [x] 11.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/store-sqlite`; record passed, failed, skipped (0 skipped expected) (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)
- [x] 11.3 Run targeted tests: `npm run test:conformance --workspace @cc-suit/store-sqlite`; record passed, failed, skipped (0 skipped expected) (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)
- [x] 11.4 Run targeted tests: `npm run test:crash --workspace @cc-suit/store-sqlite`; record passed, failed, skipped (0 skipped expected) (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)
- [ ] 11.5 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime
- [x] 11.6 Verify the post-test state equals the baseline (no leftover store file, no leftover child process, no change under `vendor/**`); restore if not (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)
- [x] 11.7 Create `openspec/changes/pos-terminal-local-store-sqlite/reports/YYYY-MM-DD-step-11-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 10.2 (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)
- [ ] 11.8 Mark this step complete only after the tests pass and the report exists

## 12. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [x] 12.1 Record N/A in the report: this change adds no HTTP endpoint, handler or server. The store is an in-process library. No `curl` is run (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)

## 13. E2E Testing with Playwright MCP (N/A with reason)

- [x] 13.1 Record N/A in the report: this change has no screen. The screens that use it are written by other changes and run in P23. No lane runs Playwright before wave 6 (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)

## 14. Update Technical Documentation (MANDATORY)

- [x] 14.1 Write `packages/store-sqlite/docs/adapter.md` (inside the owned path): driver port, adapters, migration rules, how to add a migration in your own range, how to run the crash tests, the PoC-8 device checklist (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)
- [x] 14.2 Tell the owners of the other five aggregates (P04, P06, P09, P10, P24) in the report that each replaces only its own `src/repositories/<aggregate>.sqlite.ts` stub in place and edits no wiring (A-10), and tell P24 that `markInDoubt` and the `IN_DOUBT` state are its SQLite work (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)
- [x] 14.3 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report (par-ver 2026-12-22: reports/2026-12-22-step-11-unit-test-and-state-verification.md)

## 15. Lane gate

- [ ] 15.1 `node scripts/check-lane-ownership.mjs L2 --base <wave base>` exits 0; paste its output in the report
- [ ] 15.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Still open" list of `design.md` section "Resolved by S-1 amendments and still open", updated with what the build found)
