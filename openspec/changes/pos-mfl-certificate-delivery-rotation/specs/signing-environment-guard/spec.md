# Capability: signing-environment-guard

`services/fiscal-config/src/provisioning/environment/`, changelog `0206`. Operations `getSigningEnvironment`, `switchSigningEnvironment`. Detail in `design.md` D7. A document issued in certification mode is never marked production (2G criterion 5). The gate flag stays off until Phase 2G evidence; production issuance is blocked by this guard.

## ADDED Requirements

### Requirement: Production is blocked by a flag and by prerequisites
`switchSigningEnvironment` to `production` SHALL require `acknowledgeLegalEffect` true, a reason of 10 to 200 characters, `If-Match`, the platform flag `PRODUCTION_ISSUANCE_ENABLED` on (default off), an `active` certificate and a non-exhausted CAF of the target environment, and no `active` lease of the other environment. Switching to `certification` SHALL require only the last rule.

#### Scenario: Gate closed
- **WHEN** the flag is off and an administrator switches to `production`
- **THEN** the answer SHALL be 409 `PRODUCTION_BLOCKED` with `details.reason` `gate_not_open` and the environment SHALL be unchanged

#### Scenario: Prerequisites
- **WHEN** the flag is on and there is no production certificate, then no production CAF
- **THEN** the answers SHALL be 409 `PRODUCTION_PREREQUISITE_MISSING` with `details.missing` `["certificate"]` and `["caf"]`

#### Scenario: Active leases
- **WHEN** a certification lease is active and the switch to production is requested with all other rules met
- **THEN** the answer SHALL be 409 `ENVIRONMENT_HAS_ACTIVE_LEASES` with at most 20 ids

#### Scenario: Legal acknowledgement and reason
- **WHEN** `acknowledgeLegalEffect` is false, or the reason has 9 characters
- **THEN** the answers SHALL be 422 `VALIDATION_FAILED` and nothing SHALL change

#### Scenario: Permission and concurrency
- **WHEN** a `tenant-owner` token calls the switch, and an admin calls it without `If-Match` and with a stale one
- **THEN** the answers SHALL be 403 `FORBIDDEN`, 428 and 412

#### Scenario: Successful switch
- **WHEN** every rule is met
- **THEN** the answer SHALL be the `SigningEnvironment` with `previous`, `changedBy` equal to the token `sub`, `changedAt` and `reason`, an `environment_change` row and an audit event SHALL exist, and `version` SHALL increase

#### Scenario: Back to certification
- **WHEN** the entity is in production with no certification leases and the flag is off
- **THEN** switching back to certification SHALL succeed

### Requirement: One writer of the environment
`legal_entity.environment` SHALL be written only by the module `src/provisioning/environment/set-environment.ts`.

#### Scenario: Static check
- **WHEN** a test scans `services/fiscal-config/src/**` for SQL or repository calls that set the column
- **THEN** the only match SHALL be that module

### Requirement: Environments never mix on an instance
A delivery whose items have different environments, or an environment that differs from the instance binding, SHALL be refused at build time and at install time. Every signing call and every dispatch SHALL carry the environment explicitly with no default.

#### Scenario: Build time
- **WHEN** the builder is asked for a delivery with a production CAF and a certification certificate
- **THEN** it SHALL refuse and create no delivery

#### Scenario: Install time
- **WHEN** a test hands the instance a delivery with mixed environments
- **THEN** the install SHALL fail with `unsupported_item`

#### Scenario: No default
- **WHEN** the sign and dispatch paths are called without an environment in a unit test
- **THEN** they SHALL fail with a validation error and never assume `certification` or `production`

#### Scenario: Certification documents are never production
- **WHEN** 100 receipts are signed in `certification` and the environment is then switched
- **THEN** every stored document SHALL keep `environment` `certification` and none SHALL be re-marked
