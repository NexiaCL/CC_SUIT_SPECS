## Why

The product master needs its core catalogue before barcodes, prices, costs or the terminal feed can exist: units of measure, products, variants and presentations, with the base-unit rule that prevents unit drift (risk R3). The brief's three cases must work without changing that rule: butter bought per kg and sold as 250 g, a box of 12, a pack of 6. This change is roadmap increment 1.2 (`docs/pos-platform/04-roadmap.md` section 5.1). It also creates the pure domain library (exact decimal arithmetic, unit conversion, conformance vectors) that terminals and branch servers will run later, so conversion is implemented once.

## What Changes

- **Units of measure**: per-tenant units with dimension, factor to the dimension reference unit and quantity scale. A platform template seeds each new tenant (OQ-D4-13 default: tenants may add their own units).
- **Catalogue**: categories (tree), product with immutable base unit, default variant, additional variants by variation axes, retire with tombstone semantics.
- **Presentations** with immutable `base_quantity`, label checks and variable-quantity rules; invariants V1 to V5 enforced in the domain library, the service and, where possible, the database.
- **Tax assignment through the country profile**: product tax category per country with effective dates, validated against platform reference tables `country_profile`, `tax_category`, `tax_rate` (created here). Their content comes only from a country profile file loaded by a command (decision OQ-C10), never from a hard-coded seed. How consumers receive the profile content from the admin unit remains open.
- **Country profile file loader** (decision OQ-C10): a versioned file format with schema validation, a CLI and job that load one profile (country, version, categories, dated rates) idempotently keyed by profile code and version, with checksum, dry-run, audit entry, rejection of invalid or conflicting content and rollback on error. The Chile and Mexico example files are test fixtures in the same format.
- **Configurable attributes**: tenant attribute definitions and validation of the `attributes` document on product, variant and presentation.
- **Domain library** `@cc-suit/pos-domain` (workspace package, no IO, no binary floating point): exact `Decimal`, unit conversion, base-quantity derivation, invariants V2 to V4 checks, and versioned conformance vectors with the butter, box and pack cases.
- **Catalogue admin API** (REST, tenant from token): units, categories, products, variants, presentations, tax assignments, attribute definitions, and a base-quantity conversion query. Optimistic concurrency with row versions.
- **Write hook**: a `MutationObserver` port invoked for each mutation, with a no-op default, so audit (1.6) and the change feed (1.7) plug in without editing this code.
- Liquibase changelogs and cross-tenant isolation tests for every table.

Not in this change: the admin UI for the catalogue (change `pos-master-catalogue-web`), barcodes, price lists, costs, audit tables, change feed, import and SAP adapter, rounding of money, suppliers, stock, purchase documents, promotions (Document 4 section B16.2 "must not do" column).

## Capabilities

### New Capabilities
- `master-units-of-measure`: units, dimensions, factors, scales, platform template seeding, tenant units, immutability.
- `master-catalogue`: categories, product, default variant, additional variants, retire and tombstones.
- `master-presentations`: presentations, `base_quantity`, invariants V1 to V5, label and variable-quantity rules, retired presentations stay resolvable.
- `master-country-profile-loader`: the profile file format, the loader command, idempotency, checksum, dry-run, audit and rejection rules.
- `master-tax-assignment`: tax category per product and country with dates, country profile reference tables.
- `master-attributes`: attribute definitions and document validation.
- `domain-unit-conversion`: the pure library: decimal arithmetic, conversion, invariant checks, conformance vectors.
- `master-catalogue-admin-api`: the REST contract, error model, concurrency and isolation of the catalogue admin API.

### Modified Capabilities
<!-- None. -->

## Impact

- **Target repo**: `../CC_SUIT_MAESTRA` (agent `cc-maestra-agent`), branch from `main`. New package `packages/domain` plus service code. Nothing outside `openspec/changes/pos-master-catalog-core/` is touched in this specs repo.
- **Depends on**: `pos-master-tenant-store-registry` (`withTenant`, roles, RLS harness, `tenant_ref`, `nextRowVersion`, partition-created hook), `pos-platform-dev-environment` (repo scaffold, Docker, Liquibase).
- **Unblocks**: `pos-master-barcodes` (1.3), `pos-master-price-engine` (1.4), `pos-master-costs` (1.5), `pos-master-audit` (1.6), `pos-master-terminal-feed` (1.7).
- **Consumers of the library later**: POS terminal and branch server (Phase 2), via a versioned package and the conformance vectors.
- **Data**: new tenant tables `unit_of_measure`, `product_category`, `product`, `variant`, `presentation`, `product_tax_assignment`, `attribute_definition`; platform tables `unit_of_measure_template`, `country_profile`, `tax_category`, `tax_rate`, `country_profile_load` (loader audit).
