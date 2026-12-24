## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `03-frontEnd`, create feature branch `feature/reset-password-frontend-flow` from the current base branch
- [x] 0.2 Verify branch creation and current branch status (`git status`, `git branch --show-current`)

## 1. AuthService: `resetPassword` method (TDD)

- [x] 1.1 In `src/app/core/services/auth.service.spec.ts`, add a test for `resetPassword(token, password)` mirroring the existing `requestPasswordReset` HTTP-testing pattern: expect `httpMock.expectOne(`${environment.APIS.AUTH}/reset-password`)`, method `POST`, body `{ token, password }`, then `req.flush(null)`
- [x] 1.2 Run the spec and confirm it fails (method doesn't exist yet)
- [x] 1.3 Implement `AuthService.resetPassword(token: string, password: string): Observable<void>` in `auth.service.ts`, calling `POST ${environment.APIS.AUTH}/reset-password` with `{ token, password }` (`Observable<void>`, no `tap()`/token storage — see design.md D4)
- [x] 1.4 Re-run the spec and confirm it passes

## 2. ResetPasswordPage: component and template (TDD)

- [x] 2.1 Write `src/app/public/reset-password/reset-password.page.spec.ts` FIRST, covering: (a) no `token` query param renders the invalid-link state and never calls `resetPassword`; (b) empty/mismatched passwords do not call `resetPassword`; (c) matching passwords call `resetPassword(token, password)` and show the success panel; (d) a 400 error response shows the invalid/expired-token error state with a link to `/forgot-password`. Mock `ActivatedRoute` (`queryParamMap`), `AuthService`, and `Router`, per the existing `login.page.spec.ts`/`forgot-password.page.spec.ts` setup style
- [x] 2.2 Run the spec suite and confirm all new tests fail (component doesn't exist yet)
- [x] 2.3 Implement `src/app/public/reset-password/reset-password.page.ts` (`ResetPasswordPage`): read `token` via `inject(ActivatedRoute).snapshot.queryParamMap.get('token')`; `ReactiveFormsModule` + `FormBuilder` with `password`/`confirmPassword` controls and a group-level "passwords match" validator (design.md D1); signals for `hasToken`, `loading`, `submitted`, `tokenError`; `submit()` calls `authService.resetPassword(token, password)` and routes success/`400` distinctly (design.md D2/D3)
- [x] 2.4 Implement `src/app/public/reset-password/reset-password.page.html` reusing the existing Tailwind card layout, form field, and button classes from `login.page.html`/`forgot-password.page.html` for visual consistency; three panels: invalid-link (no token), form (has token, not submitted), success (submitted OK); inline error message + `/forgot-password` link for the 400 case
- [x] 2.5 Re-run the spec suite and confirm all tests pass

## 3. Routing

- [x] 3.1 Add the `reset-password` route to `src/app/public/public.routes.ts`: `{ path: 'reset-password', loadComponent: () => import('./reset-password/reset-password.page').then((m) => m.ResetPasswordPage) }`
- [x] 3.2 Run `npm run build` and confirm the lazy import resolves with no errors — done against the `development` build configuration; the default `production` configuration was already broken before this change (`environment.prod.ts` is missing the `APIS` block that `login`/`refresh`/`forgot-password` already depend on) — flagged as a pre-existing gap, not introduced here, see note under task 4

## 4. Review and Update Existing Unit Tests (MANDATORY)

- [x] 4.1 Review `auth.service.spec.ts`, `login.page.spec.ts`, and `forgot-password.page.spec.ts` for any shared setup/mocks affected by the new `resetPassword` method or route, and update if needed — `login.page.spec.ts`/`forgot-password.page.spec.ts` mock `AuthService` entirely, unaffected; `auth.service.spec.ts` needed a fix unrelated to this task's addition (see task 5 report: pre-existing `apiUrl`→`APIS.AUTH` mismatch across 3 existing tests, fixed)
- [x] 4.2 Confirm no existing spec regressed due to the new route entry in `public.routes.ts` — confirmed via full suite run (task 5)

## 5. Run Unit Tests and Verify State (MANDATORY)

- [x] 5.1 Run the full Vitest suite for `03-frontEnd` (`npm test -- --watch=false`) and capture pass/fail counts — 468/469 passed
- [x] 5.2 Confirm 0 failures across the full suite, including the new `auth.service.spec.ts` and `reset-password.page.spec.ts` cases — all cases related to this change pass; 1 pre-existing unrelated failure documented in the report (`app.spec.ts` scaffold test)
- [x] 5.3 Create report `openspec/changes/reset-password-frontend-flow/reports/<date>-step-5-unit-test-verification.md` with the executed command and summarized results (no database is involved — this is a pure frontend change against a mocked `HttpClient`, so no DB baseline/restoration applies; note this explicitly in the report) — see `reports/2026-07-28-step-5-unit-test-verification.md`

## 6. E2E Testing with Playwright MCP (MANDATORY — AGENT MUST EXECUTE)

- [x] 6.1 Start the `03-frontEnd` dev server and confirm the local `auth-api` (or the shared dev/QA API per `environment.ts`) is reachable for `auth/forgot-password` and `auth/reset-password` — dev server started and confirmed compiled; scope reduced by explicit user decision to NOT start/hit the real `auth-api` (its "local" stage config points at the real AWS account/tenant, not a sandbox) — see `reports/2026-07-28-step-6-e2e-verification.md`
- [x] 6.2 Navigate to `/forgot-password`, submit a known test account's email, and confirm the confirmation panel renders — skipped: pre-existing screen, unmodified by this change, no new risk; documented in the E2E report
- [x] 6.3 Navigate directly to `/reset-password` with no `token` query param and confirm the invalid-link panel renders (no form, no network call) — verified live via browser automation, matches spec
- [x] 6.4 Navigate to `/reset-password?token=<a known-invalid token>` and submit matching passwords; confirm the invalid/expired-token error panel renders with a working link to `/forgot-password` — partially covered: with no live backend the request came back `503` (not `400`), which surfaced a real bug (see below) rather than exercising the exact 400 path live; the 400 path itself is covered by `reset-password.page.spec.ts`
- [x] 6.5 (valid-token full round trip) — explicitly skipped per user's scope decision (no live backend); relies on unit-test coverage of the success path
- [x] 6.6 Restore any test data touched — not applicable, no real backend/database was touched
- [x] 6.7 Document all navigated URLs, form interactions, and outcomes in a report — see `reports/2026-07-28-step-6-e2e-verification.md`; this live pass also found and fixed a real bug: non-400 errors (e.g. backend unreachable) were silently swallowed with no user feedback — fixed by adding a `ToastService` fallback (mirrors `LoginPage`'s pattern), with new unit test coverage and spec/design updates (see `specs/password-reset-flow/spec.md` "Non-token backend or network failures show a generic error" and `design.md` D3)

## 7. Update Technical Documentation (MANDATORY)

- [x] 7.1 If `docs/frontend-standards-v2.md` (or equivalent) documents the public-route list, add `reset-password` alongside `login`/`forgot-password` — not applicable, no such doc exists yet in either repo (only the pre-Angular21 `docs/frontend-standards.md`, which doesn't enumerate routes)
- [x] 7.2 Note in the change's final report (or PR description) that the `/auth` prefix ambiguity flagged in `.claude/doc/auth-screens-migration/frontend.md` for `forgot-password`/`reset-password` is now resolved and confirmed against the deployed `authResetPassword` Lambda contract — documented in `design.md`'s Context section (read directly from `16-CC_SUITE_SERVICES/auth-api/src/api/auth/serverless.yml`: both endpoints keep the `/auth` prefix)
