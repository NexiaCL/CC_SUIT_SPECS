## Context

Source documents (accepted by the user on 2026-12-01, see `factory/jobs/003-pos-platform-discovery/answers.md`): `docs/pos-platform/03-phase1-product-master-data-model.md` (A5, B3.6, B7, B8, B11, B12, B21 checks) and `docs/pos-platform/04-roadmap.md` section 5.1, increment 1.3. Binding decisions: the product master is its own SaaS unit in a separate repo (`CC_SUIT_MAESTRA`), PostgreSQL with forced row-level security (ADR-001), Liquibase for every schema change, Node.js and TypeScript, AWS as cloud, English only, Chile first but nothing Chile-specific in the model.

The resolution algorithm must run on the terminal against a local replica with no connection (B8.4). It must therefore live in the pure domain library that later also runs on branch servers and in the cloud (ADR-002, section 5.3 of the technical architecture). The master database and API are the system of record for the rows the algorithm reads.

Prerequisites on `main` of `CC_SUIT_MAESTRA` (verified at Step 0 of `tasks.md`, not built here): repository scaffold and Liquibase setup (`pos-platform-dev-environment`), `store_ref` (1.1), `unit_of_measure`, `product`, `variant`, `presentation`, per-tenant `row_version` counter, request tenant context and RLS test harness (1.2). The domain library package location is set by `pos-platform-dev-environment`. This design writes it as `packages/domain` for readability (assumption A1).

The prerequisites are specified by the sibling changes `pos-master-tenant-store-registry` (1.1), `pos-master-catalog-core` (1.2) and, for the audit port, `pos-master-audit` (1.6). Names there win over names assumed here.

## Goals / Non-Goals

**Goals**
- Register, retire and list barcodes of every type of the brief with the uniqueness rules BC-1 to BC-6 enforced by the database.
- One pure function `resolveBarcode(input, replica, settings)` implementing B8.4, tested against the worked examples with concrete numbers.
- Scale patterns read weight or price from a label (B8.5).
- Conformance vectors for the library (check digit, normalisation, resolution) as a versioned file.
- GS1 rules verified against the GS1 General Specifications before they are implemented.

**Non-Goals**
- Terminal-side storage, snapshot, delta and tombstones of barcodes (increment 1.7).
- Computing a price (increment 1.4). Resolution only calls a price port.
- Audit log storage (increment 1.6). This change calls an `AuditPort`.
- Receiving or storing unknown-code events from terminals (Phase 2). The library only produces the event object.
- An admin UI. The Angular catalogue UI is the change `pos-master-catalogue-web`; its Barcodes section is added after this change.
- Registering GS1-128 or DataBar application identifiers other than 01 (BC-6).

## Decisions

### D1. Resolution is one pure function over a read-only replica port
`resolveBarcode(input, replica, settings, options)` has no IO and no clock. `replica` is a synchronous read interface (`findActiveBarcode`, `findRetiredBarcode`, `listScalePatterns`, `getPresentationContext`, `getPrefixRules`, `getUnitFactors`). The test adapter is in-memory. The terminal adapter (Phase 2) reads SQLite. The master adapter reads PostgreSQL for the diagnostic endpoint. Synchronous reads keep the function deterministic and testable without mocks of time or network. Alternative rejected: an async port. It would force every caller to be async and tempts network calls.

### D2. Results are a discriminated union, never exceptions
`status` is `RESOLVED` or one of `EMPTY`, `BAD_CHECK_DIGIT`, `UNKNOWN_SCALE_ITEM`, `RETIRED_CODE`, `NOT_A_PRODUCT`, `UNKNOWN_CODE`, `NOT_SOLD_HERE`, `NO_PRICE` (B8.4). Side effects are returned as data in `events` (the unknown-code event of contract C8). The caller publishes them.

### D3. Price access through a port, supplied by increment 1.4
Step 11 needs "a price exists" and the price pattern (B8.5) needs the unit price. Increment 1.4 depends on this one, so 1.3 defines the port `PriceQuotePort.quote(presentationId, quantity)` returning `{ unitPrice, lineAmount } | null`, and tests use a stub. The port is optional: when absent, the `NO_PRICE` check is skipped and a price pattern fails with a configuration error. Wiring to the real engine: increment 1.4 supplies `createPriceQuotePort` (the port type lives in `pricing/price-quote-port.ts` and the barcode module re-exports it). The diagnostic endpoint of this change builds that real adapter from the database snapshot when the request has a store, and the unit tests and conformance vectors keep the stub `createPriceStub`. Alternative rejected: build a minimal price lookup here. It would duplicate the 1.4 algorithm.

