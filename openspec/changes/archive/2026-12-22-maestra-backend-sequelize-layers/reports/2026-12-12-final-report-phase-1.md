# Phase 1 final report: CC_SUIT_MAESTRA restructure and normalisation

Date: 2026-12-12. Change `maestra-backend-sequelize-layers`. Nothing is committed. No AWS resource was created and nothing was deployed.

## 1. Final structure

```
CC_SUIT_MAESTRA/
  .githooks/            hooks at the root, they run the checks in backend/
  CLAUDE.md  README.md  docs/
  frontend/             Angular console (was web/); own package.json, lockfile and tooling
  backend/
    serverless.yml  serverless/params.{default,local,dev,qa}.yml
    layers/
      serverless.yml                           publishes cc-suit-maestra-layers-<stage>-{database,utils}
      database/nodejs/node_modules/database/   package.json, tsconfig.json, src/ (ServiceModel, 35 models, transactions,
                                               helpers, operators, queries/*.queries.ts)
      utils/nodejs/node_modules/utils/         ApiError and API types, CORS policy, body limit
    deploy/
      database/    bootstrap of the database and roles on the ADMIN instance (+ tests)
      release/     customer template, release publication, publish-release (+ tests)
      README.md
    src/  packages/domain/  db/ (Liquibase)  docker/  compose.yaml  scripts/  tests/  test-support/  contracts/  openapi/
```

## 2. Changes

- `web/` renamed `frontend/`; everything that runs or deploys the backend moved to `backend/` with `git mv`.
- Hooks stay at the root and run in `backend/`; `check-secrets.sh`, `check-shared-drift.sh` and the accepted-deviations file were taken from ADMIN; `compose-project-name.mjs` now resolves git paths against the working directory (it mistook `backend/` for a linked worktree).
- `check-web-isolation` removed: the folder split replaces it.
- Frontend: `domain-lib` symlink points to `../../backend/packages/domain`; e2e support points to `backend/`; `@types/node` added as devDependency (it used to resolve from the repository root). The Angular project id `web` and `dist/web/browser` stay on purpose (the release bucket layout shared with the other units uses them).
- `src/release`, `scripts/publish-release.ts`, `scripts/aws-cli-store.ts` moved to `deploy/release/`.

## 3. Compliance with `docs/backend-standards_v2.md`

| Standard | State |
|---|---|
| Serverless Framework, TypeScript strict, Node 22 | yes |
| Sequelize ORM | yes, on PostgreSQL: documented exception of the standard, extended to this unit (owner decision) |
| Layers `layers/<name>/nodejs/node_modules/<name>` with `ServiceModel` and `closeDb()` | yes, two layers; one `ServiceModel` per database role |
| Handler pattern (`callbackWaitsForEmptyEventLoop`, close in `finally`) | handlers keep their own composition root (`once`, shared pool per container); unchanged behaviour |
| Liquibase as the only schema tool | yes, models never `sync`; a test compares every model with the migrated schema |
| Tests with the components | yes, `src/**`, `tests/`, `layers` tests under `tests/layers`, `deploy/**` |
| `docs/` and standards | updated: standard v2 (exception), agent file, README, CLAUDE.md, dev-environment, tenant-isolation, audit |

## 4. Sequelize

`ServiceModel` (Sequelize 6, `dialect: 'postgres'`, pool from `DB_POOL_*`) holds 35 models, one per table, generated from
`information_schema` and checked by `tests/layers/models-follow-changelog.db.test.ts` (36 tests; a mutation of one
attribute makes it fail). `withTenant` and `withTransaction` run on `sequelize.transaction` with
`set_config('app.tenant_id', …, true)` per transaction; RLS, grants and roles did not change. All stores use model calls.
`src` holds no SQL (grep of SQL keywords and `.query(` outside tests is empty). Named statements a model call cannot express live in
the layer (`queries/`): two recursive CTEs (category chain and subtree height), the database clock (`now()` and
`clock_timestamp()`), and the microsecond keysets of the cost history and the terminal feed. `insertIfAbsent` gives the
"inserted or already there" answer that `ON CONFLICT DO NOTHING` needs and Sequelize cannot give.

