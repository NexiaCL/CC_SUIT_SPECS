# Step 12 Report - Unit Tests and Database Verification

- Date: 2026-12-03
- Change: pos-admin-console-web
- Agent: cc-admin-agent (factory job 020-pos-admin-console-web)
- Repository: `CC_SUIT_ADMIN`, worktree `.factory-worktrees/020-pos-admin-console-web/CC_SUIT_ADMIN`, branch `factory/020-pos-admin-console-web`
- Environment: Node 22.22.3, Angular 21.2.27 (CLI 21.2.31), Tailwind 4.3.5, Vitest 4.1.12, Playwright 1.65.2, PostgreSQL 16.16 (host 55432), PgBouncer (56432), Compose project `job020-admin`.

## Commands Executed

- `npm ci --ignore-scripts`, `npm run db:up`, `npm run db:migrate` (root) and the baseline run before any change (task 0.2).
- `npm run db:reset` and `/tmp/job020/counts.sh` (row count of every table, `databasechangelog`, roles) for the baseline (task 12.1).
- `cd web && npm test` (script tests, Vitest, `check-i18n`, `check-core-drift`), then `npm run verify` (adds lint, build, `check-build`).
- Root: `npm run typecheck`, `npm run lint`, `npm run check:secrets`, `npm run check:changelog`, `npm run check:web-isolation`, `bash scripts/check-shared-drift.sh`, `npx jest --selectProjects unit --maxWorkers=2`, `npx jest --selectProjects db --runInBand` (the pieces of `npm run verify`; run one by one to keep jest at two workers on the shared 6 GB Docker).
- `/tmp/job020/counts.sh` again after the run, `diff` against the baseline.

Note on `npm install`: npm 10.9 (the Node 22.22.3 bundle) fails with `Cannot read properties of null (reading 'edgesOut')` on the Vitest peer set. `npx npm@11 install` works and produced `web/package-lock.json`. Recorded in `web/README.md`.

## Unit Test Results

Baseline of `main` (task 0.2, before any change): root unit 49 suites passed, 1 skipped, 544 tests passed, 4 skipped; root db 38 suites, 430 tests passed; typecheck and lint green.

| Suite | Result |
|---|---|
| Root `jest --selectProjects unit --maxWorkers=2` | 50 suites passed, 1 skipped; 556 passed, 4 skipped, 0 failed (+12 tests of `check-web-isolation`), 32 s |
| Root `jest --selectProjects db --runInBand` | 38 suites, 430 passed, 0 failed, 0 skipped, 358 s |
| Root typecheck, lint (`eslint src scripts tests test-support`), `check:secrets`, `check:changelog`, `check:web-isolation` | all green |
| Web script tests (`node --test`: check-i18n 10, check-core-drift 7, check-build 8, E2E seed safety 7) | 32 passed, 0 failed, 0 skipped |
| Web Vitest (`ng test --no-watch`) | 36 files, 272 tests passed, 0 failed, 0 skipped; 11 s |
| `check-i18n` | ok (207 keys, `es-CL` and `en` identical) |
| `check-core-drift` | ok (20 files); siblings not found in the worktree layout (warning only) |
| `npm run verify` in `web/` (lint, test, build, check-build) | exit 0, 39 s |
| Playwright (task 14, see its report) | 18 passed |

The 272nd test (`stack.spec.ts`) and the `check-web-isolation` scenarios were added after the full root run; the root suites touched by the later documentation edit (`tests/scaffold`, 61 passed) were re-run, as were typecheck, lint and the secret scan.
Flaky tests observed: none. One Vitest test needed a fix of the test itself (the concurrent-401 case needs a refresh that is still in flight, so it now uses a `Subject`); no retries were used.

## Database State Verification

- Pre-test baseline (after `npm run db:reset`): `country_profile` 1, `entitlement_definition` 4, `plan` 1, `plan_entitlement` 4, `databasechangelog` 17 (rows) and 17 by the count query, `databasechangeloglock` 1; every other table (`tenant`, `change_request`, `platform_user`, `platform_audit`, `invitation`, `outbox_event`, `signing_key`, `refresh_token`, ...) 0; roles `admin_app_platform`, `admin_app_tenant`, `admin_migrator`.
- Post-test validation (after root unit and db suites and the web tests): identical (`diff` of the two outputs is empty).
- State restored: Yes (nothing differed). The Vitest run never touches the database. The `db` jest project resets the database in its global teardown.

## Scenario to test mapping (task 11.2)

`V` = Vitest (web), `P` = Playwright (`web/e2e`), `N` = node script test, `J` = root jest, `M` = manual check recorded in the reports.

