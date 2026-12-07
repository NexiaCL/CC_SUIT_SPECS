# Deliverable 2: Functional architecture

Status: in review (Deliverable 2 of job 003-pos-platform-discovery). Not accepted yet. Deliverable 1 (`00-market-analysis.md`) is itself still in review, so this document is a draft that follows the Deliverable 1 conclusions as they stand today and must be re-checked if Deliverable 1 changes.
Analysis date and source access date: 2026-12-01 (UTC). Source ids (`S-XXX-nn`) point to `sources.md`. Evidence tags (VERIFIED, CLAIMED, UNCONFIRMED) are defined in `README.md` and are written here as `[V ...]`, `[C ...]`, `[U ...]`.

Language: English only. No code, no SQL, no DDL. Diagrams are Mermaid fenced blocks only.

## Assumptions relied on (by question id)

| Id | Assumption used in this document | Source | Label |
|---|---|---|---|
| Q1 | The POS is an independent SaaS product with its own product master. SAP B1 is an optional adapter behind a port, never the base model. | `answers.md` | Decided |
| Q2 | Product master and POS are two separate deployable units, each in its own future repository. Neither repository exists. All five documents stay in this repository. | `answers.md` | Decided |
| Q3 | A reference customer with 4 stores and 6 terminals per store (24 terminals), medium connectivity, stores that may or may not have a server, replacing a current POS, is used only as one sizing example. No customer is the sole basis of any decision. | `answers.md` | Decided, used as example only (X9) |
| Q4 | Team skills (Angular, Ionic, Node.js serverless TypeScript, MySQL or PostgreSQL) do not constrain the functional architecture. They constrain Deliverable 3. | `answers.md` | Decided, not used here |
| Q5 | Chile only for the MVP, designed per country, with Mexico as the likely second market. Every country rule is configuration. | `answers.md` | Decided |
| Q7 | Hardware (scales, printers, scanners, payment terminals) is not defined. This document names device classes only, without models or integrations. | `README.md` | ASSUMED, open |
| Q8 | Scale (tenants, stores, terminals, transactions per day) is not defined. Sizing here is an illustrative example. | `README.md` | ASSUMED, open |
| Q9 | At checkout, for now, only the three Chile-profile retail document types are needed: sales receipt (boleta), invoice (factura) and credit note (nota de credito). The business has no contingency policy for the case where signing is impossible. | `answers.md` | Decided for documents, policy proposed here as unvalidated |
| Q10 | Commercial model is open. The hierarchy keeps tenant, store and terminal as countable units so any metering can be added. | `README.md` | ASSUMED, open |
| Q11, Q12 | Languages, extra currencies, data residency and card-data scope are open. Nothing here depends on them. Card payments are handled by external payment terminals, so the POS is assumed to keep no card data (open, see Q12). | `README.md` | ASSUMED, open |
| Q13 | Job 002 option C (own price model, SAP as adapter) is accepted. | `answers.md` | Decided |
| D1 to D12 | Signing-module decisions of 2026-12-01 from `POS-comparativa-y-modulo-de-firma-offline.docx` section 5.1 and `answers.md`. They are binding. D10 (minimum branch server hardware, accepted as proposed in `answers.md`, to be adjusted later) is the hardware decision. Decision numbers D1 to D12 are those of the docx section 5.1. | docx section 5, `answers.md` | Decided |

## Open questions (summary, full list in section 13)

- OQ-1: answered 2026-12-01. Tenant creation is done by vendor staff in a third unit (platform admin). Stores are created by the customer in self-service. See section 13.1.
- D-R1 (roadmap section 14): answered 2026-12-03. Stores are an attribute of each customer and live in `CC_SUIT_TENANT_ADMIN`, which owns the store registry and publishes the store events (K3). See section 13.1.
- Round 5 (2026-12-03, `answers.md`): price propagation target of 20 seconds with a change hint in the MVP, fleet status contract K9 and a fleet dashboard in `CC_SUIT_TENANT_ADMIN`, terminals created per store in `CC_SUIT_TENANT_ADMIN` and identified at start by a unique 10-digit PIN. Applied in sections 1.4, 5.2, 5.3, 6.2, 7 (C9), 9.1, 9.7, 9.8 and 13.1. The new open questions OQ-20 to OQ-25 are in `02-technical-architecture.md` section 15.1.
- OQ-2: whether the tax authority accepts local signing and local numbering with no connection, and the submission deadline (Chile profile, UNCONFIRMED).
- OQ-3: whether one numbering authorization can be split across several signing-module instances (Chile profile, UNCONFIRMED).
- OQ-4: validation of the contingency levels N0 and N1 (N2 was removed in round 7) with the tax authority and with an accountant.
- OQ-5: answered 2026-12-01. The terminal resends an in-doubt request. Mitigation by central sale-level idempotency and an annulment path. See sections 9.6 and 13.2.
- OQ-6 to OQ-12: see section 13. Q6, Q7, Q8, Q10, Q11 and Q12 remain open.

---

## 1. Overview and scope

### 1.1 What the platform is

A multichannel, offline-first, multi-tenant SaaS point-of-sale platform. The first product is a supermarket checkout. It is sold first in Chile and configured per country afterwards, with Mexico as the likely second market (Q5). The positioning proposed in `00-market-analysis.md` section 11.5 is the reference: a scan-first till, a precise product model, and fiscal rules treated as country configuration. That positioning rests mainly on UNCONFIRMED inference [U 11.5].

### 1.2 Scope of this document

This document defines what the platform does and how its parts relate. It does not choose a stack, a database or a transport. Those belong to Deliverable 3 (`02-technical-architecture.md`, not written yet). The data model belongs to Deliverable 4. Where a functional decision depends on a technical one, the dependency is stated.

### 1.3 MVP boundary

| Phase | Content | Deployable unit |
|---|---|---|
| Phase 1 (MVP) | Product master: products, variants, presentations, units of measure, barcodes, price engine, costs. | Product master unit |
| Phase 2 (MVP) | Supermarket checkout POS with offline operation, fiscal document issuance for the active country profile (Chile first), terminal and store registry, identity and access, sync, till operations, minimal reporting, audit. | POS unit |
| Future | The 19 modules of the brief (section 5.4). Only extension points are defined. | Not designed |

### 1.4 Two deployable units and the contract between them (Q2, X10)

| Unit | Repository | Owns | Does not own |
|---|---|---|---|
| Product master unit | Separate new repository (not created) | Catalogue, units of measure, barcodes, price lists and price rules, costs, the master-data version history. | Sales, tills, fiscal documents, devices. |
| POS unit | Separate new repository (created empty) | Device identity and the terminal side of enrolment, identity and access, checkout, fiscal documents and the signing module, sync, reporting, audit. | The catalogue and the prices (it holds a read-only replica), and, since round 5, the terminal registry (it is in the customer console unit). |

The contract between the two units is stated functionally in section 7. Its transport and schema are a Deliverable 3 item (ADR proposal).

OQ-1 update (2026-12-01): there is a third deployable unit, the platform admin unit, operated by vendor support and sales staff. It creates tenants and owns the tenant registry, entitlements and the country profile catalogue. The two units above are customer-facing. Section 13.1 records the decision.

D-R1 update (2026-12-03): stores live in the customer console unit, repository `CC_SUIT_TENANT_ADMIN` (stores, users, configuration; the platform admin repository is `CC_SUIT_ADMIN`). That unit owns the store registry and publishes the store events (K3). The POS unit and the product master consume them. The three-unit container diagram and contract are in `02-technical-architecture.md` sections 2 and 3.

Round 5 update (2026-12-03): terminals are created per store in the same unit, `CC_SUIT_TENANT_ADMIN`, which therefore owns the terminal registry, the unique 10-digit PIN of each terminal and the verification of that PIN at enrolment, and publishes the terminal events (K3). The POS unit keeps the device identity on the device, the enrolment handshake (the terminal side) and the lane. The same unit hosts the fleet status read model and the fleet dashboard (contract K9, sections 9.1 and 9.7). This replaces the earlier statement that the owner of terminals was left open.

Challenge to the brief: `architecture.md` placed the product master inside the POS and the brief reads as one product. The user decision Q2 overrides this with two repositories. The consequence is that the POS must work with a replicated read-only catalogue and never write master data. This also makes the master reusable by the future inventory and purchasing modules without touching the POS.

---

## 2. Hierarchy: Platform, Tenant, Store, Terminal, Device

### 2.1 Levels

```mermaid
flowchart TD
    P["Platform (operator of the SaaS)"]
    CP["Country profile catalogue (one profile per country, versioned)"]
    T["Tenant (customer account)"]
    LE["Legal entity (1..N per tenant, in one country each)"]
    S["Store (selling location)"]
    BS["Branch server (0..2 per store: primary and hot standby)"]
    TM["Terminal (one enrolled POS installation)"]
    D["Device (printer, scanner, scale, payment terminal, drawer, display)"]
    W["Warehouse (future module, 0..N per store)"]

    P --> CP
    P --> T
    T --> LE
    T --> S
    LE -. "fiscal binding: exactly one active entity per store" .-> S
    S --> BS
    S --> TM
    S -. future .-> W
    TM --> D
    CP -. "selected through the legal entity country" .-> LE
```

The country profile is attached to the legal entity, not to the tenant, because one tenant may operate legal entities in several countries (`00-market-analysis.md` section 10.2, legal entity versus tenant [U]).

### 2.2 Cardinalities

| Relation | Cardinality | Rule |
|---|---|---|
| Platform to tenant | 1 to N | Every record below a tenant carries the tenant identity. |
| Tenant to legal entity | 1 to 1..N | A tenant has at least one legal entity. Each legal entity belongs to one country. |
| Tenant to store | 1 to 1..N | A store belongs to one tenant for its whole life. |
| Legal entity to store | 1 to 0..N | Each store has exactly one active legal entity at a time (the issuer of its fiscal documents). A change is dated and audited. |
| Store to branch server | 1 to 0..2 | None (the store relies on the cloud signing module), one primary, or a primary and a hot standby (D7, section 5.2). |
| Store to terminal | 1 to 1..N | A terminal belongs to one store. Moving a terminal to another store is a decommission plus a new enrolment, so journals and fiscal history stay clean. |
| Terminal to device | 1 to 0..N | Devices are bound to one terminal. A shared device (for example a scale used by two lanes) is registered once at store level and referenced by terminals. |
| User to scope | N to M | A user holds roles, each scoped to tenant, store or terminal (section 10). |
| Store to warehouse | 1 to 0..N | Future module extension point, see section 4.4. |

### 2.3 What each level owns

| Level | Owns (configuration and data) | Does not own |
|---|---|---|
| Platform | Platform defaults, the country profile catalogue, tenant lifecycle, platform operators, global audit, release channels, platform-wide limits. | Any tenant business data. |
| Country profile | Tax documents, taxes, currency and minor units, rounding, fiscal rules, numbering authority model, customer-identification rules, offline policy, calendar, receipt layout requirements (section 8). | Tenant choices. A profile is maintained by the platform, versioned and dated. |
| Tenant | Legal entities, brand, users and roles, catalogue and price lists (held in the master unit), default settings that may be overridden below, locks, retention settings, integrations (SAP adapter, payment providers). | Fiscal certificates of an entity other than its own. |
| Legal entity | Tax identity, signing certificate and its signatory authorization, numbering authorizations and fiscal series, the document set it may issue, the country profile binding. | Prices and stock. |
| Store | Address, time zone, price list assignment, store-level overrides, opening hours, branch servers, terminal list, stock location (one default), tills configuration, the fiscal-number quantities drawn by its signing-module instance. | Certificate private material (held by signing-module instances only). |
| Terminal | Identity and enrolment state, peripheral configuration, till configuration, operator session state, local replica, local journal, local sequence counters. | Fiscal keys. A terminal holds no certificate and no numbering-authorization key (D1). |
| Device | Type, model, connection mode, calibration or mapping (for example scale barcode pattern), health. | Business rules. |

