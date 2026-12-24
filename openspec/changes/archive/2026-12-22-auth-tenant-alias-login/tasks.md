## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `16-CC_SUITE_SERVICES`, create feature branch `feature/auth-tenant-alias-login-backend` from the current base branch — created from `main`
- [x] 0.2 In `03-frontEnd`, create feature branch `feature/auth-tenant-alias-login-frontend` from the current base branch — `master` here is only an initial empty scaffold (no app code); created instead from `feature/reset-password-frontend-flow`, the branch that actually contains `LoginPage`/`ForgotPasswordPage`/`AuthService` (itself branched from `feature/frontend-angular21-consolidation`), since this change edits those exact files. Noted as a deliberate deviation from the literal task wording, not an oversight.
- [x] 0.3 Verify branch creation and current branch status in both repos (`git status`, `git branch --show-current`) — both clean, both on their new branches

## 1. Database: `tenant_alias` column (Liquibase)

- [x] 1.1 Add changeset `tenants-21` to `Database/ccsuite_tenants.script.sql`: `ALTER TABLE tenants ADD COLUMN tenant_alias VARCHAR(80) NULL`, followed by `UPDATE tenants SET tenant_alias = 'nexiacl' WHERE tenant_id = 'nexiacl'` (or the actual bootstrap tenant_id found in the live schema), then `ALTER TABLE tenants MODIFY tenant_alias VARCHAR(80) NOT NULL, ADD UNIQUE INDEX uq_tenants_tenant_alias (tenant_alias)` — split into nullable-then-backfill-then-constrain per the project's existing Liquibase pattern (see design.md Migration Plan step 1) — implemented as 3 changesets (`tenants-21`/`22`/`23`, one per step) rather than one, matching this file's existing granularity (each `ALTER`/`INSERT`/`UPDATE` elsewhere in the file is its own changeset)
- [x] 1.2 Add a Liquibase-changelog comment on the changeset explaining `tenant_alias` vs `tenant_id` (design.md D1), matching the commenting style already used in this file
- [x] 1.3 Confirm the changeset applies cleanly against the current schema state (dry-run/lint per this project's existing Liquibase verification approach used in `cc-suite-services-consolidation`/`tenant-users-centralization`) — no DB connection is configured in `Database/liquibase.properties` (no `url`/credentials committed, supplied externally at runtime), so a live `liquibase validate`/`update --dry-run` isn't possible without credentials this session doesn't have and shouldn't seek out; performed static verification instead: confirmed all 23 changeset IDs in the file are unique (`grep`-based check, no collisions) and the new changesets structurally match the file's existing formatted-SQL conventions

## 2. Backend: `getTenantIdByAlias` (TDD)

- [x] 2.1 Add a test file or extend an existing `lib/db` test (check `src/tests/` for an existing `db.test.ts`; create one if none exists) covering `getTenantIdByAlias(alias)`: returns the matching `tenant_id` for a known alias (case-insensitive), returns `null` for an unknown alias — **major pre-existing bug found and fixed first**: `src/tests/` doesn't match any test file's actual relative imports (e.g. `passwordReset.test.ts` imports `'../forgotPassword'` and `'../../../lib/db'`, which only resolve from `src/api/auth/tests/`, not `src/tests/`) — the ENTIRE Jest suite failed to even resolve modules, 0 tests could run, before this change touched anything. Relocated every test file to the directory its own imports actually point to (`git mv`): `google/login/refresh/passwordReset.test.ts` → `src/api/auth/tests/`, `authorizer.test.ts` → `src/api/authorizer/` (sibling of `authorizer.ts`), `users.test.ts` → `src/api/users/` (sibling of `create.ts`/`list.ts`/`update.ts`), `jwt.test.ts` → `src/lib/` (sibling of `jwt.ts`). Created the new `db.test.ts` at `src/lib/db.test.ts` (sibling of `db.ts`), matching the same convention as the relocated `jwt.test.ts`
- [x] 2.2 Run the test and confirm it fails (function doesn't exist yet) — confirmed: `TypeError: getTenantIdByAlias is not a function`
- [x] 2.3 Implement `getTenantIdByAlias(alias: string): Promise<string | null>` in `lib/db.ts`, lowercasing the input before querying `tenants.tenant_alias` (design.md D2)
- [x] 2.4 Re-run and confirm it passes — 3/3 pass

## 3. Backend: `login.ts` resolves tenant from `tenantAlias` (TDD)

- [x] 3.1 Update `src/tests/login.test.ts`: add `tenantAlias` to every request body fixture; mock `getTenantIdByAlias`; add a new test case "returns generic invalid-credentials error for an unrecognized tenantAlias" (design.md D3) — write this test first, confirm it fails — file is now at `src/api/auth/tests/login.test.ts` (task 2.1's relocation); also added a "missing tenantAlias -> 400" case; confirmed 3/8 red before implementing
- [x] 3.2 Update `login.ts`: read `tenantAlias` from the body (400 if missing, matching the existing `email`/`password`-required pattern), resolve it via `getTenantIdByAlias`, and if unresolved, return the same "Invalid credentials" `401` used for a bad email/password — replacing `const tenantId = process.env.TENANT_ID!;`
- [x] 3.3 Re-run `login.test.ts` and confirm all cases (existing + new) pass — 8/8 pass

## 4. Backend: `forgotPassword.ts` resolves tenant from `tenantAlias` (TDD)

- [x] 4.1 Update/find `src/tests/passwordReset.test.ts` (or split into a dedicated `forgotPassword.test.ts` if that file only covers `resetPassword.ts` — check first): add `tenantAlias` to request fixtures; mock `getTenantIdByAlias`; add a test "returns the same generic success response for an unrecognized tenantAlias" (design.md D3) — write first, confirm it fails — file (now at `src/api/auth/tests/passwordReset.test.ts`) covers both handlers in two `describe` blocks; only the `forgot-password` block was touched, `reset-password` block left untouched per design.md's explicit non-goal; also added a "missing tenantAlias -> 400" case; confirmed 3/10 red before implementing
- [x] 4.2 Update `forgotPassword.ts`: read `tenantAlias` from the body (400 if missing), resolve via `getTenantIdByAlias`; on an unresolved alias, skip straight to the existing generic-success response (same code path as "user not found / inactive") instead of calling `getUserByEmail` — replacing `const tenantId = process.env.TENANT_ID!;`
- [x] 4.3 Re-run and confirm all cases pass — 10/10 pass

## 5. Backend: `refresh.ts` resolves tenant from the token claim, not the environment (TDD)

- [x] 5.1 Update `src/tests/refresh.test.ts`: remove any reliance on `process.env.TENANT_ID` in the test setup; add a test "verifies against the tenant claimed in the refresh token's payload, independent of TENANT_ID env value" and a test "rejects a refresh token whose signature does not match its claimed tenantId" (design.md D4, mirrors `authorizer.test.ts`'s forged-issuer coverage) — write first, confirm they fail — split across two files for the right fidelity: `src/api/auth/tests/refresh.test.ts` (handler orchestration, `verifyRefreshToken` mocked, added tenant-from-token-claim + malformed-token cases) and `src/lib/jwt.test.ts` (real RS256 crypto, two distinct per-tenant key pairs, added `decodeUnverified` coverage + the actual wrong-key-fails-verification proof — this needs real signature verification to be meaningful, which the handler-level mocked test can't provide); confirmed 2/5 red in `refresh.test.ts` before implementing
- [x] 5.2 Implement the decode-before-verify step in `refresh.ts`: reuse (or extract to `lib/jwt.ts` if cleaner, matching `authorizer.ts`'s existing `decodeUnverified` shape) an unverified base64 JWT payload decode to read `tenantId`, then call `verifyRefreshToken(refreshToken, decodedTenantId)` — remove `const tenantId = process.env.TENANT_ID!;` — added `decodeUnverified` as a new exported function in `lib/jwt.ts` (not touching `authorizer.ts`'s own private copy, which stays exactly as-is per the Non-Goals boundary)
- [x] 5.3 Re-run `refresh.test.ts` and confirm all cases pass, including the forged-tenant-claim rejection — `refresh.test.ts` 5/5 pass, `jwt.test.ts` 7/7 pass (up from 4, +3 new)

## 6. Backend: `serverless.yml` / env cleanup

- [x] 6.1 Confirm no other `auth-api` handler touched in this change (`login.ts`, `forgotPassword.ts`, `refresh.ts`) still references `process.env.TENANT_ID` after tasks 3–5 — confirmed via `grep -rn "TENANT_ID" src/api/auth/login.ts src/api/auth/forgotPassword.ts src/api/auth/refresh.ts` (no matches)
- [x] 6.2 Leave `TENANT_ID` in `config.*.json` files untouched for now (still read by `google.ts`/`keycloakConfig.ts`/`authorizer.ts`'s Keycloak branch, out of scope per design.md Non-Goals) — do not delete the env var — untouched

## 7. Frontend: `AuthService` gains `tenantAlias` params (TDD)

- [x] 7.1 In `auth.service.spec.ts`, update the `login` and `requestPasswordReset` tests to include a `tenantAlias` argument and assert it's included in the request body; write first, confirm failure — confirmed compile-error red before implementing
- [x] 7.2 Update `AuthService.login(tenantAlias, email, password)` and `AuthService.requestPasswordReset(tenantAlias, email)` signatures and request bodies (`{ tenantAlias, email, password }` / `{ tenantAlias, email }`)
- [x] 7.3 Re-run and confirm the suite passes; update every call site of `login()`/`requestPasswordReset()` (`LoginPage`, `ForgotPasswordPage`) to match the new signature (compile-time will catch any missed) — done together with sections 8–9 below since the whole app compiles as one unit; verified all three specs green together (17/17)

## 8. Frontend: Tenant input on `LoginPage` (TDD)

- [x] 8.1 Update `login.page.spec.ts` first: add a `tenant` control to the form-value fixtures; add a test "does not call login when the tenant field is empty"; update the existing success/error tests to assert `authService.login` is called with the tenant value — confirm failures
- [x] 8.2 Update `login.page.ts`: add a `tenant` `FormControl` (`Validators.required`) to `loginForm`, include it in `buildErrors()`/`messageFor()` per the existing pattern, and pass it as the first argument to `authService.login(...)`
- [x] 8.3 Update `login.page.html`: add a "Tenant" text input above the email field (design.md D5), with the same error-display convention (`text-xs text-red-600`) as the existing fields
- [x] 8.4 Re-run and confirm all `LoginPage` tests pass — 5/5 pass

## 9. Frontend: Tenant input on `ForgotPasswordPage` (TDD)

- [x] 9.1 Update `forgot-password.page.spec.ts` first: add a `tenant` control; add a test "does not submit when the tenant field is empty"; update the existing tests to assert `authService.requestPasswordReset` is called with the tenant value — confirm failures
- [x] 9.2 Update `forgot-password.page.ts`: add a `tenant` `FormControl` (`Validators.required`) to `forgotPasswordForm`, pass it as the first argument to `authService.requestPasswordReset(...)`
- [x] 9.3 Update `forgot-password.page.html`: add the same "Tenant" text input above the email field
- [x] 9.4 Re-run and confirm all `ForgotPasswordPage` tests pass — 5/5 pass (17/17 across all three touched specs combined)

## 10. Backend: Review and Update Existing Unit Tests (MANDATORY)

- [x] 10.1 Run the full `auth-api` Jest suite (`npm test`) and confirm 0 failures across all test files, not just the ones touched in sections 2–5 — 8 suites, 53/53 pass (see task 2.1's note: this suite could not run AT ALL before this change's test-relocation fix)
- [x] 10.2 Specifically re-check `authorizer.test.ts` and `google.test.ts` still pass unmodified (both remain on `process.env.TENANT_ID`, out of scope per design.md, but must not have regressed) — both pass, behavior unmodified (only relocated, not edited)

## 11. Backend: Run Unit Tests and Verify Database State (MANDATORY)

- [x] 11.1 Capture pre-migration state of the `tenants` table row count and columns (read-only `DESCRIBE tenants` / `SELECT * FROM tenants` against whatever environment the changeset will be validated in — do not apply to a live shared database without explicit confirmation per this session's established practice; prefer a local/disposable MySQL instance if available, or static changeset review if not) — no DB connection available (`liquibase.properties` has no credentials committed); static-only, per task 1.3
- [x] 11.2 Run the full Jest suite for `auth-api` and capture pass/fail counts — 53/53 pass; frontend suite also run: 471/472 pass (1 pre-existing unrelated failure, same as `reset-password-frontend-flow`)
- [x] 11.3 If the changeset was applied to any real database instance, verify `tenants.tenant_alias` is populated correctly for the bootstrap tenant and that no other row was affected; restore/rollback if this was a shared, non-disposable environment — not applicable, no database was touched
- [x] 11.4 Create report `openspec/changes/auth-tenant-alias-login/reports/<date>-step-11-unit-test-and-db-verification.md` with commands executed, results, and the database verification outcome (explicitly state whether a real database was touched and how state was confirmed unchanged, or that only static changeset review was performed and why) — see `reports/2026-07-28-step-11-unit-test-and-db-verification.md`

## 12. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 12.1 Before running any curl test against a real backend, confirm with the user whether `auth-api` can be safely started locally against a disposable database, or whether this step must be scoped to `serverless-offline` with mocked/stubbed DB calls — this project's "local" stage config has previously been found to point at real AWS account/tenant resources (see `reset-password-frontend-flow/reports/2026-07-28-step-6-e2e-verification.md`); do not assume it is safe to just start — **user confirmed**: skip live curl tests entirely, rely on the unit-test suite instead (see below)
- [x] 12.2 Test `POST auth/login` with a valid `tenantAlias` + valid credentials (200), an unrecognized `tenantAlias` (401, generic message), and a missing `tenantAlias` (400) — not executed live; covered by `login.test.ts` ("success -> valid credentials return a token pair", "failure -> unrecognized tenantAlias returns the same generic 401", "missing tenantAlias -> 400"), which exercises the real handler code with mocked DB/JWT layers, same request/response shapes
- [x] 12.3 Test `POST auth/forgot-password` with a valid `tenantAlias` (200, generic success) and an unrecognized `tenantAlias` (200, same generic success — no leak) — not executed live; covered by `passwordReset.test.ts`'s equivalent cases
- [x] 12.4 Test `POST auth/refresh` with a valid refresh token (200) and confirm it succeeds independent of whatever `TENANT_ID` is currently set to in the test environment — not executed live; covered by `refresh.test.ts` (env var explicitly unset in the test) and `jwt.test.ts`'s real-crypto tenant-key-selection tests
- [x] 12.5 Document all curl commands and responses in a report; restore any database state touched (e.g. failed-login-attempt counters) per the mandatory-steps doc — no curl commands were run (nothing to restore); documented as a deferred follow-up in `reports/2026-07-28-step-12-curl-testing-deferred.md`, pending real DB/AWS credentials or an approved disposable test tenant

## 13. E2E Testing with Playwright MCP / browser automation (MANDATORY if applicable — AGENT MUST EXECUTE)

- [x] 13.1 Start the `03-frontEnd` dev server; per the same scope-decision precedent as `reset-password-frontend-flow`, confirm with the user whether to hit a real/local `auth-api` or verify client-side behavior only (validation, request-body shape) against a stopped/unreachable backend — extended the user's section-12 "no live backend" decision here rather than asking again; dev server started on port 4301
- [x] 13.2 Navigate to `/login`, confirm the Tenant field renders, submitting with it empty shows a validation error and does not call the backend — confirmed via screenshot + `read_network_requests` (no `/login` call dispatched)
- [x] 13.3 Navigate to `/forgot-password`, confirm the same for its Tenant field — confirmed; no `/forgot-password` call dispatched on empty submit
- [x] 13.4 Submit both forms with a tenant value filled in and confirm the outgoing request body includes `tenantAlias` (via network-request inspection), whether or not a live backend answers it — confirmed both requests dispatch to the correct URL/method (503, no backend running, expected); exact body shape isn't exposed by the available network inspector, so relies on `auth.service.spec.ts`'s precise body assertions (task 7.1) for that level of detail
- [x] 13.5 Document navigated URLs, interactions, and outcomes in a report — see `reports/2026-07-28-step-13-e2e-verification.md`

## 14. Update Technical Documentation (MANDATORY)

- [x] 14.1 Update `docs/backend-standards_v2.md` (or wherever `auth-api`'s endpoint contracts are documented) to reflect the new required `tenantAlias` field on `login`/`forgot-password` — not applicable: neither `docs/backend-standards_v2.md` nor `docs/api-spec.yml` documents `auth-api`'s actual endpoint contracts today (`api-spec.yml` predates the `16-CC_SUITE_SERVICES` consolidation entirely and doesn't list an Auth service); the contract is captured in this change's `specs/tenant-alias-login/spec.md` and the updated Jest tests, which is this project's existing source of truth for `auth-api` per `tenant-users-centralization`'s own precedent
- [x] 14.2 Note in the change's final report that `google.ts`/`keycloakConfig.ts`/the Keycloak branch of `authorizer.ts` remain on `process.env.TENANT_ID` as a documented, tracked gap (design.md Open Questions), not an oversight — captured in `design.md`'s Non-Goals and Open Questions sections, and in `proposal.md`'s Impact section
