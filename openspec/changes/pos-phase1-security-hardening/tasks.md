# Tasks: Phase 1 security hardening, leftovers (E2)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: a failing test, then the code, then the refactor. One small step at a time. Every table or column task has three parts: failing DB test, Liquibase changeset, isolation harness and role matrix update.
Target repos `../CC_SUIT_ADMIN` (agent `cc-admin-agent`) and `../CC_SUIT_TENANT_ADMIN` (documentation only, agent `cc-tenant-admin-agent`). Lane 0C, wave 0, after E0 and E1 are merged. Owned paths: see `proposal.md`.
Reports go to `openspec/changes/pos-phase1-security-hardening/reports/` of the specs workspace.
Docker rules: only ADMIN's database runs (`COMPOSE_PROJECT_NAME=027-admin`, ports 55432 and 56432 on `127.0.0.1`); jest `--maxWorkers=2` for unit and `--runInBand` for db; tests that run git drop every `GIT_*` variable; no Playwright trace or screenshot that holds a credential; `docker compose down -v` at the end.
Changeset numbers: the next free numbers after E1 (expected 0021 to 0023). If E1 used more, shift the numbers and update the spec files first.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the factory branch of the lane (`factory/027-0C`); outside the factory create `feature/pos-phase1-security-hardening` from `main` of `../CC_SUIT_ADMIN`. Do not create a second branch
- [ ] 0.2 `git branch --show-current`, clean `git status`, E1 merged (`ls db/changelog/changes | tail -3` shows `0019` and `0020`), `npm run verify` green before any change; record the test counts
- [ ] 0.3 Read `src/auth/signin-throttle.ts`, `src/issuer/tenant-auth.ts`, `src/issuer/key-service.ts`, `src/tokens/token-service.ts`, `src/tenants/lifecycle.ts:75`, `src/handlers/relay.ts`, `serverless.yml` and record in the report anything that differs from `design.md` Context (a difference is a spec update first)
- [ ] 0.4 `docker ps` shows no other ADMIN project; ports 55432 and 56432 are free

## 1. Public endpoint throttling (spec `public-endpoint-throttling`)

- [ ] 1.1 Write failing DB test: the six scopes are accepted and `refresh_account` is refused; write changeset `0021-signin-throttle-scopes.sql` (drop and add `signin_throttle_scope_check`, with rollback); make it pass
- [ ] 1.2 Write failing tests that the changelog applies twice with 0 on the second run, and that rollback of 0021 then re-apply works
- [ ] 1.3 Write failing config tests for `REFRESH_MAX_FAILURES_SOURCE` and `INVITATION_MAX_FAILURES_SOURCE` (defaults 20 and 10, zero and text refused, error names the variable and not the value); add them to `src/config/index.ts`, `.env.example`, `serverless/params.*.yml`
- [ ] 1.4 Write failing unit and DB tests of `SigninThrottle.reserveSource(kind, sourceAddress)`: the 21st failure locks (60 s, then 120 s), success gives back, 50 parallel reservations pass at most 20, /64 key, no `x-forwarded-for`, rows hold only a 64-hex hash
- [ ] 1.5 Implement `reserveSource` and the `refresh` and `invitation` kinds in `src/auth/signin-throttle.ts` and `enforce-signin-limit.ts` (no audit for these scopes); make 1.4 pass
- [ ] 1.6 Write failing handler tests for `POST /auth/refresh`: 20 unknown tokens then 429 with `retry-after: 60`; 100 successful rotations leave the counter at 0; a locked source with a valid token gets 429; the token lookup spy is not called when locked
- [ ] 1.7 Wire `reserveSource` into `refresh` after the schema check and before the lookup; give the attempt back on success; make 1.6 pass
- [ ] 1.8 Write failing handler tests for `POST /auth/invitations/accept`: 10 unknown tokens then 429; the `passwordHasher.hash` spy has 0 calls for a locked source; success gives the attempt back
- [ ] 1.9 Wire it into `acceptInvitation` before `passwordHasher.hash`; make 1.8 pass
- [ ] 1.10 Refactor: one helper for "reserve, run, give back on success" shared by the three routes; run `typecheck`, `lint`, unit and the throttle DB tests

