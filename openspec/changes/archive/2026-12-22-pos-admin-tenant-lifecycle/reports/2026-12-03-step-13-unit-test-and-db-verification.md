# Step 13 Report - Unit Tests and Database Verification

- Date: 2026-12-03
- Change: pos-admin-tenant-lifecycle
- Agent: cc-admin-agent (factory job 005-pos-admin-tenant-lifecycle)
- Repository: `CC_SUIT_ADMIN`, branch `factory/005-pos-admin-tenant-lifecycle`
- Environment: Node 22.22.3, PostgreSQL 16.16 (`postgres:16.16-alpine`, host port 55432), PgBouncer 1.26.1 (56432), Liquibase 4.29.2 in Docker, Compose project `job005-admin`.

## Commands Executed

All commands ran in the worktree `CC_SUIT_ADMIN` with `export PATH=<node 22>:$PATH COMPOSE_PROJECT_NAME=job005-admin`.

- `npm ci`, `npm run db:up`, `npm run db:migrate` (task 0.2: `npm run verify` was green on `main` before any change: 20 unit suites, 166 tests; 9 db suites, 69 tests)
- `npm run db:reset` (clean baseline, task 13.1) and `/tmp` helper `state.sh` (row counts of every public table, `databasechangelog` count and contexts, roles)
- Targeted runs per group: `npx jest --selectProjects <unit|db> --runInBand --testPathPattern "<pattern>"` (table below)
- `npm run verify` (node major, typecheck, lint, secret scan, changelog check, shared drift check, `test:unit`, `test:db`)
- `npm run test:isolation`
- State check again with `state.sh` and `diff` against the baseline

## Unit Test Results

Targeted tests per group (passed, failed 0 and skipped 0 in every row):

| Group | Project | Result |
|---|---|---|
| 1 ports and fakes | unit | 15 passed, 15 total |
| 2 recordAudit | unit | 17 passed, 17 total |
| 2 audit table | db | 8 passed, 8 total |
| 3 hasher, permissions, tokens, bootstrap command | unit | 75 passed, 75 total |
| 3 staff tables, bootstrap, handlers | db | 30 passed, 30 total |
| 4-5 pure functions | unit | 23 passed, 23 total |
| 4-5 catalogue tables and handlers | db | 25 passed, 25 total |
| 6 tenant tables and lifecycle | db | 57 passed, 57 total |
| 7 K1 contract, replay kit, adapters | unit | 34 passed, 34 total |
| 7 outbox, relay, pull, entitlement edit | db | 54 passed, 54 total |
| 8 key store, secrets, K2 contract | unit | 57 passed, 57 total |
| 8 issuer | db | 75 passed, 75 total |
| 9 static wiring guard | unit | 8 passed, 8 total |
| 9 tenant reads, runtime guard, PoC-2 read path | db | 20 passed, 20 total |
| 10 support grants | db | 46 passed, 46 total |
| 11 scanner, mailbox, config | unit | 26 passed, 26 total |
| 11 audit query, dev server, composition | db | 24 passed, 24 total |

Full suite (`npm run verify`, exit 0):

- `test:unit`: 38 suites, 412 passed, 0 failed, 0 skipped, 20 s
- `test:db`: 34 suites, 417 passed, 0 failed, 0 skipped, 172 s
- `test:isolation` (subset of the db project): 6 suites, 64 passed, 32 s
- Whole `npm run verify`: 3 min 43 s
- Flaky tests observed: none. Two defects in my own tests were found and fixed while writing them (a fixture helper with a wrong parameter list, a mutated shared payload in the replay-kit test); no test needed a retry.
- Notes: the db project runs with `--runInBand`. Every db test file that writes rows empties the transactional tables itself (superuser, `session_replication_role = replica` so the append-only trigger does not block the test cleanup). A suite-wide guard (`test-support/db-jest/audit-guard.ts`) scans all `platform_audit` rows after every database test for emails, tokens, key material and known test passwords.

## Database State Verification

- Pre-test baseline (after `db:reset`, contexts `schema,reference-data`):
  - Row counts: `country_profile` 1, `entitlement_definition` 4, `plan` 1, `plan_entitlement` 4; every other table 0 (`change_request`, `identity_user`, `invitation`, `outbox_event`, `platform_audit`, `platform_user`, `platform_user_role`, `refresh_token`, `signing_key`, `support_access_grant`, `tenant`, `tenant_entitlement`)
  - `databasechangelog`: 16 rows, contexts `reference-data,schema` (no `test-seed`)
  - Roles: `admin_app_platform`, `admin_app_tenant`, `admin_migrator`
- Post-test validation (after verify and test:isolation): identical, `diff` of the two state listings is empty.
- State restored: Yes (by the suite itself)
- Restoration actions: the global teardown of the db project runs `db:reset` when the `test-seed` fixtures were applied, and the isolation suite resets after the append-only audit seeding. Tests that change reference data (a published `CL` version 2, a retired profile, a plan value, a temporary `REVOKE INSERT` on `platform_audit`) restore it in `finally` blocks. No manual action was needed.

