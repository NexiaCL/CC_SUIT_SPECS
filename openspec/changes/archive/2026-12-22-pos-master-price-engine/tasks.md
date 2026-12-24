# Tasks — Product master: price lists and price engine (increment 1.4)

Target repo: `../CC_SUIT_MAESTRA` (branch `main`), domain agent `cc-maestra-agent`. Depends on: `pos-master-barcodes` (increment 1.3), product master increments 1.1 and 1.2, `pos-platform-dev-environment`.
Requirements: `specs/*/spec.md`. Decisions and assumptions: `design.md`.
Rules: one small step at a time. Tests first (write the failing test, see it fail, implement, refactor). English only. Type safety (no `any`). Money, quantities and rates are exact decimals, never binary floating point. Before editing this file or writing code the agent re-reads `openspec/config.yaml` and `docs/openspec-tasks-mandatory-steps.md`. A new request after `apply` and before `archive` first updates the artifacts of this change (AGENTS.md section 7).
Out of scope, do not build: promotion campaigns, customer table, cost, channel scope, stacking of overrides, manual discounts, change feed, audit log store, UI.
Paths: code tasks run in `../CC_SUIT_MAESTRA`. Reports are saved in this change folder, `openspec/changes/pos-master-price-engine/reports/`.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_MAESTRA` create branch `feature/pos-master-price-engine` from `main`. When the change is built through the Software Factory, use the `factory/<job-id>` branch already created instead of a second branch
- [x] 0.2 Verify the branch and a clean working tree
- [x] 0.3 Verify prerequisites on `main`: increment 1.3 merged (the `PriceQuotePort` interface exists), `store_ref`, `presentation` (with `can_sell`, `min_increment`), `product_tax_assignment`, platform `country_profile`, `tax_category`, `tax_rate`, the per-tenant `row_version` counter, the decimal helper, the RLS test harness, the error envelope. If one is missing, STOP and update `design.md` and these tasks before coding (AGENTS.md section 7)
- [x] 0.4 Re-read `openspec/config.yaml` and `docs/openspec-tasks-mandatory-steps.md` and confirm this file still contains every mandatory step

## 1. Domain: types, snapshot and ports

- [x] 1.1 Write failing tests for the types: `PricingSnapshot`, `PriceInput`, `PriceQuote`, `PriceResult` (discriminated union), `CountryProfile`, `PriceList`, `Assignment`, `PriceEntryVersion`, `OverrideVersion`, `TaxAssignment`, `TaxRate`, scope and mode enums
- [x] 1.2 Implement the types in `packages/domain/src/pricing/types.ts`, reusing the decimal helper (rounding modes `HALF_UP`, `HALF_EVEN`, `UP`, `DOWN` with their own tests first if the helper lacks them)
- [x] 1.3 Write failing tests for a fixture builder that creates fixture B92 and fixture TPL of `specs/price-resolution/spec.md` as frozen snapshots, and implement it as test support
- [x] 1.4 Add the lint rule `no-restricted-imports` and the clock and float static tests for `packages/domain/src/pricing/` (tests first: a forbidden import and a `parseFloat` are reported)

## 2. Domain: steps 1 and 2 (profile and candidate lists)

- [x] 2.1 Write failing tests for step 1 (profile version in force, switch at the start instant, `NO_PROFILE`) and implement it
- [x] 2.2 Write failing tests for step 2 scope matching and validity (assignment and list in force, store country, segment only when selected) and implement it
- [x] 2.3 Write failing tests for step 2 ordering (terminal, segment, store, tenant, then priority, latest `valid_from`, `id`; repeated lists removed) and implement it
- [x] 2.4 Write failing tests for the tenant lock (only locked tenant assignments, several locked lists ordered) and implement it
- [x] 2.5 Refactor. Keep the specificity order as one constant (OQ-D4-17 changes one line)

## 3. Domain: step 3 (base price)

- [x] 3.1 Write failing tests for the version in force (greatest `valid_from` not after `t`, greatest `version_no`, `valid_to` exclusive, withdrawn version gives no price without fallback, correction with same `valid_from`) and implement `selectVersionInForce`
- [x] 3.2 Write failing tests for tiers (greatest `min_quantity` not above `q`, 5 and 6 units boundary with 8,450 and 9,540) and implement them
- [x] 3.3 Write failing tests for list fall-through (no entry, only a higher tier) and `NO_PRICE` with candidate ids, then implement the loop
- [x] 3.4 Write failing tests for future-dated versions (1,790 before 2026-12-15T00:00:00Z and 1,850 from it) and confirm they pass with 3.1, fix if not

## 4. Domain: step 4 (override)

- [x] 4.1 Write failing tests for eligibility (period boundaries, list restriction, `min_quantity`, withdrawn version, scope match) and implement it
- [x] 4.2 Write failing tests for the choice (scope specificity, priority, latest `valid_from`, `id`, no stacking with the 1,500 versus 1,350 and 1,611 case) and implement it
- [x] 4.3 Write failing tests for the three types (1,611, 1,590, floor 0, fixed 1,500) and implement them

## 5. Domain: steps 5 to 7 (amounts, tax, rounding)

- [x] 5.1 Write failing tests for step 5 exactness (1,570.5000 kept unrounded) and implement the unit price and line amount
- [x] 5.2 Write failing tests for step 6 inclusive and exclusive splits, exempt category, store override category, rate in force (fictional rates 0.19 and 0.20), `NO_TAX_CATEGORY`, `NO_TAX_RATE`, `TAX_STACKING_UNSUPPORTED` and implement them
- [x] 5.3 Write failing tests for step 7 at `LINE` (inclusive gross first, exclusive net and tax, the 9,423 versus 9,426 case, the four rounding methods, net plus tax equals gross) and implement the rounding and the split strategy option of D9
- [x] 5.4 Write the seeded property test (1,000 inputs, both modes, rates 0, 0.16, 0.19, digits 0 and 2) and make it pass
- [x] 5.5 Refactor. Detect repeated rounding code and extract one `roundTo(profile, value)` helper

## 6. Domain: totals, cash rounding, quote record, adapter

- [x] 6.1 Write failing tests for `totalise` at `LINE` and `DOCUMENT` (inclusive 3,142 and 3,141, exclusive 4,154 and 4,153, two tax groups) and implement it
- [x] 6.2 Write failing tests for `applyCashRounding` (step 10: 3,142 to 3,140 and 3,145 to 3,150, no step unchanged) and implement it
- [x] 6.3 Write failing tests for the quote record (identifiers listed in step 10, case 2 content) and implement it
- [x] 6.4 Write failing tests for `INVALID_QUANTITY` and implement it
- [x] 6.5 Write failing tests for the `PriceQuotePort` adapter (7,488 for 1.250 and 2,989 for 0.499 of `CHE-D-KG`, no price) and implement it
- [x] 6.6 Write failing tests for purity (shuffled snapshot arrays, frozen inputs, replaced globals) and make them pass

## 7. Domain: worked examples and conformance vectors

- [x] 7.1 Write the table-driven test for B9.2 (five cases, six step assertions each) before any other check and confirm every row passes. If a row fails, fix the code, not the table
- [x] 7.2 Write the Mexico B9.3 test with profile `MX` and confirm 38.61, 231.66, 199.71, 31.95
- [x] 7.3 Add the static test that no country constant appears in `packages/domain/src/pricing/`
- [x] 7.4 Write a failing coverage test for `conformance/price.vectors.json`, then write the vectors by hand from the specs (not generated by the implementation)
- [x] 7.5 Add the runner for the three builds: source under Node, compiled bundle, browser-target bundle in a `node:vm` context without Node globals. Add the build scripts for the two bundles with tests first
- [x] 7.6 Document the vector format and the breaking-change rule in the library README. Note that the real branch-server and terminal pipelines are Phase 2

## 8. Database: Liquibase, constraints, isolation

- [x] 8.1 Write a failing migration test (disposable PostgreSQL in Docker, migration role): after the changelogs the five tables exist with the columns, types and constraints of B3.7 plus `published_at` and `default_slot`
- [x] 8.2 Add changelog `customer_segment` (unique code per tenant)
- [x] 8.3 Add changelog `price_list` (unique code per tenant, unique (`tenant_id`, `country_code`, `default_slot`), check currency length, `tax_mode` enum)
- [x] 8.4 Add changelog `price_list_assignment` (unique rule of B3.7, index I11, FK to `price_list`)
- [x] 8.5 Add changelog `price_entry` (unique constraints of B3.7 and I10, index I9, composite FKs to `price_list` and `presentation`, checks `unit_price >= 0` and `min_quantity > 0`)
- [x] 8.6 Add changelog `price_override` (index I12, checks `valid_to > valid_from`, `value >= 0`, `valid_to` not null, composite FKs)
- [x] 8.7 Write failing append-only tests (update and delete refused as the application role and as the owner) and add the grants and the `BEFORE UPDATE OR DELETE` triggers on `price_entry` and `price_override`
- [x] 8.8 Write failing isolation tests as the application role (no cross-tenant rows from the five tables, no rows without a session tenant, insert with another tenant id refused, composite FKs refuse cross-tenant references, table owner is not the application role) and add `ENABLE` and `FORCE ROW LEVEL SECURITY` with policies until they pass
- [x] 8.9 Run the changelogs twice and the rollback to a clean database to prove both directions

## 9. Service layer

- [x] 9.1 Write failing service tests for segments (create, duplicate code, retire in use) and implement them
- [x] 9.2 Write failing service tests for price lists (profile defaults, V6 `CURRENCY_MISMATCH`, unknown profile, unique code, one default per country, attribute freeze, retire in use) with a country profile reader port and implement them
- [x] 9.3 Write failing service tests for assignments (store in replica, segment active, terminal format only, country mismatch, duplicate, lock only at tenant, `TENANT_LOCK_ACTIVE` with one audit call, retired list) and implement them
- [x] 9.4 Write failing service tests for adding price versions (first version, tier as separate key, new version, correction with same `valid_from`, withdrawal, V12, precision, validity order, retired list, one audit call) and implement `addPriceVersion` with the per-tenant `row_version` counter
- [x] 9.5 Write failing service tests for in-force reads (as-of listing, history of an `entry_key`) and implement them
- [x] 9.6 Write failing service tests for override versions (V9, end required, reason required, value ranges, scope existence, version increment, withdrawal, one audit call) and implement them
- [x] 9.7 Write failing service tests for publish (V7 missing list, future-dated price does not count, variable presentation minimum increment, non-default list, success stamps `published_at`) using the domain version-in-force function and implement it
- [x] 9.8 Write failing tests for the PostgreSQL snapshot reader used by the diagnostic quote (same quotes as the in-memory snapshot for fixture B92) and implement it
- [x] 9.9 Refactor. Detect repeated repository and validation code across the five aggregates and extract shared helpers

## 10. API handlers and contract

- [x] 10.1 Write failing handler tests (validation, scopes `price.read`, `price.write`, `price.publish`, 401, 403, 404 for another tenant, 405 on PUT, PATCH and DELETE of entries and overrides) and implement: `POST/GET /v1/customer-segments`, `POST /v1/customer-segments/{id}/retire`
- [x] 10.2 Same for price lists: `POST/GET /v1/price-lists`, `GET/PATCH /v1/price-lists/{id}`, `POST /v1/price-lists/{id}/retire`, `POST /v1/price-lists/{id}/publish`
- [x] 10.3 Same for assignments: `POST/GET /v1/price-list-assignments`, `POST /v1/price-list-assignments/{id}/retire`
- [x] 10.4 Same for entries: `POST /v1/price-lists/{id}/entries`, `GET /v1/price-lists/{id}/entries?presentation_id&as_of`, `GET /v1/price-entries/{entry_key}/versions`
- [x] 10.5 Same for overrides: `POST/GET /v1/price-overrides`, `GET /v1/price-overrides/{override_key}/versions`
- [x] 10.6 Write failing handler tests and implement the diagnostic `POST /v1/price-quotes/test` (no writes, amounts as strings)
- [x] 10.7 Add the OpenAPI fragment for all endpoints and a contract test that every handler response validates against it
- [x] 10.8 Write a test that no handler accepts a promotion campaign field (`campaign`, `coupon`, `rule`), as a guard on the "must not do" list

## 11. Review and Update Existing Unit Tests (MANDATORY)

- [x] 11.1 Review the tests of increments 1.0 to 1.3 that touch `presentation`, `store_ref`, `country_profile`, the `PriceQuotePort` stubs, migration order, the lint rules and the RLS harness. Update those the new tables, the port adapter and the lint rule affect
- [x] 11.2 Replace the price stub of the barcode resolution tests with the real adapter in at least one integration test (weight label 7,488, price label 2,989) and keep the stub for the unit tests
- [x] 11.3 Record the reviewed and changed test files in the report of section 12

## 12. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 12.1 Capture the pre-test database baseline: row counts of `customer_segment`, `price_list`, `price_list_assignment`, `price_entry`, `price_override`, `presentation`, and the Liquibase `DATABASECHANGELOG` count
- [x] 12.2 Run the targeted tests: `packages/domain` pricing tests, the B9.2 table, the vector runner on the three builds, service, repository and handler tests of this change. Record commands and passed, failed and skipped counts
- [x] 12.3 Run the full unit and integration suite required by the repository configuration. Record totals and runtime
- [x] 12.4 Re-check the indicators of 12.1 and restore any residue left by tests
- [x] 12.5 Create `openspec/changes/pos-master-price-engine/reports/YYYY-MM-DD-step-12-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [x] 12.6 Mark this section complete only after the tests pass and the report exists

