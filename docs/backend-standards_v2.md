# Backend Standards v2 — CC Suite Consolidated Services

This document describes the structure and conventions of `16-CC_SUITE_SERVICES` (interim location
and name — see "Interim Repository Name" below), the consolidated repository produced by merging
the backend Lambda services previously spread across 9 independent repositories. It supersedes
[`backend-standards.md`](./backend-standards.md) for anything specific to this consolidated repo;
`backend-standards.md` remains the reference for API design, testing, and security practices that
still apply unchanged.

Everything in this document reflects what was **verified on disk** during the consolidation
(`openspec/changes/cc-suite-services-consolidation/`), not aspirational architecture. Where this
differs from `docs/development_guide.md` (which describes AWS SAM CLI and PostgreSQL), trust this
document and the source repos — `development_guide.md` appears to describe a different or
planned target that none of the 9 source repos actually implement.

## Interim Repository Name

The requested name `03-CC_SUITE_SERVICES` collides with the existing `03-microFront` folder
prefix under `06-ComercialCastro/`. This repository was created at `16-CC_SUITE_SERVICES` (next
free numeric prefix) as an interim location — renaming/renumbering to the final name is a manual
step for the repo owner, not done by this consolidation.

## Technology Stack (confirmed on disk across all 9 source repos)

| Tool | Role |
|---|---|
| AWS Lambda | Serverless compute |
| AWS API Gateway | HTTP routing |
| Serverless Framework | IaC and local dev (`serverless offline`) |
| TypeScript (strict) | Type safety across handlers and models |
| Sequelize ORM | MySQL access via model/service class pattern |
| MySQL (AWS RDS) | Relational database, schema managed via Liquibase |
| webpack | Bundle each handler before deployment |
| Liquibase | Database changeset management (`Database/script.sql`) |

### Exception: `CC_SUIT_ADMIN` (PostgreSQL)

The platform admin unit keeps the layout of this standard (`backend/` with the services, tests and deploy file;
`layers/<name>/nodejs/node_modules/<name>`; a `ServiceModel` with `closeDb()`; Sequelize `define` models) on
**PostgreSQL** instead of MySQL, because tenant isolation there is row-level security set per transaction. Its
`database` layer exports `withTenant` and `withPlatform` and one `ServiceModel` per database role; models describe
tables owned by Liquibase and are checked against the migrated schema by a test. Change:
`openspec/changes/admin-backend-sequelize-layers`.

### Exception: `CC_SUIT_MAESTRA` (PostgreSQL, on the instance of `CC_SUIT_ADMIN`)

The product master unit follows the same exception and the same layout (`backend/`, `frontend/`, `docs/`; layers
`database` and `utils`; one `ServiceModel` per database role; a model per table checked against the migrated schema by
a test). It creates no database instance: its tables live in their own database on the PostgreSQL instance that
`CC_SUIT_ADMIN` deploys, and its functions reach it with the host, port, subnet and security group parameters that
ADMIN publishes in SSM under `/ccsuite/<env>/admin/`. Its own parameters live under `/ccsuite/<env>/maestra/`.
Statements a model call cannot express are named, typed functions of the `database` layer (`queries/*.queries.ts`);
`src` holds no SQL. Change: `openspec/changes/maestra-backend-sequelize-layers`.

### Exception: `CC_SUIT_TENANT_ADMIN` (PostgreSQL, on the instance of `CC_SUIT_ADMIN`)

