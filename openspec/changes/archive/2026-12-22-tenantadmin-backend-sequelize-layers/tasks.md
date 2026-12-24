# Tasks — Layout, Sequelize, layers and stack for the TENANT_ADMIN backend

Requirements: `specs/tenantadmin-backend-structure/spec.md`; rationale: `design.md`. Repository `../CC_SUIT_TENANT_ADMIN`
(agent `cc-tenant-admin-agent`). TDD in strict order, one small step at a time, Node 22. Every group ends with
`npm run test:unit`, `npm run test:db` and `npm run test:isolation` green. Nothing is committed and no AWS resource is
created (owner restriction): validation is `serverless package --stage local` plus static tests.

## 0. Setup (MANDATORY - FIRST STEP)

- [x] 0.1 Work on `feature/tenant-provisioning-automation` of `CC_SUIT_TENANT_ADMIN` (open branch); do not create another — branch confirmed
- [x] 0.2 Record baseline: typecheck, lint, unit and database suites, row counts of every table, `serverless package --stage local` result; `reports/2026-12-12-step-0-baseline.md` — unit 1462 (+7 skipped), db 838, typecheck and lint exit 0, package ok
- [x] 0.3 Inspect `web/package-lock.json`, `web/cloudformation`, `web/codebuild` and record what they are and that they are kept — console release pipeline (S3, CloudFront, CodePipeline); they move with the folder and stay untracked

## 1. Layout

- [x] 1.1 Write a failing scaffold test for the target layout and the absence of old paths (`backend/tests/scaffold/repository-layout.test.ts`) — `backend/tests/scaffold/repository-layout.test.ts`, 21 red first
- [x] 1.2 `git mv web frontend`; fix `RutaWeb` default, `.prettierignore`, `.gitignore`, hooks, scripts, docs and sibling references; `check-web-isolation` becomes the frontend isolation check — `git mv web frontend` (the untracked `cloudformation/` and `codebuild/` moved with it; `RutaWeb` default is now `frontend`); `check-web-isolation` became `check-frontend-isolation` (script and 12 tests, root `.gitignore` and `backend/serverless.yml` as inputs); the Angular project id `web`, `dist/web/browser` and the bucket keys `web/<version>/` stay on purpose; the shared `frontend/scripts/check-core-drift.mjs` still looks for a sibling `web/` (a warning only) and is NOT edited, because its bytes are in the manifest the MAESTRA console must keep equal (open item, report section 9)
- [x] 1.3 `git mv` sources, tests, db, docker, contracts, events, scripts, serverless and configs into `backend/`; fix imports, tsconfigs, Jest, ESLint, hooks (they stay at the root and `cd backend`), CLAUDE.md — everything moved with `git mv` into `backend/`; hooks stay at the root and `cd backend`; `tsconfig.dev.json`/`dist-dev` for the dev scripts, `tsconfig.release.json`/`dist-release` for deploy; `check-secrets.sh` and `check-shared-drift.sh` (accepted-drift list, K9 kept) adopted from MAESTRA; `.env.example`, `.nvmrc`, `.prettier*` moved into `backend/`; K1 fixture drift test finds ADMIN's `backend/contracts/k1`; CLAUDE.md has a layout section
- [x] 1.4 Search for old-path references; suites green — unit 1495 passed with 5 skipped (customer template contract waits for `.serverless`), db 838 passed (same as baseline), typecheck ok; the lint boundary error on `deploy/database` is task 2.5; grep of old paths runs in 10.2

## 2. Layers and ServiceModel