## Scenario to Test Mapping (task 12.2)

Test files are under `CC_SUIT_ADMIN/` (`T` = `src/tenants/tenant-lifecycle.db.test.ts`). Every scenario of the nine capability specs has at least one test; none is without a test.

### tenant-lifecycle
- Create a tenant, A pending tenant is not announced, Invalid alias or email, Unknown plan, Duplicate alias: `T` "POST /platform/tenants"; outbox absence in `src/events/lifecycle-events.db.test.ts` "writes no event when a tenant is created"
- Creator stays pending, Second approver activates, Approver without permission, Rejection keeps the state, Decision is single-shot, Creator cannot approve: `T` "POST /platform/change-requests/:id/decision"
- Activation is atomic: `src/events/lifecycle-events.db.test.ts` "fails the activation as a whole when the outbox write fails"
- Suspend, Reinstate, Invalid transition, One open request per action, Sales cannot request suspension: `T` "suspension and reinstatement"
- List by status, Page size limit, Unknown tenant: `T` "GET /platform/tenants", "GET /platform/tenants/:id"

### country-profile-selection
- Seed present, No Mexico row, Draft profile cannot be selected: `src/country-profiles/country-profile.db.test.ts`; creation path in `T` (MX, XX)
- Pin at activation, Profile retired before activation, Later versions do not move the tenant: `T` "pins the highest published profile version", "answers 409 PROFILE_NOT_PUBLISHED"; unit `src/country-profiles/pin-profile-version.test.ts`
- No endpoint: `T` "no operation changes the country"

### tenant-entitlements
- Plan snapshot at creation: `T` "lets ana create acme-demo"; Plan change does not move existing tenants: `src/entitlements/edit-entitlements.db.test.ts` "keeps the existing tenant at 4 stores"
- A new key needs no code change: `src/entitlements/entitlements.db.test.ts` and edit test "accepts module.reports"
- Accepted edit, Stale version, Unknown key, Type and range, Empty edit, No permission, Lowering below usage: `src/entitlements/edit-entitlements.db.test.ts`; unit `validate-entitlement-values.test.ts`
- Schema check (no billing column): `src/entitlements/entitlements.db.test.ts`, `src/tenants/tenant-tables.db.test.ts`

### issuer-and-first-administrator
- Invitation on activation, Pending tenant has no invitation, Reissue, Reissue for non-active tenant: `src/issuer/tenant-auth.db.test.ts` "invitation at activation", "reissue"
- Accept, Short password, Expired, Reused, Forged tenant id, Suspended tenant: same file "POST /auth/invitations/accept"
- Sign in, Wrong credentials and unknown alias look the same, Not active with valid credentials, Tenant user at the staff endpoint: same file "POST /auth/token"
- Suspended tenant cannot refresh, Reinstated tenant needs a fresh sign-in, Refresh rotation: same file "POST /auth/refresh"
- Suspension revokes refresh tokens, Existing access token bound: same file "suspension effects (roadmap test 4)"
- Staff token, Failed staff sign-in is audited: `src/staff/staff.db.test.ts`; Tenant token at a staff route: `src/tenant-self/tenant-self.db.test.ts` "tenant token on staff routes"

### token-contract-k2
- Tenant token claims, Tenant comes from the verified user: `src/issuer/tenant-auth.db.test.ts` "POST /auth/token"
- Schema validation: `tests/contracts/k2-contract.test.ts`; Short lifetime: `src/tokens/token-service.test.ts` (899/900/901 s)
- Published key verifies a token, No private material, Retired keys not published, Cache header, Rotate, Retire after the window, Not retired early, Rotation is audited: `src/issuer/key-service.db.test.ts`
- No key material in the database: `src/issuer/signing-key.db.test.ts`, `key-service.db.test.ts`; Key file ignored by git: `src/adapters/file-key-store.test.ts` (throwaway repository, control case included)

### platform-events-k1
- Activation event content, Version per tenant increases by one, Versions are independent per tenant, One event per activation, Edit of a pending tenant is silent, Entitlement edit event, Suspension event: `src/events/lifecycle-events.db.test.ts`, `src/entitlements/edit-entitlements.db.test.ts`
- Schema and examples agree: `tests/contracts/k1-contract.test.ts`; Rolled-back change leaves no event: `src/events/append-event.db.test.ts`
- Publish and mark, Publisher failure, Crash between publish and mark, Ordering per tenant: `src/events/relay.db.test.ts`; Consumer replay kit: `test-support/k1/replay-kit.test.ts`
- Full state, Pending tenants hidden, Pagination, No service key, Tenant token cannot read K1: `src/events/k1-pull.db.test.ts`