The tenant administration unit follows the same exception and layout as `CC_SUIT_MAESTRA` (`backend/`, `frontend/`,
`docs/`; layers `database` and `utils`; models checked against the migrated schema by a test). It has three database
roles (application, outbox relay, PIN enrolment), so the `database` layer's `ServiceModel` is instantiated once per role
and `withTenant`, `withRelay` and `withEnrol` open the transactions. It creates no database instance: its tables live in
`cc_suit_tenant_admin` on the instance that `CC_SUIT_ADMIN` deploys, reached with the host, port, subnet and security
group parameters ADMIN publishes under `/ccsuite/<env>/admin/`; its own parameters live under
`/ccsuite/<env>/tenant-admin/`. Each Lambda invocation opens its `ServiceModel` instances and calls `closeDb()` in a
`finally`. Statements a model call cannot express are named, typed functions of the layer (`queries/*.queries.ts`).
Customer release automation lives in `backend/deploy/`. Change: `openspec/changes/tenantadmin-backend-sequelize-layers`.

## Source Repositories Consolidated

| Source repo | API folders merged in |
|---|---|
| `cc-opeaciones-services` | `servicios-api`, `authorizer-api--operaciones`, `notificaciones-api--operaciones` |
| `cc-inventario-service` | `inventario-api`, `authorizer-api--inventario` |
| `cc-service-import-sales` | `services-api--ventas`, `integracion-api--ventas`, `notificaciones-api--ventas` |
| `cc_maestra` | `services-api--maestra`, `integracion-api--maestra` |
| `cc-oc-services` | `services-api--oc`, `makepdf-api--oc` |
| `cc-recepcion-mercancia-service` | `recepcion-api`, `mantenedor-api`, `authorizer-api--recepcion` |
| `cc-tm-services` | `services-api--tm`, `makepdf-api--tm` |
| `cc-mermas-services` | `mermas-service` |
| `cc-pos-sync` | `integracion-api--pos` |
| `cc-auth-service` | `auth-api` (included despite having no `Database`/`layers` of its own — it's the JWT-issuing service every other API's `auth.ts` depends on) |

**Excluded** from this consolidation (see `openspec/changes/cc-suite-services-consolidation/design.md`
Non-Goals for full rationale):

| Repo | Reason excluded |
|---|---|
| `cc-infraestructura` | Pure CloudFormation (VPC/RDS/Bastion), no Lambda API code to consolidate |
| `cc-wss` | Has `centro-notificacion-cc-api` + `websocket/api`, but no `Database`/`layers` — a differently-architected service, not the `*-api` Serverless Framework pattern used everywhere else |
| `cc-integraciones` | `bci-integration`, `datamart-integration`, `wms-integracion` are Docker-based adapters, not the Serverless Framework `*-api` pattern |

Every naming collision, schema divergence, and merge decision is documented in
`openspec/changes/cc-suite-services-consolidation/reports/`:
- [`schema-conflicts.md`](../../16-CC_SUITE_SERVICES/reports/schema-conflicts.md) — `Database/script.sql` merge (0 DDL-level table collisions found)
- [`model-conflicts.md`](../../16-CC_SUITE_SERVICES/reports/model-conflicts.md) — Sequelize model merge (2 real schema divergences found and flagged, not silently resolved)
- [`utils-conflicts.md`](../../16-CC_SUITE_SERVICES/reports/utils-conflicts.md) — shared utils merge (`sapUtils.ts` had **no** majority version across the 7 repos that have it — all 7 kept, none picked as canonical)

**Read those reports before extending any model flagged with `InventarioLocal`/`--<repo>` suffix
or any `sapUtils*`/namespace export** — several represent unresolved drift between what different
services believed the same table/utility should look like.

## Project Structure

```
16-CC_SUITE_SERVICES/
├── Database/
│   └── script.sql                 # merged Liquibase changelog, 318 changesets from 9 repos,
│                                   # each changeset id prefixed by source repo for uniqueness
├── layers/
│   ├── database/
│   │   └── nodejs/node_modules/database/src/
│   │       ├── model/
│   │       │   ├── models/        # 109 model files merged from 9 repos (+ stock/ subfolder)
│   │       │   ├── types/         # plain .type.ts files from 3 repos, no naming collisions
│   │       │   └── service.model.ts  # ONE consolidated ServiceModel — see below
│   │       └── index.ts           # re-exports all 138 named exports
│   └── utils/
│       └── nodejs/node_modules/utils/src/
│           ├── lib/                # canonical + `--<repo>`-suffixed divergent files
│           └── index.ts
├── config/                        # gitignored — per-repo secrets, NOT reconciled (see below)
├── reports/                       # conflict/divergence reports (see above)
├── MIGRATION_NAMING.md            # every folder/file rename this consolidation applied
├── servicios-api/  auth-api/  inventario-api/  ... (20 API folders total, see table above)
```

