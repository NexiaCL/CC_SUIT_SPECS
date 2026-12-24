# store-access-and-audit Specification

## Purpose
TBD - created by archiving change pos-tenant-admin-store-registry. Update Purpose after archive.
## Requirements
### Requirement: Token verification and roles
The unit SHALL verify every tenant call's K2 access token (signature by key set, `aud` `cc-suite`,
`exp`), SHALL take the tenant only from the verified `tenant_id` claim, and SHALL require the role
`tenant_admin` for create, change and close.

#### Scenario: No token
- **WHEN** a call has no bearer token
- **THEN** the response SHALL be 401

#### Scenario: Expired or wrongly signed token
- **WHEN** a token is used 901 s after issue, or is signed by an unknown key
- **THEN** the response SHALL be 401 for each

#### Scenario: Wrong audience
- **WHEN** a token with an `aud` other than `cc-suite` is used
- **THEN** the response SHALL be 401

#### Scenario: Role required to write
- **WHEN** a user of `T-A` with roles `[]` posts a store
- **THEN** the response SHALL be 403 `FORBIDDEN`, and the same user SHALL be able to list stores

#### Scenario: Staff token
- **WHEN** a platform staff token (audience of the admin unit) is used
- **THEN** the response SHALL be 401

#### Scenario: Tenant never from the body or query
- **WHEN** a create request body contains `tenant_id` of `T-B`
- **THEN** the response SHALL be 422 `UNKNOWN_FIELD` and nothing SHALL be written for either tenant

### Requirement: Tenant isolation in the database
Every tenant table SHALL have row-level security enabled and forced with a tenant policy, SHALL be
registered in the isolation harness, and the API and consumer SHALL run under `withTenant`.

#### Scenario: Harness passes
- **WHEN** `npm run test:isolation` runs with `tenant_ref`, `store`, `store_event`, `store_audit` and `processed_event` registered
- **THEN** all cross-tenant read, update, delete and insert probes SHALL pass

#### Scenario: Missing tenant value
- **WHEN** a query runs as `tadmin_app` with no tenant value set
- **THEN** it SHALL return 0 rows

#### Scenario: Concurrent tenants on one pool
- **WHEN** 200 requests of two tenants run through a pool of 10 connections
- **THEN** no request SHALL return a row of the other tenant

#### Scenario: Roles have no bypass
- **WHEN** the role audit runs
- **THEN** `tadmin_app` and `tadmin_relay` SHALL have `rolbypassrls` false and SHALL not own any table

### Requirement: Append-only store audit
The unit SHALL write an audit record in the same transaction as every accepted create, change, close and
replay, and the audit SHALL be append-only for every role.

#### Scenario: Create audited
- **WHEN** `T-A` creates store `S01`
- **THEN** one `store_audit` row `store.created` SHALL exist with the actor `sub`, the store id and the correlation id

#### Scenario: Change audited with old and new
- **WHEN** `S01` is renamed from `Centro` to `Centro Norte`
- **THEN** the audit `changes` SHALL contain `name` with old `Centro` and new `Centro Norte`

#### Scenario: Rejected request is not an audit record
- **WHEN** a creation is refused by the limit
- **THEN** `store_audit` SHALL be unchanged and a structured WARN log `STORE_LIMIT_REACHED` with tenant id, count and limit SHALL be written

#### Scenario: Append-only
- **WHEN** `UPDATE` or `DELETE` runs on `store_audit` as `tadmin_app`, and `UPDATE`, `DELETE` or `TRUNCATE` as `tadmin_migrator`
- **THEN** each SHALL fail

#### Scenario: No secrets or personal data
- **WHEN** an audit entry with a `changes` key named `password`, `token` or `email` is recorded
- **THEN** the unit SHALL reject the entry

#### Scenario: Audit visibility
- **WHEN** a query runs as `tadmin_app` under the tenant value of `T-B`
- **THEN** it SHALL see no `store_audit` row of `T-A`

