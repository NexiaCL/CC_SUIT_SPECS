# Capability: reporting-service-and-views

Views in the sync database, the read-only session, packaging and the local server. Design D2, D6 to D8.

## ADDED Requirements

### Requirement: Views with caller's row-level security
`services/sync/db/changelog/reporting/` SHALL create `v_sale_fact` (with the column `doc_kind`, the body root `kind` `SALE` or `RETURN`), `v_sale_tender_fact` and `v_sync_lag_day` in files 0400 to 0499 with `security_invoker = true`, rollbacks, guarded casts and the paths of `contracts/k5/sale-body-expectation.json`, and `GRANT SELECT` to `pos_sync_app` only. No table is created.

#### Scenario: Cross-tenant read
- **WHEN** the harness inserts sales for `TEN_A` and a `TEN_B` transaction selects from the three views
- **THEN** each SHALL return 0 rows

#### Scenario: Guarded casts never fail the query
- **WHEN** the table holds 7 items with bodies (all with `kind` `SALE` unless stated): valid, `total` `abc`, `total` `1e3`, `completedAt` `yesterday`, `tenders` an object, a body that is the JSON string `"x"` (stored as an object by the receiver, so the test inserts it directly through the migrator), and a valid body with no `kind`
- **THEN** `SELECT * FROM v_sale_fact` SHALL return 7 rows with `mappable` true for 2 (the valid body and the body whose `tenders` is an object, because `mappable` depends on `doc_kind`, `total`, `completedAt` and `currency` only) and false for 5, and SHALL not raise

#### Scenario: Paths equal the expectation file
- **WHEN** a test extracts the body paths from the SQL of the views and compares them with `sale-body-expectation.json`
- **THEN** the set of SQL paths SHALL equal the 7 paths the views read (`kind`, `completedAt`, `currency`, `total`, `tenders`, `tenders[].method`, `tenders[].amount`) and each SHALL be a `sale` entry of the expectation file with the same type (the file also lists `lines` and `reference` paths that no view reads)

#### Scenario: Changelog hygiene
- **WHEN** `npm run check:service-changelogs` runs and migrations run twice
- **THEN** the check SHALL pass with the files inside 0400 to 0499 and the second migrate SHALL apply 0 changesets

#### Scenario: Views grant nothing else
- **WHEN** the test reads the grants of the three views
- **THEN** only `SELECT` for `pos_sync_app` SHALL exist

### Requirement: Read-only session
The reporting pool SHALL set `default_transaction_read_only=on` at connect and every request SHALL run in `withTenant`. Any write through that pool SHALL fail.

#### Scenario: Writes fail
- **WHEN** the test runs `INSERT INTO sync_item`, `UPDATE sync_terminal`, `DELETE FROM sync_alert` and `CREATE TABLE x(a int)` through the reporting pool
- **THEN** each SHALL fail with a read-only transaction error

#### Scenario: Reads work
- **WHEN** a report runs
- **THEN** it SHALL succeed in the same pool

### Requirement: Routes and packaging
`services/reporting/serverless.yml` SHALL declare `frameworkVersion: '3'`, `nodejs22.x`, one `api` function with exactly the 6 `httpApi` `GET` events of design D1, CORS with the stage origins and no wildcard outside `local`, per-stage params files, `package.patterns` allowing only `dist/src/**`, and `serverless package` SHALL succeed without credentials. Every response SHALL carry `Cache-Control: private, no-store`.

#### Scenario: Event list
- **WHEN** the printed configuration is read
- **THEN** it SHALL hold exactly the 6 routes, all `GET`

#### Scenario: Headers
- **WHEN** any report answers 200 or an error
- **THEN** `Cache-Control` SHALL be `private, no-store`

#### Scenario: Package content
- **WHEN** the zip listing is read
- **THEN** it SHALL hold no `.ts` source, no test, no `.env` and nothing outside `dist/src/**` and `node_modules`

#### Scenario: Wildcard refused
- **WHEN** `corsOrigins` is `*` at stage `dev`
- **THEN** the config check SHALL fail

### Requirement: Local server
`src/local/server.ts` SHALL serve the handlers on `127.0.0.1:${REPORTING_PORT:-3302}` with `ADAPTERS=local`, refuse to start when the port is taken (message names `REPORTING_PORT`) and refuse other `ADAPTERS` values.

#### Scenario: Port conflict
- **WHEN** port 3302 is bound
- **THEN** the server SHALL exit naming `REPORTING_PORT`

#### Scenario: Loopback only
- **WHEN** the server runs
- **THEN** `lsof -i :3302` SHALL show a listener on `127.0.0.1` only

### Requirement: Logs
A request log line SHALL hold route, status, tenant id, duration and row count and SHALL NOT hold the token, a query value other than the route name, an amount or a body.

#### Scenario: Scan
- **WHEN** the fiscal and sales scenarios run with a log capture
- **THEN** the log SHALL not contain the bearer token, any sale total or the probe text

### Requirement: Timing placeholder
Route 1 over 31 days and 4 stores on the synthetic load of 372,000 sale rows (24 terminals x 500 sales x 31 days) SHALL answer in at most 120,000 ms on the reference development machine. The number is a labelled placeholder raised on 2026-12-23 (finding F-7). The time limit is checked only by the opt-in performance run (`npm run perf` in `services/reporting`); the normal database run records the time and the query plan but does not fail on the clock, because the elapsed time depends on the host load (decided 2026-12-23, finding F-8).

#### Scenario: Synthetic load
- **WHEN** the load is inserted by a generator through the migrator (not the receiver) and the report runs for the 31 days
- **THEN** the totals SHALL equal the generator's totals, per day and store and in all, in every run, and the elapsed time and the plan SHALL be recorded

#### Scenario: Performance run
- **WHEN** the same load test runs through `npm run perf`
- **THEN** the elapsed time SHALL be at most 120,000 ms, and the run SHALL be done on a quiet machine