## The Consolidated `ServiceModel`

Unlike the 9 source repos (each with its own `ServiceModel` connecting to its own understanding of
the schema), this repo has **one** `ServiceModel` in `layers/database/.../model/service.model.ts`
that initializes all 109 primary models plus 3 models merged in from what turned out to be the
same database under a different connection (`usuario--inventario-local.model.ts`, `artiSap.model.ts`,
`listaPreciosSap.model.ts` — see `reports/model-conflicts.md`).

```typescript
const serviceModel = new ServiceModel({
    dbUser: process.env.BDUser,
    dbPass: process.env.BDPassword,
    dbHost: process.env.BDHost,
    dbName: process.env.BDName,
});
// serviceModel.coUsuarioModel, serviceModel.sucursalesModel, serviceModel.artiSapModel, ...
```

**Two property-name collisions were resolved during the merge** (documented in full in
`reports/model-conflicts.md`):
- `sucursalesModel` — kept for `cc_maestra`'s canonical model; `cc-inventario-service`'s local
  duplicate (real schema drift: different PK type/columns) is `sucursalesModelInventarioLocal`.
- `productosModel` — kept for `cc_maestra`'s canonical model; `cc-recepcion-mercancia-service`'s
  is `productosModelRecepcion` (different table, `rc_producto` vs `ma_productos`, no drift issue,
  just a naming coincidence).

The per-repo `dbInterface`/`DbInterface` TypeScript interfaces (each listing only that repo's own
models) were **not merged** — implementing one interface enumerating all 109+ models' types would
just re-duplicate this class's own property list. `ServiceModel` is not `implements`-constrained.

Connection pool settings (`createDb()`) diverged across the 9 repos (different `max`/`idle`/`ssl`
values). `cc-oc-services`' variant was kept as canonical (it additionally supports
`process.env.BDPort`); the other 8 variants were not preserved as separate files since this is
infrastructure-level config, not application logic — if a specific repo's pool tuning mattered
for a reason not visible in the code, that's lost and worth asking the original repo owner about.

## Handler Pattern (unchanged from source repos)

Every handler follows this exact pattern — no exceptions:

```typescript
import { Context, APIGatewayEvent } from 'aws-lambda';
import { JsonUtils, HttpStatusCode } from 'utils';
import { SomeService, ServiceModel } from 'database';

export const handler = async (event: APIGatewayEvent, context: Context) => {
    context.callbackWaitsForEmptyEventLoop = false;  // REQUIRED — prevents Lambda timeout
    try {
        const result = await doWork(event);
        return JsonUtils.getSuccess(result, HttpStatusCode.OK);
    } catch (error: any) {
        return JsonUtils.getError(error?.message || JSON.stringify(error), HttpStatusCode.INTERNAL_SERVER_ERROR);
    }
};

async function doWork(event: APIGatewayEvent) {
    const serviceModel = new ServiceModel({
        dbUser: process.env.BDUser,
        dbPass: process.env.BDPassword,
        dbHost: process.env.BDHost,
        dbName: process.env.BDName,
    });
    try {
        const svc = new SomeService(serviceModel.dcom_someModel);
        return await svc.getAll();
    } finally {
        await serviceModel.closeDb();  // REQUIRED — always close in finally block
    }
}
```

## Multi-Tenancy / Auth