## 2. Throttle retention (spec `throttle-retention`)

- [ ] 2.1 Write failing DB tests for `deleteExpiredThrottleRows(pool, clock, {retentionSeconds, batchSize, maxBatches})`: the seven scenarios of the spec (old unlocked, active lock, expired lock, recent, 2,500 rows in 3 statements, 150,000-row cap with batch size 1,000 and 100 batches (use 1,500 rows with batch 10 and cap 100 for speed), lock level kept)
- [ ] 2.2 Implement it in `src/auth/signin-throttle-retention.ts` with parameterized statements; make 2.1 pass
- [ ] 2.3 Write failing config tests: retention default 604,800, minimum `SIGNIN_LOCK_MAX_SECONDS + SIGNIN_WINDOW_SECONDS`, error names the variable; add `loadCleanupConfig` with the nine variables only; make them pass
- [ ] 2.4 Write failing handler tests (`src/handlers/cleanup.test.ts`): returns `{ deleted }`, log has the count and no 64-hex string, database down raises a run error naming the error type, the `ADAPTERS` guard refuses non-local
- [ ] 2.5 Implement `src/handlers/cleanup.ts` and `scripts/throttle-cleanup.ts` and the script `throttle:cleanup`; make 2.4 pass
- [ ] 2.6 Write failing `serverless-config.test.ts` cases: `throttleCleanup` environment equals the nine names, no tenant password or `SIGNIN_THROTTLE_KEY`, schedule `rate(1 day)` with `schedulesEnabled` (false on `local`, true on `dev`), no `${ssm:` in `serverless.yml`; edit `serverless.yml` and the params files; make them pass
- [ ] 2.7 `check-handlers-built` finds `dist/src/handlers/cleanup.js`; `npx serverless package --stage local` with an empty `HOME` exits 0 and lists 3 functions (`api`, `k1Relay`, `throttleCleanup`); paste the summary lines in the report

## 3. Refresh-token reuse detection (spec `refresh-token-reuse-detection`)

- [ ] 3.1 Write failing DB tests: 10,000 pre-0023 rows get distinct families with a null reason and no UPDATE; a reason without `revoked_at` is refused; the platform role has `UPDATE (revoked_at, revoked_reason)` only (matrix test); tenant A cannot read or update a family of tenant B
- [ ] 3.2 Write changeset `0023-refresh-token-family.sql` (`ADD COLUMN family_id ... DEFAULT gen_random_uuid()` then `DROP DEFAULT`, `revoked_reason` with checks, index, grants, rollback); update `tests/isolation/admin-registry.ts` and `tests/db/roles.db.test.ts`; make 3.1 pass
- [ ] 3.3 Write failing unit and DB tests for the family rules: sign-in starts a family, rotation keeps it and marks the old row `rotated`, suspension marks `suspended` (edit `src/tenants/lifecycle.ts`)
- [ ] 3.4 Write failing tests for reuse: replay after 30 s revokes the live head with reason `reuse_detected`, writes one audit row with the count and no token, answers the generic 401; replay after 5 s changes nothing; unknown token, legacy row, `suspended` row and suspended tenant never revoke a family; other families and other tenants are untouched; body equals the unknown-token body
- [ ] 3.5 Write failing test that the revocation is visible on a second connection after the 401 (commit before the error)
- [ ] 3.6 Write failing concurrency tests: 50 repetitions of rotate-the-head and replay-an-old-token in parallel, no deadlock, no live row left after the reuse; two parallel rotations of one live token give one 200 and one 401 without a family revocation; a spy pool shows the advisory lock before any `FOR UPDATE` on `refresh_token`
- [ ] 3.7 Add `REFRESH_REUSE_GRACE_SECONDS` (default 10, zero refused) to config, `.env.example`, params
- [ ] 3.8 Rewrite `refresh` in `src/issuer/tenant-auth.ts`: result object from `withTenant`, family lock then row lock, reuse branch, error raised after commit; make 3.3 to 3.6 pass
- [ ] 3.9 Refactor: extract `src/issuer/refresh-family.ts` (lock, rotate, revoke family) and keep `tenant-auth.ts` handlers thin; run the whole `tenant-auth` and `lifecycle` test files
- [ ] 3.10 Check the console contract: read `../CC_SUIT_TENANT_ADMIN/web/src/app/core/auth/` and record whether the refresh call is single-flight (closes OQ-E2-2); if it is not, record it as a finding for the console owner, do not edit it

