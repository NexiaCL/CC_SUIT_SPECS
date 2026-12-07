# Job 003 brief: Multichannel, offline-first, multi-tenant POS platform (discovery)

Source: user request via /factory (originally in Spanish; condensed here, nothing dropped on purpose).
Nature: ANALYSIS AND DESIGN ONLY. No code, no final SQL. Deliverables are documents.

## Goal
Requirements elicitation, competitive analysis and architecture design for a SaaS POS platform sold
first in Chile, extensible to other markets. First implementation: a supermarket checkout POS.
Other modalities (Android with BLE printers, mobile/tablet, future devices) must be possible in the
architecture. Offline-first. A tenant has 1..N stores; each store has N POS terminals, own inventory,
prices, offers, configuration.

## Hierarchy
Platform > Tenant > Store (sucursal) > POS terminal > devices/peripherals, operational config, assigned tax documents.
Global tenant config overridable per store: define inheritance and precedence.

## Documents requested
1. Market analysis (Phase 0): Bsale, Defontana, Toteat, Vendus, Shopify POS, Odoo POS, Lightspeed,
   Oracle MICROS, NCR Voyix, Square, Loyverse, others. Per-competitor matrix (name, target market,
   commercial model, offline, inventory, products, prices, branches, terminals, tax docs, integrations,
   hardware, apps, reports, differentiators, limitations). Distinguish VERIFIED / COMMERCIALLY CLAIMED /
   UNCONFIRMED. No invented features or prices. Links to official sources. Conclude: standard features,
   competitive advantages, gaps, differentiation, positioning; what to match, improve, differentiate.
2. Functional architecture: overview, multi-tenant, multi-store, multi-terminal, modules and
   responsibilities, context diagrams, main flows.
3. Technical architecture: diagram, components, services, databases, communication, offline-first, sync,
   CAF management, security, infrastructure, deployment.
4. Phase 1 data model (product master): conceptual and logical model, entities, attributes, relations,
   cardinalities, constraints, indexes, multi-tenant strategy, pricing, units of measure, presentations,
   barcodes, costs, inventory; ER diagram; concrete example records. MUST explicitly evaluate: butter bought
   per kg, stored in kg, sold in 250 g units; boxes of 12 units; packs of 6 units.
5. Implementation roadmap: phases with objective, scope, components, dependencies, risks, acceptance
   criteria, expected result. MVP separated from future evolution.

## Key design topics (must each get a comparison and a recommendation)
- Multi-tenancy: A shared DB + tenant_id + RLS; B DB per tenant; C hybrid. Compare security, isolation, cost,
  scale, admin, backup/restore, migrations, audit, encryption, ops complexity, HA. Do not assume RLS alone
  gives full isolation; consider authorization, connections, credential separation.
- Product master (Phase 1, the core): not a classic SKU/price/stock table. Product vs variant vs commercial
  presentation vs unit of measure (distinguish explicitly). UoM conversions (1 box = 12 u, 1 pack = 6 u,
  1 u = 250 g) feeding stock, committed stock, receipts, issues, unit cost, cost per presentation, sold
  quantities, inventory differences. Variable-weight, fractional, decimal-precision products.
  Mandatory vs optional attributes. Configurable extra attributes. Tax info.
- Multiple barcodes per product bound to presentation/variant: EAN-8, EAN-13, UPC-A, UPC-E, ITF-14, GS1-128,
  GS1 DataBar, scale-internal codes (embedded weight/price). Resolution strategy without duplicates.
- Pricing engine: per presentation, per tenant/store/price list/customer segment/promotions with validity;
  precedence rules; tax-inclusive vs exclusive; rounding; discounts; quantity scales and volume pricing;
  history and audit. Same presentation can have different price per store.
- Costs: purchase price vs inventory cost vs sale price; last cost, weighted average cost, preferred supplier,
  cost per base unit, history. Define relationships and update rules.
