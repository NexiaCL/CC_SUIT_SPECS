# Capability: issuer-and-first-administrator

Illustrative configuration used in scenarios: access token lifetime 900 s, invitation lifetime 604800 s
(7 days), minimum password length 12, refresh token lifetime from configuration.

## ADDED Requirements

### Requirement: Activation creates a first administrator invitation
On activation the unit SHALL create one single-use invitation for the tenant's first-administrator email
with role `tenant_admin`, SHALL store only a hash of the token, and SHALL hand the raw token only to
the `InvitationSender` port.

#### Scenario: Invitation on activation
- **WHEN** a tenant with email `owner@acme-demo.example` is activated
- **THEN** exactly one invitation SHALL exist with status `pending` and `expires_at` equal to activation time plus 604800 s
- **AND** the local mailbox SHALL hold one message containing a token of the form `<tenant_id>.<random>`
- **AND** no stored column SHALL contain the raw token, and no audit record, outbox event, change request or log line SHALL contain the raw token or the email (the email lives only in its designated columns `tenant.first_admin_email`, `invitation.email` and `identity_user.email`)

#### Scenario: Pending tenant has no invitation
- **WHEN** a tenant is `pending`
- **THEN** no invitation SHALL exist for it

#### Scenario: Reissue
- **WHEN** staff with `invitation.reissue` reissues for an active tenant whose invitation expired
- **THEN** the old invitation SHALL become `revoked`, a new one SHALL be created and an audit record SHALL exist

#### Scenario: Reissue for non-active tenant
- **WHEN** reissue is requested for a `pending` or `suspended` tenant
- **THEN** the response SHALL be 409 `INVALID_TRANSITION`

#### Scenario: Reissue after the first administrator accepted
- **WHEN** staff reissues for an active tenant whose first administrator already accepted
- **THEN** the response SHALL be 409 `INVITATION_ALREADY_ACCEPTED`, no invitation SHALL be created or revoked and no message SHALL be sent

### Requirement: Invitation acceptance sets credentials
The unit SHALL let the holder of a valid invitation token set a password, create the tenant's first
`identity_user` with role `tenant_admin`, and mark the invitation `accepted`.

#### Scenario: Accept
- **WHEN** the token is valid, unexpired and the password has 12 or more characters
- **THEN** the response SHALL be 201, one `identity_user` with role `tenant_admin` SHALL exist for the tenant, the invitation SHALL be `accepted`, the stored password SHALL be a salted hash different from the password and no token SHALL be returned

#### Scenario: Short password
- **WHEN** the password has 11 characters
- **THEN** the response SHALL be 422 `WEAK_PASSWORD` and the invitation SHALL stay `pending`

#### Scenario: Expired
- **WHEN** the token is used 604801 s after creation
- **THEN** the response SHALL be 410 `INVITATION_EXPIRED` and no user SHALL be created

#### Scenario: Reused
- **WHEN** the same token is used a second time
- **THEN** the response SHALL be 409 `INVITATION_ALREADY_USED`

#### Scenario: Forged tenant id
- **WHEN** the token carries tenant B's id with tenant A's random part
- **THEN** the response SHALL be 404 `INVITATION_NOT_FOUND` and no row SHALL change in either tenant

#### Scenario: Suspended tenant
- **WHEN** the tenant is `suspended` at acceptance time
- **THEN** the response SHALL be 403 `TENANT_SUSPENDED` and the invitation SHALL stay `pending`

### Requirement: Tenant sign-in and refresh
The unit SHALL issue an access token and a refresh token for valid credentials of an active tenant,
and SHALL refuse sign-in and refresh for a tenant that is not active.

#### Scenario: Sign in
- **WHEN** `tenant_alias` `acme-demo`, the first administrator's email and the correct password are posted for an active tenant
- **THEN** the response SHALL be 200 with an access token whose `exp` minus `iat` is 900 and a refresh token

#### Scenario: Wrong credentials and unknown alias look the same
- **WHEN** the password is wrong, or the alias is `nobody`
- **THEN** both responses SHALL be 401 `INVALID_CREDENTIALS` with identical bodies

#### Scenario: Not active, with valid credentials
- **WHEN** valid credentials are posted for a tenant that is `pending` or `suspended`
- **THEN** the response SHALL be 403 `TENANT_NOT_ACTIVE` or `TENANT_SUSPENDED` respectively and no token SHALL be issued

#### Scenario: Suspended tenant cannot refresh
- **WHEN** a refresh token issued while the tenant was active is presented after the tenant was suspended
- **THEN** the response SHALL be 403 `TENANT_SUSPENDED` and no access token SHALL be issued

#### Scenario: Suspension revokes refresh tokens
- **WHEN** a tenant with 3 live refresh tokens is suspended
- **THEN** all 3 SHALL have `revoked_at` set in the same transaction as the state change

#### Scenario: Reinstated tenant needs a fresh sign-in
- **WHEN** the tenant is reinstated and an old refresh token is presented
- **THEN** the response SHALL be 401 `INVALID_REFRESH_TOKEN`, and a new sign-in SHALL succeed

#### Scenario: Refresh rotation
- **WHEN** a valid refresh token is presented
- **THEN** a new refresh token SHALL be returned, the old one SHALL be revoked and presenting the old one again SHALL return 401 `INVALID_REFRESH_TOKEN`

#### Scenario: Existing access token bound
- **WHEN** a tenant is suspended 300 s after an access token was issued
- **THEN** that token SHALL remain verifiable until its `exp` (the documented bound) and the `tenant-suspended` event SHALL exist

### Requirement: Staff sign-in uses a separate pool and audience
The unit SHALL authenticate vendor staff from `platform_user` only, with audience `platform-admin` and
no tenant claim, and SHALL never accept a tenant user's credentials there or the reverse.

#### Scenario: Staff token
- **WHEN** `ana` signs in at `/platform/auth/token`
- **THEN** the access token SHALL have `aud` `platform-admin`, `roles` `["sales"]` and no `tenant_id`

#### Scenario: Disabled staff user keeps no access
- **WHEN** a staff user is set to `disabled` after a token was issued and the token is still within `exp`
- **THEN** the next staff request with that token SHALL be 401

#### Scenario: Tenant user at the staff endpoint
- **WHEN** the first administrator's email and password are posted to `/platform/auth/token`
- **THEN** the response SHALL be 401 `INVALID_CREDENTIALS`

#### Scenario: Tenant token at a staff route
- **WHEN** a tenant token is used on `POST /platform/tenants`
- **THEN** the response SHALL be 401 or 403 and nothing SHALL be created

#### Scenario: Failed staff sign-in is audited
- **WHEN** a staff sign-in fails
- **THEN** an audit record `staff.signin_failed` SHALL exist without the attempted password