### console-foundation

| Scenario | Test |
|---|---|
| Stack versions | V `src/app/stack.spec.ts` (Angular 21, Tailwind 4, `@angular/build:unit-test`, no `@NgModule`) |
| Backend tooling is not disturbed | J `tests/scaffold/check-web-isolation.test.ts`; root `npm run verify` pieces green (this report) |
| Isolation check detects a breach | J same file (`.prettierignore`, lint script, `.gitignore` entries, serverless patterns, all breaches named) |
| Not in the Lambda package | J same file (patterns `!**` or `!web/**`); `serverless.yml` already packages `dist/src/**` only |
| Build output | N `scripts/check-build.test.mjs`; M `npm run check-build` on the real build (step 14 report) |
| Config loaded before the first route | V `config.service.spec.ts` (initializer waits, does not reject) |
| Missing or invalid config | V `config.service.spec.ts`, `config-error.component.spec.ts` (404, invalid JSON, missing key, Retry) |
| Insecure URL | V `config.service.spec.ts` (`parseConfig`: http refused except localhost and 127.0.0.1) |
| No URL literals in the sources | V `no-url-literals.spec.ts` (allowed: `core/config`, `testing/`, specs) |
| SPA deep link | M `http-server` with the fallback: `/`, `/tenants/abc`, `/audit` answer 200 with `index.html`; P `session.spec.ts` deep link on the dev server |
| Default locale | V `i18n.service.spec.ts` (es-CL default, `<html lang>`); the sign-in title key is `auth.title` (spec text said `auth.signIn.title`, see below) |
| Catalogues have the same keys, missing key, literal text | N `check-i18n.test.mjs` |
| Fallback, Interpolation | V `i18n.service.spec.ts` |
| Loading | V `tenant-list.page.spec.ts`, `tenant-detail.page.spec.ts`, `approvals.page.spec.ts`, `create-tenant.page.spec.ts` |
| Visible error on a list | V `tenant-list.page.spec.ts`, `audit.page.spec.ts`, `approvals.page.spec.ts`, `ui-error-panel.component.spec.ts` |
| Visible error on a form | V `create-tenant.page.spec.ts` (`ALIAS_TAKEN` on the field, general alert, values kept) |
| Double submit | V `create-tenant.page.spec.ts`, `sign-in.page.spec.ts`, `busy.directive.spec.ts`, `entitlements.form.spec.ts`, `invitation.panel.spec.ts` |
| Network failure | V `api-error.mapper.spec.ts` (status 0); P `errors.spec.ts` (request aborted, Retry recovers) |
| Error text comes from the code | V `api-error.mapper.spec.ts` (`VALIDATION_FAILED` with field names, not the server sentence) |
| Unknown code | V `api-error.mapper.spec.ts` (generic text of the status class, code shown as reference) |
| Confirm suspension, Cancel sends nothing | V `change-requests.panel.spec.ts` |
| Version conflict | V `entitlements.form.spec.ts`; P `errors.spec.ts` |
| Labels and errors | V `sign-in.page.spec.ts`, `create-tenant.page.spec.ts`, `audit.page.spec.ts` (`for`/`id`, `aria-invalid`, `aria-describedby`); live regions: field messages sit in `aria-live="polite"` containers |
| Keyboard | V `ui-dialog.component.spec.ts` (focus in, restored, Escape); native `<dialog>` traps focus; P `a11y.spec.ts` (Escape closes) |
| Page title and skip link | V `page-title.strategy.spec.ts`, `shell.component.spec.ts` |
| Automated accessibility pass | P `a11y.spec.ts` (axe on sign-in, tenants, approvals, tenant detail with and without a dialog, audit) |
| Reduced motion | V `stack.spec.ts` (global rule in `styles.css`) |

### staff-sign-in

| Scenario | Test |
|---|---|
| Successful sign-in, No credential storage | V `sign-in.page.spec.ts` (storage empty except the locale choice, console spies), `auth.service.spec.ts`, `token-store.spec.ts` |
| Wrong credentials, Disabled while signing in, Field validation | V `sign-in.page.spec.ts`; P `errors.spec.ts` |
| Warning | V `session-expiry.service.spec.ts`, `shell.component.spec.ts`; P `session.spec.ts` (clock fast-forward) |
| Expiry | V `auth.interceptor.spec.ts` (401 without refresh ends the session at once), `auth.service.spec.ts`; P `session.spec.ts` |
| Reload asks again, Unsent input warning | P `session.spec.ts`; V `sign-in.page.spec.ts` |
| Sign out, Deep link | V `auth.service.spec.ts`, `back-after-sign-out.spec.ts`, `auth.guard.spec.ts`; P `session.spec.ts` |
| Matrix, Support, Security and auditor | V `shell.component.spec.ts` (navigation per role), `permissions.spec.ts`, role cases in `change-requests.panel.spec.ts`, `entitlements.form.spec.ts`, `invitation.panel.spec.ts`, `create-tenant.page.spec.ts`, `audit.page.spec.ts` |
| Matrix constant is pinned | V `permissions.spec.ts` (11 permissions, role for role) |
| Server disagrees | V `audit.page.spec.ts` (403 shows the permission message); the create form shows `errors.FORBIDDEN` in an alert |
| Tenant token | V `auth.interceptor.spec.ts` (any 401 on a call with a session ends it); M curl: a tenant token on `/platform/tenants` answers 401 `UNAUTHENTICATED` |

