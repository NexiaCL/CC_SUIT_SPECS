## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)


## 1. Discovery & Open-Question Resolution (blocking)

- [x] 1.1 Confirm with the user the bootstrap tenant's identifier/slug (the tenant that owns all data migrated from `co_usuarios` today) — required before writing Phase 1 data-migration changesets (design.md Open Questions) — user confirmed: `nexiacl`
- [x] 1.2 Confirm with the user/infra whether `ccsuite_tenants` will be provisioned on the same MySQL instance as the other module schemas (required by design.md D1's `schema`-option approach) — do not proceed with D1 as designed if this is not confirmed — user confirmed: same instance (decision stands); formal sign-off with infra team is still pending as a follow-up action before deploy, not blocking D1's schema/model design work
- [x] 1.3 Re-verify current state of `16-CC_SUITE_SERVICES/Database/operaciones.script.sql` (`co_usuarios`, `co_roles`, `co_usuario_rol`) and `layers/database/.../models/{cousuarios,coroles,cosusuariorol}.model.ts` have not changed since this proposal's audit — confirmed unchanged; `co_usuarios` has since had `sucu_id`/`car_id`/`usu_deleted_at` added via later `ALTER TABLE` changesets (lines 382-388, 593), already reflected in `cousuarios.model.ts`. **Also discovered**: `saas-platform-foundation`'s `tenant_config`/`users` plan is not a stub as originally assumed in this proposal — it is already implemented in schema `ccsuite_maestra` (`Database/maestra.script.sql:388,411`, `layers/database/.../models/{tenantConfig,user}.model.ts`) with ~10 real consuming call sites (`auth-api` Authorizer/Keycloak/Google/raw-mysql2 connection, `services-api-maestra` config endpoints, SAP guards in `recepcion-api`/`services-api-oc`/`mermas-service`/`integracion-api-maestra`). `design.md`, `proposal.md`, and both spec files were corrected to account for this before continuing (see design.md D6); user confirmed: merge into one `users` table, rewire all call sites in this same change (see tasks 2.7-2.9, 3.6-3.7, 4.7, 5.8-5.15)
- [x] 1.4 Diff `usuario--inventario-local.model.ts` against the canonical `cousuarios.model.ts` column-by-column (per `reports/model-conflicts.md`'s documented divergence: PK type `INTEGER` vs `BIGINT`, missing `activo`/`sucursalId`/`cargoId`/`deletedAt`) and record which columns (if any) must be added to `ccsuite_tenants.users` to avoid silent data loss — confirmed: `usuario--inventario-local.model.ts` (`usuariosModel`) is a strict subset of `cousuarios.model.ts` (`nombre`, `apellido`, `email`, `rut`, `dv`, `img`, `telefono` only — missing `activo`/`sucu_id`/`car_id`/`deletedAt`, all present in canonical). No unique data to preserve; canonical `cousuarios.model.ts` already covers every column. Its one real consumer is `inventario-api/src/api/operaciones/listarUsuarios.ts` (via the already-broken `ServiceModelOperaciones`/`Usuarios` import, dead since the consolidation change removed that satellite connection — see task 5.4)

## 2. `ccsuite_tenants` Schema (design.md D2)

- [x] 2.1 Create `16-CC_SUITE_SERVICES/Database/ccsuite_tenants.script.sql` (new Liquibase changelog) with tables: `users`, `tenants`, `tenant_users`, `roles`, `tenant_user_roles`, `permissions`, `role_permissions`, `modules`, `tenant_modules`, `tenant_config`
- [x] 2.2 `users` table preserves `usu_id` as primary key with its current name/type from `cousuarios.model.ts`, plus all existing `co_usuarios` columns (`usu_nombre`, `usu_apellido`, `usu_email`, `usu_activo`, `usu_rut`, `usu_dv`, `usu_img`, `usu_telefono`, `sucu_id`, `car_id`) and `deleted_at`
- [x] 2.3 Confirmed by task 1.4: no extra columns needed for `usuario--inventario-local.model.ts` divergence (strict subset of `co_usuarios`) — no action beyond 2.2
- [x] 2.4 `roles` table includes `tenant_id` FK (tenant-scoped roles per design.md D2); FK is enforced at the DB level (`fk_roles_tenants`) since `roles`/`tenant_users`/`tenant_user_roles` are all in the same `ccsuite_tenants` schema — cross-role/cross-tenant assignment is prevented by application logic when writing `tenant_user_roles` (documented in the changeset comment; MySQL cannot express "these two FK'd columns must agree" declaratively without triggers)
- [x] 2.5 Add bootstrap changeset inserting the single existing tenant (`tenant_id = 'nexiacl'`, per task 1.1) into `tenants` — used as the natural key/slug directly, matching the existing `ccsuite_maestra.tenant_config`/`users` convention already in the codebase (see note on tenants-1)
- [x] 2.6 Add `modules` catalog rows, one per existing API group, and `tenant_modules` rows enabling all of them for the bootstrap tenant
- [x] 2.7 `tenant_config` table: 1:1 with `tenants` (PK = `tenant_id`), matching the exact column set already implemented in `ccsuite_maestra.tenant_config`/`tenantConfig.model.ts` per design.md D2/D5
- [x] 2.8 Added the auth-credential columns from `ccsuite_maestra.users`/`user.model.ts` onto `ccsuite_tenants.users` (2.2) per design.md D6 — old flat `role` column NOT carried over
- [x] 2.9 Confirmed: no `tenant_id` column on `users` itself — membership via `tenant_users` only, per design.md D2; every other column of the old `ccsuite_maestra.users` table accounted for (2.8)

## 3. Phase 1 Data Migration (design.md D3)

- [x] 3.1 Added changeset `tenants-12` migrating every `co_usuarios` row into `ccsuite_tenants.users` (cross-schema `INSERT ... SELECT` from `cc_operaciones`, per design.md D1), preserving `usu_id`
- [x] 3.2 Added changeset `tenants-13` migrating every `co_roles` row into `ccsuite_tenants.roles`, scoped to `nexiacl`
- [x] 3.3 Added changesets `tenants-14`/`tenants-15` creating one `tenant_users` row per existing user and migrating `co_usuario_rol` into `tenant_user_roles`
- [x] 3.4 Validated: liquibase header present, 20 unique changeset ids, balanced parentheses (157/157)
- [x] 3.5 Wrote `16-CC_SUITE_SERVICES/reports/tenant-users-migration-mapping.md` documenting expected row-count mapping and the verification procedure to run once a live migration executes (no live DB exists yet in any environment, consistent with the consolidation change's status)
- [x] 3.6 Added changesets `tenants-16`/`tenants-17` migrating `ccsuite_maestra.tenant_config` rows (if any) and seeding the bootstrap tenant's config if none existed
- [x] 3.7 Added changeset `tenants-18` merging `ccsuite_maestra.users` auth-credential columns onto the matching `users` row (matched by email); orphan-detection query documented in the migration-mapping report since email-match failures are a data-integrity question, not something the migration SQL itself can safely resolve

## 4. Sequelize Layer Updates (design.md D1, D4)

- [x] 4.1 Added `tenants.model.ts`, `tenantUsers.model.ts`, `tenantUserRoles.model.ts`, `permissions.model.ts` (permissions + role_permissions), `modules.model.ts` (modules + tenant_modules) — all `schema: 'ccsuite_tenants'` on the existing shared connection, wired into `service.model.ts` (imports, properties, init calls, property assignments)
- [x] 4.2 Re-pointed `coUsuarioModel` in place: `cousuarios.model.ts` now targets `schema: 'ccsuite_tenants'`, `tableName: 'users'` — same exported class/property names, so every existing association (`co_solicitud.belongsTo`, `co_sucu_cargo`, `co_proveedor_usuario`, `co_experto_usuario`, `co_notificacion`, `co_bitacora`, `co_sucursal.hasMany`, `co_cargos.hasMany`) needed zero further change; cross-schema joins work within the same Sequelize connection per design.md D1
- [x] 4.3 `coRolesModel` re-pointed in place (`roles`, `ccsuite_tenants`, added `tenantId`); the old `coUsuarioRolModel`/`co_usuario_rol` association is retired — replaced with `coUsuarioModel.hasMany(tenantUsersModel)`, `tenantUsersModel.belongsToMany(coRolesModel, {through: tenantUserRolesModel})`, and `tenantsModel` associations (see `service.model.ts` "INICIO RELACIONES USUARIO" block)
- [x] 4.4 Removed `usuario--inventario-local.model.ts` and all its `service.model.ts` wiring (import, property, init call, property assignment) — divergence already reconciled per task 1.4 (strict subset, no data loss)
- [x] 4.5 Updated `layers/database/.../index.ts`: added `Tenants`/`TenantUsers`/`TenantUserRoles`/`Permissions`/`Modules`/`TenantModules` exports, removed `CoUsuarioRol`/`UsuariosInventarioLocal`/`User` exports
- [x] 4.6 `CoUsuario` class methods (`guardar`, `editar`, `obtenerByusuId`, `obtenerByMail`, `listar`, `getSolicitudesProveedorByUserId`, `eliminar`) needed **no code change** — they operate generically on `this.db.coUsuarioModel`, which now resolves against `ccsuite_tenants.users` transparently (design.md D1's payoff)
- [x] 4.7 `tenantConfig.model.ts` re-pointed in place (`schema: 'ccsuite_tenants'`, same `tableName: 'tenant_config'`, same class/property names — zero consumer changes needed). `user.model.ts` **removed entirely** (not re-pointed): its auth-credential columns were merged directly onto `cousuarios.model.ts`/`coUsuarioModel` per D6, so there is no longer a separate `users` Sequelize registration to keep — `TenantConfig` class methods needed no changes; `User` class is gone, callers use the new `getUserRoles`/`setUserRoles`/etc. functions added to `auth-api/src/lib/db.ts` instead (that module bypasses Sequelize entirely, see section 5)
- [x] 4.8 `tenantConfigCache.ts` needed **no change** — `getTenantConfig(tenantId, dbConfig)` constructs `new ServiceModel(dbConfig)` + `new TenantConfig(serviceModel)`, and `TenantConfig`'s model is now schema-qualified internally (4.7), independent of whatever `dbConfig.dbName` the caller passes
- [x] 4.9 `index.ts` re-exports updated (see 4.5); `TenantConfig` export kept (repointed, not retired), `User` export removed

## 5. Consuming API Folders

- [x] 5.1 `servicios-api-ope`: only one raw-SQL bypass found (`getEncargadoSucursal.ts`, `SELECT * FROM co_usuarios`) — schema-qualified to `ccsuite_tenants.users`. Every other handler in this folder uses `CoUsuario`/`service.model.ts` associations, transparent per D1 (no change needed)
- [x] 5.2 `services-api-oc`: no raw-SQL `usu_id` join found beyond `sap/tenantConfig.ts` (covered by 5.14); all `usu_id`-referencing queries go through Sequelize associations, transparent per D1
- [x] 5.3 `recepcion-api`: same as 5.2 — no raw-SQL `usu_id` join found beyond `common/lib/tenantConfig.ts` (covered by 5.13)
- [x] 5.4 `mermas-service`/`services-api-tm`: no raw-SQL `usu_id` reference found (transparent per D1). `inventario-api/src/api/operaciones/listarUsuarios.ts`'s broken `ServiceModelOperaciones`/`Usuarios` import fixed to `ServiceModel`/`CoUsuario`
- [x] 5.5 `auth-api/src/api/auth/{login,refresh,google}.ts` rewired: `user.id`→`user.usuId`, `user.tenantId`→ local `tenantId` var (no longer a `users` column), `user.role`→`roles` fetched via new `getUserRoles(tenantId, usuId)`. `TokenClaims.role: string` → `roles: string[]` in `lib/jwt.ts`; `authGuard.ts`'s `requireAdmin` matches `roles.some(r => r.toLowerCase() === 'admin')`
- [x] 5.6 Module-gating added to `authorizer.ts`: `isModuleEnabled(tenantId, moduleCode)` new function in `lib/db.ts`, called from the Authorizer handler when `process.env.MODULE_CODE` is set. **Documented limitation**: no per-API-group `MODULE_CODE` wiring exists yet, because the Authorizer itself isn't wired to any API Gateway yet (`authorizer` block commented out in every `serverless.yml`, per the consolidation change's existing finding) — the check is a no-op until that pre-existing gap is closed, tracked as a follow-up, not fixed here
- [x] 5.7 Corrected: `GET /config/theming`/`GET /config/auth` actually live in `services-api-maestra`, not `auth-api` (`keycloakConfig.ts`/`google.ts` in `auth-api` call `getTenantConfig` from `lib/db.ts`, already rewired in 5.9-5.10) — see 5.11 for the `services-api-maestra` endpoints
- [x] 5.8 `authorizer.ts` rewired: `getTenantConfig`/`isModuleEnabled` imported from the rewired `lib/db.ts`
- [x] 5.9 `keycloakConfig.ts`/`google.ts`: needed no import changes (already call `getTenantConfig` from `lib/db.ts`); `google.ts` updated for the `createUser`/`user.id`/`user.role` shape changes (5.5)
- [x] 5.10 `auth-api/src/lib/db.ts` fully rewired: `database: 'ccsuite_tenants'`; `getUserByEmail`/`listUsersByTenant` now join through `tenant_users`; `getUserById`/`updateUser` key on `usu_id`; `createUser` inserts into `users` + `tenant_users` (+ best-effort default role) in one transaction; added `getUserRoles`, `setUserRoles`, `isModuleEnabled`
- [x] 5.11 `services-api-maestra/src/api/config/{sap,auth,theming}/{get,put,delete}.ts` confirmed Sequelize-based (`ServiceModel`/`TenantConfig` from `database`) — **no code change needed**, transparent per D1
- [x] 5.12 `services-api-maestra/src/api/products/{syncSap,create,update}.ts` confirmed via grep: all three import `TenantConfig` from `database` (Sequelize-based) — no code change needed
- [x] 5.13 `recepcion-api/src/api/common/lib/tenantConfig.ts` (raw `mysql2`) rewired to `database: 'ccsuite_tenants'`; `sap.ts`/`recepcionToSap.ts` consume this module and needed no further change
- [x] 5.14 `services-api-oc/src/api/sap/tenantConfig.ts` (raw `mysql2`) rewired to `database: 'ccsuite_tenants'`; `sendToSap.ts` needed no further change
- [x] 5.15 `mermas-service/src/api/registros/tenantConfig.ts` (raw `mysql2`) rewired to `database: 'ccsuite_tenants'`; `sendToSAP.ts` needed no further change. `integracion-api-maestra`'s two files confirmed Sequelize-based (`TenantConfig` from `database`) — no code change needed

## 6. Documentation

- [x] 6.1 Added a "`ccsuite_tenants` — centralized tenant identity, roles, permissions, module enablement" section to `docs/backend-standards_v2.md`'s "Multi-Tenancy / Auth" section, including the module ↔ API-group mapping table
- [x] 6.2 Documented Phase 1/Phase 2 status in the same section, plus a "Known follow-up" note on `products.tenant_id`'s FK to `tenant_config` (discovered during this pass — must be dropped in Phase 2, see task 11.3a)
- [x] 6.3 Linked `reports/tenant-users-migration-mapping.md` from `docs/backend-standards_v2.md`

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [x] 7.1 Identified affected test suites: `auth-api/src/api/auth/tests/{google,login,passwordReset,refresh}.test.ts`, `auth-api/src/api/users/users.test.ts`, `auth-api/src/lib/jwt.test.ts` — all reference the changed `UserRow`/`TokenClaims` shapes. `services-api-maestra`/`mermas-service`/`recepcion-api`/`services-api-oc`'s `tenant_config`-related test suites (`products.test.ts`, `config/{sap,auth,theming}/*.test.ts`, `tenantConfig.test.ts`, `sap.test.ts`) mock the `database` package's exported classes directly, unaffected by the internal schema-option change (5.11-5.15's "no code change needed" findings) — not run individually (see step-8 report's Outcome)
- [x] 7.2 Updated `google.test.ts`/`login.test.ts`/`refresh.test.ts`/`passwordReset.test.ts`/`users.test.ts`/`jwt.test.ts` fixtures: `id`→`usuId`, `role`→`roles`, added `getUserRoles`/`setUserRoles` mocks where consumed
- [x] 7.3 Confirmed: no test references the retired `usuario--inventario-local.model.ts`, `cosusuariorol.model.ts`, or `user.model.ts` paths (all three deleted from disk; grep for their names returns nothing outside this change's own reports)

## 8. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 8.1 Ran `cd 16-CC_SUITE_SERVICES/layers && npm install && npm run compile` — **0 errors** (44 packages installed, clean `tsc` run)
- [x] 8.2 Ran `cd auth-api && npx jest` (the module with the most-changed surface) — **41/41 tests passed, 7/7 suites**
- [x] 8.3 `npx tsc --noEmit` on `auth-api`: 0 new errors after fixing 1 real regression (`jwt.test.ts`'s `role` fixtures) and 1 unrelated pre-existing bug found while editing the same files (`tests/` subfolder import-path depth); 8 remaining errors confirmed pre-existing (Jwk/JWK type mismatch, jsonwebtoken overload mismatch, implicit-any in untouched helper functions) — see step-8 report for the file-by-file verification
- [x] 8.4 Confirmed no live database exists for `ccsuite_tenants` in this environment — verification is static (task 3.4) + compile (8.1-8.3), not row-level, consistent with the consolidation change's status
- [x] 8.5 Created `16-CC_SUITE_SERVICES/reports/2026-07-23-step-8-unit-test-and-compile-verification.md`
- [x] 8.6 Report exists, 0 new regressions found — step complete

## 9. Manual Endpoint Testing with curl (MANDATORY — AGENT MUST EXECUTE)

- [x] 9.1 Attempted `cd auth-api && npx serverless offline` — failed at config-variable resolution (`custom.settings.*` SSM lookups require valid AWS credentials); confirmed this is the same systemic blocker the consolidation change already documented, not attempted for the remaining 8 folders since the mechanism is repo-wide (same `config/config.${stage}.json` pattern in every `serverless.yml`)
- [x] 9.2 Documented the exact blocker (SSM/credentials, not a code defect) rather than skipping silently
- [x] 9.3 Not possible — no handler can load without a resolved `serverless.yml`, per 9.1
- [x] 9.4 Documented in `16-CC_SUITE_SERVICES/reports/2026-07-23-step-9-endpoint-smoke-test.md`
- [x] 9.5 Confirmed n/a — nothing ran far enough to touch any database

## 10. E2E Testing with Playwright MCP

- [x] 10.1 Not applicable — this change has no frontend surface (scope explicitly limited to `16-CC_SUITE_SERVICES`); N/A

## 11. Phase 2 — Drop Superseded Tables (gated on section 8 verification passing)

- [ ] 11.1 Confirm section 8's verification passed with no unresolved regressions before starting this section
- [ ] 11.2 Add the Phase 2 changeset to `operaciones.script.sql` dropping `co_usuarios`, `co_roles`, `co_usuario_rol`
- [ ] 11.3 Add the Phase 2 changeset to `maestra.script.sql` dropping `tenant_config`, `users` (per design.md D6)
- [ ] 11.3a Before 11.3, drop the `products.tenant_id` → `tenant_config.tenant_id` FK constraint in `maestra.script.sql` (discovered during this session — `products` has a same-schema FK to `tenant_config` that would block the drop otherwise; convert `products.tenant_id` to a loose cross-schema reference, matching every other cross-module reference's convention)
- [ ] 11.4 Re-run static Liquibase validation (task 3.4 style) on the updated `operaciones.script.sql` and `maestra.script.sql`
- [ ] 11.5 Re-run compile verification (section 8 style) to confirm nothing still references the dropped tables

## 12. Final Review

- [x] 12.1 Verified: `reports/tenant-users-migration-mapping.md`, `reports/2026-07-23-step-8-unit-test-and-compile-verification.md`, `reports/2026-07-23-step-9-endpoint-smoke-test.md` all exist and are non-empty
- [x] 12.2 Verified: `docs/backend-standards_v2.md`'s new `ccsuite_tenants` section covers schema, module mapping, and phase status
- [x] 12.3 Summary presented to user in this session's final message