Challenge to the brief: the brief assigns "assigned tax documents" to the terminal level. The set of documents that may be issued is a property of the legal entity and the country profile, because the numbering authorization and the certificate bind to the entity and the establishment, not to a lane [U 10.2 legal entity row]. The terminal only gets a subset to expose (for example, a lane that cannot issue invoices). This avoids inconsistent numbering authority per lane.

### 2.4 Reference sizing example (not a requirement)

This is an illustrative example derived from the reference customer shape of Q3 and labelled so by X9. It is one point on a range, and Q8 (real scale) is open.

| Quantity | Example value | Derived consequence |
|---|---|---|
| Tenants | 1 | Shows one tenant with several stores. |
| Legal entities | 1 | One country profile applies. |
| Stores | 4 | Each store has its own price list assignment and may differ in connectivity. |
| Terminals per store | 6 | 24 terminals in total, all served by the same store-level signing module (D4). |
| Branch servers | 0 to 8 (4 primary, 4 optional standby) | Stores without a server rely on the cloud signing module or on an exception (section 5.2). |
| Signing-module instances holding the certificate | up to 9 (4 primary, 4 standby, 1 cloud) | Each additional instance is one more place to protect and one more numbering sub-range holder (D5, D7, section 9.3). |

Sizing for other shapes (many small stores, a few very large stores, hundreds of tenants) is not evaluated here.

---

## 3. Multi-tenant, multi-store, multi-terminal

### 3.1 Multi-tenant: isolation requirements at function level

Which database strategy meets these requirements (shared database with a tenant column, database per tenant, or a hybrid) is compared in Deliverable 3 (`02-technical-architecture.md`, ADR-001). This section lists only what the isolation must achieve, so that Deliverable 3 can test each option against it. It does not assume that a row-level filter alone is enough.

| # | Requirement | Meaning at function level |
|---|---|---|
| I1 | Data separation | A user, a terminal or an integration of tenant A can never read or write data of tenant B, including reports, exports, search and audit. |
| I2 | Credential separation | Credentials, tokens and device certificates are scoped to one tenant. A leaked credential exposes one tenant. |
| I3 | Key separation | Signing certificates and numbering-authorization keys are kept per legal entity, and encrypted with keys that are not shared across tenants. |
| I4 | Administrative boundary | Platform operators have no default access to tenant business data. Support access is time-boxed, justified, and audited ("break-glass"). |
| I5 | Noisy-neighbour control | One tenant's load or sync storm cannot block another tenant's terminals. Per-tenant limits exist. |
| I6 | Per-tenant lifecycle | Export, restore to a point in time, suspension and removal can be done for one tenant without touching others. |
| I7 | Per-tenant audit | Audit records are tenant-scoped. A tenant administrator can see their own audit trail and nobody else's. |
| I8 | Configuration isolation | A tenant can only change settings at or below its own level. Platform and country-profile settings are read-only for tenants. |
| I9 | Master data isolation | In the product master unit the same rules apply, and identifiers (for example barcodes) are unique inside a tenant and never reveal another tenant's data. |

Competitor evidence for isolation is thin: no competitor documents tenant isolation except a marketing claim by Zplus [C S-ADD-01; U others per 00-market-analysis section 8]. The requirement list above is therefore analyst-derived [U].

### 3.2 Multi-store

- A tenant has 1..N stores. Each store has its own price list assignment, stock location, time zone, terminals and settings.
- Prices and stock vary per store. The same presentation can carry a different price in each store. The master unit holds price rules. The store only selects the price list (and optional overrides) it uses.
- Per-store price and stock control is standard in the market (Loyverse, Square, Lightspeed, Odoo) [V S-LOY-06, S-SQU-10, S-LIG-07, S-ODO-08].
- Customers are tenant-wide by default. Sale history is store-scoped but searchable at tenant level by roles that have that scope.
- Stores can operate with different connectivity topologies (section 3.4).

### 3.3 Multi-terminal

- Each terminal can run independent and offline. It holds a local replica of the data it needs to sell and a local journal.
- Terminals of the same store are served by the same store-level fiscal authority (the signing module of that store, D4), so lanes never choose fiscal numbers themselves.
- A terminal has one operator session at a time and one open till at a time. Terminal configuration is rarely documented by competitors [U per 11.3 c7], so per-terminal configuration here is a deliberate design point and not a market-validated feature.
- Terminal modalities (supermarket lane, Android with Bluetooth printer, tablet) share the same business rules. Only the UI shell and the device adapters differ. This is the "business logic not coupled to a device type" principle of the brief. How it is achieved technically is a Deliverable 3 topic (a pure domain library, per `architecture.md`).

### 3.4 Store connectivity topologies (functional view of Scenarios A and B)

| Topology | Description | Pros | Cons | Cost (qualitative) |
|---|---|---|---|---|
| T1. Branch server plus cloud fallback | Terminals talk to the branch server over the local network. The server runs the local signing module and syncs with the cloud. The cloud signing module is the fallback. A hot standby server is optional. | Selling and signing survive an internet outage. Low latency. Matches D1, D4, D7. | Hardware to buy, install and support. More places holding the certificate. | Medium to high (hardware, field support) |
| T2. Cloud only | Terminals talk to the cloud. Signing is done by the cloud signing module. | Simplest. No keys in the store. | With medium connectivity, signing stops at every outage (D11). | Low |
| T3. Host terminal | One terminal runs the local signing module. | No extra hardware. | The host failing stops the store's local signing. Mixes cashier and key-custodian roles. Weaker isolation (docx 5.8.1 alternative 2). | Low, with risk cost |

Recommendation: T1 as the standard. T3 only as a temporary, explicitly warned exception. T2 only for customers with reliable connectivity who accept the contingency policy in section 9.6.

Challenge to the brief: the brief frames the choice as "Scenario A or Scenario B". Functionally the terminal uses one sync and signing contract and the server side can be the branch server or the cloud, so a store can switch topology without changing the terminal logic. Both scenarios are one product with a per-store topology setting.

What would change the recommendation: a connectivity measurement showing reliable internet in a customer's stores (favours T2 for that customer), a failure of the hardware proof of concept (D10 minimum hardware), or a tax-authority finding that local signing is not allowed (section 9.3, OQ-2), which would remove the advantage of T1 for signing and leave T1 only for sync.

---

## 4. Configuration: levels, inheritance, precedence

### 4.1 Levels

Precedence from the weakest to the strongest source:

1. Platform default
2. Country profile (selected through the legal entity of the store)
3. Tenant
4. Store
5. Terminal

The most specific level wins, unless a lock applies. The country profile level is required by Q5. It is new relative to `architecture.md`.

### 4.2 Resolution rule

Every setting has a key, a type, the lowest level at which it may be set ("override floor") and optionally a lock. To resolve a setting for a terminal in a store:

1. Start with the platform default.
2. Apply the country profile of the legal entity bound to the store.
3. Apply the tenant value if present.
4. Apply the store value if present.
5. Apply the terminal value if present.
6. A lock stops the chain. If a lock is set at level L, values at levels more specific than L are ignored, and the value of the level that set the lock (or the most specific value at or above it) is the result.
7. If two locks exist, the one set at the weakest level (closest to the platform) wins.

Two kinds of lock:

| Lock | Set by | Effect |
|---|---|---|
| Locked by country profile | Platform (maintaining the profile) | The setting is a legal or fiscal constant for that country. Tenants, stores and terminals cannot change it. |
| Locked at tenant | Tenant administrator | A tenant default that stores and terminals cannot override. This is the "locked at tenant" flag of F2. |

Every resolved value carries its origin level, so support and audit can answer "why does this terminal use this value". Changes are versioned and take effect from a date. Terminals work with a resolved snapshot that has a version number, so an offline terminal knows which version it is using.

### 4.3 Worked examples

The values are illustrative and do not state a rule of any country.

| Setting | Platform default | Country profile | Tenant | Store | Terminal | Result and explanation |
|---|---|---|---|---|---|---|
| Price list used | none | not set | "Standard list" | Store B uses "Store B list" | Lane 6 uses "Wholesale list" (allowed, override floor is terminal) | Lanes of store B use "Store B list". Lane 6 of store B uses "Wholesale list". All other stores use "Standard list". |
| Price list used, with lock | none | not set | "Standard list", locked at tenant | Store B asks for "Store B list" | not set | Result "Standard list" in every store. The store value is ignored because of the tenant lock. The store asking is recorded as a rejected change. |
| Rounding of the payable total | exact minor units | cash rounding step "X" for cash tenders, locked by profile (example) | no value | no value | no value | Rounding applies everywhere in that country because it is locked by the profile. A tenant cannot disable it. |
| Rounding point (line or document) | document | not set | line | not set | not set | Result: line rounding. If the profile fixed the rounding point by law, the profile lock would win over the tenant. |
| Fiscal-number block size drawn per document type (quantity of numbers leased to a signing-module instance) | 100 | not set | 500 | store B: 200 | not set (not applicable, section 9.3) | Store B instance draws blocks of 200. Others draw 500. A terminal value is not accepted because lanes do not draw numbers (challenge in section 9.3). |
| Tax display on the receipt and on the screen | tax-inclusive price shown | profile requires the tax amount to appear as a separate line, locked by profile (example) | no value | no value | no value | Tax amount is always a separate line. The tenant can choose price display (inclusive or exclusive) only inside what the profile allows. |
| Maximum offline duration before new sales are blocked | 24 h | not set | 72 h | store B: 48 h | terminal 3: 12 h | Terminal 3 stops new sales after 12 h offline. Other store B terminals after 48 h. Stores of the same tenant stop after 72 h. A tenant lock on this value would force 72 h everywhere. |

Challenge to the brief: the brief says "global tenant config overridable per store". Two more rules are needed for a multi-country product. First, a country profile level must sit under the tenant, otherwise a tenant with legal entities in two countries cannot hold country-correct defaults. Second, some settings are law, not preference, so a "locked by country profile" flag is required in addition to the tenant lock. Options below.

### 4.4 Options: configuration precedence

| Option | Description | Pros | Cons | Cost | Fit with F2 |
|---|---|---|---|---|---|
| P1. Linear chain as in the brief | Platform < tenant < store < terminal. Country rules are hard-coded or put at tenant. | Simple to explain. | Breaks for a tenant with two countries. Country rules leak into the tenant level and into code (violates X4). | Low | Does not meet F2 |
| P2. Linear chain with country profile level and two locks (proposed) | Platform < country profile < tenant < store < terminal. Locks by profile and at tenant. | Meets Q5. One mental model. Supports a legal-entity switch without redefining tenant settings. | A tenant default that is meant for one country can be applied to a store of another country. Mitigated by the "applies to country" qualifier on tenant values (below). | Medium | Meets F2 |
| P3. P2 plus a legal-entity level between tenant and store | Platform < country profile < tenant < legal entity < store < terminal. | Clean for multi-country tenants. Entity-specific series and certificates fit naturally. | One more level to explain and test. Rarely used by single-entity tenants. | Medium to high | Extends F2 |
| P4. Matrix per country | Tenant settings stored per country. | No leakage across countries. | Duplicated configuration. Hard to see the effective value. | High | Deviates from F2 |

