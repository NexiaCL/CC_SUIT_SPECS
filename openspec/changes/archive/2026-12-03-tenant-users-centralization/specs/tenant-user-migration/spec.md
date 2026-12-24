## ADDED Requirements

### Requirement: Existing `co_usuarios`/`co_roles`/`co_usuario_rol` data migrates without loss
The system SHALL migrate every existing row in `operaciones.script.sql`'s `co_usuarios`, `co_roles`, and `co_usuario_rol` tables into `ccsuite_tenants.users`, `ccsuite_tenants.roles`, and `ccsuite_tenants.tenant_users`/`tenant_user_roles` respectively, preserving all column values, assigned to a single bootstrap tenant representing the platform's current (only) tenant.

#### Scenario: Every existing user is present in the new `users` table after migration
- **WHEN** the migration changesets run
- **THEN** every row previously in `co_usuarios` exists in `ccsuite_tenants.users` with the same `usu_id` and equivalent column values

#### Scenario: Every existing user retains their prior role via the bootstrap tenant
- **WHEN** the migration changesets run
- **THEN** every user who had a `co_usuario_rol` row is linked, through a `tenant_users` row scoped to the bootstrap tenant, to an equivalent `roles` row via `tenant_user_roles`

---

### Requirement: Cross-module `usu_id` references remain valid after migration
The system SHALL ensure every existing cross-module reference to `usu_id` (`co_solicitud.usu_id`, `co_sucu_cargo.usu_id`, `co_proveedor_usuario.usu_id`, `co_experto_usuario.usu_id`, `co_notificacion.usu_id`, `co_bitacora.usu_id`, `oc_*.usu_id`, `recepciones.recep_usu_id`) continues to resolve to a valid `ccsuite_tenants.users` row after `co_usuarios` is retired.

#### Scenario: Existing solicitud still resolves its requester after migration
- **WHEN** a `co_solicitud` row with a given `usu_id` is queried and its `solicitante` association is included
- **THEN** the system SHALL resolve the associated `ccsuite_tenants.users` row with the same `usu_id`, returning the same user details as before the migration

---

### Requirement: `ccsuite_maestra`'s `tenant_config`/`users` tables merge into `ccsuite_tenants` without loss
The system SHALL merge the already-implemented `ccsuite_maestra.tenant_config` and `ccsuite_maestra.users` tables into `ccsuite_tenants.tenant_config` and `ccsuite_tenants.users` respectively, preserving all existing columns (the `users` merge additionally folds identity data from `co_usuarios`, per the sibling requirement above, into the same target row set).

#### Scenario: Auth-credential columns present after merge
- **WHEN** the migration changesets run
- **THEN** `ccsuite_tenants.users` has all of `ccsuite_maestra.users`'s auth-credential columns (`password_hash`, `failed_attempts`, `last_failed_attempt_at`, `locked_until`, `reset_token`, `reset_token_expires_at`)

#### Scenario: All ~10 consuming call sites rewired, not left reading the old schema
- **WHEN** the migration is complete
- **THEN** no file in `auth-api`, `services-api-maestra`, `recepcion-api`, `services-api-oc`, `mermas-service`, or `integracion-api-maestra` SHALL read or write `ccsuite_maestra.tenant_config` or `ccsuite_maestra.users`

---

### Requirement: Old user tables are dropped only after verification (two-phase migration)
The system SHALL NOT drop `co_usuarios`, `co_roles`, or `co_usuario_rol` from `operaciones.script.sql`, nor `tenant_config`/`users` from `maestra.script.sql`, until the corresponding Sequelize model/association/query updates across `16-CC_SUITE_SERVICES` have been implemented and verified (compile + existing test suite passing).

#### Scenario: Phase 1 completes without dropping old tables
- **WHEN** the `ccsuite_tenants` schema, data migration, and Sequelize model updates are implemented
- **THEN** `co_usuarios`, `co_roles`, `co_usuario_rol` (in `operaciones.script.sql`) and `tenant_config`, `users` (in `maestra.script.sql`) still exist, unchanged, until Phase 2 is explicitly executed

#### Scenario: Phase 2 drop only runs after Phase 1 verification passes
- **WHEN** Phase 1's compile and test verification has not yet passed
- **THEN** the Phase 2 changesets dropping the old tables SHALL NOT be applied

---

### Requirement: Retire the drifted secondary user model
The system SHALL remove `usuario--inventario-local.model.ts` (`usuarioModelInventarioLocal`) and its wiring in `service.model.ts`, after diffing its columns/PK type against the canonical `cousuarios.model.ts` per `reports/model-conflicts.md`'s documented divergence, so that no code path reads user data from a second, drifted model once `ccsuite_tenants.users` is in place.

#### Scenario: Diverging columns are reconciled, not silently dropped
- **WHEN** `usuario--inventario-local.model.ts` has columns not present in the canonical `cousuarios.model.ts` (or a different primary-key type)
- **THEN** the divergence is documented and explicitly resolved (either added to `ccsuite_tenants.users` or confirmed unused) before the model file is deleted

#### Scenario: No remaining reference to the retired secondary model
- **WHEN** the migration is complete
- **THEN** no `service.model.ts` property or handler query references `usuarioModelInventarioLocal`
