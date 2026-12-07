# Capability: catalogue-session

Tenant sign-in with the K2 tokens of the platform identity unit (`CC_SUIT_ADMIN`), session handling, guards and catalogue roles. Same behaviour as the tenant console, restated for this app.

## ADDED Requirements

### Requirement: Tenant sign-in
The console SHALL sign a tenant user in with `POST {issuerBaseUrl}/auth/token` using the tenant alias, email and
password, and SHALL keep the access token in memory only.

#### Scenario: Successful sign-in
- **WHEN** the user submits alias `acme-demo`, email `owner@acme-demo.example` and a password, and the API answers 200 `{ access_token, token_type: 'Bearer', expires_in: 900, refresh_token }`
- **THEN** the app SHALL navigate to the products page, send `Authorization: Bearer <token>` on calls to `apiBaseUrl`, and SHALL NOT write the access token to `localStorage` or `sessionStorage`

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

#### Scenario: Reload asks for sign-in
- **WHEN** the page is reloaded (both tokens are in memory only, security review L-2)
- **THEN** the app SHALL show sign-in, SHALL find no token in `localStorage` or `sessionStorage`, and SHALL remove the `console.refresh` key an older version may have left, without reading it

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
- **WHEN** an unauthenticated user opens `/products/3f2c0f9a-0000-4000-8000-000000000001`
- **THEN** the app SHALL show sign-in and, after a successful sign-in, return to that URL

#### Scenario: Signed-in user opens sign-in
- **WHEN** a signed-in user opens `/sign-in`
- **THEN** the app SHALL redirect to `/products`

### Requirement: Role-aware controls
The console SHALL show write controls only to users whose roles the master maps to `catalogue:write`, and SHALL still handle 403.

#### Scenario: Manager
- **WHEN** the token has roles `['catalogue-manager']`, `['tenant-owner']` or `['tenant_admin']`
- **THEN** Create, Edit and Retire controls SHALL be visible on every page

#### Scenario: Reader
- **WHEN** the token has roles `['catalogue-reader']`
- **THEN** the lists and detail pages SHALL be visible, the write controls SHALL be hidden, and a note SHALL explain that changes need a catalogue manager

#### Scenario: First administrator is mapped by the master
- **WHEN** the token has roles `['tenant_admin']`
- **THEN** the master SHALL grant `catalogue:read` and `catalogue:write` (and no barcode, price, cost, audit or feed permission), the lists SHALL load, and Create, Edit and Retire controls SHALL be visible

#### Scenario: Token without a mapped role is refused
- **WHEN** the token has roles `['cashier']` and the master answers 403 `FORBIDDEN` on a list
- **THEN** the page SHALL show a message that the account has no catalogue permission and that an administrator must grant one, with the reference id, and SHALL not show an empty list or retry in a loop

#### Scenario: Server says no
- **WHEN** a write answers 403 `FORBIDDEN`
- **THEN** the localised permission message SHALL be shown and the control SHALL not retry

### Requirement: Tokens are never exposed
The console SHALL not log, display or put in a URL any token, password or PIN.

#### Scenario: Console and URL
- **WHEN** a full sign-in, stores and terminal flow runs under test with console spies
- **THEN** no call to `console.*` and no URL, route parameter or query string SHALL contain a token, a password or a PIN
