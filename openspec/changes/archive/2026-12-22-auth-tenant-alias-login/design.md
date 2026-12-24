## Context

`auth-api` (`16-CC_SUITE_SERVICES/auth-api`) is deployed once per environment/customer,
with `TENANT_ID` baked into that environment's config (`config.local.json`:
`TENANT_ID: "comercial-castro"`). Every handler that authenticates fresh credentials reads
this env var directly:

- `login.ts:21` — `const tenantId = process.env.TENANT_ID!;`
- `forgotPassword.ts:19` — same
- `refresh.ts:19` — same, used to pick which tenant's key pair verifies the refresh token
- `google.ts:19`, `authorizer.ts:70` (custom-issuer branch), `keycloakConfig.ts:10` — same

The underlying schema (`ccsuite_tenants`, per `tenant-users-centralization`) already
supports many tenants sharing one database (`tenants`, `tenant_users`,
`tenant_config`, all keyed by `tenant_id`), and the JWT-signing layer
(`lib/secrets.ts#getTenantJwtKeyPair(tenantId)`) is already parameterized per tenant, not
env-bound. Only the *request-time resolution* of "which tenant is this" is hardcoded.
`getUserByEmail(tenantId, email)` (`lib/db.ts`) already scopes correctly by tenant via the
`tenant_users` join — it only needs the right `tenantId` passed in.

The `tenants` table (`Database/ccsuite_tenants.script.sql`, changeset `tenants-1`) has:
```
tenant_id       VARCHAR(45) PK
tenant_nombre   VARCHAR(150)
tenant_activo   TINYINT(1)
created_at, updated_at
```
No column exists today for a user-facing identifier distinct from `tenant_id` — this is
exactly the gap the user flagged ("ese alias no existe actualmente en el modelo de
tenants config").

`resetPassword.ts`'s `getUserByResetToken(token)` (`lib/db.ts`) does a global,
non-tenant-scoped lookup by the reset token alone. This was already true before this
change (an existing, independent characteristic of `reset-password-frontend-flow`'s
backend dependency, not introduced here) — noted in Decisions below for why it does not
need a `tenantAlias` input.

## Goals / Non-Goals

**Goals:**
- Let one deployed `auth-api` stack serve multiple tenants, resolving the tenant per
  request from a value the user supplies, not from a fixed environment variable.
- Add a `tenant_alias` column to `tenants`: a distinct, user-facing, human-typeable
  identifier, decoupled from the internal `tenant_id` primary key.
- Update `login` and `forgot-password` (`auth-api` + `03-frontEnd`) to resolve the tenant
  from this alias.
- Fix `refresh` so it does not silently break once `TENANT_ID` is no longer a single
  trustworthy value for every caller.

**Non-Goals:**
- Migrating `google.ts`, `keycloakConfig.ts`, or the Keycloak branch of
  `authorizer.ts#authorize()` off `process.env.TENANT_ID`. Per
  `.claude/doc/auth-screens-migration/frontend.md`, Google/Keycloak SSO were explicitly
  not ported to `03-frontEnd` — no shipped UI calls these endpoints today, so this is a
  known, low-risk, explicitly-tracked gap (Open Questions), not a silent one.
- Changing `resetPassword.ts` to accept a `tenantAlias`. The reset token is a UUID v4,
  globally unique in practice, and already uniquely identifies one `users` row
  (`getUserByResetToken`) — adding a tenant filter here would be redundant defense-in-depth
  with no correctness benefit, and the user's request did not ask for it (only "login" and
  "recordar contraseña" [forgot-password] were named).
- Removing or renaming `tenant_id` itself, or changing it from the PK. `tenant_alias` is
  purely additive.
- Retroactively backfilling `tenant_alias` for any tenant beyond the bootstrap tenant
  (`nexiacl`) — this proposal ships the column and resolution logic; populating aliases
  for additional real tenants is an operational/data task, not a code task.

## Decisions

