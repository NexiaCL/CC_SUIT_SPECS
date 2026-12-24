# Tasks — Product master: barcodes and resolution (increment 1.3)

Target repo: `../CC_SUIT_MAESTRA` (branch `main`), domain agent `cc-maestra-agent`. Depends on: `pos-platform-dev-environment`, product master increments 1.1 and 1.2.
Requirements: `specs/*/spec.md`. Decisions and assumptions: `design.md`.
Rules: one small step at a time. Tests first (write the failing test, see it fail, implement, refactor). English only. Type safety (no `any`). Decimals are exact, never binary floating point. Before writing any `tasks.md` or code the agent re-reads `openspec/config.yaml` and `docs/openspec-tasks-mandatory-steps.md`. A new request after `apply` and before `archive` first updates the artifacts of this change (AGENTS.md section 7).
Paths: code tasks run in `../CC_SUIT_MAESTRA`. Reports are saved in this change folder, `openspec/changes/pos-master-barcodes/reports/`.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_MAESTRA` create branch `feature/pos-master-barcodes` from `main`. When the change is built through the Software Factory, use the `factory/<job-id>` branch that the factory already created instead of a second branch
- [x] 0.2 Verify the branch and a clean working tree
- [x] 0.3 Verify prerequisites on `main`: Liquibase runner, application and migration database roles, RLS test harness, `store_ref`, `unit_of_measure` (with `dimension` and `quantity_scale`), `product`, `variant`, `presentation`, the per-tenant `row_version` counter, the domain library package, the error envelope. If one is missing, STOP and update `design.md` and these tasks before coding (AGENTS.md section 7)
- [x] 0.4 Re-read `openspec/config.yaml` and `docs/openspec-tasks-mandatory-steps.md` and confirm this file still contains every mandatory step

## 1. GS1 verification gate (OQ-D4-16) — BLOCKS sections 3, 4, 5 and 7 to 11 (no check digit, normalisation or prefix-rule code, and no seed of prefix rules, before this closes)

- [x] 1.1 Obtain the current GS1 General Specifications (official GS1 publication). Record title, release number, URL and access date in `reports/YYYY-MM-DD-gs1-verification.md`
- [x] 1.2 For each rule below, find the section of the specification and mark it CONFIRMED, CORRECTED (with the corrected rule) or NOT FOUND in that report:
  - check digit algorithm for GTIN-8, GTIN-12, GTIN-13 and GTIN-14 (weights 3 and 1 from the right)
  - normalisation of GTIN-8, GTIN-12, GTIN-13 to GTIN-14 by left padding with zeros
  - UPC-E to UPC-A zero-suppression expansion for every last-digit case (0, 1, 2, 3, 4, 5 to 9), number systems 0 and 1 only, check digit taken from the expanded UPC-A
  - restricted-circulation prefixes (`02`, `20` to `29`), publication prefixes (`977`, `978`, `979`), coupon prefixes (`981` to `984`, `99`)
  - application identifier 01 (14 digits) in GS1-128 and GS1 DataBar
  - packaging indicator meaning in a GTIN-14 and how ITF-14 relates to the inner item
  - how a prefix rule is evaluated for UPC-A and GTIN-14 (assumption A5 of `design.md`)
- [x] 1.3 In the same report, list one independent test vector per rule (taken from the specification text or examples, not produced by our code). For UPC-E list one vector for each last-digit case
- [x] 1.4 Add the GS1 General Specifications to `docs/pos-platform/sources.md` as a new row in the table of that file (columns: Id, Vendor, Page title, Full URL, Access date, Source type, Page language). Proposed id `S-GS1-01`, vendor GS1, source type "Official specification". This is the only edit outside `openspec/changes/` that this change permits. It is made by the agent that executes this task, in `CC_SUIT_SPECS`, and never by the spec-writing agent. Updating the `[U]` tags in `03-phase1-product-master-data-model.md` is a separate request to the document owner and is not part of this task
- [x] 1.5 If any rule is CORRECTED or NOT FOUND: update `specs/gtin-validation/spec.md`, `specs/barcode-resolution/spec.md` and `design.md` first, then continue. Record the decision and date in the report
- [x] 1.6 Close the gate: the report states PASS or the list of rules that stay UNCONFIRMED. Sections 3, 4, 5 and 7 to 11 start only after PASS (sections 2 and 6 and tasks 9.1 to 9.3 and 9.5 do not use GS1 rules and may run before), or after the user accepts the remaining UNCONFIRMED rules in writing

## 2. Domain library foundation (types and ports)

- [x] 2.1 Write a failing type-level and unit test for the enums and types: `Symbology`, `CodeNamespace`, `CheckDigitPolicy`, `ResolutionStatus`, `BarcodeRow`, `ScalePattern`, `PrefixRule`, `ResolutionInput`, `ResolutionResult` (discriminated union), `UnknownCodeEvent`
- [x] 2.2 Implement the types in `packages/domain/src/barcode/types.ts`. Reuse the decimal helper of increment 1.2. If it does not exist, add a minimal exact-decimal helper (parse from string, add, multiply, divide with scale, round half up) with its own tests first
- [x] 2.3 Write failing tests for the read-only replica port (`findActiveBarcode`, `findRetiredBarcode`, `listScalePatterns`, `getPresentationContext`, `getPrefixRules`, `getUnitFactors`) using an in-memory implementation built from fixture R of `specs/barcode-resolution/spec.md`
- [x] 2.4 Implement the port interface and the in-memory adapter (test support only) with immutable inputs (`Object.freeze` in tests)
- [x] 2.5 Add the lint rule `no-restricted-imports` for `fs`, `net`, `http`, `https`, `dns`, `child_process`, `process`, `Date.now`-like clock access and global `fetch` inside `packages/domain/src/barcode/`, with a test that a forbidden import is reported

## 3. Domain: GTIN check digit (after gate 1)

- [x] 3.1 Write failing table-driven tests for `computeCheckDigit` and `isValidGtin` with the vectors of `specs/gtin-validation/spec.md` (valid, invalid, 12-digit prefixes, wrong length, letters) plus the independent vectors of report 1.3
- [x] 3.2 Implement them. Typed failures, no throw
- [x] 3.3 Refactor and run the library tests

## 4. Domain: normalisation, UPC-E, GS1 AI 01 (after gate 1)

- [x] 4.1 Write failing tests for `normalizeGtin` (padding table, symbology and length mismatch)
- [x] 4.2 Implement `normalizeGtin`
- [x] 4.3 Write failing tests for `expandUpcE` (6-digit and 8-digit forms, `123450` to `012000003455`, bad check digit flag, number systems 2 to 9 rejected, one vector per last-digit case from report 1.3)
- [x] 4.4 Implement `expandUpcE`
- [x] 4.5 Write failing tests for `readGs1` (AI 01 only, extra data kept raw, not-GS1 failure)
- [x] 4.6 Implement `readGs1`
- [x] 4.7 Refactor. Detect repeated digit-handling code and extract one helper (AGENTS.md pattern detection)

## 5. Domain: prefix classification (after gate 1)

- [x] 5.1 Write failing tests for `classifyPrefix(code, rules)` (default rows of B8.3 as fixture, longest-prefix rule, 13-digit form, UPC-A prefix 2, indicator digit, no match gives `STANDARD_GTIN`)
- [x] 5.2 Implement `classifyPrefix`

## 6. Domain: scale patterns

- [x] 6.1 Write failing tests for pattern validation `validateScalePattern` (length per symbology, ranges inside `total_length - 1`, no overlap, units per kind, decimals 0 to 6, unsupported `INCLUDED` and `QUANTITY`)
- [x] 6.2 Implement `validateScalePattern`
- [x] 6.3 Write failing tests for `readScaleCode` weight cases (grams, kilograms with 3 decimals, base quantity 0.5, finer than base scale with `QUANTITY_ROUNDED`, prefix and length mismatch)
- [x] 6.4 Implement the weight reading with unit factor conversion
- [x] 6.5 Write failing tests for the price reading (0.499 kg case, engine amount 2,989, difference 1, tolerance 5 and 0, no price, zero price)
- [x] 6.6 Implement the price reading with the `PriceQuotePort`
- [x] 6.7 Refactor

## 7. Domain: resolution algorithm B8.4 (one step per pair of tasks)

- [x] 7.1 Write failing tests for step 1 (`EMPTY`, scanner prefix and suffix) and implement it
- [x] 7.2 Write failing tests for steps 2 to 4 (GTIN, GS1, UPC-E, internal classification; GS1-128 and UPC-E examples) and implement them
- [x] 7.3 Write failing tests for step 5 with a lookup spy (`STRICT` makes no lookup, `WARN` flag, `OFF`) and implement it
- [x] 7.4 Write failing tests for steps 6 and 7 (normalise, store scope then tenant scope, `INTERNAL` fallback, UPC-A and EAN-13 forms) and implement them
- [x] 7.5 Write failing tests for step 8 (weight label, price label, exact-before-pattern with `2000123099996`, store pattern overrides tenant pattern, priority, store scale item beats tenant item, `UNKNOWN_SCALE_ITEM` with one event) and implement it
- [x] 7.6 Write failing tests for step 9 (`RETIRED_CODE`, most recent retirement, active wins) and implement it
- [x] 7.7 Write failing tests for step 10 (`UNKNOWN_CODE` with one event, `NOT_A_PRODUCT`, unknown internal text) and implement it
- [x] 7.8 Write failing tests for step 11 and `intent` (`NOT_SOLD_HERE`, `NO_PRICE`, retired presentation for sale and return, variable presentation without quantity) and implement it
- [x] 7.9 Write failing tests for purity: deep-equal results on repeated calls, frozen inputs unchanged, no network or file system access (replaced globals fail the test), then make them pass
- [x] 7.10 Refactor the function into one small function per step with the signature `(state) => state | result`, keep one public export
- [x] 7.11 Run the library suite and the lint rule of 2.5

## 8. Conformance vectors

- [x] 8.1 Write a failing coverage test that requires `conformance/barcode.vectors.json` to contain a vector for every status and the UPC-E, weight, price and exact-before-pattern cases
- [x] 8.2 Write the vectors by hand from the scenarios of the specs (never generated by the implementation). Add the vector runner
- [x] 8.3 Document the vector format and the versioning rule (a changed expected value is a breaking change) in the library README

## 9. Database: Liquibase and isolation (RLS)

- [x] 9.1 Write a failing migration test (disposable PostgreSQL in Docker, migration role): after the changelog the tables `barcode`, `barcode_scale_pattern`, `tenant_barcode_setting` and `barcode_prefix_rule` exist with the columns, types and constraints of B3.6 and design D8. Decimals are `DECIMAL`, ids are `UUID`
- [x] 9.2 Add changelog `barcode_prefix_rule` (platform schema, no `tenant_id`, read-only for the application role) and `tenant_barcode_setting`, each changeset with an id, an author and a rollback block
- [x] 9.3 Add changelog `barcode` with composite primary key (`tenant_id`, `id`), composite FK to `presentation` and `store_ref`, unique constraint BC-1 (`tenant_id`, `code_namespace`, `normalized_code`, `scope_key`, `active_slot`), indexes I1 and I2, check constraints (`active_slot` 1 or null, `symbology` to `code_namespace` consistency)
- [x] 9.4 (after gate 1) Add the seed changeset for `barcode_prefix_rule` with the verified rows, idempotent (run twice gives the same rows). Failing test first
- [x] 9.5 Add changelog `barcode_scale_pattern` (unique name per tenant, FK to `store_ref` and `unit_of_measure`)
- [x] 9.6 Write failing isolation tests as the application role: with the session tenant B no row of tenant A is returned from the three tenant tables, with no tenant set zero rows, insert with another tenant id is refused, table owner is not the application role, `barcode_prefix_rule` cannot be written. Then add `ENABLE` and `FORCE ROW LEVEL SECURITY`, policies and grants (no DELETE on `barcode`) until they pass
- [x] 9.7 Write a failing test that a direct insert of a `barcode` pointing at a presentation of another tenant is refused by the composite FK, then confirm it passes
- [x] 9.8 Write a failing concurrency test (two parallel inserts of one active code) and confirm the unique constraint gives exactly one row
- [x] 9.9 Run the changelog twice and run the rollback to a clean database to prove both directions

## 10. Service layer: registry, patterns, settings

- [x] 10.1 Write failing service tests for registration (symbologies, normalisation, formats, BC-2 idempotent, BC-3 conflict, same code in two tenants, restricted and coupon prefixes, check-digit policy per tenant, GS1 raw trimmed to AI 01) and implement `registerBarcode` with the repository port
- [x] 10.2 Write failing tests for primary rules (first becomes primary, promote and demote in one transaction, promote on retire) and implement them
- [x] 10.3 Write failing tests for retire (reason required, row kept, `active_slot` cleared, no delete) and implement `retireBarcode`
- [x] 10.4 Write failing tests for cooling-off and reassignment (180-day example: 409 until 2027-05-30, permission `barcode.reassign`, reason, audit port called once, default 0 days, same-presentation reuse) with an injected clock and implement them
- [x] 10.5 Write failing tests for tenant settings (defaults, validation) and implement them
- [x] 10.6 Write failing tests for scale pattern create, update, list, retire (all error codes of the spec, store existence, unique name) and implement them
- [x] 10.7 Write failing tests for the overlap warning (`2000123099996` and `20`, none for `21`) and implement it
- [x] 10.8 Write failing tests for the PostgreSQL replica adapter used by the diagnostic endpoint (same results as the in-memory adapter for fixture R) and implement it
- [x] 10.9 Refactor. Detect repeated repository code across the three repositories and extract shared helpers

## 11. API handlers and contract

- [x] 11.1 Write failing handler tests (validation, auth scopes `barcode.read`, `barcode.write`, `barcode.reassign`, 401, 403, 404 for other tenant, 405 on DELETE) for: `POST /v1/barcodes`, `GET /v1/barcodes/{id}`, `GET /v1/presentations/{id}/barcodes`, `POST /v1/barcodes/{id}/retire`
- [x] 11.2 Implement the barcode handlers using the error envelope and tenant context of the repository
- [x] 11.3 Write failing handler tests and implement: `POST/GET/PUT /v1/barcode-scale-patterns`, `POST /v1/barcode-scale-patterns/{id}/retire`, `GET /v1/barcode-scale-patterns/{id}/overlaps`
- [x] 11.4 Write failing handler tests and implement: `GET/PUT /v1/barcode-settings`
- [x] 11.5 Write failing handler tests and implement the diagnostic `POST /v1/barcode-resolution/test` (no writes, no events published, decimals as strings)
- [x] 11.6 Add the OpenAPI fragment for all endpoints and a contract test that every handler response validates against it
- [x] 11.7 Add an audit port call for register, retire and reassign (no-op adapter until increment 1.6) with a test that each call produces one audit request with actor, tenant, before and after

## 12. Review and Update Existing Unit Tests (MANDATORY)

- [x] 12.1 Review the unit and integration tests of increments 1.0 to 1.2 that touch `presentation`, `store_ref`, the domain library exports, the migration order and the RLS harness. Update those the new tables or the lint rule affect
- [x] 12.2 Check that no test depends on the order of the changelogs of this change and that the lint rule of 2.5 does not flag the existing library code
- [x] 12.3 Record the list of reviewed and changed test files in the report of section 13

## 13. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 13.1 Capture the pre-test database baseline: row counts of `barcode`, `barcode_scale_pattern`, `tenant_barcode_setting`, `barcode_prefix_rule`, `presentation`, and the Liquibase `DATABASECHANGELOG` count
- [x] 13.2 Run the targeted tests: `packages/domain` barcode tests, conformance runner, service, repository and handler tests of this change. Record the commands and the passed, failed and skipped counts
- [x] 13.3 Run the full unit and integration suite required by the repository configuration. Record totals and runtime
- [x] 13.4 Re-check the database indicators of 13.1 and restore any residue left by tests
- [x] 13.5 Create `openspec/changes/pos-master-barcodes/reports/YYYY-MM-DD-step-13-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [x] 13.6 Mark this section complete only after the tests pass and the report exists

