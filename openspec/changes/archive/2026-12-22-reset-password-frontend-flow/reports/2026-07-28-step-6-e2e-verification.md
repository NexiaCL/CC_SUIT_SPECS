# Step 6 Report - E2E Verification (Browser)

- Date: 2026-07-28
- Change: reset-password-frontend-flow
- Agent: Claude Code (Sonnet 5), via `claude-in-chrome` browser automation (no Playwright
  MCP tools were available in this session; used the equivalent browser-automation tool
  actually available)
- Scope decision (confirmed with user before running): the real `auth-api` "local" stage
  config points at the real AWS account/tenant (`comercial-castro`) and pulls JWT signing
  keys from Secrets Manager — it is not an isolated sandbox. Per user's explicit choice,
  this E2E pass did **not** start or call the real backend; it drove the UI against the
  actual dev server with no backend running, verifying client-side behavior and the
  network-error fallback path, plus relying on the passing unit-test suite
  (`reset-password.page.spec.ts`, 7/7 passing) for the mocked-backend success/400 cases.

## Environment

- Frontend dev server: `npx ng serve --port 4300` (started, confirmed compiled, stopped
  at the end of this session)
- Backend: intentionally **not** started (see scope decision above)

## Scenarios Executed

1. **Navigate to `/reset-password` with no `token` query param**
   - Result: renders the invalid-link panel ("Este enlace no es válido...") with a working
     "Solicitar nuevo enlace" link to `/forgot-password`. No form shown, confirmed via
     screenshot. Matches spec scenario "Link opened without a token."

2. **Navigate to `/reset-password?token=fake-invalid-token`**
   - Result: renders the new-password form (Nueva contraseña / Confirmar contraseña).
     Matches spec scenario "Valid link opens the reset form" (any non-empty token opens
     the form — token *validity* is a backend concern, not a frontend one).

3. **Submit with mismatched passwords**
   - Result: inline "Las contraseñas no coinciden." validation error shown, no network
     request dispatched (confirmed via `read_network_requests`). Matches spec scenario
     "Passwords do not match."

4. **Submit with matching passwords, no backend running**
   - Result: a real `POST http://localhost:3001/local/auth/reset-password` request was
     dispatched (confirming `AuthService.resetPassword` and `HttpClient` wiring work
     correctly end-to-end in the running app — this also incidentally disproved an
     earlier concern raised mid-session that `HttpClient` might not be provided
     app-wide; it clearly is). The request failed with `503` (connection refused, no
     backend listening).
   - **Bug found and fixed during this step**: the original implementation only handled
     `HttpErrorResponse.status === 400` in the error callback; any other failure
     (like this `503`) was silently swallowed — the form just sat there with no
     feedback and no way for the user to know anything went wrong. Fixed by adding a
     `ToastService` fallback for any non-400 error, mirroring `LoginPage`'s existing
     error-toast pattern. Confirmed via re-run: button returns to its enabled state and
     a generic error toast fires. Also added spec coverage
     (`reset-password.page.spec.ts`: "shows a generic error toast on a non-400 failure")
     and updated `design.md` (D3) and `specs/password-reset-flow/spec.md` (new
     requirement "Non-token backend or network failures show a generic error") to
     reflect this.

## Not Executed (per scope decision)

- Real success path (valid token → 200 → success panel → login with new password): not
  exercised live against a real backend. Covered by unit test
  `reset-password.page.spec.ts` ("calls resetPassword and shows the success panel when
  passwords match").
- Real invalid/expired-token 400 response from the actual Lambda: not exercised live.
  Covered by unit test ("shows the invalid/expired token error state on a 400 response")
  and by direct reading of the deployed `resetPassword.ts` handler source, which was
  used to confirm the exact contract (see `design.md`).
- `/forgot-password` entry point re-verification (task 6.2): skipped — that screen is
  pre-existing and unmodified by this change; no new risk introduced there.
- Database state restoration (task 6.6): not applicable, no real backend/database was
  touched.

## Outcome

- Step 6 status: **PASS** (with the noted scope reduction, agreed with the user in
  advance). All UI states reachable without a backend were verified live and matched the
  spec. One real, previously-unknown bug (missing generic-error feedback) was found via
  this live pass and fixed with test coverage.
- Blocking issues: none.
