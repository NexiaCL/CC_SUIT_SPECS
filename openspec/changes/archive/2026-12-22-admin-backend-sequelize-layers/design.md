## Context

State on 2026-12-11: `backend/src/db` creates two `pg` pools (tenant role, platform role) and offers `withTenant` /
`withPlatform`, which hand a `TenantQueryable` (`query(text, values)`) to 30 files with raw SQL. 22 Liquibase changesets
define the schema. Row-level security depends on `app.tenant_id` set per transaction. Standard v2 (MySQL in the CC Suite
services) uses Sequelize `define` models, a `ServiceModel` with `closeDb()` and two layers. The engine of this unit stays
PostgreSQL (owner decision, 2026-12-11).

## Decisions

- **D1 Layer layout** is the one of standard v2. Code is compiled to `dist/` inside each layer package, `main` points to
  it. In the repository the application resolves `database` and `utils` through `tsconfig` `paths` and a Jest
  `moduleNameMapper` to the layer `src`, so tests run without a build; in Lambda the layer provides the compiled package.
- **D2 One `ServiceModel` per role.** `new ServiceModel({ role: 'tenant' | 'platform', host, port, name, user, password,
  pool })` builds a Sequelize instance (`dialect: 'postgres'`, pool from the existing `DB_POOL_*` values) and registers
  every model. `closeDb()` is called in a `finally` as in the handler pattern. Handlers keep creating the models once per
  Lambda container (warm reuse) instead of per invocation, because RLS roles make a pool per role cheap and a connection
  per invocation is not.
- **D3 Transactions.** `withTenant(model, tenantId, fn)` and `withPlatform(model, fn)` call `sequelize.transaction`, run
  `SELECT set_config('app.tenant_id', :tenant, true)` through the transaction for tenants, and pass `fn` a `Unit`
  (`{ transaction, models }`). Validation of the tenant id (`isTenantId`) is unchanged and runs first.
- **D4 Migration path (done).** Step one kept a `TenantQueryable` shim (`query(text, values)` over `sequelize.query` with the
  transaction) so no store changes while the infrastructure moves. Each later group replaces its raw SQL by model calls
  and removes its use of the shim. The shim is deleted when the last group is done. Raw SQL stays allowed only where a
  model cannot express it (`set_config`, `INSERT … ON CONFLICT`, locking reads), inside the layer or behind a named
  method of a service class.
- **D5 No `sync`, no `alter`.** Models describe tables created by Liquibase. A test compares every model attribute with
  `information_schema.columns` of the migrated database, so a model cannot drift from the changelog.
- **D6 Dependencies.** `sequelize`, `pg` and `pg-hstore` are declared in the `database` layer; the function package
  excludes them (`package.patterns`), the layer publishes them. `utils` holds the HTTP response and error helpers used by
  handlers (`JsonUtils`-style), with no database dependency.
- **D7 Import boundary.** ESLint allows `sequelize` only in `layers/database`, its tests (`tests/layers`) and
  `test-support`, and `pg` in those places and in `src/db`. `src/db` keeps two administrative connections to other
  instances or databases (`instance-admin.ts`: create database, roles, schemas; `connection-probe.ts`: the smoke check of
  a tenant database). They are not models: `CREATE DATABASE` cannot run in a transaction and each call targets another
  host, so Sequelize does not fit. This edits the shared `eslint.config.mjs`; the drift against MAESTRA and
  TENANT_ADMIN is accepted and recorded here until those units follow (see `docs/backend-standards_v2.md`).
- **D8 Container image.** The provisioning worker is an image (it needs a JVM for Liquibase) and Lambda cannot mount
  layers on an image. The Dockerfile copies the built `utils` and `database` packages into `node_modules` and installs
  the dependencies of `database`. Zip functions (`api`, `k1Relay`, `provisioningRequeue`) take the layers through the
  `layerArns` parameter: `[]` on the local stage (no AWS lookup), the two outputs of the stack
  `cc-suit-admin-layers-<stage>` on the others.
- **D9 Transaction result.** `TenantQueryable.query` keeps its untyped result (`rowsOf`, `firstRowOf`, `affectedRows`
  narrow it), so the stores and their fakes do not change in group 1; the real unit of a transaction returns the typed
  `{ rows, rowCount }` and exposes `transaction` for the models of groups 2 and 3.

## Risks

- A model that maps a column type differently from PostgreSQL (`timestamptz`, `jsonb`, `numeric`) changes values read.
  Mitigation: D5 test plus the existing DB suites, run after every group.
- Row-level security silently open if `set_config` runs outside the transaction. Mitigation: the existing isolation
  harness (`npm run test:isolation`) must stay green after every group.

## Open Questions

None.

## Outcome of group 3

- `TransactionUnit` carries `models`, `transaction` and `advisoryLock(key)`; `TenantQueryable` and the `TenantPool` alias are gone.
- Operators for `where` (`greaterThan`, `lessThan`, `atLeast`, `atMost`, `anyOf`, `allOf`, `lowerEquals`) and `plainRow`/`plainRows` live in the layer so `src` never imports `sequelize`.
- Raw SQL left in the layer: `set_config`, `pg_advisory_xact_lock` and the sign-in counter upsert.
- A model `create` adds `RETURNING *`; for tables the role cannot read (`platform_audit` as tenant role) pass `returning: false`.