## 14. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 14.1 Start the master API against the local Docker PostgreSQL with the seeded fixture tenant `T-CL-001` and a second tenant. Capture row counts and take a database dump before (barcodes cannot be deleted through the application, so restoration is by dump)
- [x] 14.2 GET: list barcodes of `BUT-S-250`, fetch one by id, read settings, list patterns, read overlaps. Verify status codes and bodies
- [x] 14.3 POST: register `9000000000018` (201), again (200, same id), for another presentation (409), `9000000000019` under `STRICT` (422), `2070000000001` (422 `RESTRICTED_PREFIX`), `9900000000004` (422 `NOT_A_PRODUCT`), a GS1-128 string. Create `TEN-20-W` and `TEN-21-P`
- [x] 14.4 PUT: change settings to `WARN` and cooling-off 180, update a pattern priority. Revert both afterwards
- [x] 14.5 Retire a barcode and a pattern, test the cooling-off 409, the 403 without `barcode.reassign`, and DELETE returning 405
- [x] 14.6 Diagnostic endpoint: `2000123012506`, `2100123029907`, `2000123099996`, `2000999912344`, `9000000000056`
- [x] 14.7 Error cases: no token (401), wrong scope (403), other tenant (404), malformed JSON (400)
- [x] 14.8 Restore the database from the dump taken in 14.1 and verify the counts
- [x] 14.9 Save all curl commands and responses in `openspec/changes/pos-master-barcodes/reports/YYYY-MM-DD-step-14-curl-verification.md`

## 15. E2E Testing with Playwright MCP (MANDATORY if applicable)

- [x] 15.1 N/A for this change: no user interface is built in increment 1.3 (the catalogue UI is a later task). Record the reason in the report of section 14

## 16. Update Technical Documentation (MANDATORY)

- [x] 16.1 In `../CC_SUIT_MAESTRA` update the README or `docs/` with: the barcode module, the resolution function usage, the replica and price ports, the vector format, the settings and permission names
- [x] 16.2 Publish the OpenAPI fragment of 11.6 in the repository documentation
- [x] 16.3 Add a traceability table to the report of section 13 mapping each acceptance test of increment 1.3 in `docs/pos-platform/04-roadmap.md` section 5.1 to the test file and test name that proves it
- [x] 16.4 Record the open questions still open (OQ-D4-19, OQ-D4-20, OQ-D4-23, OQ-B1 to OQ-B7) in the repository documentation
- [x] 16.5 Run `openspec validate pos-master-barcodes` in `CC_SUIT_SPECS` and fix findings
