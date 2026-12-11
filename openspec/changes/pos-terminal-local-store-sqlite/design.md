# Design: POS terminal local store on SQLite (P02)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lane L2, wave 1. Sources: `architecture.md` (gate rows PoC-8 and PoC-4, D-1 `store-sqlite`, R-3, R-9), `docs/pos-platform/02-technical-architecture.md` sections 6.2 (logical stores), 6.3 (sequence), 6.7 (journal and event log, same transaction), 6.8 (crash recovery), 8.4 (encryption at rest), and the frozen E4 design D2 to D9, D11.

## Context

E4 gave the ports, the in-memory store that defines the behaviour, and a conformance suite with 7 mutants. The default of the PoC-8 gate row is: a Node adapter for development and tests (SQLite in WAL mode with `synchronous=FULL`, unencrypted), an Android adapter with SQLCipher through the Capacitor SQLite plugin, a desktop adapter later (OQ-14), and a crash test that kills a child process during a write. This change builds that, for the four aggregates that lane L2 owns. Lane L1 (P04), L8 (P09, P10), L9 (P06) and L15 (P24) add the other five on the same driver and runner, each by replacing its own `*.sqlite.ts` stub in place; the wiring file `src/adapter/repositories.ts` is created by E4 (A-10) and nobody edits it.

## Goals / Non-goals

**Goals**
- The real adapter passes the same conformance tests as the fake for the blocks it implements.
- A process killed at any point leaves a database that opens, passes `integrity_check`, and satisfies the invariants of the sale and replica paths.
- The browser and Capacitor bundles contain no Node import.

**Non-goals**
- The other five repositories, the K4 apply rule, the sale rules, the Angular wiring beyond what `package.json` and exports need, a SQLCipher build, any claim about performance on the target terminal (Q8, OQ-16).

## Decisions

### D1. The driver port

```ts
interface SqlRow { readonly [column: string]: string | number | null | Uint8Array }
interface SqlConnection {
  run(sql: string, params?: readonly SqlValue[]): Promise<{ changes: number; lastInsertRowid: number }>;
  all(sql: string, params?: readonly SqlValue[]): Promise<SqlRow[]>;
  get(sql: string, params?: readonly SqlValue[]): Promise<SqlRow | undefined>;
  exec(script: string): Promise<void>;                 // several statements, no parameters (migrations)
  close(): Promise<void>;
}
interface SqlDriver {
  readonly writer: SqlConnection;                       // used only by transactions and by migrations
  readonly reader: SqlConnection;                       // a second connection to the same file, WAL snapshot reads
  encryption(): EncryptionStatus;
  supportsKey(): boolean;                               // true only for an encrypted adapter
  close(): Promise<void>;
}
```

Why two connections: E4 says a read outside a transaction, issued while a transaction runs, sees the last committed state. On one connection an interleaved read would see the open transaction's uncommitted rows. WAL gives the reader a snapshot of the last commit. A conformance test of E4 ("reads see committed state") must pass on this adapter and is the proof.
Parameters are always bound, never concatenated; the only string-built SQL is the table name constants of this package. A static test fails on a template literal that contains `${` inside a `run`, `all`, `get` call with user data.

### D2. Adapters

| Adapter | File | Binding | Notes |
|---|---|---|---|
| Node | `src/driver/node-sqlite.driver.ts` | `node:sqlite` `DatabaseSync` (Node 22, `engines` of the root) | Pragmas on both connections: `journal_mode=WAL`, `synchronous=FULL` on the writer, `foreign_keys=ON`, `busy_timeout=5000`. Reports `{enabled: false, cipher: null, keyId: null, hardwareBacked: false}`. Used in tests, development and the branch of PoC-8 that does not need encryption. The file lives where the caller says (a temporary directory in tests) |
| Capacitor | `src/driver/capacitor-sqlite.driver.ts` | a minimal local interface `CapacitorSqlitePlugin` (`createConnection`, `open`, `execute`, `run`, `query`, `beginTransaction`, `commitTransaction`, `rollbackTransaction`, `close`), so the package has no dependency on the plugin | Takes the key from `StoreKey.reveal()` once, passes it to the plugin, and drops the reference. Reports `{enabled: true, cipher: 'sqlcipher', keyId, hardwareBacked: keyStore.isHardwareBacked()}`. A **fake plugin** in `tests/support/fake-capacitor-plugin.ts` implements the interface over the Node adapter and records the arguments, so the contract tests run in CI. Running it with the real plugin on a device is PoC-8 evidence and is not run here |
| In-memory (tests of the runner only) | `tests/support/memory-driver.ts` | a temporary file | Not exported |