### D4. Rounding and unit conversion reuse the decimal type of increment 1.2
All quantities and amounts are exact decimals, never binary floating point (A4.3). The embedded weight is converted with the unit factors (B8.5). The weight is rounded half up to the base-unit scale only if it has more digits than the scale. The derived quantity of a price pattern is rounded half up to the base-unit scale (B8.5). Assumption A2: the decimal helper of 1.2 is reused. If 1.2 did not create one, task 2.2 adds it to the shared library (and 1.4 reuses it).

### D5. Exact lookup also tries the INTERNAL namespace for digit-only strings
B8.4 step 7 searches namespace `GTIN` or `INTERNAL`. A digit-only string is classified as a GTIN candidate at step 2, so a numeric tenant code such as `2000123099996` would never be searched in `INTERNAL`. Assumption A3 (to confirm, OQ-B1): for a GTIN candidate, step 7 searches `GTIN` with the 14-digit form first, then `INTERNAL` with the sanitised text (trimmed, upper case). Without it the roadmap test "an exact registered code that starts with the scale prefix is found before the pattern" cannot pass for an `INTERNAL` code.

### D6. Check-digit policy applies before the lookup, also for numeric internal codes
B8.4 step 5 fails a bad check digit under `STRICT` before any lookup. A numeric internal code with an invalid check digit is then unreachable under `STRICT`. This is the documented order and the change keeps it (OQ-B1 lists the alternative: try `INTERNAL` first).

### D7. Two enforcement layers for uniqueness
BC-1 is a database unique constraint on (`tenant_id`, `code_namespace`, `normalized_code`, `scope_key`, `active_slot`). It works with PostgreSQL and any engine because `active_slot` is empty for retired rows (B2.4, B3.6). The application checks BC-2 and BC-3 first for good error messages and the constraint is the last wall. A concurrency test proves that two simultaneous registrations of one code create one row.

### D8. Tenant barcode settings are a small tenant table
`barcode.check_digit_policy` (`STRICT` default), `barcode.reuse_cooling_days` (0 default) and `barcode.retired_sale_policy` (`BLOCK` default, or `ASK_SUPERVISOR`) of B12 live in `tenant_barcode_setting` (one row per tenant). The generic configuration inheritance (platform, country profile, tenant, store, terminal, locks) belongs to the configuration capability, which no increment of Phase 1 builds. Store-level override of `retired_sale_policy` and `price.embedded_price_policy` is therefore not implemented here (OQ-B4). The resolver takes the already resolved settings as an input, so a later configuration service plugs in without changing the library.

### D9. Reassignment is a registration with a reason
A retired code assigned to another presentation uses the normal register call. The service detects the retired row, applies the cooling-off check (BC-4), requires the permission `barcode.reassign` and a reason, and writes an audit entry through `AuditPort`. Same-presentation reuse of a retired code creates a new active row immediately (assumption A4, OQ-B5). The permission name is an assumption until OQ-D4-23 is answered.

### D10. Prefix rules are platform data and the library takes them as input
`barcode_prefix_rule` is a platform table with no `tenant_id` (B3.1). It is readable but not writable by the tenant application role. The seed rows are the table of B8.3 and are only inserted after the GS1 verification gate (task 1.x), with corrections if the verification finds any. Selection rule: the longest matching prefix among rules whose length range contains the code length. No match gives `STANDARD_GTIN` with action `ACCEPT`. Prefix rules are evaluated on the 13-digit form (the GTIN-14 without its leading zero). A GTIN-14 with a non-zero indicator digit is classified `STANDARD_GTIN` (assumption A5, UNCONFIRMED, part of the gate).

### D11. Intent flag for returns
C4 says a retired record stays resolvable for returns, and step 11 says an inactive presentation gives `NOT_SOLD_HERE`. The input carries `intent` (`SALE` default, `RETURN`). With `RETURN` the step 11 activity and sellability checks are skipped and the result carries the entity statuses. Assumption A6, to confirm with the POS unit (OQ-B3).

### D12. Integration surface
The admin API is REST with JSON. Decimals are strings. Errors use the repository error envelope fixed by `pos-platform-dev-environment` (assumption A7). Authorisation follows the token claims of the platform issuer (ADR-005): reading needs `barcode.read`, writing `barcode.write`, reassignment `barcode.reassign` (names are assumptions, OQ-D4-23).

### Data model summary (B3.6, no deviation except where marked)
Tables: `barcode`, `barcode_scale_pattern`, `tenant_barcode_setting` (new, D8), platform `barcode_prefix_rule`. Every tenant table has `tenant_id` first in primary key, unique constraints, indexes and foreign keys, forced RLS and a policy on the session tenant. Index I1 and I2 of B5. `row_version` is taken from the per-tenant counter of 1.2.

## Relation to legacy changes

