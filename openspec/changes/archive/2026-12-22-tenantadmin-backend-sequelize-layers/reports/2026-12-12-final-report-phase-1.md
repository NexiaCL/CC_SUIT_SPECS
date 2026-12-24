# Final report, phase 1 - CC_SUIT_TENANT_ADMIN restructure (change tenantadmin-backend-sequelize-layers)

Date 2026-12-12. Branch `feature/tenant-provisioning-automation`. Nothing committed, no AWS resource created, no later phase started.
Index: `git add -N .` was run once so that renames and new files show in `git status`; nothing is staged for commit beyond what `git mv` did.

## 1. Final tree

```
CC_SUIT_TENANT_ADMIN/
  .githooks/ (commit-msg, pre-commit, pre-push: cd backend)   .gitignore   CLAUDE.md   README.md   docs/
  frontend/    Angular console (was web/), cloudformation/ and codebuild/ (console release pipeline, were untracked)
  backend/
    src/ tests/ test-support/ scripts/ contracts/ events/ reports/        db/ (Liquibase)  docker/ compose.yaml (local tests only)
    serverless.yml  serverless/params.{default,local,dev,qa}.yml
    layers/ serverless.yml
      database/nodejs/node_modules/database/{package.json,tsconfig.json,src/{service.model,transactions,unit-helpers,operators,rows,errors,tenant-id}.ts, models/ (18), queries/ (3)}
      utils/nodejs/node_modules/utils/{package.json,tsconfig.json,src/{api-types,body,cors,index}.ts}
    deploy/ README.md  database/ (bootstrap, CLI, provision-database.sh)  release/ (customer template, publication, publish-release, publish-web-release, aws-cli-store)
    package.json  tsconfig{,.base,.build,.dev,.release}.json  jest.config{,.base}.cjs  eslint.config.mjs  .env.example .nvmrc .prettier*
```
Stale `dist`, `.serverless` (removed, gitignored, regenerated), `.local`, `frontend/playwright-report`, `frontend/test-results` are ignored; `dist-dev`, `dist-release` added to the ignores.

## 2. Changes
- Moved with `git mv` (history kept): everything backend into `backend/`; `web/` to `frontend/` (untracked `cloudformation/` and `codebuild/` and the modified `package-lock.json` moved with it and were kept; `RutaWeb` default is now `frontend`); `src/release`, `scripts/publish-release.ts`, `publish-web-release.ts`, `aws-cli-store.ts` to `backend/deploy/release`; `http/{types,body,cors}` to the `utils` layer.
- Created: both layers, 18 models, `ServiceModel`, helpers, 3 named-statement files, `layers/serverless.yml`, `deploy/database/*`, `deploy/README.md`, `tsconfig.dev.json`, `tsconfig.release.json`, `shared-drift-accepted.txt`, `check-frontend-isolation.mjs`, handler lifecycle (`handlers/lifecycle.ts`, containers in `app/compose.ts`), tests: `repository-layout`, `layers`, `check-frontend-isolation`, `layers/*` (roles, transactions, models vs schema, utils), `lifecycle`, `stack-config`, `layers-config`, `append-events.db`, `record-audit.db`, `record-terminal-audit.db`, `deploy/database`, `unusedUnit`, `spyOnDb`, `failingCopyOf`, `warmConnections`.
- Modified: 35 persistence files converted to models; handlers (api, relay, k1-consumer, enrolment-cleanup, runtime); `serverless.yml` and params; ESLint, Jest, tsconfigs, package scripts, hooks; tests that scripted SQL or faked pools (rewritten, none removed without replacement; `tenant-transaction*.test.ts` became `tests/layers/*`, `append-*-event.test.ts` became `append-events.db.test.ts`); CLAUDE.md, README, docs, frontend e2e paths (`REPO_ROOT` is now `backend/`), `frontend/package.json` (`@types/node` devDependency, as MAESTRA, because the old root `node_modules` no longer exists).
- SPECS: `docs/backend-standards_v2.md`, `02-technical-architecture.md`, `aws-deployment-and-liquibase.md`, this OpenSpec change.