`auth-api` (from `cc-auth-service`) is the JWT-issuing service. It has no `Database`/`layers` of
its own — it was included as-is per repo-owner confirmation, not merged into the shared layer.
Every other API's `auth.ts` decodes the same JWT shape; verify against `auth-api/src` directly
rather than assuming a shared `decodeToken` helper exists in the merged `utils` layer (it does
not — no `auth.ts` was found in any of the 9 primary repos' `layers/utils`, only in `cc-auth-service`
itself, which was kept separate).

### `ccsuite_tenants` — centralized tenant identity, roles, permissions, module enablement

Per `openspec/changes/tenant-users-centralization/` (design.md D1-D6): user identity, tenant
membership, roles, permissions, per-tenant module enablement, and per-tenant configuration
(theming, auth-provider selection) live in a dedicated database, `ccsuite_tenants`, defined in
`Database/ccsuite_tenants.script.sql`. This supersedes two prior locations:

- `co_usuarios`/`co_roles`/`co_usuario_rol` (previously in `operaciones`'s `cc_operaciones` schema) —
  migrated into `ccsuite_tenants.users`/`roles`/`tenant_users`+`tenant_user_roles`.
- `tenant_config`/`users` (previously in `ccsuite_maestra`, from the earlier `saas-platform-foundation`
  work) — migrated into `ccsuite_tenants.tenant_config`/`users`, merged with the identity data above
  into one `users` table (auth-credential columns + identity columns on the same row, keyed by `usu_id`).

**Schema placement (design.md D1)**: `ccsuite_tenants` is a separate MySQL schema on the *same*
instance/host as every other module schema, not a second connection. Models are registered with
Sequelize's `schema: 'ccsuite_tenants'` option on the existing shared connection (see
`cousuarios.model.ts`, `coroles.model.ts`, `tenantConfig.model.ts`, and the new `tenants.model.ts`/
`tenantUsers.model.ts`/`tenantUserRoles.model.ts`/`permissions.model.ts`/`modules.model.ts`) — this
keeps native Sequelize associations working across the schema boundary, and means most consuming
handlers needed **zero code changes**: only files that bypassed Sequelize with raw SQL (`mysql2`
connections in `auth-api/src/lib/db.ts` and the `tenantConfig.ts` files in `recepcion-api`,
`services-api-oc`, `mermas-service`) had to be schema-qualified explicitly.

**`usu_id` stays the join key** everywhere it was already used (`co_solicitud.usu_id`,
`oc_*.usu_id`, `recepciones.recep_usu_id`, etc.) — these remain loose, unenforced cross-schema
references (`docs/data-model.md`'s "Soft references" principle), since MySQL cannot FK across
two schemas the way it can within one.

**Module ↔ API-group mapping** (design.md D4, seeded in `ccsuite_tenants.script.sql`'s
`modules` table):

| `module_code` | API folder |
|---|---|
| `servicios-api-ope` | `servicios-api-ope` |
| `inventario-api` | `inventario-api` |
| `services-api-oc` | `services-api-oc` |
| `recepcion-api` | `recepcion-api` |
| `mermas-service` | `mermas-service` |
| `services-api-tm` | `services-api-tm` |
| `services-api-maestra` | `services-api-maestra` |
| `auth-api` | `auth-api` |
| `integracion-api-maestra` / `integracion-api-pos` / `integracion-api-ventas` | corresponding `integracion-api-*` folder |
| `notificaciones-api-operaciones` / `notificaciones-api-ventas` | corresponding `notificaciones-api-*` folder |
| `makepdf-api` | `makepdf-api` |
| `services-api-ventas` | `services-api-ventas` |

Enforcement is intended to live in the shared Lambda Authorizer (`auth-api/src/api/authorizer/authorizer.ts`,
via `isModuleEnabled(tenantId, moduleCode)` in `auth-api/src/lib/db.ts`), gated on `process.env.MODULE_CODE`
being set per API group's own Authorizer wiring. **That per-repo wiring does not exist yet** — every
`serverless.yml`'s `authorizer` block is still commented out (a pre-existing gap documented in the
consolidation change, not fixed here) — so today the check is a no-op.