## 4. Support-grant signing key (spec `support-grant-signing-key`)

- [ ] 4.1 Write failing DB tests: one active key per purpose, existing rows are `access`, no private member in `public_jwk` for either purpose, distinct `private_key_ref`
- [ ] 4.2 Write changeset `0022-signing-key-purpose.sql` (add column, drop `signing_key_one_active`, create the per-purpose index, rollback); update the harness registry if it lists columns; make 4.1 pass
- [ ] 4.3 Write failing `KeyService` tests: first key per purpose at start-up (`g1` appears on a database that has only `k1`, second start creates nothing), `rotateKeys('support_grant')` leaves access keys unchanged and the audit row names the purpose, `retireKeys` uses `SUPPORT_GRANT_MAX_SECONDS` for grant keys, `publishedKeys()` returns access keys only
- [ ] 4.4 Implement the purpose in `src/issuer/key-service.ts` (`activeSigningKey(purpose)`, `findPublicKey(kid)` with purpose, per-purpose `nextKid`, `ensureActiveKey` per purpose); make 4.3 pass
- [ ] 4.5 Write failing `TokenService` tests: purpose chosen from `typ`, other `typ` throws, grant verifies as grant, access token as grant gives `WRONG_TOKEN_TYPE`, grant as access gives `TOKEN_WRONG_TYPE`, grant key with `typ` `JWT` is rejected, access golden fixtures unchanged
- [ ] 4.6 Implement `signDocument` and `verifyDocument` purpose rules in `src/tokens/token-service.ts` (E1 already edited this file: rebase on it, keep its device-token code untouched); make 4.5 pass
- [ ] 4.7 Write failing JWKS tests: `g*` keys never listed, headers and member order unchanged, a minimal RS256 consumer check against the published set cannot find a grant `kid`; run `tests/contracts/k2-contract.test.ts` and the golden tests unchanged
- [ ] 4.8 Update `src/support-grants/handlers.ts` and `verify-support-grant.ts` only if their types changed; run `support-grants.db.test.ts`
- [ ] 4.9 Refactor and run the full unit and db suites of ADMIN

## 5. Edge notes (spec `edge-throttling-notes`)

- [ ] 5.1 Write a failing test `tests/docs/security-infra.test.ts`: the six routes of the spec are in `ALL_ROUTES` and in the document table, variable names and defaults equal `src/config/index.ts`, the three edge facts carry `UNCONFIRMED`, no 12-digit account id, no ARN, no key marker
- [ ] 5.2 Write `docs/security-infra.md` (route table, application controls, edge fix text of M-4 and M-1, the three facts with the AWS WAF developer guide page of 2026-12-04 as the source of fact (a), the alert list without thresholds, the leftover infra items); make 5.1 pass
- [ ] 5.3 Add the paragraph to `../CC_SUIT_TENANT_ADMIN/docs/security-pin.md` (caps quoted from that file, pointer to the ADMIN notes); confirm the TENANT_ADMIN diff is that one file
- [ ] 5.4 Hand the three facts to the infrastructure owner as open items: add them to the report with the OQ-SA1 reference. Do not add a source id to `sources.md` without having read the source

## 6. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 6.1 List the existing tests that assert behaviour this change alters: `signin-protection.db.test.ts` and `signin-throttle.db.test.ts` (scope list), `tenant-auth.db.test.ts` (refresh and invitation), `key-service.db.test.ts` and `signing-key.db.test.ts` (one active key), `support-grants.db.test.ts`, `serverless-config.test.ts` (function count), `tests/isolation/admin-harness.isolation.test.ts`, `tests/db/roles.db.test.ts`
- [ ] 6.2 Update each expectation to the spec value, never by loosening an assertion; record every changed assertion and why in the report

