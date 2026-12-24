# Capability: support-access-grant-stub

Stub of contract K6 (Doc 3 section 3.4). No user interface. Enforcement by other units is later.
Defaults used in scenarios: maximum duration 14400 s (4 hours), illustrative.

## ADDED Requirements

### Requirement: Grant request needs a reason and a bounded duration
The unit SHALL let staff holding `grant.request` request time-boxed support access to one tenant with a
scope list, a non-empty reason and a duration of at most the configured maximum.

#### Scenario: Request
- **WHEN** `ben` requests scope `["read:tenant-config"]` for tenant `T` with reason "Investigate ticket 123" and duration 3600 s
- **THEN** the response SHALL be 201 with status `requested`, and an audit record `grant.requested` with `tenant_visible` true SHALL exist

#### Scenario: Duration too long
- **WHEN** the duration is 14401 s
- **THEN** the response SHALL be 422 and no grant SHALL be stored

#### Scenario: Missing reason
- **WHEN** the reason is empty
- **THEN** the response SHALL be 422

#### Scenario: Unknown or non-active tenant
- **WHEN** the tenant does not exist or is `pending`
- **THEN** the response SHALL be 404 `TENANT_NOT_FOUND` or 409 `INVALID_TRANSITION`

### Requirement: Approval by a different person yields a signed grant
The unit SHALL let a staff member holding `grant.approve` who is not the requester approve a grant, and
SHALL then issue a signed grant token with `grant_id`, `tenant_id`, `scope`, `sub`, `approved_by`, `iat`
and `exp` equal to approval time plus the requested duration.

#### Scenario: Approve
- **WHEN** `carla` approves the request of `ben` for 3600 s at time `t`
- **THEN** the grant SHALL be `approved`, the token `exp` SHALL equal `t` + 3600, and the token SHALL verify with the published key set

#### Scenario: Self approval
- **WHEN** `ben` approves the request he made
- **THEN** the response SHALL be 403 `SELF_APPROVAL_FORBIDDEN` and no token SHALL be issued

#### Scenario: Token holds no tenant data
- **WHEN** the grant token payload is decoded
- **THEN** it SHALL contain no tenant business data, only identifiers and scope strings

### Requirement: Verification honours expiry and revocation
The unit SHALL provide `verifySupportGrant(token, now)` that checks signature, expiry and revocation,
and SHALL NOT extend validity beyond `exp` or cache a positive result.

#### Scenario: Valid
- **WHEN** the token is verified at `exp` minus 1 second
- **THEN** the result SHALL be valid with the tenant and scope

#### Scenario: Expired
- **WHEN** the token is verified at `exp`
- **THEN** the result SHALL be invalid with reason `EXPIRED`

#### Scenario: Revoked
- **WHEN** staff holding `grant.approve` revokes the grant and the token is verified before `exp`
- **THEN** the result SHALL be invalid with reason `REVOKED` and an audit record `grant.revoked` SHALL exist

#### Scenario: Tampered token
- **WHEN** one character of the payload is changed
- **THEN** the result SHALL be invalid with reason `BAD_SIGNATURE`

#### Scenario: Wrong type
- **WHEN** a normal access token is passed to `verifySupportGrant`
- **THEN** the result SHALL be invalid with reason `WRONG_TOKEN_TYPE`