**Migration status**: Phase 1 only (additive — see `openspec/changes/tenant-users-centralization/tasks.md`
section 11 for Phase 2, which drops the superseded `co_usuarios`/`co_roles`/`co_usuario_rol` and
`ccsuite_maestra.tenant_config`/`users` tables once Phase 1 is verified in a real environment). No
live database has been migrated in any environment yet — see
[`tenant-users-migration-mapping.md`](../../16-CC_SUITE_SERVICES/reports/tenant-users-migration-mapping.md)
for the row-count verification procedure to run once one is.

**Known follow-up**: `Database/maestra.script.sql`'s `products` table has a same-schema FK to the
soon-to-be-dropped `tenant_config` (`fk` on `products.tenant_id`) — Phase 2's `maestra.script.sql`
changeset must drop that FK constraint (converting `products.tenant_id` to the same kind of loose
cross-schema reference as everywhere else) before or alongside dropping `tenant_config`, not
attempt to drop a table something else still FK's to.

## Utils Layer — Divergence Is the Norm, Not the Exception

Unlike the model layer (where only 2 real collisions existed among 109 models), the utils layer's
`sapUtils.ts` diverged in **every single repo that has it** — 7 different versions, no majority.
`jsonUtils.ts`, `tokenUtils.ts`, and `constant.ts` each had 1-2 outlier versions against an
otherwise-consistent majority. See `reports/utils-conflicts.md` for the full table and the export
strategy (canonical files export plain names; divergent variants export as TypeScript namespaces,
e.g. `sapUtilsPos`, to avoid symbol collisions with the canonical `SapUtils`).

**Before wiring any handler to `utils`'s `sapUtils*` namespace exports, read the specific variant
being replaced** — SAP integration code frequently encodes tenant- or module-specific business
logic (different SAP endpoints, field mappings) that isn't safe to swap for a "similar-looking"
version from another module.

## Deployment Configuration — Not Yet Reconciled

Every copied API folder's `serverless.yml` reads `${file(../config/config.${stage}.json)}` for
`REGION`, `ACCOUNTID`, `ROLE_ARN`, VPC settings, and SSM parameter prefixes. The 10 source repos'
config files were copied into this repo's `config/` folder with `--<source-repo>` suffixes
(`config.qa--inventario.json`, etc.) and **`config/` is gitignored** — these files contain real
AWS account IDs, IAM role ARNs, VPC/subnet IDs, and a JWT signing key.

**This was deliberately not reconciled into one shared config.** Picking one source repo's AWS
account/VPC/role as canonical for all 20 API folders is an infrastructure decision that affects
what gets deployed where — not a mechanical rename this consolidation is positioned to make.
Until this is resolved, none of the copied `serverless.yml` files will resolve
`../config/config.${stage}.json` (the file does not exist unsuffixed).

Similarly, all 9 distinct per-repo Lambda Layer ARN names (`cc-inventarios-layers-*`,
`cc-oc-layers-*`, etc.) were renamed to one shared `cc-suite-layers-${stage}-database`/`-utils`
across 60 files (see `MIGRATION_NAMING.md`) — but **no `layers/serverless.yml` exists yet** to
actually deploy the consolidated layer under that name. Both of these are required before any
handler in this repo can be deployed or run via `serverless offline`.

## Naming Conventions

Unchanged from `backend-standards.md`: `dcom_<snake_case>` tables, `<prefix>_<field>` columns,
`CamelCaseModel` Sequelize classes, `initCamelCase` init functions, `CamelCase` service classes.
This consolidation's own addition: **collision-suffixed names use `--<source-repo-short-name>`**
(double-dash), e.g. `services-api--oc`, `sucursalesModelInventarioLocal`, `sapUtilsPos` — this
suffix marks something that still needs a manual decision (rename, dedup, or reconciliation) and
should not be treated as a permanent name without checking the relevant report first.
