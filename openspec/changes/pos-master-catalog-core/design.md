# Design: Catalogue core, units of measure and domain library (roadmap 1.2)

Target repo: `../CC_SUIT_MAESTRA` (agent `cc-maestra-agent`). Sources: `docs/pos-platform/04-roadmap.md` section 5.1 (increment 1.2), `03-phase1-product-master-data-model.md` A4, A9, A10, A11, B1, B3.1 to B3.5, B3.10, B4, B5, B7, B11, B17, and section 21.3 (arithmetic), `02-technical-architecture.md` section 5.3 (domain library rules), `answers.md`.

## Context

The master is multi-tenant, pooled, PostgreSQL with forced RLS (ADR-001). The central rule of the model (A4.1): every product has one base unit; stock and cost live in it; every presentation states how many base units it contains; neither changes after creation. Conversion inside a dimension is a unit factor; conversion across dimensions is a presentation `base_quantity` (A4.2). Money and quantities are exact decimals, never binary floating point, and travel as strings (A4.3).

The conversion logic must later run unchanged on the terminal, the branch server and the cloud (Document 3 section 5.3). It therefore lives in a pure library with a shared conformance suite, created in this increment.

## Goals / Non-Goals

**Goals**

- Make the three brief cases (butter 250 g, box of 12, pack of 6) pass as table-driven tests, in the library, the service and the API.
- Enforce V1 to V5 so unit drift cannot be created through the API.
- Deliver the library and its conformance vectors as a versioned artefact.
- Provide a tenant-isolated admin API for the catalogue.

**Non-Goals**

- Admin UI (change `pos-master-catalogue-web`, Angular 21 in `web/`, open question OQ-C9).
- Barcodes (1.3), price lists and rounding of money (1.4), costs (1.5), audit tables (1.6), change feed (1.7), import (1.8).
- Per-store settings (`variant_store_setting`), `external_ref`: later increments that need them.
- Core optional fields made mandatory by a tenant (A10 validation rule): needs a settings home that does not exist yet (OQ-C8).
- Any stock, supplier, purchase, promotion or customer table (B16.2 "must not do").

## Decisions

### D1. Library: separate package, no IO, own decimal type

- Workspace package `packages/domain` (`@cc-suit/pos-domain`) in `CC_SUIT_MAESTRA`. Where it is published and consumed by the POS repository is open (OQ-C1). Until then, versioned inside the repository.
- No dependency on a database, network, clock, file system or Node-only API. A test compiles the package with `lib: ["ES2020"]` and no Node or DOM types, and a lint rule forbids restricted imports.
- Decimal type: a small value object over scaled `BigInt` (digits string plus scale), no third-party dependency, with only the operations needed: parse (plain decimal strings only, no exponent, no separators, optional leading minus rejected for quantities), compare, add, multiply, exact divide (reports non-terminating), multiple-of check, scale check, canonical fixed-scale formatting. Public API never accepts or returns a JavaScript `number`. Alternative considered: `decimal.js`. Rejected for now because a dependency-free type has the same behaviour on every runtime and a smaller attack and size surface; reconsider if more operations (rounding modes in 1.4) make a maintained library cheaper (OQ-C2). BigInt needs ES2020: the minimum terminal runtime is not confirmed to support it (OQ-C2).
- Rounding is not part of this increment. Unit conversion and quantity checks reject, never round (A4.3 "rejected, not rounded").

Library functions (all pure):