## 5. Lambda layers

`database` (`sequelize`, `pg`, `pg-hstore`, models, helpers) and `utils`; `layers/serverless.yml` publishes both; the four
functions use `layers: ${param:layerArns}` (`${cf:…}` outputs on dev and qa, empty on local). The function zip holds only
`zod` and `ajv` besides `dist/`; a test asserts that `sequelize`, `pg`, `database` and `utils` are absent and that the
handlers load from the extracted zip with the layers on `NODE_PATH`.

## 6. AWS infrastructure

`backend/serverless.yml` creates no database instance, VPC, subnet group or security group (a test asserts it). The
instance is the one `CC_SUIT_ADMIN` deploys. Functions join its VPC with `/ccsuite/<stage>/admin/provisioning-subnet-ids`
and `provisioning-security-group-ids`; the host and port come from `/ccsuite/<stage>/admin/db-host` and `db-port`. This
unit's parameters live under `/ccsuite/<stage>/maestra/` (five passwords, JWKS URL, issuer, feed keys, event queue ARN).
IAM reads only `/ccsuite/<stage>/admin/db-*` and `/ccsuite/<stage>/maestra/*`. `deploy/database` creates the database
`cc_suit_maestra`, the five roles and the grants and writes the passwords as `SecureString`.

## 7. Customer automation

Now `backend/deploy/release/` (customer template, release publication, `publish-release`), separate from the API code and
run on its own: `npm run release:publish -- --bucket <b> --version <v> [--dry-run]`. `backend/deploy/README.md` documents
inputs, dependencies and behaviour. The dry-run ran from the new location.

## 8. Validations

| Command | Result |
|---|---|
| `npm run verify` (backend) | exit 0: unit 1593, db 824, lint, secrets, changelog, vectors, shared drift |
| `npx serverless package --stage local`, Docker stopped | packaged; 4 functions with `VpcConfig`; no RDS, VPC or security group |
| `serverless print --stage qa` without credentials | fails only at the first `${ssm:}` lookup (needs the ADMIN parameters) |
| `npm run deploy:bootstrap-database -- --stage qa` against a throwaway PostgreSQL 16, twice | roles without superuser or BYPASSRLS, database owned by the migrator, secrets created once, second run idempotent |
| `npm run release:publish -- --dry-run` | lists the objects, no AWS call |
| Docker for local tests (`db:up`, `db:migrate`, DB suites) | works from `backend/` |
| Row counts of the 37 tables before and after | identical |
| `frontend`: `npm run verify` | exit 0: 564 component tests, 84 script tests, build, `check:build`, `check:i18n`, `check:core-drift` |
| Search for old paths and symlinks | none left (two stale doc passages fixed); no broken symlink |

## 9. Pending

- **OQ-M4**: the customer template comes from the `local` package, which has no layers, and the zip no longer carries
  `sequelize` or `pg`. Customer stacks need the layer packages published with the release and referenced by the template,
  plus the matching permission in ADMIN's provisioning executor. Customer stacks also still wait for the AWS adapters
  (OQ-14, a separate change).
- **OQ-M5**: the AWS wiring of `deploy/database` (AWS CLI, Secrets Manager, TLS to RDS) was not run: it needs the ADMIN
  stack deployed and a build inside its VPC. Liquibase on the new database and the deployment of layers and stack are the
  next operational steps.
- `serverless package --stage qa|dev` cannot be run until the ADMIN parameters exist in SSM.
- Frontend end-to-end tests (Playwright) were not run.
- `test-support/SHARED_MANIFEST.sha256` and the shared files drift from ADMIN and TENANT_ADMIN only in the accepted
  deviations; TENANT_ADMIN still keeps its backend at the repository root.
- Not committed: 842 files changed in `CC_SUIT_MAESTRA` (mostly renames) plus the SPECS documents; the commit should
  separate the renames from the edits.
