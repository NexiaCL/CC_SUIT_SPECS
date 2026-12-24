# Capability: sqlite-driver-and-migrations

`packages/store-sqlite/src/{driver,runner}`. The driver port, its three adapters and the migration runner. Design D1 to D3.

## ADDED Requirements

### Requirement: A driver with a writer and a reader connection
`SqlDriver` SHALL expose `writer`, `reader`, `encryption()`, `supportsKey()` and `close()`. The Node adapter SHALL open both connections on the same file with `journal_mode=WAL`, `synchronous=FULL` on the writer, `foreign_keys=ON` and `busy_timeout=5000`, and SHALL report encryption disabled. Every statement SHALL use bound parameters.

#### Scenario: Pragmas
- **WHEN** a test opens the Node adapter on a temporary file and reads the pragmas of both connections
- **THEN** `journal_mode` SHALL be `wal` on both, `synchronous` SHALL be 2 (FULL) on the writer and `foreign_keys` SHALL be 1 on both

#### Scenario: Reader sees only committed rows
- **WHEN** the writer runs `BEGIN IMMEDIATE`, inserts a row and, before `COMMIT`, the reader selects it
- **THEN** the reader SHALL not see the row, and after `COMMIT` it SHALL

#### Scenario: Bound parameters only
- **WHEN** a static test scans `packages/store-sqlite/src` for calls of `run`, `all`, `get` whose first argument is a template literal containing `${`
- **THEN** it SHALL find none, except an allow-list of constant table names

#### Scenario: No Node in the browser entry
- **WHEN** the import graph of `src/browser.ts` is computed
- **THEN** it SHALL contain no `node:*` module, no `node-sqlite.driver.ts` and no `fs-source.ts`

### Requirement: Capacitor adapter against a minimal plugin interface
`createCapacitorSqliteDriver(plugin, options)` SHALL implement `SqlDriver` over the interface `CapacitorSqlitePlugin` defined in this package, SHALL pass the key from `StoreKey.reveal()` to the plugin once and keep no reference to it, and SHALL report `{enabled: true, cipher: 'sqlcipher', keyId, hardwareBacked}`.

#### Scenario: Contract test with the fake plugin
- **WHEN** the same driver contract tests run against the Capacitor adapter over `fake-capacitor-plugin.ts`
- **THEN** every test of the Node adapter's contract SHALL pass, and the fake SHALL have recorded exactly one call that carried the key

#### Scenario: Key is not kept
- **WHEN** the adapter object is serialised with `JSON.stringify` and inspected with its own enumerable and symbol properties
- **THEN** no value SHALL equal the key bytes, their hex text or their base64 text

#### Scenario: Device run is not claimed
- **WHEN** the test report is read
- **THEN** it SHALL state that the run with the real plugin on a device belongs to the PoC-8 evidence and was not executed

### Requirement: Migration runner
`createMigrationRunner({driver, source, sha256}).migrate()` SHALL create `schema_migrations`, apply pending files in the order of the area registry and file number, each file and its `schema_migrations` row in one transaction, and return `{applied, schema}` with the highest applied number per area. It SHALL refuse a changed applied file with `MIGRATION_CHECKSUM_MISMATCH`, a missing applied file with `MIGRATION_MISSING`, and a late lower number with `MIGRATION_OUT_OF_ORDER`, and a failing file SHALL leave no partial change and SHALL name the area and number in `MIGRATION_FAILED` without the SQL text.

#### Scenario: Fresh store
- **WHEN** `migrate()` runs on an empty file with the 10 files of this change (replica 100 to 102, sale 200 to 202, log 400 and 401, queue 500 and 501)
- **THEN** `applied` SHALL be 10 and `schema` SHALL be replica 102, sale 202, till 0, log 401, queue 501, identity 0, fiscal 0 (the numbers of the files of this change alone; the base registry also holds the till and identity files of other lanes and reports till 320, identity 651 over 16 files, which `tests/store/sqlite-store.test.ts` pins; `tests/runner/migration-runner.test.ts` proves the same property on synthetic files)

#### Scenario: Second run
- **WHEN** `migrate()` runs again
- **THEN** `applied` SHALL be 0 and no table SHALL change

#### Scenario: Changed file
- **WHEN** an applied file's text is changed by one character
- **THEN** `migrate()` SHALL throw `MIGRATION_CHECKSUM_MISMATCH` naming area and number, and the store SHALL not open

#### Scenario: Failing file
- **WHEN** a test file `sale/299-bad.sql` contains a valid statement followed by an invalid one
- **THEN** `migrate()` SHALL throw `MIGRATION_FAILED` for `sale` 299, the valid statement's effect SHALL be absent, and the error text SHALL not contain the SQL

#### Scenario: Late file
- **WHEN** number 150 is added to `replica` after 102 was applied
- **THEN** `migrate()` SHALL throw `MIGRATION_OUT_OF_ORDER`

#### Scenario: Other lanes' folders are read
- **WHEN** a temporary `identity/600-test.sql` is added to the source
- **THEN** it SHALL be applied and `schema.identity` SHALL be 600

### Requirement: Migration files follow the rules
Every migration file SHALL be named `NNN-lower-kebab.sql` inside its area range, SHALL not contain `DROP TABLE` and SHALL not use `CREATE TABLE IF NOT EXISTS`. Tables SHALL be `STRICT` where the types allow it.

#### Scenario: Lint
- **WHEN** the lint test scans the 10 files of this change
- **THEN** it SHALL find no `DROP TABLE`, no `IF NOT EXISTS` on a table and every table SHALL be declared `STRICT`

#### Scenario: Range checker
- **WHEN** `npm run check:store-migrations` of the package runs
- **THEN** it SHALL exit 0

### Requirement: Bundled source for the browser
`createBundledMigrationSource(migrations)` SHALL take the migration modules (TypeScript files `NNN-name.ts` that export `{ id, sql }`, E4 D5 amendment), SHALL map each id to its area by the E4 ranges, SHALL refuse an id outside every range and SHALL give the same list as the file-system source for the same content. The compiler bundles the modules, so there is no generated bundle file, no `scripts/bundle-migrations.mjs` and no `prebuild` script in this workspace (amended at the ceremony, 2026-12-22; see task 2.4).

#### Scenario: Same list
- **WHEN** both sources are given the same content
- **THEN** the two lists SHALL be deep-equal (area, number, name, sql)

#### Scenario: Id outside every range
- **WHEN** a module with an id that no area range contains is given to the bundled source
- **THEN** it SHALL throw and list nothing
