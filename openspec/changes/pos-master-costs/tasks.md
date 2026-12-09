# Tasks: POS Master Costs (increment 1.5)

Target repo: `../CC_SUIT_MAESTRA` (agent `cc-maestra-agent`). All task paths are relative to that repo.
Requirements are in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test first,
then implementation, then refactor. One task per sitting. Code, comments and messages in English.
Each table gets a Liquibase changelog and a tenant-isolation test. No code from future modules.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_MAESTRA`, create branch `feature/pos-master-costs-backend` from `main`. If run through the Software Factory, use the `factory/<job-id>` branch it creates instead.
- [x] 0.2 Verify the current branch and a clean working tree
- [x] 0.3 Verify increment 1.2 is merged (variant, presentation, unit of measure, V1 to V5 exist) and note the module path of the domain library
- [x] 0.4 Start the Docker PostgreSQL and confirm Liquibase runs on the current changelog

## 1. Domain library: cost arithmetic (`cost-calculation`)

- [x] 1.1 Write failing table-driven tests for `receiptCostPerBase` (CR-1): 7,000 over 12 gives 583.333333; 7,200 over 12 gives 600.000000; 5,600 over 1.000 gives 5,600.000000; 54,000 over 10 gives 5,400.000000; base quantity 0 and negative price are errors
- [x] 1.2 Implement `receiptCostPerBase` with a decimal library, exact division, one half-up rounding to 6 digits
- [x] 1.3 Write a test asserting 12 times 583.333333 is 6,999.999996 and that no residual is stored (valuation note)
- [x] 1.4 Write failing tests for `computeWeightedAverage` (CR-3): (40 kg at 5,200 + 25 kg at 5,600) gives 5,353.846154; (100 at 580 + 48 at 600) gives 586.486486; (40 at 98 + 25 at 105) gives 100.692308
- [x] 1.5 Implement `computeWeightedAverage` with exact intermediates and a single rounding. Assert in a test that no intermediate rounding occurs
- [x] 1.6 Write failing tests for CR-4: on hand 0 and on hand -3.000 both give the receipt cost 5,600.000000. Implement
- [x] 1.7 Write failing tests for `costPerPresentation` (CR-9): 5,353.846154 times 0.250 gives 1,338.4615; 5,600 times 0.25 gives 1,400.0000; 5,353.846154 times 1.500 gives 8,030.7692; 586.486486 times 12 gives 7,037.8378 and times 6 gives 3,518.9189. Implement
- [x] 1.8 Write a test that the module exports no function that changes the average or last cost for an issue or a count difference (CR-5, CR-6), and a regression test that 12 sold portions leave the average at 5,353.846154
- [x] 1.9 Add a lint or unit rule that forbids binary floating point in the cost module. Refactor shared rounding helper if repeated

## 2. Database: cost and supplier tables (Liquibase)

- [x] 2.1 Write failing migration tests (against the Docker database) that `cost_record`, `cost_event`, `supplier_ref`, `variant_supplier` exist with the columns and types of B3.8 and composite keys starting with `tenant_id`
- [x] 2.2 Add Liquibase changelog for `supplier_ref` and `variant_supplier` (unique (tenant, variant, supplier, purchase presentation), partial unique index for one preferred link per variant, composite FKs, forced RLS policy, rollback)
- [x] 2.3 Add Liquibase changelog for `cost_record` (PK per B3.8, `cost_method` enum, CHECK costs >= 0, forced RLS, rollback)
- [x] 2.4 Add Liquibase changelog for `cost_event` (append-only: no UPDATE or DELETE grant to the app role plus a trigger raising on UPDATE and DELETE; `corrects_event_id` per OQ-C3; CHECK unit cost >= 0; forced RLS; rollback)
- [x] 2.5 Write and pass tests: UPDATE and DELETE of `cost_event` fail even for the table owner role used by the app; the preferred partial index rejects a second preferred link; negative cost rejected by CHECK
- [x] 2.6 Write and pass tenant-isolation tests on the real pool configuration: tenant A reads no row of tenant B in each of the four tables; a cross-tenant composite FK insert fails; a query with no tenant setting returns zero rows
- [x] 2.7 Add the `costing_scope` tenant setting column or row with default `STORE` through Liquibase, with rollback and an isolation test

## 3. Cost events: services and handlers (`cost-records`)

- [x] 3.1 Write failing service tests for a `MANUAL` event: creates the `cost_record` (5,600.000000, `WEIGHTED_AVERAGE`), writes one `cost_event`, no quantity column on the record
- [x] 3.2 Implement the cost service `recordCostEvent` for `MANUAL` using the pure functions
- [x] 3.3 Write failing tests for rejection paths: no permission, empty reason, negative cost (-1.000000), `RECEIPT` type, `FIFO` or `STANDARD` method, store id missing in `store_ref`, scope type that mismatches the tenant setting. Implement validation
- [x] 3.4 Write failing tests for `IMPORT` events from a service actor with batch reference "B-001" (actor type `ADAPTER`, `document_ref` "B-001", audit source `IMPORT`). Implement
- [x] 3.5 Write failing tests for `CORRECTION` (new row, original unchanged, record updated to 5,600.000000, event of another tenant behaves as not found). Implement
- [x] 3.6 Define the audit port interface (`recordAudit(entry)`), add an in-memory fake, write failing tests that each accepted event calls it once with before 5,200.000000 and after 5,600.000000, actor, tenant, reason, correlation id. Wire it. Reconcile with increment 1.6 (OQ-C4)
- [x] 3.7 Write a failing test that a price change writes no cost row and a cost change writes no price row (CR-8). Implement by keeping the services separate
- [x] 3.8 Add the HTTP handlers (Lambda) `POST /v1/variants/{variantId}/cost-events` and `GET /v1/variants/{variantId}/costs` with request validation, string decimals, tenant from the token claim only. Write handler tests first
- [x] 3.9 Write handler tests that a numeric JSON cost with more than 15 significant digits is rejected and strings are required
- [x] 3.10 Write the cost history read `GET /v1/variants/{variantId}/cost-events` test first, then implement with the index I13 (tenant, variant, occurred_at)

## 4. Costing scope (`costing-scope`)

- [x] 4.1 Write failing tests: default `STORE`; per-store records for S-A and S-B; one `TENANT` record when scope is `TENANT`; mismatched scope rejected
- [x] 4.2 Implement scope resolution in the cost service
- [x] 4.3 Write failing tests: scope change accepted when no cost record exists and audited (`STORE` to `TENANT`); rejected with the migration message when one exists; tenant B unaffected
- [x] 4.4 Implement `PUT /v1/settings/costing-scope` and its guard

## 5. Supplier reference (`supplier-reference`)

- [x] 5.1 Write failing tests for supplier create (code "FOODS-B"), duplicate code in one tenant rejected, same code in two tenants accepted without leaking
- [x] 5.2 Implement the supplier service and handlers (`POST/GET/PATCH /v1/suppliers`, retire by status)
- [x] 5.3 Write failing tests for the variant link: TOM-D with "Foods B", presentation T12, last purchase price 7,200 gives computed cost 600.000000 (not stored); presentation of another variant rejected; duplicate link rejected; negative price rejected
- [x] 5.4 Implement the link service and handlers
- [x] 5.5 Write failing tests for the preferred supplier: switching preferred leaves exactly one; the preferred change changes no cost row. Implement in one transaction
- [x] 5.6 Write failing test that a supplier referenced by a cost event is retired, not deleted, and still resolves. Implement
- [x] 5.7 Write a test that the API description contains no purchase order, goods receipt or payment route

## 6. C6: cost and supplier data stay off terminals

- [x] 6.1 Write a failing test on the terminal-visibility registry: `cost_record`, `cost_event`, `supplier_ref`, `variant_supplier` are flagged not visible. Implement the flags (if the registry from 1.2 does not exist, create the minimal registry and note it in the change report)
- [x] 6.2 Write a failing test that an accepted cost event appends no entry for those entity types to the change feed writer (or its fake). Implement
- [x] 6.3 Note in the "Handoff" section below that the snapshot-level C6 test belongs to increment 1.7

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [x] 7.1 Review the tests of increments 1.0 to 1.2 for assumptions that break with the new tables, the new setting or the registry. Update them
- [x] 7.2 Confirm every requirement and scenario of the four specs maps to at least one test (traceability table in the report)

## 8. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 8.1 Capture the pre-test database baseline (row counts of the four new tables and the setting, Liquibase changelog count)
- [x] 8.2 Run targeted tests for the cost module, then the full suite required by the repo
- [x] 8.3 Verify post-test state matches the baseline and restore if needed
- [x] 8.4 Create the report `openspec/changes/pos-master-costs/reports/YYYY-MM-DD-step-8-unit-test-and-db-verification.md` in this workspace (path pattern of `docs/openspec-tasks-mandatory-steps.md`)
- [x] 8.5 Mark complete only after tests pass and the report exists

## 9. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 9.1 Start the service locally (serverless offline or the repo's script) against the Docker database
- [x] 9.2 GET cost and cost history for a seeded variant. Verify status and body
- [x] 9.3 POST a `MANUAL` event, verify the record and the audit call, then clean up the test rows (events are append-only: use a throwaway tenant and drop its partition afterwards)
- [x] 9.4 PUT the costing scope on the throwaway tenant, verify, restore
- [x] 9.5 POST supplier and link, set preferred, retire, then clean up
- [x] 9.6 Error cases: negative cost (400), missing reason (400), no permission (403), unknown variant (404), cross-tenant variant (404)
- [x] 9.7 Record every curl command and response in `reports/` and verify database state equals the baseline

## 10. E2E Testing with Playwright MCP

- [x] 10.1 N/A: this change adds no UI. Cost screens are not in scope (OQ-C8)

## 11. Update Technical Documentation (MANDATORY)

- [x] 11.1 Update the API description in `../CC_SUIT_MAESTRA` (OpenAPI file) for the new routes
- [x] 11.2 Update the data model documentation of the repo with the four tables, the setting and the `corrects_event_id` column
- [x] 11.3 Add the cost rules CR-1 to CR-11 with the worked examples to the repo documentation
- [x] 11.4 If `corrects_event_id` or any rule changed Document 4, raise it as a spec update in CC_SUIT_SPECS before coding (AGENTS.md section 7)
  Document 4 updated (job 027, E0, `pos-phase1-closeout`): `docs/pos-platform/03-phase1-product-master-data-model.md` B3.8 (`corrects_event_id`, `tenant_cost_setting` and its guard, `retired_at` rules, tenant-removal exception), CR-7, CR-11 and the change log (section 21.4). The condition of this task was true: the update is done, no rule changed.

## Handoff to other increments

- Increment 1.6: provide the audit port implementation; replace the fake used in 3.6.
- Increment 1.7: the snapshot-level C6 test (no cost, supplier or audit row in a terminal snapshot) uses the registry of 6.1.
- Increment 1.8 (not in the MVP): the import path reuses the validation of 3.4.
- Future inventory module: calls `computeWeightedAverage` with the on-hand quantity it owns.
