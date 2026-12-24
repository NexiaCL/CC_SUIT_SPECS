## Context

`03-frontEnd` already has `LoginPage` and `ForgotPasswordPage` under
`src/app/public/`, wired into `publicRoutes` (`src/app/public/public.routes.ts`), with
`AuthService.requestPasswordReset(email)` calling
`POST ${environment.APIS.AUTH}/forgot-password`. That Lambda
(`16-CC_SUITE_SERVICES/auth-api/src/api/auth/forgotPassword.ts`) always responds `200`
(email-enumeration prevention) and, when the account exists, emails a link:
`${FRONT_END_URL}/reset-password?token=${resetToken}`.

The consuming endpoint already exists and is deployed: `authResetPassword`
(`16-CC_SUITE_SERVICES/auth-api/src/api/auth/resetPassword.ts`,
`serverless.yml` path `auth/reset-password`, method `POST`). Confirmed contract (read
directly from source, not inferred):
- Request: `{ token: string, password: string }`
- `400` `{ message: 'token and password are required' }` when either field is missing
- `400` `{ message: 'Invalid or expired token' }` when the token doesn't match a user or
  `resetTokenExpiresAt` has passed
- `200` `{ message: 'Password updated successfully' }` on success; the Lambda also clears
  `resetToken`/`resetTokenExpiresAt` and resets `failedAttempts`/`lockedUntil`, so the
  token is single-use.

This confirms `environment.APIS.AUTH` (which already includes the `/auth` segment, e.g.
`http://localhost:3001/local/auth`) is the correct base for `/reset-password`, resolving
the "prefix uncertain" flag left in the earlier login/forgot-password port
(`.claude/doc/auth-screens-migration/frontend.md`) — both `forgot-password` and
`reset-password` keep the `/auth` prefix, they are not bare paths.

## Goals / Non-Goals

**Goals:**
- Add `ResetPasswordPage` at route `/reset-password`, reading `token` from the query
  string, matching the exact URL shape the backend email already sends.
- Add `AuthService.resetPassword(token, password)` against the confirmed contract above.
- Surface the three backend outcomes distinctly: missing/invalid link (no token in URL),
  invalid/expired token (400 from the API), and success.
- Reuse existing screen conventions (`ForgotPasswordPage`'s Tailwind card layout,
  `ReactiveFormsModule` + `FormBuilder`, signal-based `loading`/state) for visual and code
  consistency with `login`/`forgot-password`.

**Non-Goals:**
- No changes to the backend `authResetPassword` Lambda — it is already correct and
  deployed.
- No password-strength meter or complex policy UI beyond simple required + minLength
  validation and a client-side "passwords match" check — the backend does not enforce a
  policy beyond hashing whatever is sent, so the frontend is the only enforcement point,
  but keeping it minimal matches the existing login/forgot-password screens' validation
  depth.
- No "resend link" action embedded in this screen; the invalid/expired state links back to
  `/forgot-password`, which already covers that flow.

## Decisions

**D1 — Password match validation as a form-level (group) validator, not a field
validator.** The "confirm password" check depends on two sibling controls, so it must be
attached to the `FormGroup`, not to either control individually. Alternative considered:
compare values manually in `submit()` and set an ad-hoc error signal — rejected because
it duplicates the existing `errors` signal pattern used in `LoginPage`
(`buildErrors()`/`messageFor()`) inconsistently; a group validator lets the template use
the same `@if (form.errors?.[...])` idiom already established for control-level errors.

**D2 — Missing `token` query param is a template-level guard, not a form validator.**
Read `token` via `inject(ActivatedRoute).snapshot.queryParamMap.get('token')` in the
constructor/field initializer. If absent, skip building the form entirely and render an
"invalid link" panel (mirrors `ForgotPasswordPage`'s `@if (!submitted()) {...} @else
{...}` two-panel pattern, but gated on `hasToken()` instead of `submitted()`). Alternative
considered: still show the form and reject on submit — rejected, since a token-less
`/reset-password` visit is never a valid state (the backend requires `token`), so failing
fast avoids a pointless round-trip.

**D3 — Distinguish "invalid/expired token" (400 from API) from generic network errors.**
The backend's only documented failure mode for a present token is `400` with a specific
message. Show that message's Spanish-copy equivalent inline (not a toast), with a link to
`/forgot-password` to request a new one — this is an actionable recovery path, unlike
`LoginPage`'s generic error toast for bad credentials (which has no equivalent recovery
action). Alternative considered: reuse `ToastService` like `LoginPage` for the 400 case —
rejected because the error here needs a persistent recovery link, not a 3-second toast.
For any non-400 failure (network error, backend unreachable, 5xx), fall back to
`ToastService` exactly like `LoginPage` does — confirmed necessary during implementation:
manual testing against a backend that was down (503) showed the form silently doing
nothing on error with no toast fallback, leaving the user with no feedback at all. This
is not a recovery-path case like the 400 (there's nothing actionable to link to), so a
transient toast is the right fit, matching `LoginPage`'s existing pattern for
non-recoverable errors.

**D4 — `resetPassword()` returns `Observable<void>`, mirroring `requestPasswordReset()`.**
The success body (`{ message: 'Password updated successfully' }`) isn't needed by the UI;
following the existing `Observable<void>` convention for one-shot auth actions keeps the
service surface consistent (see `.claude/doc/auth-screens-migration/frontend.md` §3.1's
rationale for `requestPasswordReset`).

## Risks / Trade-offs

- **[Risk] A token can be reused across two open tabs/attempts before either submits** —
  the Lambda clears the token on first successful use, so the second submission would
  correctly fail with "Invalid or expired token." → **Mitigation**: none needed in the
  frontend; this is already the correct, safe backend behavior, and D3's error panel
  surfaces it clearly (with a link to request a new one).
- **[Risk] Client-only password confirmation adds no server-side guarantee** — a
  network-tools user could submit mismatched intent server-side, but the backend has no
  "confirm" field at all (by design, it only takes the final `password`). → **Mitigation**:
  accepted; this matches the backend contract exactly, confirmation is purely a UX
  safeguard against typos, consistent with the Non-Goals above.

## Migration Plan

Additive only — new route, new page, new service method. No existing route or component
is modified beyond adding one route entry to `publicRoutes`. Rollback is deleting the new
files and route entry; no data or backend changes to revert.