Recommendation: P2, with a qualifier "applies to country" on tenant-level values so a tenant value can be limited to the legal entities of one country. This reproduces the effect of P3 for the cases that matter and avoids the extra level. P3 is the fallback if tenants with several legal entities in one country need different defaults (for example two companies in the same chain).

What would change the recommendation: the first real tenant with two legal entities in the same country that need different defaults (moves to P3), or evidence that qualifiers are not understood by tenant administrators in review.

### 4.5 Settings that are never configurable below the country profile

Examples of settings whose value must not be overridden by a tenant, store or terminal, once confirmed against the country rules (UNCONFIRMED for each country until validated): the list of issuable document types, the fiscal-number format, the tax rates and their effective dates, the tax breakdown on the document, the signature and stamp mechanism, and mandatory customer data for given document types.

---

## 5. Module map

### 5.1 Overview

```mermaid
flowchart LR
    subgraph PM["Product master unit (MVP, Phase 1)"]
        M1["Product master: products, variants, presentations, units, barcodes"]
        M2["Price engine and price lists"]
        M3["Costs"]
    end
    subgraph POSU["POS unit (MVP, Phase 2)"]
        R1["Device identity, enrolment handshake and configuration"]
        R2["Identity and access"]
        R3["POS checkout"]
        R4["Fiscal document module including the Signing Module (MFL)"]
        R5["Sync"]
        R6["Minimal reporting"]
        R7["Audit"]
    end
    subgraph FUT["Future modules (extension points only)"]
        F1["Inventory, purchasing, suppliers, receiving, shrinkage, transfers, warehouses"]
        F2["Online sales, ecommerce, loyalty, promotions management, customers and lists"]
        F3["Profitability, cost control, ERP integration"]
    end
    M1 --> R5
    M2 --> R5
    R5 --> R3
    R1 --> R3
    R2 --> R3
    R3 --> R4
    R3 --> R7
    R4 --> R7
    R3 -. "sale events" .-> F1
    M1 -. "catalogue" .-> F1
    R3 -. "sale events" .-> F2
    R3 -. "sale and cost events" .-> F3
```

### 5.2 MVP modules

| Module | Unit | Responsibilities | Main interfaces (functional) | Status |
|---|---|---|---|---|
| Product master (products, variants, presentations, units of measure, barcodes) | Product master | Holds the catalogue of a tenant. Keeps product, variant, presentation, unit of measure and base unit as distinct concepts (glossary in `README.md`). Resolves a scanned code to a presentation or variant. Holds scale-barcode patterns. Holds tax category per product, driven by the country profile. | Publishes a versioned catalogue feed. Accepts catalogue edits from authorised users. Optional import port for the SAP adapter. | MVP |
| Price engine | Product master | Computes the effective price of a presentation for a tenant, store, price list, customer segment and date, with validity and precedence. Supports tax-inclusive and tax-exclusive prices, rounding driven by the country profile, quantity scales, discounts, and history and audit. | Publishes price lists, price rules and their validity. Offers a "price quote" operation used by the POS replica logic. | MVP |
| Costs | Product master | Holds purchase price, inventory cost and cost per base unit, with history (last cost, weighted average, preferred supplier). Cost is never shown at the till. | Cost feed for reports and future inventory. Not sent to terminals. | MVP (model) |
| Device identity, enrolment handshake and configuration | POS | Holds legal entities, branch servers and devices. Holds resolved configuration with inheritance, locks and versions (section 4). Runs the terminal side of the enrolment (section 9.8): asks for the PIN, presents it with the device public key and stores the device credential. | Admin API and admin UI. Configuration snapshot feed to terminals and branch servers. | MVP |
| Store and terminal registry, fleet status | Customer console unit (`CC_SUIT_TENANT_ADMIN`) | Holds stores and terminals, the limits from the entitlements, the unique PIN of each terminal and its verification at enrolment (section 9.8). Holds the fleet status read model fed by heartbeats and the fleet dashboard: stores with a green, amber or red indicator and their terminals underneath (sections 9.1 and 9.7). | Admin API and admin UI. Store events and terminal events (K3). Fleet status contract (K9). | MVP. Registry and read model in Phase 1, full dashboard in Phase 2 |
| Identity and access | POS for device identity. Placement of human identity: proposal ADR-005 in Deliverable 3 | Users, roles, permissions per tenant, store and terminal scope. Operator login. Device identity and authorization. Offline credential and revocation behaviour (section 10.4). | Token issue and validation for users and devices. Revocation list feed. | MVP |
| POS checkout | POS | Sale capture on the terminal: scan or search, quantities, weighted items, discounts, promotions from price rules, void line, suspend and recall, till open and close, payments, receipts, returns, credit notes, sales history, till reconciliation (section 11). | Local UI shell. Calls the fiscal module. Local storage. Sync. | MVP |
| Fiscal document module (includes the Signing Module, MFL) | POS | Document type catalogue per country profile. Builds the fiscal document of a sale. Runs the four separate processes of section 9.3: numbering-authorization administration, fiscal-number assignment, issuance and signing, submission to the tax authority. Hosts the Signing Module (MFL, from the Spanish "Módulo de Firma"). | Signing API (identical for the local and the cloud instance). Status feed. Outbox to the fiscal bridge. | MVP |
| Sync | POS | Master data download to terminals, sale and journal upload, configuration snapshots, retries, idempotency, status visible to the cashier and the supervisor. Duplicate-sale protection (section 12, R1). | One sync contract between terminal and branch server or cloud. Event feed from the master unit. | MVP |
| Minimal reporting | POS | Till report, daily sales by store and tender, fiscal-number and submission status, sync and offline report, variance report. Nothing beyond what the checkout and audit need. | Read-only views per scope. | MVP |
| Audit | POS and master | Append-only record of sensitive operations, price and cost changes, configuration changes, fiscal events, device and user events, overrides (section 10.3). | Query by tenant administrators and auditors. Export. | MVP |

#### The Signing Module (MFL) in the functional model

| Aspect | Decision | Source |
|---|---|---|
| Location of the local instance | Runs on the branch server of each store and serves all terminals of that store. | D1, D4 |
| Terminal side | Each terminal keeps a journal of its signing requests and responses and holds no keys. | D1, D2 |
| Cloud instance | A cloud serverless instance serves online services ("online POS") and acts as fallback. It has the same API as the local instance. | D5, D6 |
| Fallback when the local server is down | Both: the cloud instance and a hot standby branch server (optional per store). | D7 |
| Certificate | The signer accepts that the certificate is distributed to branch servers and the cloud. The contract of the certificate issuer is not reviewed yet. | D8, docx 5.12 point 2 |
| Authority for fiscal numbers | One authority per signing-module instance. Each instance receives an exclusive sub-range per document type. The terminals do not choose numbers. | docx 5.6, D4 |
| Envelope to the tax authority | Built and signed in the cloud. The branch server signs individual documents and queues them. | D9 |
| Outbox | Signed documents leave through a queue (outbox) in the same transaction as the number and the signed document, towards the cloud and then the fiscal bridge. | docx 5.11 |
| Hardware | Minimum branch server hardware: disk encryption, UPS, TPM or a documented substitute. Accepted as proposed, to be adjusted later. | D10, `answers.md` |
| Stores without a server | Standard: a small server supplied by the platform operator (docx 5.8.1 alternative 1). Not yet confirmed by the user (docx 5.14). | docx 5.8.1, OQ-9 |

The existing fiscal bridge (`DTE-SII-BRIDGE`, Chile profile) is stateless by contract and takes the numbering authorization in every payload. It owns neither numbering nor custody (`architecture.md`, citing `DTE-SII-BRIDGE/docs/api-spec.yml`). Everything stateful in the fiscal module is therefore a platform responsibility. The bridge contract is not changed by this job (spec section 7).

### 5.3 Module responsibilities across units (summary matrix)

| Concern | Master unit | POS unit |
|---|---|---|
| Catalogue and barcodes | Owner | Read-only replica |
| Prices | Owner (price engine) | Read-only replica, applies price snapshot to the sale line |
| Costs | Owner | Not held |
| Stock | Not in MVP | Sale quantities in base unit are recorded for the future inventory module |
| Tenant registry | Consumer (owner is the platform admin unit, OQ-1) | Consumer |
| Store registry | Consumer (K3 events and read API) | Consumer. The owner is the customer console unit `CC_SUIT_TENANT_ADMIN` (stores are created by the customer in self-service, OQ-1, D-R1) |
| Terminal registry | Not held | Consumer (terminal events, K3). The owner is the customer console unit `CC_SUIT_TENANT_ADMIN` (terminals are created per store there, round 5) |
| Device identity and enrolment handshake | Not held | Owner (the terminal side). The PIN and its verification belong to the customer console unit |
| Fleet status (heartbeats, dashboard) | Not held | Producer of heartbeats. The read model and the dashboard are in the customer console unit (K9) |
| Users and devices | Consumer | Owner (proposal) |
| Sales, tills, fiscal documents | Not held | Owner |
| Audit | Own events | Own events |

### 5.4 Future modules (extension points only, not designed)

None of the following is designed or implemented. Each row names the one extension point that must exist so the module can be added without rebuilding the core.

| # | Future module (brief) | Extension point required in the MVP |
|---|---|---|
| 1 | Purchase orders | Supplier reference on cost records. Documents numbered by the same numbering service concept. |
| 2 | Suppliers | Supplier identifier nullable on cost and preferred-supplier fields. |
| 3 | Goods receipt | Inventory movement event types reserved. Quantities always in base unit. |
| 4 | Shrinkage | Same movement event types. Reason codes catalogue per tenant. |
| 5 | Inventory adjustments | Same movement event types. Audit of who adjusted. |
| 6 | Dispatch guides | Fiscal document type catalogue open to new types per country profile. |
| 7 | Inter-store transfers | Store-to-store movement event type. In-transit state reserved. |
| 8 | Warehouses | Optional stock-location child of a store (section 2.2). |
| 9 | Pickers | Role scope and user model support new roles. |
| 10 | Order preparation | Sale and order states extensible. |
| 11 | Picking and packing | Same as order preparation. |
| 12 | Online sales | A sales channel attribute on every sale. The terminal is one channel. |
| 13 | Ecommerce | Master unit catalogue feed consumable by another client. |
| 14 | Promotions management | Price rules with validity already in the price engine. Management UI is the future part. |
| 15 | Loyalty | Customer reference on a sale. Payment and discount type reserved. |
| 16 | Profitability reports | Cost and price histories retained with dates. |
| 17 | Cost control | Cost history and audit retained. |
| 18 | Customers and price lists | Customer segment attribute on price rules. Customer reference on documents. |
| 19 | Accounting and ERP integration | An integration port (the SAP adapter is the first instance) fed by sale and document events. |

Challenge to the brief: the brief lists inventory as a model concern per store and warehouse in Phase 1. Holding stock in base units at one stock location per store, with sale movement events recorded from day one, is enough for the MVP. A full inventory module would break the "no future-roadmap features in phase 1" rule. The events are the extension point.

---

## 6. Context and container diagrams

### 6.1 System context

