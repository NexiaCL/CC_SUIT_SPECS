# Step 10 Report - Unit Tests and Database Verification, CC_SUIT_TENANT_ADMIN

- Date: 2026-12-03
- Change: pos-serverless-v3-alignment (group T, tasks T0 to T10, T13)
- Agent: cc-tenant-admin-agent (factory job 019-serverless-v3-tenant-admin)
- Worktree: `.factory-worktrees/019-serverless-v3-tenant-admin/CC_SUIT_TENANT_ADMIN`, branch `factory/019-serverless-v3-tenant-admin` (from `main` at `759a9fe`, which contains the store registry, terminal registry, K9 and the fleet dashboard routes)

## Baseline before any change (T0.2 to T0.4)

- `npm ci`, then typecheck, lint, `check:secrets`, `check:changelog` and the drift check: green. Unit: **87 suites, 1118 tests**, 36 s (`--maxWorkers=2`).
  Database: **69 suites, 785 tests**, 276 s (`--runInBand`). `check-shared-drift.sh` skips the siblings (`../CC_SUIT_ADMIN`, `../CC_SUIT_MAESTRA` are not next to a worktree) and checks the own manifest only.
- Route table (`ALL_ROUTES`): **24 routes**: 6 store (5 under `/v1/stores` and `GET /k3/tenants/{tenantId}/stores`), 7 terminal (`POST /v1/stores/{storeId}/terminals`, `PATCH /v1/terminals/{terminalId}`, pin reissue, retire, 2 reads, `GET /k3/.../terminals`), `POST /device/v1/enrolments`, 2 K3 feed routes
  (`/k3/tenants/{tenantId}/events`, `/terminal-events`), 5 fleet routes (`GET` and `PUT /v1/fleet/settings`, `GET /v1/fleet/stores`, `.../{storeId}`, `.../history`) plus `GET /v1/fleet/propagation`, and 2 K9 routes (`/k9/v1/heartbeats`, `/k9/v1/heartbeats:batch`).
  The merged branch `factory/014-pos-tenant-admin-fleet-dashboard` is included.
- Handlers before: none (no `src/handlers/`). Operator commands: `relay-once`, `enrolment-cleanup`, `k1-consume`, `k3-replay`, `fleet-resolve`, `fleet-cleanup`, `dev-server`, `dev-token`.
  Existing pieces confirmed: `src/app/routes.ts`, `src/http/server.ts`, `src/k1/handle-k1-batch.ts`, `src/events/relay.ts`, `src/terminals/enrolment/cleanup.ts`, `cleanup-command.ts`, `src/app/compose.ts` (`createApiRuntime`).

## Commands Executed

- `export COMPOSE_PROJECT_NAME=job019-tadmin TADMIN_DB_PORT=55434 TADMIN_PGBOUNCER_PORT=56434` (ports checked free with `lsof` first), `npm run db:up`, `npm run db:migrate`
- `npx jest --selectProjects unit --testPathPattern "src/handlers|src/http" --maxWorkers=2`
- `npx jest --selectProjects db --runInBand --testPathPattern "src/handlers|store-routes|terminal-routes|device-route|runtime.db|server-raw-body"`
- Full verification, the parts of `npm run verify` run one by one so that the unit run could use `--maxWorkers=2` and the db run `--runInBand`:
  `node scripts/check-node-major.mjs`, `npm run typecheck`, `npm run lint`, `npm run check:secrets`, `npm run check:changelog`, `bash scripts/check-shared-drift.sh`,
  `npx jest --selectProjects unit --maxWorkers=2`, `npx jest --selectProjects db --runInBand`
- `npm run check:package`, `npx serverless package --stage local` (see `2026-12-03-T-serverless-package-local.md`)
- `openspec validate pos-serverless-v3-alignment --strict` (run in `CC_SUIT_SPECS`): `Change 'pos-serverless-v3-alignment' is valid`

## Unit Test Results

- Targeted unit (`src/handlers`, `src/http`): 14 suites, **190 passed, 0 failed, 0 skipped** (7 s).
- Targeted database (handlers, route tests, `runtime.db`, `server-raw-body`): 7 suites, **95 passed, 0 failed** (10 s). The route tests, `device-route` and `runtime.db` pass with no change to their expectations; the two tests that built the server
  directly (`runtime.db.test.ts`, `server-raw-body.db.test.ts`) only changed how they construct it (`createHttpServer(createApiHandler(...))`, T9.2).
- Full unit: **101 suites, 1297 passed, 0 failed, 0 skipped**, 39 s (`--maxWorkers=2`). Baseline was 87 suites and 1118 tests: +14 suites, +179 tests.
- Full database: **71 suites, 787 passed, 0 failed, 0 skipped**, 337 s (`--runInBand`). Baseline was 69 suites and 785 tests: +2 suites (`k1-consumer.db`, `enrolment-cleanup.db`), +2 tests.
- Typecheck, lint (0 problems), `check:secrets` (ok), `check:changelog` (ok), drift check (own manifest ok; no shared file was edited): all green.
- Flaky tests: none seen in the four full runs. Package content test ran against the real zip (18 tests, not skipped).
- New unit suites: `serverless-config` (49 tests), `http-api-adapter` (24), `api` (10), `once`, `runtime`, `k1-consumer`, `relay`, `enrolment-cleanup`, `print-http-api-events`, `package-content`, `check-handlers-built`, `http/body`, `http/cors`, `http/harness-parity` (20).

