# Tasks — Layout, Sequelize, layers and stack for the MAESTRA backend

Requirements: `specs/maestra-backend-structure/spec.md`; rationale: `design.md`. Repository `../CC_SUIT_MAESTRA`
(agent `cc-maestra-agent`). TDD in strict order, one small step at a time, Node 22. Every group ends with
`npm run test:unit`, `npm run test:db` and `npm run test:isolation` green.

## 0. Setup (MANDATORY - FIRST STEP)

- [x] 0.1 Work on `feature/tenant-provisioning-automation` of `CC_SUIT_MAESTRA` (open branch); do not create another — branch confirmed, tree clean
- [x] 0.2 Record baseline: unit and database suites green, row counts of every table, `serverless package --stage local` result — unit 1529, db 782, package ok, 37 tables counted; `reports/2026-12-12-step-0-baseline.md`

## 1. Layout

- [x] 1.1 Write a failing scaffold test for the target layout and the absence of old paths — `backend/tests/scaffold/repository-layout.test.ts`, 20 red first
- [x] 1.2 `git mv web frontend`; update `check-web-isolation`, `.prettierignore`, hooks, scripts and docs — `git mv web frontend`; the Angular project id `web` and `dist/web/browser` stay (renaming them would change the release bucket layout shared with the other units); `check-web-isolation` removed, the folder split replaces it; `check-core-drift` finds a sibling console in `frontend/` or `web/`
- [x] 1.3 `git mv` sources, tests, db, docker, scripts, serverless and configs into `backend/`; fix imports, tsconfigs, Jest, ESLint, hooks, CLAUDE.md — hooks stay at the root and `cd backend`; `domain-lib` symlink now `../../backend/packages/domain`; e2e support points at `backend/`; `check-secrets.sh`, `check-shared-drift.sh` and `shared-drift-accepted.txt` adopted from ADMIN; `compose-project-name.mjs` resolves git paths against the cwd (2 new tests); sibling contract paths fixed; `CLAUDE.md` has a layout section
- [x] 1.4 Search for old-path references; suites green — unit 1546 passed with none skipped, lint and secrets and changelog and vectors ok, db:up/db:migrate and 13 sampled DB tests ok from `backend/`; only the bucket keys `web/<version>/` and the Angular project id remain on purpose; full DB suite and the Angular build run in task 8.1/9.1

## 2. Layers and ServiceModel

- [x] 2.1 Failing tests for the layer layout and module resolution of `database` and `utils` — `tests/scaffold/layers.test.ts`, 8 red first
- [x] 2.2 Create both layers; `npm run build:layers`; move HTTP helpers into `utils` — `layers/utils` holds `ApiError`, request/response types, CORS policy and the body limit moved from `src/http`; `layers/database` holds the Sequelize stack; resolution by `tsconfig` `paths`, Jest `moduleNameMapper` and `file:` links; 38 importers rewritten
- [x] 2.3 Failing DB tests for `ServiceModel` (roles, `closeDb()`, pool settings), then implement — `ServiceModel` (one Sequelize instance per role, `closeDb()`, pool settings); `tests/layers/role-connections.db.test.ts`
- [x] 2.4 Failing tests for `withTenant`/`withPlatform` on Sequelize, then implement; `src/db` re-exports — `withTenant`/`withTransaction` on `sequelize.transaction`; `tests/layers/transactions.db.test.ts` (6 tests incl. rowCount of INSERT/UPDATE/DELETE: Sequelize returns a bare number for INSERT); `src/db` re-exports the layer; `createPool` became `createServiceModel`, `TenantPool` is `ServiceModel`, `TenantQueryable` is `TransactionUnit`
- [x] 2.5 ESLint driver boundary and its test — ADMIN's `eslint.config.mjs` driver rules and `tests/shared/lint-boundaries.test.ts` (10 tests); `pg` only in the layer and in test-support, `sequelize` only in the layer; `pg` moved to devDependencies
- [x] 2.6 `layers/serverless.yml`, `package:layers`, config test; functions reference the layers — `layers/serverless.yml` (`cc-suit-maestra-layers-${stage}-database|utils`), `layers: ${param:layerArns}` on the four functions, `layerArns` in `params.local.yml` (empty) and `params.dev.yml` (`${cf:...}`), `src/handlers/layers-config.test.ts`