```mermaid
flowchart TB
    cashier["Cashier"]
    supervisor["Supervisor and store manager"]
    tadmin["Tenant administrator"]
    padmin["Price and catalogue manager"]
    operator["Platform operator"]
    auditor["Auditor or accountant"]

    platform["POS platform (product master unit plus POS unit)"]

    taxauth["Tax authority (Chile profile: SII; Mexico profile: SAT through a certified provider)"]
    bridge["Fiscal bridge (existing, stateless, Chile profile: DTE-SII-BRIDGE)"]
    sap["SAP B1 (optional ERP, through an adapter)"]
    pay["Payment terminals and payment providers"]
    scale["Scales and label printers"]
    periph["Printers, scanners, drawers, displays"]

    cashier --> platform
    supervisor --> platform
    tadmin --> platform
    padmin --> platform
    operator --> platform
    auditor --> platform

    platform --> bridge
    bridge --> taxauth
    platform -. "optional adapter" .-> sap
    platform --> pay
    platform --> scale
    platform --> periph
```

Notes:

- The fiscal bridge exists today and covers issuance and submission only for the Chile profile (`architecture.md`). In other countries the equivalent is a certified stamping provider [U S-MEX-01 applies to Mexico, per 00-market-analysis 9.3].
- The SAP adapter is optional and is an adapter of the product master unit, behind a port (Q1).
- Payment providers are external. No card data is stored by the platform (assumption under Q12).

### 6.2 Container diagram

```mermaid
flowchart TB
    subgraph PMU["Product master unit (own repository, own deployment)"]
        pmapi["Master API: catalogue, units, barcodes"]
        price["Price engine"]
        costs["Costs"]
        feed["Versioned change feed"]
        sapad["SAP adapter (optional, import only)"]
    end

    subgraph CCU["Customer console unit (CC_SUIT_TENANT_ADMIN)"]
        treg["Store and terminal registry, enrolment verification"]
        fleet["Fleet status read model and dashboard"]
    end

    subgraph CLOUD["POS unit, cloud side"]
        registry["Configuration service"]
        idp["Identity and access service"]
        syncc["Sync service"]
        cfg["Fiscal configuration and numbering-authorization administration"]
        cmfl["Cloud Signing Module (MFL), serverless"]
        outq["Central outbox queue and bridge client"]
        rep["Reporting"]
        aud["Audit store"]
    end

    subgraph BRANCH["Store (one per store)"]
        bsrv["Branch server: local Signing Module (MFL), sync relay, local store, outbox"]
        bstby["Hot standby branch server (optional)"]
        subgraph LANE["Terminal (N per store)"]
            ui["Checkout app"]
            ldb["Local replica and journal"]
            dev["Devices: printer, scanner, scale, payment terminal, drawer"]
        end
    end

    bridge["Fiscal bridge (existing, stateless)"]
    taxauth["Tax authority"]
    sap["SAP B1 (optional)"]

    sap -.-> sapad
    sapad --> pmapi
    pmapi --> price
    pmapi --> costs
    pmapi --> feed
    price --> feed

    feed -->|"read-only catalogue and price feed"| syncc
    registry --> syncc
    idp --> syncc
    cfg --> cmfl
    cfg -->|"encrypted certificate and number sub-ranges"| bsrv
    cfg -->|"encrypted certificate and number sub-ranges"| bstby
    syncc <--> bsrv
    syncc <-->|"store without server"| ui
    bsrv <--> bstby
    ui --> ldb
    ui --> dev
    ui <-->|"local network"| bsrv
    ui -->|"fallback when the local server is down"| cmfl
    bsrv -->|"signed documents"| outq
    cmfl -->|"signed documents"| outq
    outq --> bridge
    bridge --> taxauth
    syncc --> rep
    syncc --> aud
    registry --> aud
    treg -->|"store and terminal events (K3)"| syncc
    ui -->|"PIN exchange at first start"| treg
    bsrv -->|"outbound socket: heartbeats up, hints down (K9)"| syncc
    syncc -->|"heartbeats (K9)"| fleet
    treg --> fleet
```

Reading the diagram: the product master unit, the customer console unit and the POS unit are separate deployments. The store contains a branch server (optional) and terminals. The branch server opens the outbound connection to the cloud (no inbound ports) and relays hints and heartbeats for its terminals. A store without a branch server connects terminals to the cloud and to the cloud signing module, and the terminals send their own heartbeats.

---

## 7. Contract between the product master unit and the POS unit (Q2, X10)

This is the functional contract. The technical form (protocol, schema, versioning mechanism) is an ADR proposal in Deliverable 3.

| # | Rule | Reason |
|---|---|---|
| C1 | The POS unit never writes catalogue, price or cost data. The master unit never reads sales or tills. | Clear ownership. Independent deployment and release. |
| C2 | The master unit publishes a versioned, tenant-scoped catalogue: products, variants, presentations, units of measure, base unit and conversion factors, barcodes with their type and scale patterns, tax categories, price lists, price rules with validity. | Terminals need all of this to price and identify an item offline. |
| C3 | Publication has two forms: a full snapshot per tenant (with version) and an incremental change feed since a version. | Initial enrolment needs a snapshot. Normal operation needs deltas. |
| C4 | Every record has a stable identifier, a version, and an effective-from date. Records are deactivated, not removed. | Offline terminals must resolve old sales and returns of discontinued items. |
| C5 | A sale line records the presentation identifier, the quantity in the sold unit and in base unit, the price applied with the price list and the master version it came from, and the tax category. | Price mismatch investigation, returns, and future inventory (section 12, R4). |
| C6 | Costs are not sent to terminals. Only reporting and the future inventory module see costs. | Margin data must not be on a lane. |
| C7 | Sale events are published by the POS unit as an outbound event stream for future consumers (inventory, loyalty, ERP). | Extension point without coupling. |
| C8 | The POS unit sends "unknown code" events (a scan not found in the replica) so catalogue managers can fix master data. | Data quality loop that does not require POS writes. |
| C9 | Tenant and store identifiers used by both units come from the registries (OQ-1: tenant identifiers from the platform admin unit, store identifiers and terminal identifiers from the registries of the customer console unit `CC_SUIT_TENANT_ADMIN`, D-R1 and round 5). | Avoids two registries drifting apart. |
| C10 | An incompatible change to the contract is announced by version, and both units support the previous version for a defined window. | Independent release cycles. |

Challenge to the brief: the brief implies the catalogue and the POS evolve together. With two repositories, the contract becomes the product boundary. The cost is an explicit versioned contract and some duplicate read-only data. The benefit is that catalogue work (Phase 1) can be accepted and used (for example by the SAP adapter or by reporting) before the POS exists.

---

## 8. Country configuration model

### 8.1 Principle

A country profile is a versioned, dated configuration package maintained by the platform. It is selected through the legal entity of a store. It contains values for the dimensions below. No Chile-specific constant is a default of the generic model (X4). The two profiles in the table are examples.

This table validates the list of dimensions in `00-market-analysis.md` section 10.2 against the evidence of that document. The whole table is an analyst design inference [U]. The tags in the Chile and Mexico columns tag only the cited fact. A Mexico or tax-authority statement without a source is UNCONFIRMED.

### 8.2 Configurable dimensions

| Dimension | Generic requirement (configurable per country or per legal entity) | Chile profile example | Mexico profile example |
|---|---|---|---|
| Tax documents | Catalogue of issuable types, which are mandatory, which are per transaction or summarising, issue and submission timing, whether a type can be queued offline. | Boleta (sales receipt), factura (invoice), nota de crédito (credit note) are the three types needed at checkout (Q9). Summary boleta for a contingency period after recovery [V S-SII-01]. Factura after contingency states the original issue date [V S-SII-11]. | CFDI of income and of credit, and a global CFDI for public-in-general sales [V S-MEX-02, S-MEX-04]. |
| Document lifecycle | Steps (issue, stamp or certify, submit, cancel or correct) and who performs each (own system, authority portal, certified provider). | Submit to the authority, no certified provider in the retail boleta flow described [V S-SII-10]. | A certified provider validates, sends the authority a copy and stamps ("timbra") the CFDI [V S-MEX-01]. Cancellation uses four reason codes, with receiver acceptance in some cases [V S-MEX-02]. |
| Numbering authority | Who allocates numbers and in which form, validity, exhaustion, gap tolerance, central or local assignment. | Authorization files (CAF) with ranges per document type, expiry, annulment of unused numbers, gaps tolerated in the authority's own system [V S-SII-03, S-SII-04, S-SII-14]. Whether one CAF can be split across instances or per establishment: [U]. | Stamping by the provider. Assignment of the fiscal identifier at stamping and local series as an issuer choice are not stated in the opened pages [U]. |
| Taxes | Types, rates, effective dates, inclusive or exclusive display, separate tax lines, exemptions, per-product and per-store overrides. | Value-added tax (IVA) amount shown separately on the boleta [V S-SII-10]. The rate is a profile value and not a generic default. | General IVA rate 16%, charged separately [V S-MEX-05]. Zero rate, exempt and border rate: [U]. |
| Currency and minor units | Base currency, minor-unit digits, optional foreign currency, exchange-rate source. | Chilean peso (CLP). Decimal handling: [U]. | Mexican peso (MXN). Foreign-currency invoices possible, per a vendor page [C S-MEX-06]. |
| Rounding | Rounding point (line, tax line, document), method, cash rounding, whether the fiscal document must equal the displayed total. | [U] | Odoo adds a rounding line that changes the paid amount and not the CFDI amount [V S-ODO-11]. The authority's rule: [U]. |
| Fiscal rules | Thresholds under which a document is optional, contingency policy, mandatory customer data, retention, receipt copy duty. | A copy goes to the customer at each in-person sale. The electronic stamp on the printed representation is optional [V S-SII-06, S-SII-17]. | No receipt is required below MXN 100.00 if the buyer does not ask. The global CFDI must be sent within 24 hours after the period closes [V S-MEX-04]. |
| Customer identification | Required fields per document type and a generic identifier for anonymous sales. | Chilean taxpayer number (RUT). A generic final-consumer identifier is used by Odoo [V S-ODO-10]. | Generic public-in-general customer for global invoices [V S-MEX-04, S-ODO-11]. |
| Certificates and credentials | Per legal entity: signing certificate, signatory authorization, software certification status, authority or provider credentials. | Digital certificate of the legal representative and certification of own software with the authority [V S-SII-08, S-SII-16]. | Digital seal certificate and an account with a certified provider [V S-ODO-11; U S-MEX-01 for authority prerequisites]. |
| Offline and contingency policy | What can be sold, issued or deferred offline, maximum duration, summary documents after recovery. | See section 9.6. Summary boleta after power cuts [V S-SII-01]. Manual boleta allowed in "justified contingency", undefined on the page [V S-SII-02]. Local signing and local numbering with no connection at all: no page found [U]. | A named-customer CFDI cannot complete with no connectivity because the provider must certify it. Queue and stamp on reconnect inside a 72-hour freshness window [U S-MEX-01, S-MEX-07; C for the 72-hour rule S-MEX-07]. Public sales can be grouped into a global CFDI [V S-MEX-04]. |
| Calendar and time | Time zone per store, tax-calendar rules for deadlines. | [U] | Local time of the place of issue, with a provider freshness check [C S-MEX-07]. |
| Legal-entity binding | Series, certificates and numbering authorizations bind to the legal entity and the establishment, not to the tenant. | Numbering scope per establishment: [U]. | Place of issue scope [C S-MEX-07]. |
| Receipt layout | Mandatory receipt texts, stamp or QR content, language. | Stamp optional on the boleta [V S-SII-06]. | CFDI printed representation requirements were not opened [U]. |

### 8.3 What a country plug-in must provide

The fiscal module treats each country as a plug-in that answers the same questions. This keeps the signing module, the numbering service and the outbox generic.