## 7. Run Unit Tests and Verify Database State (MANDATORY)

- [ ] 7.1 Capture the pre-test baseline: row counts of `signin_throttle`, `refresh_token`, `signing_key`, `platform_audit` on a freshly migrated database (all zero except `signing_key`, which holds the bootstrap keys)
- [ ] 7.2 Run targeted tests: throttle, retention, refresh family, key service, token service, JWKS, serverless config
- [ ] 7.3 Run the required suites: `npx jest --selectProjects unit --maxWorkers=2` and `npx jest --selectProjects db --runInBand`; `npm run verify`; the totals must not be below the floor (609 unit passed, 457 db passed) plus the new tests
- [ ] 7.4 Verify the post-test state equals the baseline (the DB tests clean their rows); restore if not
- [ ] 7.5 Write `reports/2026-12-04-step-7-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`; tick this group only after it exists

## 8. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [ ] 8.1 Start the dev server (`npm run dev`, port 3100) with `ADAPTERS=local` and a fresh database; bootstrap a platform user and a tenant through the existing scripts
- [ ] 8.2 Refresh throttle: send 20 `POST /auth/refresh` with an unknown token (401 each), then the 21st (429 `TOO_MANY_ATTEMPTS`, `retry-after: 60`); check the CORS exposure of `retry-after`; wait 62 s and confirm a valid refresh answers 200
- [ ] 8.3 Invitation throttle: 10 unknown tokens (404), then 429; the 11th with a valid password is refused before hashing (response time under 50 ms against about the scrypt cost, informational)
- [ ] 8.4 Reuse: sign in, refresh twice, wait past the grace (set `REFRESH_REUSE_GRACE_SECONDS=2` for the run), present the first token: 401; present the last token: 401; read `platform_audit` for `auth.refresh_reuse_detected` with `SELECT` and confirm no token text in it
- [ ] 8.5 Support grant: request and approve a grant through the platform routes, decode the header with `base64 -d` and confirm `kid` starts with `g` and `typ` is `support-grant+jwt`; `curl /.well-known/jwks.json` lists no `g` key
- [ ] 8.6 Cleanup: set a row's `updated_at` to 8 days ago with `psql`, run `npm run throttle:cleanup`, confirm `deleted: 1`
- [ ] 8.7 Restore: delete the created tenant, user, grant and rows through the teardown script or `psql` as the owner; confirm the baseline counts of 7.1; document all commands and responses in `reports/2026-12-04-step-8-curl-verification.md`

## 9. E2E Testing with Playwright MCP (N/A in this change)

- [ ] 9.1 Record N/A: no console file changes. Run the existing ADMIN console e2e once (`npm --prefix web run e2e`, alone, the lane has no other Playwright run) and record the count (at least 18 passed) to prove the sign-in and refresh flows still work; trace off, no screenshot with credentials
- [ ] 9.2 Confirm the TENANT_ADMIN console refresh path is unchanged (no code edited there): record N/A with that reason

## 10. Update Technical Documentation (MANDATORY)

- [ ] 10.1 Update `docs/api.md` (the two 429 answers, the new variables, the audit action, the JWKS statement), `CLAUDE.md` (new scopes, cleanup Lambda, key purposes) and `.env.example`
- [ ] 10.2 Update `design.md` D14 of `pos-admin-tenant-lifecycle` "Not done here" line with a pointer: "closed by `pos-phase1-security-hardening` (E2), except API Gateway and WAF notes, MFA" (spec update first rule: edit that line in the specs workspace)
- [ ] 10.3 Run `openspec validate pos-phase1-security-hardening --strict` and `openspec validate pos-admin-tenant-lifecycle --strict`; paste the output
- [ ] 10.4 List for the orchestrator the ports or contracts this change needed that no S-1 contract provides: none expected; the grant public key route (OQ-E2-3) is deliberately not built
- [ ] 10.5 `docker compose down -v` for the project; `docker ps -a` shows nothing of `027-admin`; `git status` shows only the owned paths
