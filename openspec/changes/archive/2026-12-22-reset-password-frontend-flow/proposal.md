## Why

The `03-frontEnd` Angular app already ships the "forgot password" request screen
(`ForgotPasswordPage`), which emails users a link to `/reset-password?token=...`. That
route does not exist yet, so the email link 404s and users can never actually complete a
password reset. The backend side is already built and deployed: `auth-api`'s
`authResetPassword` Lambda (`POST auth/reset-password`) validates the token, checks
expiry, hashes the new password, and clears the reset token. This change closes the loop
by adding the missing frontend screen that consumes that endpoint.

## What Changes

- Add a new public route `/reset-password` in `03-frontEnd` that reads the `token` query
  parameter from the URL sent in the forgot-password email.
- Add a `ResetPasswordPage` screen with a new-password + confirm-password form
  (client-side match validation) that calls the backend to set the new password.
- Add `AuthService.resetPassword(token, password)` calling
  `POST ${environment.APIS.AUTH}/reset-password`, matching the confirmed backend
  contract (`auth/reset-password`, body `{ token, password }`).
- Handle the backend's error response for an invalid/expired token (400) with a clear
  on-screen message and a way back to `/forgot-password` to request a new link, instead of
  a generic failure state.
- On success, show a confirmation state and let the user proceed to `/login`.
- Missing/absent `token` query parameter is handled as an immediate invalid-link state
  (no form shown, no API call attempted).

## Capabilities

### New Capabilities
- `password-reset-flow`: end-to-end reset-password screen in `03-frontEnd` — token
  extraction from the email link, new-password form with confirmation, success/error
  states, and the `AuthService` method that calls the existing `authResetPassword`
  backend endpoint.

### Modified Capabilities
(none — no existing spec covers this screen; `login`/`forgot-password` screens exist in
code but have no OpenSpec capability spec to modify)

## Impact

- **Affected code**: `03-frontEnd` only —
  `src/app/public/reset-password/` (new page + spec), `src/app/core/services/auth.service.ts`
  (new `resetPassword` method + spec addition), `src/app/public/public.routes.ts` (new
  route entry).
- **Backend**: none — `auth-api`'s `authResetPassword` Lambda
  (`16-CC_SUITE_SERVICES/auth-api/src/api/auth/resetPassword.ts`,
  `POST auth/reset-password`) is already implemented and deployed; this change only wires
  the frontend to consume it.
- **APIs consumed**: `POST ${environment.APIS.AUTH}/reset-password` with
  `{ token: string, password: string }`, returning `200` on success or `400` with
  `{ message: 'Invalid or expired token' }` when the token is invalid/expired.
- **Dependencies**: none new — reuses `HttpClient`, `ReactiveFormsModule`, `ToastService`,
  and `Router`, all already present in `03-frontEnd`.
