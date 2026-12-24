## ADDED Requirements

### Requirement: Centralized user identity independent of operational modules
The system SHALL store user identity (`users`) in the `ccsuite_tenants` database, independent of any operational module's schema (`operaciones`, `maestra`, `oc`, `recepciones`, `mermas`, `traslado_mercancia`, `inventario`). No operational module SHALL own the canonical user record.

#### Scenario: Resolving a user by primary key from any module
- **WHEN** an operational module's handler needs to resolve user details for a given `usu_id`
- **THEN** it reads from the `ccsuite_tenants.users` model (via the shared Sequelize connection with the `ccsuite_tenants` schema option), not from any operational module's local user table

#### Scenario: Operational modules keep referencing `usu_id` without a local user table
- **WHEN** an operational table such as `co_solicitud` or `oc_orden_compra` stores a `usu_id` column
- **THEN** the value is a loose reference to `ccsuite_tenants.users.usu_id`, enforced at the application level, not as a MySQL foreign key constraint across schemas

---

### Requirement: A user can belong to more than one tenant
The system SHALL allow one `users` row to be associated with zero, one, or multiple `tenants` rows via a `tenant_users` membership record.

#### Scenario: User with memberships in two tenants
- **WHEN** a user has a `tenant_users` row for `tenant_id = A` and another for `tenant_id = B`
- **THEN** the user can authenticate against either tenant context and the system resolves a distinct set of roles for each

#### Scenario: New user has no tenant membership yet
- **WHEN** a `users` row exists with zero `tenant_users` rows
- **THEN** the user SHALL NOT be able to access any tenant-scoped API until at least one `tenant_users` membership is created

---

### Requirement: Roles are defined per tenant
The system SHALL scope every `roles` row to exactly one `tenant_id`. A role defined for one tenant SHALL NOT apply to another tenant, even if the role name is identical.

#### Scenario: Two tenants each have their own "Admin" role
- **WHEN** tenant A and tenant B both define a role named `Admin`
- **THEN** each is a distinct `roles` row (distinct `rol_id`) with its own `role_permissions` set

#### Scenario: A tenant membership holds one or more roles
- **WHEN** a `tenant_users` row is created for a user in a tenant
- **THEN** it is linked to one or more `roles` rows (via `tenant_user_roles`), all of which SHALL belong to that same `tenant_id`

#### Scenario: Assigning a role from a different tenant is rejected
- **WHEN** an attempt is made to link a `tenant_users` row to a `roles` row whose `tenant_id` does not match the membership's `tenant_id`
- **THEN** the system SHALL reject the assignment

---

### Requirement: A single `users` table holds both identity and auth credentials
The system SHALL store both a user's identity/profile fields (name, email, RUT, phone) and their auth-credential fields (password hash, failed-attempt tracking, lockout, reset token) on the same `ccsuite_tenants.users` row, keyed by `usu_id`. No separate `users` table SHALL exist in `ccsuite_maestra` or any other schema.

#### Scenario: Authorizer reads identity and credentials from one row
- **WHEN** `auth-api`'s Authorizer needs both a user's identity (for JWT claims) and their credential state (to validate login)
- **THEN** both are read from the single `ccsuite_tenants.users` row for that `usu_id`, not from two separate tables

#### Scenario: Old `ccsuite_maestra.users` table is retired
- **WHEN** this change is implemented
- **THEN** no `users` table SHALL exist in `ccsuite_maestra`'s schema — its auth-credential columns are merged into `ccsuite_tenants.users`, and its flat `role` string column is not carried over (replaced by `tenant_user_roles`)

---

### Requirement: Per-tenant configuration (theming, auth provider) lives in `ccsuite_tenants`
The system SHALL store each tenant's configuration — theming (logo, colors), auth-provider selection/params (`keycloak`, `google`, or `custom`), and SAP B1 connection config — in `ccsuite_tenants.tenant_config`, one row per tenant. No tenant configuration SHALL be stored in `ccsuite_maestra` or any other operational module's schema.

#### Scenario: Tenant config resolved from `ccsuite_tenants`
- **WHEN** `auth-api`'s Authorizer/Keycloak/Google config, `services-api-maestra`'s `config/*` endpoints, or any SAP-integration guard needs a tenant's configuration
- **THEN** it reads `ccsuite_tenants.tenant_config` for that `tenant_id`, not the `ccsuite_maestra.tenant_config` table it previously used

#### Scenario: Previously-implemented `ccsuite_maestra.tenant_config` is retired
- **WHEN** this change is implemented
- **THEN** no `tenant_config` table SHALL exist in `ccsuite_maestra`'s schema — the already-built `saas-platform-foundation` implementation there is superseded, not left running alongside the new one

---

### Requirement: Permissions are a fixed platform-level catalog
The system SHALL maintain `permissions` as a catalog independent of any tenant, where each row represents one module-level action. Tenant-specific behavior SHALL be expressed only through which permissions a tenant's roles are granted (`role_permissions`), not by tenants defining their own permission codes.

#### Scenario: Same permission code usable by any tenant's role
- **WHEN** tenant A's `Admin` role and tenant B's `Supervisor` role both need the same underlying action (e.g. "approve purchase order")
- **THEN** both roles reference the same `permissions.permission_code` row via their own `role_permissions` entries