| Capability | Question the plug-in answers | Chile profile example | Mexico profile note |
|---|---|---|---|
| Document catalogue | Which documents exist and with which required data? | Boleta, factura, nota de crédito | CFDI types [V S-MEX-02] |
| Numbering model | Are numbers pre-authorised ranges leased to instances, or assigned by a provider at stamping? | Pre-authorised ranges (CAF) [V S-SII-04] | Assigned at stamping by the provider [U] |
| Offline issuance | Can a document be fully issued with no connection, or only queued? | Proposed: local signing with a leased range, unvalidated [U, OQ-2] | Queue only, stamp on reconnect [U S-MEX-01, S-MEX-07] |
| Submission | What is sent, in what envelope, to whom, by when? | Documents enveloped and signed in the cloud, then sent. Timing for offline-signed documents [U]. | Provider stamps and sends the authority a copy [V S-MEX-01] |
| Cancellation or correction | How is a document reversed? | Credit note [V S-SII-11 context, U details] | Cancellation with reason codes [V S-MEX-02] |
| Summary documents | When must individual sales be summarised? | After a contingency period [V S-SII-01] | Global CFDI for public sales [V S-MEX-04] |

A Mexico wrong assumption must not leak into the core: where the answer is "queue only", the checkout shows the same "pending" state it shows for any deferred document, and nothing else changes.

---

## 9. Main flows

All flows use country-neutral terms. A Chile profile example follows each flow. Mexico notes are short and mostly UNCONFIRMED.

Terms: fiscal document means the legal document of the country profile. Signing request means the request from a terminal to a signing-module instance. Sale means the commercial transaction. A sale produces one fiscal document, or none when the profile does not require one for that sale.

### 9.1 Connectivity states

| State | Terminal to branch server | Branch server to cloud | Terminal to cloud | Signing used | Contingency level |
|---|---|---|---|---|---|
| S0 | up | up | up | Local signing module | N0 |
| S1 | up | down | down or unknown | Local signing module. Uploads wait. | N0 |
| S2 | down | not relevant | up | Cloud signing module (or hot standby if installed) | N1 |
| S3 | down | not relevant | down | None available | No document, sale blocked |
| S4 (store with no server) | not applicable | not applicable | up | Cloud signing module | N0 for that topology |
| S5 (store with no server) | not applicable | not applicable | down | None available | No document, sale blocked |

N0 and N1 are the levels of the contingency proposal in section 9.6. N2 was removed in round 7: with no instance reachable no document is issued and the sale is blocked. They are an analyst proposal and are not validated with the tax authority [U].

Who reports the state (decision round 5, contract K9). The state is self-reported by the node that can observe it, in its heartbeat. Online and offline are never self-reported: the cloud derives them from a missing heartbeat for N seconds (N is configuration, with hysteresis, `02-technical-architecture.md` section 3.4).

| State | Who can report it while it lasts | What the fleet read model sees |
|---|---|---|
| S0 | The branch server and each terminal (the branch server relays the terminal heartbeats) | All nodes online, state S0 |
| S1 | Nobody. The store uplink is down, so no heartbeat leaves the store | All nodes of the store go silent and are derived offline after N seconds. The last reported state and the age of the last heartbeat are shown. The cloud cannot tell S1 from a power failure of the store |
| S2 | The terminal, directly to the cloud over the HTTP fallback | A terminal heartbeat with state S2 arrives while the branch server heartbeat is present or missing |
| S3 | Nobody | The terminal goes silent and is derived offline. S3 is known only from the first heartbeat after recovery |
| S4 | The terminal, directly to the cloud | Terminal online with state S4 |
| S5 | Nobody | The terminal goes silent and is derived offline |

A node reports the state it believes from its own authenticated probes (`02-technical-architecture.md` section 6.9). A terminal that cannot reach the branch server and cannot reach the cloud reports nothing, so its offline status is always derived and never reported. The same rule gives the signing level N0 or N1 that the dashboard shows (K9 keeps the value N2 in its schema and nothing emits it): it is the last level reported.

### 9.2 Online sale

```mermaid
sequenceDiagram
    autonumber
    actor C as Cashier
    participant T as Terminal checkout app
    participant L as Terminal local replica and journal
    participant M as Signing module (local or cloud)
    participant S as Sync
    participant Q as Outbox and fiscal bridge
    participant A as Tax authority

    C->>T: Scan or search item
    T->>L: Resolve code, presentation, price snapshot, tax category
    L-->>T: Item and price from replica
    C->>T: Tender and confirm
    T->>L: Write sale draft and signing request with idempotency key
    T->>M: Signing request
    M->>M: Check device scope and limits, assign number, build and sign document
    M-->>T: Signed document and number
    T->>L: Write response to the journal
    T-->>C: Print receipt and open drawer
    T->>S: Upload sale event (idempotency key)
    S-->>T: Accepted
    M->>Q: Signed document through the outbox
    Q->>A: Enveloped submission
    A-->>Q: Status
    Q-->>S: Status for the document
```

Key points:

- Prices come from the local replica, so the sale does not wait for the master unit even when "online".
- The request is written to the journal before it is sent. The response is written before printing (docx 5.3, 5.7).
- The sale upload and the document submission are separate, asynchronous steps. A slow tax authority never blocks the lane.
- The sale carries the idempotency key (terminal identity, a monotonic local sequence, and a unique id), so the server accepts it once.

Chile profile example: the signing request is for a boleta. The branch server assigns the next number from its leased range for boleta, builds the stamp element, signs the individual document, stores it and queues it. The cloud later builds and signs the sending envelope and sends it to the authority (D9). Whether a boleta may be signed locally and sent later is UNCONFIRMED (OQ-2).

Mexico note: the cloud step stamps through a certified provider before the document is final. Offline, the sale completes with a "pending stamping" state [U S-MEX-01].

### 9.3 Numbering authorization and fiscal-number assignment: four separate processes

The brief requires distinguishing four processes. They have different owners, timing and failure modes.

| # | Process | Owner | When | What can go wrong |
|---|---|---|---|---|
| 1 | Numbering-authorization administration | Fiscal configuration service in the cloud (platform side) | Rarely: request, receive, store, rotate, expire, annul unused numbers | Expiry, wrong quantity, lost custody, key exposure |
| 2 | Fiscal-number assignment | Each Signing Module instance for its own sub-range. The cloud service leases sub-ranges. | At every issuance, and when a range is replenished | Duplicate numbers, gaps, exhaustion, a clone repeating numbers |
| 3 | Document issuance and signing | Signing Module instance | At every sale that needs a document | Signing fails, clock error, expired certificate |
| 4 | Submission to the tax authority | Outbox, cloud queue, fiscal bridge | Asynchronously, with retries | Rejection, timeout, deadline |

The existing Chile profile bridge covers only issuance and submission, is stateless, and takes the authorization material in each payload. It does not do process 1 or 2 (`architecture.md`, citing `DTE-SII-BRIDGE/docs/api-spec.yml`).

```mermaid
sequenceDiagram
    autonumber
    participant AU as Tax authority
    participant CF as Fiscal configuration service (cloud)
    participant MS as Signing module instance (store)
    participant MC as Signing module instance (cloud)
    participant OB as Outbox and fiscal bridge

    Note over CF,AU: Process 1. Numbering-authorization administration
    CF->>AU: Request authorization for N numbers of a document type
    AU-->>CF: Authorization file with range and expiry
    CF->>CF: Store encrypted, record available numbers

    Note over CF,MC: Process 2. Fiscal-number assignment (sub-range leases)
    CF->>MS: Lease exclusive sub-range, encrypted with the instance key, with expiry of the lease
    CF->>MC: Lease a different exclusive sub-range
    MS->>CF: Report consumption and request replenishment when low

    Note over MS: Process 3. Issuance and signing
    MS->>MS: Take next number in one transaction with the signed document and the outbox entry

    Note over MS,AU: Process 4. Submission
    MS->>OB: Outbox entry
    MC->>OB: Outbox entry
    OB->>AU: Sign envelope in the cloud and send
    AU-->>OB: Accepted or rejected
```

Rules of the model (design decisions, mostly from docx 5.6):

1. Each signing-module instance owns an exclusive sub-range per document type. Sub-ranges of the local instances, of the standby, and of the cloud instance never overlap.
2. The instance gives numbers in order to all its terminals. Terminals do not choose numbers. No range is split per terminal (D4).
3. The counter is stored in a transactional store before the response goes out. A power cut may skip a number but never repeats one.
4. The cloud instance increments its counter atomically, because several serverless executions can sign at once.
5. Unused numbers are a balance to report and, where the country requires, to annul. The quantities leased per document type are configurable per tenant and store (section 4.3).
6. Alerts: low balance, authorization about to expire, unused balance, number gap.
7. Exclusivity per instance is a design constraint of this product. It is not a rule of any tax authority that was opened [U, docx 5.6].

Chile profile example (Chile profile terms): the authorization is the CAF, requested by the authorized signatory in a quantity of folios, kept in safe custody, and unused folios must be annulled [V S-SII-04]. Validity is six months for CAFs authorized from 2018-07-01 [V S-SII-14], while another page warns about a 24-month "old CAF" message. The two are not reconciled [U S-SII-12, S-SII-14]. Whether one CAF may be split across several instances, or must be one per establishment, is UNCONFIRMED (OQ-3). The fallback in that case is one CAF per instance.

Mexico note: there is no pre-authorised range. The provider stamps. Process 2 reduces to a local series and an identifier assigned at stamping [U].

Challenge to the brief: the brief wants fiscal-number quantities (Chile profile term: folios) configurable "per terminal" and distributed per terminal. With one authority per signing-module instance, the unit of configuration is the instance (the store, or the cloud), and terminals never hold ranges. A terminal-level setting remains only as an alert threshold or a cap (for example, a maximum number of documents a lane may request per hour). Options below.

#### Options: where the fiscal-number authority lives

| Option | Description | Pros | Cons | Cost (qualitative) | Verdict |
|---|---|---|---|---|---|
| F-A. Terminal requests ranges from a central service (brief alternative A) | Each terminal leases a range from the cloud and signs locally with the key. | Works with no store server. Simple topology. | Every terminal holds keys (24 copies in the example). A stolen lane is a key theft. Range exhaustion per lane. Offline lanes need pre-leased ranges. Many gaps. | Medium | Rejected (decision D1 removes the key from terminals) |
| F-B. Branch server distributes ranges to terminals (brief alternative B) | The server leases ranges to terminals, which sign. | Fewer cloud calls. | Terminals still hold keys. Same risk as F-A. | Medium | Rejected (D1) |
| F-C. One authority per signing-module instance, terminals request signatures (decided) | The local instance on each branch server serves all lanes. A cloud instance serves online POS and fallback. Optional hot standby with its own sub-range. | Keys in few controlled places. No range split per lane. Fewer gaps. Same API for local and cloud. | A branch server becomes a single point of failure for signing, mitigated by cloud instance and standby. More instances to protect (up to 9 in the example). Needs a signing-module hardware baseline. | Medium to high (servers, operations) | Recommended. Decided in D1, D4, D5, D7 |
| F-D. Cloud only | Only the cloud instance assigns and signs. | One authority and one place for keys. | Signing stops with the internet. Weak for medium connectivity. | Low | Only for customers with reliable connectivity |
| F-E. Deferred document | The sale completes and the document is signed later. | No offline signing. | May not be acceptable at a checkout. Depends on the authority [U]. | Low | Rejected (round 7). No N2: the sale is blocked when no instance is reachable (section 9.6) |

