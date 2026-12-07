# Tasks — Tenant Administration Terminal Registry and PIN Enrolment

Requirements live in `specs/*/spec.md`; rationale in `design.md`. Repository: `../CC_SUIT_TENANT_ADMIN`
(agent `cc-tenant-admin-agent`). Paths are relative to that repository. TDD in strict order: failing test,
implementation, refactor. One small step at a time. Every table task has three parts: failing database
test, Liquibase changeset from the tenant-table template (or the operations-table template for the three
operations tables), harness registration. Changeset numbers continue after the highest existing one of
`pos-tenant-admin-store-registry` (0008 there). English only.

Prerequisite: `pos-tenant-admin-store-registry` task groups 1 to 8 are done (ports, `tenant_ref`, K1
consumer, `store`, event log pattern, audit pattern, token verification, read API pattern) and
`pos-platform-dev-environment` groups 1 to 8 and tasks 10.6 to 10.11. `pos-admin-tenant-lifecycle` is
needed only for the K1 example with `max_terminals` and the K2 key set (copy the examples into
`test-support/fixtures/` until it is merged). The device credential issuer is a port with a fake. No Angular
code is written here.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_TENANT_ADMIN` create `feature/pos-tenant-admin-terminal-registry-backend` from `main` (after the store registry change is merged to `main`). Under the Software Factory use the factory branch and do not create a second one
- [x] 0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green before any change
- [x] 0.3 Confirm the highest existing changeset number and note the next free ones for groups 2 to 6

## 1. Ports, fakes and fixtures

- [x] 1.1 Write failing unit tests for the new ports with fakes: `RandomSource` (scripted values), `PinHasher` (two keys with ids), `DeviceCredentialIssuer` (issue, revoke, can be told to fail or be slow, records calls), `SourceKeyer`
- [x] 1.2 Implement the port interfaces and fakes in `test-support/fakes/`; make the tests pass
- [x] 1.3 Add test factories: tenants `T-A` and `T-B` through the real K1 consumer with `max_terminals` 24, stores `S01` and `S02` through the real store handler, a terminal factory through the real handler (never through direct SQL)

## 2. K1 snapshot extension for terminals (`terminal-registry`)

- [x] 2.1 Write failing DB tests for the altered `tenant_ref`: `max_terminals` nullable int at least 0, `terminal_event_seq` default 0, existing rows unaffected
- [x] 2.2 Write the changeset that adds the two columns, with rollback; make 2.1 pass; keep the harness registration of `tenant_ref`
- [x] 2.3 Write failing unit tests for `applyTenantEvent` with `max_terminals`: activation stores 24, limit change to 30, duplicate, stale version, event without `max_terminals` leaves null. Extend the consumer; make them pass

## 3. Terminal table and domain rules (`terminal-registry`)

- [x] 3.1 Write failing DB tests for `terminal`: PK `(tenant_id, terminal_id)`, foreign key to `store`, unique `(tenant_id, store_id, lower(code))` including retired, same code in two stores allowed, trigger rejecting updates of `tenant_id`, `terminal_id`, `store_id`, status check, cross-tenant probes
- [x] 3.2 Write the changeset (table, forced RLS, policy, grants, immutability trigger, rollback); make 3.1 pass; register in the harness
- [x] 3.3 Write failing unit tests for validators: code (`C01`, `c 01`, empty, 21 characters), name (empty, 101), unknown identity fields and `pin` in the body. Implement them
- [x] 3.4 Write failing unit tests for the state machine: `pending_enrolment` to `enrolled`, `enrolled` to `pending_enrolment` on reissue, any non-retired to `retired`, retired terminal, no-op detection, version increments only for changes of code, name or status. Implement it

## 4. Operations tables, roles and the PIN lookup (`terminal-access-and-audit`, `terminal-pin`)

- [x] 4.1 Write failing DB tests for `terminal_pin_lookup`: primary key on `pin_hash`, `tadmin_app` can insert and delete by `terminal_id` and select only `tenant_id` and `terminal_id`, selecting `pin_hash` is refused, `tadmin_enrol` can select and not write terminals
- [x] 4.2 Write `docker/initdb/03-enrol-role.sql` (role `tadmin_enrol`, no bypass, not owner) and the changeset for `terminal_pin_lookup` with column-level grants and rollback; make 4.1 pass; allowlist it in the harness with the reason "lookup by a secret before the tenant is known"; extend the role audit
- [x] 4.3 Write failing DB tests for `enrolment_attempt` and `source_lockout`: only `tadmin_enrol` reads and writes, `tadmin_app` is refused, no column can hold an address or a PIN (column list test). Write their changesets; make them pass; allowlist them

## 5. PIN generation, hash and display (`terminal-pin`)

- [x] 5.1 Write failing unit tests for `generatePin`: 10 digits with leading zeros kept, values 0 and 9,999,999,999 accepted, a value above the range discarded and redrawn, never fewer than 10 digits, collision retried with a new draw
- [x] 5.2 Implement `generatePin` with rejection sampling over `RandomSource` and the production source over the platform CSPRNG; make 5.1 pass
- [x] 5.3 Write failing unit tests for `hashPin`: keyed, differs by key, stored with key id, input normalised (spaces and hyphens removed, other characters rejected), rotation finds a PIN hashed with the previous key. Implement
- [x] 5.4 Write the failing scan test helper that searches logs, events, audit records and database columns for a given PIN. Implement it and use it in later groups

## 6. Event log and audit (`terminal-events-k3`, `terminal-access-and-audit`)

- [x] 6.1 Write failing DB tests for `terminal_event`: unique `(tenant_id, tenant_seq)`, app role cannot update payload or delete, cross-tenant probes
- [x] 6.2 Write the changeset (table, RLS, grants, append-only trigger, rollback); make 6.1 pass; register in the harness
- [x] 6.3 Write failing DB tests for `terminal_audit` like those of `store_audit` (insert and select, update and delete refused, triggers refuse the migrator, cross-tenant probes). Write the changeset; make them pass; register as append-only
- [x] 6.4 Write failing unit tests for `recordTerminalAudit`: required fields, correlation id, forbidden keys `pin`, `password`, `token`, `email`. Implement
- [x] 6.5 Write failing unit tests for `appendTerminalEvent(tx, ...)`: takes `terminal_event_seq` from the locked `tenant_ref` row, builds the envelope and full state, `terminal-retired` carries ids only, no secret field is possible. Implement
- [x] 6.6 Extend the relay role: failing DB test that `tadmin_relay` can read `terminal_event` and update only `published_at` and `publish_attempts`, and cannot read `terminal`. Write the policy changeset; make the test pass; extend the role audit

## 7. Create a terminal with the limit (`terminal-registry`, `terminal-pin`)

- [x] 7.1 Write failing integration tests for `createTerminal`: 201 with generated id, store from the path, version 1, one event, one audit record, one lookup row, the PIN in the body with `Cache-Control: no-store`, all in one transaction, rollback leaves nothing
- [x] 7.2 Write failing tests for the refusals: store of another tenant 404, closed store `STORE_CLOSED`, code conflict including a retired code, `TENANT_SUSPENDED`, `TENANT_NOT_PROVISIONED` when `max_terminals` is null, limit reached with no event, retirement frees a place, raised and lowered limits, limit per tenant
- [x] 7.3 Implement `createTerminal` (lock `tenant_ref FOR UPDATE`, count, insert, hash and lookup insert with collision retry, event, audit); make 7.1 and 7.2 pass
- [x] 7.4 Write the failing concurrency test (22 terminals, limit 24, 5 parallel creations, exactly 2 succeed); make it pass or fix the locking
- [x] 7.5 Write the failing test that the PIN is absent from every log line, event and audit record of the create path (task 5.4 helper). Fix as needed

## 8. Change, reissue and retire (`terminal-registry`, `terminal-pin`)

- [x] 8.1 Write failing integration tests for `changeTerminal`: rename 200 version 2, stale `expected_version` 409, code conflict, no-op without event or audit or version bump, retired 409, `store_id` in the body 422, suspended 403
- [x] 8.2 Implement `changeTerminal`; make 8.1 pass
- [x] 8.3 Write failing integration tests for `reissuePin`: pending terminal gets a new PIN, the old one is refused, no event, version unchanged, audit written; enrolled terminal returns to pending with version 3, generation increased, issuer revoke called, `terminal-changed` event; retired 409; role required; lock cleared
- [x] 8.4 Implement `reissuePin` (delete old lookup row, insert new, revoke through the port); make 8.3 pass
- [x] 8.5 Write failing integration tests for `retireTerminal`: version 3, `retired_at`, lookup row deleted, revoke called for an enrolled terminal, event `terminal-retired`, second retire 409, still readable, code reserved
- [x] 8.6 Implement `retireTerminal`; make 8.5 pass

## 9. Enrolment exchange (`terminal-enrolment-exchange`)

- [x] 9.1 Write failing unit tests for the uniform failure builder: every reason produces the same status, code and body; reasons only in the internal result
- [x] 9.2 Write failing integration tests for the exchange success path: 201 with ids, credential from the fake issuer, terminal `enrolled` at version 2, event and audit written, lookup row deleted, issuer received tenant, store, terminal, public key and generation from the registry only
- [x] 9.3 Write failing integration tests for refusals with identical answers: unknown PIN, expired (at 73 hours), spent, old reissued PIN, retired terminal, closed store, suspended tenant, wrong `expected_store_id` (PIN stays valid). Check the reasons in audit or attempt rows
- [x] 9.4 Implement the exchange: validate body shape first, lookup as `tadmin_enrol`, then the transaction as `tadmin_app` under `withTenant` with `FOR UPDATE`, issuer call, state change, lookup deletion, event and audit; make 9.1 to 9.3 pass
- [x] 9.5 Write the failing parallel test (two requests, one PIN: one 201, one 401, issuer called once) and the slow issuer test; make them pass
- [x] 9.6 Write failing tests for issuer failure: 503 `ISSUER_UNAVAILABLE`, terminal still pending, lookup row present, no event, retry succeeds. Implement the rollback path
- [x] 9.7 Write the failing "no timing oracle" test (unknown and expired PIN perform the same database calls before answering, counted through a spy). Make it pass
- [x] 9.8 Write failing tests for validation: body without public key, 9-digit PIN, 422 whatever the PIN. Implement

## 10. Rate limiting, lockout and alarm (`terminal-enrolment-exchange`)

- [x] 10.1 Write failing tests for the per-source limit with a virtual clock (10 per minute pass, the 11th is 429 with `Retry-After` and the PIN is not looked up, another source unaffected, opaque source key stored, no address in any column)
- [x] 10.2 Implement the limiter over `enrolment_attempt`; make 10.1 pass
- [x] 10.3 Write failing tests for lockout: 5 failures within 10 minutes lock 15 minutes, a correct PIN during the lock gets 429 and is not consumed, the second lock is 30 minutes, the cap is 24 hours, unlock after the time, counters survive a rolled-back exchange. Implement over `source_lockout`
- [x] 10.4 Write failing tests for the terminal lock (5 bad requests with a valid PIN lock the terminal 15 minutes, reissue clears it). Implement
- [x] 10.5 Write failing tests for the global alarm (more than 100 failures in a minute: WARN log without a PIN and a halved per-source limit; back to normal after a quiet minute). Implement
- [x] 10.6 Write the cleanup command test and implement `npm run enrolment:cleanup` (7 day retention as a parameter, audit untouched)

## 11. Token verification, routes and read API (`terminal-access-and-audit`, `terminal-registry`)

- [x] 11.1 Write failing handler tests: write routes need `tenant_admin`, reads need any tenant user, tenant never from body or query, no DELETE route, the device route ignores a user token
- [x] 11.2 Implement the routes and the dev server mapping for `POST /v1/stores/{storeId}/terminals`, `GET /v1/stores/{storeId}/terminals`, `GET` and `PATCH /v1/terminals/{terminalId}`, `POST /v1/terminals/{terminalId}/pin/reissue`, `POST /v1/terminals/{terminalId}/retire`, `POST /device/v1/enrolments`; make 11.1 pass
- [x] 11.3 Write failing integration tests for the read API: list ordered by code, filter by status, `has_valid_pin` and `pin_expires_at`, another tenant's id gives 404 identical to unknown, no PIN, hash, key or credential in any read (scan), reads work at the limit and when suspended
- [x] 11.4 Implement the reads; make 11.3 pass
- [x] 11.5 Write failing tests for `GET /k3/tenants/{tenantId}/terminals` (all states, last event sequence, wrong service key 401, tenant token 401). Implement

## 12. K3 contract, relay and replay (`terminal-events-k3`)

- [x] 12.1 Write failing contract tests: every terminal example in `contracts/k3/examples/` validates against its schema, `terminal-created` without `storeId` fails, no secret field can exist
- [x] 12.2 Write the three schemas and golden examples (created, changed to enrolled, retired) with the numbers of the specs; make 12.1 pass
- [x] 12.3 Write failing unit tests for the relay over terminal events with fakes: publish and mark, publisher failure, crash between publish and mark, ordering per tenant. Extend the relay (`npm run relay:once`) to both event tables; make them pass
- [x] 12.4 Extend `test-support/k3/replay-kit.ts` with terminal examples and the "terminal before its store" case; write and pass its tests
- [x] 12.5 Write failing integration tests for `GET /k3/tenants/{tenantId}/terminal-events` (cursor, empty page, original ids, isolation, authentication). Implement
- [x] 12.6 Write failing tests for `k3:replay --family terminal` (identical ids, no new row, audit record, non-zero exit on an empty range). Implement
- [x] 12.7 Write the failing test that store and terminal sequences have no gaps and do not influence each other after a rolled-back change. Make it pass

## 13. Isolation and hand-off

- [x] 13.1 Run `test:isolation` with all registered tables, the three allowlisted operations tables and the concurrent-pool run; fix findings
- [x] 13.2 Check the privilege matrix of all four roles against the specs (`tadmin_app`, `tadmin_relay`, `tadmin_enrol`, migrator) with the role audit
- [x] 13.3 Hand off to `pos-tenant-admin-fleet-dashboard`: expose a read function `listExpectedTerminals(tenantId, storeId)` over the registry for the read model, with its test
- [x] 13.4 Refactor: remove duplicated fixtures, confirm no module imports `pg` outside `src/db/` and no module logs a request body of the device route

## 14. Review and Update Existing Unit Tests (MANDATORY)

- [x] 14.1 Review all tests of groups 1 to 13 for names that state input and expected result, independence from order, fake clock, scripted random source, no hard-coded secrets (the illustrative PIN appears only in tests)
- [x] 14.2 Review the tests of `pos-tenant-admin-store-registry` that read `tenant_ref` or the K1 consumer and update them for the new columns
- [x] 14.3 Map every scenario of the five capability specs to at least one test and write the mapping into the report of group 15 (list any scenario without a test and fix it)
- [x] 14.4 Re-run the shared drift check and confirm exit 0

## 15. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 15.1 Capture the pre-test baseline: row counts of every table, `databasechangelog` count, roles present
- [x] 15.2 Run targeted tests per group (`test:unit`, then `test:db`, then `test:isolation`) and record passed, failed and skipped
- [x] 15.3 Run the full `npm run verify` and record totals, runtime and flaky tests
- [x] 15.4 Verify the post-test state equals the baseline; restore with `db:reset` if not, and document it
- [x] 15.5 Create `openspec/changes/pos-tenant-admin-terminal-registry/reports/YYYY-MM-DD-step-15-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md` and the scenario mapping of 14.3
- [x] 15.6 Mark this group complete only after the tests pass and the report exists

## 16. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 16.1 Start the database (`db:up`), apply `db:migrate`, start `npm run dev` with the fake key set and the fake issuer, inject K1 events for `T-A` (`max_stores` 4, `max_terminals` 24) and `T-B`, create store `S01` of `T-A`
- [x] 16.2 POST: create `C01` as `tenant_admin` (201, PIN in the body, `Cache-Control: no-store`); same code in lower case (409); body with `terminal_id` (422); user without role (403); no token (401); closed store (409)
- [x] 16.3 Limit: create terminals up to the limit with a small test limit, then one more (409 `TERMINAL_LIMIT_REACHED`); retire one and create again (201)
- [x] 16.4 Device API: exchange the PIN with a test public key (201), repeat (401 `ENROLMENT_REJECTED`), wrong PIN (401 with the identical body), a 9-digit PIN (422), 11 attempts in a minute from one source (429 with `Retry-After`), 5 failures then a correct PIN while locked (429)
- [x] 16.5 PATCH and reissue: rename with `expected_version` (200), repeat (409), reissue (new PIN, old PIN refused), reissue an enrolled terminal (back to pending), retire (200) and retire again (409)
- [x] 16.6 GET: list, filter by status, read by id (no PIN anywhere), a `T-A` terminal id with a `T-B` token (404), service read of full state and the terminal event feed from cursor 1
- [x] 16.7 Relay and replay: `npm run relay:once`, inspect the published terminal events, `npm run k3:replay -- --family terminal` for a range, confirm identical event ids and that no PIN appears in any file
- [x] 16.8 Restore: stop the dev server, run `db:reset`, delete local event files, confirm the baseline of 15.1
- [x] 16.9 Record every curl command and response (PINs masked) in `openspec/changes/pos-tenant-admin-terminal-registry/reports/YYYY-MM-DD-step-16-curl-verification.md`

## 17. E2E Testing with Playwright MCP (MANDATORY if applicable)

- [x] 17.1 N/A: this change has no user interface (the Angular console is the change `pos-tenant-admin-console-web`, OQ-T1 and the console of OQ-S2). Record the reason in the report of group 16

## 18. Update Technical Documentation (MANDATORY)

- [x] 18.1 Update `CC_SUIT_TENANT_ADMIN/docs/api.md` (terminal and device endpoints, error codes, examples from group 16 with masked PINs) and `docs/contracts.md` (K3 terminal events, the issuer port, links to `contracts/k3/`)
- [x] 18.2 Update `CC_SUIT_TENANT_ADMIN/CLAUDE.md`: the unit owns the terminal registry and the PIN, the four roles, the rule that the PIN is never logged, stored or returned after creation, the rule that terminal writes lock the tenant row
- [x] 18.3 Write `docs/security-pin.md` in the repo: entropy, mitigations M1 to M10, residual risk and OQ-T1 for the user
- [x] 18.4 Report to the specs workspace (not edited by this change): the answers to OQ-S2 and OQ-S6 for terminals, the K1 `max_terminals` field name check, the issuer extension needed in `pos-admin-tenant-lifecycle` (OQ-T2)
- [x] 18.5 Run `openspec validate pos-tenant-admin-terminal-registry --strict` and fix findings

## 19. Hardening of the enrolment, the credential and the isolation of the lookup (security review round 1, job 023)

Source: `factory/jobs/round-1-security-review.md` findings M-1, M-2, M-3, M-5, M-6, L-1, L-5, L-6, L-8, L-9. Design: D4, D9, D12 and the requirements added to `terminal-enrolment-exchange`, `terminal-pin` and `terminal-access-and-audit`.

- [x] 19.1 Update design D4, D9 and D12 and the three capability specs with the rules above (artifacts first)
- [x] 19.2 Write failing tests for atomic reservation of the attempt (50 parallel wrong PINs, at most the limit reaches the lookup); add the `pending` outcome changeset and the reservation; make them pass
- [x] 19.3 Write failing unit tests for the source key (IPv6 /64, IPv4, non-IP); implement
- [x] 19.4 Write failing DB tests for the cap counters (global, store, tenant, cross-instance, given back on success); add changeset `enrolment_cap_counter`, configuration and the 429 / uniform 401 behaviour; make them pass
- [x] 19.5 Write failing tests for the minimum refusal duration with a fake sleep; implement and configure `ENROL_REFUSAL_MIN_MS`
- [x] 19.6 Write failing DB tests for row-level security on `terminal_pin_lookup` (tenant delete, tenant plant, enrol read-only); add the changeset; update the harness registry and the privilege matrix
- [x] 19.7 Write failing tests for the dev credential (generation, `cnf`, revoked generation never verifies, orphan revoke); implement in the dev adapters and the exchange
- [x] 19.8 Write failing tests for the token verifier (`iss`, `typ`, `nbf`), the JWKS source (https only, timeout, size cap, refetch backoff, key filter), the service key length and the malformed percent path; implement
- [x] 19.9 Bind the compose ports to `127.0.0.1` with a test over `compose.yaml`
- [x] 19.10 Run the full verification and write `reports/2026-12-03-step-19-security-hardening.md`
