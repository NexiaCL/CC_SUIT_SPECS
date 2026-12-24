# Capability: terminal-access-and-audit

## ADDED Requirements

### Requirement: Token verification and roles
The unit SHALL verify every tenant call's K2 access token, SHALL take the tenant only from the verified
`tenant_id` claim, and SHALL require the role `tenant_admin` for create, change, reissue and retire.

#### Scenario: No token
- **WHEN** a call to a tenant route has no bearer token
- **THEN** the response SHALL be 401

#### Scenario: Role required to write
- **WHEN** a user of `T-A` with roles `[]` posts a terminal
- **THEN** the response SHALL be 403 `FORBIDDEN`, and the same user SHALL be able to list terminals

#### Scenario: Tenant never from the body or query
- **WHEN** a body or query contains `tenant_id` of `T-B` on a call made with a `T-A` token
- **THEN** the call SHALL be rejected as `UNKNOWN_FIELD` or ignored, and no data of `T-B` SHALL be read or written

#### Scenario: No delete route
- **WHEN** `DELETE /v1/terminals/{id}` is called
- **THEN** the response SHALL be 404 or 405 and nothing SHALL change

#### Scenario: Device route needs no user token but is limited
- **WHEN** a call to `/device/v1/enrolments` carries a user access token
- **THEN** the token SHALL be ignored and the exchange rules SHALL apply as for any caller

### Requirement: Tenant isolation on every tenant table
`terminal`, `terminal_event` and `terminal_audit` SHALL have row-level security enabled and forced with a
tenant policy, and the isolation harness SHALL cover them.

#### Scenario: Cross-tenant probes
- **WHEN** the harness reads and writes the three tables as tenant A against tenant B's rows
- **THEN** every probe SHALL return zero rows or be refused

#### Scenario: No tenant setting
- **WHEN** a connection runs with no tenant setting
- **THEN** it SHALL see zero rows of the three tables

#### Scenario: Application role has no bypass
- **WHEN** the role audit runs
- **THEN** `tadmin_app`, `tadmin_relay` and `tadmin_enrol` SHALL have no `BYPASSRLS` and SHALL not own the tables

### Requirement: Narrow role for operations tables
The tables `terminal_pin_lookup`, `enrolment_attempt` and `source_lockout` SHALL be reachable only through
their documented privileges, and the application role SHALL never read `pin_hash`.

#### Scenario: Enrolment role privileges
- **WHEN** the role `tadmin_enrol` tries to read `terminal`, `store` or `terminal_audit`
- **THEN** each SHALL be refused

#### Scenario: Application role cannot read the hash
- **WHEN** `tadmin_app` selects `pin_hash`
- **THEN** the database SHALL refuse it, while an insert and a delete by `terminal_id` SHALL work

#### Scenario: API role cannot read the other operations tables
- **WHEN** `tadmin_app` selects `enrolment_attempt` or `source_lockout`
- **THEN** each SHALL be refused

#### Scenario: Allowlist carries a reason
- **WHEN** the isolation harness lists tables without a tenant column
- **THEN** the three operations tables SHALL be allowlisted with the reason "lookup by a secret before the tenant is known"

### Requirement: Append-only audit
Every accepted create, change, reissue, enrolment and retire SHALL write a `terminal_audit` record in the
same transaction, append-only, with no PIN and no secret.

#### Scenario: Audit written with the change
- **WHEN** a terminal is created
- **THEN** one `terminal.created` record SHALL exist with the actor, correlation id and the code and name

#### Scenario: Audit cannot be edited
- **WHEN** the application role or the migrator updates, deletes or truncates `terminal_audit`
- **THEN** the database SHALL refuse it for each

#### Scenario: Reissue is audited
- **WHEN** the PIN is reissued
- **THEN** a `terminal.pin_reissued` record SHALL exist with the actor and no PIN

#### Scenario: Forbidden keys
- **WHEN** a caller of `recordAudit` passes `changes` with a key named `pin`, `password`, `token` or `email`
- **THEN** the call SHALL be rejected

#### Scenario: Attributable enrolment failures
- **WHEN** an expired PIN is presented
- **THEN** a `terminal.enrolment_rejected` record with reason `PIN_EXPIRED` SHALL exist for that tenant and no PIN

#### Scenario: Retention of attempts
- **WHEN** the cleanup command runs with a retention of 7 days
- **THEN** `enrolment_attempt` rows older than 7 days SHALL be deleted and no `terminal_audit` row SHALL be touched

## ADDED Requirements

### Requirement: Token verification and key set transport (shared by every route of the unit)
The unit SHALL verify `iss`, header `typ` and `nbf` of tenant tokens, SHALL fetch the key set only over `https` (plain
`http` only to `localhost` or `127.0.0.1` in the `local` stage) with a timeout and a size cap, and SHALL require a service key of at least 32 characters.

#### Scenario: Wrong issuer, type or not-before
- **WHEN** a correctly signed token has another `iss`, a header `typ` other than `JWT`, or an `nbf` in the future beyond 60 seconds
- **THEN** the response SHALL be 401 `TOKEN_INVALID`

#### Scenario: Key set URL
- **WHEN** `KEYSET_URL` is `http://issuer.example` outside local, or the response is larger than the cap, or the issuer does not answer within the timeout
- **THEN** the configuration SHALL be refused at load, or the fetch SHALL fail closed with 401, and a failed first fetch SHALL not be retried on every request

#### Scenario: Short service key
- **WHEN** `K3_SERVICE_KEY` has fewer than 32 characters
- **THEN** the configuration SHALL be refused naming the variable and never its value

#### Scenario: Malformed percent-encoding
- **WHEN** a path contains `%zz`
- **THEN** the response SHALL be 400 `BAD_REQUEST`, not 500