Node binding decision (OQ-P02-1): `node:sqlite` is built into Node 22 and needs no native compilation in Docker or on the branch of a developer. Task 1.1 is a spike: open a file, enable WAL, open a second connection, run a statement with `RETURNING`, kill a child process mid-write. If the spike fails on the pinned Node, the Node adapter uses `better-sqlite3` behind the same `SqlConnection` (a synchronous library wrapped in resolved promises) and the decision is recorded in the report. Nothing else changes.
The browser entry `src/browser.ts` exports the Capacitor adapter, the runner, the repositories and `createSqliteStore`; it never imports `node-sqlite.driver.ts` or `fs-source.ts` (a lint fixture and a bundle test of the terminal enforce it).

### D3. Migrations

Files: `src/migrations/<area>/NNN-slug.sql` with the ranges of E4 (the checker `check-store-migrations.mjs` of E4 runs on them). `MigrationSource { list(): Promise<{ area: AreaName; number: number; name: string; sql: string }[]> }`. Two sources: `createFsMigrationSource(root)` (Node, tests, development) and `createBundledMigrationSource(bundle)` where `bundle` is the generated module `src/migrations/bundle.generated.ts` produced by `scripts/bundle-migrations.mjs` at build time and listed in `.gitignore` (so lanes that add migrations in their own folders never conflict on it; OQ-P02-2). The terminal build calls the script through the workspace `prebuild` of `store-sqlite`: E3 `terminal:build` runs `npm run prebuild --workspaces --if-present` before `ng build` (amendment A-22 c), so no orchestrator step is needed. The terminal wiring (P03 `replica-status.providers.ts`) imports the bundle.
`createMigrationRunner({ driver, source, sha256 }).migrate()`:
1. Creates `schema_migrations(area TEXT, number INTEGER, name TEXT, sha256 TEXT, applied_at TEXT, PRIMARY KEY(area, number))` if absent (this table is the runner's, not an area's).
2. Lists files, orders by (area registry order, number), skips applied ones, and for each pending file runs `BEGIN IMMEDIATE`, the file's statements, the `schema_migrations` insert, `COMMIT`. A failure rolls back that file and stops with `MIGRATION_FAILED` naming area and number (no SQL text).
3. For an applied file whose stored hash differs from the file's hash: `MIGRATION_CHECKSUM_MISMATCH` and the store does not open. A file missing from the source that was applied: `MIGRATION_MISSING`. A number that is lower than an applied number of the same area and not itself applied (a late file): `MIGRATION_OUT_OF_ORDER`.
4. Returns `{ applied: number; schema: Record<AreaName, number> }`, the highest applied number per area, which `LocalStore.schemaInfo()` reports.
Rules for the SQL files: no `DROP TABLE` of a table with data (a lint test greps for it), `CREATE TABLE IF NOT EXISTS` is not used (the runner owns idempotence), strict tables (`STRICT`) where the type set allows it.
The runner runs the folders of other lanes as well when they exist (identity, till, fiscal): it reads whatever the source lists.

### D4. Tables

All tables are `STRICT`. Timestamps are `TEXT` in the `IsoTimestamp` form. JSON bodies are `TEXT` holding the canonical JSON of the body.