## 3. Models

- [x] 3.1 Failing model-versus-changelog test (`information_schema`) — `tests/layers/models-follow-changelog.db.test.ts`: 36 tests, one per table plus a coverage check; a mutation of one attribute makes it fail
- [x] 3.2 Models for tenant ref, store ref, platform reference, country profile, units — `tenant_ref`, `store_ref`, `tenant_change_counter`, `processed_event`, `rejected_event`, `country_profile`, `country_profile_load`, `unit_of_measure_template`, `tax_category`, `tax_rate`: generated from `information_schema` (35 models, the probe tables of the test seed are not modelled)
- [x] 3.3 Models for catalogue (category, attribute, product, variant, presentation, tax) — catalogue models (unit, category, attribute, product, variant, presentation, tax assignment)
- [x] 3.4 Models for price (segment, list, assignment, entry, override) — price models
- [x] 3.5 Models for barcode, cost, audit, feed (change feed, sync state) — barcode, cost, audit and feed models

## 4. Stores move to models (one group per task)

- [x] 4.1 `src/tenants`, `src/stores`, `src/profiles`, `src/units` — tenants, stores, inbox, rejections and unit seeding on models; `insertIfAbsent` helper in the layer (the answer "inserted or already there" is needed and Sequelize cannot give it); 71 DB tests green
- [x] 4.2 `src/catalogue` — categories, attribute definitions, products, variants, presentations, tax assignments on models; two recursive CTEs (category chain and subtree height) stay as named statements in `queries/catalogue.queries.ts`; JOINs became model reads combined in code; 91 DB tests
- [x] 4.3 `src/pricing` — price lists, segments, assignments, entries, overrides, quote and snapshot reader on models; the only named statement is `databaseClock` (`SELECT now()`); 122 pricing DB tests
- [x] 4.4 `src/barcodes`, `src/cost` — barcodes and cost on models, upserts through model `upsert`; `queries/cost.queries.ts` keeps `databaseWallClock` (`clock_timestamp()`) and `costEventPage` (microsecond keyset the `Date` type cannot carry); `listFilter` and `Tx.rows` deleted; 191 DB tests
- [x] 4.5 `src/audit`, `src/feed`, `src/terminal`, `src/observer` — audit, feed (snapshot, delta, head, commit time), heartbeat, retention, profiles on models and named statements in `queries/audit.queries.ts` and `queries/feed.queries.ts`; no SQL in `src`
- [x] 4.6 Remove the old pool and helpers; no raw `query` left outside documented administrative connections — `src/db/query.ts` deleted; `grep` of SQL keywords in `src` and `scripts` outside tests is empty; `TransactionUnit.query` stays inside the layer as the escape hatch of the named statements; full DB run 69 suites, 824 tests

## 5. Review and Update Existing Unit Tests (MANDATORY)

- [x] 5.1 Review tests touched by groups 1 to 4 for names, fakes and fixtures that still speak of `pg` or pools — `pool` variables and helpers renamed (`db`, `createAppDb`, `TestDb`, `retention-db.ts`, `raw-db.ts`); the JSON field `pool` of the PoC-2 report stays because it is a committed result format

## 6. Declarative stack on ADMIN's instance