### platform-audit
- Record content, Before and after values, Atomic with the change: `T`, `edit-entitlements.db.test.ts` "rolls the edit back when the audit insert fails"
- No sensitive content: `test-support/audit-scan.test.ts` and the suite-wide guard after every db test
- Update rejected, Delete rejected, Owner cannot rewrite, Tenant role has no access: `src/audit/platform-audit.db.test.ts`
- Filter by tenant, Role without permission, Ordering and paging: `src/audit/audit-query.db.test.ts`; Harness registration: `tests/isolation/admin-harness.isolation.test.ts`

### platform-access-control
- Only sales creates tenants, Sales creates, No token, Expired token, Sales cannot create staff, Create staff, Unknown role, Bootstrap on empty, Bootstrap refused: `T`, `src/staff/staff.db.test.ts`
- Auditor is read-only: `T` "the vendor auditor is read-only" plus edit and creation tests; Platform role never grants a tenant role: `src/tenant-self/tenant-self.db.test.ts` "answers 401 for a staff token"
- Tenant A cannot read tenant B, Another tenant's id in the path is ignored, No tenant value, no rows: `src/tenant-self/tenant-self.db.test.ts`
- Harness proves the wall in the database, Unclassified table fails the suite, Allowlist reasons: `tests/isolation/admin-harness.isolation.test.ts`; no grant on `change_request`, `outbox_event`, `support_access_grant`, `signing_key`: `src/support-grants/support-access-grant.db.test.ts` (the statements fail with 42501, see the spec clarification below)
- Concurrent tenants: `tests/isolation/admin-tenant-read-path.isolation.test.ts`, result in `CC_SUIT_ADMIN/reports/poc-2-admin-tenant-read-path-2026-12-03.json`

### support-access-grant-stub
- Request, Duration too long, Missing reason, Unknown or non-active tenant, Approve, Self approval, Token holds no tenant data, Valid, Expired, Revoked, Tampered token, Wrong type: `src/support-grants/support-grants.db.test.ts`

## Spec text corrected during the build (AGENTS.md section 7)

Three scenario sentences were made consistent with the implemented and tested behaviour, in the same change folder:
- `issuer-and-first-administrator`, "Invitation on activation": the email lives in its designated columns (`tenant.first_admin_email`, `invitation.email`, `identity_user.email`); it and the raw token are absent from audit, events, change requests, logs and responses, and the raw token is in no column.
- `platform-access-control`, "Harness proves the wall in the database": `admin_app_tenant` has no grant on four tables, so each statement fails with SQLSTATE 42501 instead of returning 0 rows.
- `platform-audit`, "Audit tenant column follows the isolation pattern": the harness requires an owner policy to seed rows; it was added next to the platform policy.

## Rework round 2 (QA findings F1, OQ-A14, OQ-A16)

Artifacts updated first (AGENTS.md section 7): `design.md` D3, D8, D9 and the open questions; `platform-audit` (new scenarios "Acceptance is atomic with its audit" and "Tenant role may only append rows of its own tenant", scenario "Tenant role has no access" widened to UPDATE and DELETE); `issuer-and-first-administrator` (new scenarios "Reissue after the first administrator accepted" and "Disabled staff user keeps no access"); `tasks.md` 2.6, 3.7a, 8.9a, 8.10a.

- F1: changeset `0017-platform-audit-tenant-insert.sql` gives `admin_app_tenant` INSERT only on `platform_audit`, with an INSERT policy `tenant_id = current tenant` (no SELECT, UPDATE or DELETE grant). `invitation.accepted` is now written by `recordAudit` inside the acceptance transaction; the post-commit platform write is removed. `invitation-audit-atomicity.db.test.ts` keeps all assertions; its setup now revokes INSERT from both `admin_app_platform` and `admin_app_tenant` (the insert moved to the tenant role, so revoking only the platform role no longer makes the insert fail), and the grants are restored in `finally`.
- OQ-A14: `requireStaff` reads `platform_user.status` after the token verifies; a disabled or missing user gets 401. One primary-key query per staff request. Tests: `src/staff/staff-status.db.test.ts`.
- OQ-A16: reissue answers 409 `INVITATION_ALREADY_ACCEPTED` when an accepted invitation exists, before revoking anything. Test: `src/issuer/reissue-after-acceptance.db.test.ts`.
- Existing test edited: `src/audit/platform-audit.db.test.ts` (tenant-role SELECT case widened to SELECT, UPDATE, DELETE; policy check now expects both roles; three new tenant insert cases).

Command: `npm run verify` (Node 22, `COMPOSE_PROJECT_NAME=job005-admin-r2`, port 55432), exit 0. Typecheck, lint, `check:secrets`, `check:changelog` ok; shared drift ok with two sibling repos absent (warning). Unit: 38 suites, 412 tests passed. DB: 37 suites, 427 tests passed (QA run had 34 passing suites and 417 tests, plus the one failing). Isolation harness passed with no registration change (it registers the platform role for `platform_audit`; the tenant insert is covered by `platform-audit.db.test.ts`).
Containers and volume of the project were removed afterwards.

## Outcome
- Step 13 status: PASS
- Blocking issues: none
