## ADDED Requirements

### Requirement: Modules catalog maps to API groups
The system SHALL maintain a `modules` catalog in `ccsuite_tenants`, where each row corresponds to one existing API group in `16-CC_SUITE_SERVICES` (e.g. `inventario-api`, `services-api-oc`, `recepcion-api`, `mermas-service`, `services-api-tm`, `servicios-api-ope`).

#### Scenario: Every deployed API group has a corresponding module row
- **WHEN** a new API group is added to `16-CC_SUITE_SERVICES`
- **THEN** a corresponding `modules` row SHALL be created before that API group can be gated per tenant

---

### Requirement: Per-tenant module enablement
The system SHALL record, per tenant, whether each module is enabled via `tenant_modules.tm_enabled`.

#### Scenario: Tenant has a module disabled
- **WHEN** `tenant_modules` has `tm_enabled = false` for `(tenant_id = A, module_id = inventario-api)`
- **THEN** tenant A's users SHALL NOT be able to invoke any endpoint belonging to the `inventario-api` module

#### Scenario: Tenant has a module enabled
- **WHEN** `tenant_modules` has `tm_enabled = true` for `(tenant_id = A, module_id = inventario-api)`
- **THEN** tenant A's users with the appropriate role/permission can invoke `inventario-api` endpoints normally

#### Scenario: New tenant defaults to all modules enabled
- **WHEN** a new tenant is created
- **THEN** the system SHALL create one `tenant_modules` row per existing `modules` catalog entry, defaulted to `tm_enabled = true`, unless explicitly configured otherwise at creation time

---

### Requirement: Module gate enforced at the Authorizer, not per-handler
The system SHALL enforce `tenant_modules.tm_enabled` at the shared Lambda Authorizer, before a request reaches any individual API group's handler.

#### Scenario: Disabled-module request rejected before reaching the handler
- **WHEN** a request targets an endpoint belonging to a module disabled for the requesting tenant
- **THEN** the Authorizer denies the request (does not invoke the target Lambda handler) and the caller receives an authorization failure, not a handler-level error

#### Scenario: No per-handler duplicate enablement check required
- **WHEN** a request reaches an API group's handler
- **THEN** the handler MAY assume the module was already confirmed enabled for the tenant by the Authorizer and SHALL NOT need to re-query `tenant_modules` itself