| Function | Behaviour |
|---|---|
| `Decimal.parse(text)` | Exact. Errors `NOT_A_DECIMAL`. |
| `convertQuantity(qty, fromUnit, toUnit)` | Same dimension only (`DIMENSION_MISMATCH` otherwise). Result = qty * from.factor / to.factor, exact. If not exactly representable at scale 6, `NOT_REPRESENTABLE`. If its scale exceeds `to.quantityScale`, `QUANTITY_SCALE_EXCEEDED`. |
| `toBaseQuantity(presentation, baseUnit, enteredQuantity)` | `FIXED`: entered must be a whole number of at least 1 (assumption OQ-C4); result = entered * baseQuantity. `VARIABLE`: entered must be a positive multiple of `minIncrement`; result = entered * baseQuantity. Result must satisfy the base-unit scale. |
| `checkBaseQuantity(baseQuantity, baseUnit)` | V2: positive, at most 6 fractional digits (`EXCEEDS_STORAGE_SCALE`), whole multiple of 10^-scale (`NOT_MULTIPLE_OF_RESOLUTION`, hint `CHOOSE_FINER_BASE_UNIT`). |
| `checkLabel(label, baseQuantity, baseUnit)` | V3: same dimension: labelQty * labelFactor equals baseQty * baseFactor. Different dimension: free label, no check. |
| `checkMinIncrement(minIncrement, baseQuantity, baseUnit)` | V4: `minIncrement * baseQuantity` must be a whole multiple of the base-unit resolution. Equivalent to "a multiple of resolution divided by base quantity" in B7. |
| `checkCatalogueInvariants(product)` | V1: one default variant, each variant has an active presentation with base quantity exactly 1. |

### D2. Conformance vectors

`packages/domain/conformance/unit-conversion.v1.json`: a list of `{ id, operation, input, expected }` where decimals are strings and `expected` is `{ ok: true, value }` or `{ ok: false, code }`. A runner executes them in the library tests. The file has its own `vectorSchemaVersion`. A change that alters an expected value is a breaking change and bumps the library major version (Document 3 section 5.3, rule 4). The terminal and branch-server pipelines will import the same file (Phase 2). The vectors include the three mandatory cases (see the table below) plus rejection cases.

### D3. Mandatory table-driven scenarios (recomputed)

Base unit kilogram has `quantity_scale` 3 (resolution 0.001). Base unit "unit" has scale 0. Stored `base_quantity` has scale 6. Arithmetic recomputed with exact decimals; values from Document 4 B11.1 and B21.3.

| Case | Base unit | Presentation | `base_quantity` | Entered | Base quantity result |
|---|---|---|---|---|---|
| Butter, purchase block | kg | "block 10 kg" | 10.000000 | 1 | 10.000000 kg |
| Butter, per kg | kg | P1 per kg | 1.000000 | 25 | 25.000000 kg |
| Butter 250 g | kg | P2 "250 g" | 0.250000 | 3 | 0.750000 kg |
| Butter 250 g (document example) | kg | P2 | 0.250000 | 12 | 3.000000 kg |
| Butter pack of 6 portions | kg | P3 | 1.500000 | 2 | 3.000000 kg |
| Box of 12 | unit | T12 | 12.000000 | 2 | 24.000000 unit |
| Pack of 6 | unit | T6 | 6.000000 | 3 | 18.000000 unit |
| Single | unit | T1 | 1.000000 | 1 | 1.000000 unit |

Rejections:

| Input | Expected |
|---|---|
| Base unit kg (scale 3), `base_quantity` 0.2505 | V2 violated: `NOT_MULTIPLE_OF_RESOLUTION`, hint `CHOOSE_FINER_BASE_UNIT` (0.2505 over 0.001 is 250.5) |
| Base unit kg, `base_quantity` 0.2500001 | `EXCEEDS_STORAGE_SCALE` |
| Base unit "unit" (scale 0), `base_quantity` 0.5 | `NOT_MULTIPLE_OF_RESOLUTION` |
| Label 250 g on `base_quantity` 0.250000 kg | V3 holds: 250 x 1 = 250 = 0.25 x 1000 |
| Label 300 g on `base_quantity` 0.250000 kg | V3 violated: `LABEL_MISMATCH` |
| Variable presentation of kg, `base_quantity` 1.000000, `min_increment` 0.005 | V4 holds |
| Same, `min_increment` 0.0005 | V4 violated: `MIN_INCREMENT_NOT_MULTIPLE_OF_RESOLUTION` |
| Conversion 1500 g to kg | 1.500000; 1 g to kg 0.001; 1 kg to g 1000.000000 (g scale 0 holds); kg to unit `DIMENSION_MISMATCH` |
| Tenant unit "trio" (COUNT, factor 3), convert 1 unit to trio | `NOT_REPRESENTABLE` (1/3); 6 unit to trio = 2 |
| Tenant unit "dozen" (COUNT, factor 12), convert 2 dozen to unit | 24 |

### D4. Schema (all tenant tables follow B1, B2: `tenant_id` first in PK, unique, FK and indexes; forced RLS; `row_version` from `nextRowVersion`)

