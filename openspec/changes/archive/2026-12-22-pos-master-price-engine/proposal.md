## Why

A POS terminal must show and charge the same price in the cloud, on a branch server and offline on a terminal, and the price must be explainable afterwards. Increment 1.4 of `docs/pos-platform/04-roadmap.md` delivers the price lists, the assignment precedence, versioned entries with quantity tiers, time-boxed overrides, tax handling and rounding from the country profile, and the ten-step algorithm B9.1 of `docs/pos-platform/03-phase1-product-master-data-model.md` as one pure function. Without it, the terminal sync contract (1.7) has nothing to publish and the POS cannot price a line.

## What Changes

- **Target repo and agent**: `../CC_SUIT_MAESTRA` (product master unit), domain agent `cc-maestra-agent`.
- **Depends on**: `pos-master-barcodes` (increment 1.3, defines the `PriceQuotePort` that this change implements), product master increments 1.1 and 1.2 (`store_ref`, `presentation`, `product_tax_assignment`, country profile and tax reference data, per-tenant `row_version` counter), and `pos-platform-dev-environment`. Prerequisites are verified at Step 0 of `tasks.md`.
- **Price data** (tenant-scoped, PostgreSQL, Liquibase, forced RLS): `customer_segment`, `price_list`, `price_list_assignment` (scopes terminal, customer segment, store, tenant, with priority and tenant lock), `price_entry` (append-only versions with quantity tiers and `valid_from`), `price_override` (append-only, time-boxed, required end date).
- **Rules enforced at write time**: list currency equals the country profile currency (V6), tenant default list complete on publish (V7), override end after start (V9), prices and values 0 or more (V12), append-only versions with correction by a higher `version_no`, future-dated prices that are stored now and used only from `valid_from`.
- **Domain library (pure, no IO)**: `resolvePrice` implementing B9.1 steps 1 to 7 and 10 (profile, candidate lists, base price with tiers and fall-through, one override, unit price and line amount, tax, one rounding step, record of identifiers), `totalise` for document-level rounding, `applyCashRounding` for step 8. Step 9 (manual discounts) belongs to the POS and is only an extension point. The worked example B9.2 is a table-driven test and the five cases pass step by step. The Mexico example B9.3 runs through the same code with a different profile.
- **Conformance vectors** for the price function as a deliverable: the same vectors run on the cloud build and on the bundles that branch servers and terminals will use (those two pipelines are Phase 2).
- **Master admin API** (REST) to manage segments, lists, assignments, entries, overrides, to publish a default list, and a diagnostic quote that runs the same library against the master database.
- **Not in scope**: promotion campaigns (an override is the only promotion data, `reason_code` and `source_ref` keep the hook for the future module, Part B section 16.2), customer table, cost data, channel scope, stacking of overrides (OQ-D4-21), manual discounts, sale line storage (POS), the change feed and price horizon (1.7), audit log storage (1.6), admin UI.

## Capabilities

### New Capabilities
- `price-lists`: customer segments, price lists, tax mode, currency rule V6, one tenant default per country, publish check V7.
- `price-list-assignments`: assignment of a list to a terminal, segment, store or tenant, priority, tenant lock, existence checks.
- `price-entries`: versioned, append-only prices with quantity tiers, future-dated and withdrawn versions.
- `price-overrides`: time-boxed override of a base price (fixed, percent off, amount off), append-only versions.
- `price-resolution`: the pure ten-step function, rounding, tax split, document totals, cash rounding, worked example B9.2 and B9.3, conformance vectors, diagnostic quote.

### Modified Capabilities
(none)

## Impact

- **CC_SUIT_MAESTRA**: new domain library modules (`pricing/*`), Liquibase changelogs for five tables, repositories, services, handlers, OpenAPI fragment, conformance vectors.
- **Contracts**: shapes the price rows that contract K4 carries in increment 1.7 and the sale line fields of contract C5 (list id, entry version row id, override id and version, tax category and rate, master version, exact unit price, rounded amounts).
- **CC_SUIT_SPECS**: nothing outside `openspec/changes/pos-master-price-engine/`.
- **Legacy**: the legacy changes are archived and the platform is built from zero (see design.md).
