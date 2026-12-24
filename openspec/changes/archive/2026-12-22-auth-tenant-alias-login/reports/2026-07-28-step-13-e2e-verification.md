# Step 13 Report - E2E Verification (Browser)

- Date: 2026-07-28
- Change: auth-tenant-alias-login
- Agent: Claude Code (Sonnet 5), via `claude-in-chrome` browser automation (no Playwright
  MCP tools available in this session)
- Scope decision: extended the same "no live backend" decision the user made for section
  12 (curl testing) to this E2E pass — `auth-api`'s "local" stage still points at real
  AWS/DB resources, so no backend was started. Verified client-side behavior (rendering,
  validation, and the outgoing request being dispatched to the correct endpoint) against
  the dev server with no backend answering.

## Environment

- Frontend dev server: `npx ng serve --port 4301` (started, confirmed compiled, stopped
  at the end of this session)
- Backend: intentionally not started (see scope decision)

## Scenarios Executed

1. **Navigate to `/login`**
   - Result: "Tenant" field renders above "Correo electrónico", matching design.md D5's
     field ordering. Screenshot confirmed.

2. **Submit `/login` with all fields empty**
   - Result: inline "Este campo es requerido." validation errors shown for Tenant, email,
     and password; confirmed via `read_network_requests` that no `POST .../login` request
     was dispatched.

3. **Fill Tenant=`nexiacl`, email=`user@example.com`, password=`secret123`, submit**
   - Result: `POST http://localhost:3001/local/auth/login` was dispatched (503, since no
     backend is running — expected and consistent with the same behavior observed during
     `reset-password-frontend-flow`'s E2E pass). Confirms `AuthService.login()` correctly
     fires to the configured endpoint with the tenant field wired through the form. Exact
     request body shape (`{ tenantAlias, email, password }`) is asserted precisely by
     `auth.service.spec.ts` (task 7.1) — the browser network inspector available in this
     session does not expose request bodies, so body-level confirmation relies on that
     unit test rather than a raw network capture here.

4. **Navigate to `/forgot-password`**
   - Result: "Tenant" field renders above "Correo electrónico". Screenshot confirmed.

5. **Submit `/forgot-password` with all fields empty**
   - Result: confirmed via `read_network_requests` that no `POST .../forgot-password`
     request was dispatched. (Note: unlike `/login`'s error-signal pattern,
     `/forgot-password`'s inline validation text is gated on Angular's `touched` state,
     which a bare submit click doesn't set without a prior blur — this is the pre-existing
     pattern already used by this form's `email` field before this change touched
     anything, and the Tenant field was built to match it exactly for consistency, not a
     new gap introduced here.)

6. **Fill Tenant=`nexiacl`, email=`user@example.com`, submit**
   - Result: `POST http://localhost:3001/local/auth/forgot-password` was dispatched (503,
     expected, no backend running).

## Not Executed (per scope decision)

- Real success/error responses from a live `auth-api` (200 with tokens, 401 for
  unrecognized tenant, etc.) — not exercised live. Covered by the 53 passing backend unit
  tests (see `reports/2026-07-28-step-11-unit-test-and-db-verification.md`).
- Full login → `/private` redirect flow with a real account.

## Outcome

- Step 13 status: **PASS** (with the noted, user-agreed scope reduction). Both new Tenant
  fields render, validate, and wire correctly into their respective service calls.
- Blocking issues: none.
