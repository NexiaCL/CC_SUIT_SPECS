# platform-access-control Specification

## Purpose
TBD - created by archiving change pos-admin-tenant-lifecycle. Update Purpose after archive.
## Requirements
### Requirement: Staff roles and permissions
The unit SHALL authorise every `/platform/*` call from the staff token's roles using the permission
matrix of design D4 and SHALL reject missing, expired or wrongly signed tokens with 401.

#### Scenario: Only sales creates tenants
- **WHEN** a staff member with role `support` posts to `POST /platform/tenants`
- **THEN** the response SHALL be 403 `FORBIDDEN` and no tenant or audit record of creation SHALL exist

#### Scenario: Sales creates
- **WHEN** a staff member with role `sales` posts a valid tenant
- **THEN** the response SHALL be 201

#### Scenario: No token
- **WHEN** a `/platform/*` call has no bearer token
- **THEN** the response SHALL be 401

#### Scenario: Expired token
- **WHEN** a staff token is used 901 s after issue
- **THEN** the response SHALL be 401

#### Scenario: Auditor is read-only
- **WHEN** a `vendor_auditor` tries `POST /platform/tenants`, an entitlement edit or a decision
- **THEN** each SHALL return 403 and `GET /platform/tenants` and `GET /platform/audit` SHALL succeed

#### Scenario: Platform role never grants a tenant role
- **WHEN** a staff token is used on `/tenant/self`
- **THEN** the response SHALL be 401 or 403

### Requirement: Platform staff management and bootstrap
The unit SHALL create the first staff user through a one-time bootstrap command that refuses to run
when any staff user exists, and SHALL let staff holding `platform_user.manage` create further staff
with at least one role.

#### Scenario: Bootstrap on empty
- **WHEN** the bootstrap command runs on an empty `platform_user` table with a password from the environment
- **THEN** one user with role `security` SHALL exist, an audit record `platform_user.bootstrapped` SHALL exist, and the password SHALL not appear in any output

#### Scenario: Bootstrap refused
- **WHEN** a staff user already exists
- **THEN** the command SHALL exit non-zero without changing data

#### Scenario: Create staff
- **WHEN** `carla` creates user `ben` with role `support`
- **THEN** the response SHALL be 201 and `ben` SHALL be able to sign in

#### Scenario: Unknown role
- **WHEN** the role is `owner`
- **THEN** the response SHALL be 422

#### Scenario: Sales cannot create staff
- **WHEN** `ana` posts to `/platform/users`
- **THEN** the response SHALL be 403

### Requirement: Tenant-facing reads are isolated by tenant
Tenant-facing endpoints SHALL run as the tenant-scoped database role with the tenant value taken from
the verified token, and SHALL return only that tenant's data.

#### Scenario: Tenant A cannot read tenant B
- **WHEN** tenant A's administrator calls `GET /tenant/self` and `GET /tenant/self/entitlements`, and tenant B's administrator does the same
- **THEN** each response SHALL contain only its own tenant's id, alias and entitlements, and neither response SHALL contain a value of the other tenant

#### Scenario: Another tenant's id in the path is ignored
- **WHEN** a request carries `?tenant_id=<B>` with A's token
- **THEN** the response SHALL describe A

#### Scenario: Harness proves the wall in the database
- **WHEN** the isolation harness runs with `tenant`, `tenant_entitlement`, `invitation`, `identity_user` and `refresh_token` registered for `admin_app_tenant` (tenant-scoped, `tenant` keyed by `id`) and every other tenant table registered for `admin_app_platform` (platform-scoped)
- **THEN** all probes SHALL pass, and `admin_app_tenant` SHALL read 0 rows of `change_request`, `outbox_event`, `support_access_grant` and `signing_key`: it has no grant, so every statement fails with SQLSTATE 42501

#### Scenario: No tenant value, no rows
- **WHEN** a tenant-facing handler is invoked in a unit test without a tenant value
- **THEN** it SHALL not query the database and SHALL return 401

#### Scenario: Concurrent tenants
- **WHEN** the PoC-2 concurrent runner of the harness (200 requests, 100 per tenant) is pointed at the tenant-facing read path of this unit
- **THEN** zero rows of the other tenant SHALL be returned

### Requirement: Every new table is classified
The unit SHALL NOT contain a table that is neither registered in the harness nor in the platform
allowlist with a written reason.

#### Scenario: Unclassified table fails the suite
- **WHEN** a changeset adds a table that nobody registered
- **THEN** `test:isolation` SHALL fail with `UNCLASSIFIED_TABLE`

#### Scenario: Allowlist reasons
- **WHEN** the allowlist is read
- **THEN** `platform_user`, `platform_user_role`, `country_profile`, `entitlement_definition`, `plan`, `plan_entitlement` and `signing_key` SHALL each have a reason text