- [x] 2.1 Failing tests for the layer layout and module resolution of `database` and `utils` (`tests/scaffold/layers.test.ts`) — `tests/scaffold/layers.test.ts`, 8 red first, 27 green with the utils tests
- [x] 2.2 Create both layers; `npm run build:layers`; move the HTTP types, CORS and body limit into `utils` — `layers/utils` (ApiError, request/response types, CORS policy, body limit moved from `src/http`; 59 importers rewritten) and `layers/database`; resolution by tsconfig `paths`, Jest `moduleNameMapper` and `file:` links in devDependencies; `npm run build:layers`
- [x] 2.3 Failing DB tests for `ServiceModel` (roles, `closeDb()`, pool settings), then implement — `tests/layers/role-connections.db.test.ts`: the three roles run as tadmin_app, tadmin_relay, tadmin_enrol (no superuser, no BYPASSRLS), `closeDb()` twice is harmless
- [x] 2.4 Failing tests for `withTenant`, `withRelay`, `withEnrol` on Sequelize, then implement; `src/db` re-exports — `tests/layers/transactions.db.test.ts` (tenant value dies with the transaction, rollback, invalid tenant id, rowCount of INSERT/UPDATE/DELETE); `withTenant`, `withTransaction`, `withRelay`, `withEnrol` on `sequelize.transaction`; the unit also carries `tenantId` so no code reads `current_setting`; `src/db` re-exports the layer and `createPool` became `createServiceModel`
- [x] 2.5 ESLint driver boundary and its test (`pg` and `sequelize` only in the layer, test-support and documented administrative connections) — ESLint driver rules from MAESTRA adapted (pg only in the layer, test-support and `deploy/database`; sequelize only in the layer and test-support); `tests/shared/lint-boundaries.test.ts`
- [x] 2.6 `layers/serverless.yml`, `package:layers`, config test; functions reference the layers — `layers/serverless.yml` (`cc-suit-tenant-admin-layers-${stage}-database|utils`), `package:layers`, `layers: ${param:layerArns}` on the four functions, `layerArns` empty in `params.local.yml` and `${cf:...}` in dev and qa; `src/handlers/layers-config.test.ts`

## 3. Models

- [x] 3.1 Failing model-versus-changelog test (`information_schema`) — `tests/layers/models-follow-changelog.db.test.ts` (19 tests: one per table plus the coverage check); mutating `store.name` to nullable makes it fail (checked), restored
- [x] 3.2 Models of the registry: `tenant_ref`, `store`, `store_audit`, `processed_event`, `rejected_event` — models generated from `information_schema` with a script, then reviewed: DB defaults copied as `defaultValue: literal` (Sequelize validates NOT NULL before the insert, found by the first full DB run), CHECK lists narrowed to unions
- [x] 3.3 Models of the outbox: `store_event`, `terminal_event` — `store_event`, `terminal_event` (event type and `schema_version: 1` narrowed)
- [x] 3.4 Models of terminals and enrolment: `terminal`, `terminal_audit`, `terminal_pin_lookup`, `enrolment_attempt`, `source_lockout`, `enrolment_cap_counter` — `terminal`, `terminal_audit`, `terminal_pin_lookup` (bytea as BLOB), `enrolment_attempt`, `source_lockout`, `enrolment_cap_counter`
- [x] 3.5 Models of the fleet: `fleet_setting`, `fleet_node_state`, `fleet_liveness_transition`, `fleet_store_head`, `fleet_propagation_sample` — five fleet models; 18 models in all, the probe tables of the test seed are not modelled

## 4. Stores move to models (one group per task)

