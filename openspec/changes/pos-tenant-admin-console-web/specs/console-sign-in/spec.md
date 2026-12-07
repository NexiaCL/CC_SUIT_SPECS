# Capability: console-sign-in

Sign-in with the K2 tokens of the platform identity unit (`CC_SUIT_ADMIN`), session handling, guards and roles.

## ADDED Requirements

### Requirement: Tenant sign-in
The console SHALL sign a tenant user in with `POST {issuerBaseUrl}/auth/token` using the tenant alias, email and
password, and SHALL keep the access token in memory only.

#### Scenario: Successful sign-in
- **WHEN** the user submits alias `acme-demo`, email `owner@acme-demo.example` and a password, and the API answers 200 `{ access_token, token_type: 'Bearer', expires_in: 900, refresh_token }`
- **THEN** the app SHALL navigate to the stores page, send `Authorization: Bearer <token>` on calls to `apiBaseUrl`, and SHALL NOT write the access token to `localStorage` or `sessionStorage`

#### Scenario: Wrong credentials
- **WHEN** the API answers 401 `INVALID_CREDENTIALS`
- **THEN** the form SHALL show one message that does not say which field is wrong, keep the alias and email, clear the password, and focus the first field

#### Scenario: Suspended or inactive tenant
- **WHEN** the API answers 403 `TENANT_SUSPENDED` or `TENANT_NOT_ACTIVE`
- **THEN** the form SHALL show the message specific to that code

#### Scenario: Submit disabled while signing in
- **WHEN** the request is in flight
- **THEN** the Sign in button SHALL be disabled and busy, and a second click SHALL send nothing

#### Scenario: Required fields
- **WHEN** the alias is empty or the email has no `@`
- **THEN** the form SHALL show the field errors in `es-CL` and send no request

#### Scenario: Alias remembered, password never
- **WHEN** the user signs in successfully
- **THEN** the alias MAY be stored in `localStorage` for the next visit, and the password and email SHALL NOT be stored

### Requirement: Session refresh and expiry
The console SHALL refresh the session with `POST {issuerBaseUrl}/auth/refresh` and SHALL end it cleanly when it cannot.

#### Scenario: Refresh on 401
- **WHEN** an API call answers 401 and a refresh token exists
- **THEN** the interceptor SHALL call refresh once, store the rotated tokens, and repeat the original request once

#### Scenario: Concurrent 401s
- **WHEN** three calls answer 401 at the same time
- **THEN** exactly one refresh request SHALL be sent and all three calls SHALL be repeated with the new token

#### Scenario: Refresh fails
- **WHEN** refresh answers 401 `INVALID_REFRESH_TOKEN`
- **THEN** the session SHALL be cleared, the user SHALL be sent to sign-in with the text "session expired" and the return URL, and no further request SHALL carry the old token

#### Scenario: Reload asks for sign-in again
- **WHEN** the page is reloaded
- **THEN** no token SHALL be found in `sessionStorage`, `localStorage` or the URL, and the app SHALL show sign-in with the return URL (the refresh token lives in memory only)

#### Scenario: Refresh token is never written to storage
- **WHEN** sign-in and a refresh succeed under test with spies on `localStorage` and `sessionStorage`
- **THEN** neither storage SHALL receive the refresh token or the access token

#### Scenario: Token goes only to the configured APIs
- **WHEN** a request is made to an origin that is neither `apiBaseUrl` nor `issuerBaseUrl`
- **THEN** no `Authorization` header SHALL be added

### Requirement: Sign-out
The console SHALL end the session on request and clear every trace of it.

#### Scenario: Sign out
- **WHEN** the user presses Sign out
- **THEN** the in-memory access and refresh tokens and any cached lists SHALL be cleared, the app SHALL navigate to sign-in, and the browser Back button SHALL not show a guarded page with data

### Requirement: Guarded routes
Every route except sign-in SHALL require a session.

#### Scenario: Deep link without session
- **WHEN** an unauthenticated user opens `/stores/3f2c0f9a-0000-4000-8000-000000000001`
- **THEN** the app SHALL show sign-in and, after a successful sign-in, return to that URL

#### Scenario: Signed-in user opens sign-in
- **WHEN** a signed-in user opens `/sign-in`
- **THEN** the app SHALL redirect to `/stores`

### Requirement: Role-aware controls
The console SHALL show write controls only to users with the role `tenant_admin` and SHALL still handle 403.

#### Scenario: Administrator
- **WHEN** the token has roles `['tenant_admin']`
- **THEN** Create store, Rename, Close, Create terminal, Reissue, Retire and the fleet settings Save SHALL be visible

#### Scenario: Read-only user
- **WHEN** the token has no `tenant_admin` role
- **THEN** the write controls SHALL be hidden, the lists and the dashboard SHALL be visible, and a note SHALL explain that changes need an administrator

#### Scenario: Server says no
- **WHEN** a write answers 403 `FORBIDDEN` (the role was removed after sign-in)
- **THEN** the user SHALL see the localised permission message and the controls SHALL not retry

#### Scenario: Staff token
- **WHEN** a staff token is pasted into the session (a test double)
- **THEN** the API's 401 SHALL be handled as an expired session, and the console SHALL never accept a sign-in against the staff route

### Requirement: Tokens are never exposed
The console SHALL not log, display or put in a URL any token, password or PIN.

#### Scenario: Console and URL
- **WHEN** a full sign-in, stores and terminal flow runs under test with console spies
- **THEN** no call to `console.*` and no URL, route parameter or query string SHALL contain a token, a password or a PIN
