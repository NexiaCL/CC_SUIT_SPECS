## Why

`CC_SUIT_TENANT_ADMIN` keeps the backend at the repository root next to the Angular console in `web/`, reaches
PostgreSQL with raw SQL over `pg` (35 source files run statements through `tx.query`; the driver is imported by
`src/db/pool.ts` and the test support), has no Lambda layers, creates no stack description for the database it needs and
keeps the customer-release automation (`src/release`, `scripts/publish-release.ts`, `scripts/publish-web-release.ts`,
`scripts/aws-cli-store.ts`) mixed with the API sources. It does not follow `docs/backend-standards_v2.md`. The owner asked
for the same normalisation already done in `CC_SUIT_ADMIN` (`admin-backend-sequelize-layers`) and `CC_SUIT_MAESTRA`
(`maestra-backend-sequelize-layers`), and decided that PostgreSQL with Sequelize stays the engine (the documented
ADMIN/MAESTRA exception applies: tenant isolation is row-level security set per transaction).

## What Changes

- **Layout**: `web/` becomes `frontend/` (the owner believed it was already renamed; it is still `web/` on disk, with an
  untracked `cloudformation/` and `codebuild/` that are the console release pipeline and move with it); everything that
  runs or deploys the backend moves to `backend/` (`src`, `db`, `docker`, `contracts`, `events`, `serverless*`, `scripts`,
  `tests`, `test-support`, `reports`, configs, `compose.yaml`); `docs/` stays at the root with the hooks.
- **Layers**: `backend/layers/database` and `backend/layers/utils` laid out as in standard v2, plus
  `backend/layers/serverless.yml` publishing `cc-suit-tenant-admin-layers-${stage}-database` and `-utils`; functions use
  `layers: ${param:layerArns}`.
- **Sequelize on PostgreSQL**: one `ServiceModel` for each of the three database roles (application, relay, enrolment),
  one model per table (`init<Name>`), `withTenant`/`withRelay`/`withEnrol` on `sequelize.transaction` with
  `set_config('app.tenant_id', ..., true)`. Stores move to models group by group; the statements a model call cannot
  express become named, typed functions of the layer (`queries/`), each documented. Liquibase stays the only schema tool;
  models never `sync`.
- **Connection lifecycle**: each Lambda invocation opens its `ServiceModel` instances, sets
  `context.callbackWaitsForEmptyEventLoop = false` and calls `closeDb()` in a `finally`.
- **Deployment**: `backend/serverless.yml` declares functions, IAM, layers and the unit's own SSM parameters. It creates no
  database instance: it joins the VPC of the instance created by `CC_SUIT_ADMIN` and reads host, port, subnets and
  security groups from `/ccsuite/<env>/admin/*`; its own values live under `/ccsuite/<env>/tenant-admin/*`; its tables live
  in their own database on that instance.
- **Customer automation**: `src/release`, `scripts/publish-release.ts`, `scripts/publish-web-release.ts` and
  `scripts/aws-cli-store.ts` move to `backend/deploy/release`, documented in `backend/deploy/README.md`, runnable on their
  own, separate from API code; `backend/deploy/database` bootstraps the database and roles on ADMIN's instance.
- **Docker** stays for local tests only (`compose.yaml`, PgBouncer, Liquibase); no deploy step depends on it.

Out of scope: changing the engine, the schema, the API contract, the AWS adapters of the services (OQ-14: the service still
refuses to start unless `ADAPTERS=local`; this is recorded as a blocker, not built), real deployments or AWS resources, any
other unit, and any later phase.

## Capabilities

### New Capabilities

- `tenantadmin-backend-structure`: repository layout, layers, `ServiceModel`, models, transaction helpers, import boundary,
  connection lifecycle, declarative stack and the customer-automation location.

### Modified Capabilities

None.

## Impact

- `CC_SUIT_TENANT_ADMIN`: every path, `package.json`, tsconfigs, Jest/ESLint configs, git hooks, scripts, CLAUDE.md and docs
  that name a root `src/` or `web/`; `check-web-isolation` becomes `check-frontend-isolation`; the console release
  template parameter `RutaWeb` defaults to `frontend`.
- `test-support/SHARED_MANIFEST.sha256` files shared with ADMIN and MAESTRA drift (same accepted exception as ADMIN design
  D7 and MAESTRA D7); recorded in `design.md`.
- `CC_SUIT_SPECS` docs that name TENANT_ADMIN paths (agent file, `02-technical-architecture.md`,
  `docs/backend-standards_v2.md`).