- [x] 4.1 `src/db` (rejected events), `src/k1`, `src/audit`: tenants, inbox, rejections, audit on models — `src/db/rejected-event.ts`, `k1/apply-tenant-event`, `k1/bootstrap-tenant`, `audit/record-audit` on models; unit tests that scripted SQL became `record-audit.db.test.ts` and `record-terminal-audit.db.test.ts` plus unit tests that use `unusedUnit()` (it throws if the code touches the database)
- [x] 4.2 `src/stores`: create, change, close, read, tenant guard — create, change, close, read and tenant guard on models; the tenant state read stays ONE statement (`tenantStoreState`, named, so stores and last_event_seq share a snapshot)
- [x] 4.3 `src/events`: outbox store, append store and terminal events, feed, replay — outbox store (the UNION became two reads merged by tenant, sequence and stream), feed, replay, append events on models; `buildStoreEnvelope`/`buildTerminalEnvelope` split from the writes so the K3 contract tests need no database; `append-events.db.test.ts` replaces the two scripted unit tests
- [x] 4.4 `src/terminals`: terminals, PIN lookup, reissue, retire, audit, directory, expected terminals — terminals on models; `terminal_pin_lookup` insert uses `insertIfAbsent` without a conflict target (the role cannot read pin_hash); `tenantTerminalState` named statement
- [x] 4.5 `src/terminals/enrolment`: exchange and source limits on the enrolment role — exchange and source limits on the enrolment role; named statements `lockKeyForTransaction` (advisory lock) and `chargeCapCounter` (increment-and-return upsert); the timing-oracle and cap tests use `spyOnDb`, which now wraps `Query.run` (first version read no SQL and passed vacuously, found and fixed)
- [x] 4.6 `src/fleet`: settings, ingest, history, propagation, store head, cleanup, reads — settings, ingest (upserts through `upsert` with `fields`, `insertIfAbsent`), history, propagation, store head, cleanup, reads on models; flap counts are counted in code instead of GROUP BY
- [x] 4.7 Remove the old pool and helpers; no raw `query` left outside documented named statements; `grep` for SQL in `src` and `scripts` — old pool, `tenant-transaction`, `rows` helpers deleted; grep of `.query(`, `rowsOf`, `firstRowOf`, SQL keywords in `src` and `scripts` outside tests is empty; full DB run 80 suites, 878 tests before the last fix, 53 enrolment tests green after it

## 5. Connection lifecycle

- [x] 5.1 Failing tests: each handler sets `callbackWaitsForEmptyEventLoop = false`, closes every `ServiceModel` in `finally` (also on failure), refuses `ADAPTERS` other than `local` before opening a connection — `src/handlers/lifecycle.test.ts` (7 tests, red first): context flag, open per invocation, close on success and failure, deferred work before close, a failing close logged by type only
- [x] 5.2 Implement the per-invocation runtime in `api`, `relay`, `k1-consumer`, `enrolment-cleanup`; the dev server keeps one runtime — `createApi|Relay|K1Consumer|Cleanup Container` in `app/compose.ts` (static adapters per Lambda container, `open()` per invocation); handlers close in `finally` through `handlers/lifecycle.ts`; `compose*Container` refuse `ADAPTERS` other than local before anything is built; the dev server and the commands keep one runtime (`create*Runtime`); the obsolete memoisation tests were rewritten to "opens per invocation"

## 6. Review and Update Existing Unit Tests (MANDATORY)

- [x] 6.1 Review tests touched by groups 1 to 5 for names, fakes and fixtures that still speak of `pg` or pools — pool variables, helpers and doc comments renamed (`createRoleDb`, `spyOnDb`, `failingCopyOf`, `warmConnections`, `raw-pool.ts` kept only for the canary that needs a session-level setting); the PoC-2 result field names are unchanged

## 7. Declarative stack on ADMIN's instance

- [x] 7.1 Failing static tests (`stack-config.test.ts`): no RDS/VPC/subnet-group resource, `vpc` from the ADMIN names, IAM read scope, own names under `/ccsuite/<stage>/tenant-admin/`, no secret literal, names agree with ADMIN's template — `src/handlers/stack-config.test.ts` (red first, 10 failing): no RDS, VPC, subnet or security-group resource, `vpc` on every function from `dbSecurityGroupIds`/`dbSubnetIds`, ADMIN names, passwords under `/ccsuite/${stage}/tenant-admin/`, IAM scope, and a test that every `/ccsuite/<stage>/admin/*` name read exists in ADMIN's `template-qa.yml` (passes with `CONTRACTS_REQUIRED=1`)
- [x] 7.2 Per-stage params (`params.default|local|dev|qa.yml`) and `serverless.yml` (`vpc`, `layers`, IAM, allow-list package without `pg`) — `serverless.yml` (vpc, layers, IAM read of `admin/db-*` and `tenant-admin/*`, `DB_POOL_MAX: '2'`), `params.dev|qa.yml` rewritten (the old prefix `/cc-suit/tenant-admin/dev/` is gone), `params.local.yml` placeholders, `params.default.yml` database name `cc_suit_tenant_admin`; `serverless package --stage local` ok: 4 functions with VpcConfig, no RDS or VPC resource
- [x] 7.3 Package-content test: layer dependencies out of function zips; handlers load from the extracted zip with the layers on `NODE_PATH` — `package-content.test.ts`: zip holds zod and no sequelize, pg, pg-hstore, database, utils; the four handlers load from the extracted zip with the layers on NODE_PATH (26 tests)
- [x] 7.4 Database bootstrap `backend/deploy/database` for `cc_suit_tenant_admin` and its roles on ADMIN's instance (plan and idempotent runner behind ports; AWS wiring documented, not run) — bootstrap plan, runner and CLI (9 tests written first); run twice against a throwaway PostgreSQL 16 (`BOOTSTRAP_LOCAL_*`): 4 roles, none superuser or BYPASSRLS, database owned by `tadmin_migrator`, secrets created once (first run 4, second run 0); the AWS wiring (AWS CLI, Secrets Manager, TLS) was not run (OQ-T3)