Recommendation: F-C, as decided. What would change it: a tax-authority ruling that numbers must be exclusive per point of sale and not per software instance, a ruling that signing must not happen outside a certified environment, a failed hardware proof of concept, or a certificate issuer contract that forbids copies in several servers (docx 5.12 point 2). In those cases the fallback is F-D with cloud signing only, or one authorization per instance.

### 9.4 Offline sale (local signing, journal, idempotency)

Two different cases are covered. Offline relative to the cloud (the branch server is up) is the normal case and does not change signing. Offline relative to every signing-module instance is the contingency case (section 9.6).

```mermaid
sequenceDiagram
    autonumber
    actor C as Cashier
    participant T as Terminal checkout app
    participant J as Terminal journal
    participant M as Local signing module
    participant S as Sync
    participant Q as Outbox

    Note over T,S: Cloud link is down, branch server reachable
    C->>T: Sale and tender
    T->>J: Write request with idempotency key (status: sent)
    T->>M: Signing request over the local network
    M-->>T: Signed document and number
    T->>J: Write response (status: done)
    T-->>C: Receipt
    M->>Q: Signed document queued in the outbox
    Note over T,S: Link restored
    T->>S: Upload sales and journal
    S->>S: Check idempotency key, accept once
    S-->>T: Accepted or already-known
    M->>S: Reconcile journal (signed numbers vs terminal records)
    S-->>M: Orphans and gaps list
    Q->>Q: Send queued documents, retry with growing delay
```

Situations (docx 5.7, summarised):

| Situation | Behaviour |
|---|---|
| The terminal sends a request and gets no answer | The journal has a request without a response. The terminal retries with the same idempotency key and receives the same document and number. No second number is used. |
| The terminal restarts in the middle | On start it checks requests with no response and asks the instance by key. |
| The instance signed but the terminal never recorded the response | At reconciliation the instance finds a number not present in any terminal journal and marks it "orphan" for recovery or annulment. |
| The branch server loses its database | It is restored from backup, then asks the cloud and the terminals for their last known numbers and takes the highest. Doubtful numbers are skipped. The counter never goes back. |
| A terminal is lost or stolen | Its credential is revoked on the instance, with immediate effect in the local network. The journal contains no keys. |

Chile profile example: sales continue and are signed by the local signing module with boleta numbers from its leased range. Documents are queued, then submitted when the link is back. The authority states every boleta must be sent [V S-SII-07]. The submission deadline for documents signed offline is UNCONFIRMED (OQ-2).

Mexico note: a sale with a named customer is saved with state "pending stamping". Public sales go to a global document [U S-MEX-01, V S-MEX-04].

### 9.5 Local failure behaviours and sale-level rules

| Rule | Detail |
|---|---|
| One sale, one fiscal document at most | A sale links to exactly one fiscal document in the journal. Duplicates are detected at reconciliation. |
| Sale sequence is local and monotonic | Each terminal numbers its sales. The tuple of terminal identity, sequence and unique id is the idempotency key. |
| Clock | Documents carry a time. An instance refuses times earlier than its last signature or far from the last trusted time from the cloud (docx 5.10). |
| Visible status | The cashier sees a sync indicator: synced, queued, in doubt. The supervisor sees a list of in-doubt items. |
| Limits | Maximum offline duration, number of pending documents and amount per pending sale are configurable (section 4.3). |

### 9.6 Signing-module failover and contingency levels (N0, N1; N2 removed in round 7)

The business has no contingency policy (Q9). The levels below are an analyst proposal. They are not validated with the tax authority or an accountant [U, OQ-4].

| Level | Situation | Behaviour | Status |
|---|---|---|---|
| N0 | Normal. The local instance is up (cloud link may be down). | Sign with the local instance. | Proposed |
| N1 | Local instance down. The cloud instance or the hot standby is reachable. | The terminal switches automatically to the fallback and warns the supervisor. The documents of the country profile stay signable (Chile profile: boleta, factura, nota de crédito). | Proposed [U] |
| No instance available | Local, standby and cloud instances are all unreachable. | No document is issued and the sale cannot be completed. The cashier can suspend the cart and complete it when an instance is reachable. The N2 provisional voucher was removed by the user in round 7. | Decided (round 7) |

Every blocked sale attempt is written to the journal with time and reason and appears in the supervisor report. The fleet heartbeat contract K9 keeps the value `N2` in its schema, and nothing emits it.

If the authority requires the document at the moment of sale, the design needs a stricter number of standby servers or no tolerance for cloud-only stores. The authority guidance found (Chile profile) is a summary boleta after a power cut [V S-SII-01]. Its applicability to a third-party POS is not confirmed [U].

```mermaid
sequenceDiagram
    autonumber
    participant T as Terminal
    participant J as Terminal journal
    participant M1 as Local instance (primary)
    participant M2 as Fallback (hot standby or cloud instance)
    actor Sup as Supervisor

    T->>J: Request with idempotency key
    T->>M1: Signing request
    M1--xT: No answer within the timeout
    T->>M1: Query by idempotency key
    M1--xT: Still no answer
    T->>J: Mark request in doubt
    T->>M2: Same signing request with the same key
    M2-->>T: Signed document and a number from the fallback range
    T->>J: Record response and the instance that answered
    T-->>Sup: Warning: running on fallback
    Note over M1,M2: When the primary returns, reconcile in-doubt keys. If the primary also signed, one of the two documents is an orphan to annul or credit.
```

The in-doubt window is a real risk. The hot standby has a replicated database, which narrows but does not remove the window, because replication has a delay. The cloud instance cannot see the primary's counter at all. The options are in the table below.

| Option | Behaviour | Pros | Cons | Cost |
|---|---|---|---|---|
| D-1. Retry on the fallback after a short bounded wait | Accept that a double document is possible, detect at reconciliation, correct by the country mechanism. | Cashier is not blocked long. | A double legal document may exist for one sale. | Low to medium (correction effort) |
| D-2. Wait for the primary for a longer bounded time | The terminal waits and queries the primary. | Fewer doubles. | Longer queues at the lane. | Low |
| D-3. Synchronous replication to the standby | The standby never lags. | Almost no in-doubt window for standby. | Extra cost and a stricter network. Does not solve the cloud fallback. | High |

What would change the recommendation: a ruling that two documents for one sale are not correctable (moves to D-2 or D-3), or measured replication lag close to zero (favours D-3 for stores with a standby).

Recommendation (to validate): D-1 with a bounded wait that is configurable (a few seconds), combined with a clear rule that the terminal queries the primary by key before using the fallback. OQ-5 answer: the terminal resends the in-doubt request, so the mitigation in `02-technical-architecture.md` section 7.6 applies: sale-level idempotency checked centrally before a fallback instance assigns a new number, a hold window before the envelope, and an annulment path (withdraw an undelivered, unsubmitted document, or issue a credit note). The legal form of the correction is country-specific and stays UNCONFIRMED (OQ-4).

