# Tasks: pos-master-tenant-store-registry

Target repo: `../CC_SUIT_MAESTRA`, agent `cc-maestra-agent`. Requirements: `specs/*/spec.md`. Rationale: `design.md`. TDD throughout: write the failing test, make it pass, refactor. One task per sitting. All code, comments, logs and commit messages in English.

Assumed repository layout (from `pos-platform-dev-environment`; adapt names if that change differs): `src/` (handlers, services, repositories, db), `db/changelog/` (Liquibase), `test/unit/`, `test/integration/`, `test/simulators/`, `contracts/consumed/`. Paths below are relative to `CC_SUIT_MAESTRA`. Reports go to `openspec/changes/pos-master-tenant-store-registry/reports/` in this specs repo.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_MAESTRA`, create branch `feature/pos-master-tenant-store-registry-backend` from `main` (when run through the Software Factory, use the factory branch instead and do not create a second one)
- [x] 0.2 Verify the branch and a clean working tree
- [x] 0.3 Verify prerequisites from `pos-platform-dev-environment`: `docker compose up` starts PostgreSQL, the Liquibase runner applies an empty changelog, `npm test` runs. If any is missing, STOP and report it; do not scaffold the repository in this change
- [x] 0.4 Read `openspec/config.yaml`, `docs/base-standards.md`, `docs/backend-standards.md` and note the response envelope and error-class conventions to follow

## 1. Roles, tenant data access and RLS harness (`master-tenant-data-access`)

- [x] 1.1 Write failing integration test: roles `maestra_owner`, `maestra_app`, `maestra_consumer` exist with `rolbypassrls` and `rolsuper` false
- [x] 1.2 Add Liquibase changelog `001-roles.sql` creating the roles with rollback, passwords from environment, none in code
- [x] 1.3 Write failing integration test for `withTenant`: value set inside the transaction, unset after commit on the same pooled connection, unset after rollback
- [x] 1.4 Implement `withTenant(tenantId, fn)` using `set_config('app.tenant_id', $1, true)` with a parameterised call and UUID validation of the input
- [x] 1.5 Write failing test: an invalid (non-UUID) tenant id is rejected before any SQL runs
- [x] 1.6 Write failing test for the structural schema check (every table with `tenant_id` has forced RLS and a PK starting with `tenant_id`), run against a deliberately bad fixture table
- [x] 1.7 Implement the schema check as a reusable test helper `assertTenantTableRules()`
- [x] 1.8 Write failing test for the cross-tenant harness `assertTenantIsolation(table, seedRow)` including the failure case on a table without RLS
- [x] 1.9 Implement the harness (SQL level; API level hook added in 8.x)
- [x] 1.10 Write failing test: with no tenant value set, reads return zero rows and inserts are rejected, for a fixture tenant table created with the standard policy template
- [x] 1.11 Add a Liquibase policy template (documented snippet or SQL function) used by every later tenant table: enable, force, policy for `SELECT/INSERT/UPDATE/DELETE` with `USING` and `WITH CHECK`
- [x] 1.12 Write failing test that the default database connection configuration used by the API and the consumer runs as `maestra_app` and `maestra_consumer` respectively, never as the owner
- [x] 1.13 Implement connection configuration per role (credentials from environment variables, never logged)
- [x] 1.14 Refactor: remove duplication between the helpers

## 2. Tenant tables and change counter (`master-tenant-partition`)

- [x] 2.1 Write failing integration tests for `tenant_ref` and `tenant_change_counter` structure: PK `tenant_id`, forced RLS, `assertTenantTableRules()` passes
- [x] 2.2 Add changelog `002-tenant-ref.sql` (tenant_ref, tenant_change_counter) with grants, policies and rollback
- [x] 2.3 Write failing test: cross-tenant read of `tenant_ref` and `tenant_change_counter` returns nothing (harness)
- [x] 2.4 Write failing tests for `nextRowVersion`: strictly increasing per tenant, independent between tenants, `TENANT_NOT_FOUND` for unknown tenant
- [x] 2.5 Implement `nextRowVersion(tenantId)` as one atomic `UPDATE ... RETURNING` inside the caller transaction
- [x] 2.6 Write failing concurrency test: 20 concurrent transactions get 20 distinct values
- [x] 2.7 Make the concurrency test pass (adjust isolation or statement if needed) and record the measured throughput in the test output for increment 1.9

## 3. Event envelope, simulators (test doubles) and consumer-side contract (`master-event-consumption`)

- [x] 3.1 Write failing tests for envelope validation: missing field, bad UUID, bad timestamp, version below 1, unknown type, schema version 2
- [x] 3.2 Implement the envelope parser and result types (`APPLIED`, `DUPLICATE`, `IGNORED_STALE`, `IGNORED_EXISTING`, `REJECTED(reason)`)
- [x] 3.3 Add consumer-side schema copies `contracts/consumed/k1/tenant-activated.v1.schema.json` and `contracts/consumed/k3/store-{created,changed,closed}.v1.schema.json` following the payloads in `design.md` D4
- [x] 3.4 Write failing test: simulator output for each event type validates against the schema copy
- [x] 3.5 Implement `test/simulators/tenant-event-simulator.ts` and `store-event-simulator.ts` (deterministic ids from a seed, valid and deliberately invalid builders)
- [x] 3.6 Write failing contract test: tightening the schema copy without updating the simulators fails
- [x] 3.7 Write a short `contracts/consumed/README.md` stating that these copies follow the provider schemas (K1: `CC_SUIT_ADMIN/contracts/k1/`, K3: `CC_SUIT_TENANT_ADMIN/contracts/k3/`, owner of K3 per decision D-R1) and that the simulators are test doubles of those contracts

## 4. Inbox and rejection tables (`master-event-consumption`)

- [x] 4.1 Write failing integration tests: `processed_event` has PK (`tenant_id`, `event_id`), forced RLS; `rejected_event` has PK `event_id`, no grant to `maestra_app`
- [x] 4.2 Add changelog `003-event-tables.sql` with grants, policies and rollback
- [x] 4.3 Write failing tests for the inbox repository: insert once, second insert reports duplicate, same event id in two tenants is independent
- [x] 4.4 Implement the inbox repository (`INSERT ... ON CONFLICT DO NOTHING` and row count check)
- [x] 4.5 Write failing tests for the rejection repository: first rejection, repeated rejection increments `attempts`, `resolved_at` set when the event is later applied
- [x] 4.6 Implement the rejection repository with upsert on `event_id`
- [x] 4.7 Write failing test: `maestra_app` selecting from `rejected_event` is denied
- [x] 4.8 Verify 4.7 passes with the grants of 4.2

## 5. Tenant activation consumer (`master-tenant-partition`)

- [x] 5.1 Write failing unit test (fake ports): first `tenant-activated` creates tenant_ref, counter 0, runs hooks in order, writes inbox
- [x] 5.2 Implement `applyTenantEvent` and the hook registry (`registerPartitionHook`)
- [x] 5.3 Write failing integration test: replay returns `DUPLICATE`, counts stay 1, hooks run once
- [x] 5.4 Make 5.3 pass
- [x] 5.5 Write failing test: new event id for an existing tenant returns `IGNORED_EXISTING` and logs WARN
- [x] 5.6 Implement the ignored-existing branch
- [x] 5.7 Write failing test: a hook that throws leaves no `tenant_ref`, counter or inbox row
- [x] 5.8 Make 5.7 pass (single transaction wrapping the hooks)
- [x] 5.9 Write failing test: a second tenant activation does not affect the first (isolation, harness)
- [x] 5.10 Refactor and keep the service free of SQL (repository ports)

## 6. Store consumer and replica (`master-store-ref-replica`)

- [x] 6.1 Write failing integration tests for `store_ref` structure: PK (`tenant_id`, `store_id`), unique (`tenant_id`, `code`), forced RLS, FK (`tenant_id`) to `tenant_ref`
- [x] 6.2 Add changelog `004-store-ref.sql` with immutability trigger (rejects update of `tenant_id`, `store_id`, `country_code`), grants, policy, rollback
- [x] 6.3 Write failing tests: direct SQL update of `store_id` and of `country_code` is rejected by the database
- [x] 6.4 Write failing unit tests (table-driven) for the decision function `decideStoreEvent(currentRow, event)`: created on empty, created replay stale, changed newer, changed stale, changed on missing (`UNKNOWN_STORE`), closed, changed on retired (`STORE_RETIRED`), country change (`IMMUTABLE_FIELD_CHANGE`)
- [x] 6.5 Implement `decideStoreEvent` as a pure function
- [x] 6.6 Write failing integration test: `store-created` produces one row, `ACTIVE`, version 1, `row_version` from the counter
- [x] 6.7 Implement `applyStoreEvent` (unknown tenant check, inbox, decision, repository write, rejection recording)
- [x] 6.8 Write failing test: duplicate event leaves the row, `row_version`, `updated_at` and the counter unchanged
- [x] 6.9 Write failing test: order 1, 3, 2 ends at version 3 with the version-2 event stored as `IGNORED_STALE`
- [x] 6.10 Write failing test: `store-changed` before `store-created` is rejected `UNKNOWN_STORE`, not in inbox, then applied on redelivery with the rejection marked resolved
- [x] 6.11 Write failing test: code conflict rejected; same code in two tenants accepted
- [x] 6.12 Write failing test: `store-closed` sets `RETIRED`, row kept; a later change is rejected `STORE_RETIRED`
- [x] 6.13 Write failing test: store event for an unknown tenant is rejected `UNKNOWN_TENANT`, recorded, creates nothing
- [x] 6.14 Make 6.6 to 6.13 pass one at a time, committing after each green
- [x] 6.15 Write failing test: third store with `max_stores` 2 (K1 entitlement key) is applied and logs `ENTITLEMENT_EXCEEDED_OBSERVED` (count 3, limit 2); implement
- [x] 6.16 Write failing test: failure after the `store_ref` insert leaves no row and no inbox row; make it pass
- [x] 6.17 Add the cross-tenant harness run for `store_ref` and `processed_event`, and a test that the same `store_id` in two tenants coexists
- [x] 6.18 Refactor: extract common transaction and rejection handling shared by tenant and store consumers (pattern: both follow envelope, tenant check, inbox, decide, write)

## 7. Store directory port (`master-store-ref-replica`)

- [x] 7.1 Write failing tests for `getStore` and `assertStoreAssignable`: active ok, unknown `STORE_NOT_FOUND`, other-tenant id `STORE_NOT_FOUND` (same error), retired `STORE_RETIRED`
- [x] 7.2 Implement `StoreDirectory` over the repository under `withTenant`
- [x] 7.3 Export the port and error classes from the package entry point for use by increment 1.4, and document it in the README of `src/stores/`

## 8. Read-only store API (`master-store-ref-replica`)

- [x] 8.1 Write failing handler tests for `GET /v1/stores`: tenant from token, ordered by code, cursor pagination, `status` filter, `{ data, message }` envelope
- [x] 8.2 Implement the list handler and repository query (keyset pagination on `code`, parameterised)
- [x] 8.3 Write failing handler tests for `GET /v1/stores/{storeId}`: found, retired found, other tenant gives 404 `NOT_FOUND`, malformed id 400 `VALIDATION_ERROR`
- [x] 8.4 Implement the get handler
- [x] 8.5 Write failing tests: no token 401, missing read scope 403, body or query `tenantId` ignored
- [x] 8.6 Implement token verification middleware against a test key set (K2 stub), scope check `catalogue:read` (working name)
- [x] 8.7 Write failing tests: `POST`, `PUT`, `PATCH`, `DELETE` on both paths return 404 or 405 and change nothing
- [x] 8.8 Verify no write route is registered (serverless config test)
- [x] 8.9 Add the API-level cross-tenant test to the harness (T-B cannot list or read T-A stores)
- [x] 8.10 Add `GET /v1/stores` and `/v1/stores/{storeId}` to `openapi/master.v1.yaml` and a test that the handlers conform to it

## 9. Lambda handler for events (`master-event-consumption`)

- [x] 9.1 Write failing handler tests with SQS batch fixtures: all valid, one malformed JSON, one `UNKNOWN_STORE`, one transient database error
- [x] 9.2 Implement the SQS handler returning `batchItemFailures` per the rules in the spec (retry `UNKNOWN_STORE`, `UNKNOWN_TENANT`, transient errors; acknowledge other rejections)
- [x] 9.3 Write failing test: logs for a rejected event contain id, type, tenant and reason and no `Authorization` value or credential
- [x] 9.4 Implement structured logging with a redaction allowlist
- [x] 9.5 Add the consumer function and queue event source to `serverless.yml` (local emulation per `pos-platform-dev-environment`) and a test that no HTTP route points to the consumer

## 10. Contract hand-off

- [x] 10.1 Write the consumer-driven contract test file listing exactly the fields the master reads from each event type
- [x] 10.2 Open a note (file `contracts/consumed/OPEN_ITEMS.md`) listing OQ-R1 to OQ-R5 for the providers of K1 and K3
- [x] 10.3 Write the failing contract test that validates the golden examples of `../CC_SUIT_TENANT_ADMIN/contracts/k3/examples/` (and of `../CC_SUIT_ADMIN/contracts/k1/examples/`) against the consumer-side copy; skip with a clear message only when the sibling path is absent (dependency `pos-tenant-admin-store-registry` or `pos-admin-tenant-lifecycle` not yet implemented), never skip when it exists Done for K1 (`tests/contracts/provider-k1-examples.test.ts`, sibling) and K3 (`tests/contracts/provider-k3-examples.test.ts`: examples copied to `contracts/consumed/k3/provider/` with a sha256 manifest, plus a sibling comparison). Sibling checks fail instead of skipping when `CONTRACTS_REQUIRED=1`.
- [x] 10.4 Write the failing test that the K3 simulator output equals the provider golden examples; make it pass; record every field-name difference with the provider in `contracts/consumed/OPEN_ITEMS.md` Done for K1 and K3 (`provider-k3-examples.test.ts`); no field-name difference found (OQ-K3-1 resolved).

## 11. Review and Update Existing Unit Tests (MANDATORY)

- [x] 11.1 Review every existing test in the repository for assumptions broken by the new roles, `withTenant` and RLS
- [x] 11.2 Update tests that touch the database to use `withTenant` or the owner role for setup only
- [x] 11.3 Remove duplicated fixtures and keep the simulators as the single source of event fixtures (they stay equal to the provider examples, task 10.4)

## 12. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 12.1 Capture the pre-test database baseline (row counts of `tenant_ref`, `tenant_change_counter`, `store_ref`, `processed_event`, `rejected_event`; roles; Liquibase `DATABASECHANGELOG` count)
- [x] 12.2 Run targeted unit and integration tests for the changed modules
- [x] 12.3 Run the full suite and the structural schema check
- [x] 12.4 Verify the post-test database state equals the baseline, restore if needed (tests clean up by tenant id)
- [x] 12.5 Verify Liquibase rollback of the four changelogs and re-apply on an empty database
- [x] 12.6 Create report `openspec/changes/pos-master-tenant-store-registry/reports/YYYY-MM-DD-step-12-unit-test-and-db-verification.md` using the template of `docs/openspec-tasks-mandatory-steps.md`
- [x] 12.7 Mark this step complete only after tests pass and the report exists

## 13. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Only two GET endpoints exist. The consumer has no HTTP endpoint: it is exercised through `serverless invoke local` with simulator batches.

- [x] 13.1 Start the local stack (PostgreSQL, Liquibase, API offline) and note database state
- [x] 13.2 Inject a `tenant-activated` event and two `store-created` events through the consumer with the simulator CLI (`serverless invoke local`), and verify rows with `psql`
- [x] 13.3 `curl` `GET /v1/stores` with a test token for T-A: expect 200 and two stores
- [x] 13.4 `curl` `GET /v1/stores/{storeId}` found, and with a T-B token: expect 404
- [x] 13.5 `curl` error cases: no token (401), wrong scope (403), malformed id (400), `POST /v1/stores` (404 or 405)
- [x] 13.6 Replay the same events and verify counts unchanged; send a store event for an unknown tenant and verify one `rejected_event` row
- [x] 13.7 Restore the database state (delete the test tenants by tenant id as the owner role) and verify it matches the baseline
- [x] 13.8 Document every command and response in `openspec/changes/pos-master-tenant-store-registry/reports/YYYY-MM-DD-step-13-curl-verification.md`

## 14. E2E Testing with Playwright MCP

- [x] 14.1 N/A. This change has no user interface. Reason recorded in the step 13 report. The admin UI for the catalogue is the change `pos-master-catalogue-web`. Packaging with `frameworkVersion` '3' (superseding the '4' of design D1) is the change `pos-serverless-v3-alignment`.

## 15. Update Technical Documentation (MANDATORY)

- [x] 15.1 Update `CC_SUIT_MAESTRA/README.md`: tenant partition, store replica, roles, `withTenant`, how to run simulators (test doubles of K1 and K3) and tests
- [x] 15.2 Add `docs/tenant-isolation.md` in the repo describing the RLS pattern and the harness for later authors
- [x] 15.3 Update `openapi/master.v1.yaml` and the contracts README
- [x] 15.4 Record the decisions of `design.md` D2 to D9 that were implemented differently, if any, and update this change's `design.md` first if so (AGENTS.md section 7)
- [x] 15.5 Run `openspec validate pos-master-tenant-store-registry` and fix findings
- [x] 15.6 Commit with conventional commits in the target repo, one per task group
