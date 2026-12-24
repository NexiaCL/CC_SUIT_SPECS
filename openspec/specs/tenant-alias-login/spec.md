# tenant-alias-login Specification

## Purpose
TBD - created by archiving change auth-tenant-alias-login. Update Purpose after archive.
## Requirements
### Requirement: Tenants have a distinct, user-facing alias
The system SHALL provide a `tenant_alias` column on `ccsuite_tenants.tenants`, unique and
independent from the internal `tenant_id` primary key.

#### Scenario: Bootstrap tenant has an alias after migration
- **WHEN** the `tenants-21` changeset runs
- **THEN** the bootstrap tenant row (`tenant_id = 'nexiacl'`) SHALL have
  `tenant_alias = 'nexiacl'` and the column SHALL be `NOT NULL` with a unique index

### Requirement: Login resolves the tenant from a user-supplied alias
The system SHALL require a `tenantAlias` field in `POST auth/login` and resolve it to an
internal `tenant_id` via `tenants.tenant_alias`, instead of reading a fixed environment
variable.

#### Scenario: Valid alias with valid credentials
- **WHEN** `POST auth/login` is called with a `tenantAlias` that matches an existing
  tenant, plus a valid `email`/`password` for a user in that tenant
- **THEN** the system SHALL authenticate against that tenant and issue tokens scoped to
  its resolved `tenant_id`

#### Scenario: Alias lookup is case-insensitive
- **WHEN** `POST auth/login` is called with a `tenantAlias` that differs only in casing
  from the stored value (e.g. `"NexiaCl"` vs. `"nexiacl"`)
- **THEN** the system SHALL resolve it to the same tenant

#### Scenario: Unrecognized alias
- **WHEN** `POST auth/login` is called with a `tenantAlias` that matches no tenant
- **THEN** the system SHALL respond with the same generic "Invalid credentials" error used
  for a non-existent email or wrong password, and SHALL NOT indicate that the alias itself
  was the problem

### Requirement: Forgot-password resolves the tenant from a user-supplied alias
The system SHALL require a `tenantAlias` field in `POST auth/forgot-password` and resolve
it the same way as login.

#### Scenario: Valid alias with an existing, active email
- **WHEN** `POST auth/forgot-password` is called with a `tenantAlias` that matches an
  existing tenant and an `email` that belongs to an active user of that tenant
- **THEN** the system SHALL issue a reset token scoped to that user and send the reset
  email, per the existing `forgot-password` behavior

#### Scenario: Unrecognized alias
- **WHEN** `POST auth/forgot-password` is called with a `tenantAlias` that matches no
  tenant
- **THEN** the system SHALL respond with the same generic success response used for a
  non-existent email, and SHALL NOT indicate that the alias itself was the problem

### Requirement: Refresh resolves its tenant from the refresh token, not the environment
The system SHALL determine which tenant's key pair to use when verifying a refresh token
by reading the token's own `tenantId` claim (decoded without trusting it, then verified
against that tenant's key), not from a fixed environment variable.

#### Scenario: Refresh succeeds using the token's own tenant claim
- **WHEN** `POST auth/refresh` is called with a valid, unexpired refresh token issued for
  tenant A
- **THEN** the system SHALL verify the token against tenant A's key pair and issue new
  tokens scoped to tenant A, regardless of what `process.env.TENANT_ID` is set to

#### Scenario: Tampered tenant claim fails verification
- **WHEN** `POST auth/refresh` is called with a refresh token whose payload claims a
  `tenantId` other than the tenant that actually signed it
- **THEN** signature verification SHALL fail (wrong key for the claimed tenant) and the
  system SHALL respond with the existing "Invalid or expired refresh token" error

### Requirement: Login and forgot-password screens collect the tenant alias
The system SHALL provide a required "Tenant" input on `03-frontEnd`'s `LoginPage` and
`ForgotPasswordPage`, sent as `tenantAlias` to the corresponding backend endpoint.

#### Scenario: Submitting login without a tenant alias
- **WHEN** the user submits the login form with the tenant field empty
- **THEN** the system SHALL show a validation error and SHALL NOT call the backend

#### Scenario: Submitting forgot-password without a tenant alias
- **WHEN** the user submits the forgot-password form with the tenant field empty
- **THEN** the system SHALL show a validation error and SHALL NOT call the backend

