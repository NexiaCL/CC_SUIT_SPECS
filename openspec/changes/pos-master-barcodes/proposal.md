## Why

A POS terminal must turn a scanned string into exactly one sellable presentation, offline, with no ambiguity. The product master (increment 1.2) has presentations but no way to identify them. Phase 1 increment 1.3 of `docs/pos-platform/04-roadmap.md` adds the barcode registry and the resolution algorithm B8.4 of `docs/pos-platform/03-phase1-product-master-data-model.md`. Later increments depend on it: the price engine (1.4) and the terminal sync contract (1.7).

## What Changes

- **Target repo and agent**: `../CC_SUIT_MAESTRA` (product master unit), domain agent `cc-maestra-agent`.
- **Depends on**: `pos-platform-dev-environment` (repo scaffold, Liquibase, test harness), increments 1.1 and 1.2 of the product master (store replica `store_ref`, `unit_of_measure`, `product`, `variant`, `presentation`, per-tenant `row_version` counter). These are prerequisites to verify at Step 0 of `tasks.md`, not work of this change.
- **Barcode registry** (tenant-scoped, PostgreSQL, Liquibase, forced RLS): all symbologies of the brief (EAN-8, EAN-13, UPC-A, UPC-E, ITF-14, GS1-128, GS1 DataBar), internal codes and scale item codes. Uniqueness BC-1 per tenant on active rows, idempotent re-registration (BC-2), conflict on another presentation (BC-3), retire instead of delete, cooling-off before a retired code can be reassigned (BC-4), GTIN-14 storage for GS1 symbologies (BC-5, BC-6).
- **Scale patterns**: configurable per tenant and per store. A pattern reads an item code and an embedded weight or price from a 12 or 13 digit string. Overlap warning against exact codes.
- **Prefix rules**: platform table `barcode_prefix_rule` (restricted circulation, publication, coupon) used at registration and at resolution.
- **Domain library (pure, no IO)**: check digit, GTIN-14 normalisation, UPC-E expansion, GS1 application identifier 01 reading, prefix classification, scale pattern reading, and the resolution algorithm B8.4 as one pure function. Conformance vectors are a deliverable, because the same library runs later on branch servers and terminals.
- **Master admin API** (REST, for the future Angular catalogue UI and for curl verification): register, list, retire barcodes; manage scale patterns and tenant barcode settings; a diagnostic dry-run of the resolution.
- **Verification gate**: the GS1 rules in B8 are UNCONFIRMED (OQ-D4-16). `tasks.md` section 1 verifies them against the GS1 General Specifications and records the source in `docs/pos-platform/sources.md` BEFORE any check digit, normalisation or prefix-rule code is written.
- Not in this change (the "must not do" list of Part B section 16.2 and the roadmap): no stock balances, no supplier or purchase tables, no promotion campaigns, no customer table, no admin UI, no change feed or snapshot (1.7), no audit log store (1.6), no price computation (1.4), no ingestion of unknown-code events (they are produced by the library and consumed in Phase 2).

## Capabilities

### New Capabilities
- `barcode-registry`: registration, types, per-tenant uniqueness, idempotency, conflict, retirement, cooling-off, primary barcode, tenant settings, tenant isolation.
- `gtin-validation`: check digit, GTIN-14 normalisation, UPC-E expansion, GS1 AI 01 reading, prefix classification. All statements UNCONFIRMED until the verification gate passes.
- `barcode-scale-patterns`: pattern configuration and validation, overlap warnings, reading an embedded weight or price.
- `barcode-resolution`: the pure resolution function B8.4, its result codes, unknown-code events, offline and determinism guarantees, conformance vectors.

### Modified Capabilities
(none: this repository has no existing specs for the product master)

## Impact

- **CC_SUIT_MAESTRA**: new domain library modules (`barcode/*`), new Liquibase changelogs (tables `barcode`, `barcode_scale_pattern`, `tenant_barcode_setting`, platform table `barcode_prefix_rule`), new admin API handlers, OpenAPI fragment, conformance vectors.
- **Contracts**: adds the barcode, scale pattern and prefix rule rows that contract K4 will carry in increment 1.7. Defines the shape of the unknown-code event of contract C8 (producer side in the library, consumption is Phase 2).
- **CC_SUIT_SPECS**: one documentation edit, performed by task 1.4 when it is implemented: add the GS1 General Specifications to `docs/pos-platform/sources.md`. No other file outside `openspec/changes/pos-master-barcodes/` is touched by this change.
- **Legacy**: the legacy changes are archived and the platform is built from zero (see design.md).
