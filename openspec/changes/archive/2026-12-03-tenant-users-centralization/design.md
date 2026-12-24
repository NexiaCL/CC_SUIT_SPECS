## Context

`16-CC_SUITE_SERVICES` is the already-consolidated backend (per `cc-suite-services-consolidation`): one `layers/database` Sequelize layer, one merged `Database/*.script.sql` set (one file per module: `operaciones`, `maestra`, `oc`, `recepciones`, `mermas`, `traslado_mercancia`, `inventario`), and per-module API folders. Today, user/role identity lives entirely inside `operaciones.script.sql`:

- `co_usuarios` (PK `usu_id`) — the canonical user table (`layers/database/.../models/cousuarios.model.ts`, `coUsuarioModel`).
- `co_roles` (PK `rol_id`) — currently a single global row, `'Admin'`.
- `co_usuario_rol` — flat user↔role join, no tenant dimension.
- `co_cargos` / `co_sucursal` / `co_sucu_cargo` — job-title/branch assignment, operations-owned, stays in `operaciones.script.sql` (out of scope: not identity/role data).

Six other modules reference `usu_id` as an unenforced cross-schema key (`oc.script.sql:usu_id`, `recepciones.script.sql:recep_usu_id`, plus `co_solicitud`, `co_sucu_cargo`, `co_proveedor_usuario`, `co_experto_usuario`, `co_notificacion`, `co_bitacora` inside `operaciones.script.sql` itself). `reports/model-conflicts.md` (from the consolidation change) already flagged a second, drifted copy of the user model — `usuario--inventario-local.model.ts`, wired as `usuarioModelInventarioLocal` — which must be retired as part of this migration rather than reconciled separately.

