# Step 12 Report - Manual Endpoint Testing (Deferred)

- Date: 2026-07-28
- Change: auth-tenant-alias-login
- Agent: Claude Code (Sonnet 5)

## Decision

Live curl testing against `auth-api`'s `login`/`forgot-password`/`refresh` endpoints was
explicitly **not performed**, by the user's own choice when asked. Starting `auth-api`
even locally (`stage: local`) still requires:
- Real AWS credentials (Secrets Manager, for `getTenantJwtKeyPair`)
- A live connection to the shared `ccsuite_tenants` MySQL database (`config.local.json`'s
  `TENANT_ID`/`BDHost` point at real, non-disposable resources — confirmed during the
  prior `reset-password-frontend-flow` change's E2E step)

No safe, isolated way to run these endpoints exists in this session without either (a)
real credentials the user would need to provide, or (b) building out a mocked
`serverless-offline` stub of the DB/Secrets Manager layers, which the user did not choose
either.

## What Covers This Instead

Given the endpoints' full logic (request validation, tenant resolution, generic-error
branching, JWT issuance) is exercised end-to-end at the handler level with the database
and JWT-signing layers mocked, the following automated tests substitute for live curl
verification of the same request/response contracts:

- `src/api/auth/tests/login.test.ts` — 8 cases including valid login, unrecognized
  `tenantAlias` (401 generic), missing `tenantAlias` (400)
- `src/api/auth/tests/passwordReset.test.ts` — `forgot-password` describe block, 6 cases
  including unrecognized `tenantAlias` (200 generic success), missing `tenantAlias` (400)
- `src/api/auth/tests/refresh.test.ts` — 5 cases including tenant resolution from the
  token's own claim with `TENANT_ID` explicitly unset
- `src/lib/jwt.test.ts` — 7 cases including real RS256 signature verification proving a
  claimed-tenant mismatch actually fails (not just mocked away)

All 53 backend tests pass (see
`reports/2026-07-28-step-11-unit-test-and-db-verification.md`).

## Follow-up

Live curl verification against a real/disposable `auth-api` deployment remains an open
item, to be picked up once real DB/AWS credentials or an approved disposable test tenant
are available. Not a blocker for this change's completeness per the user's explicit
decision.
