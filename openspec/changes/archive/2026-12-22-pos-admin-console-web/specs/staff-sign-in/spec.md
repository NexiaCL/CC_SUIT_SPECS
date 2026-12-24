# Capability: staff-sign-in

Staff sign-in with the K2 staff token of `CC_SUIT_ADMIN`, expiry handling, guards and role-aware controls.

## ADDED Requirements

### Requirement: Staff sign-in
The console SHALL sign staff in with `POST {apiBaseUrl}/platform/auth/token` using email and password and SHALL
keep the access token in memory only.

#### Scenario: Successful sign-in
- **WHEN** the user submits `ana@vendor.example` and a password, and the API answers 200 `{ access_token, token_type: 'Bearer', expires_in: 900 }`
- **THEN** the app SHALL navigate to the tenants page, send `Authorization: Bearer <token>` on calls to `apiBaseUrl`, and SHALL NOT write the token or any credential to `localStorage` or `sessionStorage`

#### Scenario: Wrong credentials
- **WHEN** the API answers 401 `INVALID_CREDENTIALS`
- **THEN** the form SHALL show one message that does not say whether the email or the password is wrong, clear the password and focus the email field

#### Scenario: Disabled while signing in
- **WHEN** the request is in flight
- **THEN** the Sign in button SHALL be disabled and busy and a second click SHALL send nothing

#### Scenario: Field validation
- **WHEN** the email has no `@` or the password is empty
- **THEN** the form SHALL show the field errors and send no request

#### Scenario: No credential storage
- **WHEN** the sign-in flow runs under test with spies on storage and console
- **THEN** neither email, password nor token SHALL be written anywhere

### Requirement: Session ends at expiry, with a warning
The console SHALL end the session when the token expires and SHALL warn before it does, because staff tokens have no refresh.

#### Scenario: Warning
- **WHEN** the token has 120 seconds left (read from the `exp` claim, for display only)
- **THEN** a banner with `role="status"` SHALL say the session ends in 2 minutes

#### Scenario: Expiry
- **WHEN** a call answers 401 `UNAUTHENTICATED`
- **THEN** the session SHALL be cleared, the app SHALL go to sign-in with the text "session expired" and the return URL, and no refresh call SHALL be attempted

#### Scenario: Reload asks again
- **WHEN** the page is reloaded
- **THEN** the sign-in page SHALL show, because nothing was stored

#### Scenario: Unsent input warning
- **WHEN** the session ends while a form has unsent changes
- **THEN** the sign-in page SHALL say that the unsent input was lost

### Requirement: Sign-out and guards
The console SHALL sign out on request and guard every route except sign-in.

#### Scenario: Sign out
- **WHEN** the user presses Sign out
- **THEN** the token and any cached lists SHALL be cleared, the app SHALL go to sign-in, and Back SHALL not show a guarded page with data

#### Scenario: Deep link
- **WHEN** an unauthenticated user opens `/tenants/3f2c0f9a-0000-4000-8000-000000000001`
- **THEN** sign-in SHALL show and after success the app SHALL return to that URL

### Requirement: Role-aware controls
The console SHALL show each action only to the staff roles that hold its permission and SHALL still handle 403.

#### Scenario: Matrix
- **WHEN** the token has roles `['sales']`
- **THEN** Create tenant, Edit entitlements and Reissue invitation SHALL be visible, Approve, Reject and Suspend SHALL be hidden, and the Audit link SHALL be hidden

#### Scenario: Support
- **WHEN** the token has roles `['support']`
- **THEN** Approve, Reject, Request suspension, Request reinstatement, Edit entitlements and Reissue invitation SHALL be visible and Create tenant and Audit SHALL be hidden

#### Scenario: Security and auditor
- **WHEN** the token has roles `['security']` or `['vendor_auditor']`
- **THEN** the Audit page SHALL be reachable, and `vendor_auditor` SHALL see no write control

#### Scenario: Matrix constant is pinned
- **WHEN** the unit test of `src/app/auth/permissions.ts` runs
- **THEN** it SHALL assert the exact matrix of design D2 (11 permissions and their roles)

#### Scenario: Server disagrees
- **WHEN** a write answers 403 `FORBIDDEN`
- **THEN** the localised permission message SHALL be shown and the control SHALL not retry

#### Scenario: Tenant token
- **WHEN** a platform route answers 401 because the token has the tenant audience
- **THEN** the session SHALL end with the expiry message and the console SHALL offer no tenant sign-in
