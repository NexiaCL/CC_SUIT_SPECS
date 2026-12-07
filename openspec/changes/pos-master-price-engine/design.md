## Context

Source documents (accepted 2026-12-01): `docs/pos-platform/03-phase1-product-master-data-model.md` (A6, B3.7, B5, B7 V6 V7 V9 V12, B9.1 to B9.3, B12, B13.2) and `docs/pos-platform/04-roadmap.md` section 5.1, increment 1.4. Binding decisions (`factory/jobs/003-pos-platform-discovery/answers.md`): the product master is its own SaaS unit in `CC_SUIT_MAESTRA`; Option C of job 002 (own price model, SAP as an adapter) is accepted; PostgreSQL with forced RLS (ADR-001); Liquibase; Node.js and TypeScript; Chile first, nothing Chile-specific in the model (currency, tax rate, rounding come from the country profile).

The same function runs in the cloud, on a branch server and on a terminal offline (technical architecture section 5.3), so it is a pure function over a snapshot of rows. Money is `DECIMAL(19,4)`, quantities `DECIMAL(18,6)`, rates `DECIMAL(9,6)`. Amounts cross the API as strings.

Prerequisites on `main` of `CC_SUIT_MAESTRA` (verified at Step 0, not built here): `store_ref` (1.1), `presentation`, `product_tax_assignment`, platform `country_profile`, `tax_category`, `tax_rate` (1.2, assumption A1), the per-tenant `row_version` counter, the domain library package and decimal helper, the `PriceQuotePort` interface from `pos-master-barcodes`.

The prerequisites are specified by the sibling changes `pos-master-tenant-store-registry` (1.1), `pos-master-catalog-core` (1.2), `pos-master-barcodes` (1.3) and, for the audit port, `pos-master-audit` (1.6). Names there win over names assumed here.

## Goals / Non-Goals

**Goals**
- Store price lists, assignments, versioned entries with tiers and time-boxed overrides, with V6, V7, V9, V12 and append-only history enforced by the database.
- One pure function `resolvePrice` that follows B9.1 and returns every identifier needed by the sale line (C5).
- The worked example B9.2 as a table-driven test, with every step asserted, and the Mexico example B9.3 through the same code.
- Conformance vectors that any runtime must reproduce byte for byte.

**Non-Goals**
- Promotion campaigns and their management (F4). An override is the only promotion data.
- Stacking of overrides (OQ-D4-21), customer records, channel scope, cost.
- Manual discounts and cashier price changes (step 9 is POS logic). The library exposes the exact unit price so the POS can apply them.
- Snapshot, delta, price horizon and tombstone retention (increment 1.7), audit log storage (1.6), UI.
- Executing the branch-server and terminal pipelines (Phase 2). Phase 1 proves portability with bundles.

## Decisions

### D1. Snapshot in, quote out, no clock
`resolvePrice(input, snapshot, options)` receives the sale instant `t` as an ISO 8601 UTC string, the master version held by the terminal, and an immutable `PricingSnapshot` (profile versions, tax assignments and rates, lists, assignments, entries, overrides). It returns a typed result. It reads no clock and does no IO. The same function backs the `PriceQuotePort` of increment 1.3 through an adapter that returns `{ unitPrice, lineAmount }`.

### D2. Result union
`RESOLVED` (a `PriceQuote`) or `NO_PRICE`, `NO_PROFILE`, `NO_TAX_CATEGORY`, `NO_TAX_RATE`, `TAX_STACKING_UNSUPPORTED`. A quote carries: profile country and version, candidate list ids in order, chosen list id, `price_entry` version row id and tier, override id and version (or none), tax category code and rate, tax mode, exact unit price, exact line amount, exact gross, net and tax, rounded gross, net and tax when the rounding point is `LINE`, and the master version. Nothing is rounded before step 7 (B9.1 step 5).

### D3. Version in force
For one logical price (`entry_key`), the row in force at `t` is the one with the greatest `valid_from` not after `t`, then the greatest `version_no`. If that row has `is_active` false (a withdrawn version) or `valid_to` not after `t`, the entry yields no price. A withdrawn version therefore does not fall back to an older active version. B9.1 step 3 lists the conditions without an order. This reading is assumption A2 (OQ-P2). Overrides use the same rule per `override_key`, followed by the check `t` before `valid_to`.