| Migration | Table and key columns | Constraints and indexes |
|---|---|---|
| `replica/100-replica-record.sql` | `replica_record(entity_type, entity_id, row_version INTEGER, retired INTEGER, data TEXT, lookup_code TEXT)` | `PRIMARY KEY (entity_type, entity_id)`, `CHECK (row_version >= 1)`, `CHECK (retired IN (0,1))`, `WITHOUT ROWID` |
| `replica/101-replica-cursor.sql` | `replica_cursor(id INTEGER PRIMARY KEY CHECK (id = 1), cursor, schema_version, mode, applied_at, applied_seq INTEGER NOT NULL, snapshot_label INTEGER NULL, snapshot_next_page_token TEXT NULL)` | one row at most; `CHECK (applied_seq >= 0)`; `applied_seq` stores `ReplicaCursorState.appliedSeq` (A-3), `setCursorState` without it or with a negative or fractional value throws `INVALID_ARGUMENT`, and a fresh table has no row so `getCursorState()` is null |
| `replica/102-replica-barcode-index.sql` | partial index `replica_barcode_lookup ON replica_record(lookup_code) WHERE entity_type = 'BARCODE' AND retired = 0` | used by `findBarcodes`; `lookup_code` is set on write from `data.normalizedCode` for `BARCODE` rows and `NULL` otherwise |
| `sale/200-sale.sql` | `sale(sale_id PRIMARY KEY, terminal_id, sequence INTEGER, status, created_at, updated_at, completed_at NULL, body)` | `UNIQUE (terminal_id, sequence)`, `CHECK (status IN ('DRAFT','SUSPENDED','COMPLETED','CANCELLED'))` |
| `sale/201-sale-sequence.sql` | `sale_sequence(terminal_id PRIMARY KEY, last_sequence INTEGER)` | `CHECK (last_sequence >= 0)` |
| `sale/202-sale-indexes.sql` | index `sale_by_status ON sale(status, terminal_id, sequence)` | for `listByStatus` |
| `log/400-event-log.sql` | `event_log(seq INTEGER PRIMARY KEY AUTOINCREMENT, event_id UNIQUE, type, at, payload, chained INTEGER, hash NULL)` | `CHECK (chained IN (0,1))`, `CHECK ((chained = 1) = (hash IS NOT NULL))` |
| `log/401-event-log-append-only.sql` | triggers `event_log_no_update` and `event_log_no_delete` (`BEFORE UPDATE`, `BEFORE DELETE`) that `RAISE(ABORT, 'EVENT_LOG_APPEND_ONLY')` | append-only in the database, not only in the port |
| `queue/500-upload-entry.sql` | `upload_entry(entry_id PRIMARY KEY, kind, idempotency_key UNIQUE, body, state, ack_level INTEGER, attempts INTEGER, next_retry_at NULL, enqueued_at, acknowledged_at NULL, quarantine_reason NULL)` | `CHECK (state IN ('PENDING','IN_FLIGHT','QUARANTINED'))`, `CHECK (ack_level IN (0,1,2))`, `CHECK (attempts >= 0)` |
| `queue/501-upload-entry-indexes.sql` | `upload_by_state ON upload_entry(state, ack_level, enqueued_at, entry_id)` and `upload_by_retry ON upload_entry(next_retry_at) WHERE state = 'PENDING'` | `claimBatch`, `list`, `oldestPendingAt`; the last index column makes the A-7 order (`enqueued_at` ascending, ties by `entry_id` ascending) an index order |

### D5. Repository behaviour that SQL must reproduce

The reference is the in-memory store; the conformance suite is the judge. Points where SQL needs a decision:
- **Sequence allocation** (`createDraft`): inside the transaction, `INSERT INTO sale_sequence ... ON CONFLICT(terminal_id) DO UPDATE SET last_sequence = last_sequence + 1 RETURNING last_sequence`, then the `sale` insert with that value. A rollback undoes both (one transaction). `raiseSequenceFloor` is `UPDATE ... SET last_sequence = MAX(last_sequence, ?)` and returns the new value.
- **Error mapping**: `UNIQUE (terminal_id, sequence)` or primary key conflict maps to `SALE_EXISTS`; the trigger abort text of the event log maps to a `StoreError` with `INVALID_ARGUMENT` (never reached through the port, reachable only by raw SQL, so a test uses a raw connection); a `CHECK` failure on `ack_level` maps to `INVALID_ARGUMENT`; an attempt to lower the ack level is checked in code before the write and maps to `ACK_LEVEL_DECREASE`.
- **Event log hash**: `append` reads the last chained row's hash inside the transaction, computes `sha256Hex(prev + "\n" + canonicalJson({seq, eventId, type, at, payload}))`. `seq` is not known before the insert, so the adapter inserts a row with `hash NULL`... which the check constraint forbids for a chained row; therefore the adapter reads `MAX(seq)` from `sqlite_sequence` inside the same transaction (single writer, so `seq` is that value plus 1) and inserts the final row once. A test proves two interleaved appends cannot receive the same `seq` (writers are serialised).
- **Queue states**: `claimBatch` selects `PENDING` entries with `ack_level = 0` whose `next_retry_at` is null or not after `now`, ordered by `enqueued_at, entry_id`, marks them `IN_FLIGHT` and returns them, in one transaction. `list(state, {afterEnqueuedAt?, limit, ackLevel?})` uses the same `ORDER BY enqueued_at, entry_id` with `enqueued_at > afterEnqueuedAt` (exclusive) as the A-7 text of E4 requires. The conformance scenarios for that order belong to E4 and run in the `upload-queue` block; this change adds no scenario of its own for it and only has to pass them (one SQL test below pins the `ORDER BY` through the query plan). `markAcknowledged` follows the E4 level-1 text. `purgeAcknowledged` deletes only `ack_level = 2` rows older than the cut-off and never `QUARANTINED` rows.
- **Replica `putIfNewer`**: `INSERT ... ON CONFLICT(entity_type, entity_id) DO UPDATE ... WHERE excluded.row_version > replica_record.row_version`, with `changes` 0 meaning `STALE`. A tombstone is a row with `retired = 1` and its version; an older upsert has a lower version and so changes nothing.
- **Pagination**: `list` pages by `entity_id` order with `afterId` and `limit` (1 to 1,000, else `INVALID_ARGUMENT`).
Each aggregate file exports a factory `create<Aggregate>Sqlite(connectionProvider, deps)` replacing the `NOT_IMPLEMENTED` stub of E4; the connection provider hands the transaction's writer inside `transaction` and the reader outside.