- Inventory model (future module, but model must allow it): per store, warehouse, product+presentation, base
  storage unit, min/max, available, reserved, in transit, physical, adjustments, movement traceability,
  physical counts, reconciliation. Store stock in base unit to avoid inconsistencies.
- Phase 2 POS (supermarket checkout): scan/search, presentation identification, unit/weight items, quantity
  edits, authorised discounts, promotions, void line, suspend/recall sale, open/close till, payment methods,
  receipts, tax documents, returns, credit notes, sales history, till reconciliation. Keyboard-first UI, speed.
  Analyse real supermarket POS UIs; propose layout, flows, shortcuts.
- Offline-first and sync: local DB per POS (SQLite or other), central DB, incremental sync, master download,
  price/promo updates, sales upload, conflict resolution, retries, idempotency, event log, versioning,
  crash recovery, disconnect detection, eventual consistency. What must be local. Scenario A: POS direct
  to cloud. Scenario B: POS to branch local server, which talks to cloud. Compare availability, latency,
  complexity, security, operations. Propose an architecture supporting both without duplicating business
  logic. Special attention to sales duplication risk.
- CAF folio management (Chile SII): per-terminal configurable folio quantities per document type (e.g.
  boletas, facturas, notas de credito) configurable by tenant/store/terminal. Alternative A: terminal
  requests folios directly from central service. Alternative B: local branch administrator server
  distributes. Recommend one. Cover CAF file security, encrypted storage, controlled distribution,
  exclusive range assignment, reservation, consumption, available/used/voided folios, expiry and alerts,
  recovery after connectivity loss, duplicate prevention, audit, SII spec compliance. Two terminals must never
  use the same folio. Folios consumed offline with no real-time central query. Distinguish CAF
  administration, folio assignment, DTE issuance and later submission to SII (different processes).
- Security and audit: authn, RBAC, permissions per tenant/store/terminal, operation audit, price/cost change
  logs, inventory movement logs, document traceability, encryption of sensitive data, local credential
  protection, CAF protection, session management, authorised device control. Terminals can be offline for
  long periods: define credential, permission and revocation handling.
- Tech stack comparison (no popularity-driven choices): backend Node/TS, Java/Spring Boot, .NET, others;
  frontend Angular, React, native Android; persistence PostgreSQL, MySQL, SQLite, Redis; infra cloud, branch
  server, hybrid, containers, APIs, messaging/events. Criteria: performance, concurrency, transactions,
  offline, maintainability, scalability, cost, hiring availability, hardware integration. Initial
  architecture without needless complexity.
- Future modules to keep room for (do NOT implement): purchase orders, suppliers, goods receipt, shrinkage,
  adjustments, dispatch guides, inter-store transfers, warehouses, pickers, order preparation, picking/packing,
  online sales, ecommerce, promotions mgmt, loyalty, profitability reports, cost control, customers and
  price lists, accounting/ERP integration.

## Principles
No coding. No definitive SQL before the conceptual model is validated. Tenant isolation always. Prices and
stock vary per store. Each terminal can run independent and offline. Business logic not coupled to a device
type. Domain separated from sync/transport. Justify with pros, cons, costs. Identify risks causing
financial or inventory inconsistency. No future-roadmap features in phase 1. Design to evolve without
rebuilding the core. Challenge the user's assumptions where a superior technical solution exists.

## First concrete objective
Start with Phase 0 (market analysis and functional survey). Then general architecture analysis, then deepen
Phase 1 (product master) enough to become technical specs and dev tasks. Do NOT jump to implementing the
full POS.

## Context to be aware of
- Job 002 (002-pos-product-master-analysis) already analysed reusing the existing SAP B1-mirrored product
  master for the POS; its open questions are unanswered. Read factory/jobs/002-pos-product-master-analysis/architecture.md.
- This workspace is a specs repo (CC_SUIT_SPECS). Existing child repos: cc-suite-services, cc-frontend,
  dte-ftn-sii, dte-sii-bridge (see factory/config.yaml). The POS platform may be greenfield.
