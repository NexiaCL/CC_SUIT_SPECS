## Why

`CC_SUIT_ADMIN/backend` reaches PostgreSQL with raw SQL over `pg` and has no Lambda layers, so it does not follow
`docs/backend-standards_v2.md`, the standard of the CC Suite services (Sequelize models behind a `ServiceModel`, shared
code in the layers `database` and `utils`). The owner asked for PostgreSQL kept as the engine, Sequelize as the ORM and
the layers applied. Docker is only for tests; the deployment is serverless.

## What Changes

- **Layers**: `backend/layers/database` and `backend/layers/utils`, laid out as in standard v2
  (`nodejs/node_modules/<name>/{package.json,tsconfig.json,src,dist}`), plus `backend/layers/serverless.yml` that
  publishes them as `cc-suit-admin-layers-${stage}-database` and `-utils`.
- **Sequelize on PostgreSQL**: `database` holds a `ServiceModel` (one Sequelize instance per database role) and one model
  per table, defined with the `init<Name>` function and service class of standard v2. `sequelize` and `pg` live in the
  layer, not in the function packages.
- **Tenant isolation kept**: `withTenant` and `withPlatform` move into the layer and run on `sequelize.transaction`,
  with `set_config('app.tenant_id', …, true)` per transaction. Row-level security and the two roles do not change.
- **Stores move to models**, group by group (tenants, entitlements, audit, issuer, events, provisioning, auth), each
  group with its tests unchanged in behaviour. Liquibase stays the only way to change the schema; models never `sync`.
- The import boundary of the database driver moves from `src/db` to the layer.

Out of scope: changing the engine, the schema, the API contract, the AWS deployment stack (the `serverless.yml` that
creates the database instance and the SSM parameters is the next change) and the other units.

## Capabilities

### New Capabilities

- `admin-backend-data-layer`: layers, `ServiceModel`, models, transaction helpers and the import boundary.

### Modified Capabilities

None.

## Impact

- `CC_SUIT_ADMIN/backend`: `package.json`, `tsconfig*.json`, `jest.config.base.cjs`, `eslint.config.mjs`,
  `serverless.yml` (layers), every store under `src/` that calls `client.query`.
- Shared files `eslint.config.mjs` and `jest.config.base.cjs` drift from MAESTRA and TENANT_ADMIN (already drifted by
  the folder move); recorded in `design.md`.