### D6. `createSqliteStore`

`createSqliteStore({ driver, source, sha256, clock?, encryption?, policy? })` runs the runner, then builds `LocalStore` around the wiring file `src/adapter/repositories.ts` that E4 created (A-10; this change reads it, never edits it and never creates a second one): the factories that file wires give `repositories` (the four real ones of this lane; the other five are the E4 stubs until P04, P06, P09, P10 and P24 replace their own `*.sqlite.ts` file in place, so no lane edits the wiring). The `Repositories` type is the one of E4, so `fiscalJournal` already has `markInDoubt`, the state `IN_DOUBT` and `listUnanswered()` returning both open states (A-6); the SQLite implementation (a `state` value `IN_DOUBT` and the two extra columns in the fiscal migration range) is **P24's** in `fiscal-journal.sqlite.ts`, and until then the stub rejects `NOT_IMPLEMENTED` like every other method. The module also provides `transaction` (a FIFO async queue, `BEGIN IMMEDIATE`, `COMMIT` or `ROLLBACK`, rethrow of the same error object, `NESTED_TRANSACTION` when called inside work), `encryptionStatus()` from the driver, `schemaInfo()` from the runner, `wipe(options)` (below) and `close()` (waits for the running transaction, closes both connections, then every call rejects with `STORE_CLOSED`).
`openSqliteStore(options)` is the entry the terminal uses: it asks `encryption.keyFor('terminal')` when the driver `supportsKey()`, passes the key to the driver, builds the store, and calls `assertEncryptionPolicy(store.encryptionStatus(), policy)`; a failing policy closes the store before throwing `ENCRYPTION_REQUIRED`.
Build decision (section 8): the key must reach the driver at open time, so the entry takes a driver factory, not an open driver: `SqlDriverFactory { supportsKey: boolean; open(key: StoreKey | null): Promise<SqlDriver> }` (`createNodeSqliteAdapter({file})`, `createCapacitorSqliteAdapter({plugin, database, keyStore})`), and `openSqliteStore({ adapter, source, sha256, clock?, encryption?, policy })`. Order: key request (only when `adapter.supportsKey`; a missing `encryption` option is `INVALID_ARGUMENT`), `adapter.open(key)`, then the policy is checked on `driver.encryption()` BEFORE the runner, so a refused unencrypted store never gets a schema written; a refusal closes the driver and throws `ENCRYPTION_REQUIRED`; a failure of the runner closes the driver and rethrows. The key reaches `CapacitorSqlitePlugin.setEncryptionKey` once (the plugin keeps it for both connections); the adapter keeps no reference. The plugin interface is flat and minimal (`createConnection`, `open`, `execute`, `run`, `query`, `beginTransaction`, `commitTransaction`, `rollbackTransaction`, `close`, each addressed by `{database, readonly}`), and the adapter maps the statements `BEGIN`, `COMMIT` and `ROLLBACK` sent by the store and the runner to the three transaction calls.