### tenant-management-ui

| Scenario | Test |
|---|---|
| List, Loading, Status filter, Paging, Error with retry, Empty | V `tenant-list.page.spec.ts` |
| Active tenant, Unknown tenant, Open requests | V `tenant-detail.page.spec.ts` |
| Valid create, Never sent, Double click, Only sales | V `create-tenant.page.spec.ts`, `tenants.api.spec.ts`; P `main-flow.spec.ts` |
| Country from published profiles, Profile list fails | V `create-tenant.page.spec.ts` |
| Client validation | V `create-tenant.validation.spec.ts` (table), `create-tenant.page.spec.ts` |
| Alias taken, Unknown plan or profile | V `create-tenant.page.spec.ts`; P `errors.spec.ts` |
| Pending tenant, Active tenant, Country cannot change | V `tenant-detail.page.spec.ts` |

### two-person-approval-ui

| Scenario | Test |
|---|---|
| Pending activations, Empty, Open suspend or reinstate request | V `approvals.page.spec.ts`, `change-requests.panel.spec.ts` |
| Approve an activation, Reject with a reason, Reject needs a reason, Already decided, Profile not published, Role | V `change-requests.panel.spec.ts`; P `main-flow.spec.ts`, `lifecycle.spec.ts`, `errors.spec.ts` |
| UI blocks, Other member can decide, API blocks too | V `change-requests.panel.spec.ts` (`aria-disabled`, zero calls counted, 403 handled without retry); P `lifecycle.spec.ts` |
| End to end | P `lifecycle.spec.ts` (see "Spec change" below) |
| Suspend request needs a reason code, Missing reason code, Reinstate, Invalid transition and duplicate, Confirmation | V `change-requests.panel.spec.ts`; P `lifecycle.spec.ts`, `errors.spec.ts` |

### entitlements-and-invitation-ui

| Scenario | Test |
|---|---|
| Edit a limit, Only changed keys, Nothing changed, Type-aware inputs, Stale version, Invalid value, Busy button, Role | V `entitlements.form.spec.ts`; P `main-flow.spec.ts`, `errors.spec.ts` |
| Delivery shown after approval, Delivery failed, Reissue, Already accepted, Not active, Role | V `invitation.panel.spec.ts`, `tenant-detail.page.spec.ts` |

### platform-audit-ui

| Scenario | Test |
|---|---|
| List, Changes summary, Paging, Loading and error, Empty result | V `audit.page.spec.ts` (including `<img onerror>` text shown as text) |
| Filter by action and range, Shared link, Tenant filter validation, Range validation | V `audit-filter.spec.ts`, `audit.page.spec.ts`, `audit.api.spec.ts` |
| Allowed, Not allowed | V `audit.page.spec.ts`, `shell.component.spec.ts`; P `main-flow.spec.ts` (security reads the audit) |

Every scenario has at least one test. Two scenarios are covered by a manual check recorded in the reports (SPA deep link with a static server, tenant token refused by the API).

## Spec changes made while building (AGENTS.md section 7)

- `tasks.md` 1.1: the isolation test lives in `tests/scaffold/check-web-isolation.test.ts` because the shared jest config only collects `src`, `tests` and `test-support`.
- `tasks.md` 3.4 and spec `staff-sign-in` "Matrix constant is pinned": the permission constant is `src/app/auth/permissions.ts` (the `core/` folder must stay identical across consoles).
- `tasks.md` 9.2 and spec `two-person-approval-ui` "End to end": a sales requester holds no `tenant.approve`, so Approve and Reject are hidden for her, and the disabled `aria-disabled` controls appear for a support or security requester (suspension or reinstatement). The Playwright specs follow that.
- Spec `console-foundation` "Default locale": the key is `auth.title`.

## Outcome
- Step 12 status: PASS
- Blocking issues: none
