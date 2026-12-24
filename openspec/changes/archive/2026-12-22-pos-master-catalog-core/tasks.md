# Tasks: pos-master-catalog-core

Target repo: `../CC_SUIT_MAESTRA`, agent `cc-maestra-agent`. Requirements: `specs/*/spec.md`. Rationale: `design.md` (decisions D1 to D12). TDD throughout: write the failing test, make it pass, refactor. One task per sitting. English only in code, comments, logs and commit messages. No UI in this change.

Assumed layout (adapt names to `pos-platform-dev-environment`): `packages/domain/` (library), `src/` (handlers, services, repositories), `db/changelog/`, `test/unit/`, `test/integration/`, `openapi/master.v1.yaml`. Reports go to `openspec/changes/pos-master-catalog-core/reports/` in this specs repo.

The mandatory table-driven scenarios (butter 250 g, box of 12, pack of 6) appear in tasks 3.x (library), 4.x (vectors), 12.x (service) and 22.x (API). They must exist at every layer.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_MAESTRA`, create branch `feature/pos-master-catalog-core-backend` from `main` (when run through the Software Factory, use the factory branch instead and do not create a second one)
- [x] 0.2 Verify the branch and a clean working tree
- [x] 0.3 Verify `pos-master-tenant-store-registry` is merged: `withTenant`, roles, `assertTenantTableRules`, `assertTenantIsolation`, `nextRowVersion`, the partition hook registry. If missing, STOP and report
- [x] 0.4 Read `openspec/config.yaml`, `docs/base-standards.md`, `docs/backend-standards.md`; note envelope and error-class conventions

## 1. Domain package scaffold and purity (`domain-unit-conversion`)

- [x] 1.1 Create workspace package `packages/domain` (`@cc-suit/pos-domain`, version 0.1.0) with strict TypeScript, `lib: ["ES2020"]`, `types: []`, Jest config
- [x] 1.2 Write failing test: the package compiles with no Node or DOM types (run `tsc` programmatically on the package)
- [x] 1.3 Add an ESLint `no-restricted-imports` and `no-restricted-globals` config for `packages/domain` (Node built-ins, `pg`, AWS SDK, `window`, `document`, `process`, `Date.now`, `Math.random`) and a failing test that lint fails on a fixture violating file
- [x] 1.4 Make 1.2 and 1.3 pass and wire them into the package `npm test`

## 2. Exact decimal type (`domain-unit-conversion`)

- [x] 2.1 Write failing table-driven tests for `Decimal.parse`: "0.250000", "10", "-3.5" (negatives allowed only via an explicit option), "1e3", "1,5", " 2", "", "0.1.2", the JavaScript number 0.25 (runtime `NOT_A_DECIMAL`), 13 integer digits as quantity (`OUT_OF_RANGE`)
- [x] 2.2 Implement `Decimal` as scaled BigInt value object: parse, canonical `toFixedScale(n)`, equality
- [x] 2.3 Write failing tests: compare, add (0.1 + 0.2 equals 0.3), multiply (3 x 0.250000 equals 0.750000)
- [x] 2.4 Implement compare, add, multiply
- [x] 2.5 Write failing tests: `divideExact` (1/3 reports non-terminating, 6/3 = 2, 1500/1000 = 1.5) and `isWholeMultipleOf(value, step)` (0.2505 of 0.001 false, 0.250 of 0.001 true)
- [x] 2.6 Implement `divideExact` and `isWholeMultipleOf`
- [x] 2.7 Write a property-style test that compares results with a plain BigInt rational reference for 1,000 seeded random cases of add, multiply and multiple-of
- [x] 2.8 Make 2.7 pass; refactor for readability

## 3. Unit conversion and base quantity (`domain-unit-conversion`)

- [x] 3.1 Write failing table-driven tests for `convertQuantity` using the table in the spec: 1500 g to kg = 1.500000, 250 g to kg = 0.250000, 1 g to kg = 0.001000, 1 kg to g = 1000.000000, 2 dozen to unit = 24.000000, 6 unit to trio = 2.000000
- [x] 3.2 Implement `convertQuantity` with `DIMENSION_MISMATCH`, `NOT_REPRESENTABLE`, `QUANTITY_SCALE_EXCEEDED`
- [x] 3.3 Write failing tests for the three error cases: 1 kg to unit, 1 unit to trio, 1 g to a MASS unit with factor 1000 and scale 0
- [x] 3.4 Make 3.3 pass
- [x] 3.5 Write failing MANDATORY table-driven tests for `toBaseQuantity` with all eight rows of the spec table: butter block 10 kg (1 gives 10.000000), butter per kg (25 gives 25.000000), butter 250 g (3 gives 0.750000; 12 gives 3.000000), butter pack of 6 portions (2 gives 3.000000), box of 12 (2 gives 24.000000), pack of 6 (3 gives 18.000000), single (1 gives 1.000000)
- [x] 3.6 Implement `toBaseQuantity` for `FIXED`
- [x] 3.7 Write failing tests: `FIXED` with entered 1.5 gives `FIXED_QUANTITY_NOT_WHOLE`; entered 0 or negative gives `QUANTITY_NOT_POSITIVE`
- [x] 3.8 Make 3.7 pass
- [x] 3.9 Write failing tests for `VARIABLE`: kg, `baseQuantity` 1.000000, `minIncrement` 0.005: entered 1.250 gives 1.250000; entered 1.2504 gives `NOT_MULTIPLE_OF_INCREMENT`
- [x] 3.10 Implement the `VARIABLE` branch and make 3.9 pass

## 4. Invariant checks and conformance vectors (`domain-unit-conversion`)

- [x] 4.1 Write failing table-driven tests for `checkBaseQuantity` (V2) with the eight rows of the spec: kg 0.250000 ok, kg 10.000000 ok, kg 0.2505 `NOT_MULTIPLE_OF_RESOLUTION` with hint `CHOOSE_FINER_BASE_UNIT`, kg 0.2500001 `EXCEEDS_STORAGE_SCALE`, unit 12 ok, unit 0.5 error, kg 0 `QUANTITY_NOT_POSITIVE`, g 333 ok
- [x] 4.2 Implement `checkBaseQuantity`
- [x] 4.3 Write failing tests for `checkLabel` (V3): 250 g on 0.250000 kg ok, 300 g `LABEL_MISMATCH`, "6 pieces" COUNT label on kg free
- [x] 4.4 Implement `checkLabel`
- [x] 4.5 Write failing tests for `checkMinIncrement` (V4): 0.005 ok, 0.0005 `MIN_INCREMENT_NOT_MULTIPLE_OF_RESOLUTION`, plus a `baseQuantity` 0.250000 case (0.5 ok: 0.125 is a multiple of 0.001; 0.0001 fails)
- [x] 4.6 Implement `checkMinIncrement`
- [x] 4.7 Write failing tests for `checkCatalogueInvariants` (V1): no default variant, two default variants, variant with only 0.250000 and 12, retired only base presentation
- [x] 4.8 Implement `checkCatalogueInvariants`
- [x] 4.9 Write failing test for the vector runner and vector file schema (`conformance/unit-conversion.v1.json`): every vector has id, operation, string inputs, `expected`
- [x] 4.10 Author the vector file: every row of the tables in the spec, with the butter 250 g, box of 12, pack of 6 and 0.2505 vectors named `CV-BUTTER-250G-X3`, `CV-BOX12-X2`, `CV-PACK6-X3`, `CV-V2-0.2505-KG`
- [x] 4.11 Implement the runner and make all vectors pass
- [x] 4.12 Write failing test: a script compares the vector file against the frozen copy of the previous published version and fails if an expected value changed without a major version bump; implement it (no previous version yet: baseline file `conformance/frozen/v0.1.0.json`)
- [x] 4.13 Add a second-environment run of the vectors (jsdom-free minimal runner with no Node globals) and make it pass
- [x] 4.14 Write the package README with the public API, the error code table and the compatibility rule (N-1)

## 5. Platform reference tables and country profile file loader (`master-tax-assignment`, `master-country-profile-loader`, `master-units-of-measure`)

- [x] 5.1 Write failing integration tests: platform tables `unit_of_measure_template`, `country_profile`, `tax_category`, `tax_rate` exist with the B3.1 columns, no `tenant_id`, no RLS needed, `maestra_app` has `SELECT` only
- [x] 5.2 Add changelog `010-platform-reference.sql` with grants and rollback
- [x] 5.3 Write failing test: `maestra_app` cannot update `tax_rate` or `unit_of_measure_template`
- [x] 5.4 Make 5.3 pass through grants
- [x] 5.5 Write failing integration tests for `country_profile_load` (append-only: update and delete fail for the loader and app roles, insert and select for the loader) and for the loader role `maestra_loader` (no bypass, `INSERT` and `SELECT` only on the four platform tables); add the role to the per-repo bootstrap and changelog `011-country-profile-load.sql` with rollback; make them pass
- [x] 5.6 Add changelog `012-unit-template-data.sql` that inserts the five template units for all contexts (templates are not tax data), with rollback, and a test that the changelogs insert no row into `country_profile`, `tax_category` or `tax_rate`
- [x] 5.7 Write the failing test that scans `db/changelog/` and `src/` for the strings `0.190000` and `0.160000` and finds none outside `test/fixtures/`
- [x] 5.8 Write `contracts/country-profile/country-profile.v1.schema.json` and the two fixtures `test/fixtures/country-profiles/CL-v1.json` and `MX-v1.json` (values of Document 4 B11.1 and B11.3; `source_note` `UNCONFIRMED` everywhere except the Mexico `STANDARD` rate, which cites `S-MEX-05`); write failing schema tests first: both fixtures valid, rate as a JSON number invalid, `format_version` 2, missing `source_note`, `currency_minor_digits` 5
- [x] 5.9 Write failing unit tests for the pure `canonicalize` and `checksum` functions (key order and whitespace do not change the SHA-256; a changed rate does); implement; make them pass
- [x] 5.10 Write failing unit tests for the pure `validateProfileFile` (all findings listed together; duplicate category; rate for unknown category; overlapping periods; `valid_to` not after `valid_from`; file over 1 MiB; non-JSON); implement; make them pass
- [x] 5.11 Write failing integration tests for `loadProfile` as the loader role: `LOADED` writes profile, 2 categories, 1 rate and the log row in one transaction; second run `UNCHANGED` with identical counts; same key with a different rate `PROFILE_VERSION_CONFLICT`; version 2 with later `valid_from` loads; older version with new content `VERSION_OUT_OF_ORDER`; forced failure on the second insert leaves nothing and a `REJECTED` log row
- [x] 5.12 Implement `loadProfile` (validate, checksum, one transaction, separate transaction for `UNCHANGED` and `REJECTED` log rows); make 5.11 pass
- [x] 5.13 Write failing tests for dry-run (`WOULD_LOAD`, conflict reported, no row written anywhere including the log); implement; make them pass
- [x] 5.14 Write failing CLI tests (`npm run profile:load -- --file <path> [--dry-run]`): exit 0 for `LOADED` and `UNCHANGED`, non-zero for rejection, report lists outcome and findings, `LOADED_BY` recorded, no connection string printed; implement `src/cli/profile-load.ts` and the job entry point over the same function; make them pass
- [x] 5.15 Add a test-support helper `loadProfileFixtures(['CL','MX'])` that calls the real loader; use it in every integration test that needs tax data (groups 15, 21, 24)

## 6. Units of measure: tables and service (`master-units-of-measure`)

- [x] 6.1 Write failing integration tests for `unit_of_measure` structure (PK, unique `(tenant_id, code)`, partial unique reference per dimension, forced RLS, checks on factor and scale); run `assertTenantTableRules()`
- [x] 6.2 Add changelog `020-unit-of-measure.sql` with immutability trigger (code, dimension, factor, scale, ids), no `DELETE` grant, policies, rollback
- [x] 6.3 Write failing tests: direct SQL update of factor, dimension, scale and code rejected; update of name allowed
- [x] 6.4 Write failing unit tests (fake repository) for the unit service: create tenant unit `dozen` (COUNT, 12) ok; second reference in MASS `REFERENCE_UNIT_EXISTS`; first LENGTH unit must be reference (`REFERENCE_UNIT_REQUIRED`); factor 0, negative, 10 decimals, scale 7 `INVALID_UNIT`; duplicate code `CODE_CONFLICT`
- [x] 6.5 Implement the unit service create path
- [x] 6.6 Write failing tests for update and retire: factor edit `IMMUTABLE_FIELD`; rename ok; retire used base unit `UNIT_IN_USE`; retire `g` with `kg` active `REFERENCE_UNIT_IN_USE`; retire unused `dozen` ok and code stays reserved
- [x] 6.7 Implement update and retire (retire checks product usage through a repository port; the check is a stub returning false until products exist, replaced in task 11.x)
- [x] 6.8 Add the cross-tenant harness run for `unit_of_measure`

## 7. Tenant unit seeding hook (`master-units-of-measure`)

- [x] 7.1 Write failing integration test: consuming a `tenant-activated` simulator event creates exactly 5 template units for the tenant in the same transaction as `tenant_ref`
- [x] 7.2 Implement `seedTenantUnits(tx, tenantId)` (insert from template, `ON CONFLICT (tenant_id, code) DO NOTHING`, row versions from `nextRowVersion`) and register it with the partition hook registry
- [x] 7.3 Write failing tests: running the seeding twice changes nothing (no `row_version` change); a renamed unit keeps its name after re-seeding
- [x] 7.4 Make 7.3 pass
- [x] 7.5 Write failing test: a hook failure rolls the whole activation back (no tenant, no units)
- [x] 7.6 Add a script `npm run seed:units -- --tenant <id>` for tenants activated before this change, with a test

## 8. Categories (`master-catalogue`)

- [x] 8.1 Write failing integration tests for `product_category` structure (PK, unique `(tenant_id, code)`, composite self FK, forced RLS)
- [x] 8.2 Add changelog `030-product-category.sql` with policies, grants without `DELETE`, rollback
- [x] 8.3 Write failing service tests: create tree, cycle `CATEGORY_CYCLE`, depth 6 `CATEGORY_TOO_DEEP`, retire with active children or products `CATEGORY_IN_USE`, duplicate code `CODE_CONFLICT`
- [x] 8.4 Implement the category service (depth and cycle checks in a pure function, unit-tested separately)
- [x] 8.5 Add the cross-tenant harness run for `product_category`

## 9. Attribute definitions (`master-attributes`)

- [x] 9.1 Write failing integration tests for `attribute_definition` structure (PK, unique `(tenant_id, applies_to, code)`, forced RLS, immutability trigger for code, applies_to, data_type, is_variation_axis)
- [x] 9.2 Add changelog `040-attribute-definition.sql` with rollback
- [x] 9.3 Write failing service tests for definitions: `OPTIONS_REQUIRED`, `AXIS_ONLY_FOR_VARIANT`, immutable fields, options only grow, duplicate code per `applies_to`
- [x] 9.4 Implement the definition service
- [x] 9.5 Write failing tests for the pure document validator `validateAttributes(definitions, document, level)`: required missing `ATTRIBUTE_REQUIRED`, unknown key `ATTRIBUTE_UNKNOWN`, JSON number for NUMBER `ATTRIBUTE_TYPE_MISMATCH`, "30" ok, kg-scale number "0.1234" `QUANTITY_SCALE_EXCEEDED` and "0.123" ok, option not listed, bad ISO date
- [x] 9.6 Implement `validateAttributes` (kept in the service layer and decimal checks delegated to the library)
- [x] 9.7 Write failing test: retired definition rejected for new values but stored values stay readable; implement
- [x] 9.8 Add the cross-tenant harness run for `attribute_definition`

## 10. Product, variant and presentation tables (`master-catalogue`, `master-presentations`)

- [x] 10.1 Write failing integration tests for `product` structure (PK, unique `(tenant_id, code)`, composite FKs to unit and category, forced RLS, `base_uom_id` immutable trigger)
- [x] 10.2 Add changelog `050-product.sql` with rollback
- [x] 10.3 Write failing tests for `variant`: unique `(tenant_id, product_id, variation_key)`, unique `(tenant_id, code)`, partial unique default per product, composite FK to product; direct insert pointing to another tenant's product is rejected
- [x] 10.4 Add changelog `051-variant.sql` with rollback
- [x] 10.5 Write failing tests for `presentation`: unique `(tenant_id, code)`, `CHECK (base_quantity > 0)`, partial unique active default sale per variant, immutability trigger (`base_quantity`, label unit, label quantity, `quantity_kind`, `min_increment`), no unique on `base_quantity` (two rows with 0.250000 allowed)
- [x] 10.6 Add changelog `052-presentation.sql` with rollback
- [x] 10.7 Add the cross-tenant harness run for `product`, `variant`, `presentation`
- [x] 10.8 Write failing test: `maestra_app` has no `DELETE` on any catalogue table (units, categories, product, variant, presentation, tax assignment, attribute definition)
- [x] 10.9 Make 10.8 pass through grants

## 11. Product creation service (`master-catalogue`)

- [x] 11.1 Write failing service tests (fake ports): create BUT with default variant BUT-S and BUT-S-KG (1.000000): all active, versions from the counter
- [x] 11.2 Implement `createProduct` as one transaction using the library for V1 and V2 checks
- [x] 11.3 Write failing tests: only a 0.250000 presentation gives `NO_BASE_PRESENTATION`; no default variant gives `NO_DEFAULT_VARIANT`; nothing stored in either case
- [x] 11.4 Make 11.3 pass
- [x] 11.5 Write failing tests: base unit of another tenant, unknown or retired gives `BASE_UNIT_NOT_FOUND`; duplicate product code `CODE_CONFLICT`; another tenant same code ok
- [x] 11.6 Implement base-unit lookup under `withTenant` and uniqueness mapping
- [x] 11.7 Write failing test: a failing presentation insert leaves no product and no variant (atomicity)
- [x] 11.8 Make 11.7 pass
- [x] 11.9 Write failing tests for product update: base unit edit `IMMUTABLE_FIELD`; name, description, category, attributes, `is_stocked` editable; attributes validated through `validateAttributes`
- [x] 11.10 Implement product update
- [x] 11.11 Replace the unit service stub of 6.7 with the real usage check and add a test (retire `kg` in use gives `UNIT_IN_USE`)

## 12. Presentation service: the mandatory cases (`master-presentations`)

- [x] 12.1 Write failing MANDATORY table-driven service tests, one table for each case, through `createPresentation` and `getBaseQuantity`: butter (kg) block 10 kg accepted, "250 g" 0.250000 accepted and quantity 3 gives "0.750000", quantity 12 gives "3.000000"; box of 12 (unit) quantity 2 gives "24.000000"; pack of 6 (unit) quantity 3 gives "18.000000"; butter pack of 6 x 250 g (1.500000) quantity 2 gives "3.000000"
- [x] 12.2 Implement `createPresentation` (library V2, V3, V4, default-sale rules) and `getBaseQuantity` (library `toBaseQuantity`)
- [x] 12.3 Write failing tests for rejections: 0.2505 on kg gives `NOT_MULTIPLE_OF_RESOLUTION` with hint `CHOOSE_FINER_BASE_UNIT`; 0.5 on unit; 0.2500001 `EXCEEDS_STORAGE_SCALE`; 333 on g accepted; label 300 g `LABEL_MISMATCH`; free label accepted; `VARIABLE` without increment `MIN_INCREMENT_REQUIRED`; 0.0005 increment rejected
- [x] 12.4 Make 12.3 pass
- [x] 12.5 Write failing tests: edit of `base_quantity` gives `IMMUTABLE_FIELD` (service) and the trigger rejects direct SQL; name and `can_sell` editable; correction by retire-and-replace keeps the old row readable with its old `base_quantity`
- [x] 12.6 Implement presentation update and retire
- [x] 12.7 Write failing tests: retiring the last active base-quantity-1 presentation gives `LAST_BASE_PRESENTATION`; allowed when another exists
- [x] 12.8 Make 12.7 pass
- [x] 12.9 Write failing tests: second default sale `DEFAULT_SALE_EXISTS`; default without `can_sell` `DEFAULT_SALE_NOT_SELLABLE`
- [x] 12.10 Make 12.9 pass
- [x] 12.11 Write failing test: a retired presentation still answers `getBaseQuantity(3)` with "0.750000" and status `RETIRED`; reactivation gives `RETIRED_IS_FINAL`
- [x] 12.12 Make 12.11 pass
- [x] 12.13 Pattern check: the three mandatory-case tables of 12.1 must be built from the same JSON rows as the vector file of 4.10 (single source), not retyped; refactor if they diverge

## 13. Variants (`master-catalogue`)

- [x] 13.1 Write failing tests for `buildVariationKey` (pure function): "size=large" for " LARGE ", sorted by axis code, NFC normalised, joined by `;`
- [x] 13.2 Implement `buildVariationKey`
- [x] 13.3 Write failing service tests: second default `MULTIPLE_DEFAULT_VARIANTS`; variant for a product with no axes `NO_VARIATION_AXES`; missing axis value `VARIATION_AXIS_VALUE_MISSING`; duplicate key `VARIATION_CONFLICT`; variant without base-quantity-1 presentation `NO_BASE_PRESENTATION`
- [x] 13.4 Implement `createVariant` and variant update (name, attributes)

## 14. Retire and tombstones (`master-catalogue`)

- [x] 14.1 Write failing tests: retire product retires variants and presentations in one transaction; all still readable by id; default lists exclude them; retire twice is idempotent with no new `row_version`
- [x] 14.2 Implement `retireProduct`
- [x] 14.3 Write failing test: observer failure during retire rolls everything back; implement with the observer port (task 16)

## 15. Tax assignment (`master-tax-assignment`)

- [x] 15.1 Write failing integration tests for `product_tax_assignment` structure (PK, unique `(tenant_id, product_id, country_code, tax_category_code, valid_from)`, composite FK to product, forced RLS)
- [x] 15.2 Add changelog `060-product-tax-assignment.sql` with rollback
- [x] 15.3 Write failing service tests: assign CL `STANDARD` from 2026-11-01; query at 2026-12-01 returns `STANDARD`, `TAXABLE`, rate "0.190000" (loaded from the `CL-v1.json` fixture through the loader, UNCONFIRMED); MX `EXEMPT` gives `TAX_CATEGORY_NOT_FOUND`; country `ZZ` gives `COUNTRY_NOT_FOUND`
- [x] 15.4 Implement `assignTax` and `getTaxAt`
- [x] 15.5 Write failing tests: newer CL `EXEMPT` from 2027-01-01 closes the open assignment (query at 2026-12-31T23:59:59Z gives `STANDARD`, at 2027-01-01T00:00:00Z gives `EXEMPT` with null rate); start before the open one gives `TAX_PERIOD_OVERLAP`; second country MX `STANDARD` returns "0.160000"; no assignment gives `TAX_ASSIGNMENT_NOT_FOUND`
- [x] 15.6 Implement period closing and overlap check inside one transaction
- [x] 15.7 Write failing test with two `tax_rate` rows (0.190000 from 2020-01-01, 0.200000 from 2030-01-01, test rows only) selecting by instant
- [x] 15.8 Make 15.7 pass
- [x] 15.9 Write failing test: creation-time assignment with a country and no code uses the category default; later change of the category default leaves the assignment unchanged; no default gives `TAX_CATEGORY_REQUIRED`
- [x] 15.10 Implement the creation-time default
- [x] 15.11 Add the cross-tenant harness run for `product_tax_assignment`
- [x] 15.12 Write a test asserting no tax calculation function or route accepts an amount (price engine owns it)

## 16. Mutation observer port (`master-catalogue-admin-api`)

- [x] 16.1 Write failing tests: the observer is called once per changed row with entity type, id, operation, before, after, actor and correlation id; product creation with one variant and two presentations gives 4 calls
- [x] 16.2 Implement the `MutationObserver` port and the no-op default; call it from every service inside the transaction
- [x] 16.3 Write failing test: an observer that throws rolls back the mutation; make it pass
- [x] 16.4 Document in the README of `src/observer/` that increments 1.6 and 1.7 implement this port

## 17. API infrastructure (`master-catalogue-admin-api`)

- [x] 17.1 Write failing handler tests: no token 401; `catalogue:read` token on a write route 403; tenant from claim; body `tenantId` ignored or rejected
- [x] 17.2 Implement the authorizer middleware against the K2 test key set and the scope check (reuse of the registry change's middleware)
- [x] 17.3 Write failing tests for the error model: status mapping (400, 401, 403, 404, 409, 422, 428), `{ message, code, details? }`, malformed JSON 400
- [x] 17.4 Implement the error classes and mapper (domain error code to HTTP status table, one place)
- [x] 17.5 Write failing tests for decimals: JSON number gives 400 `DECIMAL_MUST_BE_STRING`; "0.25" returns "0.250000"; factor 1000 returns "1000.000000000"
- [x] 17.6 Implement the request decimal guard and the response serializers
- [x] 17.7 Write failing tests for `If-Match`: stale gives 409 `VERSION_CONFLICT`; missing gives 428
- [x] 17.8 Implement optimistic concurrency in the repositories (`WHERE row_version = $n`)
- [x] 17.9 Write failing tests for keyset pagination (120 products, limit 50 gives 50, 50, 20, no gaps), `limit=1000` gives 400, foreign cursor gives `INVALID_CURSOR`
- [x] 17.10 Implement the cursor codec (opaque, includes tenant id, signed or checked on decode)

## 18. API endpoints (`master-catalogue-admin-api`)

- [x] 18.1 Write failing handler tests and implement `units` routes (create, list, get, patch name, retire)
- [x] 18.2 Write failing handler tests and implement `categories` routes
- [x] 18.3 Write failing handler tests and implement `attribute-definitions` routes
- [x] 18.4 Write failing handler tests and implement `POST /products` (nested), `GET /products` with `q` and `status`, `GET /products/{id}` (nested variants and presentations), `PATCH`, `retire`
- [x] 18.5 Write failing handler tests and implement variants routes
- [x] 18.6 Write failing handler tests and implement presentations routes and `GET /presentations/{id}/base-quantity`
- [x] 18.7 Write failing handler tests and implement tax routes
- [x] 18.8 Register all routes in `serverless.yml`; write a test that no `DELETE` route exists
- [x] 18.9 Pattern check: the 8 resource handlers share parse, authorize, `withTenant`, map-errors; extract the shared wrapper and keep each handler under 40 lines

## 19. OpenAPI contract (`master-catalogue-admin-api`)

- [x] 19.1 Write the failing test that compares `openapi/master.v1.yaml` with the deployed route list (method and path sets equal)
- [x] 19.2 Extend `openapi/master.v1.yaml` with the endpoints, schemas (decimals as strings with pattern), error codes and `If-Match` header
- [x] 19.3 Add response schema validation to the handler tests using the OpenAPI file

## 20. Isolation sweep (`master-catalogue-admin-api`)

- [x] 20.1 Write a failing generic test that, for every id-based route, calls it with a T-B token and T-A ids and expects 404 and no change
- [x] 20.2 Make it pass and keep it generated from the route list so new routes are covered automatically
- [x] 20.3 Write failing list-isolation tests for units, categories, products, attribute definitions
- [x] 20.4 Run the structural schema check for every table added by this change

## 21. End-to-end scenarios through the API (`master-catalogue-admin-api`)

- [x] 21.1 Write the MANDATORY butter scenario through HTTP against a real database with the template units: create BUT (base `kg`) with BUT-S-KG, BUT-S-250 (label 250 g, default sale) and BUT-S-BLK10; `base-quantity?quantity=3` on BUT-S-250 gives "0.750000", 12 gives "3.000000", 1 on BUT-S-BLK10 gives "10.000000"; PATCH `baseUomId` gives 422 `IMMUTABLE_FIELD`; posting "0.2505" gives 422 with the hint
- [x] 21.2 Write the MANDATORY box and pack scenario: TOM (base `unit`) with TOM-D-1, TOM-D-6, TOM-D-12; pack quantity 3 gives "18.000000", box quantity 2 gives "24.000000"; retire the box and the query still returns "24.000000" with status `RETIRED`
- [x] 21.3 Write the V1 scenario: a product posted without an active base-quantity-1 presentation gives 422 `NO_BASE_PRESENTATION`
- [x] 21.4 Write the cross-tenant read scenario for a product and a presentation (404)
- [x] 21.5 Make 21.1 to 21.4 pass (fix gaps found, updating the spec first if behaviour must change, per AGENTS.md section 7)

## 22. Review and Update Existing Unit Tests (MANDATORY)

- [x] 22.1 Review all tests from the registry change and this change for shared fixtures and for tests that assumed an empty unit table after activation (activation now seeds 5 units)
- [x] 22.2 Update the activation tests of `pos-master-tenant-store-registry` for the seeding hook without weakening them
- [x] 22.3 Remove duplicated fixtures; keep one catalogue fixture builder (BUT, TOM, CHE) reused by later increments

## 23. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 23.1 Capture the pre-test baseline: row counts of every table of this change and of the registry tables, template and platform rows, Liquibase `DATABASECHANGELOG` count, roles
- [x] 23.2 Run the library tests and the conformance vectors in both environments
- [x] 23.3 Run targeted integration tests for the changed modules
- [x] 23.4 Run the full suite and the structural schema check
- [x] 23.5 Verify the post-test state equals the baseline and restore if needed (tests clean up by tenant id)
- [x] 23.6 Verify Liquibase rollback of changelogs 010 to 060 (including 011 and 012) and re-apply on an empty database; verify Liquibase applies on an empty database with no tax or profile rows, and that the loader loads, reports `UNCHANGED` on a second run and rejects a conflicting file
- [x] 23.7 Create report `openspec/changes/pos-master-catalog-core/reports/YYYY-MM-DD-step-23-unit-test-and-db-verification.md` using the template of `docs/openspec-tasks-mandatory-steps.md`
- [x] 23.8 Mark this step complete only after tests pass and the report exists

## 24. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 24.1 Start the local stack (PostgreSQL, Liquibase, API offline), load the fixtures with `npm run profile:load -- --file test/fixtures/country-profiles/CL-v1.json` (and MX), run it a second time and expect `UNCHANGED`, inject a `tenant-activated` simulator event for tenants T-A and T-B, record the database state
- [x] 24.2 `curl` GET `/v1/units` for T-A: expect the 5 template units
- [x] 24.3 `curl` POST product BUT with presentations as in the butter scenario; GET it; GET `base-quantity?quantity=3` and expect "0.750000"; then restore state
- [x] 24.4 `curl` the box of 12 and pack of 6 cases with the expected "24.000000" and "18.000000"
- [x] 24.5 `curl` PATCH with a stale and a missing `If-Match` (409 and 428), PATCH of `baseUomId` (422), the 0.2505 case (422 with hint), JSON number for a quantity (400)
- [x] 24.6 Run a dry-run and a conflicting-file load (`PROFILE_VERSION_CONFLICT`, non-zero exit) with the CLI and record the output; then `curl` the tax assignment and query (CL `STANDARD`, rate "0.190000" labelled UNCONFIRMED in the report)
- [x] 24.7 `curl` cross-tenant: T-B token on T-A ids returns 404; list shows only T-B rows
- [x] 24.8 `curl` retire a presentation and read it back (still 200, status `RETIRED`)
- [x] 24.9 Restore database state (delete test tenants as the owner role) and verify against the baseline
- [x] 24.10 Document commands and responses in `openspec/changes/pos-master-catalog-core/reports/YYYY-MM-DD-step-24-curl-verification.md`

## 25. E2E Testing with Playwright MCP

- [x] 25.1 N/A. This change has no user interface. The admin UI for the catalogue is the change `pos-master-catalogue-web` (design open question OQ-C9). Reason recorded in the step 24 report.

## 26. Update Technical Documentation (MANDATORY)

- [x] 26.1 Update `CC_SUIT_MAESTRA/README.md`: catalogue model summary, base-unit rule, how to run library tests and vectors
- [x] 26.2 Write `packages/domain/README.md` (API, errors, vectors, versioning) if not complete from 4.14
- [x] 26.3 Update `openapi/master.v1.yaml` to the final routes
- [x] 26.4 Add `docs/catalogue-rules.md` listing V1 to V5, V11 and where each is enforced (table D12 of the design)
- [x] 26.5 If any behaviour differs from `specs/` or `design.md`, update those artifacts first (AGENTS.md section 7), then re-run verification
- [x] 26.6 Tell the orchestrator that this change owns the `country_profile`, `tax_category`, `tax_rate` tables so later changes reuse them
- [x] 26.7 Run `openspec validate pos-master-catalog-core --strict` and fix findings
- [x] 26.8 Commit with conventional commits in the target repo, one per task group
