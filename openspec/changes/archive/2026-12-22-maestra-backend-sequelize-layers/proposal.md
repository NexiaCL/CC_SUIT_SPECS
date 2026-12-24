## Why

`CC_SUIT_MAESTRA` keeps the backend at the repository root next to the Angular console in `web/`, reaches PostgreSQL
with raw SQL over `pg` (12 files import the driver), has no Lambda layers, and keeps the customer-release automation
(`src/release`, `scripts/publish-release.ts`) mixed with the API sources. It does not follow
`docs/backend-standards_v2.md`. The owner asked for the same normalisation already done in `CC_SUIT_ADMIN`
(change `admin-backend-sequelize-layers`) and decided PostgreSQL stays the engine (the documented ADMIN exception
applies: tenant isolation is row-level security set per transaction).

## What Changes

- **Layout**: `web/` becomes `frontend/` (it is still `web/` on disk); everything that runs or deploys the backend moves
  to `backend/` (`src`, `packages`, `db`, `docker`, `serverless*`, `scripts`, `tests`, `test-support`, configs); `docs/`
  stays at the root.
- **Layers**: `backend/layers/database` and `backend/layers/utils` laid out as in standard v2, plus
  `backend/layers/serverless.yml` publishing `cc-suit-maestra-layers-${stage}-database` and `-utils`.
- **Sequelize on PostgreSQL**: a `ServiceModel` per database role, one model per table (`init<Name>` + service class),
  `withTenant`/`withPlatform` on `sequelize.transaction` with `set_config('app.tenant_id', …, true)`. Stores move to
  models group by group. Liquibase stays the only schema tool; models never `sync`.
- **Deployment**: `backend/serverless.yml` declares functions, IAM, layers and MAESTRA's own SSM parameters and secrets.
  It creates no database instance: it connects to the one created by `CC_SUIT_ADMIN`, reading host, port, subnets and
  security groups from the SSM parameters under `/ccsuite/<env>/admin/`; its tables live in their own database on it.
- **Customer automation**: `src/release` and `publish-release.ts` move to `backend/deploy/`, separate from API code,
  runnable on their own, documented.
- **Docker** stays for local tests only (`compose.yaml`, PgBouncer, Liquibase); no deploy step depends on it.

Out of scope: changing the engine, the schema, the API contract, the AWS adapters of the services (OQ-14), real
deployments or AWS resources, any other unit, and any later phase.

## Capabilities

### New Capabilities

- `maestra-backend-structure`: repository layout, layers, `ServiceModel`, models, transaction helpers, import boundary,
  declarative stack and the customer-automation location.

### Modified Capabilities

None.

## Impact

- `CC_SUIT_MAESTRA`: every path, `package.json`, tsconfigs, Jest/ESLint configs, git hooks, scripts, CLAUDE.md and docs
  that name a root `src/` or `web/`; `check-web-isolation` becomes `check-frontend-isolation`.
- `test-support/SHARED_MANIFEST.sha256` files shared with ADMIN and TENANT_ADMIN drift (same accepted exception as in
  ADMIN design D7); recorded in `design.md`.
- `CC_SUIT_SPECS` docs that name MAESTRA paths (agent file, `02-technical-architecture.md`).
