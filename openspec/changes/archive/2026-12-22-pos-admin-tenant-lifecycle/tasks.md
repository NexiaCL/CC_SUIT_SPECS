# Tasks — Platform Administration Minimum (Increment 1.0)

Requirements live in `specs/*/spec.md`; rationale in `design.md`. Repository: `../CC_SUIT_ADMIN`
(agent `cc-admin-agent`). TDD in strict order: failing test, implementation, refactor. One small step
at a time. Every table task has three parts: failing database test, Liquibase changeset from the
tenant-table template, harness registration. Changeset numbers continue after `0001-baseline`.

Prerequisite: `pos-platform-dev-environment` task groups 1 to 8 are done in `CC_SUIT_ADMIN`
(scaffold, roles, harness, data-access module). Do not start group 1 before that.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_ADMIN` create `feature/pos-admin-tenant-lifecycle-backend` from `main` (after the environment change is merged to `main`). Under the Software Factory use the factory branch and do not create a second one
- [x] 0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green before any change

## 1. Ports, clock and test fixtures

- [x] 1.1 Write failing unit tests for the ports with fakes: `Clock` (fixed and advanceable), `IdGenerator` (sequential uuid for tests), `InvitationSender` (records messages), `EventPublisher` (records, can be told to fail), `KeyStore` (in-memory RSA pair), `ServiceCallerAuthenticator`
- [x] 1.2 Implement the port interfaces and the fakes in `test-support/fakes/`; make tests pass
- [x] 1.3 Add a staff and tenant factory for tests (`ana` sales, `ben` support, `carla` security, `dora` vendor_auditor) that writes through the real handlers, not direct SQL

## 2. Platform audit (needed by every later group)

- [x] 2.1 Write failing DB tests: insert and read as `admin_app_platform` succeed; update, delete as platform role fail; update, delete, truncate as `admin_migrator` fail by trigger; `admin_app_tenant` select fails with 42501
- [x] 2.2 Write changeset `0002-platform-audit.sql` (table, forced RLS with a policy for the platform role only, grants, append-only trigger, rollback); make 2.1 pass
- [x] 2.3 Write failing unit tests for `recordAudit(tx, entry)`: required fields, `correlation_id` from context, rejects an entry whose `changes` contains keys named `password`, `token`, `email`, `private_key`
- [x] 2.4 Implement `recordAudit` and the correlation-id context; make tests pass
- [x] 2.5 Register `platform_audit` in the harness (platform-scoped, `appendOnly`) and run `test:isolation`
- [x] 2.6 Write failing DB tests for the tenant-role audit grant (INSERT for the current tenant succeeds; other tenant, null tenant, SELECT, UPDATE, DELETE fail with 42501), changeset `0017-platform-audit-tenant-insert.sql` (INSERT-only grant and policy), and update the harness registration and role-grant tests; make them pass (OQ-A12)

## 3. Staff identity: tables, bootstrap, sign-in, permissions

- [x] 3.1 Write failing DB tests for `platform_user` and `platform_user_role` (unique lower-case email, role in `sales support security vendor_auditor`, no tenant column) and for the allowlist reason entries
- [x] 3.2 Write changeset `0003-platform-user.sql`; add both tables to the harness allowlist with reasons; make 3.1 pass
- [x] 3.3 Write failing unit tests for the password hasher (salted, different hashes for the same password, verifies, rejects wrong password, parameters from config, minimum length) and implement it
- [x] 3.4 Write failing tests for the permission matrix as a table-driven test (every role against every permission of design D4); implement `authorize(roles, permission)`
- [x] 3.5 Write failing tests for the bootstrap command (empty table creates `security` user and audit record, refuses when a user exists, password only from the environment and never printed); implement `scripts/bootstrap-platform-user.ts`
- [x] 3.6 Write failing handler tests for `POST /platform/users` (create `ben` as support, unknown role 422, `ana` gets 403); implement with audit
- [x] 3.7 Write failing tests for staff token issue and verification (claims of K2 for staff, 401 on missing, expired at 901 s, wrong signature) using the in-memory `KeyStore`; implement the staff sign-in handler `POST /platform/auth/token` and the request authenticator middleware
- [x] 3.7a Write the failing test that a disabled staff user's unexpired token gets 401 on a staff route, and that an unknown user id gets 401; implement the status lookup in `requireStaff` (OQ-A14)
- [x] 3.8 Write failing tests for a failed staff sign-in (401 `INVALID_CREDENTIALS`, audit `staff.signin_failed`, no password stored); implement

## 4. Country profile catalogue

- [x] 4.1 Write failing DB tests for `country_profile` (unique `(country_code, version)`, status check, seed CL version 1 published only in context `reference-data`, absent in default `schema` context) and allowlist entry
- [x] 4.2 Write changesets `0004-country-profile.sql` and `0005-country-profile-seed-cl.sql` (context `reference-data`); make 4.1 pass
- [x] 4.3 Write failing handler tests for `GET /platform/country-profiles` (lists CL v1) and for the selection rules (`MX` 422 `UNKNOWN_COUNTRY_PROFILE`, draft `XX` from a `test-seed` changeset 422 `PROFILE_NOT_PUBLISHED`); implement
- [x] 4.4 Write the failing unit test for `pinProfileVersion` (versions 1 and 2 published give 2; none published gives `PROFILE_NOT_PUBLISHED`; version 3 published later does not change a pinned tenant); implement as a pure function

## 5. Entitlement catalogue and plans

- [x] 5.1 Write failing DB tests for `entitlement_definition`, `plan`, `plan_entitlement` (typed value columns, one value per key, seed keys `max_stores`, `max_terminals`, `module.product_master`, `module.pos`, seed plan `standard-example` 4, 24, true, true) and the no-billing column test; allowlist entries
- [x] 5.2 Write changesets `0006-entitlement-catalogue.sql` and `0007-entitlement-seed.sql` (context `reference-data`); make 5.1 pass
- [x] 5.3 Write failing unit tests for `validateEntitlementValues` (unknown key, -1, 2.5, "four", boolean as "yes", empty body); implement it as a pure function driven by the catalogue rows
- [x] 5.4 Write the failing test "a new key needs no code change" with a `test-seed` changeset adding `module.reports`; make it pass without handler changes (refactor if a key name is hard-coded)

## 6. Tenant record and change requests

- [x] 6.1 Write failing DB tests for `tenant` (alias unique case-insensitive, status check, `event_seq` and `entitlements_version` default, forced RLS keyed on `id`, platform policy `USING (true)`, tenant policy on `id`, grants as in design D3)
- [x] 6.2 Write changeset `0008-tenant.sql` from the template; register in the harness (`tenant` keyed by `id`, tenant-scoped for `admin_app_tenant`, platform-scoped for `admin_app_platform`); make 6.1 and the harness pass
- [x] 6.3 Write failing DB tests and changeset `0009-tenant-entitlement.sql` for `tenant_entitlement` (primary key `(tenant_id, key)`, value type check, RLS, grants); register in the harness
- [x] 6.4 Write failing DB tests and changeset `0010-change-request.sql` for `change_request` (unique open request per tenant and action, status check, RLS with platform policy only, no grant to the tenant role); register as platform-scoped
- [x] 6.5 Write failing handler tests for `POST /platform/tenants`: 201 pending with open request, entitlement snapshot 4, 24, true, true and version 1, audit `tenant.created`, no outbox row; duplicate alias `ALIAS_TAKEN`, invalid alias and email 422, unknown plan 422, unknown country 422
- [x] 6.6 Implement `createTenant` in one transaction with audit; make 6.5 pass
- [x] 6.7 Write failing handler tests for the decision endpoint: creator stays pending, self approval 403 `SELF_APPROVAL_FORBIDDEN` with audit, sales approver 403, rejection keeps state, second approver activates (`activated_at`, profile version pinned), concurrent decisions give one success and one 409 `REQUEST_ALREADY_DECIDED`
- [x] 6.8 Implement the decision handler with a conditional update on `change_request.status = 'open'`; make 6.7 pass without the event and invitation parts (they are added in groups 7 and 8 and their tests are marked pending here)
- [x] 6.9 Write failing tests for suspension and reinstatement requests (valid, `INVALID_TRANSITION`, `REQUEST_ALREADY_OPEN`, sales 403, state changes on approval); implement
- [x] 6.10 Write failing tests for list (status filter, page size capped at 100) and read (404 `TENANT_NOT_FOUND`, open requests included); implement
- [x] 6.11 Write the failing test that no endpoint changes `country_code` (PUT and PATCH give 404 or 405); confirm and refactor duplication in the handlers

## 7. Entitlement edit and transactional outbox (K1)

- [x] 7.1 Write failing DB tests and changeset `0011-outbox-event.sql` for `outbox_event` (primary key `event_id`, unique `(tenant_id, version)`, `published_at` nullable, RLS platform only); register as platform-scoped
- [x] 7.2 Write failing unit tests for `appendEvent(tx, tenantId, type, payload)`: increments `tenant.event_seq` and writes the same number as `version` (1, 2, 3, 4 over four events), two tenants both start at 1, rollback leaves nothing; implement
- [x] 7.3 Write the K1 JSON Schemas (`contracts/k1/*.v1.schema.json`) and golden examples (`contracts/k1/examples/`) with a failing contract test (examples validate; example without `country_profile_version` fails); make it pass
- [x] 7.4 Write failing tests that activation writes exactly one `tenant-activated` event with `country_code` CL, `country_profile_version` 1, `entitlements_version` 1 and the four entitlement values, and no email; implement in the decision handler (enables the pending tests of 6.8)
- [x] 7.5 Write failing tests that suspension and reinstatement each write one event (`reason_code` carried) and that the activation fails atomically when the outbox write fails; implement
- [x] 7.6 Write failing handler tests for `PUT /platform/tenants/{id}/entitlements`: accepted edit gives version 2 and audit with `max_stores` old 4 new 5, stale version 409 `VERSION_CONFLICT`, unknown key 422, bad types 422, empty 422, auditor 403, pending tenant gives no event, active tenant gives `tenant-entitlements-changed` with all keys; implement
- [x] 7.7 Write failing relay tests (order by version per tenant, publisher failure leaves rows unmarked and republishes the same `event_id`, crash between publish and mark republishes identical content, interleaved tenants stay ordered); implement `publishPending(batch)` with the local JSON-lines publisher under `.local/`
- [x] 7.8 Write the replay kit `test-support/k1/replay-kit.ts` with its own test (delivers an example twice, exposes both deliveries); implement
- [x] 7.9 Write failing handler tests for `GET /k1/tenants` and `/k1/tenants/{id}` (full state with `last_event_version`, pending hidden, 120 tenants give pages of 100 and 20, no or wrong service key 401, tenant token 401, key never logged); implement with the dev `ServiceCallerAuthenticator` and `K1_SERVICE_KEY` in config and `.env.example`

## 8. Issuer: keys, invitation, credentials, sign-in, refresh

- [x] 8.1 Write failing DB tests and changeset `0012-signing-key.sql` for `signing_key` (status check, `private_key_ref` only, no key-material markers); allowlist entry with reason
- [x] 8.2 Write failing unit tests for key generation and the local file `KeyStore` (key outside the repository, `ISSUER_KEY_PATH` ignored by git, `check:secrets` stays green); implement
- [x] 8.3 Write the K2 JSON Schemas (`contracts/k2/access-token-claims.v1.schema.json`, key-set schema) with failing contract tests (tenant token without `tenant_id` fails); implement `issueAccessToken` with claims of design D10 and lifetime 900 s; make them pass
- [x] 8.4 Write failing handler tests for `GET /.well-known/jwks.json` (active and retiring only, no private members `d p q dp dq qi`, `Cache-Control: public, max-age=300`, token verifies by `kid`); implement
- [x] 8.5 Write failing tests for rotation (`k1` retiring and still verifying, `k2` signs new tokens, retire at 1200 s and not at 1199 s using the fake clock, audit `key.rotated` without key material); implement `rotateKeys` and `retireKeys`
- [x] 8.6 Write failing DB tests and changeset `0013-invitation.sql` (hash only, status check, unique pending invitation per tenant and email, RLS, tenant role `SELECT, UPDATE`); register in the harness
- [x] 8.7 Write failing tests that activation creates one invitation with expiry activation plus 604800 s, hands the raw token `<tenant_id>.<random>` to the sender only, and that no column, audit or log line holds the token or email; implement inside the activation transaction (the sender call happens after commit; a failed send leaves the invitation reissuable and is audited)
- [x] 8.8 Write failing DB tests and changeset `0014-identity-user.sql` (unique `(tenant_id, lower(email))`, hash column, status, roles, RLS, tenant role grants); register in the harness
- [x] 8.9 Write failing handler tests for `POST /auth/invitations/accept` (accept 201 and no token returned, 11-character password 422 `WEAK_PASSWORD`, expired at 604801 s 410, reused 409, forged tenant id 404 with no row change, suspended tenant 403); implement with the tenant-scoped transaction opened from the token's tenant part
- [x] 8.9a Write the failing test `invitation-audit-atomicity.db.test.ts` (QA commit `f3f29bb`) and make acceptance write `invitation.accepted` inside the tenant transaction through `recordAudit`; remove the post-commit audit write (OQ-A12)
- [x] 8.10 Write failing handler tests for reissue (`INVALID_TRANSITION` for pending and suspended, old invitation revoked, new created, audit); implement `POST /platform/tenants/{id}/invitations`
- [x] 8.10a Write the failing test that reissue after acceptance answers 409 `INVITATION_ALREADY_ACCEPTED` and changes nothing; implement the check in the reissue transaction (OQ-A16)
- [x] 8.11 Write failing DB tests and changeset `0015-refresh-token.sql` (hash only, `revoked_at`, RLS, tenant role grants); register in the harness
- [x] 8.12 Write failing handler tests for `POST /auth/token` (200 with `exp - iat = 900`, wrong password and unknown alias give identical 401 bodies, pending and suspended tenants with valid credentials give 403 `TENANT_NOT_ACTIVE` and `TENANT_SUSPENDED`, extra `tenant_id` field ignored); implement with the alias lookup through the platform role and credential check inside a tenant transaction
- [x] 8.13 Write failing handler tests for `POST /auth/refresh` (rotation, old token 401 `INVALID_REFRESH_TOKEN`, suspended tenant 403 `TENANT_SUSPENDED`, after reinstatement the old token gives 401 and a new sign-in succeeds); implement
- [x] 8.14 Write the failing test that suspension revokes all 3 live refresh tokens in the same transaction as the state change and that an access token issued 300 s earlier still verifies until `exp`; implement in the suspension decision handler (roadmap test 4)

## 9. Tenant-facing reads and isolation

- [x] 9.1 Write failing handler tests for `GET /tenant/self` and `GET /tenant/self/entitlements` (own data only, `?tenant_id=<B>` ignored, staff token rejected, no tenant value gives 401 without querying); implement running as `admin_app_tenant` with the tenant value from the verified token
- [x] 9.2 Write the failing two-tenant API test (tenants A and B each with an administrator, each reads only its own data); make it pass (roadmap test 5)
- [x] 9.3 Complete the harness registration for every tenant table and role, add the allowlist reasons of the spec, and make `npm run test:isolation` pass including `admin_app_tenant` seeing 0 rows of `change_request`, `outbox_event`, `support_access_grant` and `signing_key`
- [x] 9.4 Run the PoC-2 concurrent runner (200 requests, 100 per tenant) against the tenant-facing read path and record the result file in `reports/`; zero foreign rows expected
- [x] 9.5 Write the failing test that a handler of `/platform/*` never uses the tenant role and a handler of `/tenant/*` never uses the platform role (static guard on handler-to-role wiring); implement

## 10. Support access grant stub (K6)

- [x] 10.1 Write failing DB tests and changeset `0016-support-access-grant.sql` (status check, duration positive, RLS platform only); register as platform-scoped
- [x] 10.2 Write failing handler tests for grant request (201 `requested` with audit `tenant_visible` true, 14401 s 422, empty reason 422, pending tenant 409); implement
- [x] 10.3 Write failing tests for approval (different approver, `exp = t + 3600`, self approval 403, token verifies with the key set, no tenant business data in the payload); implement
- [x] 10.4 Write failing tests for `verifySupportGrant` (valid at `exp - 1`, `EXPIRED` at `exp`, `REVOKED`, `BAD_SIGNATURE`, `WRONG_TOKEN_TYPE`, no caching); implement it and the revoke handler with audit
- [x] 10.5 Write the K6 schema `contracts/k6/support-grant.v1.schema.json` with a contract test; implement

## 11. Platform audit query and dev server

- [x] 11.1 Write failing handler tests for `GET /platform/audit` (filter by tenant 5 of 8 records, sales 403, 120 records paged 100 and 20 newest first); implement with cursor
- [x] 11.2 Write the suite-wide failing test that scans audit columns for passwords, tokens, key markers and emails; make it pass (fix any leak found)
- [x] 11.3 Write failing tests for the `node:http` dev server (route table matches design D12, JSON errors, `X-Correlation-Id` echoed, unknown route 404); implement `npm run dev` on a configurable port
- [x] 11.4 Write failing unit test for the relay command (`npm run relay:once`) and implement it for the manual steps below

## 12. Review and Update Existing Unit Tests (MANDATORY)

- [x] 12.1 Review all tests of groups 1 to 11 for names that state input and expected result, independence from order, use of the fake clock instead of the wall clock, and no hard-coded secrets
- [x] 12.2 Map every scenario of the nine capability specs to at least one test and write the mapping into the report of group 13 (list any scenario without a test and fix it)
- [x] 12.3 Re-run the harness from `pos-platform-dev-environment` and confirm the shared files still match the manifest (`scripts/check-shared-drift.sh ../CC_SUIT_MAESTRA`)

## 13. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 13.1 Capture the pre-test baseline: row counts of every table, `databasechangelog` count, roles present
- [x] 13.2 Run targeted tests per group (`test:unit`, then `test:db`, then `test:isolation`) and record passed, failed, skipped
- [x] 13.3 Run the full `npm run verify` and record totals, runtime and flaky tests
- [x] 13.4 Verify the post-test state equals the baseline; restore with `db:reset` and the `reference-data` context if not, and document it
- [x] 13.5 Create `openspec/changes/pos-admin-tenant-lifecycle/reports/YYYY-MM-DD-step-13-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md` and the scenario mapping of 12.2
- [x] 13.6 Mark this group complete only after the tests pass and the report exists

## 14. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 14.1 Start the database (`db:up`), apply `db:migrate` with contexts `schema,reference-data`, run the bootstrap for `carla`, create `ana` and `ben` through the API, and start `npm run dev`
- [x] 14.2 GET: `/.well-known/jwks.json` (200, no private members, max-age 300), `/platform/country-profiles` (CL v1), `/platform/tenants` (empty list)
- [x] 14.3 POST: staff sign-in for each role; `POST /platform/tenants` as `ana` for `acme-demo` (201 pending); same call as `ben` (403); same alias again (409)
- [x] 14.4 Activation: `ben` approves (200 active); `ana` approving her own request on a second tenant (403); `npm run relay:once` and inspect the one `tenant-activated` event with profile version 1; read the invitation token from the local mailbox
- [x] 14.5 Invitation and sign-in: accept the invitation (201), sign in (200, decode claims), call `/tenant/self` and `/tenant/self/entitlements`, refresh (200, old token 401)
- [x] 14.6 PUT: `ana` edits `max_stores` to 5 with `expected_version` 1 (200), repeat (409), unknown key (422); then restore `max_stores` to 4 with `expected_version` 2 and note that audit and outbox are append-only (the cleanup is a database reset, see 14.9)
- [x] 14.7 Suspension: `ben` requests, `carla` approves; refresh now 403 `TENANT_SUSPENDED`, sign-in 403; K1 pull with the service key shows `suspended`; wrong key 401; request reinstatement, approve, sign in again
- [x] 14.8 K6: `ben` requests a grant for 3600 s, `carla` approves, verify the returned token with the key set, revoke it; `GET /platform/audit` as `carla` shows every step and no secret
- [x] 14.9 Restore: stop the dev server, run `db:reset`, delete `.local/` mailbox and event files, confirm the baseline of 13.1 (counts of tables back to seeded reference data only)
- [x] 14.10 Record every curl command and response in `openspec/changes/pos-admin-tenant-lifecycle/reports/YYYY-MM-DD-step-14-curl-verification.md`

## 15. E2E Testing with Playwright MCP (MANDATORY if applicable)

- [x] 15.1 N/A: this change has no user interface (the admin web application is outside increment 1.0). Record the reason in the report of group 14

## 16. Update Technical Documentation (MANDATORY)

- [x] 16.1 Write `CC_SUIT_ADMIN/docs/api.md` (endpoints of design D12, error codes, examples from group 14) and `docs/contracts.md` (K1, K2, K6 with links to `contracts/` and the replay kit)
- [x] 16.2 Update `CC_SUIT_ADMIN/CLAUDE.md` with the two application roles and the rule "handlers of `/platform/*` use the platform role, tenant-facing handlers use the tenant role"
- [x] 16.3 Report to the specs workspace (not edited by this change) which roadmap test numbers 1 to 6 are green, and which open questions OQ-A1 to OQ-A11 changed
- [x] 16.4 Run `openspec validate pos-admin-tenant-lifecycle` and fix findings

## 17. Sign-in protection and platform hardening (spec `sign-in-protection`, review round 1, factory job 024)

- [x] 17.1 Write failing tests and changeset `0018-signin-throttle.sql` (platform-scoped table, no tenant grant), register it in the harness as platform-scoped
- [x] 17.2 Write failing unit and DB tests for the throttle (atomic reservation, 50 parallel attempts, expiry, doubling lock, success reset, /64 source key); implement `src/auth/signin-throttle.ts` and the `SIGNIN_*` configuration
- [x] 17.3 Write failing handler tests for staff and tenant sign-in (429 `TOO_MANY_ATTEMPTS`, `Retry-After`, uniform for unknown accounts, audit `staff.signin_locked`, source IP from the request context); wire the throttle before the hash comparison
- [x] 17.4 Write failing tests for token checks (`iss`, `typ`, `nbf`, skew 60 s) and update the K2 schema; implement
- [x] 17.5 Write failing tests for per-function environment, the relay runtime and the `ADAPTERS` guard inside the factories; implement `createRelayRuntime`, move secrets out of `provider.environment`
- [x] 17.6 Write failing tests for loopback port binding and the malformed percent path (400 `INVALID_PATH`); implement
- [x] 17.7 Write failing tests for the console CSP and the Playwright artefact settings; implement
- [x] 17.8 Update `docs/api.md`, `docs/dev-environment.md`, `CLAUDE.md` and record the verification in `reports/2026-12-03-step-17-security-hardening.md`; run `openspec validate pos-admin-tenant-lifecycle`
