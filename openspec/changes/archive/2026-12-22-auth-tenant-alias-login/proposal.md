## Why

`auth-api` (`16-CC_SUITE_SERVICES/auth-api`) resolves the current tenant from a Lambda
environment variable, `process.env.TENANT_ID`, in every request that authenticates a user
with fresh credentials (`login`, `forgot-password`) and in `refresh`. This means one
deployed `auth-api` stack only ever serves one tenant — the value is baked in per
environment (e.g. `config.local.json`'s `TENANT_ID: "comercial-castro"`) — even though the
underlying `ccsuite_tenants` schema (`tenant-users-centralization`) is already designed to
hold many tenants behind one shared database. To let one deployment actually serve
multiple tenants, the tenant must be identified per-request from something the user
supplies at login, not from a fixed environment value. The `tenants` table has no
user-facing identifier for this today — only the internal `tenant_id` primary key — so a
new, distinct "tenant alias" column is needed for users to type in.

## What Changes

- **BREAKING**: Add a `tenant_alias` column to `ccsuite_tenants.tenants` (unique,
  case-insensitive lookup) — a new, user-facing identifier distinct from the internal
  `tenant_id` primary key, which does not exist in the schema today.
- **BREAKING**: `POST auth/login` and `POST auth/forgot-password` now require a
  `tenantAlias` field in the request body. The tenant is resolved by looking up
  `tenant_alias` → `tenant_id` instead of reading `process.env.TENANT_ID`. An
  unrecognized alias is treated the same as invalid credentials / a non-existent email
  (no tenant-enumeration leak).
- `POST auth/refresh` stops trusting `process.env.TENANT_ID` to select which tenant's key
  pair to verify a refresh token against — it now reads the (unverified) `tenantId` claim
  already embedded in the refresh token itself, mirroring the pattern the Authorizer
  already uses for the custom-provider token path. This is a required fix, not optional:
  once `TENANT_ID` stops being a single trustworthy environment value, `refresh` would
  silently break for every tenant except whichever one the env var happens to hold.
- `03-frontEnd`: add a "Tenant" input to `LoginPage` and `ForgotPasswordPage`, and thread
  it through `AuthService.login()` / `AuthService.requestPasswordReset()` as `tenantAlias`.
- `POST auth/reset-password` is **not** changed to accept a tenant alias — the reset token
  itself (a UUID, already unique per user) is sufficient to resolve the correct user
  without an additional tenant input; seeing this while reviewing `resetPassword.ts`
  during scoping is noted in `design.md` but is not part of this change's `What Changes`.

## Capabilities

### New Capabilities
- `tenant-alias-login`: the `tenant_alias` column, its resolution in `login` and
  `forgot-password`, the `refresh` fix, and the corresponding frontend "Tenant" input on
  the login and forgot-password screens.

### Modified Capabilities
- `password-reset-flow` (from `reset-password-frontend-flow`, not yet synced to
  `openspec/specs/`): no requirement changes — `resetPassword.ts`'s contract is untouched.
  Not listed as modified since no delta applies; called out here only to record that this
  proposal considered and explicitly excluded it.

## Impact

- **Affected repos**: `16-CC_SUITE_SERVICES` (`auth-api`, `Database/ccsuite_tenants.script.sql`,
  `layers/database` tenant model) and `03-frontEnd` (`login`, `forgot-password` screens,
  `AuthService`).
- **Database**: additive Liquibase changeset on `ccsuite_tenants.tenants` (`tenant_alias`
  column + unique index). No drop/rename of existing columns.
- **APIs**: `POST auth/login` and `POST auth/forgot-password` request bodies gain a
  required `tenantAlias` field — this is a breaking contract change for any existing
  caller (today, only `03-frontEnd`, updated in this same change).
- **Out of scope**: `google.ts` (Google Sign-In) and `keycloakConfig.ts`/the Keycloak
  token-validation branch in `authorizer.ts` keep reading `process.env.TENANT_ID`. Per
  `.claude/doc/auth-screens-migration/frontend.md`, Google/Keycloak SSO were already
  explicitly not ported to `03-frontEnd` (no UI calls these endpoints today), so this is a
  documented, low-risk gap rather than a silent one — tracked as a follow-up in
  `design.md`'s Open Questions, not fixed here.
- **Out of scope**: the reset-password screen/endpoint (already covers tenant correctness
  implicitly via the reset token; see `design.md`).