## 3. Compliance with backend-standards_v2.md
| Requirement | State |
|---|---|
| `backend/` with services, tests, deploy file; layers as `layers/<name>/nodejs/node_modules/<name>` | done |
| One `ServiceModel` with `closeDb()`, Sequelize `define` models, models checked against the migrated schema | done, one instance per role (app, relay, enrol) |
| Handler pattern: `context.callbackWaitsForEmptyEventLoop = false`, `closeDb()` in `finally` | done (4 handlers, `lifecycle.test.ts`); the AWS-side behaviour is not exercised |
| PostgreSQL instead of MySQL | documented exception, same as ADMIN and MAESTRA; TENANT_ADMIN added to the standard |
| Liquibase is the only schema tool, no `sync` | kept |
| DB config only from env/SSM | `loadConfig`; stack params from SSM; no default password outside `.env.example`/`params.local.yml` |
| Layers deployed with a shared name | `cc-suit-tenant-admin-layers-${stage}-database|utils` defined, NOT deployed |
| Webpack bundling, Liquibase `Database/script.sql` naming | not applicable to this unit (Serverless 3 + tsc, `db/changelog`), same as ADMIN/MAESTRA |
| English only, strict TypeScript, no `any` | yes (typecheck and lint green; two `as unknown` casts in test doubles) |

## 4. Sequelize
18 models (every table of the changelog; the 3 probe tables of the test seed are not modelled), attributes keep column names, CHECK lists narrowed to unions, DB defaults copied as `defaultValue`. `tests/layers/models-follow-changelog.db.test.ts` compares names, types, nullability, primary keys with `information_schema` and checks coverage (19 tests; a mutation of `store.name` makes it fail). `withTenant` sets `app.tenant_id` per transaction; `withRelay`/`withEnrol` are `withTransaction` on the instance of that role; the unit exposes `tenantId`.
Named statements outside model calls, all in the layer: `tenantStoreState`, `tenantTerminalState` (one statement so rows and `last_event_seq` share a snapshot), `lockKeyForTransaction` (advisory lock), `chargeCapCounter` (increment-and-return upsert). Helpers with raw SQL inside the layer: `insertIfAbsent` (ON CONFLICT DO NOTHING, optional target), `TransactionUnit.query` (escape hatch used only by those). `src/` and `scripts/` contain no SQL (grep empty). Where two tables were merged by SQL (outbox UNION, flap GROUP BY, store/tenant join) the merge is now done in code with the same ordering.

## 5. Lambda layers
`database` (sequelize, pg, pg-hstore, models, helpers) and `utils` (ApiError, request/response types, CORS, body limit); resolution by tsconfig `paths`, Jest `moduleNameMapper`, `file:` links; `npm run build:layers`, `package:layers`. Functions use `layers: ${param:layerArns}`; the zip carries zod only (no sequelize, pg, database, utils), proven by `package-content.test.ts`, which also loads the four handlers from the extracted zip with the layers on `NODE_PATH`. `layers/serverless.yml` was run with `serverless package --stage local`: both zips are written (own `src` excluded) but the command exits 1 with "The security token included in the request is invalid", as MAESTRA's does: the layers CloudFormation template is NOT validated.

## 6. AWS infrastructure and SSM parameters
No database instance, VPC, subnet group or security group (static test). Functions carry `vpc` from `dbSecurityGroupIds`/`dbSubnetIds`; `DB_POOL_MAX=2`; IAM may read `/ccsuite/${stage}/admin/db-*` and `/ccsuite/${stage}/tenant-admin/*`.
- Read from ADMIN (verified against `CC_SUIT_ADMIN/backend/cloudformation/template-qa.yml` by a test): `db-host`, `db-port`, `provisioning-subnet-ids`, `provisioning-security-group-ids`; the bootstrap also reads `db-master-secret-arn`.
- Own, under `/ccsuite/<env>/tenant-admin/`: `db-app-password`, `db-relay-password`, `db-enrol-password`, `db-migrator-password` (created by the bootstrap), `pin-hash-key-id`, `pin-hash-key`, `source-key-secret`, `k3-service-key`, `device-credential-dev-key`, `keyset-url`, `k1-queue-arn`. These own parameters, the database and the roles do NOT exist in any account; the old names `/cc-suit/tenant-admin/dev/*` were replaced.
- Only `serverless package --stage local` was run. Stage qa/dev stop at the first lookup for lack of credentials (expected). Nothing deployed.

