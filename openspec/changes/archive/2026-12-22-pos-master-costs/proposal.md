# POS Master: Costs (increment 1.5)

## Why

The product master of the POS platform must hold the cost of each variant so that future modules
(inventory, purchasing, profitability) have one source of cost data, and so that margin data never
reaches a lane. Document 4 (`docs/pos-platform/03-phase1-product-master-data-model.md`, accepted)
defines the cost entities (B3.8) and the cost rules CR-1 to CR-11 (B10). The roadmap
(`docs/pos-platform/04-roadmap.md`, section 5.1) lists this as increment 1.5.

The weighted average needs the quantity on hand, which the product master does not own. This change
therefore **stores and records** cost data and delivers the cost arithmetic as a pure function that
the future inventory module will reuse. It does not compute averages from stock.

## What Changes

- **Target repo**: `../CC_SUIT_MAESTRA` (factory name `cc-suit-maestra`). **Domain agent**: `cc-maestra-agent`.
- **Depends on**: increment 1.2 (product, variant, presentation, unit of measure, immutability rules
  V1 to V5). Transitively 1.0 and 1.1 (tenant partition, `store_ref`). Sibling change for 1.2 is
  `pos-master-catalog-core` (owned by another agent, still empty when this was written).
- New tables `cost_record`, `cost_event` (append-only), `supplier_ref`, `variant_supplier`, each with
  `tenant_id`, forced RLS and a Liquibase changelog.
- Pure cost functions in the domain library: receipt cost per base unit (CR-1), weighted average
  (CR-3, CR-4), cost per presentation (CR-9). Exact intermediates, one rounding, half up, 6 digits.
- Manual and import cost entry (`MANUAL`, `IMPORT`) and `CORRECTION` events with permission and
  reason (CR-7). Each manual change writes an audit entry through the audit port (see Relation to
  other changes in `design.md`).
- Costing scope setting per tenant (`STORE` default, or `TENANT`) (OQ-D4-5, CR-11).
- Minimal supplier reference (`supplier_ref`, `variant_supplier`, one preferred supplier per
  variant). There is no supplier module, no purchase documents and no supplier API beyond reference
  maintenance.
- Cost data is excluded from every terminal-facing output (C6, CR-10).

### Out of scope (Document 4, B16.2 "what Phase 1 must not do")

Stock balances; goods receipt; purchase orders; supplier management beyond the reference; computing
the average from stock; FIFO or standard cost (enum values exist, behaviour does not); landed costs;
margin rules (CR-8); any cost admin UI (not in this change, see OQ-C8); the change feed
itself (increment 1.7); the audit store itself (increment 1.6).

## Capabilities

### New Capabilities
- `cost-records`: current cost state per variant and scope, append-only cost events, manual and import entry, corrections, non-negativity, C6 exclusion.
- `cost-calculation`: pure functions for CR-1, CR-3, CR-4, CR-5, CR-6, CR-9, with the worked examples.
- `costing-scope`: tenant setting `STORE` or `TENANT` and the rule on changing it (CR-11).
- `supplier-reference`: `supplier_ref`, `variant_supplier`, preferred supplier, no supplier module.

### Modified Capabilities
None.

## Impact

- Repo `../CC_SUIT_MAESTRA` only: new Liquibase changelogs, domain library functions, handlers, tests.
- Shared contracts: none changed. Cost tables are declared **not downloadable** to terminals, which
  feeds the C6 test of increment 1.7 (`pos-master-terminal-feed`).
- Reads and writes `audit_log` through a port whose implementation is increment 1.6
  (`pos-master-audit`).