**Correction (found during `/opsx:apply` task 1.3/1.4 discovery — the paragraph below replaces this design's original, inaccurate claim that this plan "never got a schema or code")**: `saas-platform-foundation`'s `tenant_config`/`users` plan is **already implemented**, in a schema called `ccsuite_maestra` (`Database/maestra.script.sql:388` `tenant_config`, `:411` `users`; models at `layers/database/.../models/{tenantConfig,user}.model.ts`). It is not a stub — real call sites already read/write it:
- `auth-api`'s Authorizer (`authorizer.ts`), Keycloak config (`keycloakConfig.ts`), Google auth (`google.ts`), and a raw-`mysql2` connection in `auth-api/src/lib/db.ts` hardcoded to `database: 'ccsuite_maestra'`.
- `services-api-maestra`'s `config/{sap,auth,theming}` GET/PUT/DELETE endpoints.
- Three services' SAP-integration guards reading `tenant_config.sap_enabled`: `recepcion-api`, `services-api-oc`, `mermas-service` (plus `integracion-api-maestra`).

The existing `users` table there is **auth-credential-focused** (`passwordHash`, `failedAttempts`, `lastFailedAttemptAt`, `lockedUntil`, `resetToken`, `resetTokenExpiresAt`, a flat `role` string, its own `tenantId`) and has no relation to `usu_id` — a different shape than `co_usuarios`'s identity/profile columns (`nombre`, `rut`, `sucursal`, `cargo`), even though both represent "the user." The user has confirmed (see D6): the entire notion of tenant configuration living in `ccsuite_maestra` is invalid going forward, all of it moves into `ccsuite_tenants`, and the old auth-credential `users` table merges into the single `ccsuite_tenants.users` table (extended with those columns) rather than staying a second, separate table.

## Goals / Non-Goals

**Goals:**
- Give the platform one database, `ccsuite_tenants`, that owns `users`, `tenants`, tenant membership, roles, permissions, and per-tenant module enablement — independent of any operational module's schema.
- Support a user belonging to more than one tenant, with an independent role (or set of roles) per tenant membership.
- Support enabling/disabling a module per tenant, where "module" maps 1:1 (or 1:N) to an existing API-group folder in `16-CC_SUITE_SERVICES` (`inventario-api`, `services-api-oc`, `recepcion-api`, `mermas-service`, `services-api-tm`, `servicios-api-ope`).
- Own all per-tenant configuration in `ccsuite_tenants` — including theming and auth-provider selection (`tenant_config`, previously and now invalidly planned for `cc_maestra` in `saas-platform-foundation`) — so no tenant-level setting is split across two databases.
- Preserve `usu_id` as the join key every other module already uses, so `co_solicitud.usu_id`, `oc_*.usu_id`, `recep_usu_id`, etc. keep working as loose (unenforced) references after the move.
- Update every Sequelize model/association/query in `16-CC_SUITE_SERVICES` that currently resolves user/role data from `operaciones`'s local `co_usuarios`/`co_roles`/`co_usuario_rol` to instead resolve it from `ccsuite_tenants`.

**Non-Goals:**
- Provisioning the actual `ccsuite_tenants` database/schema in AWS RDS — an infra action, tracked as a manual follow-up, not part of this change's code/spec artifacts.
- Any change to `co_cargos`, `co_sucursal`, `co_sucu_cargo` (branch/job-title assignment) — these stay operations-owned; only identity/role/permission/module-enablement data moves.
- Any change outside `16-CC_SUITE_SERVICES` (frontend, the other 8 pre-consolidation source repos, `cc-suite-tenant-identity`'s branding rename).
- Implementing the Google/Keycloak/custom auth-provider flows themselves (`flexible-auth` spec's login mechanics) — only `tenant_config`'s *storage location* moves here; the auth flows that read it are unchanged behaviorally.

## Decisions

### D1: `ccsuite_tenants` is a separate MySQL schema on the **same** database instance/host as the existing module schemas, not a separate RDS instance

**Decision**: Model `ccsuite_tenants` as its own database/schema reachable from the same MySQL server the other module schemas already run on, and give Sequelize models in this schema an explicit `schema: 'ccsuite_tenants'` option (Sequelize's cross-schema table reference for MySQL: `` `ccsuite_tenants`.`users` ``) inside the **same** Sequelize connection/`ServiceModel` class used today, rather than opening a second Sequelize connection.

**Why this over a second connection**: Sequelize cannot define a `belongsTo`/`hasMany` association between models registered on two different `Sequelize` instances — that was exactly the problem the consolidation change already hit and solved by merging `ServiceModelOperaciones`/`ServiceModelABDCM`'s secondary connections into the primary one (`reports/model-conflicts.md`). Using one connection with a `schema` option keeps native Sequelize associations (`co_solicitud.belongsTo(usersModel, ...)`) working across the schema boundary, as long as the DB user has grants on both schemas — which is true for same-instance, cross-schema access in MySQL, but not for a genuinely separate instance.

**Alternatives considered**:
- Separate RDS instance for `ccsuite_tenants` → rejected for this change: cleanest isolation, but breaks native Sequelize associations (would require resolving user data via API calls instead of joins, a much larger change to every consuming handler) and adds a second instance to provision/monitor/back up. Revisit only if `ccsuite_tenants` needs independent scaling or stricter access isolation later.
- Keep a second, fully independent Sequelize connection (like the old `ServiceModelOperaciones` pattern) → rejected: reintroduces the exact "cannot associate across connections" limitation this repo's consolidation already paid down.

### D2: Schema shape — tenant-scoped roles, many-to-many user↔tenant membership

**Decision**: 
```
users            (usu_id PK [preserved name/type], usu_nombre, usu_apellido, usu_email, usu_activo, usu_rut, usu_dv, usu_img, usu_telefono, sucu_id, car_id, deleted_at,
                  password_hash, failed_attempts, last_failed_attempt_at, locked_until, reset_token, reset_token_expires_at)  -- last 6 columns merged in from the old ccsuite_maestra.users table (D6); auth-credential fields, not tenant-scoped (a user's login credential is global, tenant membership/role is per tenant_users)
tenants          (tenant_id PK, tenant_nombre, tenant_slug, tenant_activo)
tenant_users     (tenant_user_id PK, tenant_id FK, usu_id FK, tu_activo)         -- one row per (user, tenant) membership
roles            (rol_id PK, tenant_id FK, rol_nombre)                          -- roles are defined per tenant (a tenant can have its own "Admin", "Supervisor", etc.)
tenant_user_roles(tenant_user_id FK, rol_id FK)                                 -- N roles per membership
permissions      (permission_id PK, permission_code, permission_description)    -- fixed platform-level catalog, one row per module-level action
role_permissions (rol_id FK, permission_id FK)
modules          (module_id PK, module_code, module_nombre)                    -- catalog: one row per API group (inventario-api, services-api-oc, ...)
tenant_modules   (tenant_id FK, module_id FK, tm_enabled)                       -- per-tenant enable/disable
tenant_config    (tenant_id FK PK, theme_logo_url, theme_primary_color, theme_secondary_color,
                  auth_provider, auth_keycloak_url, auth_keycloak_realm, auth_keycloak_client_id,
                  auth_google_client_id, sap_b1_config_enc)                     -- 1:1 with tenants; supersedes saas-platform-foundation's cc_maestra plan (see D5)
```
`usu_id` keeps its exact current name/type (`int`/`BIGINT` as already defined in `cousuarios.model.ts`) so every existing cross-schema reference (`co_solicitud.usu_id`, `oc_*.usu_id`, `recep_usu_id`, etc.) needs zero column-level change — only the table it points to moves database.

**Why roles are tenant-scoped, not global**: the request explicitly requires a user to hold different roles per tenant; a single global `roles` catalog shared across tenants would force every tenant into the same role vocabulary (today: only `'Admin'` exists). Tenant-scoped roles let each tenant define its own set while `permissions` stays a single fixed catalog (tied to modules/actions, not tenant-specific), so `role_permissions` is what actually varies per tenant via its own roles.

**Alternatives considered**:
- Global (non-tenant-scoped) roles + a `tenant_user_roles` join carrying `tenant_id` directly → rejected: doesn't allow tenant A and tenant B to have differently-scoped "Admin" roles (same `rol_id` would mean identical permissions for both), which conflicts with independent per-tenant module enablement (a role's permissions should be constrained by what that tenant even has enabled).
- Single `user_tenant_role` table without a separate `tenant_users` membership row → rejected: collapses "is this user a member of this tenant at all" with "what role(s) do they hold," making it impossible to represent an inactive/suspended membership independent of role assignment.

### D3: Migration mechanics — additive-first, drop-after-verification (two-phase)

**Decision**: Phase 1 adds `ccsuite_tenants` and its changesets, including one-time data-migration changesets that copy existing rows: `co_usuarios` → `users`, `co_roles` → `roles` (assigned to a single bootstrap tenant row representing the current, only tenant), `co_usuario_rol` → `tenant_users` + `tenant_user_roles`. These are same-instance cross-schema `INSERT ... SELECT` statements (valid per D1). Phase 1 also updates every Sequelize model/association/query across `16-CC_SUITE_SERVICES` to read from `ccsuite_tenants`, and retires `usuario--inventario-local.model.ts`. Only after Phase 1 is verified (compile + the existing test suite, matching the rigor `cc-suite-services-consolidation` used) does a Phase 2 changeset drop `co_usuarios`/`co_roles`/`co_usuario_rol` from `operaciones.script.sql`. Both phases are captured in `tasks.md`; Phase 2 is not started until Phase 1's verification tasks pass.

**Why two-phase instead of one changeset that drops and recreates atomically**: dropping `co_usuarios` in the same changeset that adds `ccsuite_tenants.users` leaves no window to verify every one of the ~10 cross-referencing queries was actually repointed before the old table disappears — if something was missed, Phase 2 not having run yet means the old table is still there as a safety net.

### D4: Module ↔ API-group enforcement point

**Decision**: `tenant_modules.tm_enabled` is checked at the Lambda Authorizer (already planned to live in `auth-api` per `saas-platform-foundation/design.md`'s addendum on the unified Authorizer) using the `modules.module_code` ↔ API-group mapping recorded in `docs/backend-standards_v2.md`'s project-structure table. A disabled module causes the Authorizer to deny the request before it reaches the target API's handler, rather than each handler checking enablement individually.

**Alternatives considered**: per-handler enablement checks (each API folder queries `tenant_modules` itself) → rejected: duplicates the same check 6+ times, and a handler that forgets the check is a silent gap; centralizing at the Authorizer makes the gate a single, auditable choke point.

### D5: `tenant_config` (theming, auth-provider selection) moves into `ccsuite_tenants`, superseding the `cc_maestra` plan

**Decision**: `saas-platform-foundation/design.md`'s previously-planned `tenant_config` table — originally scoped for `cc_maestra` — is invalid as planned. All per-tenant configuration, not just identity/roles/module-enablement, belongs in `ccsuite_tenants` (see D2's `tenant_config` table). This is a deliberate correction, not just an addition: `cc_maestra` is one operational module among several (per `docs/data-model.md`'s module list) and has no more claim to owning tenant-wide configuration than `operaciones` had to owning `co_usuarios`. The same reasoning that moves user identity out of `operaciones` applies to moving tenant configuration out of `cc_maestra`.

**Consequence for `flexible-auth`**: `cc-auth-service`'s login/JWT flow and the theming endpoint (`GET /config/theming`, `GET /config/auth`) now read `tenant_config` from `ccsuite_tenants` instead of `cc_maestra`. `saas-platform-foundation/specs/flexible-auth/spec.md`'s references to "a `users` table in `cc_maestra`" are likewise superseded — that table is `ccsuite_tenants.users` (D2), not a `cc_maestra` table. A delta spec against `flexible-auth` is required if/when that spec is synced to `openspec/specs/`; this change's own `tenant-identity-store` spec captures the corrected requirement in the meantime.

**Alternatives considered**: Keep `tenant_config` in `cc_maestra`/`ccsuite_maestra` as originally implemented, separate from `ccsuite_tenants` → rejected per explicit user direction: splitting tenant configuration across two databases (identity/roles in `ccsuite_tenants`, theming/auth-provider in `ccsuite_maestra`) recreates the exact fragmentation this proposal exists to eliminate — a service needing "everything about tenant X" would have to query two schemas instead of one.

### D6: Unify the old `ccsuite_maestra.users` (auth-credentials) into the new `ccsuite_tenants.users` (identity), one table not two

**Decision**: Add the old table's auth-credential columns (`password_hash`, `failed_attempts`, `last_failed_attempt_at`, `locked_until`, `reset_token`, `reset_token_expires_at`) directly onto `ccsuite_tenants.users` (D2), keyed by `usu_id`. One `users` row is both "the person" (identity, from `co_usuarios`) and "the login" (credentials, from the old auth-focused table) — a handler reading either concern queries the same row. The old table's flat `role` string column is dropped (not merged): role is now expressed via `tenant_user_roles`, which is strictly more expressive (per-tenant, multiple roles) than a single global string ever was.

**Why one table over two related tables**: since no environment has live data in either table yet (per Non-Goals — no production migration risk), this is a schema-design choice, not a data-reconciliation problem. A single table avoids a permanent 1:1 join every consumer of "the user" would otherwise need, and matches how `auth-api`'s Authorizer already needs both identity (for JWT claims) and credentials (to validate login) in the same request.

**Consuming code that must be rewired** (confirmed by grep, not assumed — rewired in this same change per user direction, not deferred):
- `auth-api/src/api/authorizer/authorizer.ts`, `auth-api/src/api/auth/keycloakConfig.ts`, `auth-api/src/api/auth/google.ts`, `auth-api/src/lib/db.ts` (raw `mysql2` connection hardcoded to `database: 'ccsuite_maestra'` — becomes `ccsuite_tenants`)
- `services-api-maestra/src/api/config/{sap,auth,theming}/{get,put,delete}.ts`
- `recepcion-api/src/api/common/lib/{sap,tenantConfig}.ts`, `recepcion-api/src/api/recepciones/recepcionToSap.ts`
- `services-api-oc/src/api/sap/{tenantConfig,sendToSap}.ts`
- `mermas-service/src/api/registros/{tenantConfig,sendToSAP}.ts`
- `integracion-api-maestra/src/api/maestra/{procesarProductosActualizados,crearIntegracion}.ts`
- Every file's existing `.test.ts` counterpart (confirmed present for most of the above)

**Alternatives considered**: Keep two related tables (`users` for identity, `user_credentials` for auth fields, 1:1 via `usu_id`) → rejected per user direction: cleaner textbook separation, but adds a join every auth check needs, for no real benefit given both concerns already collapse to "one user" in every consumer's mental model (nobody reads credentials without also needing identity, or vice versa, in this codebase's actual usage).

## Risks / Trade-offs

- **[Cross-schema association depends on same-instance placement]** → Mitigation: explicitly documented in D1 and flagged as an infra requirement (Open Questions); if `ccsuite_tenants` is ever provisioned on a separate instance, the Sequelize `schema` option approach breaks and D1 must be revisited before that migration.
- **[Two-phase migration means old and new tables briefly coexist]** → Mitigation: Phase 2's drop is gated on Phase 1's compile/test verification passing, matching the "no live database changes until static verification passes" approach already used in `cc-suite-services-consolidation`.
- **[Retiring `usuario--inventario-local.model.ts` could silently drop the one real behavior difference it had]** → Mitigation: `reports/model-conflicts.md` already documents its exact column/PK-type divergence from the canonical `cousuarios.model.ts`; `tasks.md` includes an explicit task to diff the two before deleting, not just delete on sight.
- **[Tenant-scoped roles increase the row count admins manage — every tenant must define its own roles from scratch]** → Mitigation: seed each new tenant with a default role set (e.g. `Admin`) at tenant-creation time, mirroring today's single `'Admin'` row, cloned per tenant rather than left empty.
- **[`usu_id` as a cross-database soft reference means MySQL cannot enforce referential integrity]** → Mitigation: this is already the project's stated principle for cross-module references (`docs/data-model.md` §"Soft references"); document explicitly in the new schema's changelog comments and revalidate deletion of a `users` row against all consuming modules is either blocked or cascaded intentionally, not left orphaned silently.
- **[Rewiring ~10 already-wired call sites for `tenant_config`/`users` in the same change, not deferred]** → Mitigation: each file was confirmed by grep (D6) before scoping, not assumed; `tasks.md` lists them individually so none is missed silently, and each has an existing `.test.ts` to update alongside it (section 7).
- **[Merging two different "users" concepts (identity + auth-credentials) into one table could hide a real modeling mismatch]** → Mitigation: verified no live data exists in either source table in any environment yet (Non-Goals), so this is purely a schema-design decision now, not a production data-migration risk; if that assumption changes before this ships, D6 must be revisited before merging.

## Migration Plan

1. Create `Database/ccsuite_tenants.script.sql` (new Liquibase changelog) with the D2 schema (including `tenant_config`, per D5), plus a bootstrap changeset inserting the single existing tenant (`tenant_slug = 'nexiacl'`, confirmed by user — the tenant that already exists today).
2. Add the one-time data-migration changesets (D3 Phase 1): `co_usuarios` → `users`, `co_roles` → `roles`, `co_usuario_rol` → `tenant_users`/`tenant_user_roles`, all scoped to the bootstrap tenant.
3. Add `modules` catalog rows (one per existing API group) and `tenant_modules` rows enabling all of them for the bootstrap tenant (day-one behavior unchanged). Seed `tenant_config` for the bootstrap tenant with `auth_provider = 'custom'` as the default (matching `flexible-auth` spec's stated default), leaving theming/Keycloak/Google fields null until configured.
4. Update `layers/database`'s `service.model.ts`: add the `ccsuite_tenants`-schema model definitions (`users` — merging in the old `ccsuite_maestra.users` auth-credential columns per D6 — `tenants`, `tenant_users`, `roles`, `tenant_user_roles`, `permissions`, `role_permissions`, `modules`, `tenant_modules`, `tenant_config`), re-point every association that previously targeted `coUsuarioModel`/`coRolesModel`/`coUsuarioRolModel`, and delete `usuario--inventario-local.model.ts`, `tenantConfig.model.ts`, `user.model.ts` plus their wiring (`tenantConfigCache.ts` updated to point at the new model, not deleted — its caching behavior is unaffected by which schema it reads).
5. Update every consuming API folder's handlers/queries that referenced the old models directly (not just via `service.model.ts` associations) — including the ~10 `tenant_config`/`users` call sites enumerated in D6, not just the `usu_id`-referencing ones.
6. Compile + run existing test suite across `layers` and the affected API folders (same verification bar as `cc-suite-services-consolidation`'s tasks 9-10).
7. Once verified, add the Phase 2 changesets: `operaciones.script.sql` dropping `co_usuarios`/`co_roles`/`co_usuario_rol`, and `maestra.script.sql` dropping `tenant_config`/`users`.
8. Rollback strategy: Phase 1 changesets are additive only (nothing dropped) — rollback is "don't run Phase 2." If Phase 2 has already run and needs reverting, re-run the Phase 1 migration changesets' inverse (re-`INSERT ... SELECT` from `ccsuite_tenants` back into recreated `operaciones` tables) before restoring old model wiring from git history.

## Open Questions

- ~~What is the bootstrap tenant's identifier/slug?~~ Resolved: `nexiacl`, confirmed by user.
- ~~Does `ccsuite_tenants` get provisioned on the same MySQL instance as the other module schemas?~~ Resolved: yes, same instance — user confirmed this is the intended deployment target, validating D1's `schema`-option approach. Formal sign-off with the infra team on the actual RDS provisioning is still an outstanding action item before Phase 1 deploys to any environment (tracked as an infra follow-up, not a design blocker).
- ~~How does this relate to `saas-platform-foundation`'s previously-planned `tenant_config` table in `cc_maestra`?~~ Resolved: that plan is invalid; `tenant_config` is now part of this proposal's `ccsuite_tenants` schema (D2, D5), not `cc_maestra`.
- Exact catalog of `permissions` rows (module-level actions) — this design assumes a `modules` ↔ `permissions` relationship exists but the concrete list of permission codes per module needs to be enumerated from each API group's actual endpoints, which is implementation detail for `tasks.md`, not a design-level blocker.
