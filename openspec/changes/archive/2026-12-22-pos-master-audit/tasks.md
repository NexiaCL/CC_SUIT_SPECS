# Tasks: POS Master Audit (increment 1.6)

Target repo: `../CC_SUIT_MAESTRA` (agent `cc-maestra-agent`). Paths are relative to that repo.
Requirements: `specs/*/spec.md`. Rationale: `design.md`. Strict TDD: failing test, implement, refactor.
One task per sitting. English only. Liquibase for every schema change. Tenant-isolation test for the table.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_MAESTRA`, create `feature/pos-master-audit-backend` from `main` (in the Software Factory, use its `factory/<job-id>` branch)
- [x] 0.2 Verify the branch and a clean working tree
- [x] 0.3 Confirm the tenant partition, RLS helper and token claim reading from increments 1.0 to 1.2 exist (note their module paths)
- [x] 0.4 Start Docker PostgreSQL and confirm Liquibase runs on the current changelog

## 1. Database: `audit_log` (Liquibase)

- [x] 1.1 Write failing migration test: `audit_log` has the columns, types and enums of B3.12, primary key (`tenant_id`, `id`), index I17
- [x] 1.2 Add the Liquibase changelog (table, enums, indexes I17 plus actor and correlation indexes, forced RLS policy with tenant check on insert and select, rollback)
- [x] 1.3 Write failing tests: UPDATE fails, DELETE fails, TRUNCATE fails, for the application role and for the owner role (trigger)
- [x] 1.4 Add the privileges (INSERT and SELECT only for the app role) and the trigger changelog. Make 1.3 pass
- [x] 1.5 Write and pass tenant-isolation tests on the real pool configuration: A sees no row of B; insert with B's tenant id fails; no tenant setting gives zero rows

## 2. Audit port and entry validation (`audit-log`)

- [x] 2.1 Write failing unit tests for entry validation: actor types, sources, mandatory fields, unknown actor type "ROBOT" rejected
- [x] 2.2 Implement the `AuditEntry` types and validator (fully typed, no `any`)
- [x] 2.3 Write failing tests for the reason-required table (price version, price override, cost MANUAL, IMPORT, CORRECTION, barcode reassign, retire and replace, lock change) and the optional case (`catalogue.product.update`). Implement
- [x] 2.4 Write failing tests that decimals in before and after are strings and floats are rejected. Implement the state serializer
- [x] 2.5 Write failing integration test: the price change example (1,590 to 1,690, reason "supplier increase", UI) writes exactly one entry with actor, tenant, action `price.version.add`, before "1590", after "1690", correlation id
- [x] 2.6 Implement the PostgreSQL port `recordAudit(tx, entry)` using the caller's transaction and database time
- [x] 2.7 Write failing tests: rollback leaves no entry; audit insert failure prevents the commit of the change. Make them pass
- [x] 2.8 Write test that a client-supplied `occurred_at` is ignored
- [x] 2.9 Provide the in-memory fake of the port, exported for the other Phase 1 changes, with its own contract test shared with the real port
- [x] 2.10 Write failing tests for adapter and system actors (import `cost.event.IMPORT` with "B-001"; SYSTEM job entry). Implement

## 3. Action catalogue and coverage

- [x] 3.1 Write a failing conformance test: every key of the audited-operation registry has an entry in the action catalogue, and every catalogue category (catalogue, price, cost, barcode, configuration) has at least one action
- [x] 3.2 Implement the catalogue constant and the registry type, reviewed against the list in `design.md` D5
- [x] 3.3 Write the C6 tests: `audit_log` flagged not terminal-visible in the registry (create the minimal registry if it does not exist, same as `pos-master-costs` task 6.1); an audit write appends no change-feed entry. Implement
- [x] 3.4 Document in the repo how a service registers an audited operation (short guide, used by the other changes)

## 4. Query API (`audit-query`)

- [x] 4.1 Write failing handler tests: entity history in time order; filters by actor and time; by correlation id "B-001"; cross-tenant id returns the same empty result as a nonexistent id
- [x] 4.2 Implement `GET /v1/audit` with filter validation and tenant from the token only; unknown `tenantId` parameter rejected
- [x] 4.3 Write failing paging tests (450 entries, size 200, three pages, no gaps, no repeats, no cursor on the last page; size 500 handled as documented). Implement cursor on (`occurred_at`, `id`)
- [x] 4.4 Write failing permission tests (no `audit.read` gives 403, no token gives 401). Implement the guard
- [x] 4.5 Write a test that a query changes no row count. Verify there is no PUT, PATCH or DELETE audit route in the API description

## 5. Review and Update Existing Unit Tests (MANDATORY)

- [x] 5.1 Review tests of increments 1.0 to 1.5 that assume a no-op or fake audit and align them with the shared port and fake
- [x] 5.2 Map every requirement and scenario of both specs to at least one test (traceability table in the report)

## 6. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 6.1 Capture the pre-test baseline (row count of `audit_log`, changelog count)
- [x] 6.2 Run targeted audit tests, then the full suite required by the repo
- [x] 6.3 Verify post-test state. Audit rows cannot be deleted, so tests use a throwaway tenant partition that is dropped at the end; record this
- [x] 6.4 Create report `openspec/changes/pos-master-audit/reports/YYYY-MM-DD-step-6-unit-test-and-db-verification.md`
- [x] 6.5 Mark complete only after tests pass and the report exists

## 7. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 7.1 Start the service locally against the Docker database
- [x] 7.2 Trigger a price change in a throwaway tenant, then GET `/v1/audit` filtered by entity and verify the entry
- [x] 7.3 Verify paging with `limit=2` and the cursor
- [x] 7.4 Verify error cases: 401, 403, unknown `tenantId` parameter, size above limit
- [x] 7.5 Verify as tenant A that a tenant B entity id returns an empty result
- [x] 7.6 Try `PUT` and `DELETE` on an audit route and confirm 404 or 405, and a SQL UPDATE and DELETE through psql failing
- [x] 7.7 Record commands and responses in `reports/`, drop the throwaway tenant, verify state equals the baseline

## 8. E2E Testing with Playwright MCP

- [x] 8.1 N/A: this change has no UI and no audit screen (out of scope)

## 9. Update Technical Documentation (MANDATORY)

- [x] 9.1 Update the API description for `GET /v1/audit`
- [x] 9.2 Update the data model documentation with `audit_log`, privileges and trigger
- [x] 9.3 Document the audit port and fake for other changes, the reason-required table and the action catalogue
- [x] 9.4 If a rule differs from B14, raise a spec update in CC_SUIT_SPECS before coding (AGENTS.md section 7)

## Handoff

- Increments 1.2 to 1.5 replace their fakes with this port. `pos-master-costs` task 3.6 is the first consumer.
- `pos-master-terminal-feed` finishes the C6 snapshot test using the registry flag set in 3.3.