## 8. Customer automation

- [x] 8.1 Move `src/release`, `scripts/publish-release.ts`, `scripts/publish-web-release.ts`, `scripts/aws-cli-store.ts` to `backend/deploy/release`; fix `tsconfig.release.json`, Jest, lint and scripts — moved `src/release/*`, `scripts/publish-release.ts`, `scripts/publish-web-release.ts`, `scripts/aws-cli-store.ts` to `deploy/release/`; `tsconfig.release.json`, Jest (`deploy/**` in the unit project), lint and scripts updated; the console site now comes from `../frontend/dist/web/browser`
- [x] 8.2 `backend/deploy/README.md`: inputs, dependencies, behaviour; run `--dry-run` from the new location — `deploy/README.md`; `npm run release:publish -- --bucket example-bucket --version 0.0.0-dryrun --dry-run` ran from `backend/` (build, package, template, object list, no AWS call). Note: the changelog publication still includes the `test-seed` folder, as before this change

## 9. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 9.1 `npm run verify` (drift check as accepted); row counts before and after equal; report `reports/2026-12-12-step-9-unit-test-and-db-verification.md` — `npm run verify` exit 0 (unit 1523 passed and 5 skipped, db 878); row counts identical to step 0; report `reports/2026-12-12-step-9-unit-test-and-db-verification.md`; the drift check passes with the accepted deviations (eslint config, check-secrets, hooks)

## 10. Static validation (MANDATORY)

- [x] 10.1 `serverless package --stage local` with Docker stopped; template and SSM references checked; other stages fail on credentials and are reported as such; Docker local tests still work; frontend `verify` — `serverless package --stage local` with the Docker containers stopped: packaged; stage qa stops at the first lookup with "The security token included in the request is invalid" (expected, no credentials, NOT validated); containers restarted and the suites ran; `layers/` `serverless package --stage local` writes both zips (own src excluded) but exits 1 with the same credentials error as MAESTRA's layers stack, so the layers template is NOT validated; frontend verify exit 0
- [x] 10.2 Local run (dev server in Docker DB) and the customer automation from `backend/deploy/release`; search for old paths and broken symlinks — Playwright 27 of 27 against the real dev harness (Docker PostgreSQL, Sequelize backend); bootstrap twice on a throwaway PostgreSQL; `release:publish --dry-run` from `backend/`; stale-path grep clean apart from the Angular project id, the bucket keys `web/<version>/`, the shared `check-core-drift.mjs` and the layout test itself; no symlink broken
- [x] 10.3 Update documentation: `docs/backend-standards_v2.md` (TENANT_ADMIN in the exception), agent file, architecture doc, repository CLAUDE.md, README and `docs/` — `docs/backend-standards_v2.md` (TENANT_ADMIN in the exception), `02-technical-architecture.md` and `aws-deployment-and-liquibase.md` paths in SPECS; repository CLAUDE.md, README, `docs/dev-environment.md`, `docs/onboarding-new-unit.md`, `frontend/README.md`. The agent file already had uncommitted edits of the owner and was left alone
- [x] 10.4 Final report (structure, changes, standard compliance, Sequelize, layers, AWS, automation, validations, pending) in `reports/2026-12-12-final-report-phase-1.md` — reports/2026-12-12-final-report-phase-1.md