### D4. Tiers are separate entry keys
A tier is a price entry with its own `min_quantity` and therefore its own `entry_key`. All versions of one `entry_key` share the same list, presentation and `min_quantity`. A change of `min_quantity` is a new entry (assumption A3). The tier chosen for quantity `q` is the one with the greatest `min_quantity` not above `q`. A list with no tier for `q` is skipped and the next candidate list is tried (B9.1 step 3).

### D5. Candidate lists also match the store country
B9.1 step 2 does not filter by country. A tenant with one default list per country (OQ-D4-22) would otherwise offer the tenant list of another country to every store. The function keeps only lists whose `country_code` equals the country of the store (assumption A4). Terminal and segment scopes have no country of their own and are filtered the same way.

### D6. Tenant lock
If any in-force tenant assignment has `is_locked`, the candidates are exactly the locked tenant assignments, ordered by priority, latest `valid_from`, `id` (several locked lists are allowed, assumption A5). At write time an assignment of a lower scope is rejected with 409 `TENANT_LOCK_ACTIVE` and recorded as a rejected change through the audit port (B3.7 note, B12 lock example). The library still ignores lower scopes under a lock, so an old row cannot bypass it.

### D7. Override selection
One override only. Order: scope specificity (terminal, segment, store, tenant), lower `priority`, latest `valid_from`, `id`. An override with `price_list_id` set applies only if it equals the chosen list. `min_quantity` must not be above `q`. Types: `FIXED_PRICE` replaces, `PERCENT_OFF` multiplies by one minus percent over 100, `AMOUNT_OFF` subtracts with floor 0. The override value uses the tax mode of the chosen list.

### D8. Tax and rounding
Tax assignment of the product for the country in force at `t`, store override category first (input from the store setting, optional), then the rate in force at `t`. Exempt and zero-rate categories have rate 0. More than one active category per product and country is not supported (OQ-D4-6, default: one category) and returns `TAX_STACKING_UNSUPPORTED`. Inclusive: the line amount is the gross, net is the rounded gross divided by one plus rate and tax is the difference. Exclusive: the line amount is the net, tax is net times rate, gross is the sum. One rounding step at the profile point and method (`HALF_UP`, `HALF_EVEN`, `UP`, `DOWN`) to the profile minor digits.

### D9. Net and tax split rule is a library strategy
OQ-D4-15 is open. The default is "net rounded, tax by difference" for inclusive lists and "net and tax each rounded, gross as their sum" for exclusive lists at `LINE`. `country_profile` has no column for the rule, so the library takes it as an option with this default. A profile column is added when the question is answered (the profile is owned by the platform admin unit).

### D10. Document rounding is grouped by tax category
At rounding point `DOCUMENT`, `totalise` sums the exact values per tax category and rate, rounds the group gross (inclusive) or group net and tax (exclusive) once, derives the rest with D9, and sums the groups (assumption A6, labelled UNCONFIRMED, OQ-D4-15). At `LINE` it sums the rounded lines. Cash rounding (step 8) is a separate function applied to the document total with the cash step and method of the profile.

### D11. Append-only by privilege and by trigger
`price_entry` and `price_override` have no UPDATE or DELETE grant for the application role, and a `BEFORE UPDATE OR DELETE` trigger raises an exception for every role including the owner. A correction is a new row with the same `valid_from` and a higher `version_no` (B3.7). `price_list`, `price_list_assignment` and `customer_segment` are mutable with `row_version`.

### D12. Publish of a default list
B9 and V7 say "fails publish" and the model has no publish state. This change adds a nullable `published_at` to `price_list` (deviation from B3.7, assumption A7, OQ-P3). `POST /price-lists/{id}/publish` runs the V7 check for the tenant default list and stamps `published_at` on success. Increment 1.7 serves only published lists. A list that is not a tenant default can be published without the check. One active default per tenant and country is enforced by a `default_slot` column (1 when default and active, empty otherwise), the same device as `active_slot` of barcodes (B2.4).

### D13. List attributes freeze with the first entry
`country_code`, `currency_code` and `tax_mode` of a list cannot change once it has an entry (assumption A8). Changing the interpretation of existing prices would silently change every amount.

### D14. Time is UTC
All instants are UTC. Windows in the worked example ("Saturday 00:00 to Sunday 23:59:59") are stored as UTC instants and `valid_to` is exclusive, so the example is stored with `valid_to` `2026-12-07T00:00:00Z`. The store time zone is not modelled (OQ-P4).