## 13. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 13.1 Start the master API against the local Docker PostgreSQL with fixture B92 loaded for tenant `T-CL-001` and a second tenant. Capture row counts and take a database dump before
- [x] 13.2 GET: lists, assignments by scope, entries as of two instants, entry history, override versions. Verify status codes and bodies
- [x] 13.3 POST: create segment, list (profile defaults), list with a wrong currency (422), second default (409), assignments (store, segment, tenant lock then store 409), price versions (first, tier, new version, correction, withdrawal), override O1 and O2, override without end (422), publish with a missing price (422) and then complete (200)
- [x] 13.4 PATCH: change list name and the frozen attribute (409). Revert the name afterwards
- [x] 13.5 Append-only: PUT, PATCH, DELETE on an entry and an override (405). Retire a list in use (409) and an unused one
- [x] 13.6 Diagnostic quote for B92 cases 1 to 5 and the Mexico-profile case if the profile is loaded. Compare each response to the table of `specs/price-resolution/spec.md`
- [x] 13.7 Error cases: no token (401), wrong scope (403), other tenant (404), malformed JSON (400), future-dated price not used early
- [x] 13.8 Restore the database to the state captured in 13.1. Append-only rows cannot be deleted by design, so restore from the dump taken in 13.1 and verify the counts
- [x] 13.9 Save all curl commands and responses in `openspec/changes/pos-master-price-engine/reports/YYYY-MM-DD-step-13-curl-verification.md`

## 14. E2E Testing with Playwright MCP (MANDATORY if applicable)

- [x] 14.1 N/A for this change: no user interface is built in increment 1.4 (the catalogue and price UI is a later task). Record the reason in the report of section 13

## 15. Update Technical Documentation (MANDATORY)

- [x] 15.1 In `../CC_SUIT_MAESTRA` update the README or `docs/` with: the pricing module, `resolvePrice`, `totalise`, `applyCashRounding` usage, the snapshot shape, the quote fields, the vector format, permission names and the append-only rule
- [x] 15.2 Publish the OpenAPI fragment of 10.7 in the repository documentation
- [x] 15.3 Add a traceability table to the report of section 12 mapping each acceptance test of increment 1.4 in `docs/pos-platform/04-roadmap.md` section 5.1 to the test file and test name that proves it
- [x] 15.4 Record the open questions still open (OQ-D4-6, OQ-D4-15, OQ-D4-17, OQ-D4-21, OQ-D4-22, OQ-D4-23, OQ-P1 to OQ-P9) in the repository documentation
- [x] 15.5 Run `openspec validate pos-master-price-engine` in `CC_SUIT_SPECS` and fix findings