Tenant tables: `unit_of_measure` (B3.3), `product_category`, `product`, `variant`, `product_tax_assignment` (B3.4), `presentation` (B3.5), `attribute_definition` (B3.10). Column lists are those of Document 4; this design adds only these implementation facts:

- `unit_of_measure`: partial unique index `(tenant_id, dimension) WHERE is_reference` (exactly one reference unit per dimension per tenant); unique `(tenant_id, code)`; PostgreSQL makes the `active_slot` workaround of B2.4 unnecessary here.
- `variant`: partial unique `(tenant_id, product_id) WHERE is_default`; unique `(tenant_id, product_id, variation_key)`; unique `(tenant_id, code)`.
- `presentation`: unique `(tenant_id, code)`; partial unique `(tenant_id, variant_id) WHERE is_default_sale AND status = 'ACTIVE'`; `CHECK (base_quantity > 0)`; no unique constraint on `base_quantity` (B3.5).
- Immutability triggers (second wall for V5): reject `UPDATE` of `product.base_uom_id`, `presentation.base_quantity`, `presentation.label_uom_id`, `presentation.label_quantity`, `unit_of_measure.factor_to_reference`, `.dimension`, `.quantity_scale`, `.code` and every `tenant_id`/`id`.
- Platform tables (no `tenant_id`, read-only to tenant roles): `unit_of_measure_template`, `country_profile`, `tax_category`, `tax_rate`, shapes as in B3.1 (the `country_profile` table is created complete because it is one versioned package; later increments only read it and add rows).
- Tax category reference (`product_tax_assignment` to platform `tax_category`) is checked by the service, as stated in B3.4.
- Retire = `status` `RETIRED` and `retired_at`. Rows are never deleted by the application role (no `DELETE` grant on catalogue tables), contract C4.

### D5. Units of measure