## 7. Customer automation
`backend/deploy/release` (service and console publications, customer template) and `backend/deploy/database`, documented in `backend/deploy/README.md` (inputs, dependencies, how to run), import nothing from `src`. `npm run release:publish -- --bucket <b> --version <v> --dry-run` ran from `backend/` (build, package, template, object list, no AWS call). `release:publish:web --dry-run` was not run (needs a release build of the console; the code path changed only in its paths). The database bootstrap ran twice against a throwaway PostgreSQL 16: four roles without superuser or BYPASSRLS, database owned by the migrator, secrets created on the first run only.

## 8. Validations (commands and results)
| Check | Result |
|---|---|
| structure | `tests/scaffold/repository-layout.test.ts` 21 tests (red first) green |
| typecheck, lint | exit 0 |
| `npm run verify` (Node 22) | exit 0: unit 1523 passed, 5 skipped; DB 878 passed (baseline 1462 and 838); drift, secrets, changelog, frontend isolation ok |
| DB tests on docker DB (`--pull never`) | included above; PoC-2 and concurrency isolation suites green |
| models vs migrated schema | 19 tests green, mutation fails |
| layers config, stack config | green; ADMIN name agreement green with `CONTRACTS_REQUIRED=1` |
| `serverless package --stage local` with Docker stopped | packaged; 4 functions with VpcConfig; no RDS/VPC/SG resource |
| `serverless package --stage qa` | fails: "The security token included in the request is invalid" (no credentials). NOT validated |
| layers package | zips written, exit 1 on credentials. NOT validated |
| frontend | `npm run verify` exit 0 (245 tests, build); Playwright 27/27 on the real backend |
| Docker local run | dev harness + Postgres via Playwright, 27/27 |
| customer automation | dry run ok; bootstrap twice ok |
| stale-path grep | clean (exceptions: Angular project id `web`, bucket keys `web/<version>/`, the shared `check-core-drift.mjs`, the layout test) |
| NOT run | any real AWS call; `serverless deploy`; layer deployment; worker/customer stack; release:publish:web dry run; `liquibase` against the throwaway instance |

Failures met and fixed along the way are listed in `reports/2026-12-12-step-9-unit-test-and-db-verification.md`.

## 9. Pending, blockers and decisions
- **OQ-14 (blocker, not done)**: the services still refuse to start unless `ADAPTERS=local`; the deployed functions package but cannot serve traffic. No AWS adapter was invented.
- OQ-T2: the customer template comes from the `local` package, which has no layers; a customer stack needs the layer packages in the release and the permission in ADMIN's executor. Not done.
- OQ-T3: AWS wiring of `deploy/database` (CLI, Secrets Manager, RDS TLS) never run; needs ADMIN's stack and a pipeline in its VPC.
- OQ-T4: `k1-queue-arn` is read from SSM but no stack publishes it yet.
- D6b: functions reuse ADMIN's `provisioning-security-group-ids` (couples network identity); alternative needs a change in ADMIN. D6a (database name `cc_suit_tenant_admin` on ADMIN's instance) is the default assumption, as in MAESTRA.
- OQ-T5 duplicated code to unify later (owner decision): `database` layer base, `utils`, `customer-template*`, `release-publication`, `aws-cli-store`, `bootstrap-database*`, `provision-database.sh`, `check-secrets.sh`, `check-shared-drift.sh`, ESLint/Jest base.
- Shared-file drift (design D7) accepted and listed in `scripts/shared-drift-accepted.txt`. ADMIN and MAESTRA were not edited.
- `frontend/scripts/check-core-drift.mjs` still looks for a sibling `web/` and only warns "sibling not checked"; fixing it changes the hash that both consoles must share, so it needs the same edit in MAESTRA (owner decision). `frontend/core-manifest.sha256` was not touched.
- Defect of the reference: MAESTRA's `check-secrets.sh` fails on its own `deploy/database/provision-database.sh`; fixed here, not there.
- The release still publishes `db/changelog/test-seed` to the bucket (as before this change).
- The agent file `cc-tenant-admin-agent.md` already carried uncommitted owner edits and was not touched.
- `.local` (dev keys) moved to `backend/.local`, gitignored.
