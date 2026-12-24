## ADDED Requirements

### Requirement: Auth provider selection per tenant
Each tenant SHALL have exactly one active authentication provider configured in `tenant_config.auth.provider`: `keycloak`, `google`, or `custom`. The default for existing tenants is `custom`.

#### Scenario: Tenant admin selects Google as auth provider
- **WHEN** a tenant admin selects "Google" in the auth configuration panel and saves
- **THEN** `tenant_config.auth.provider` is set to `google` and the login page shows "Sign in with Google"

#### Scenario: Tenant admin selects Custom auth provider
- **WHEN** a tenant admin selects "Username & Password" in the auth configuration panel and saves
- **THEN** `tenant_config.auth.provider` is set to `custom` and the login page shows a username/password form

#### Scenario: Tenant with Keycloak provider (default)
- **WHEN** a tenant has `auth.provider = keycloak`
- **THEN** the login flow redirects to Keycloak, exactly as today

---

### Requirement: Keycloak auth configuration
When `auth.provider = keycloak`, the tenant admin SHALL configure: Keycloak URL, realm, and client ID. These are stored in `tenant_config.auth.keycloak`.

#### Scenario: Admin configures Keycloak params
- **WHEN** a tenant admin saves valid Keycloak URL, realm, and clientId
- **THEN** the frontend reads these values from `GET /config/auth` and initializes `keycloak-js` with them

#### Scenario: Keycloak params not configured but provider is keycloak
- **WHEN** `auth.provider = keycloak` and one or more Keycloak params are missing
- **THEN** `GET /config/auth` returns HTTP 400 and a config error is shown in the admin panel

---

### Requirement: Google OAuth auth flow
When `auth.provider = google`, the system SHALL use Google OAuth 2.0 implicit/PKCE flow. On successful Google sign-in, `cc-auth-service` SHALL validate the `id_token` with Google and issue a custom JWT signed by the tenant's private key.

#### Scenario: Successful Google sign-in
- **WHEN** a user completes Google OAuth and the browser receives an `id_token`
- **THEN** the frontend sends the `id_token` to `POST /auth/google`, receives a custom JWT, and stores it for API calls

#### Scenario: Invalid Google id_token
- **WHEN** `POST /auth/google` receives a malformed or expired Google `id_token`
- **THEN** the service returns HTTP 401 and the frontend shows "Authentication failed"

#### Scenario: Google Client ID configuration
- **WHEN** a tenant admin saves a valid Google Client ID in the auth panel
- **THEN** it is stored in `tenant_config.auth.google.clientId` and used to initialize the Google sign-in button

---

### Requirement: Custom username/password auth flow
When `auth.provider = custom`, the system SHALL authenticate users against a `users` table in cc_maestra. Passwords SHALL be stored as bcrypt hashes. On successful login, `cc-auth-service` SHALL issue a custom JWT.

#### Scenario: Successful login with valid credentials
- **WHEN** a user submits valid username and password to `POST /auth/login`
- **THEN** cc-auth-service returns HTTP 200 with a signed JWT (expiry 8h) and a refresh token (expiry 7d)

#### Scenario: Login with invalid credentials
- **WHEN** a user submits an incorrect password or unknown username
- **THEN** cc-auth-service returns HTTP 401 with message "Invalid credentials" (no distinction between user not found and wrong password)

#### Scenario: Account locked after failed attempts
- **WHEN** a user fails authentication 5 times within 10 minutes
- **THEN** the account is locked for 15 minutes and subsequent attempts return HTTP 429 with time until unlock

#### Scenario: Token refresh
- **WHEN** a client sends a valid refresh token to `POST /auth/refresh`
- **THEN** cc-auth-service returns a new JWT without requiring re-authentication

---

### Requirement: User management for custom auth
When `auth.provider = custom`, the tenant admin SHALL be able to create, update (name, email, role), reset password, and deactivate user accounts via the admin panel. Users can also self-serve reset their password via email.

#### Scenario: Admin creates a new user
- **WHEN** an admin submits a new user with email, name, and role
- **THEN** the system creates the user, sends an invitation email with a password setup link (valid 24h)

#### Scenario: User resets own password
- **WHEN** a user requests a password reset via the forgot-password form
- **THEN** the system sends a reset link to the registered email (valid 1h)

#### Scenario: Admin deactivates user
- **WHEN** an admin deactivates a user account
- **THEN** the user's active sessions are invalidated and subsequent login attempts return HTTP 401

---

### Requirement: Auth provider config API for frontend
The system SHALL expose `GET /config/auth` (public, no auth) returning the tenant's auth provider and its public parameters (Keycloak realm/clientId, Google clientId, or `custom` flag). It SHALL never return secrets or private keys.

#### Scenario: Auth config for Keycloak tenant
- **WHEN** a Keycloak tenant requests `GET /config/auth`
- **THEN** response is `{ provider: "keycloak", keycloak: { url, realm, clientId } }`

#### Scenario: Auth config for Google tenant
- **WHEN** a Google tenant requests `GET /config/auth`
- **THEN** response is `{ provider: "google", google: { clientId } }`

#### Scenario: Auth config for custom tenant
- **WHEN** a custom auth tenant requests `GET /config/auth`
- **THEN** response is `{ provider: "custom" }`