- The platform template (`unit_of_measure_template`) holds: `g` (MASS, reference, scale 0), `kg` (MASS, factor 1000, scale 3), `ml` (VOLUME, reference, scale 0), `l` (VOLUME, factor 1000, scale 3), `unit` (COUNT, reference, scale 0). Values for `g`, `kg`, `unit` come from B11.1. `ml` and `l` follow the examples in B3.3 and are an assumption on scale (OQ-C3).
- A partition-created hook (registered in this change on the registry's hook list) copies the template into the new tenant, idempotently on `(tenant_id, code)`. A seeding function can be re-run safely for tenants created before this change was deployed.
- A tenant unit in an existing dimension must have `is_reference` false and a factor greater than 0. A tenant unit in a dimension that has no unit yet must be the reference with factor 1. The reference unit cannot be retired while active units of its dimension exist. Examples: `dozen` (COUNT, factor 12, scale 0), `trio` (COUNT, factor 3, scale 0, used only in tests).
- All of `factor_to_reference`, `dimension`, `quantity_scale` and `code` are immutable always (V5, strictest reading; B3.3 says "once used"). Only `name` is editable. A unit that is used by an active product as base unit cannot be retired (`UNIT_IN_USE`). OQ-C5 asks whether unused units may be edited.
- Factors have scale up to 9, quantities up to 6.

### D6. Catalogue behaviour

- Creating a product is one transaction: product, default variant and at least one presentation with `base_quantity` exactly 1 and active (V1). The request carries the nested structure. A product cannot exist in the database without a default variant, and cannot be saved without such a presentation. Retiring the last active base-quantity-1 presentation of a variant is rejected (`LAST_BASE_PRESENTATION`).
- Base unit must be an `ACTIVE` unit of the tenant. The base unit never changes (V5).
- Additional variants: allowed when the product has variation-axis attribute definitions (`applies_to = VARIANT`, `is_variation_axis`). `variation_key` is built from the values of the axes: entries `code=value` with value trimmed and Unicode NFC normalised and lower-cased for comparison, sorted by axis code, joined by `;`. This normalisation is an assumption (OQ-C6). The default variant of a product without axes has an empty key. A new variant must come with an active presentation of base quantity 1 (V1). Retiring or reactivating variants is not in this change.
- Retiring a product retires its variants and presentations in the same transaction (tombstones). A retired entity is never removed and stays readable by id.
- Categories: tree with a maximum depth of 5 (assumption, a validation constant, OQ-C7), no cycles, `default_tax_category_code` used as the category code of a creation-time tax assignment that names a country but no code (applied at creation only, never at sale). A category can be retired only when it has no active children and no active products; otherwise `CATEGORY_IN_USE`.
- `is_stocked` stays editable (V5 does not list it). OQ-C7 notes the future inventory may want it frozen.

### D7. Presentations

- Create with: variant, code, name, `quantity_kind`, `base_quantity`, optional label, `min_increment` (required for `VARIABLE`), flags `can_sell`, `can_buy`, `can_count`, `is_default_sale`, attributes. Validation runs through the library (V2, V3, V4) then the service.
- Editable after creation: name, `can_sell`, `can_buy`, `can_count`, `is_default_sale`, attributes. Not editable: everything listed in D4 triggers, `quantity_kind` and `min_increment` (assumption: changing kind or step changes the meaning of the quantity, so it follows the retire-and-replace rule).
- `is_default_sale` requires `can_sell`. At most one active default sale presentation per variant.
- A retired presentation stays resolvable by id and returns its `base_quantity` (contract C4, "a retired presentation stays resolvable for returns"). It cannot be reactivated (OQ-C4: retire-and-replace is the correction path).
- `GET /v1/presentations/{id}/base-quantity?quantity=` calls `toBaseQuantity` and returns the entered quantity, the base quantity and the base unit. It works for retired presentations (returns of old sales).

### D8. Tax assignment through the country profile

- Rules T1 to T6 of A11 hold: a product has no rate, only a category per country; the rate lives in `tax_rate`.
- One active category per product and country, no stacking (OQ-D4-6 default). Periods for one product and country must not overlap. Adding a new assignment whose `valid_from` is later than the open one closes the open one at the new `valid_from` in the same transaction.
- V11: `tax_category_code` must exist for `country_code` in `tax_category`. Unknown pair gives `TAX_CATEGORY_NOT_FOUND`.
- Query `GET /v1/products/{id}/tax?country=CL&at=<timestamp>` returns category code, kind, and the rate valid at that instant from `tax_rate` as a decimal string. No tax is computed on any amount here (price engine, 1.4).
- Reference data comes from the country profile file loader (D8a), not from a Liquibase seed. Tags: the Chile rate, currency and rounding are UNCONFIRMED [U] (not in `docs/pos-platform/sources.md`); the Mexico general rate 16 percent charged separately is supported by S-MEX-05 [V]; all other Mexico values UNCONFIRMED. The tags travel in the `source_note` of the file and are stored with each row. The Chile and Mexico example files are test fixtures, not statements of tax law. How the admin unit hands profile content to consumers is open (OQ-C12).
- The country of an assignment is any country present in the master's reference tables. It is not restricted to the tenant's own country (a tenant may have stores in several countries, OQ-D4-22).

### D8a. Country profile file loader (decision OQ-C10)

Country profile and tax data are loaded from a file, in every environment. No changelog inserts tax or profile rows. Template units of measure are not tax data and stay in a changelog.

- **Format**: one JSON file per profile version (assumption, OQ-C13: JSON, not YAML). Top-level keys: `format_version` (1), `profile_code`, `profile_version`, `valid_from`, the `country_profile` attributes of B3.1 (`currency_code`, `currency_minor_digits`, `price_tax_mode_default`, `tax_display_rule`, `rounding_point`, `rounding_method`, `cash_rounding_step`, `cash_rounding_method`, `locked_keys`), `source_note`, `tax_categories` (`code`, `name`, `kind`, `source_note`) and `tax_rates` (`category_code`, `valid_from`, `valid_to`, `rate`, `source_note`). Decimals are strings (`"0.190000"`), never JSON numbers. `profile_code` is the country code of the model (assumption, OQ-C13: the model has no separate profile code). A JSON Schema file `contracts/country-profile/country-profile.v1.schema.json` validates the format and is the contract with whoever produces the files.
- **Command**: `npm run profile:load -- --file <path> [--dry-run]` (and the same function as a job entry point). Exit code 0 for `LOADED` and `UNCHANGED`, non-zero for a rejection. Output is a report with outcome, counts and reasons, never connection strings.
- **Idempotency**: the key is `(profile_code, profile_version)`. The checksum is SHA-256 over the canonical form (keys sorted, no whitespace, so formatting does not matter). Same key and same checksum gives `UNCHANGED` and no write. Same key and a different checksum gives `PROFILE_VERSION_CONFLICT`: a loaded version is immutable. A new version must be greater than the highest loaded version of the country and its `valid_from` must be later, otherwise `VERSION_OUT_OF_ORDER`.
- **Rejection**: the whole file is validated before any write. Rejected with a list of all findings: schema violations, unknown enum values, `currency_minor_digits` outside 0 to 4, a rate as a number, a negative rate, a rate for an unknown category, duplicate category codes, overlapping periods for one category, `valid_to` not after `valid_from`, a missing `source_note`, a file larger than the limit (1 MiB, assumption).
- **Atomic**: profile, categories and rates are written in one transaction. Any error rolls back all of it, and the failure leaves no partial profile.
- **Dry-run**: runs every check and prints the outcome it would have, including `UNCHANGED` and the conflict, and writes nothing, including no audit entry.
- **Audit**: platform table `country_profile_load` (`id`, `profile_code`, `profile_version`, `checksum`, `file_name`, `outcome` `LOADED`, `UNCHANGED` or `REJECTED`, `reason_codes`, `loaded_by` from the environment variable `LOADED_BY` or the OS user, `loaded_at`). Append-only. The entry is written in the same transaction as a successful load, and in its own transaction for `UNCHANGED` and `REJECTED`, so a rolled-back load still leaves its rejection entry. Whether increment 1.6 absorbs this table is OQ-C12.
- **Role**: the loader connects as its own database role `maestra_loader` (working name, created in the per-repo role bootstrap) with `INSERT` and `SELECT` on `country_profile`, `tax_category`, `tax_rate` and `country_profile_load`, and no `UPDATE` or `DELETE`. Tenant roles keep `SELECT` only.
- **Test fixtures**: `test/fixtures/country-profiles/CL-v1.json` and `MX-v1.json` use this format. Values come from the example profiles of Document 4 sections B11.1 and B11.3 (Chile: CLP, 0 minor digits, `STANDARD` 0.190000, `EXEMPT`; Mexico: MXN, 2 minor digits, `STANDARD` 0.160000), all tagged `UNCONFIRMED` in `source_note` except the Mexico 16 percent rate, tagged `S-MEX-05`. Tests, the integration setup and the curl steps load these fixtures through the same loader. A fixture is never a default for production.

### D9. Attributes

- `attribute_definition` as B3.10. `code`, `applies_to`, `data_type`, `is_variation_axis` immutable; `name`, `options` (additions only), `requirement`, `pos_visible`, `display_order` editable.
- `attributes` documents on product, variant, presentation are validated on save: unknown keys rejected; types per `data_type`; `NUMBER` values are decimal strings (never JSON numbers) with scale at most that of `number_uom_id`; `OPTION` values from `options`; `MANDATORY` keys required. A new `MANDATORY` definition does not retroactively invalidate stored rows; they are validated when next saved (assumption OQ-C8).
- Storage is a structured document column (option X-B of A10.1), `jsonb` in PostgreSQL.

### D10. API conventions

- Base path `/v1`, JSON. Success `{ data, message }`, errors `{ message, code, details? }` per `docs/backend-standards.md`.
- Status mapping: 400 malformed or wrong type (including a JSON number where a decimal string is required, `DECIMAL_MUST_BE_STRING`); 401, 403; 404 not found and any cross-tenant id; 409 uniqueness conflict or `VERSION_CONFLICT`; 422 domain rule violation (V1 to V5, tax, attributes) with a specific `code`.
- Optimistic concurrency: reads return `rowVersion`; updates and retires require `If-Match: <rowVersion>`; a mismatch gives 409 `VERSION_CONFLICT`. A missing header gives 428 `PRECONDITION_REQUIRED`.
- Tenant from the token claim only (K2 stub in tests). Scopes `catalogue:read` and `catalogue:write` are working names (OQ-D4-23, OQ-C9).
- Decimals out: quantities with exactly 6 fractional digits, factors with 9, as strings.
- Pagination: keyset cursor, `limit` default 50, maximum 200 (assumption).
- Endpoints: see the admin API spec.

### D11. Write hook port

`MutationObserver.record({ tenantId, entityType, entityId, operation, before, after, actor, correlationId, source })` is called once per changed row inside the mutation transaction. The default is a no-op. Increment 1.6 plugs in audit, 1.7 the change feed. Tests assert the call count and payload with a spy. This change does not create audit or feed tables.

### D12. Where each invariant is enforced

| Invariant | Library | Service | Database |
|---|---|---|---|
| V1 | `checkCatalogueInvariants` | Transaction on create and retire | At most one default variant per product (partial unique) |
| V2 | `checkBaseQuantity` | On presentation create | `CHECK (base_quantity > 0)`, scale 6 column |
| V3 | `checkLabel` | On presentation create | none (needs unit rows) |
| V4 | `checkMinIncrement` | On presentation create | none |
| V5 | none | Rejects edits with 422 `IMMUTABLE_FIELD` | Immutability triggers |
| V11 | none | Tax assignment save | none (platform table, B3.4) |

## Relation to legacy changes

The legacy changes `tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation` and `pos-punto-de-venta` are archived and the platform is built from zero. This change builds a new catalogue in a new repository and database with no shared tables or code, and does not edit the archived changes. Importing product data from any older system would be increment 1.8, which is not in the MVP.

## Risks

| Risk | Mitigation |
|---|---|
| Unit drift (R3) | V1 to V5 in three layers, vectors, mandatory scenarios |
| Own decimal type contains a bug | Table-driven and property tests against `BigInt` reference implementation; vectors reviewed; fallback to `decimal.js` behind the same API |
| `nextRowVersion` hotspot on writes | Measured; catalogue writes are low volume (admin edits) |
| Fixture tax values mistaken for facts | `source_note` tags in every file and row, fixtures only under `test/fixtures/`, spec statements tagged UNCONFIRMED, no Liquibase seed of tax data |
| A bad profile file corrupts reference data | Validate everything first, one transaction, immutable versions, checksum, dry-run, audit |
| Cross-agent overlap on `country_profile` tables | This change creates them; price-engine and later changes must reuse them (note to the orchestrator) |

## Open questions

| Id | Question | Default used here |
|---|---|---|
| OQ-C1 | Where is the domain library published and how does the POS repository consume it (private registry, git dependency, copy)? | Workspace package in `CC_SUIT_MAESTRA`, versioned, consumed later |
| OQ-C2 | Own BigInt decimal or `decimal.js`; minimum runtime support for BigInt on terminals | Own type; support assumed, UNCONFIRMED |
| OQ-C3 | Template unit set and scales for volume, length, area | g, kg, ml, l, unit |
| OQ-C4 | Fixed presentations: whole counts only? Can a retired presentation be reactivated? | Whole counts only. No reactivation |
| OQ-C5 | May an unused unit be edited before first use (B3.3 versus V5)? | No, immutable always |
| OQ-C6 | Normalisation of `variation_key` and case sensitivity of codes | As D6; codes compared exactly after trimming |
| OQ-C7 | Category depth limit; whether `is_stocked` should be frozen | Depth 5; editable |
| OQ-C8 | Tenant-made mandatory core fields (A10); backfill when a mandatory attribute is added | Not built; no backfill |
| OQ-C9 | Admin UI for the catalogue: the change `pos-master-catalogue-web` (written 2026-12-03, decisions round 6). Its open question OQ-CW1 asks which tenant role maps to the catalogue permissions. Also scope and role names (OQ-D4-23) | No UI; scopes `catalogue:read`, `catalogue:write` |
| OQ-C10 (decided) | Source of country profile, tax category and rate data | A file loaded by the loader of D8a. Decision of round 4 |
| OQ-C12 | How consumers get profile content from the admin unit (K1 version events carry only the version, the admin unit pins a profile code and version); whether increment 1.6 absorbs `country_profile_load` | The loader is the only path. Open |
| OQ-C13 | File format (JSON assumed), profile code equal to country code, file size limit | As D8a |
| OQ-D4-6 | Stacking of taxes (UNCONFIRMED both countries) | One category per product and country |
| OQ-D4-13 | Tenant-defined units | Yes, from a platform template |