- [x] 6.1 Failing static tests: no RDS/VPC/subnet-group resource, `VpcConfig` from `/ccsuite/<env>/admin/` parameters, IAM read scope, no secret literal — `src/handlers/stack-config.test.ts`, 8 red first: no RDS or VPC resource, `VpcConfig` on every function, ADMIN SSM names, passwords under `/ccsuite/<stage>/maestra/`, IAM scope
- [x] 6.2 Implement per-stage params (`${ssm:/ccsuite/<env>/admin/db-host|db-port|provisioning-subnet-ids|provisioning-security-group-ids}`) and MAESTRA's own SSM parameters under `/ccsuite/<env>/maestra/` — `vpc` on the four functions, IAM read of `/ccsuite/${stage}/admin/db-*` and `/ccsuite/${stage}/maestra/*` with `#{AWS::Region}`/`#{AWS::AccountId}` (a `${aws:}` lookup would need credentials at stage local), `params.dev.yml` and `params.qa.yml` rewritten, `params.local.yml` placeholders; `serverless package --stage local` yields no RDS, VPC or security group
- [x] 6.3 Database bootstrap for `cc_suit_maestra` and its roles on ADMIN's instance (OQ-M2, OQ-M3 answered first; if not, record the blocker) — `deploy/database/bootstrap-database.ts` (plan and idempotent runner behind ports, 9 tests) and `bootstrap-database-cli.ts`; run twice against a throwaway PostgreSQL 16: five roles without superuser or BYPASSRLS, database owned by the migrator, secrets created once. The AWS wiring (AWS CLI, Secrets Manager, RDS TLS) was not run: it needs the ADMIN stack and a build in its VPC
- [x] 6.4 Package-content test: layer dependencies out of function zips — `package-content.test.ts`: the zip holds zod and ajv only; `sequelize`, `pg`, `database`, `utils` are absent; the handlers load from the extracted zip with the layers on `NODE_PATH` (28 tests); `.DS_Store` excluded
- [x] 6.5 Failing static test first, then declare in `serverless.yml` the FIFO event queue, its dead-letter queue, the queue policy and the raw-delivery SNS subscription to ADMIN's K1 events topic (D11); `eventConsumer` reads `Fn::GetAtt` of the queue; drop `eventQueueArn` from the params files and add `k1EventsTopicArn` read from `/ccsuite/<env>/admin/k1-events-topic-arn`; `serverless package --stage local` still needs no AWS — `stack-config.test.ts` (7 red first), queue, DLQ, policy and raw-delivery subscription in `serverless.yml`, `k1EventsTopicArn` in params, customer template drops `EventQueue*`/`EventDeadLetterQueue` with the consumer; verify exit 1 only for the two hook tests that `.githooks/DISABLED` skips

## 7. Customer automation

- [x] 7.1 Move `src/release` and `publish-release.ts` to `backend/deploy/`; fix `tsconfig.release.json` and scripts — `src/release/*` and `scripts/publish-release.ts`, `aws-cli-store.ts` moved to `deploy/release/`; `tsconfig.release.json`, Jest, lint and `release:publish` updated
- [x] 7.2 `backend/deploy/README.md`: inputs, dependencies, behaviour; run `--dry-run` from the new location — `deploy/README.md` (inputs, dependencies, behaviour); `release:publish -- --dry-run` ran from `dist-release/deploy/release/` and listed the objects without AWS
- [x] 7.3 The unit suite runs where the release pipeline runs (CodeBuild: source archive without `.git`, no sibling repositories, no `.serverless/`): `repository-layout` finds the root from its own path, the hooks fixture leaves out `.githooks/DISABLED`, and the template contract suite reads the package in `beforeAll` so that, skipped, it reads nothing — `npm run test:unit` on a copy without `.git` passes (124 suites, 2 skipped for missing inputs), and `npm run verify` no longer depends on the hooks switch-off decision of 2026-12-12.

## 8. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 8.1 `npm run verify`; row counts before and after equal; report in `reports/` — `npm run verify` exit 0 (unit 1593, db 824); row counts of the 37 tables identical; report `reports/2026-12-12-step-8-unit-test-and-db-verification.md`

## 9. Static validation (MANDATORY)

- [x] 9.1 `serverless package` with Docker stopped; template and SSM references checked; Docker local tests still work — `serverless package --stage local` with the Docker containers stopped: packaged, 4 functions with `VpcConfig`, no RDS or VPC resource; stage qa stops at the first SSM lookup without credentials; Docker restarted and the DB suites run; frontend `verify` exit 0
- [x] 9.2 Search for old paths and broken dependencies; update `docs/backend-standards_v2.md` (MAESTRA in the exception), agent file and architecture doc — no old path or symlink left; `docs/backend-standards_v2.md` (MAESTRA in the exception), the agent file, README, CLAUDE.md, dev-environment, tenant-isolation and audit updated
- [x] 9.3 Final report (structure, changes, standard compliance, Sequelize, layers, AWS, automation, validations, pending) — `reports/2026-12-12-final-report-phase-1.md`