The legacy changes `tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation` and `pos-punto-de-venta` are archived (decision round 4 of `answers.md`, 2026-12-03, under `openspec/changes/archive/2026-12-03-*`) and the platform is built from zero. This change does not edit them and shares no table, API or code with the old suite.

## Risks / Trade-offs

- [GS1 rules are recalled, not sourced] → Section 1 gate. Check digit, normalisation and prefix tasks are blocked until it closes. If a rule is corrected, artifacts are updated before code (AGENTS.md section 7).
- [Scale vendors differ (OQ-D4-19)] → Patterns are data. Only one check digit variant is supported. `value_check_digit = INCLUDED` and `value_kind = QUANTITY` are rejected with a clear error until the questions are answered.
- [A scale pattern prefix overlaps registered codes] → Exact lookup runs first (B8.4) and creation returns the list of overlaps as a warning.
- [Price pattern rounding visible to customers] → The embedded total stays authoritative. The derived quantity and the difference are returned and flagged.
- [Hash or index size on terminals] → I1 is a single composite index. Size sanity is checked in 1.9, not here.
- [Cross-tenant leaks through duplicate errors] → Uniqueness is per tenant. A conflict response never reveals another tenant. Tested.
- [Numeric internal codes behind STRICT] → Documented, OQ-B1.

## Migration Plan

1. Liquibase changelogs, each with a tag and a rollback block, run by the migration role (not the application role). Order: `barcode_prefix_rule`, `tenant_barcode_setting`, `barcode`, `barcode_scale_pattern`, RLS policies and grants.
2. The prefix rule seed is a separate changeset, applied after the gate.
3. Rollback: tables are new, so rollback drops them. No data exists before this change.
4. No data migration from the legacy suite.

## Open Questions

- OQ-D4-16 (blocking, gate in section 1): verify GS1 check digit, GTIN-14 normalisation, UPC-E expansion for all last-digit cases, restricted prefixes, AI 01.
- OQ-D4-19: scale vendors and check-digit variants. Default: one check digit.
- OQ-D4-20: cooling-off days. Default 0, proposal 180.
- OQ-D4-23: roles allowed to change barcodes and to reassign.
- OQ-B1: numeric internal codes with an invalid check digit under `STRICT` (D5, D6). Proposal: try `INTERNAL` before failing, only if the tenant opts in.
- OQ-B2: meaning of `QUANTITY` scale patterns (B3.6 lists the kind, B8.5 does not define it). Rejected at creation for now.
- OQ-B3: confirm the `intent` flag (D11) with the POS unit.
- OQ-B4: store-level override of barcode settings (floor Store in B12) and the configuration service that owns them.
- OQ-B5: same-presentation reuse of a retired code (A4) and the effect of retiring the primary barcode (the oldest active barcode of the presentation becomes primary, assumption A8).
- OQ-B7 (resolved by the gate, 2026-12-03): GS1 Release 26.0 allows number system 0 only for UPC-E. Systems 1 to 9 are rejected `UPC_E_NUMBER_SYSTEM_UNSUPPORTED`. The 8-digit UPC-E form is not in the specification: it is a rule flag (`acceptEightDigit`, env `BARCODE_RULE_UPC_E_8_DIGIT=on`), OFF by default. Prefix evaluation of a GTIN-14 with a non-zero indicator (A5) applies no rule: it stays `STANDARD_GTIN`.
- OQ-B8: Table 1-4 also lists `04` and `0000000` as company-internal restricted circulation ranges. They are not seeded (not in B8.3). Decide whether to add them.

## Assumptions (not facts)

A1 library location. A2 decimal helper from 1.2. A3 INTERNAL fallback for numeric strings. A4 same-presentation reuse. A5 prefix classification on the 13-digit form (UNCONFIRMED for GTIN-14 with a non-zero indicator: the GS1 text has no rule). A6 `intent`. A7 error envelope. A8 primary promotion. A9 `SCALE_ITEM` normalised code is the digit string as typed, leading zeros kept, and compared by string equality. A10 `raw_code` of GS1-128 and DataBar keeps only the AI 01 element (BC-6). A11 In a scale pattern the last position of the code is the GTIN check digit, so item code and value ranges end at `total_length - 1` at the latest. A12 Price pattern with a presentation whose `base_quantity` is not 1: the base quantity (embedded price divided by unit price, times `base_quantity`) is rounded half up to the base-unit scale and the quantity of presentations is derived from it; B8.5 only gives the case of base quantity 1. An empty `price_mismatch_tolerance` means 0. A13 The diagnostic dry-run endpoint is added so that patterns can be verified from the admin side and by curl. It is not listed in the roadmap row of 1.3 and can be dropped without changing any other requirement.