**`wipe({ allowUnsynced })` (A-9).** It runs through the same FIFO queue as `transaction`, so it waits for a running transaction and no write interleaves. Inside one `BEGIN IMMEDIATE` transaction:
1. When `allowUnsynced` is false: `SELECT COUNT(*) FROM upload_entry WHERE ack_level < 2 OR state = 'QUARANTINED'`; a count above 0 rolls back and throws `UNSYNCED_DATA` (details: the two counts as numbers only) and nothing is deleted.
2. `PRAGMA defer_foreign_keys = ON`, then `DELETE FROM` every table listed in `sqlite_master` of type `table` except `schema_migrations`, `sqlite_sequence` and names starting with `sqlite_` (so the aggregate tables of the other lanes are included without this package naming them, and `schema_migrations` and the schema stay, which keeps `schemaInfo()` unchanged).
3. `event_log` has the append-only triggers of migration 401. Inside the same transaction the adapter reads the two trigger definitions from `sqlite_master`, drops them, deletes the rows, and re-creates them from the stored text (SQLite DDL is transactional, so a failure restores them with the rollback). A test asserts the triggers exist after the wipe and after a failed wipe.
4. `DELETE FROM sqlite_sequence WHERE name = 'event_log'`, so the log restarts at sequence 1, and `sale_sequence` is emptied by step 2.
After the commit the adapter runs `PRAGMA wal_checkpoint(TRUNCATE)` and, for a file database, `VACUUM`, so deleted rows do not stay readable in free pages (a tenant change must not leave the previous tenant's data in the file; this is a privacy rule, not a performance step). The key store aliases are not touched: the caller (P04) deletes them through `KeyStorePort.deleteKey` and `deleteSecret`. After `close`, `wipe` rejects with `STORE_CLOSED`. The test of atomicity creates a `BEFORE DELETE` trigger on one table through a raw connection that raises, runs `wipe({allowUnsynced: true})`, expects the error, and checks that every aggregate still holds its rows (the in-memory fault plan has no SQL equivalent).

### D7. Crash tests

A child script `tests/crash/child-writer.mjs` opens a file store through the Node driver and loops: create a draft, update it, complete it (sale, event log entry, queue entry in one transaction, as P01 will), and print `C <n>` to standard output after each commit returned. The parent (`tests/crash/kill.test.ts`) spawns it, waits a delay taken from a seeded sequence (seed 20261204, between 20 and 200 ms), sends `SIGKILL`, then reopens the file and checks:
1. `PRAGMA integrity_check` returns `ok`.
2. Let `c` be the number of `C` lines read before the kill. The number of completed sales is `c` or `c + 1` (one transaction may have committed without its line being printed) and never below `c` (a printed commit is durable, `synchronous=FULL`).
3. Every completed sale has exactly one queue entry whose key equals its key string and exactly one `sale.completed` event; there is no queue entry or event without a completed sale.
4. `sale_sequence.last_sequence` equals the maximum `sequence` of the `sale` table for the terminal, and no sequence is skipped by a rolled-back transaction.
5. `verifyChain()` returns `ok`.
6. A new draft after reopening gets `last_sequence + 1`.
Runs: **100** for the sale path. A second child `child-replica.mjs` applies pages of 500 records with the cursor in one transaction; **50** runs check that the cursor is either the previous one with the previous record count, or the new one with the previous count plus 500 (never a mix), and `integrity_check` is `ok`. A third child opens an empty file and runs the migration runner over all folders; **50** runs check that after reopening `schemaInfo()` equals the numbers of the files whose transactions committed and a second `migrate()` completes the rest with no checksum error. Total 200 kills, about 20 to 30 seconds. The delay range is a placeholder: the test also records for each run whether the kill landed inside a transaction (the child prints `B` before `BEGIN` and `E` after `COMMIT`), and the test fails if fewer than 20 of the 100 sale runs were killed between `B` and `E`, so the test is known to hit the window (the range is widened until it does).
The killed-process tests run in the Jest project `crash`, `--runInBand`, outside the default `test:unit` set but inside `verify` (so Docker is not needed, only a temporary directory).

### D8. Conformance run

`tests/conformance/sqlite.conformance.test.ts` calls `runStoreConformance('sqlite', factory)` where `factory` builds a store over a temporary file and returns `StoreUnderTest` with `hooks.reopen` (close and reopen the same file) and `hooks.corruptEventPayload(seq)` (a raw writer connection that drops the append-only trigger inside a transaction, updates the row, and re-creates the trigger). The suite has no block filter (OQ-P02-3), so the package script `test:conformance` runs Jest with `--testNamePattern` selecting the blocks `transactions`, `replica`, `sale`, `event-log`, `upload-queue` and `encryption-status`; the other five blocks pass only when their owners replace their stubs, and the integration gate (P23) runs the unfiltered suite. The block names are those of the E4 `CONFORMANCE_TEST_IDS` prefixes (`<block>.<kebab-title>`); a test asserts that the pattern matches at least the number of ids that start with those six prefixes, so a rename in E4 cannot silently turn the run into zero tests.
Mutation spot check by hand (task): change `>` to `>=` in `putIfNewer`, remove the `ack_level = 0` filter of `claimBatch`, drop the rollback; the conformance run must fail each time.

### D9. Indexes are used

For `findBarcodes`, `claimBatch`, `list(state)`, `listByStatus` and `getSequenceState` a test runs `EXPLAIN QUERY PLAN` and asserts the plan names the index of D4 (no full scan of `replica_record`, `upload_entry` or `sale`); for `claimBatch` and `list(state)` it also asserts the plan has no `USE TEMP B-TREE FOR ORDER BY`, so the A-7 order is served by `upload_by_state`. This is deterministic and replaces a timing test; scan-to-line timing is P07.

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| `node:sqlite` is experimental in some Node 22 minors | A warning or a behaviour change | Spike 1.1, fallback `better-sqlite3` behind the same port (D2) |
| One connection would show uncommitted rows | Violates E4 "reads see committed state" | Two connections, conformance block `transactions` (D1) |
| A migration changed after release | A store that opens with another schema | Stored SHA-256 and `MIGRATION_CHECKSUM_MISMATCH` (D3) |
| Kill test never lands inside a transaction | False confidence | The `B` and `E` markers and the 20-of-100 floor (D7) |
| Encrypted adapter untested on a device | Pilot surprise | Fake plugin contract tests in CI, PoC-8 evidence stays a gate |
| SQL string built from data | Injection or corruption | Bound parameters and the static test (D1) |
| Lanes edit the same wiring file | Merge conflict | None possible: E4 creates the file once and no lane edits it (A-10); each aggregate owner replaces only its own stub file |

## Resolved by S-1 amendments and still open

Resolved by S-1 amendment (register in `factory/jobs/027-phase2-pos-and-signing/s1-review.md`):

1. Resolved by S-1 amendment A-10: the wiring file `src/adapter/repositories.ts` is created by E4 with one import per aggregate stub (9 lines) and never edited again. P02 builds the adapter around it; the one-line edits of P04, P06, P09, P10 and P24 no longer exist.
2. Resolved by S-1 amendment A-22 (c): `terminal:build` runs `npm run prebuild --workspaces --if-present`, so the migration bundle of D3 is produced by the build without an orchestrator step.
3. Resolved by S-1 amendment A-9: `LocalStore.wipe` and `UNSYNCED_DATA`; the SQLite implementation is D6.
4. Resolved by S-1 amendment A-7: the list and claim order is E4 text and an E4 conformance scenario; D5 and D4 only implement it.
5. Resolved by S-1 amendment A-3: `ReplicaCursorState.appliedSeq` is a column (D4, migration 101).
6. Resolved by S-1 amendment A-6 (for this change): the shared `Repositories` type exposes `IN_DOUBT` and `markInDoubt`; the SQLite part is P24's (D6). A-5 and A-8 have no SQLite part.

Still open:

7. **`runStoreConformance` has no block filter** (E4 D7; not amended). Worked around with a test name pattern (D8). A `blocks` option in E4 would be cleaner.
8. **The export shape of `src/adapter/repositories.ts` is not named in E4** (9 import lines, "wires the stubs"). D6 reads whatever factories it exports; the E4 builder should export one named factory per aggregate (`create<Aggregate>Sqlite`) so P02 does not guess. A finding for E4, not changed here.

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P02-1 | Node SQLite binding | `node:sqlite`, `better-sqlite3` as fallback (D2) | One adapter file replaced |
| OQ-P02-2 | How SQL reaches the browser bundle | Generated bundle module, not committed, produced by `prebuild` that `terminal:build` runs (D3, A-22) | A committed bundle with a drift test |
| OQ-P02-3 | Conformance block filter | Test name pattern (D8) | E4 adds an option |
| OQ-P02-4 | Number of kill runs | 100, 50 and 50 (D7) | Constants |
| OQ-P02-5 | `synchronous=FULL` cost on Android | Kept (a printed commit must be durable) | A measured relaxation to `NORMAL` needs the PoC-8 report and an R-9 review |