## Database State Verification

- Pre-test baseline (taken on the existing volume after the first full run, before this step's full run):

```
roles tadmin_app,tadmin_enrol,tadmin_migrator,tadmin_relay
databasechangelog 21
databasechangelog 21
databasechangeloglock 1
enrolment_attempt 93
fleet_liveness_transition 0
fleet_node_state 11
fleet_propagation_sample 0
fleet_setting 0
fleet_store_head 0
processed_event 127
rejected_event 6
source_lockout 1
store 110
store_audit 115
store_event 114
tenant_ref 122
terminal 110
terminal_audit 200
terminal_event 198
terminal_pin_lookup 23
```

- Post-test (after the full unit and database runs):

```
roles tadmin_app,tadmin_enrol,tadmin_migrator,tadmin_relay
databasechangelog 21
databasechangelog 21
databasechangeloglock 1
enrolment_attempt 0
fleet_liveness_transition 0
fleet_node_state 0
fleet_propagation_sample 0
fleet_setting 0
fleet_store_head 0
processed_event 0
rejected_event 0
source_lockout 0
store 0
store_audit 0
store_event 0
tenant_ref 0
terminal 0
terminal_audit 0
terminal_event 0
terminal_pin_lookup 0
```

- The database suite recreates and migrates the database (`tests/db/migrations.db.test.ts`), so after a run every table is empty; the baseline rows were left by the earlier run and are gone. The invariants hold: `databasechangelog` 21, `databasechangeloglock` 1,
  roles `tadmin_app, tadmin_enrol, tadmin_migrator, tadmin_relay`. No mutation of the schema or the roles.
- The manual step later wrote rows and ended with `npm run db:reset`; the counts after it equal the post-test state above (checked with a diff).
- State restored: Yes. Restoration actions: `npm run db:reset` after the curl step.
- A first `npx jest --selectProjects db` run in a shell without `COMPOSE_PROJECT_NAME` tried to start the default branch-named Compose project (`tadmin-factory-019-serverless-v3-tenant-admin`), which failed on the busy port 55434. Its partial containers, network and volume were removed with
  `docker compose -p tadmin-factory-019-serverless-v3-tenant-admin down -v`. No other job's containers were touched. Every later command exported the project name first.

## Spec and design corrections found by running (AGENTS.md section 7)

1. `specs/event-and-scheduled-handlers/spec.md` (two places): `functionResponseTypes: [ReportBatchItemFailures]` is not a Serverless v3 property. v3 names it `functionResponseType` (singular), warns on the plural and writes no `FunctionResponseTypes`. Text corrected.
2. `design.md` D1: the assumption that v3 resolves only the selected stage's `params` is false (OQ-SA8). Result recorded next to the assumption; the fallback (one params file per stage) is implemented here.
3. `provider.httpApi.cors.exposedHeaders` is not a v3 property: the v3 name is `exposedResponseHeaders` (design D5 and the spec do not name the property, so no text changed).
4. `params` is no longer inside `serverless.yml`: `params: ${file(./serverless/params.${sls:stage}.yml)}` and `serverless/params.{default,local,dev}.yml` hold them. Tasks T1.5 and T1.6 are satisfied by those files.
5. Nothing else in the spec text changed. `tasks.md`: only the Part T checkboxes were ticked.

## Assumptions taken (design defaults)

- OQ-SA1 to OQ-SA5, OQ-SA7, OQ-SA9: the defaults of `design.md` (no infrastructure, deferred audit awaited, `tsc` unbundled, one function, 15 s, 512 MB, relay every minute, cleanup daily, `k3:replay` stays a CLI, one Lambda per repo).
- The `OPTIONS` preflight is answered by the harness and by API Gateway, not by the Lambda (task T6.2). `invoke local` therefore shows 405 for the preflight sample (see the curl report).
- `k1Consumer` gets its own runtime (`createK1ConsumerRuntime`, tenant role only) so that it does not hold the relay credentials. `k3Relay` holds the relay role, `enrolmentCleanup` the enrolment role, `api` the tenant and enrolment roles; every function also holds the tenant role because `loadConfig` requires `DB_USER` and `DB_PASSWORD`.
- `params.local.dbPort` is `${env:TADMIN_DB_PORT, ''}` (an empty value follows `src/config/defaults.ts`) because `tests/scaffold/port-literals.test.ts` forbids the port number anywhere else. `.serverless` was added to that test's ignored directories (build output).
- `ADAPTERS` was added to the config schema and to `.env.example` (`ADAPTERS=local`); `npm run dev` defaults it to `local`.

## Outcome

- Step 10 status: PASS
- Blocking issues: none.
