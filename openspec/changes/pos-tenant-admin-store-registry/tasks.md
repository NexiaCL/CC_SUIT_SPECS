# Tasks — Tenant Administration Store Registry

Requirements live in `specs/*/spec.md`; rationale in `design.md`. Repository: `../CC_SUIT_TENANT_ADMIN`
(agent `cc-tenant-admin-agent`). TDD in strict order: failing test, implementation, refactor. One small
step at a time. Every table task has three parts: failing database test, Liquibase changeset from the
tenant-table template, harness registration. Changeset numbers continue after `0001-baseline`.

Prerequisite: `pos-platform-dev-environment` task groups 1 to 8 and tasks 10.6 to 10.11 are done in
`CC_SUIT_TENANT_ADMIN` (scaffold, roles, harness, data-access module). `pos-admin-tenant-lifecycle` is
needed only for the contract files of K1 and K2 (golden examples, key set); until it is merged, copy the
examples into `test-support/fixtures/` and replace them at group 14. No Angular code is written here.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_TENANT_ADMIN` create `feature/pos-tenant-admin-store-registry-backend` from `main` (after the environment change is merged to `main`). Under the Software Factory use the factory branch and do not create a second one
- [x] 0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green before any change

## 1. Ports, clock and test fixtures

- [x] 1.1 Write failing unit tests for the ports with fakes: `Clock` (fixed, advanceable), `IdGenerator` (sequential uuid), `EventPublisher` (records, can be told to fail), `TokenVerifier` (in-memory key pair), `ServiceCallerAuthenticator`
- [x] 1.2 Implement the port interfaces and fakes in `test-support/fakes/`; make tests pass
- [x] 1.3 Add factories for tests: tenants `T-A` and `T-B` (through the real K1 consumer, not direct SQL), tenant users with and without `tenant_admin`, a store factory through the real handler

## 2. Tenant snapshot and K1 consumer (`tenant-entitlement-limit`)

- [x] 2.1 Write failing DB tests for `tenant_ref` (insert and read by the app role, cross-tenant probes, `max_stores` check constraint at least 0, `status` values)
- [x] 2.2 Write changeset `0002-tenant-ref.sql` from the tenant-table template, with rollback; make 2.1 pass; register in the harness
- [x] 2.3 Write failing DB tests for `processed_event` and `rejected_event` (operations table not readable by the app role); write changesets `0003` and `0004`; make them pass; register `processed_event` in the harness and allowlist `rejected_event`
- [x] 2.4 Write failing unit tests for `applyTenantEvent`: activation creates the snapshot, duplicate delivery, stale version, limit change to 5, suspension and reinstatement, unknown tenant, unsupported schema version, invalid envelope
- [x] 2.5 Implement `applyTenantEvent` and the thin handler (`batchItemFailures` style) over `withTenant`; make 2.4 pass
- [x] 2.6 Add the K1 golden examples (from `pos-admin-tenant-lifecycle` contracts) to the fixtures and a consumer-side contract test; document OQ-S1 differences in the test names, never by silently mapping unknown names

## 3. Store table and domain rules (`store-registry`)

- [x] 3.1 Write failing DB tests for `store`: PK `(tenant_id, store_id)`, unique `(tenant_id, lower(code))` including closed rows, same code in two tenants allowed, trigger rejecting updates of `tenant_id`, `store_id`, `country_code`, status check, cross-tenant probes
- [x] 3.2 Write changeset `0005-store.sql` (table, forced RLS, policy, grants, immutability trigger, rollback); make 3.1 pass; register in the harness
- [x] 3.3 Write failing unit tests for the pure validators: code format (`S01`, `s 01`, empty, 21 characters), name rules (empty, 101 characters), unknown identity fields in the body
- [x] 3.4 Implement the validators; make 3.3 pass
- [x] 3.5 Write failing unit tests for the state machine: `active` to `closed` only, closed is terminal, no-op change detection, version increments by 1
- [x] 3.6 Implement the state machine; make 3.5 pass

## 4. Event log, audit and outbox (`store-events-k3`, `store-access-and-audit`)

- [x] 4.1 Write failing DB tests for `store_event`: unique `(tenant_id, tenant_seq)`, app role cannot update payload or delete, cross-tenant probes
- [x] 4.2 Write changeset `0006-store-event.sql` (table, RLS, grants, append-only trigger for payload and deletes, rollback); make 4.1 pass; register in the harness
- [x] 4.3 Write the failing DB test for the relay role: `docker/initdb/02-relay-role.sql` creates `tadmin_relay` (no bypass, not owner); it can read `store_event` and update `published_at` and `publish_attempts` only; reading `store` or deleting is refused
- [x] 4.4 Write `docker/initdb/02-relay-role.sql` and changeset `0007-relay-policy.sql`; make 4.3 pass; extend the role audit of the harness to this role
- [x] 4.5 Write failing DB tests for `store_audit`: insert and select by the app role succeed; update and delete fail; update, delete, truncate by the migrator fail by trigger; cross-tenant probes
- [x] 4.6 Write changeset `0008-store-audit.sql`; make 4.5 pass; register in the harness (append-only)
- [x] 4.7 Write failing unit tests for `recordAudit(tx, entry)`: required fields, correlation id from context, rejects `changes` keys named `password`, `token`, `email`
- [x] 4.8 Implement `recordAudit` and the correlation-id context; make 4.7 pass
- [x] 4.9 Write failing unit tests for `appendStoreEvent(tx, ...)`: takes `event_seq` from the locked `tenant_ref` row, builds the envelope and full-state payload, one row per call, `legalEntityRef` null
- [x] 4.10 Implement `appendStoreEvent`; make 4.9 pass

## 5. Create a store with the limit (`store-registry`, `tenant-entitlement-limit`)

- [x] 5.1 Write failing integration tests for `createStore`: 201 with generated id, country from snapshot, version 1, one event, one audit record, all in one transaction; rollback leaves nothing
- [x] 5.2 Write failing integration tests for the limit: fifth store refused with `STORE_LIMIT_REACHED` and no event; closing frees a place; raised limit allows; limit lowered below count; per-tenant limit; `TENANT_SUSPENDED`; `TENANT_NOT_PROVISIONED`; code conflict including a closed code
- [x] 5.3 Implement `createStore` (lock `tenant_ref FOR UPDATE`, count, insert, event, audit); make 5.1 and 5.2 pass
- [x] 5.4 Write the failing concurrency test (3 active stores, 5 parallel creations, exactly one 201 and four 409, 4 active stores at the end); make it pass or fix the locking
- [x] 5.5 Write the failing test that the WARN log `STORE_LIMIT_REACHED` carries tenant id, count and limit and no secret; implement

## 6. Change and close a store

- [x] 6.1 Write failing integration tests for `changeStore`: rename 200 version 2, stale `expected_version` 409, code conflict, no-op (no event, no audit, no version bump), closed store 409, country or id in body 422, suspended 403
- [x] 6.2 Implement `changeStore`; make 6.1 pass
- [x] 6.3 Write failing integration tests for `closeStore`: 200 with version 3 and `closed_at`, event `store-closed`, second close 409, still readable, code stays reserved
- [x] 6.4 Implement `closeStore`; make 6.3 pass

## 7. Token verification, roles and routes (`store-access-and-audit`)

- [x] 7.1 Write failing unit tests for `verifyTenantToken`: no token, expired at 901 s, unknown `kid`, wrong audience, staff token, missing `tenant_id`, key rotation refetch on unknown `kid`
- [x] 7.2 Implement the verifier over the key-set port; make 7.1 pass
- [x] 7.3 Write failing handler tests: write routes need `tenant_admin` (403 `FORBIDDEN` otherwise), read routes need any tenant user, `tenant_id` in body or query ignored or rejected as specified, DELETE route absent
- [x] 7.4 Implement the routes and the dev server mapping; make 7.3 pass
- [x] 7.5 Write failing tests for `resolveCorrelationId` and the routes: empty header (201, generated id in audit and header), 65-character value, line break, quote and space, valid `c-1` and a 64-character id echoed
- [x] 7.6 Implement `resolveCorrelationId` (`^[A-Za-z0-9._:-]{1,64}$`, else generated) in the router; make 7.5 pass

## 8. Read API (`store-read-api`)

- [x] 8.1 Write failing integration tests: list ordered by code, `status` filter, pagination 120 items with a page size of 100, other tenant's store id gives 404 identical to unknown, errors never contain another tenant's data
- [x] 8.2 Implement `GET /v1/stores` and `GET /v1/stores/{storeId}` with the response format of `docs/backend-standards.md`; make 8.1 pass
- [x] 8.3 Write failing tests for `GET /k3/tenants/{tenantId}/stores`: full state with `last_event_seq`, closed stores included, unknown tenant 404, wrong service key 401, tenant token 401
- [x] 8.4 Implement it; make 8.3 pass
- [x] 8.5 Write the failing test that reads still answer 200 when the tenant is at its limit and when suspended; make it pass

## 9. K3 contract, relay and replay (`store-events-k3`)

- [x] 9.1 Write failing contract tests: every file in `contracts/k3/examples/` validates against `contracts/k3/*.schema.json`; `store-created` without `countryCode` fails; no field can carry an email or secret
- [x] 9.2 Write the three schemas and the golden examples (created, changed, closed) with the numbers of the specs; make 9.1 pass
- [x] 9.3 Write failing unit tests for the relay with fakes: publish and mark, publisher failure, crash between publish and mark (same `eventId`), ordering per tenant with two tenants interleaved
- [x] 9.4 Implement the relay (`npm run relay:once`) over the relay role; make 9.3 pass
- [x] 9.5 Write failing tests for `test-support/k3/replay-kit.ts` (delivers an example twice and exposes both deliveries); implement it
- [x] 9.6 Write failing integration tests for `GET /k3/tenants/{tenantId}/events`: cursor, empty page, original ids, no other tenant's events, authentication; implement; make them pass
- [x] 9.7 Write failing tests for `k3:replay`: re-publishes the stored range with identical ids, writes no new `store_event`, writes the `k3.replayed` audit record, exits non-zero on an empty range; implement
- [x] 9.8 Write the failing test that per-tenant sequences have no gaps after a rolled-back change; make it pass

## 10. Isolation and contract hand-off

- [x] 10.1 Run `test:isolation` with all registered tables and the concurrent-pool run; fix findings
- [x] 10.2 Check that `pos-master-tenant-store-registry` task 3.7 and its contract-test group can point to `contracts/k3/`; list the field-name differences found (OQ-S1) in the report of group 12
- [x] 10.3 Refactor: remove duplicated fixtures, confirm no module imports `pg` outside `src/db/`

## 11. Review and Update Existing Unit Tests (MANDATORY)

- [x] 11.1 Review all tests of groups 1 to 10 for names that state input and expected result, independence from order, fake clock instead of the wall clock, no hard-coded secrets
- [x] 11.2 Map every scenario of the five capability specs to at least one test and write the mapping into the report of group 12 (list any scenario without a test and fix it)
- [x] 11.3 Re-run the shared drift check (`scripts/check-shared-drift.sh ../CC_SUIT_ADMIN`) and confirm exit 0

## 12. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 12.1 Capture the pre-test baseline: row counts of every table, `databasechangelog` count, roles present
- [x] 12.2 Run targeted tests per group (`test:unit`, then `test:db`, then `test:isolation`) and record passed, failed, skipped
- [x] 12.3 Run the full `npm run verify` and record totals, runtime and flaky tests
- [x] 12.4 Verify the post-test state equals the baseline; restore with `db:reset` if not, and document it
- [x] 12.5 Create `openspec/changes/pos-tenant-admin-store-registry/reports/YYYY-MM-DD-step-12-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md` and the scenario mapping of 11.2
- [x] 12.6 Mark this group complete only after the tests pass and the report exists

## 13. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 13.1 Start the database (`db:up`), apply `db:migrate`, start `npm run dev` with the fake key set, and inject K1 events for `T-A` (`max_stores` 4) and `T-B` through the consumer entry point
- [x] 13.2 POST: create `S01` as `tenant_admin` of `T-A` (201); same code in lower case (409); body with `store_id` (422); user without role (403); no token (401)
- [x] 13.3 Limit: create `S02`, `S03`, `S04` (201) and a fifth (409 `STORE_LIMIT_REACHED`); close `S04`; create the fifth again (201)
- [x] 13.4 PUT or PATCH: rename `S01` with `expected_version` 1 (200), repeat (409); close `S02`; change the closed store (409)
- [x] 13.5 GET: list, filter by status, read by id; read a `T-A` store id with a `T-B` token (404); service read of full state and the event feed from cursor 2
- [x] 13.6 Relay and replay: `npm run relay:once` and inspect the published events; `npm run k3:replay` for a range; confirm identical event ids
- [x] 13.7 Suspend `T-A` through a K1 event: create gives 403, list gives 200
- [x] 13.8 Restore: stop the dev server, run `db:reset`, delete local event files, confirm the baseline of 12.1
- [x] 13.9 Record every curl command and response in `openspec/changes/pos-tenant-admin-store-registry/reports/YYYY-MM-DD-step-13-curl-verification.md`

## 14. E2E Testing with Playwright MCP (MANDATORY if applicable)

- [x] 14.1 N/A: this change has no user interface (the Angular console is the change `pos-tenant-admin-console-web`). Record the reason in the report of group 13

## 15. Update Technical Documentation (MANDATORY)

- [x] 15.1 Write `CC_SUIT_TENANT_ADMIN/docs/api.md` (endpoints, error codes, examples from group 13) and `docs/contracts.md` (K3 provided, K1 and K2 consumed, links to `contracts/k3/` and the replay kit)
- [x] 15.2 Update `CC_SUIT_TENANT_ADMIN/CLAUDE.md`: the unit owns the store registry and publishes K3; the two roles; the rule that store writes lock the tenant row
- [x] 15.3 Report to the specs workspace (not edited by this change) which open questions OQ-S1 to OQ-S11 changed and the field-name differences with the master consumer copy
- [x] 15.4 Run `openspec validate pos-tenant-admin-store-registry --strict` and fix findings