Challenge to the brief: the brief says two terminals must never use the same fiscal number (the brief's word is folio, a Chile profile term). This holds with one authority per instance, but the failover case shows a stronger risk: one sale producing two documents with different numbers. That must be a first-class case of the design and reconciliation.

### 9.7 Price update propagation

```mermaid
sequenceDiagram
    autonumber
    actor PM as Price manager
    participant MU as Product master unit (price engine and feed)
    participant SY as Sync service and hint gateway (cloud)
    participant BS as Branch server
    participant T as Terminal
    participant FL as Fleet read model (tenant administration unit)

    PM->>MU: Change a price or a price rule with an effective-from date
    MU->>MU: Validate, version, write history and audit, commit (t0 is the commit time of the price version)
    SY->>MU: Cheap query for the latest seq of the store
    MU-->>SY: The new latest seq, no data
    SY-->>BS: Hint with the new seq only, over the connection the branch server opened
    BS->>SY: Pull the delta after its cursor
    SY-->>BS: Delta
    BS-->>T: Hint with the new seq only, over the local network
    T->>BS: Pull the delta after its cursor
    BS-->>T: Delta
    T->>T: Apply at once, keep the previous version (t1 is the time the terminal applied it)
    T-->>FL: Heartbeat with the cursor and the time it was applied, relayed by the branch server
    FL->>FL: Compute t1 minus t0, show stores and terminals behind the current version
```

Target (decision round 5, 2026-12-03): a price saved in the master is visible at the terminal within 20 seconds. Analyst reading, to confirm (OQ-23): the target applies under normal connectivity. A terminal that is offline is excluded and catches up when it reconnects, with the rules below. Visible means that the terminal holds the price version and has applied it to its local replica. It does not change the effective-from rule: a price still takes effect at its effective-from time.

Measurement: the clock starts at the commit of the price version in the master and stops when the terminal applies it. The technical definition, the exclusions and the budget per step are in `02-technical-architecture.md` section 6.12.

Rules:

- The price applied at the till is the price in the version the terminal holds at the time of sale. The sale line stores it (contract C5). A price valid from a future date is applied at that date even when the terminal is offline.
- The change hint is part of the MVP. The branch server opens an outbound connection to the cloud, so the store needs no inbound port. Terminals receive the hint from the branch server over the local network. A store without a branch server has its terminals reach the cloud directly. The hint carries only the new sequence number, never data, and the terminal pulls the delta through the normal sync.
- The hint is not needed for correctness. A terminal that misses it finds the change on its next poll. The hint is needed for the 20 second target, and the poll interval used when the hint is missing is derived from that target (`02-technical-architecture.md` section 6.12).
- Terminals report the version in use in their heartbeat (contract K9). A report lists the terminals not up to date, and the supervisor sees a "stale prices" indicator after a configurable age. The fleet dashboard of the customer console unit shows, for each store and terminal, how far the price version is behind.
- Optional policy per tenant: block selling when the replica is older than a maximum age (for example, to protect from outdated prices). Default: warn and continue (section 4.3, locked at tenant if the tenant wants it enforced).
- A price list change for store B does not alter store A. Price history and audit stay in the master unit.

Chile profile example: the retail price is shown as a tax-inclusive amount and the tax amount appears as a separate line on the document [V S-SII-10 for the separate tax line]. The inclusive display is a profile setting, not a platform constant.

### 9.8 Terminal enrolment

Decision round 5 (2026-12-03): terminals are created per store in the customer console unit (`CC_SUIT_TENANT_ADMIN`), and when the POS starts, the terminal determines which terminal it is by a unique 10-digit PIN. The PIN is the enrolment code of earlier drafts.

```mermaid
sequenceDiagram
    autonumber
    actor A as Tenant administrator
    participant TR as Terminal registry (tenant administration unit)
    participant ID as Identity issuer (platform admin unit)
    participant T as New terminal
    participant BS as Branch server (if any)
    participant MU as Product master unit

    A->>TR: Create terminal in a store, choose device profile
    TR-->>A: Terminal id and a unique 10-digit PIN, shown once
    A->>T: Type the PIN at the first start of the POS
    T->>T: Generate device key pair in protected storage where possible
    T->>TR: Present the PIN and the public key
    TR->>TR: Check rate limit, lockout, expiry and single use, find the terminal, bind it to its store
    TR->>ID: Request a device credential for tenant, store and terminal
    ID-->>TR: Device credential
    TR-->>T: Terminal id, store and device credential, the PIN is now spent
    T->>BS: Register with the local signing module using a local code
    BS-->>T: Terminal credential scoped to tenant, store and terminal
    T->>MU: Request catalogue snapshot (through sync)
    MU-->>T: Snapshot and version
    T-->>A: Ready (first sale allowed when snapshot, configuration and credential are present)
```

Rules: the PIN is unique per terminal, has 10 digits, is generated by the platform, is shown once to the administrator and is stored only as a keyed hash. It is single-use for enrolment and time-limited. After the exchange the terminal is identified by the device credential, not by the PIN. The administrator can reissue the PIN, which invalidates the old one and is audited. The terminal keeps no certificate or numbering-authorization key. Decommissioning revokes the device credential and archives the journal. A new device model or a re-install is a new enrolment. Moving a terminal to another store is a retirement plus a new terminal (section 2.2).

Analyst note, carried as a risk and an open question (OQ-20), not as an override of the decision: a 10-digit numeric PIN has about 33 bits of entropy, so it is weak as a credential. It therefore needs rate limiting, lockout, expiry and binding to the store, and it is exchanged for a device credential at first use instead of being the only credential at every start. The design is in `02-technical-architecture.md` section 8.8. If the user wants the PIN to be typed at every start, the single-use rule cannot hold and the risk grows.

Where the credential is issued is open (OQ-21). Local registration with the branch server (the local code in the diagram) is a separate step of the signing module and is not the PIN.

### 9.9 Till close and reconciliation

```mermaid
sequenceDiagram
    autonumber
    actor Ca as Cashier
    actor Su as Supervisor
    participant T as Terminal
    participant J as Terminal journal
    participant SY as Sync
    participant R as Reporting

    Ca->>T: Start closing the till
    T->>T: Compute expected amounts per tender from the journal
    alt Blind close configured
        T-->>Ca: Ask for counted amounts without showing expected
    else Open close
        T-->>Ca: Show expected amounts
    end
    Ca->>T: Enter counted amounts
    T->>T: Compute variance per tender
    alt Variance above the limit
        T-->>Su: Require supervisor approval and a reason
        Su->>T: Approve with credentials
    end
    T->>J: Write till-close record (provisional if there are unsynced sales)
    T->>SY: Upload close and sales
    SY->>SY: Reconcile terminal totals with received sales and issued documents
    SY-->>T: Close confirmed or differences found
    SY->>R: Till report and variance report
```

Rules:

- The till close is allowed offline. It is marked provisional until all sales of that till have been received and reconciled. This differs from the competitor that blocks the shift close while sales are unsynced [V S-DEF-04].
- Blind close by role, expected versus actual cash, and a maximum-difference rule requiring a manager are documented market features [V S-LOY-07, S-DEF-09, S-ODO-02].
- The day close of a store compares the sales received, the signed documents and the submitted documents. Anything missing is listed.
- Till operations (open float, cash in, cash out, close) are journal events with user and time.

---

## 10. Roles, permissions, audit, offline credentials

### 10.1 Scopes

Permissions are granted at tenant, store or terminal scope. A user can hold several role assignments, each with its own scope. A narrower scope never implies a wider one.

### 10.2 Roles and permissions (functional level)

Legend: T = tenant scope, S = store scope, L = terminal (lane) scope. "Yes" means allowed within the scope. "Limit" means allowed up to a configurable limit. "Approve" means can approve another user's action.

| Capability | Cashier | Supervisor | Store manager | Tenant admin | Price and catalogue manager | Fiscal administrator | Auditor | Platform operator |
|---|---|---|---|---|---|---|---|---|
| Sell and take payment | Yes (L) | Yes (L) | Yes (S) | No | No | No | No | No |
| Apply authorised discount | Limit (L) | Limit (S) | Limit (S) | No | No | No | No | No |
| Void line, cancel sale | Limit (L) | Approve (S) | Approve (S) | No | No | No | No | No |
| Returns and credit notes | Limit (L) | Approve (S) | Approve (S) | No | No | No | No | No |
| Open and close till | Yes (L) | Yes (S) | Yes (S) | No | No | No | No | No |
| Close with variance above limit | No | Approve (S) | Approve (S) | No | No | No | No | No |
| Change prices and price lists | No | No | No | Yes (T) if also a manager | Yes (T or S) | No | No | No |
| Change catalogue (products, barcodes) | No | No | No | Yes (T) | Yes (T) | No | No | No |
| See costs | No | No | Yes (S) | Yes (T) | Yes (T) | No | Yes (T) | No |
| Manage users and roles | No | No | Yes (S, own staff) | Yes (T) | No | No | No | No |
| Enrol, revoke terminals and devices | No | No | Yes (S) | Yes (T) | No | No | No | Yes (platform scope) |
| Configure store and terminal settings | No | No | Yes (S, within floor) | Yes (T) | No | No | No | No |
| Manage numbering authorizations, certificate, signing-module instances | No | No | No | Request only | No | Yes (legal entity) | No | No access to private material |
| See fiscal documents and statuses | Own sales (L) | Yes (S) | Yes (S) | Yes (T) | No | Yes (legal entity) | Yes (T) | Metadata only |
| See audit trail | No | No | Own store (S) | Yes (T) | No | Yes (legal entity) | Yes (T, read only) | Own platform events |
| Access tenant data for support | No | No | No | Grants | No | No | No | Time-boxed, with approval and audit |

The permission matrix is a proposal. The final role set depends on customer review.

### 10.3 Audit requirements

| # | Event class | Minimum content | Retention (configurable, per tenant) |
|---|---|---|---|
| A1 | Sale lifecycle (create, void line, suspend, recall, cancel, return) | Who, terminal, time, before and after values, reason | Tenant policy and country rules [U] |
| A2 | Discounts and overrides | Approver, limit exceeded, amount | Same |
| A3 | Price and cost changes | Who, old and new value, effective dates, price list | Same |
| A4 | Configuration changes | Level, key, old and new value, lock changes, effective date | Same |
| A5 | Fiscal events | Request key, number, document type, document hash, instance, result, orphan or annul actions | Country rules [U] |
| A6 | Numbering-authorization events | Request, receipt, lease, consumption, expiry, annulment, key access | Country rules [U] |
| A7 | Identity and device events | Login, failed login, enrolment, revocation, certificate renewal, offline login | Tenant policy |
| A8 | Till events | Open, float, cash in and out, close, variance and approver | Tenant policy |
| A9 | Support and platform access | Operator, reason, tenant, duration | Platform policy, visible to the tenant |
| A10 | Sync and reconciliation | Rejected duplicates, orphans, gaps, in-doubt items and their resolution | Tenant policy |

Audit records are append-only, time-stamped with the terminal time and the server time, and chained by hash for fiscal events so tampering is detectable (docx 5.10). Audit data is copied to the cloud whenever a connection exists.

### 10.4 Offline credentials and revocation (functional behaviour)

A terminal may be offline for long periods. The technical design (token format, storage, key protection) is for Deliverable 3. The required behaviour is:

| Topic | Required behaviour |
|---|---|
| Operator login offline | An operator that logged in before on that terminal can log in offline with a credential verified locally. Credentials are stored only as protected verifiers. The verifiers come from a POS-owned cashier operator directory synced to the terminal, with no UI in Phase 2 (round 7). Identity of people (staff, tenant administrators) stays in the platform admin unit. |
| First login offline | A user never seen by that terminal cannot log in offline. A supervisor-issued temporary credential may be allowed by tenant policy, with limits. |
| Permission snapshot | The terminal holds the user's permissions with a version and an expiry. After expiry the terminal asks for reconnection before new sales. The expiry is configurable (section 4.3). |
| Supervisor approval offline | Approvals are verified locally against cached supervisor verifiers. They are limited by amount and by time and listed in a report on reconnection. |
| User revocation | Takes effect on the next connection. For a terminal that never reconnects, the permission snapshot expiry bounds the exposure. The amount limits and the audit list cover the rest. |
| Device revocation | A revoked device is blocked immediately by the branch server in the local network. A terminal that is offline from both servers loses the right to sell when its lease (device authorization) expires. After expiry no new sale is started and open sales can be finished. |
| Lease expiry of a signing-module instance | An instance that cannot renew its lease stops signing after a configurable time (docx 5.10). Terminals are switched to the fallback. |
| Time | A terminal that detects a clock jump backwards raises a flag. Documents carry server-trusted time. |
| Lost terminal | Revoke on the branch server and the cloud. The local replica is encrypted. No fiscal key is on the terminal. |

Chile profile and Mexico profile influence only the retention and the fiscal-event rules, not these identity rules.

---

## 11. Supermarket checkout: functional scope for Phase 2

Detailed UI design (layout, shortcuts, screens) is a later deliverable. This section lists what the checkout must do and the principles it follows. Competitor evidence: none of the competitors documents a complete keyboard-first flow [U 11.3 c9], so keyboard-first operation is a design commitment and not a market-validated feature.

### 11.1 Functions

| # | Function | MVP | Note |
|---|---|---|---|
| K1 | Scan or search an item, identify the presentation | Yes | Multiple barcodes per presentation. Code resolution in the master. |
| K2 | Unit items and weighted items | Yes | Scale barcode patterns (weight or price) configurable per tenant. Manual weight entry. |
| K3 | Quantity edit, repeat-scan increment | Yes | Repeat scan adds one [V S-LOY-09, S-ODO-02]. |
| K4 | Authorised discounts | Yes | With limits and approval. |
| K5 | Promotions | Yes (applied) | Applied from price rules published by the master. Management of promotions is future. |
| K6 | Void line, cancel sale | Yes | With reason and approval above a limit. |
| K7 | Suspend and recall a sale | Yes | Local to the terminal, or store-wide when connected. |
| K8 | Open and close till | Yes | Section 9.9. Blind close by role. |
| K9 | Payment methods | Yes | Cash and external payment terminals. Methods per country profile and tenant. Mixed tender. |
| K10 | Receipts | Yes | Layout per country profile and tenant. |
| K11 | Tax documents | Yes | Boleta, factura, nota de crédito at checkout (Q9, Chile profile). A factura requires an identified customer. |
| K12 | Returns and credit notes | Yes | Linked to the original sale where possible. Offline returns are supported (section 12, R1). |
| K13 | Sales history | Yes | Terminal, store and tenant scope per role. Works offline for local data. |
| K14 | Till reconciliation | Yes | Section 9.9. |
| K15 | Customer lookup for invoices (Chile profile: factura) | Yes | Offline lookup from a local replica of customers needed for invoices. The customer module is future, so the MVP holds only identification data typed or cached at checkout. |
| K16 | Stock lookup | Partial | A read-only indication from the last synced balance if the inventory module exists. Not in the MVP. |
| K17 | Peripheral support | Yes | Printer, scanner, scale, drawer, payment terminal as device classes (Q7 open). |
| K18 | Status display | Yes | Connectivity, sync, signing level (N0, N1), master version age. |

Offline scope compared with the market: refunds, customer edits and stock view are limited offline in Loyverse, Odoo, Lightspeed and Square [V S-LOY-01, S-ODO-02, S-LIG-03, S-SQU-01]. The design aims at a wider offline scope (returns and credit notes offline), which is a differentiator proposal [U 11.4 d1].

### 11.2 Keyboard-first principles

1. Every frequent action has a key and a visible label. The mouse is never required in the sale flow.
2. The cursor always returns to the scan or entry field after each action.
3. Quantities are typed before or after the scan with a defined prefix key. Repeat-scan increments by one.
4. Search is incremental and shows the presentation (box, pack, unit) in the result so the cashier chooses the right one.
5. Errors are non-blocking where possible: a toast and a sound for unknown codes, a dialog only for decisions.
6. Supervisor approvals use a short credential entry without leaving the sale.
7. No action takes more than one confirmation unless it is destructive or financial.
8. Same keys on every terminal of a tenant. Key maps can be set per tenant, not per cashier (consistent training).
9. Touch operation is a secondary mode of the same screen. Android and tablet shells reuse the same flows (3.3).
10. Latency targets (scan to line displayed) are to be set after hardware is defined (Q7).

---

## 12. Risks causing financial or inventory inconsistency

| # | Risk | Where it arises | Consequence | Mitigation (functional) | Detection |
|---|---|---|---|---|---|
| R1 | Duplicate sale on sync | A terminal retries an upload after a timeout, or the terminal restarts mid-upload, or a journal is replayed. | Revenue and inventory counted twice, wrong till totals. | Idempotency key per sale (terminal identity, monotonic local sequence, unique id). The server accepts once and answers "already known". Journal records the state. Sale and fiscal document are linked. | Duplicate-key rejections report. Reconciliation of sales versus documents. No competitor documents this protection [U 11.3 c4]. |
| R2 | Fiscal-number duplication (Chile profile term: folio duplication) | Two instances share a range. A restored or cloned server repeats numbers. A failover double-signs the same sale (section 9.6). | A duplicated legal number or two documents for one sale. | One authority per instance with exclusive sub-ranges. The counter is stored before the response. Counter never goes back after a restore. Reconciliation of orphans. Bounded in-doubt window. | Orphan and gap reports. Duplicate-number rejections by the fiscal bridge (Chile profile: it answers `DUPLICATE_FOLIO`, per `architecture.md`). |
| R3 | Unit-of-measure drift | Stock or cost is held in presentations, or a presentation conversion is edited after sales exist. | Wrong stock and wrong cost, such as the butter case (bought per kg, stored in kg, sold in 250 g). | One base unit per product. Presentations are conversions only. Sale lines store quantity in sold unit and base unit. Conversion edits are versioned and effective-dated. | Differences between base-unit sales and sales in presentation units. Conversion change audit. |
| R4 | Price mismatch | A terminal sells with a stale price list, or with a price that differs from the receipt, or a price change takes effect at different moments in different stores. | Customer disputes, margin loss, tax errors. | Versioned price snapshot. Sale line stores the list and version applied. Effective-from dates. Heartbeat of the version in use and a stale-price warning. Optional block after a maximum replica age. | Report of terminals behind the current version. Price change audit. |
| R5 | Till variance | Cash counting errors, theft, a close made on unsynced data, an unrecorded cash-out. | Unexplained cash difference. | Blind close by role. Variance limits with supervisor approval and reason. Cash movements as journal events. Provisional close until reconciled. | Variance report per cashier and per day. |
| R6 | Rounding inconsistency | The displayed total differs from the signed document total. | Rejected or wrong documents. | Rounding rules are in the country profile, applied by one shared function in all units. The document total is derived from the same computation. | Test of totals before signing. A mismatch blocks signing. |
| R7 | Stale or revoked credentials used offline | A terminal or user is revoked while offline. | Unauthorised sales or approvals. | Lease expiry, amount limits, local verification, audit list on reconnection (section 10.4). | Offline-approvals report. |
| R8 | Certificate or numbering-authorization exposure | More instances hold the secret (up to 9 in the example). | Fraudulent documents. | Hardware baseline, sealed storage, lease expiry, revocation, no export operation, rotation, logging (docx 5.10). | Access logs, alarms, hash-chained audit. |
| R9 | Orphan or missing documents | The instance signed and the sale was lost, or the sale exists with no document. | Gaps or unreported documents. | Journal reconciliation, orphan queue with recover or annul actions. | Daily store close comparison. |
| R10 | Tenant data leak | A weak isolation setting. | Breach. | Requirements I1 to I9. Tested in Deliverable 3. | Isolation tests, audit. |
| R11 | Wrong country assumption | A Mexico rule is wrong. | Misbehaviour in a second market. | All country rules in the profile. Profile changes versioned and dated. Mexico statements UNCONFIRMED until sourced. | Review at country expansion. |
| R12 | Unvalidated contingency policy | N1 is not accepted by the authority. | Non-compliant documents at checkout. | Validate before implementation (OQ-4). N2 was removed in round 7. | Tenant setting review. |

---

## 13. Open questions and decisions needed

### 13.1 Decisions needed from the user

| Id | Decision | Options | Recommendation | Blocks |
|---|---|---|---|---|
| OQ-1 (answered) | Where do tenant registry and identity live? Answer of 2026-12-01: tenant (customer) creation is done by a separate back-office capability operated by the vendor's support and sales staff (a platform admin unit, a third unit besides the product master and the POS). Stores are created by the customer in self-service through the platform. | Options were (a) POS unit, (b) master unit, (c) a third unit. | Decided: a third unit. Consequence: the platform admin unit owns the tenant registry, entitlements and the country profile catalogue. D-R1 (answered 2026-12-03) then places the store registry in the customer console unit `CC_SUIT_TENANT_ADMIN`, which enforces the entitlement limit at store creation and publishes the store events (K3). The terminal registry moved to `CC_SUIT_TENANT_ADMIN` on 2026-12-03 (round 5). The POS unit keeps the device identity on the device and the enrolment handshake. The master unit consumes tenant and store identifiers (C9). Where human identity lives is still a proposal (ADR-005, `02-technical-architecture.md` section 3.6). | Closed. Deliverable 3 section 3. |
| OQ-9 | Standard for stores without a server: small supplied server, host terminal, or cloud only? | docx 5.8.1 alternatives 1, 2, 3 | Alternative 1, as proposed in the signing design. Not yet confirmed by the user. | Hardware costs, Deliverable 5 |
| OQ-10 | Hierarchy granularity: store only, store with warehouses, or a generic location node? | Table in 13.3 | Store as fiscal and commercial unit with one default stock location, warehouses added later. | Deliverable 4 |
| OQ-11 | Is the "applies to country" qualifier acceptable for tenant settings, or is a legal-entity level preferred? | P2 vs P3 (section 4.4) | P2 with the qualifier. | Config model |
| OQ-12 | Should the failover in-doubt policy (D-1, D-2, D-3) be chosen now? | Section 9.6 | D-1 with bounded wait, to validate. | Deliverable 3 |

### 13.2 Questions that need a tax authority, an accountant or a provider (not answerable from the repository)

| Id | Question | Status |
|---|---|---|
| OQ-2 | May a local signing module sign and number a document with no connection to the authority, with local numbers, and by when must it be sent? (Chile profile) | UNCONFIRMED. No page found (`00-market-analysis.md` 9.3). The docx names resolutions 74/2020 and 53/2022 to review (docx 5.12 point 1), not opened here. |
| OQ-3 | May one numbering authorization be split across several signing-module instances, or must there be one per establishment? (Chile profile) | UNCONFIRMED. Fallback: one authorization per instance. |
| OQ-4 | Is contingency level N1 acceptable to the authority and to the customer's accountant? | UNCONFIRMED. Q9 is answered by round 7: with no instance the sale is blocked. N2 was removed. |
| OQ-5 (answered) | When a signing request is in doubt at failover, what does the terminal do? Answer of 2026-12-01: it resends the request. Resending to a different signing instance can create a second fiscal number if the first instance had already signed. Consequence: the second document must be prevented by sale-level idempotency checked centrally and handled by an annulment path (`02-technical-architecture.md` section 7.6). | Closed for the terminal behaviour. How the extra document is corrected in each country profile is UNCONFIRMED and is tracked as OQ-17 in Deliverable 3. |
| OQ-6 | Does the certificate issuer's contract allow copies on several servers and in the cloud? | The signer accepts it (D8). The issuer contract is not reviewed (docx 5.12 point 2). |
| OQ-7 | Do cloud-managed key services support the signature algorithm the authority requires (this could decide custody in the cloud)? | UNCONFIRMED (docx 5.12 point 5). |
| OQ-8 | Mexico profile: what exactly must the offline flow do, and is every sale required to be stamped in real time? | UNCONFIRMED. No opened SAT page states a real-time rule [U S-MEX-04]. |

### 13.3 Options: hierarchy granularity (store versus warehouse)

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| H-A. Store is the only location | Store holds prices, terminals, fiscal binding and the stock location. | Simple. Matches the brief ("each store has its own inventory"). | A store with two warehouses, or a central warehouse that supplies stores, cannot be modelled without reworking. | Low | Not enough for transfers and warehouses |
| H-B. Store with optional child stock locations (proposed) | Store stays the commercial and fiscal unit. A stock location child (warehouse) appears with the inventory module. In the MVP each store has one default stock location. | Same hierarchy for the MVP. Warehouses added later without changing prices, terminals or fiscal binding. | One extra concept present from day one (the default stock location). | Low to medium | Recommended |
| H-C. Generic location node | A single "location" type with roles (selling point, warehouse, mixed) in a tree. | Maximum flexibility. | Mixes commercial and logistic concerns. Harder permissions and reports. Over-engineered for the MVP (YAGNI). | Medium to high | Not recommended now |

Challenge to the brief: the brief puts own inventory at the store level. With H-B the store owns prices, terminals and fiscal binding, while inventory belongs to its stock location. Warehouse-only locations (no checkout) can then exist without terminals or fiscal binding. What would change the recommendation: a first customer that sells from warehouses with no store, or one legal entity per warehouse.

### 13.4 Status of the unanswered baseline questions

| Id | Used here as |
|---|---|
| Q6 | Not used. The competitor set stays as in Deliverable 1. |
| Q7 | Device classes only. |
| Q8 | One illustrative sizing example in section 2.4. |
| Q10 | Terminals, stores and tenants are countable units. No pricing model assumed. |
| Q11 | Not assumed. Currency and language are profile settings. |
| Q12 | Assumed that no card data is stored (external payment terminals). Residency not assumed. |

### 13.5 Implications for later deliverables

- Deliverable 3: ADR-001 must test options against I1 to I9. The contract between the units (section 7), the sync contract, the failover policy (section 9.6), and the signing-module hardware baseline need ADR proposals. The ADR on fiscal numbering starts from F-C (section 9.3).
- Deliverable 4: the sale line (C5) and the base-unit rule (R3) are inputs. Warehouse extension point (H-B).
- Deliverable 5: the Mexico profile is configuration plus a new country plug-in (section 8.3). Hardware for stores without a server (OQ-9) is a cost item. Validation of OQ-2 to OQ-4 and OQ-17 is a prerequisite activity before building the signing module.

---

## Appendix A. Evidence used from Deliverable 1 and the signing design

| Topic | Where | Notes |
|---|---|---|
| Competitor hierarchy, configuration levels, isolation | `00-market-analysis.md` section 8 | Terminal-level configuration rarely documented. Isolation not described, except a marketing claim. |
| Offline sales and fiscal issuance separated | Section 9.1 and 9.2 | Only Defontana documents deferral explicitly [V S-DEF-03, S-DEF-04]. |
| Regulator positions | Section 9.3 | Chile profile: SII FAQs. Mexico profile: SAT portal pages. Rule numbering and CAF validity conflicts are noted there. |
| Country dimensions | Section 10.2 | Starting list for section 8 here. |
| Match, improve, differentiate | Section 11.6 | Source of the checkout principles and the offline scope. |
| Signing module design | `POS-comparativa-y-modulo-de-firma-offline.docx` section 5 (D1 to D12) | Binding decisions. Sections 5.12 items remain UNCONFIRMED. |
| Bridge contract (Chile profile) | `DTE-SII-BRIDGE/docs/api-spec.yml`, cited through `architecture.md` | Not restated from memory. Not changed. |
