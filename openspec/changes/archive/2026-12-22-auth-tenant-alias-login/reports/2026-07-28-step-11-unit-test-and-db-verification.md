# Step 11 Report - Unit Tests and Database Verification

- Date: 2026-07-28
- Change: auth-tenant-alias-login
- Agent: Claude Code (Sonnet 5)
- Repos: `16-CC_SUITE_SERVICES` (backend, branch `feature/auth-tenant-alias-login-backend`),
  `03-frontEnd` (frontend, branch `feature/auth-tenant-alias-login-frontend`)

## Commands Executed

```
# Backend
cd 16-CC_SUITE_SERVICES/auth-api && npx jest

# Frontend
export NVM_DIR="$HOME/.nvm"; . "$NVM_DIR/nvm.sh"; nvm use 22.15.0
cd 03-frontEnd && npx ng test --watch=false
cd 03-frontEnd && npx ng build --configuration development
```

## Unit Test Results

- **Backend (`auth-api`)**: 8 test suites, **53/53 passed**, 0 failures. This is a
  dramatic change from this task's starting point: before any code in this change was
  written, **every single test suite failed to even resolve its modules** (0 tests could
  run) — see "Pre-existing bug found and fixed" below. All 8 suites, including
  `authorizer.test.ts` and `google.test.ts` (both untouched, still on
  `process.env.TENANT_ID` per design.md's explicit Non-Goals), pass unmodified in
  behavior after the relocation.
- **Frontend (`03-frontEnd`)**: **471/472 passed**, 1 failure. The 1 failure
  (`app.spec.ts`'s `should render title`) is the same pre-existing, unrelated scaffold
  test already documented in the prior change
  (`reset-password-frontend-flow/reports/2026-07-28-step-5-unit-test-verification.md`)
  — checks for a default Angular CLI "Hello" title that no longer exists in the app
  shell. Untouched by this change.
- Frontend build (`ng build --configuration development`) completes cleanly with the new
  `tenant` fields compiled in; `reset-password-page` and all other lazy chunks build as
  expected.

### Pre-existing bug found and fixed: entire `auth-api` Jest suite was non-functional

Every test file's relative imports (`jest.mock('../../../lib/db', ...)`,
`import { handler } from '../login'`, etc.) assumed each test file sits directly
alongside the handler(s) it tests, but all 8 files were physically located in a single
shared `src/tests/` directory instead — meaning **every** `jest.mock`/`import` path was
wrong, and Jest failed to resolve modules for all 8 suites before this change touched
anything (confirmed by running `npx jest src/tests/passwordReset.test.ts` against the
original layout: `Cannot find module '../../../lib/db'`). This was not something this
change introduced — it silently meant `npm test` in `auth-api` had never actually run a
single assertion. Fixed by relocating each file (`git mv`) to the directory its own
imports already pointed to:
- `google/login/refresh/passwordReset.test.ts` → `src/api/auth/tests/`
- `authorizer.test.ts` → `src/api/authorizer/` (sibling of `authorizer.ts`)
- `users.test.ts` → `src/api/users/` (sibling of `create.ts`/`list.ts`/`update.ts`)
- `jwt.test.ts` → `src/lib/` (sibling of `jwt.ts`)

The new `db.test.ts` (this change's own addition) was placed at `src/lib/db.test.ts`,
matching the same sibling convention as the relocated `jwt.test.ts`.

## Database State Verification

- **No real database was touched.** `Database/liquibase.properties` has no `url`,
  `username`, or `password` committed (supplied externally at runtime, not present in
  this session), so there was no way to connect to any real MySQL instance — local,
  disposable, or shared — to run `liquibase update` or even a read-only `DESCRIBE
  tenants`.
- Per this session's established practice (confirmed with the user during the prior
  `reset-password-frontend-flow` change, and treated as standing guidance here): no
  attempt was made to source or guess credentials to reach a real/shared database.
- Verification of the new changeset (`tenants-21`/`22`/`23`) was therefore **static
  only**: confirmed all 23 changeset IDs in `ccsuite_tenants.script.sql` are unique
  (no ID collisions), and that the new changesets are structurally consistent with the
  file's existing formatted-SQL conventions (see the change's `tasks.md` task 1.3 for the
  exact check performed).
- The `getTenantIdByAlias` function itself (`lib/db.ts`) is covered by `db.test.ts`
  against a fully mocked `mysql2/promise` connection (no real database), verifying the
  correct SQL is issued and correctly interpreted, independent of an actual live schema
  to run it against.

## Outcome

- Step 11 status: **PASS**
- Blocking issues: none
- Follow-up (not blocking this step, tracked in `tasks.md` section 12/design.md): actual
  application of the `tenants-21`/`22`/`23` changeset to a real database, and live
  endpoint verification, both require explicit user-provided database
  access/confirmation before proceeding — not attempted in this step.