**D1 — `tenant_alias` is a new column on `tenants`, not a reuse of `tenant_id`.**
`tenant_id` today already looks alias-like in practice (`"comercial-castro"`,
presumably `"nexiacl"` for the bootstrap tenant per `tenant-users-centralization`), which
could tempt reusing it directly as the login-time input. Rejected: `tenant_id` is the
primary key referenced by every other `ccsuite_tenants` table (`tenant_users`, `roles`,
`tenant_config`, `tenant_modules`) and by cross-schema soft references elsewhere:
coupling a PK to "whatever string a user types at a login screen" removes the freedom to
ever normalize/correct a display-facing identifier without a cascading PK rename. A
separate `tenant_alias VARCHAR(80) NOT NULL UNIQUE` column keeps the PK stable and
internal while giving the login flow its own, independently-editable identifier. Matches
the user's explicit framing: the alias "doesn't currently exist," implying an addition,
not a repurposing of `tenant_id`.

**D2 — Alias lookup is case-insensitive; stored value is normalized lowercase.**
Users will not reliably remember exact casing. `tenant_alias` is stored lowercase
(enforced at write time, not a MySQL case-insensitive collation change, since the
project's existing schema does not customize collations elsewhere) and every lookup
lowercases its input before querying. Alternative considered: a case-insensitive unique
index via collation — rejected, avoids introducing a project-wide collation deviation for
one column.

**D3 — Unknown alias fails exactly like invalid credentials / a non-existent email, not
with a distinct error.**
`login` already returns the same "Invalid credentials" message whether the user doesn't
exist or the password is wrong (no user-enumeration leak — existing behavior, unchanged).
Extending that principle: an unrecognized `tenantAlias` returns the same generic error,
not "Tenant not found." Otherwise the endpoint becomes an oracle for discovering which
tenant aliases exist by brute-forcing the field, before even reaching the
email/password. `forgot-password` already returns the same success response regardless
of whether the email exists (email-enumeration prevention); an unrecognized alias there
also returns that same generic success response, for the identical reason — one more
case of "don't let this field distinguish valid from invalid tenants."

**D4 — `refresh.ts` resolves `tenantId` from the refresh token's own (unverified) claim,
mirroring `authorizer.ts`'s existing `decodeUnverified` pattern, instead of any request
body field or the env var.**
The refresh token itself already carries `tenantId` in its payload
(`jwt.ts#issueTokenPair`'s refresh-token claims). `verifyRefreshToken(refreshToken,
tenantId)` needs `tenantId` *before* verification, purely to select which tenant's public
key to verify against — this is the same bootstrapping problem `authorizer.ts` already
solved for the custom-provider path via `decodeUnverified()` (decode without verifying,
read the claimed tenant, then verify against that tenant's actual key; a forged claim
simply fails verification against the wrong key, so this is safe). `refresh.ts` gets the
same two-step treatment: decode the JWT payload without verification to read `tenantId`,
then call `verifyRefreshToken` with that value. This makes `refresh` correct in a
multi-tenant deployment without needing the frontend to resend a `tenantAlias` on every
refresh call (the token already knows its own tenant) and removes `refresh.ts`'s last
`process.env.TENANT_ID!` dependency. Alternative considered: have the frontend send
`tenantAlias` on every refresh call too, resolved the same way as login — rejected,
`AuthService.refresh()` today only sends `{ refreshToken }` with no user interaction at
refresh time (it's called silently by the interceptor on a 401), so there's no natural
place to source a fresh alias input from, and the token already contains the answer.

**D5 — Frontend: `tenantAlias` is a required text input added to `LoginPage` and
`ForgotPasswordPage`, not inferred from subdomain/URL.**
`03-frontEnd` is a single SPA served from one origin (no per-tenant subdomain routing
exists or is in scope here — see `frontend-angular21-consolidation`). Simplest correct
option matching the user's explicit ask ("para que el usuario en el login pueda inputar
ese alias") is a plain form field, validated `required`, positioned above email/password
on both screens (order matches the resolution order: tenant, then identity). Alternative
considered: persist the last-used alias in `localStorage` to prefill it on return visits
— worth doing but not required by the request; noted as a nice-to-have, not included in
`tasks.md` to keep this change minimal.

## Risks / Trade-offs

- **[Breaking API change]** `login`/`forgot-password` request bodies gain a required
  field → **Mitigation**: only one real caller exists (`03-frontEnd`), updated in the same
  change; both repos are edited together, not staged across a compatibility window.
- **[Alias/tenant_id divergence confusion]** having two different tenant identifiers
  (`tenant_id` internal, `tenant_alias` user-facing) could confuse future readers of the
  schema → **Mitigation**: column comment in the Liquibase changeset explicitly states the
  distinction (mirrors the commenting style already used throughout
  `ccsuite_tenants.script.sql`).
- **[`refresh.ts`'s decode-before-verify step could be miscopied as "trust the claim"]** →
  **Mitigation**: `tasks.md` requires the same unit-test pattern `authorizer.test.ts`
  already uses to prove a forged/mismatched `tenantId` claim fails verification (wrong
  key → `jwt.verify` throws), not just that the happy path works.
- **[Google/Keycloak paths left on the old env-var pattern]** → **Mitigation**: explicitly
  documented in Non-Goals and Open Questions rather than silently inconsistent; these
  paths are unreachable from the current shipped frontend, so the risk is latent, not
  active.

## Migration Plan

1. Add Liquibase changeset `tenants-21` on `ccsuite_tenants.script.sql`: `ALTER TABLE
   tenants ADD COLUMN tenant_alias VARCHAR(80) NOT NULL, ADD UNIQUE INDEX
   uq_tenants_tenant_alias (tenant_alias)`. Since the only existing row is the bootstrap
   tenant (`nexiacl`, per `tenant-users-centralization`), the same changeset seeds
   `tenant_alias = 'nexiacl'` for it in a follow-up `UPDATE`, so `NOT NULL` can be applied
   without a nullable-then-backfill two-step (only one row exists, no production data risk
   per the same reasoning `tenant-users-centralization` used for its own migrations).
2. Add `getTenantIdByAlias(alias: string): Promise<string | null>` to `lib/db.ts`,
   querying `tenants` with the lowercased input.
3. Update `login.ts` and `forgotPassword.ts`: accept `tenantAlias` in the request body,
   resolve it via `getTenantIdByAlias`, and branch per D3 (unknown alias → same generic
   failure as today's unknown-email path) instead of reading `process.env.TENANT_ID`.
4. Update `refresh.ts` per D4: decode (without verifying) the refresh token to read its
   `tenantId` claim, then proceed as today.
5. Update `03-frontEnd`: add the "Tenant" field to `LoginPage`/`ForgotPasswordPage` forms,
   thread `tenantAlias` through `AuthService.login(tenantAlias, email, password)` and
   `AuthService.requestPasswordReset(tenantAlias, email)`.
6. Rollback: the DB change is additive (new nullable-turned-`NOT NULL` column on a
   single-row table) — rollback is dropping the column. The API/frontend changes are a
   coordinated pair; rollback means reverting both together (the breaking body-shape
   change means an old frontend cannot call a new backend, or vice versa, without
   breaking login entirely — there is no partial-rollback path, matching D-level risk
   already accepted in Risks above).

## Open Questions

- **Google/Keycloak `TENANT_ID` env-var dependency** — tracked, not resolved here (see
  Non-Goals). Whoever eventually ports Google/Keycloak SSO to `03-frontEnd` must resolve
  this at the same time, since those flows have no `tenantAlias`-equivalent input today
  either.
- **Should `tenant_alias` be user-editable later (tenant admin settings)?** Not addressed
  by this change — today it is seeded once via the migration changeset with no admin UI
  to change it. Flagged as a natural follow-up, not a blocker.
