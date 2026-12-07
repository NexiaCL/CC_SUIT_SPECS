# Capability: mfl-k1-tenant-state

`services/fiscal-config/src/k1/` and changelog `core/0001`, `0002`. Detail in `design.md` D4, D6. K1 itself is not changed (consumer only).

## ADDED Requirements

### Requirement: Tenant state follows K1 events idempotently and in version order
The consumer SHALL create the `tenant_state` row on `tenant-activated`, SHALL set `status` to `suspended` on `tenant-suspended` and to `active` on `tenant-reinstated`, SHALL update `entitlements_version` on `tenant-entitlements-changed`, SHALL ignore a repeated `event_id` and SHALL ignore an event whose `version` is not greater than `last_k1_version`.

#### Scenario: Activation creates the partition
- **WHEN** the golden `tenant-activated` event is handled
- **THEN** one `tenant_state` row SHALL exist with status `active`, the golden country code and `last_k1_version` equal to the event version

#### Scenario: Replay twice
- **WHEN** the replay kit delivers each of the four golden events twice
- **THEN** the final state SHALL equal the state after one delivery and `k1_event_seen` SHALL hold 4 rows

#### Scenario: Out of order
- **WHEN** version 3 (`tenant-suspended`) arrives before version 2
- **THEN** version 2 SHALL be ignored as stale and logged, `last_k1_version` SHALL stay 3 and status SHALL be `suspended`; a skipped `entitlements_version` is repaired by the catch-up of the last scenario

#### Scenario: Unknown tenant
- **WHEN** `tenant-suspended` arrives for a tenant with no row
- **THEN** it SHALL be rejected with `UNKNOWN_TENANT`, nothing SHALL be written and the rejection SHALL be logged without payload

#### Scenario: Catch-up
- **WHEN** the catch-up source returns a tenant whose `last_event_version` is 5 and the row has 3
- **THEN** the consumer SHALL request the missing events through the port and SHALL not invent them

### Requirement: Inactive tenants are refused
`requireActiveTenant` SHALL answer 403 `TENANT_NOT_ACTIVE` for a tenant with no row and 403 `TENANT_SUSPENDED` for a suspended tenant on every route that has a user or device token, with no exception except `GET /health`.

#### Scenario: Suspended tenant
- **WHEN** a valid user token of a suspended tenant calls any protected route
- **THEN** the answer SHALL be 403 `TENANT_SUSPENDED`, and after `tenant-reinstated` the same call SHALL pass the check

#### Scenario: Not yet active
- **WHEN** a valid token of a tenant with no row calls a protected route
- **THEN** the answer SHALL be 403 `TENANT_NOT_ACTIVE`

#### Scenario: Activation hook
- **WHEN** a hook is registered in `onTenantActivated` and the activation event is handled twice
- **THEN** the hook SHALL run once per applied event, inside the same transaction, and a hook failure SHALL roll the activation back

### Requirement: Tables follow the tenant-table template and are registered in the isolation harness
`tenant_state` and `k1_event_seen` SHALL have `tenant_id`, enabled and forced row-level security, a policy for `mfl_fiscal_app` and one for `mfl_migrator`, grants limited to those of `design.md` D6, and SHALL be registered in the harness with row factories.

#### Scenario: Harness probes
- **WHEN** the isolation harness runs against `mfl_fiscal` (database test)
- **THEN** every probe SHALL pass for both tables: no cross-tenant read, no cross-tenant write, no unscoped read

#### Scenario: Unregistered table fails the audit
- **WHEN** a test creates a table without registering it
- **THEN** the harness audit SHALL fail naming the table, and the test SHALL drop the table afterwards

#### Scenario: Leaky role detected
- **WHEN** the leaky-runner self-test grants a role with no policy
- **THEN** the probe SHALL fail

#### Scenario: No delete
- **WHEN** `mfl_fiscal_app` runs `DELETE FROM tenant_state`
- **THEN** it SHALL fail with a permission error

#### Scenario: Liquibase
- **WHEN** `db:migrate` runs twice on a fresh database
- **THEN** the second run SHALL apply no changeset and `check:service-changelogs` SHALL pass for the range 0001 to 0099