### D15. Portability proof
`conformance/price.vectors.json` holds input, snapshot reference and expected output per scenario. The runner executes (a) the TypeScript source under Node (cloud build), (b) the compiled bundle used by branch servers, (c) a browser-target bundle executed in a `node:vm` context without Node globals, as a proxy for the terminal runtime. The real branch-server and terminal pipelines run the same file in Phase 2. Decimal values are strings, amounts compared as strings with the profile scale.

### Data model summary (B3.7)
Tables `customer_segment`, `price_list` (+ `published_at`, `default_slot`), `price_list_assignment`, `price_entry`, `price_override`. `tenant_id` is first in every key, unique constraint, index and FK. Indexes I9, I10, I11, I12 of B5. Terminal id scope is polymorphic and has no FK (B3.7). Forced RLS on all five tables.

## Relation to legacy changes

The legacy changes `tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation` and `pos-punto-de-venta` are archived (decision round 4 of `answers.md`, 2026-12-03, under `openspec/changes/archive/2026-12-03-*`) and the platform is built from zero. This change does not edit them and shares no table, API or code with the old suite.

## Risks / Trade-offs

- [Precedence misunderstood, wrong price at the till (R4)] → B9.1 is the specification, B9.2 and the extra scenarios are table-driven tests, vectors are hand-written from the documents, not generated.
- [Rounding point differences between runtimes] → one library, decimal arithmetic only, conformance vectors in three bundles.
- [Segment outranks store is a default, not a decision (OQ-D4-17)] → precedence is a single ordered list constant with its own test, so a different answer changes one line and one vector.
- [Net and tax split and document grouping are design proposals (OQ-D4-15)] → tagged UNCONFIRMED, strategy option, tests name the rule.
- [A tenant default list that misses a sellable presentation] → V7 on publish, with the missing presentations listed.
- [Fall-through hides a missing specific price] → the quote lists the candidate lists and the chosen list so a report can show the fall-through.
- [Future-dated prices] → stored on write, used only from `valid_from`, never retroactively because rows are never edited.
- [Terminal id cannot be validated] → the registry of terminals lives in the POS unit (C9). Format check only in this increment.

## Migration Plan

1. Liquibase changelogs in this order: `customer_segment`, `price_list`, `price_list_assignment`, `price_entry`, `price_override`, triggers, RLS policies and grants. Each changeset has an id, an author and a rollback block. The migration role runs them, not the application role.
2. Tables are new, so rollback drops them. No data migration from the legacy suite and no seed prices.
3. The publish column and the append-only triggers are part of the table changesets, so there is no intermediate state without them.

## Open Questions

- OQ-D4-15: the net and tax splitting rule per country (D9, D10). Default as in D9.
- OQ-D4-17: should a segment outrank the store. Default: yes.
- OQ-D4-21: stacking of overrides. Default: no.
- OQ-D4-22: one default list per country and tenant (D5, D12).
- OQ-D4-6: stacking of taxes. Default: one category.
- OQ-D4-23: roles allowed to change prices (permission names `price.read`, `price.write`, `price.publish` are assumptions).
- OQ-D4-24: retention of price versions on terminals (increment 1.7).
- OQ-P1: is the store tax category override (`variant_store_setting`) built before this increment. If not, the library input is simply absent and the test uses a fixture.
- OQ-P2: order of the version-in-force conditions (D3).
- OQ-P3: publish state of a price list (D12).
- OQ-P4: time zone of validity windows and the boundary of the worked example (`23:59:59` versus an exclusive end, D14).
- OQ-P5: terminal id existence check (registry in the POS unit).
- OQ-P6: the cash rounding step is empty in the Chile profile example (UNCONFIRMED). Tests use an illustrative step of 10.
- OQ-P7: country profile column for the split rule (D9).
- OQ-P9: B3.12 requires a reason in the audit entry for price actions, while `price_entry.reason_code` is nullable. The audit port receives the reason code when present and the API does not require it until answered.

## Assumptions (not facts)

A1 platform reference tables exist from 1.2. A2 version-in-force order. A3 tier = own entry key. A4 candidate lists filtered by store country. A5 several locked lists allowed. A6 document rounding grouped by tax category. A7 `published_at`. A8 freeze of list attributes. A9 the Chile rate 0.19, 0 minor digits, `LINE`, `HALF_UP` and inclusive mode are the illustrative profile of B11 and are UNCONFIRMED [U]; the Mexico values of B9.3 are likewise illustrative. A10 permissions `price.read`, `price.write`, `price.publish`. A11 error envelope of the repository from `pos-platform-dev-environment`. A12 the diagnostic quote endpoint is not in the roadmap row of 1.4 and can be dropped without changing another requirement.
