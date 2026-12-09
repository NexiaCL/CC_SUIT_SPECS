# Deliverable 4: Phase 1 product master data model

Status: draft, in review (Deliverable 4 of job 003-pos-platform-discovery). **Part A (conceptual model) is the part under review now. Part B (logical model) is a proposal that depends on Part A and is pending user review of Part A. Nothing in Part B is final until Part A is accepted.** Deliverable 3 (`02-technical-architecture.md`, including the multi-tenancy ADR and the stack) is being written in parallel and is not referenced as accepted. This document does not decide the multi-tenancy option. It is designed to work under either of the two isolation options (section B2).
Analysis date and source access date: 2026-12-01 (UTC). Source ids (`S-XXX-nn`) point to `sources.md`. Evidence tags (VERIFIED, CLAIMED, UNCONFIRMED) are defined in `README.md` and are written here as `[V ...]`, `[C ...]`, `[U ...]`.
Language: English only. No code, no SQL, no DDL. The only code fences are Mermaid diagrams. Attribute types in Part B are engine-neutral type names (for example `DECIMAL(18,6)`), not column definitions.

## Assumptions relied on (by question id)

| Id | Assumption used in this document | Source | Label |
|---|---|---|---|
| Q1 | The POS platform is an independent SaaS product with its own product master. SAP B1 is an optional adapter behind a port (section B15). | `answers.md` | Decided |
| Q2 | Product master and POS are two separate deployable units in two future repositories. The master publishes a versioned catalogue and the POS never writes catalogue, price or cost data (contract C1 to C10 of `01-functional-architecture.md` section 7). | `answers.md` | Decided |
| Q3 | No customer is the sole basis of any design decision. Sizing figures in this document are labelled illustrative. | `answers.md` | Decided, used as example only (X9) |
| Q4 | Team skills allow MySQL or PostgreSQL. The model uses engine-neutral types and states where an engine difference matters (section B2.4). | `answers.md` | Decided, engine open |
| Q5 | Chile only for the MVP. Every country rule is configuration in a country profile. Mexico is the likely second market. | `answers.md` | Decided |
| Q7 | Hardware is not defined. Scale label formats are therefore configuration (scale patterns), not a hard-coded format. | `README.md` | ASSUMED, open |
| Q8 | Scale (tenants, SKUs per tenant, stores) is not defined. Sizes in section B13 are illustrative. | `README.md` | ASSUMED, open |
| Q9 | At checkout only three document types are needed for now. This model only needs the tax category of a product, so it does not depend on the document types. | `answers.md` | Decided |
| Q10 | The commercial model is open. Tenant, store and terminal stay countable. | `README.md` | ASSUMED, open |
| Q11 | Languages and extra currencies are open. The model has a currency per price list and a country profile, so extra currencies need configuration only. Product names are single-language in Phase 1 (open question OQ-D4-8). | `README.md` | ASSUMED, open |
| Q13 | Job 002 option C (own price model, SAP as an adapter) is **accepted**. The logical sketch of job 002 section 3.2 is reused and corrected (section B15.3). | `answers.md` | Decided |
| Functional | The functional architecture (`01-functional-architecture.md`) is in review. Its contract C1 to C10, risk R3 (unit drift) and the configuration precedence of section 4 are used as inputs. | `01-functional-architecture.md` | In review |

Open questions: OQ-D4-1 to OQ-D4-14 are in section A13 (they concern Part A). OQ-D4-15 to OQ-D4-28 are in section 20 (they concern Part B).

## 0. How to read this document

| Part | Sections | Reviewer question | Gate |
|---|---|---|---|
| Part A. Conceptual model | A1 to A13 | Are the concepts, the vocabulary and the relations right for the business? | Review first |
| Part B. Logical model (proposal) | B1 to B17, then sections 18 to 21 | Are the tables, types, keys and algorithms right? | Only after Part A is accepted |

Part A states business rules and shows numbers. Part B states the same rules as attributes, constraints and algorithms and gives every record used in the examples. The arithmetic of every worked example was recomputed with a small script. The output is in section 21.

**Interpretation notes (stated so that the reviewer can correct them).**

1. "The four examples": the brief names the butter case, the box of 12 units and the pack of 6 units. This document treats the four as E1 butter (bought per kg, stored in kg, sold as 250 g units), E2 pack of 6 units, E3 box of 12 units, and E4 the combined case that chains both conversions (a pack of 6 butter units of 250 g, which is 1.5 kg). E4 exercises "1 pack = 6 u" and "1 u = 250 g" together, as in the brief's conversion list. If the reviewer meant another fourth example, only the example, not the model, changes.
2. "Sections 5.1 to 5.6 of the brief": `brief.md` has no numbered subsections. This document maps 5.1 to 5.6 to the six design topics of the brief that concern the product master, in the order the brief lists them: 5.1 multi-tenancy, 5.2 product master, 5.3 multiple barcodes, 5.4 pricing engine, 5.5 costs, 5.6 inventory model. Section 19 is the traceability table. The brief item "4. Phase 1 data model" is covered by section 19 row 5.0.

---

# PART A. CONCEPTUAL MODEL

## A1. Purpose and scope of Phase 1

The product master is the catalogue unit of the platform (functional architecture section 7). It owns products, variants, presentations, units of measure, barcodes, tax categories, price lists, prices and the costs of items. It publishes them as a versioned, tenant-scoped catalogue. The POS unit consumes the catalogue and never writes to it.

| Built in Phase 1 (this model) | Extension points only (named, keyed, not built) |
|---|---|
| Product, variant, presentation, unit of measure, base unit, category, attributes | Stock balances, movement ledger, reservations, counts, warehouses, transfers |
| Barcodes (all types in the brief), scale label patterns | Lot and expiry tracking, serial numbers |
| Price lists, price entries with quantity scales, scopes, a minimal time-boxed price override | Promotion management (bundles, "buy N get M", mix and match, coupons) |
| Tax categories and rates driven by country profile | Tax filing, tax reports |
| Cost records (last cost, average cost), cost event history, preferred supplier reference | Supplier management, purchase orders, goods receipts, landed cost |
| Per-store assortment and stock policy (sellable flag, min and max in base unit) | Replenishment, picking, packing, ecommerce channels, loyalty |
| Audit log, change feed for sync, external references for adapters (the table only; the adapter itself is deferred, not in the MVP, D-R8) | ERP posting, accounting |

Challenge to the brief: the brief asks for inventory "per store, warehouse, product and presentation" with available, reserved, in-transit and physical quantities in the model. Those four quantities are derived values of a movement ledger and a reservation list. If they are stored as columns, they drift (risk R3 and R4 of the functional architecture). This model therefore builds no stock table in Phase 1, fixes the rule they must obey (stock and cost in the base unit of the variant, section A4) and reserves the keys (section B16). The inventory module adds the ledger without changing any Phase 1 table.

## A2. The five concepts and how they differ

The canonical definitions are in `README.md` (glossary). They are applied here without change. This section adds the distinction that matters for the data model: what each concept **answers**.

| Concept | Question it answers | Has its own stock? | Has its own cost? | Has its own barcode? | Has its own price? | Changes the base unit? |
|---|---|---|---|---|---|---|
| Product | What merchandise is this, for the business? | No (stock is per variant, section A4) | No | No | No | Declares the base unit |
| Variant | Which version of the product do I stock and sell? Differences change what is on the shelf. | **Yes** (one stock per variant) | **Yes** (one cost per variant) | Indirectly, through its presentations | Indirectly, through its presentations | No, inherits it from the product |
| Presentation | In which fixed or variable quantity does a variant reach the customer or the supplier? | **No** | **No**, derived from the variant cost | **Yes**, one or many | **Yes** | No. It is a conversion of the base unit |
| Unit of measure | In which named unit is a quantity expressed, with which decimal precision? | No | No | No | No | It is the thing the base unit is chosen from |
| Base unit | In which one unit are stock and cost held for a product? | Defines the unit of stock | Defines the unit of cost | No | No | n/a |

The practical test for the reviewer, for each real-life item:

1. If two items differ in a way that changes what the shop must keep on the shelf and count separately (salted versus unsalted), they are two **variants**.
2. If two items differ only by how much of the same stock they contain (250 g versus 1 kg, 1 unit versus a pack of 6), they are two **presentations** of one variant.
3. If two items are measured in different named units but are the same quantity (1 kg and 1000 g), they differ only in **unit of measure**. This is a pure conversion within one dimension (mass, volume, count, length).
4. A conversion between dimensions (one tin is 0.4 kg, one egg box holds 12 eggs) is **not** a unit-of-measure conversion. It belongs to the presentation of that product, because it is a fact about that product and not about the world.

### A2.1 Worked distinction

Butter is the running case, with a second product (canned tomatoes) to show a count product. All numbers are examples. The currency is shown as "currency units" in Part A. Part B uses the Chile and Mexico profiles.

| Level | Example | What is stored | What is not stored here |
|---|---|---|---|
| Product | "Butter" | Name, category, base unit = kilogram (precision 3 decimals) | Salted or unsalted, size, price, stock |
| Variant | "Butter, salted" and "Butter, unsalted" | One stock and one cost each, in kg | Pack size |
| Presentation of "Butter, salted" | "Bulk, per kg" (1.000 kg), "Portion 250 g" (0.250 kg), "Pack of 6 portions of 250 g" (1.500 kg) | Quantity of base unit contained, barcode(s), price(s) | Any stock or cost of its own |
| Unit of measure | kilogram, gram | Name, dimension (mass), precision, factor to the reference unit of the dimension | Any product |
| Product | "Canned tomatoes 400 g" | Base unit = unit (count, precision 0) | Pack sizes |
| Presentation | "Single can" (1), "Pack of 6" (6), "Box of 12" (12) | Barcode, price each | Stock, cost |

Note what the model never does: it never stores "stock of the 250 g portion". The count of portions on the shelf is a derived figure (stock in kg divided by 0.250, rounded down).

Challenge to the brief: the brief says "product versus variant versus commercial presentation versus unit of measure (distinguish explicitly)" and later "stock per product and presentation". Those two statements conflict. Stock per presentation is the cause of unit drift. Stock is held per **variant** in the base unit of its product. The brief's "product" in the stock sentence is read as "stocked item", which is the variant. See section A12 for the options.

## A3. Conceptual entities and relations

Conceptual entities (business names). Part B turns each into one or more tables.

| Entity | One-line meaning | Owned by |
|---|---|---|
| Country profile | Versioned package of country rules: currency, minor digits, tax display, rounding, tax categories and rates | Platform |
| Store reference | Replica of the registry entry of a store, with its country | Registry (C9), replicated |
| Unit of measure | Named measure with dimension, precision and factor to the dimension reference | Tenant (seeded from a platform template) |
| Product category | Tree used for browsing, reporting, default tax and attributes | Tenant |
| Product | The merchandise, with its base unit | Tenant |
| Variant | A stocked version of a product. Every product has at least one (the default variant) | Tenant |
| Presentation | A commercial pack of a variant, as a quantity of the base unit | Tenant |
| Barcode | A code that identifies one presentation, with symbology and status | Tenant |
| Scale pattern | A rule that reads a scale-printed code (item code plus weight or price) | Tenant, optionally per store |
| Tax assignment | Which tax category applies to a product in a country | Tenant |
| Customer segment | A named group of customers used as a price scope (no customer record in Phase 1) | Tenant |
| Price list | Named set of prices with a currency and a tax mode | Tenant |
| Price list assignment | Which price list applies to which scope (tenant, store, terminal, segment) | Tenant |
| Price entry | Price of one presentation in one list, optionally from a minimum quantity, with validity, append-only versions | Tenant |
| Price override | Time-boxed price change on a scope (the minimal promotion data) | Tenant |
| Cost record | Current last cost and average cost of a variant per base unit | Tenant |
| Cost event | Append-only history of cost changes | Tenant |
| Supplier reference | Minimal pointer to a supplier (code, name, external key) | Tenant |
| Variant supplier | Preferred supplier link and last purchase price per purchase presentation | Tenant |
| Variant store setting | Per store: sellable flag, minimum and maximum stock in base unit, tax override | Tenant |
| Attribute definition | A configurable extra attribute (mandatory, optional or configurable) | Tenant |
| External reference | Maps an entity to a key in an external system (SAP B1 first) | Tenant |
| Change feed | Ordered list of changes for terminals | Tenant |
| Audit log | Append-only record of who changed what | Tenant |

```mermaid
erDiagram
    COUNTRY_PROFILE ||--o{ STORE_REF : "applies to"
    COUNTRY_PROFILE ||--o{ TAX_CATEGORY : "defines"
    UNIT_OF_MEASURE ||--o{ PRODUCT : "is base unit of"
    PRODUCT_CATEGORY ||--o{ PRODUCT : "groups"
    PRODUCT ||--|{ VARIANT : "has at least one"
    VARIANT ||--|{ PRESENTATION : "is sold or bought as"
    UNIT_OF_MEASURE ||--o{ PRESENTATION : "labels quantity of"
    PRESENTATION ||--o{ BARCODE : "is identified by"
    PRODUCT }o--o{ TAX_CATEGORY : "taxed as, per country"
    PRICE_LIST ||--o{ PRICE_ENTRY : "contains"
    PRESENTATION ||--o{ PRICE_ENTRY : "is priced by"
    PRICE_LIST ||--o{ PRICE_LIST_ASSIGNMENT : "is assigned through"
    STORE_REF ||--o{ PRICE_LIST_ASSIGNMENT : "scope"
    CUSTOMER_SEGMENT ||--o{ PRICE_LIST_ASSIGNMENT : "scope"
    PRESENTATION ||--o{ PRICE_OVERRIDE : "is overridden by"
    VARIANT ||--o{ COST_RECORD : "has cost"
    COST_RECORD ||--o{ COST_EVENT : "history"
    VARIANT ||--o{ VARIANT_SUPPLIER : "is supplied by"
    SUPPLIER_REF ||--o{ VARIANT_SUPPLIER : "supplies"
    VARIANT ||--o{ VARIANT_STORE_SETTING : "is configured per"
    STORE_REF ||--o{ VARIANT_STORE_SETTING : "store"
    TENANT ||--o{ SCALE_PATTERN : "configures"
    SCALE_PATTERN }o--o{ BARCODE : "reads item code of"
```

Reading the diagram: the central chain is Product to Variant to Presentation to Barcode and Price entry. Cost and (future) stock hang from the Variant. The Presentation never carries stock or cost.

Relation rules (business level):

| # | Rule |
|---|---|
| R-A1 | A product has exactly one base unit. All its variants and presentations convert to it. |
| R-A2 | A product has one or more variants. When a product has no variation, it has one default variant, so every presentation hangs from a variant in the same way. |
| R-A3 | A variant has one or more presentations. At least one presentation has the quantity of exactly one base unit, so that the base unit can always be sold or counted. |
| R-A4 | A presentation contains a fixed quantity of the base unit, or, for a variable-weight presentation, a variable quantity sold in steps. |
| R-A5 | A barcode identifies exactly one presentation. A presentation has zero, one or many barcodes. |
| R-A6 | A price belongs to a presentation and a price list. The same presentation can have different prices in different lists, stores, segments and periods. |
| R-A7 | Cost belongs to a variant in the base unit. A cost per presentation is always derived. |
| R-A8 | Everything above is owned by one tenant. No relation crosses tenants. |

### A3.1 Glossary

The five canonical terms (product, variant, presentation, unit of measure, base unit) are defined once in `README.md` and used here with the same meaning. This glossary adds the terms introduced by this document. No term redefines a canonical one.

| Term | Meaning in this document |
|---|---|
| Base quantity | The quantity of the base unit contained in one presentation (0.250 kg for a 250 g portion). |
| Quantity scale | The number of digits after the decimal point allowed for business quantities of a unit of measure. |
| Dimension | The kind of quantity a unit measures (count, mass, volume, length). Units convert to each other only inside one dimension. |
| Reference unit | The unit of a dimension with factor 1 (for mass, the gram). Other units state their factor to it. |
| Fixed and variable presentation | A fixed presentation has a set base quantity. A variable one is sold in a decimal quantity, in steps (weighed goods). |
| Default variant | The variant that exists for every product, also when the product has no variation. |
| Symbology | The barcode format (EAN-13, ITF-14 and so on). |
| Normalised code | The barcode in one comparable form (a 14-digit number for GTIN symbologies). |
| Scale pattern | A configurable rule that reads an item code and a weight or price from a code printed by a scale. |
| Price entry | The price of one presentation in one price list, from a minimum quantity, with an effective date. |
| Price override | A time-boxed price change on a scope. The minimal promotion data. |
| Scope | Where a price list or an override applies: tenant, store, terminal or customer segment. |
| Tax category | A named tax treatment of a country profile (standard, zero rate, exempt). The rate belongs to the category. |
| Country profile | A versioned package of country rules, selected through the legal entity of a store. |
| Costing scope | The level at which cost is kept: the tenant or the store. |
| Tombstone | A retired row that stays in the data and in the change feed so that terminals learn about the retirement. |
| Row version, change feed | A per-tenant increasing number on every change, and the ordered list of changes used for incremental download. |
| Extension point | A named key or rule that a future module will use. No table is built for it now. |

## A4. The base unit rule and the conversion model

### A4.1 The rule

1. Every product declares one **base unit** at creation.
2. **Stock** and **cost** of every variant of the product are held in that base unit and nowhere else.
3. Every presentation states how many base units it contains. It is a conversion and never a separate stock.
4. Every sale line, receipt line, issue and count line stores the quantity in the unit it was entered **and** in the base unit (contract C5 of the functional architecture).
5. The base unit and the quantity of a presentation do not change after creation. A mistake is corrected by retiring the presentation and creating a new one. Historic documents stay correct because they stored the base quantity at the time.

Challenge to the brief: functional risk R3 proposes that "conversion edits are versioned and effective-dated". The master cannot see sales (contract C1), so it cannot know whether a presentation was already used. An immutable quantity is simpler and safe. A versioned quantity would let the same barcode mean two quantities over time, which is the drift the rule is meant to prevent. What would change the recommendation: a real need to correct a factor while keeping the same presentation identity in open orders. That need would arrive with purchasing, and then an effective-dated factor on the purchase side only would be enough.

### A4.2 Two kinds of conversion

| Kind | Example | Where it lives | Why |
|---|---|---|---|
| Within a dimension | 1 kg = 1000 g, 1 litre = 1000 ml, 1 dozen = 12 units | Unit of measure: each unit has a factor to the reference unit of its dimension | It is universal. It does not depend on a product. |
| Across dimensions | 1 portion of butter = 0.250 kg, 1 egg box = 12 eggs, 1 can = 1 unit | Presentation: `base_quantity` | It is a fact about one product. |

A unit of measure therefore never converts "unit" to "kg". Only a presentation does. This removes the usual error of a generic table of arbitrary pairs of units (cycles, two paths with two answers).

### A4.3 Precision and rounding policy

| Item | Policy |
|---|---|
| Number type | Exact decimal everywhere. Floating point is never used for quantity, cost, price, tax or rates, in storage, computation or transport. In the sync and API contract, decimals travel as strings or integers of the minor scale, never as binary floating point. The SAP mirror uses a floating column for list prices (job 002, section 2.1). It is not copied. |
| Quantity scale per unit of measure | Each unit has a `quantity_scale` (digits after the decimal point allowed for business quantities). Examples: unit 0, kilogram 3 (resolution 1 g), litre 3. A quantity that is not a multiple of the resolution is rejected, not rounded. |
| Storage scale of quantities | 6 digits after the point, so that conversions (0.250 kg) and fractional presentations are exact. The business scale (above) is enforced on top. |
| Choosing the base unit | The base unit must be fine enough that every presentation of the product is an exact multiple of the base-unit resolution. If a presentation would need 1/3 kg, the base unit is gram. The model rejects a presentation whose base quantity is not representable at the storage scale. |
| Cost scale | Cost per base unit is stored with 6 digits after the point. Monetary amounts of documents and prices are stored with 4 digits after the point. Amounts shown or paid are rounded by the country profile (next row). |
| Rounding rule for money | One rounding step, at the rounding point of the country profile (line or document), with the rounding method of the profile (for example half up). All intermediate values are exact. Prices are not rounded before the profile says so. |
| Rounding rule for derived quantities | A quantity derived from an embedded price is rounded at the quantity scale of the base unit with half up, and the derivation is recorded (section B8.5). |
| Weighted average cost | Computed with exact intermediates, rounded once to the cost scale, with half up. The rule is in section B10. |
| Derived cost per presentation | Cost per base unit times base quantity. It is never stored as authoritative. It is displayed rounded to 4 digits. |

### A4.4 Business-level verdict on the four examples

Details, records and arithmetic are in Part B (sections B11 and B17). The verdict, in one table:

| Example | Base unit | Presentations | Verdict | Edge cases not handled well (what would change) |
|---|---|---|---|---|
| E1 Butter bought per kg, stored in kg, sold as 250 g | kilogram, 3 decimals | kg bulk = 1.000. Portion 250 g = 0.250 | **Supported** | Weight loss when cutting a block into portions, and fractional leftovers: see section B17 |
| E2 Pack of 6 units | unit, 0 decimals | single = 1, pack of 6 = 6 | **Supported**, price of the pack need not be 6 times the unit price | A pack of 6 different products is a bundle: see below |
| E3 Box of 12 units | unit, 0 decimals | box of 12 = 12 (same variant as E2) | **Supported**, one stock and one cost for single, pack and box | Same as E2 |
| E4 Pack of 6 portions of 250 g | kilogram | pack of 6 portions = 1.500 | **Supported** | Same as E1 |

Not handled by this model: a kit of different products (a future bundle entity with components), loss in transformation (a future repack document), and items sold by count but stocked by weight (catch-weight). Section B17 says what would change for each.

## A5. Barcodes (concept)

| Question | Answer |
|---|---|
| What does a barcode identify? | One **presentation**. The same variant sold as single, pack and box has three presentations and so at least three barcodes. |
| How many barcodes can a presentation have? | Many. Typical reasons: a supplier code and an own code, a label change, a second symbology, a case code (ITF-14). Lightspeed, Shopify and Odoo document several barcodes on one sellable item [V S-LIG-06, S-SHO-06, S-ODO-07]. |
| Which types? | The types of the brief: EAN-8, EAN-13, UPC-A, UPC-E, ITF-14, GS1-128, GS1 DataBar, and scale-internal codes with an embedded weight or price. Internal codes (a tenant's own numbering) are added because tenants have them (UNCONFIRMED as a need, it is an analyst inference [U]). |
| Are barcodes unique? | Within one tenant, a code identifies one presentation at a time. Across tenants, the same code is allowed. There is no global uniqueness (section A5.1). |
| What is a scale-embedded code? | A code printed by a weighing scale that contains an item code and a variable value (weight or price). The value changes on every label, so the code cannot be registered as a fixed barcode. It is read by a configurable **scale pattern** (digits, prefix, weight or price, decimals). Vendors differ and need per-tenant configuration [V S-BSA-07, S-DEF-07, S-LOY-04, S-ODO-04, S-LIG-06, S-SQU-07]. |
| What happens to old codes? | A code is retired, never removed. A retired code stays recorded so that an old label scanned in the shop gets a clear answer and so that it is not silently reused. |

### A5.1 Options: scope of barcode uniqueness

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| U1. Global | One code maps to one presentation in the whole platform | Matches the idea of a GTIN as a world-wide identity | Needs a shared registry across tenants. A tenant could learn that another tenant sells a code (information leak). Breaks under database per tenant. Real tenants reuse supplier codes, mistype and use internal codes in restricted ranges, so the first conflict blocks onboarding. | High | Rejected |
| U2. Per tenant (proposed) | Unique among the active codes of one tenant | Isolation preserved. Works under shared database and database per tenant. Same code in two tenants is allowed. | The platform cannot detect that two tenants use one code for different goods (not needed). | Low | **Recommended** |
| U3. Per store | Unique per store | Allows different meanings per store | A chain with one master would get two products at one code. Terminal ambiguity. | Medium | Rejected, except for scale item codes which can be store-scoped (section B8) |

Recommendation: U2. What would change the recommendation: a platform service that sells verified GS1 data to tenants (a shared reference catalogue of GTIN). It would be a read-only platform reference table. It would not change the per-tenant rule.

Challenge to the brief: the brief says "without duplicates across tenants and within a tenant". Duplicates across tenants are not a defect. Forbidding them would create the cross-tenant leak and the onboarding blocker above. The rule is: no duplicate **within** a tenant, and none is forced across tenants.

## A6. Pricing (concept)

| Concept | Meaning |
|---|---|
| Price | The amount for one presentation, from a minimum quantity, in a price list, valid for a period. |
| Price list | A named set of prices with one currency and one tax mode (price includes tax, or price excludes tax). |
| Scope | Where a list applies: the tenant, a store, a terminal or a customer segment. |
| Quantity scale | Several prices for the same presentation in the same list, one per minimum quantity. The largest minimum quantity not above the sold quantity wins. |
| Price override | A time-boxed price change (fixed price, percent off or amount off) on a scope. It is the minimal data of a promotion. Managing promotions (campaigns, bundles, coupons, stacking) is a future module. |
| History | Prices are never changed in place. A change adds a new version. Past versions stay readable. |

Evidence: per-store or per-scope price lists are documented by Bsale, Lightspeed (price books by outlet, group, dates and tiers), Odoo (pricelists per POS), Loyverse and Square [V S-BSA-08, S-LIG-07, S-ODO-08, S-LOY-06, S-SQU-10].

Rules at the concept level:

1. The same presentation can have a different price per store, segment and period.
2. A price list states whether its prices include tax. The tax mode is stored per list, and the default of a new list comes from the country profile (not from a platform constant).
3. Rounding is applied at the rounding point of the country profile, once.
4. A price change takes effect at its effective-from time, also when a terminal is offline (functional section 9.7).
5. The price that was applied to a sale is recorded on the sale line, with the version it came from (contract C5). The master keeps the history that explains it.

### A6.1 Options: how to store price changes

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| P-A. One current price per presentation and list | Update in place, history in an audit log | Smallest | Cannot answer "what was the price at time T" without replay. Future-dated prices need a second mechanism. Offline terminals cannot hold a future price. | Low | Rejected |
| P-B. Append-only versions with effective dates (proposed) | Each change is a new row with an effective-from time. The latest version effective at time T applies. | Time travel, future-dated changes, offline use, audit by construction | More rows. Query needs "latest effective version". | Medium | **Recommended** |
| P-C. Event sourcing of all price commands | Store commands, derive state | Maximum audit | Over-engineered for a catalogue | High | Rejected |

What would change the recommendation: a tenant with millions of price changes per day. Then old versions are archived by age, with the same logical model.

## A7. Costs (concept)

| Concept | Meaning |
|---|---|
| Purchase price | What the supplier charges for a purchase presentation (for example per kg, per box). It belongs to the supplier relation and to a purchase presentation. |
| Inventory cost | The cost per base unit that the business assigns to stock and to cost of goods sold. It belongs to the variant (and to the costing scope, store or tenant). |
| Sale price | What the customer pays. It belongs to the price list. |
| Last cost | Cost per base unit of the most recent receipt. |
| Weighted average cost | Cost per base unit averaged over stock on hand and the new receipt, weighted by quantity. |
| Preferred supplier | The supplier proposed for the variant. It is a reference only in Phase 1 (supplier management is future). |
| Cost per presentation | Cost per base unit times the base quantity of the presentation. Derived. |

The three amounts are different and are never stored in one field. The relation: **purchase price per purchase presentation** divided by the base quantity of that presentation gives the **receipt cost per base unit**, which feeds **last cost** and, with the quantity on hand, the **weighted average cost**. The **sale price** is independent. Margin is a report that compares sale price (net of tax) with cost per presentation.

Challenge to the brief: the brief lists "weighted average cost" as part of the product master. The average needs the quantity on hand, which the product master does not own (inventory is future). Phase 1 stores the current average and its history, and defines the rule (section B10). The inventory module will compute it at posting time with the quantity it holds, using the same pure function. Until then, the average comes from an import (the SAP adapter) or a manual entry. Costs are never sent to terminals (contract C6).

### A7.1 Options: inventory cost method

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| C-A. Last cost only | Cost is the last receipt cost | Trivial | Margin swings with every receipt | Low | Kept as an attribute, not as the method |
| C-B. Weighted average (proposed default) | New average on each receipt | Stable. Needs one number per variant and scope. Works with base-unit stock. | Not exact for tax or audit rules that require FIFO (UNCONFIRMED per country [U]) | Low to medium | **Recommended default** |
| C-C. FIFO layers | One layer per receipt | Exact for expiry goods and some tax rules | Needs lots and an inventory ledger. Cannot exist before the inventory module. | High | Extension point (cost method per country profile or tenant) |
| C-D. Standard cost | Fixed cost revalued periodically | Control | Needs variances accounts | Medium | Not now |

What would change the recommendation: a country profile or a customer that requires FIFO. The cost event history already carries what a layer needs (quantity, unit cost, document).

## A8. Inventory room (concept)

Not built in Phase 1. The model reserves the rules so that nothing built now is wrong when inventory arrives.

| Quantity (brief) | What it is | How the future module obtains it | Stored? |
|---|---|---|---|
| Physical (on hand) | Quantity counted or computed in the stock location, in base units of the variant | Sum of the movements in the ledger | Cached balance, rebuildable |
| Reserved (committed) | Quantity promised to an open order or suspended sale | Sum of open reservations | Derived |
| Available | On hand minus reserved | Computed | No |
| In transit | Quantity left one location and not yet received at another | Movements of type transfer-out without transfer-in | Derived |

Rules reserved now: quantities are in base units of the variant, each movement carries the presentation and the quantity entered (traceability), stock lives in a stock location, each store has one default stock location in the MVP (functional option H-B, section 13.3), and adjustments and counts post movements of their own type. Section B16 lists the future entities and their keys.

Per-store settings that are master data and are built now: sellable flag, minimum and maximum stock in base units (section B3.9).

## A9. Variable-weight, fractional and decimal products

| Product kind | How the model represents it |
|---|---|
| Counted item (can, bottle) | Base unit with scale 0. Presentations are whole numbers of base units. |
| Weighed item (cheese cut at the counter) | Base unit kilogram. One **variable** presentation of base quantity 1.000 with a minimum increment (for example 0.005 kg). The quantity sold is a decimal number of that presentation. |
| Pre-packed weighed item (scale label) | A **variable** presentation reached through a scale pattern. The label carries weight or price. |
| Fractional count (half a pizza, 0.5 unit) | Base unit with scale 1. Not recommended unless the business sells fractions. |
| Decimal measure (fabric by the metre, liquid by the litre) | Base unit with the scale the business needs (metre 2, litre 3). |

A presentation is `FIXED` (the quantity is its base quantity) or `VARIABLE` (the quantity sold is a decimal count of the presentation, in steps of a minimum increment). Square, Lightspeed and Loyverse document fractional or by-weight sale on a stocked item [V S-SQU-06, S-LIG-05, S-LOY-05].

## A10. Attributes: mandatory, optional, configurable

| Class | Meaning | Examples | Who can change the class |
|---|---|---|---|
| Core mandatory | Needed by the model and cannot be removed | Product code, name, base unit, variant code, presentation base quantity, barcode code and symbology, price entry amount | Nobody (platform) |
| Core optional | Part of the model, may stay empty | Description, category, brand reference, weight and size of the presentation | Nobody. Tenant may make the field mandatory (below) |
| Configurable mandatory | Extra attribute a tenant declares and requires | "Country of origin" required for food | Tenant |
| Configurable optional | Extra attribute a tenant declares | "Shelf life days", "Organic" | Tenant |
| Variation axis | Configurable attribute that distinguishes variants | "Size", "Flavour" | Tenant |

A tenant can mark a core optional field mandatory for its own users (a validation rule), never the reverse. Attribute definitions are data (section B3.10), validated when a product is saved. The terminal receives only attributes flagged as visible at the POS.

### A10.1 Options: how to store extra attributes

| Option | Description | Pros | Cons | Cost | Verdict |
|---|---|---|---|---|---|
| X-A. Generic key-value table (EAV) | One row per attribute value | Query by attribute is possible | Many rows, slow to sync and read, hard to type. | Medium | Rejected |
| X-B. Structured document column validated by definitions (proposed) | One document field per entity, keys and types defined in the attribute definition table | One row per entity. Fast sync. Works in MySQL and PostgreSQL. | Filtering by an attribute needs an extra index later | Low | **Recommended** |
| X-C. Real columns added per tenant | Schema change per tenant | Fast and typed | Schema drift between tenants. Impossible with a shared schema. | High | Rejected |

What would change the recommendation: reports that filter on a configurable attribute at scale. Then the chosen attributes are promoted to derived indexed columns.

## A11. Tax information driven by country profile

| Rule | Statement |
|---|---|
| T1 | A product has no tax rate. It has a **tax category** per country (for example "standard", "zero rate", "exempt"). The rate belongs to the category in the country profile with effective dates. |
| T2 | The platform default has no country. A country profile defines currency, minor digits, price tax mode, rounding and tax categories and rates. A store takes its country from its legal entity (functional section 4.1). |
| T3 | A price list states whether prices include tax. The default for a new list comes from the profile. |
| T4 | A variant can override the tax category per store (per-product and per-store overrides appear in the dimensions of `00-market-analysis.md` section 10.2). |
| T5 | More than one tax on a product (for example a specific tax on some goods) is possible by assigning more than one category. The stacking order is a country rule and is UNCONFIRMED for both profiles [U] (open question OQ-D4-6). |
| T6 | Chile and Mexico statements follow the evidence rule. A rate without a source in `sources.md` is UNCONFIRMED. |

Evidence used by the example profiles: Mexico general rate 16% charged separately [V S-MEX-05], an amount printed in the form "MXN 100.00" [V S-MEX-04] (used only as an indication of two minor digits, the minor-digit rule itself is UNCONFIRMED [U]). Chile: the tax amount appears as a separate line on the receipt [V S-SII-10]. The Chile rate, the number of minor digits of the Chilean peso and the rounding rule are not in `sources.md`. They are UNCONFIRMED in this document [U].

Prior art on price display: Vendus prices are tax-inclusive [V S-VEN-08], Defontana offers a gross-invoice option [V S-DEF-09], Loyverse lets tax be included or added per item and store [V S-LOY-13].

## A12. Design topics with options (X7)

The topics of sections A5, A6 and A7 each carry their option tables. The remaining topics are here.

### A12.1 Options: where the presentation lives and how stock is kept

| Option | Description | Pros | Cons | Cost | Fit with the brief |
|---|---|---|---|---|---|
| S-A. Stock per presentation | Each pack has a stock | Simple to explain | The butter case breaks: 3 stocks for one kg of butter, no automatic link. Drift (R3). | Low at start, high later | Violates the base-unit rule |
| S-B. Separate sellable items linked by a conversion (Square stock conversion, Loyverse composite item) | A base item holds stock. A second item sells a quantity of it. | Documented by competitors [V S-SQU-04, S-LOY-19, S-LOY-21] | Two item records for one product, so price, barcode and attributes are duplicated, and the link is optional | Medium | Close |
| S-C. Packaging on a product with its own barcode and quantity (Odoo) | Product has packagings | Documented [V S-ODO-07] | In Odoo stock is in the product UoM, the sold unit [V S-ODO-06] | Medium | Close |
| S-D. Variant holds stock in the base unit, presentations are conversions (proposed) | Presentation is a first-class entity with barcode, price and quantity of the base unit | One stock, one cost, many sellable forms. Conversion is explicit and immutable. | A presentation entity and a default variant for every product | Medium | **Recommended** |

What would change the recommendation: a market where stock must be physically split (a sealed pack is a different physical object from loose goods) with real transformation steps. Then a repack document (future) converts one stock into another and the base unit stays one per variant.

### A12.2 Options: variant model

| Option | Description | Pros | Cons | Verdict |
|---|---|---|---|---|
| V-A. No variants, a product per version | "Butter salted" and "Butter unsalted" are two products | Simple | No shared attributes, no grouping, no axis | Rejected |
| V-B. Variants only when the product has axes | Products without axes have no variant, presentations hang from the product | Fewer rows | Two shapes of data. Every query and every sync has two paths. Stock key differs. | Rejected |
| V-C. Every product has at least one variant (proposed) | A default variant always exists | One shape. Stock key is always the variant. | One extra row per product | **Recommended** |

Challenge to the brief: the brief lists "product vs variant" as a choice. The better design is to remove the choice from the data: the variant always exists. Product is the catalogue concept, variant is the stocked concept.

### A12.3 Options: promotions in Phase 1

| Option | Description | Pros | Cons | Verdict |
|---|---|---|---|---|
| M-A. Full promotion engine now | Campaigns, bundles, coupons, stacking | Complete | Violates "no future-roadmap features in phase 1". Large. | Rejected |
| M-B. Minimal time-boxed price override (proposed) | One row per override with scope, type, value and validity, no stacking | Satisfies "promotions with validity" as data. The POS can already price. A future promotion module writes overrides or replaces them. | Cannot express "buy 2 get 1" | **Recommended** |
| M-C. Nothing, use price list entries with validity only | Promotions are new prices with dates | No new entity | Mixes standard and promotional price in one history, and the standard price must be restored by a second entry | Rejected |

Challenge to the brief: the brief lists promotions with validity among pricing. Only the validity window and a price effect belong to the price engine. Campaign management is a module. The override keeps a reason code and a source reference so that a future promotion module can trace its output.

## A13. Open questions for the review of Part A

| Id | Question | Why it matters | Default if not answered |
|---|---|---|---|
| OQ-D4-1 | Is "stock per variant, in the base unit of the product" the right reading of the brief's "per product and presentation"? | It sets the key of the future inventory | Yes |
| OQ-D4-2 | Do you accept "every product has a default variant"? | Changes every entity that points to a variant | Yes |
| OQ-D4-3 | Do you accept that the base unit and a presentation's quantity cannot be edited, only retired and replaced? | Admin workflow | Yes |
| OQ-D4-4 | Is a per-tenant uniqueness of barcodes (and none across tenants) acceptable? | Section A5.1 | Yes |
| OQ-D4-5 | Should the average cost be kept per store or for the whole tenant? | Cost key (section B3.8) | Per store, configurable |
| OQ-D4-6 | Which taxes can stack on one product in the first country, and in which order? | Tax assignment and price computation | One category per product, no stacking |
| OQ-D4-7 | Are items sold by count but stocked by weight (catch-weight, such as a melon) in scope? | Section B17 | Out of scope, sold by weight |
| OQ-D4-8 | Do names and descriptions need several languages in Phase 1? | Extra translation entity | One language per tenant |
| OQ-D4-9 | Which scale vendors and label formats must be supported first? | Initial scale patterns (Q7) | Weight pattern of 5-digit item code and 5-digit weight in grams (the pattern documented for Loyverse [V S-LOY-04]) as a template |
| OQ-D4-10 | Does the business need customer-specific prices (SAP special prices, job 002 question 4) in Phase 1? | Customer entity | No, segment only |
| OQ-D4-11 | Is a gross or net list price the SAP source of the first adapter tenant? | Tax mode mapping | Read from the list flag |
| OQ-D4-12 | Is FIFO required by any target country? | Cost method | No |
| OQ-D4-13 | Should a tenant be able to define its own units of measure? | Unit table | Yes, from a platform template |
| OQ-D4-14 | Should price changes need approval (two-person rule)? | Workflow data | No, audit only |

---

# PART B. LOGICAL MODEL (PROPOSAL, PENDING USER REVIEW OF PART A)

> Part B is a **proposal**. It is derived from Part A and changes if Part A changes. It contains no SQL and no DDL. Table and attribute names are logical names. "Type" uses engine-neutral names. "Constraint" uses PK (primary key), FK (foreign key), required, unique, and rule text.

## B1. Conventions

| Topic | Convention |
|---|---|
| Identifiers | `id` is a time-ordered UUID generated by the writer (the master unit or a client of its API). Time-ordered so that insert order is stable on both engines. UUIDs are globally unique, so rows of one tenant can be moved or merged into another database without key clashes. Human codes (`code`) are separate attributes, unique within a tenant. |
| Tenant column | Every tenant-owned table has `tenant_id` (UUID, required) as the **first column of the PK, of every unique constraint and of every FK** (composite FK). See B2. |
| Types | `UUID`, `STRING(n)`, `TEXT`, `BOOLEAN`, `INTEGER`, `BIGINT`, `DECIMAL(p,s)`, `DATE`, `TIMESTAMP` (UTC, millisecond), `ENUM(...)`, `DOCUMENT` (structured document validated by definitions, section A10.1). |
| Quantities | `DECIMAL(18,6)` stored. Business scale enforced by the unit of measure (A4.3). |
| Money (prices, amounts) | `DECIMAL(19,4)`. |
| Cost per base unit | `DECIMAL(19,6)`. |
| Rates and percentages | `DECIMAL(9,6)` (a rate of 0.160000 means 16 percent). |
| Status | `status` is `ACTIVE` or `RETIRED`. A retired row is never physically removed (contract C4). Its `retired_at` is the tombstone for sync. |
| Version columns on every synced, mutable table | `row_version` (BIGINT, assigned from the per-tenant change counter at commit, equal to the `seq` of the change feed entry), `created_at`, `created_by`, `updated_at`, `updated_by`. |
| Append-only tables | `price_entry`, `price_override`, `cost_event`, `audit_log`, `change_feed`. No update, no removal. A correction is a new row. They carry `created_at` and `created_by` only. |
| Effective dating | `valid_from` (required) and `valid_to` (optional, exclusive) on every price, assignment, tax assignment and override. |
| Country | `country_code` is a two-letter code of the country profile. |

### B1.1 Entity inventory

| Group | Tables | Section |
|---|---|---|
| Platform reference (no tenant) | `country_profile`, `tax_category`, `tax_rate`, `barcode_prefix_rule` | B3.1 |
| Registry replica | `store_ref` | B3.2 |
| Units | `unit_of_measure` | B3.3 |
| Catalogue | `product_category`, `product`, `variant`, `product_tax_assignment` | B3.4 |
| Presentations | `presentation` | B3.5 |
| Barcodes | `barcode`, `barcode_scale_pattern` | B3.6 |
| Pricing | `customer_segment`, `price_list`, `price_list_assignment`, `price_entry`, `price_override` | B3.7 |
| Costs | `supplier_ref`, `variant_supplier`, `cost_record`, `cost_event` | B3.8 |
| Store settings | `variant_store_setting` | B3.9 |
| Attributes | `attribute_definition` | B3.10 |
| Integration | `external_ref` | B3.11 |
| Sync and audit | `change_feed`, `audit_log` | B3.12 |

## B2. Multi-tenant strategy

### B2.1 Principle

The multi-tenancy ADR (shared database with tenant column and row-level security, database per tenant, or hybrid) belongs to `02-technical-architecture.md`. This model does not choose. It is built so that **the same logical schema works under both**:

1. `tenant_id` is a required column of every tenant-owned table, also when the database is dedicated to one tenant (it then holds one constant value). A tenant can therefore move between the two options without a schema change, and the code has one data-access path.
2. `tenant_id` is the first column of every primary key, every unique constraint and every foreign key. A child row can only point to a parent of the **same tenant**, because the reference includes the tenant. This is enforced by the database, not only by the application, and holds under both options.
3. Unique constraints are always per tenant. There is **no** unique constraint that spans tenants on a tenant-owned table. A cross-tenant unique index would make a duplicate error reveal that another tenant uses a value (information leak) and would break under database per tenant.
4. Every index begins with `tenant_id`. Under row-level security the planner can use the tenant predicate. Under database per tenant the extra column costs a few bytes per row.
5. Platform-owned reference tables carry no `tenant_id`. They are read-only for tenants. They live in a platform schema that tenants can read and not write.
6. Tenant-specific overrides of platform data are separate tenant-owned rows, never a nullable `tenant_id` on a shared table (a nullable tenant column in a key is ambiguous and defeats the composite-key rule).
7. Identifiers are UUIDs, not per-tenant sequences, so exports, imports and restore of one tenant never clash.
8. Cache keys, change-feed cursors and file names that leave the database include the tenant. A cursor of tenant A is meaningless for tenant B.

### B2.2 How it works under each option

| Aspect | Shared database, tenant column, row-level security | Database per tenant | Hybrid (large tenants isolated) |
|---|---|---|---|
| Table shape | As in Part B | Identical, `tenant_id` constant | Identical in both pools |
| Isolation of a bad query | Row-level policy on `tenant_id` equal to the session tenant, plus the composite keys | Physical | Per pool |
| Composite FK | Prevents cross-tenant references | Redundant but harmless | Same |
| Per-tenant unique constraint | Needed and present | Present, and harmless | Same |
| Migration | One migration for all tenants | One migration per database, same script | Same |
| Backup and restore of one tenant | Needs export by `tenant_id` (UUID keys make import safe) | Native | Native for isolated, export for pooled |
| Moving a tenant between options | Export rows by `tenant_id`, import | n/a | Same procedure |
| Isolation limits | Row-level security alone is not full isolation (pool context leaks, privileged roles, shared encryption keys) | Separate credentials and keys are possible | Per pool |

Row-level security needs an engine that supports it. The engine choice is open (Q4, section B2.4).

### B2.3 What is deliberately not in the model

- No `tenant_id` on platform reference data.
- No global registry of barcodes, codes or names.
- No cross-tenant foreign key, ever.
- No tenant-specific table or column. Tenant extensions use attribute definitions (A10.1).

### B2.4 Engine differences that matter (Q4 open)

| Point | PostgreSQL-class engine | MySQL-class engine | Consequence for the model |
|---|---|---|---|
| Row-level security | Available | Not available | Under MySQL, shared-database isolation relies on application checks and composite keys. This pushes towards database per tenant or hybrid. Decided in ADR-001, not here. |
| Uniqueness among active rows only (active barcode) | Partial unique constraint | Not available | The model carries an explicit `active_slot` attribute (B3.6) that is set when the row is active and empty when retired. A unique constraint over (`tenant_id`, `code_namespace`, `normalized_code`, `scope_key`, `active_slot`) then works on both, because empty values do not collide. |
| Document column | Supported with indexing | Supported | `DOCUMENT` is used for attributes only. |
| Exact decimals | Supported | Supported | Same types. |
| Time-ordered UUID | Supported by generation in the writer | Same | No engine feature needed. |

## B3. Entities

Every table below lists attribute, type, constraint and notes. "FK" means a composite FK that includes `tenant_id` unless the table is platform-owned.

### B3.1 Platform reference (no `tenant_id`)

**`country_profile`** (versioned package, one active version at a time per country)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| country_code | STRING(2) | PK part | |
| profile_version | INTEGER | PK part | Increases with each dated change. |
| valid_from | TIMESTAMP | required | Profile versions apply from this instant. |
| currency_code | STRING(3) | required | Currency of the country. |
| currency_minor_digits | INTEGER | required, 0 to 4 | Digits after the decimal point of the currency. |
| price_tax_mode_default | ENUM(INCLUSIVE, EXCLUSIVE) | required | Default for a new price list. |
| tax_display_rule | ENUM(SEPARATE_LINE, EMBEDDED) | required | How tax is shown to the customer. |
| rounding_point | ENUM(LINE, DOCUMENT) | required | Where the one rounding step is applied. |
| rounding_method | ENUM(HALF_UP, HALF_EVEN, UP, DOWN) | required | |
| cash_rounding_step | DECIMAL(19,4) | nullable | Step for cash tender, empty if none. |
| cash_rounding_method | ENUM(HALF_UP, HALF_EVEN, UP, DOWN) | nullable | |
| locked_keys | DOCUMENT | nullable | Keys locked by the profile for config resolution (functional section 4.2). |

**`tax_category`**

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| country_code | STRING(2) | PK part | |
| code | STRING(30) | PK part | For example "STANDARD", "ZERO", "EXEMPT". The set is profile data. |
| name | STRING(100) | required | |
| kind | ENUM(TAXABLE, ZERO_RATE, EXEMPT, SPECIFIC) | required | Stacking order for `SPECIFIC` is UNCONFIRMED [U] (OQ-D4-6). |

**`tax_rate`** (dated)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| country_code | STRING(2) | PK part, FK to `tax_category` | |
| tax_category_code | STRING(30) | PK part, FK to `tax_category` | |
| valid_from | TIMESTAMP | PK part | |
| valid_to | TIMESTAMP | nullable | |
| rate | DECIMAL(9,6) | required, 0 or more | The rate lives only here. |

**`barcode_prefix_rule`** (platform classification of code ranges, not tenant-specific)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| id | UUID | PK | |
| prefix | STRING(14) | required | Leading digits. |
| min_length, max_length | INTEGER | required | Length of the code the rule applies to. |
| classification | ENUM(STANDARD_GTIN, RESTRICTED_CIRCULATION, PUBLICATION, COUPON, UNKNOWN) | required | See B8.3. |
| action | ENUM(ACCEPT, ACCEPT_ONLY_IF_SCALE_PATTERN, WARN, REJECT) | required | Default action at resolution time. |
| note | STRING(200) | nullable | |

### B3.2 `store_ref` (replica of the registry, contract C9)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id | UUID | PK part | |
| store_id | UUID | PK part | Same identifier as in the registry. |
| code | STRING(30) | required, unique per tenant | |
| name | STRING(120) | required | |
| country_code | STRING(2) | required | Country of the legal entity of the store (functional section 4.1). Selects the country profile. |
| legal_entity_ref | UUID | nullable | Opaque reference. |
| status | ENUM(ACTIVE, RETIRED) | required | |
| row_version, timestamps | | | As B1. |

The master never creates stores. It receives them from the registry (OQ-1 of the functional architecture decides the owner). The default stock location of a store is implicit (B16).

### B3.3 `unit_of_measure`

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id | UUID | PK part | |
| id | UUID | PK part | |
| code | STRING(10) | required, unique per tenant | For example "kg", "g", "unit", "l", "ml". Seeded from a platform template, tenant may add (OQ-D4-13). |
| name | STRING(60) | required | |
| dimension | ENUM(COUNT, MASS, VOLUME, LENGTH, AREA, OTHER) | required | Conversions only inside one dimension. |
| factor_to_reference | DECIMAL(18,9) | required, greater than 0 | Quantity of the dimension reference unit in one of this unit. The reference unit has factor 1. For mass the reference is the gram, so kilogram is 1000 and gram is 1. |
| is_reference | BOOLEAN | required | Exactly one reference unit per dimension per tenant. |
| quantity_scale | INTEGER | required, 0 to 6 | Allowed digits after the point for business quantities in this unit. |
| status, row_version, timestamps | | | |

Rules: `factor_to_reference` and `dimension` never change once the unit is used (immutable, retire and replace). No conversion table exists: the factor to a reference unit gives a single, cycle-free path.

### B3.4 Catalogue

**`product_category`**

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| parent_id | UUID | nullable, FK to `product_category` | Tree. Depth limit is a validation rule. |
| code | STRING(40) | required, unique per tenant | |
| name | STRING(120) | required | |
| default_tax_category_code | STRING(30) | nullable | Applied at product creation as a default, not at sale. |
| status, row_version, timestamps | | | |

**`product`**

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| code | STRING(40) | required, unique per tenant | Human code (SKU family). |
| name | STRING(200) | required | |
| description | TEXT | nullable | |
| category_id | UUID | nullable, FK | |
| base_uom_id | UUID | required, FK to `unit_of_measure`, **immutable** | The base unit. Stock and cost of every variant are held in it. |
| is_stocked | BOOLEAN | required | False for services and non-stock items. |
| attributes | DOCUMENT | nullable | Validated against `attribute_definition`. |
| status, row_version, timestamps | | | |

**`variant`**

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| product_id | UUID | required, FK to `product` | |
| code | STRING(60) | required, unique per tenant | The variant code (SKU). |
| name | STRING(200) | required | Variant display name. |
| is_default | BOOLEAN | required | Exactly one default variant per product. |
| variation_key | STRING(300) | required | Normalised text of the variation axis values. Empty string for the default variant of a product without axes. Unique per product. |
| attributes | DOCUMENT | nullable | |
| status, row_version, timestamps | | | |

Rules: unique (`tenant_id`, `product_id`, `variation_key`). A variant has no unit of its own: it inherits `product.base_uom_id`.

**`product_tax_assignment`**

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| product_id | UUID | required, FK | |
| country_code | STRING(2) | required | |
| tax_category_code | STRING(30) | required | Refers to the platform `tax_category` of the country. Referential check is by the application and by sync, since the target is a platform table. |
| valid_from, valid_to | TIMESTAMP | required, nullable | |
| status, row_version, timestamps | | | |

Rule: unique (`tenant_id`, `product_id`, `country_code`, `tax_category_code`, `valid_from`). More than one active category per product and country is allowed only when the profile allows stacking (OQ-D4-6).

### B3.5 `presentation`

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| variant_id | UUID | required, FK to `variant` | |
| code | STRING(60) | required, unique per tenant | Presentation code (sellable SKU). |
| name | STRING(200) | required | Example "Butter salted 250 g". |
| quantity_kind | ENUM(FIXED, VARIABLE) | required | Section A9. |
| base_quantity | DECIMAL(18,6) | required, greater than 0, **immutable** | Quantity of the base unit of the product in one presentation. For `VARIABLE` it is the quantity of the price unit (1.000 kg). |
| label_uom_id | UUID | nullable, FK to `unit_of_measure` | Unit used to print the size ("g"). |
| label_quantity | DECIMAL(18,6) | nullable | Size in the label unit ("250"). Same dimension as the base unit: must equal `base_quantity` times the ratio of the factors. Other dimensions: free label (for example "6 pieces"). |
| min_increment | DECIMAL(18,6) | nullable, required if `VARIABLE` | Smallest step of the quantity sold, in presentations (for example 0.005 for kg). Must be a multiple of the resolution of the base unit scale. |
| can_sell | BOOLEAN | required | |
| can_buy | BOOLEAN | required | Extension point for purchasing. |
| can_count | BOOLEAN | required | Allowed as a counting unit in the future inventory module. |
| is_default_sale | BOOLEAN | required | One default sale presentation per variant (the one used on search by name). |
| attributes | DOCUMENT | nullable | |
| status, row_version, timestamps | | | |

Rules: at least one `ACTIVE` presentation of each variant has `base_quantity` of exactly 1 in the base unit and `FIXED` or `VARIABLE` kind (R-A3). `base_quantity` must be representable with the storage scale of 6 and must be a whole multiple of the resolution of the product base unit (A4.3). There is no unique constraint on the base quantity. Two presentations of the same variant may legitimately have the same base quantity (for example a 250 g tub and a 250 g loose wrap with different barcodes and prices).

### B3.6 Barcodes

**`barcode`**

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| presentation_id | UUID | required, FK to `presentation` | |
| symbology | ENUM(EAN_8, EAN_13, UPC_A, UPC_E, ITF_14, GS1_128, GS1_DATABAR, SCALE_ITEM, INTERNAL) | required | `SCALE_ITEM` is the item code that a scale label carries (B8.4). |
| code_namespace | ENUM(GTIN, INTERNAL, SCALE_ITEM) | required, derived from symbology | Separates the number spaces so that an internal code never collides with a GTIN. |
| raw_code | STRING(64) | required | As printed or entered. |
| normalized_code | STRING(64) | required | GTIN-14 (14 digits, left padded) for GTIN symbologies. Trimmed upper-case text for `INTERNAL`. Item code without padding changes for `SCALE_ITEM`. |
| check_digit_valid | BOOLEAN | required | Result of validation at entry. |
| scope_store_id | UUID | nullable, FK to `store_ref` | Only for `SCALE_ITEM`. Empty means the code applies to every store. |
| scope_key | UUID | required, derived | Equal to `scope_store_id` when set, else to `tenant_id`. It exists so that the unique constraint BC-1 has no empty member (engines treat empty values in a unique constraint as distinct). |
| is_primary | BOOLEAN | required | One primary per presentation, used for display and printing. |
| source | ENUM(MANUFACTURER, SUPPLIER, TENANT, SCALE, ADAPTER) | required | |
| active_slot | INTEGER | nullable | 1 when `ACTIVE`, empty when retired (B2.4). |
| valid_from | TIMESTAMP | required | |
| retired_at | TIMESTAMP | nullable | Tombstone. |
| retire_reason | STRING(100) | nullable | |
| status, row_version, timestamps | | | |

Constraints:

| # | Constraint |
|---|---|
| BC-1 | Unique (`tenant_id`, `code_namespace`, `normalized_code`, `scope_key`, `active_slot`). For non-scale codes `scope_key` equals `tenant_id`. An active row is unique per tenant, a retired row (empty `active_slot`) does not collide. |
| BC-2 | A second row with the same (`tenant_id`, `code_namespace`, `normalized_code`) and **the same presentation** is not created. The request is treated as already present and answered with the existing row (idempotent). |
| BC-3 | A second row with the same normalised code and a **different presentation** is rejected while the first is active. |
| BC-4 | A retired code can be assigned to another presentation only after a cooling-off period set per tenant (default 0 days, recommended 180 days to avoid mislabelled stock) and only by a role with the right (audited). |
| BC-5 | `normalized_code` for a GTIN symbology has 14 digits and a valid check digit when the tenant check-digit policy is `STRICT`. |
| BC-6 | `ITF_14`, `GS1_128` and `GS1_DATABAR` store the GTIN-14 of the trade item. The lot, expiry and weight application identifiers of a GS1-128 or DataBar label are not stored in the master (they are read at the POS and are future data, B16). |

**`barcode_scale_pattern`** (per tenant, optionally per store)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| name | STRING(80) | required, unique per tenant | |
| scope_store_id | UUID | nullable, FK | Empty means the whole tenant. A store pattern overrides a tenant pattern of the same prefix. |
| applies_to_symbology | ENUM(EAN_13, UPC_A) | required | |
| total_length | INTEGER | required | 13 or 12. |
| prefix | STRING(6) | required | Leading digits that identify the pattern, for example the "20" of the Loyverse pattern [V S-LOY-04]. |
| item_code_start, item_code_length | INTEGER | required | Position (1-based) and length of the item code. |
| value_start, value_length | INTEGER | required | Position and length of the embedded value. |
| value_kind | ENUM(WEIGHT, PRICE, QUANTITY) | required | |
| value_decimals | INTEGER | required, 0 to 6 | Implied decimals (weight in grams over a kilogram price unit is 3). |
| value_uom_id | UUID | nullable, FK | Unit of an embedded weight. Empty for a price. |
| value_check_digit | ENUM(NONE, INCLUDED) | required | Some scales put an extra check digit before the final one. `INCLUDED` is UNCONFIRMED as a need [U]. |
| price_mismatch_tolerance | DECIMAL(19,4) | nullable | Allowed difference between the embedded price and the engine price. |
| priority | INTEGER | required | Lower number first. |
| valid_from, valid_to, status, row_version, timestamps | | | |

Evidence that formats differ per vendor and must be configurable: weight (3 decimals) and price (2 decimals) patterns in Odoo [V S-ODO-04], EAN-13 prefix 20 or 02 with 5-digit item code and 5-digit weight in grams in Loyverse [V S-LOY-04], UPC-A or EAN-13 with 5-digit PLU and 5-digit price in Square [V S-SQU-07], UPC-A and EAN-13 prefix 2 as a store-wide setting in Lightspeed [V S-LIG-06], three formats (weight, unit, complementary) in Defontana [V S-DEF-07].

### B3.7 Pricing

**`customer_segment`**

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| code | STRING(40) | required, unique per tenant | For example "WHOLESALE". |
| name | STRING(120) | required | |
| status, row_version, timestamps | | | |

Phase 1 has no customer table. The segment is chosen at the till or comes from a future customer module.

**`price_list`**

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| code | STRING(40) | required, unique per tenant | |
| name | STRING(120) | required | |
| country_code | STRING(2) | required | Profile that defines the currency and the tax rules. |
| currency_code | STRING(3) | required, equal to the profile currency | |
| tax_mode | ENUM(INCLUSIVE, EXCLUSIVE) | required | Default from `country_profile.price_tax_mode_default`. |
| is_tenant_default | BOOLEAN | required | One default list per tenant and country. It must contain a price for every sellable presentation (B9). |
| valid_from, valid_to | TIMESTAMP | required, nullable | |
| status, row_version, timestamps | | | |

**`price_list_assignment`**

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| price_list_id | UUID | required, FK | |
| scope_type | ENUM(TENANT, STORE, TERMINAL, CUSTOMER_SEGMENT) | required | |
| scope_id | UUID | required | The tenant id for `TENANT`, a `store_ref` for `STORE`, a terminal id from the registry for `TERMINAL`, a `customer_segment` for `CUSTOMER_SEGMENT`. Polymorphic, so it is validated by the application and not by a database FK. |
| priority | INTEGER | required | Lower first, used inside one scope type (B9). |
| is_locked | BOOLEAN | required | Only meaningful at scope `TENANT`. When true, assignments of lower scopes are ignored and recorded as rejected changes (lock "locked at tenant", functional section 4.2). |
| valid_from, valid_to | TIMESTAMP | required, nullable | |
| status, row_version, timestamps | | | |

Rule: unique (`tenant_id`, `scope_type`, `scope_id`, `price_list_id`, `valid_from`).

**`price_entry`** (append-only, versioned)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | `id` identifies one version row. |
| entry_key | UUID | required | Logical identity of the price, the same in every version of it. |
| version_no | INTEGER | required, unique with `entry_key` | 1, 2, 3 ... |
| price_list_id | UUID | required, FK | |
| presentation_id | UUID | required, FK | Priced per presentation, never per product. |
| min_quantity | DECIMAL(18,6) | required, greater than 0 | Lower bound (inclusive) of the quantity of **this presentation** from which the price applies. Quantity scale: several rows with different `min_quantity` in one list. First tier is 1 (or the smallest increment for a variable presentation). |
| unit_price | DECIMAL(19,4) | required, 0 or more | Price of one presentation, in the list currency, with or without tax per the list `tax_mode`. |
| valid_from | TIMESTAMP | required | |
| valid_to | TIMESTAMP | nullable | Optional end. Empty means open until a later version. |
| is_active | BOOLEAN | required | False means this version withdraws the price (a tombstone version). |
| reason_code | STRING(40) | nullable | |
| source_ref | STRING(80) | nullable | Import or adapter reference. |
| created_at, created_by | | | No update. |
| row_version | BIGINT | required | |

Rules: unique (`tenant_id`, `price_list_id`, `presentation_id`, `min_quantity`, `valid_from`, `version_no`). The version in force at time T for a logical key is the row with the greatest `valid_from` not after T, then the greatest `version_no`. Price list currency and tax mode are inherited, not repeated. A price entry never changes. To correct a price entered by mistake, add a new version with the same `valid_from` and a higher `version_no`. The previous row stays for audit.

**`price_override`** (append-only, versioned, minimal promotion data)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| override_key | UUID | required | Logical identity across versions. |
| version_no | INTEGER | required | |
| scope_type | ENUM(TENANT, STORE, TERMINAL, CUSTOMER_SEGMENT) | required | |
| scope_id | UUID | required | As in `price_list_assignment`. |
| price_list_id | UUID | nullable, FK | Empty means every list. |
| presentation_id | UUID | required, FK | |
| override_type | ENUM(FIXED_PRICE, PERCENT_OFF, AMOUNT_OFF) | required | |
| value | DECIMAL(19,4) | required, 0 or more | Price, or percent as a number from 0 to 100, or amount. Same tax mode as the list it applies to. |
| min_quantity | DECIMAL(18,6) | required | Minimum quantity of the presentation, 1 by default. |
| valid_from | TIMESTAMP | required | |
| valid_to | TIMESTAMP | **required** | An override always ends. |
| priority | INTEGER | required | Lower first (B9). |
| reason_code | STRING(40) | required | For audit and for a future promotion module. |
| source_ref | STRING(80) | nullable | Reference of the future promotion that created it. |
| is_active | BOOLEAN | required | False withdraws it. |
| created_at, created_by, row_version | | | No update. |

Challenge to the brief: the brief says promotions with validity belong to the price engine. A promotion that never ends is a price change in disguise. The override therefore requires an end date, and long-term price changes go to the price list as a new version.

### B3.8 Costs

**`supplier_ref`** (minimal, supplier management is future)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| code | STRING(40) | required, unique per tenant | |
| name | STRING(200) | required | |
| external_key | STRING(80) | nullable | For example a SAP business partner code (via `external_ref`). |
| status | ENUM(ACTIVE, RETIRED) | required | A supplier is retired, never deleted. |
| retired_at | TIMESTAMP | nullable | Set if and only if `status` is `RETIRED` (a constraint keeps the two in step). |
| row_version, timestamps | | | |

**`variant_supplier`**

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| variant_id | UUID | required, FK | |
| supplier_id | UUID | required, FK | |
| purchase_presentation_id | UUID | required, FK to `presentation` of the same variant | Presentation the supplier invoices (for example "kg"). |
| supplier_item_code | STRING(60) | nullable | |
| last_purchase_price | DECIMAL(19,4) | nullable | Per purchase presentation, in `purchase_currency`. |
| purchase_currency | STRING(3) | nullable | |
| last_purchase_at | TIMESTAMP | nullable | |
| is_preferred | BOOLEAN | required | One preferred active supplier link per variant. Only an active link can be preferred. |
| status | ENUM(ACTIVE, RETIRED) | required | A link is retired, never deleted. |
| retired_at | TIMESTAMP | nullable | Set if and only if `status` is `RETIRED` (a constraint keeps the two in step). |
| row_version, timestamps | | | |

Rules: unique (`tenant_id`, `variant_id`, `supplier_id`, `purchase_presentation_id`). A link with `is_preferred` true must be `ACTIVE`, and at most one active preferred link exists per variant, so a link stops being preferred when it is retired. The cost per base unit of a purchase is the purchase price divided by the base quantity of the purchase presentation. It is computed, never stored as a purchase attribute.

**`cost_record`** (current state, per variant and costing scope)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id | UUID | PK part | |
| variant_id | UUID | PK part, FK | |
| cost_scope_type | ENUM(TENANT, STORE) | PK part | Tenant setting (OQ-D4-5). Default `STORE` because stock and receipts are per store. |
| cost_scope_id | UUID | PK part | The tenant id when `TENANT`, else a `store_ref`. |
| currency_code | STRING(3) | required | |
| last_cost_per_base | DECIMAL(19,6) | nullable | Of the latest receipt, per base unit. |
| last_cost_at | TIMESTAMP | nullable | |
| average_cost_per_base | DECIMAL(19,6) | nullable | Weighted average per base unit. |
| average_cost_at | TIMESTAMP | nullable | |
| cost_method | ENUM(WEIGHTED_AVERAGE, LAST, STANDARD, FIFO) | required | Default `WEIGHTED_AVERAGE`. Only the first two are built. The others are extension points. |
| status, row_version, timestamps | | | |

The cost record has no quantity on hand. The inventory module supplies it at posting time (A7).

**`tenant_cost_setting`** (one row per tenant, the costing scope of OQ-D4-5)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id | UUID | PK | |
| costing_scope | ENUM(STORE, TENANT) | required | Default `STORE`. A tenant without a row has `STORE`. |
| row_version, timestamps | | | |

Rule (guard): the scope can change only while the tenant has no `cost_record`. A later change is refused (error state 55000 in the built database) because it needs a migration of the cost records, and that migration tool is not built (CR-11). The scope of every `cost_record` and `cost_event` must equal the effective scope of the tenant, and a `STORE` scope id must be a store of the tenant.

**`cost_event`** (append-only)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| variant_id | UUID | required, FK | |
| cost_scope_type, cost_scope_id | | required | |
| event_type | ENUM(RECEIPT, MANUAL, IMPORT, REVALUATION, CORRECTION) | required | `RECEIPT` is reserved for the inventory module. Phase 1 writes `MANUAL`, `IMPORT`, `CORRECTION`. |
| quantity_base | DECIMAL(18,6) | nullable | Quantity of the receipt in base units. |
| unit_cost_per_base | DECIMAL(19,6) | nullable | Cost per base unit of the event. |
| on_hand_before_base | DECIMAL(18,6) | nullable | Supplied by the caller for `RECEIPT`. |
| average_before, average_after | DECIMAL(19,6) | nullable | |
| last_after | DECIMAL(19,6) | nullable | |
| purchase_presentation_id | UUID | nullable | |
| supplier_id | UUID | nullable | |
| document_ref | STRING(80) | nullable | Future goods receipt or import batch. |
| corrects_event_id | UUID | nullable, FK to `cost_event` of the same tenant | The event a `CORRECTION` replaces. Set if and only if `event_type` is `CORRECTION` (a constraint keeps the two in step). |
| occurred_at | TIMESTAMP | required | |
| created_at, created_by, row_version | | | No update. `created_by` is 1 to 100 characters. |

Append-only is enforced for every database role: update, delete and truncate are refused. The one exception is the removal of a whole tenant, where the delete cascades from `tenant_ref` and the history goes with it. A direct delete of an event is always refused.

### B3.9 `variant_store_setting`

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id | UUID | PK part | |
| variant_id | UUID | PK part, FK | |
| store_id | UUID | PK part, FK to `store_ref` | |
| is_sellable | BOOLEAN | required | Assortment: is the variant sold in this store. A missing row means "inherit the tenant default" (sellable). |
| min_stock_base | DECIMAL(18,6) | nullable | In base units. Master data, no balance. |
| max_stock_base | DECIMAL(18,6) | nullable | In base units. Not less than the minimum. |
| allow_negative_stock | BOOLEAN | nullable | Empty means inherit the configuration level. |
| tax_category_override_code | STRING(30) | nullable | Per-store override of the product tax category (A11, T4). |
| status, row_version, timestamps | | | |

### B3.10 `attribute_definition`

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| code | STRING(40) | required, unique per tenant and `applies_to` | The key inside the `attributes` document. |
| name | STRING(120) | required | |
| applies_to | ENUM(PRODUCT, VARIANT, PRESENTATION) | required | |
| data_type | ENUM(TEXT, NUMBER, BOOLEAN, DATE, OPTION) | required | |
| options | DOCUMENT | nullable | Allowed values when `OPTION`. |
| number_uom_id | UUID | nullable | Unit of a `NUMBER`. |
| requirement | ENUM(MANDATORY, OPTIONAL) | required | Tenant rule (A10). |
| is_variation_axis | BOOLEAN | required | Only for `VARIANT`. |
| pos_visible | BOOLEAN | required | Included in the terminal download. |
| display_order | INTEGER | required | |
| status, row_version, timestamps | | | |

### B3.11 `external_ref`

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| system_code | STRING(30) | required | For example "SAP_B1". |
| entity_type | STRING(40) | required | Name of the table. |
| entity_id | UUID | required | |
| external_key | STRING(120) | required | Key in the external system. |
| external_hash | STRING(80) | nullable | Fingerprint of the last imported content, used to skip unchanged rows. |
| owned_fields | DOCUMENT | nullable | Fields owned by the external system and read-only in the master while the adapter is enabled (B15.4). |
| last_seen_at | TIMESTAMP | required | |

Rule: unique (`tenant_id`, `system_code`, `entity_type`, `external_key`). The core tables have no SAP-specific column.

### B3.12 Sync and audit

**`change_feed`** (append-only outbox for terminals and other consumers)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id | UUID | PK part | |
| seq | BIGINT | PK part | Gap-free is not required, strictly increasing per tenant is. Equal to `row_version` of the changed row. |
| entity_type | STRING(40) | required | |
| entity_id | UUID | required | |
| operation | ENUM(UPSERT, RETIRE) | required | `RETIRE` is the tombstone. |
| scope_store_id | UUID | nullable | Set when the change concerns one store only (a store price list assignment). Empty means every store. |
| committed_at | TIMESTAMP | required | |

**`audit_log`** (append-only)

| Attribute | Type | Constraint | Notes |
|---|---|---|---|
| tenant_id, id | UUID | PK | |
| occurred_at | TIMESTAMP | required | Server time. |
| actor_type | ENUM(USER, SERVICE, ADAPTER, SYSTEM) | required | |
| actor_id | STRING(80) | required | |
| action | STRING(40) | required | For example "price.version.add". |
| entity_type | STRING(40) | required | |
| entity_id | UUID | required | |
| before_state | DOCUMENT | nullable | |
| after_state | DOCUMENT | nullable | |
| reason | STRING(200) | nullable | Required for price, cost and barcode reassignment actions. |
| correlation_id | STRING(80) | nullable | |
| source | ENUM(UI, API, ADAPTER, IMPORT, SYSTEM) | required | |

## B4. Cardinalities

| # | Relation | Cardinality | Enforced by |
|---|---|---|---|
| 1 | `unit_of_measure` to `product` (as base unit) | 1 to 0..N | FK |
| 2 | `product_category` to `product_category` (parent) | 0..1 to 0..N | FK |
| 3 | `product_category` to `product` | 0..1 to 0..N | FK |
| 4 | `product` to `variant` | 1 to 1..N | FK, exactly one default |
| 5 | `variant` to `presentation` | 1 to 1..N | FK, at least one presentation of base quantity 1 |
| 6 | `presentation` to `barcode` | 1 to 0..N | FK, one primary at most |
| 7 | `barcode` to `presentation` | N to exactly 1 | FK |
| 8 | `product` to `product_tax_assignment` | 1 to 0..N, per country | FK |
| 9 | `price_list` to `price_entry` | 1 to 0..N | FK |
| 10 | `presentation` to `price_entry` | 1 to 0..N | FK |
| 11 | `price_entry` logical key to versions | 1 to 1..N | `entry_key`, `version_no` |
| 12 | `price_list` to `price_list_assignment` | 1 to 0..N | FK |
| 13 | scope (tenant, store, terminal, segment) to `price_list_assignment` | 1 to 0..N | Application |
| 14 | `presentation` to `price_override` | 1 to 0..N | FK |
| 15 | `variant` to `cost_record` | 1 to 0..N (one per costing scope) | PK |
| 16 | `cost_record` to `cost_event` | 1 to 0..N | FK by variant and scope |
| 17 | `variant` to `variant_supplier` | 1 to 0..N, one preferred | FK, rule |
| 18 | `supplier_ref` to `variant_supplier` | 1 to 0..N | FK |
| 19 | `variant` to `variant_store_setting` | 1 to 0..N (one per store) | PK |
| 20 | `store_ref` to `variant_store_setting` | 1 to 0..N | FK |
| 21 | `tenant` to every table above | 1 to 0..N | `tenant_id` in every key |
| 22 | `country_profile` to `store_ref` (through `country_code`) | 1 to 0..N | Application and sync |
| 23 | `country_profile` to `tax_category` to `tax_rate` | 1 to 0..N to 0..N | FK |

## B5. Indexes

All indexes begin with `tenant_id` except those of platform tables. "Terminal" means the index also exists in the terminal local store (functional section 9, local database per terminal).

| # | Table | Columns | Unique | Purpose | Terminal |
|---|---|---|---|---|---|
| I1 | `barcode` | tenant_id, code_namespace, normalized_code, scope_key, active_slot | Yes | Scan resolution and duplicate prevention (BC-1) | Yes |
| I2 | `barcode` | tenant_id, presentation_id | No | List barcodes of a presentation | Yes |
| I3 | `product` | tenant_id, code | Yes | Lookup by code | Yes |
| I4 | `variant` | tenant_id, product_id, variation_key | Yes | Prevent duplicate variants | Yes |
| I5 | `variant` | tenant_id, code | Yes | Lookup by SKU | Yes |
| I6 | `presentation` | tenant_id, code | Yes | Lookup by code | Yes |
| I7 | `presentation` | tenant_id, variant_id | No | Presentations of a variant | Yes |
| I8 | `product` and `variant` and `presentation` | tenant_id, normalised name search key | No | Search by name (keyboard-first search, functional section 11) | Yes |
| I9 | `price_entry` | tenant_id, price_list_id, presentation_id, min_quantity, valid_from desc, version_no desc | No | Price resolution (latest effective version) | Yes |
| I10 | `price_entry` | tenant_id, entry_key, version_no | Yes | History of one price | No |
| I11 | `price_list_assignment` | tenant_id, scope_type, scope_id, valid_from | No | Which list applies to a scope | Yes |
| I12 | `price_override` | tenant_id, presentation_id, valid_from, valid_to | No | Active override lookup | Yes |
| I13 | `cost_event` | tenant_id, variant_id, occurred_at | No | Cost history | No |
| I14 | `variant_store_setting` | tenant_id, store_id, variant_id | Yes | Download of one store | Yes |
| I15 | `change_feed` | tenant_id, seq | Yes | Incremental download by cursor | No |
| I16 | `change_feed` | tenant_id, scope_store_id, seq | No | Per-store feed | No |
| I17 | `audit_log` | tenant_id, entity_type, entity_id, occurred_at | No | Entity history | No |
| I18 | `external_ref` | tenant_id, system_code, entity_type, external_key | Yes | Adapter idempotency | No |
| I19 | `product_tax_assignment` | tenant_id, product_id, country_code, valid_from | No | Tax category lookup | Yes |
| I20 | `unit_of_measure` | tenant_id, code | Yes | Lookup by code | Yes |

## B6. Logical ER diagram

Key attributes only. Every tenant-owned entity has `tenant_id` as the first part of the key (omitted from the diagram for readability, see B2).

```mermaid
erDiagram
    COUNTRY_PROFILE ||--o{ TAX_CATEGORY : defines
    TAX_CATEGORY ||--o{ TAX_RATE : "dated rates"
    COUNTRY_PROFILE ||--o{ STORE_REF : "selected by country_code"
    UNIT_OF_MEASURE ||--o{ PRODUCT : "base_uom_id"
    UNIT_OF_MEASURE ||--o{ PRESENTATION : "label_uom_id"
    PRODUCT_CATEGORY ||--o{ PRODUCT_CATEGORY : parent
    PRODUCT_CATEGORY ||--o{ PRODUCT : groups
    PRODUCT ||--|{ VARIANT : "default plus more"
    PRODUCT ||--o{ PRODUCT_TAX_ASSIGNMENT : "taxed as"
    VARIANT ||--|{ PRESENTATION : "sold as"
    PRESENTATION ||--o{ BARCODE : "identified by"
    STORE_REF ||--o{ BARCODE : "scope for scale items"
    STORE_REF ||--o{ BARCODE_SCALE_PATTERN : "optional scope"
    PRICE_LIST ||--o{ PRICE_ENTRY : contains
    PRESENTATION ||--o{ PRICE_ENTRY : "priced by"
    PRICE_LIST ||--o{ PRICE_LIST_ASSIGNMENT : "assigned through"
    CUSTOMER_SEGMENT ||--o{ PRICE_LIST_ASSIGNMENT : "scope"
    STORE_REF ||--o{ PRICE_LIST_ASSIGNMENT : "scope"
    PRESENTATION ||--o{ PRICE_OVERRIDE : "overridden by"
    PRICE_LIST ||--o{ PRICE_OVERRIDE : "limited to"
    VARIANT ||--o{ COST_RECORD : "costed per scope"
    COST_RECORD ||--o{ COST_EVENT : history
    VARIANT ||--o{ VARIANT_SUPPLIER : "supplied by"
    SUPPLIER_REF ||--o{ VARIANT_SUPPLIER : supplies
    PRESENTATION ||--o{ VARIANT_SUPPLIER : "purchase presentation"
    VARIANT ||--o{ VARIANT_STORE_SETTING : "per store"
    STORE_REF ||--o{ VARIANT_STORE_SETTING : store
    PRODUCT {
        uuid tenant_id PK
        uuid id PK
        string code
        uuid base_uom_id FK
        boolean is_stocked
    }
    VARIANT {
        uuid tenant_id PK
        uuid id PK
        uuid product_id FK
        string variation_key
        boolean is_default
    }
    PRESENTATION {
        uuid tenant_id PK
        uuid id PK
        uuid variant_id FK
        string quantity_kind
        decimal base_quantity
    }
    BARCODE {
        uuid tenant_id PK
        uuid id PK
        uuid presentation_id FK
        string code_namespace
        string normalized_code
        int active_slot
    }
    UNIT_OF_MEASURE {
        uuid tenant_id PK
        uuid id PK
        string dimension
        decimal factor_to_reference
        int quantity_scale
    }
    PRICE_ENTRY {
        uuid tenant_id PK
        uuid id PK
        uuid entry_key
        int version_no
        uuid presentation_id FK
        decimal min_quantity
        decimal unit_price
    }
    COST_RECORD {
        uuid tenant_id PK
        uuid variant_id PK
        string cost_scope_type PK
        uuid cost_scope_id PK
        decimal average_cost_per_base
    }
```

## B7. Invariants and validations

| # | Invariant | Checked |
|---|---|---|
| V1 | Every product has exactly one default variant, and every variant has at least one active presentation whose `base_quantity` is exactly 1. | On save of product, variant, presentation. |
| V2 | `presentation.base_quantity` is a whole multiple of the resolution of the base unit (10 to the power minus `quantity_scale`) and fits the storage scale 6. | On save. A violating presentation is rejected with the hint to choose a finer base unit. |
| V3 | If the label unit and the base unit are of the same dimension, `label_quantity` times `factor_to_reference(label)` equals `base_quantity` times `factor_to_reference(base)`. | On save. |
| V4 | A `VARIABLE` presentation has `min_increment` that is a multiple of the base-unit resolution divided by `base_quantity`. | On save. |
| V5 | `product.base_uom_id`, `presentation.base_quantity`, `unit_of_measure.factor_to_reference` and `dimension` are immutable. A mistake is corrected by retiring and replacing. | Always. |
| V6 | A price list currency equals the currency of the country profile. | On save. |
| V7 | The tenant default price list of a country has an active price for every presentation with `can_sell` of the tenant. | On publish. Missing prices are reported, selling a presentation with no price is blocked at the POS unless the role allows a manual price. |
| V8 | No two active barcodes in one tenant have the same `code_namespace` and `normalized_code` (BC-1). | By the unique constraint. |
| V9 | `price_override.valid_to` is after `valid_from`. | On save. |
| V10 | `variant_store_setting.max_stock_base` is not below `min_stock_base`. | On save. |
| V11 | Tax categories used by a product exist for the country. | On save and on sync. |
| V12 | Cost values and prices are 0 or more. | On save. |

---

## B8. Barcode resolution

### B8.1 Code types and normalisation

Evidence status of the standards below: the general specifications of GS1 (check digit, GTIN formats, restricted ranges, application identifiers) are **not** in `sources.md`. Every statement about them is UNCONFIRMED [U] and must be verified against the GS1 General Specifications before implementation (OQ-D4-16). Vendor behaviour is sourced where stated.

| Symbology | Digits | Normalisation to GTIN-14 | Notes |
|---|---|---|---|
| EAN-8 | 8 | Left pad with zeros to 14 | [U] |
| UPC-A | 12 | Left pad with two zeros | The same item as the EAN-13 with one leading zero. Both normalise to the same GTIN-14 [U]. |
| EAN-13 | 13 | Left pad with one zero | [U] |
| UPC-E | 6 (8 with number system and check digit) | Expand to the 12-digit UPC-A by the zero-suppression rule of the number system, then pad | The check digit is that of the expanded UPC-A. Only number systems 0 and 1 [U]. |
| ITF-14 | 14 | None. It already is a GTIN-14. The first digit is the packaging indicator. | Identifies a trade unit such as a case. It is a **different** GTIN from the item inside, so it identifies the case presentation [U]. |
| GS1-128 | variable | Read application identifier 01 (14 digits) as GTIN-14 | Other identifiers (net weight, lot, expiry, price) are not stored by the master. The POS can record them on the sale line as future data [U]. |
| GS1 DataBar | 14 plus optional identifiers | Same as GS1-128 | Used for small or variable-measure items [U]. |
| Scale-internal | 12 or 13 | None. Item code and embedded value are read by a scale pattern (B8.4). | Embedded weight or price patterns documented per vendor [V S-LOY-04, S-SQU-07, S-ODO-04, S-LIG-06]. |
| Internal | free text | Trim and upper-case | Tenant numbering. |

Normalisation examples (fictional codes, all [U]):

| Input | Steps | Normalised GTIN-14 |
|---|---|---|
| EAN-8 `90000010` | Check digit valid. Left pad 6 zeros | `00000090000010` |
| EAN-13 `9000000000018` | Check digit valid. Left pad 1 zero | `09000000000018` |
| UPC-A `090000000018` | Check digit valid. Left pad 2 zeros | `00090000000018` |
| EAN-13 `0090000000018` (the same item written as EAN-13) | Check digit valid. Left pad 1 zero | `00090000000018`, equal to the UPC-A row, so one barcode row |
| UPC-E `123450`, number system 0 | Last digit 0 selects the pattern: system digit, first two digits, last digit, four zeros, digits 3 to 5. Result `01200000345`, plus the check digit 5 | UPC-A `012000003455`, then pad 2 zeros: `00012000003455` |
| ITF-14 `19000000000039` | Already 14 digits. Indicator digit 1, then the first 12 digits of `9000000000032`, then the check digit | `19000000000039`, a different GTIN from the single can `09000000000032` |

Check digit rule for all GTIN lengths [U]: weights 3 and 1 alternate starting at the digit next to the check digit, counting from the right, over the digits before the check digit. The check digit is the amount that brings the weighted sum to the next multiple of ten. Section 21 shows the rule applied to every code in the examples.

### B8.2 Uniqueness decisions

| Question | Decision | Reason |
|---|---|---|
| Global versus tenant uniqueness | Per tenant only (A5.1, BC-1) | No cross-tenant leak, works under both multi-tenancy options |
| Same code in two tenants | Allowed | Different tenants may buy the same product, or reuse an internal code |
| Same code twice in one tenant | Forbidden among active rows. If the second row is for the **same presentation** it is treated as already present (idempotent, BC-2). If it is for another presentation it is rejected (BC-3). | A scan must mean one thing |
| Same item, EAN-13 and UPC-A forms | One code after normalisation, because they give the same GTIN-14 | Avoids two rows for one label |
| Case versus unit | Different GTIN-14, so different presentations | Correct: a case is a different trade unit |
| Retired codes | Kept with `retired_at`. Reuse blocked for a cooling-off period (BC-4). A scan of a retired code returns "retired" with the former presentation. | Old labels stay on shelves |
| Restricted-circulation prefixes | Accepted only as `INTERNAL` or through a scale pattern, never treated as a world-wide GTIN | Section B8.3 |

### B8.3 Prefix ranges (platform default classification, `barcode_prefix_rule`)

All rows are [U] (GS1 general specifications, to verify, OQ-D4-16). They are a platform default. The result of a rule is a hint and an action at resolution, not an identity. The country-of-issue prefix of a code is informational and is never used for a decision.

| Prefix (13 digits) | Classification | Default action | Reason |
|---|---|---|---|
| "02", "20" to "29" | RESTRICTED_CIRCULATION | ACCEPT_ONLY_IF_SCALE_PATTERN, or ACCEPT when registered exactly as `INTERNAL` | Used by stores for variable-measure items and internal codes. Scale patterns use it (the pattern documented for Loyverse uses "20" or "02" [V S-LOY-04]). |
| "977" | PUBLICATION | ACCEPT | Serial publications [U] |
| "978", "979" | PUBLICATION | ACCEPT | Books [U] |
| "981" to "984", "99" | COUPON | REJECT as a product | Coupons are not products. A future coupon module can claim them [U]. |
| Any other | STANDARD_GTIN | ACCEPT | |

### B8.4 Resolution algorithm (step by step)

Inputs: the scanned or typed string, the tenant, the store, the terminal, the optional symbology identifier sent by the scanner, and the tenant settings (check-digit policy, scale patterns). It runs on the terminal against the local replica, so it needs no connection.

1. **Sanitise.** Trim spaces and control characters. Remove the scanner prefix and suffix configured for the terminal. An empty string ends with the result `EMPTY`.
2. **Classify the string.** Digits only with length 8, 12, 13 or 14: GTIN candidate. A string that starts with application identifier 01 followed by 14 digits (or a GS1-128 or DataBar symbology identifier): GS1 candidate. A 6-digit or 8-digit string with a UPC-E symbology identifier: UPC-E candidate. Anything else: internal candidate.
3. **GS1 candidate.** Read application identifier 01 as the GTIN-14. Keep the other identifiers as scan data. Continue at step 5.
4. **UPC-E candidate.** Expand to UPC-A. Continue at step 5 with the expanded value.
5. **Validate the check digit** (GTIN candidates). Tenant policy `STRICT`: a failure ends with `BAD_CHECK_DIGIT` and no lookup. `WARN`: continue and flag the line. `OFF`: skip. Internal codes have no check digit.
6. **Normalise.** GTIN to 14 digits. Internal to trimmed upper-case text.
7. **Exact lookup.** Search the local barcode replica for an active row with the tenant, the namespace (`GTIN` or `INTERNAL`), the normalised code and, in this order, the scope of the store and the scope of the tenant. A match gives the presentation. Go to step 11.
8. **Scale pattern.** Only when step 7 found nothing and the string has 12 or 13 digits. Take the active patterns of the store, then of the tenant, ordered by priority. For each pattern: the prefix and the length match, and (when the pattern asks for it) the check digit of the whole code is valid. The first match wins. Read the item code and the embedded value by position. Look up an active `SCALE_ITEM` barcode with that item code (store scope first, then tenant scope). If found, compute the quantity (B8.5) and go to step 11. If not found, the result is `UNKNOWN_SCALE_ITEM` and an unknown-code event is emitted (contract C8).
9. **Retired code.** Search for a retired row with the same namespace and normalised code (the most recently retired). If found, the result is `RETIRED_CODE` with the former presentation as a hint. The line is blocked by default. A store setting can allow a supervisor to sell it.
10. **Unknown.** Check `barcode_prefix_rule`. A `REJECT` action gives `NOT_A_PRODUCT`. Otherwise the result is `UNKNOWN_CODE` and an unknown-code event is sent when a connection exists (C8).
11. **Post-checks.** The presentation, its variant and its product are active. The presentation can be sold. The variant is sellable in the store. A price exists (B9). Otherwise the result is `NOT_SOLD_HERE`, or `NO_PRICE`. If all pass, the result is the presentation, the quantity (1 for a fixed presentation, the embedded or the entered quantity for a variable one) and the flags (check digit warning, price mismatch).

Why the exact lookup precedes the scale pattern: a scale code has a different value on every label, so it is never registered as a whole. A tenant that registered a fixed internal code starting with "2" must still find it. The configuration screen warns when a pattern prefix overlaps an active exact code (it lists the overlaps, the exact code wins at runtime).

```mermaid
flowchart TD
    A["Scan string"] --> B["1 Sanitise"]
    B --> C["2 Classify"]
    C --> D["3 GS1: read AI 01"]
    C --> E["4 UPC-E: expand"]
    C --> F["5 Check digit"]
    D --> F
    E --> F
    F -->|"fails and STRICT"| X1["Result BAD_CHECK_DIGIT"]
    F --> G["6 Normalise to GTIN-14 or text"]
    G --> H["7 Exact lookup: store scope then tenant scope"]
    H -->|"found"| K["11 Post-checks"]
    H -->|"not found"| I["8 Scale pattern: store then tenant, by priority"]
    I -->|"item code found"| J["Compute quantity"]
    J --> K
    I -->|"no pattern or no item"| L["9 Retired code?"]
    L -->|"yes"| X2["Result RETIRED_CODE"]
    L -->|"no"| M["10 Prefix rule"]
    M -->|"REJECT"| X3["Result NOT_A_PRODUCT"]
    M -->|"other"| X4["Result UNKNOWN_CODE plus event"]
    K -->|"all pass"| OK["Presentation, quantity, flags"]
    K -->|"fails"| X5["Result NOT_SOLD_HERE or NO_PRICE"]
```

### B8.5 Embedded weight and price

| Aspect | Rule |
|---|---|
| Weight pattern | The value is read as an integer, divided by 10 to the power of `value_decimals`, taken in `value_uom` and converted to the base unit through the unit factors. The quantity of presentations is that base quantity divided by the presentation `base_quantity`. |
| Price pattern | The embedded value is the **line total** the customer saw on the label. The quantity is derived: embedded price divided by the unit price (resolved by B9 for the presentation), rounded to the base-unit scale with half up. The line total stays equal to the embedded price. The derived quantity and the difference to the engine price are stored on the sale line. |
| Mismatch | When the engine price times the derived quantity differs from the embedded price by more than `price_mismatch_tolerance`, the line is flagged and the store policy decides (accept the label, block, or ask a supervisor). |
| Why the embedded price is authoritative | The customer agreed to the printed price. Recomputing it would produce a visible difference at the till. The stock effect still uses the derived quantity. |

Challenge to the brief: the brief lists "embedded weight/price" codes as one more barcode type. They are **not** identifiers. They are a reading rule plus an item code. They are therefore modelled as a configurable pattern and a separate item-code barcode, and not as registered codes. This avoids registering millions of one-off codes and handles vendor differences by configuration.

Worked example (Chile profile, illustrative data in section B11). Pattern "TEN-20-W": prefix "20", item code positions 3 to 7, value positions 8 to 12, weight, decimals 0, unit gram. Pattern "TEN-21-P": prefix "21", item code 3 to 7, value 8 to 12, price, decimals 0.

| Scan | Pattern | Item code | Value | Presentation | Quantity | Line total |
|---|---|---|---|---|---|---|
| 2000123012506 | TEN-20-W | 00123 | 01250 means 1250 g, so 1.250 kg | Cheese loose, per kg, price unit 1.000 kg | 1.250 | 1.250 times 5,990 is 7,487.50, rounded at the line (0 digits, half up, Chile profile example [U]) to 7,488 |
| 2100123029907 | TEN-21-P | 00123 | 02990 means 2,990 currency units | Same | 2,990 divided by 5,990 is 0.499165, rounded to 0.499 kg | 2,990 (embedded). Engine price for 0.499 kg is 2,989.01, rounded 2,989, difference 1, within a tolerance of 5 |

## B9. Price resolution

### B9.1 Algorithm and precedence

Inputs: tenant, store, terminal, optional customer segment, presentation, quantity `q` (in presentations), the sale instant `t`, and the master version held by the terminal. The same function runs in the cloud, on a branch server and on a terminal (functional architecture, pure domain library), so a given input gives the same output everywhere.

1. **Profile.** Take the country of the store, then the profile version in force at `t` (currency, minor digits, rounding point, rounding method).
2. **Candidate price lists.** Take the active assignments in force at `t` whose scope matches the sale: the terminal, the customer segment (when one is selected), the store, the tenant. If a tenant assignment has `is_locked`, only that list is a candidate. Otherwise order by scope specificity (terminal first, then customer segment, then store, then tenant), then by `priority`, then by the latest `valid_from`, then by `id`. Remove repeated lists, keeping the first.
3. **Base price.** For each candidate list in order, find for the presentation the version in force at `t` of each price entry (greatest `valid_from` not after `t`, not past `valid_to`, greatest `version_no`, `is_active` true). Among them choose the tier with the greatest `min_quantity` not above `q`. The first list that yields a price gives the base price and stops the search. A list with no tier for `q` (for example only a tier from 6 units and `q` is 1) is skipped, and the next list is tried. If no list yields a price, the result is `NO_PRICE`.
4. **Override.** Take the active override versions in force at `t` (`valid_from` not after `t`, `t` before `valid_to`) for the presentation whose scope matches, whose list is empty or equal to the chosen list, and whose `min_quantity` is not above `q`. Choose one only: scope specificity first (terminal, segment, store, tenant), then lower `priority`, then the latest `valid_from`, then `id`. Overrides never stack in Phase 1. `FIXED_PRICE` replaces the base price. `PERCENT_OFF` multiplies it by one minus the percent over 100. `AMOUNT_OFF` subtracts, with a floor of 0.
5. **Unit price and line amount.** Exact decimals. The line amount is the unit price times `q`. Nothing is rounded yet.
6. **Tax.** Take the tax assignment of the product for the country in force at `t` (store override first), then the rate in force at `t`. If the list is `INCLUSIVE`, the line amount is the gross, the net is the gross divided by one plus the rate, the tax is the gross minus the net. If the list is `EXCLUSIVE`, the line amount is the net, the tax is the net times the rate, the gross is the sum.
7. **Rounding.** One step at the rounding point of the profile. At `LINE`: round the gross (inclusive list) or the net and the tax (exclusive list) of each line. For an inclusive list the gross is rounded first and the net derived, then the tax is the difference, so the amount paid is never altered by tax splitting. At `DOCUMENT`: sum exact values, then round the totals. The method comes from the profile. The rule for splitting a rounded inclusive amount is a design proposal [U] and the country rule decides (OQ-D4-15).
8. **Cash rounding.** Applied only to the document total at tender, using the cash step of the profile when set.
9. **Manual discounts and cashier price changes** are not master data. The POS applies them after step 5 with approval and records them.
10. **Record.** The sale line stores the price list, the `price_entry` version row id, the override id and version, the tax category and rate, the master version, the exact unit price and the rounded amounts (contract C5).

Challenge to the brief: the brief says "precedence rules" without an order. Two choices are not obvious. First, a customer segment outranks the store, because a segment is deliberately selected for the sale while the store is where the sale happens (open: OQ-D4-17). Second, a missing price in a more specific list falls through to the next list instead of blocking the sale. The tenant default list must therefore be complete (V7), which is checked on publish. What would change the recommendation: a tenant whose segment prices must never be mixed with store prices. Then it locks the list at tenant level.

### B9.2 Worked example (Chile profile, illustrative values)

Data. Currency units are the Chile profile currency. The rate is the Chile profile example rate, UNCONFIRMED [U]. Rounding: line, half up, 0 minor digits (UNCONFIRMED [U]). All price lists are tax-inclusive (profile example).

| Table | Record | Value |
|---|---|---|
| price_list | PL-STD | tenant default, inclusive |
| price_list | PL-STOREB | store B list, inclusive |
| price_list | PL-WHOLESALE | segment list, inclusive |
| price_list_assignment | tenant to PL-STD | priority 100 |
| price_list_assignment | store B to PL-STOREB | priority 100 |
| price_list_assignment | segment WHOLESALE to PL-WHOLESALE | priority 100 |
| price_entry (BUT-250, "Butter salted 250 g") | PL-STD, min 1 | 1,790 |
| price_entry | PL-STOREB, min 1 | 1,890 |
| price_entry | PL-WHOLESALE, min 1 | 1,690 |
| price_entry | PL-WHOLESALE, min 6 | 1,590 |
| price_override O1 | scope tenant, percent off 10, min 1, valid Saturday 2026-12-05 00:00 to Sunday 2026-12-06 23:59:59, priority 50, reason WEEKEND | |
| price_override O2 | scope store A, fixed price 1,500, min 1, same period, priority 10, reason STORE_A_PROMO | |

| Case | Inputs | Step 2 candidates | Step 3 base | Step 4 override | Unit price | Line |
|---|---|---|---|---|---|---|
| 1 | Store B, no segment, q 1, Saturday 11:00 | PL-STOREB, PL-STD | PL-STOREB tier 1: 1,890 | O1 applies (tenant scope). O2 is store A, not a match. 1,890 times 0.90 | 1,701 | 1,701 |
| 2 | Store B, segment WHOLESALE, q 6, Saturday 11:00 | PL-WHOLESALE, PL-STOREB, PL-STD | PL-WHOLESALE, greatest tier not above 6 is min 6: 1,590 | O1. 1,590 times 0.90 | 1,431 | 8,586. Gross 8,586, net 7,215, tax 1,371 (net is 8,586 divided by 1.19 is 7,215.126, rounded 7,215) |
| 3 | Store A, no segment, q 1, Saturday 11:00 | PL-STD (no store A list) | 1,790 | O1 (tenant) and O2 (store) match. Store scope is more specific than tenant: O2 wins. Fixed 1,500 | 1,500 | 1,500 |
| 4 | Store B, no segment, q 1, Wednesday 2026-12-09 | PL-STOREB, PL-STD | 1,890 | none in force | 1,890 | 1,890 |
| 5 | Store B, segment WHOLESALE, q 3, Wednesday 2026-12-09 | PL-WHOLESALE, PL-STOREB, PL-STD | PL-WHOLESALE tier min 1 (3 is below the tier of 6): 1,690 | none (a weekday) | 1,690 | 5,070 |

Rounding point example. A presentation priced 1,745 with a 10 percent override has an exact unit price of 1,570.50. For q 6 the exact line is 9,423.00. Rounding at the line gives 9,423. Rounding the unit price first (1,571) then multiplying gives 9,426. The two differ by 3, which is why the rounding point is a profile setting and one shared function does it (functional risk R6).

### B9.3 The same flow under the Mexico profile (illustrative values)

Mexico profile example: currency MXN with 2 minor digits (UNCONFIRMED [U], the page S-MEX-04 only shows an amount printed as "MXN 100.00"), general IVA rate 0.16 [V S-MEX-05], inclusive list (UNCONFIRMED [U] as a Mexican default), line rounding, half up (UNCONFIRMED [U]). Butter 250 g priced 42.90, q 6, tenant override 10 percent off. Unit price 38.61, line 231.66. Net is 231.66 divided by 1.16, 199.7069, rounded 199.71. Tax is the difference, 31.95. The same product structure and the same algorithm gave the Chile case, only the profile records differ.

## B10. Cost update rules

| # | Rule |
|---|---|
| CR-1 | **Receipt cost per base unit** = purchase price per purchase presentation divided by the `base_quantity` of that presentation. Exact, then rounded once to 6 digits, half up. Landed costs (freight, duties) are a future extension and enter as a separate event type. |
| CR-2 | **Last cost** = receipt cost per base unit of the latest receipt, per costing scope. |
| CR-3 | **Weighted average** (method `WEIGHTED_AVERAGE`), at a receipt: new average = (on hand before times average before, plus receipt quantity times receipt cost) divided by (on hand before plus receipt quantity). All values in base units. Exact intermediates. Rounded once to 6 digits, half up. The caller (the future inventory module) supplies the on-hand quantity. |
| CR-4 | If on hand before is zero or negative, the new average equals the receipt cost (a negative balance does not weigh the average). |
| CR-5 | An **issue** (sale, shrinkage, transfer out) changes neither the average nor the last cost. It is valued at the average in force at posting. |
| CR-6 | An **inventory difference** from a count changes neither the average nor the last cost. It is valued at the average in force. |
| CR-7 | `MANUAL` and `IMPORT` events set values directly. They need a permission and a reason, and they write an audit entry. A `CORRECTION` replaces the effect of an earlier event with a new row that names the replaced event in `corrects_event_id`. Nothing is edited. |
| CR-8 | Sale prices never change a cost, and costs never change a sale price in Phase 1. A margin rule (price from cost) is a future module. |
| CR-9 | Cost per presentation = cost per base unit times `base_quantity`. Always derived and shown rounded to 4 digits. |
| CR-10 | Cost and supplier data are never sent to terminals (contract C6). |
| CR-11 | The costing scope (tenant or store) is a tenant setting. Changing it later needs a migration of the cost records (OQ-D4-5). The guard on `tenant_cost_setting` refuses the change once the tenant has a `cost_record`; the migration tool is not built. |

Valuation note. Stock value is quantity times average, rounded to the money scale **at reporting time**. The average stored at 6 digits can differ from the exact average by less than 0.0000005 per base unit. For a box bought at 7,000 for 12 units, the receipt cost per unit is 583.333333, and 12 units of it are 6,999.999996, which is 0.000004 below the box price. The residual is below any minor unit of every currency considered and is not tracked as a separate amount in Phase 1.

## B11. Concrete example records

All data are fictional. Barcodes use a made-up number range that is not allocated to any company. Check digits were computed with the rule of B8.1. Quantities and costs were recomputed by script (section 21). The currency of the first set is the Chile profile example. The second set is the Mexico profile example.

### B11.1 Shared master records, Chile profile example

Tenant `T-CL-001` (a fictional tenant, no sizing implied). Store `S-A`, `S-B`. Country profile `CL`.

**country_profile (Chile profile example, version 1, tags per cell)**

| Attribute | Value | Tag |
|---|---|---|
| currency_code | CLP | UNCONFIRMED in `sources.md` [U] |
| currency_minor_digits | 0 | [U] |
| price_tax_mode_default | INCLUSIVE | Chile profile example, [U] |
| tax_display_rule | SEPARATE_LINE | [V S-SII-10] (tax amount shown separately on the boleta, the Chilean sales receipt) |
| rounding_point, rounding_method | LINE, HALF_UP | [U] |
| cash_rounding_step | empty | [U] (not found in sources) |

**tax_category and tax_rate (Chile profile example)**: category `STANDARD` kind `TAXABLE`, rate 0.190000 valid from the profile start, UNCONFIRMED [U] (not in `sources.md`). Category `EXEMPT` kind `EXEMPT`, [U].

**unit_of_measure**

| code | dimension | factor_to_reference | is_reference | quantity_scale |
|---|---|---|---|---|
| g | MASS | 1 | yes | 0 |
| kg | MASS | 1000 | no | 3 |
| unit | COUNT | 1 | yes | 0 |

**E1 and E4 butter**

| Table | Key fields | Values |
|---|---|---|
| product | code BUT, name "Butter", base_uom_id = kg, is_stocked true | |
| variant | code BUT-S (salted, default), variation_key empty | |
| presentation P1 | code BUT-S-KG, name "Butter salted, per kg (purchase and count)", FIXED, base_quantity 1.000000, label 1 kg, can_buy true, can_sell false, can_count true | no barcode |
| presentation P2 | code BUT-S-250, name "Butter salted 250 g", FIXED, base_quantity 0.250000, label 250 g, can_sell true, is_default_sale true | label factor check: 250 g times 1 equals 0.250 kg times 1000 |
| presentation P3 | code BUT-S-250X6, name "Butter salted 250 g, pack of 6", FIXED, base_quantity 1.500000, label "6 x 250 g", can_sell true | 6 times 0.250 |
| barcode | P2: EAN_13 raw 9000000000018, normalised 09000000000018, check digit valid, primary | fictional |
| barcode | P3: EAN_13 raw 9000000000025, normalised 09000000000025, valid, primary | fictional |
| price_entry | PL-STD, P2, min 1, 1,790 inclusive, valid 2026-11-01 | |
| price_entry | PL-STD, P3, min 1, 9,990 inclusive | 6 times 1,790 is 10,740, so the pack is 750 below six singles |
| product_tax_assignment | BUT, CL, STANDARD | |
| variant_supplier | BUT-S, supplier "Dairy A", purchase presentation P1 (per kg), last purchase price 5,600, preferred | |
| cost_record | BUT-S, scope STORE S-B, last 5,600.000000, average 5,353.846154, method WEIGHTED_AVERAGE | See below |

**E1 effects on stock and cost (the inventory module is future and is not built. The records below are illustrative ledger lines that show the model works, they are not Phase 1 tables).**

| Step | Document | Entered quantity | Quantity in base unit (kg) | On hand after (kg) | Average cost per kg after | Note |
|---|---|---|---|---|---|---|
| 0 | Opening balance | 40.000 kg (P1) | +40.000 | 40.000 | 5,200.000000 | Stock value 208,000.0000 |
| 1 | Receipt, bought per kg | 25.000 kg (P1) at 5,600 per kg | +25.000 | 65.000 | 5,353.846154 | (40 times 5,200 plus 25 times 5,600) divided by 65 is 348,000 divided by 65 = 5,353.846153..., rounded half up to 6 digits. Last cost 5,600.000000. Value 348,000.0000 |
| 2 | Sale, 12 portions | 12 times P2 (250 g) | -3.000 (12 times 0.250) | 62.000 | 5,353.846154 (unchanged) | Cost of goods sold 16,061.5385 |
| 3 | Count | Counted 247 portions (P2) = 61.750 kg | -0.250 (difference) | 61.750 | 5,353.846154 (unchanged) | Difference is exactly 1 portion, value 1,338.4615 loss |

Derived values: cost per 250 g presentation after step 1 is 5,353.846154 times 0.250 = 1,338.4615 (4 digits). Last cost per 250 g is 1,400.0000. Portions that can be sold from 62.000 kg: 62.000 divided by 0.250 is 248, remainder 0.

**E4 pack of 6 portions.** Selling 2 packs (P3) issues 2 times 1.500 = 3.000 kg. Cost per pack is 1.500 times 5,353.846154 = 8,030.7692. Price 9,990 inclusive.

**E2 and E3 canned tomatoes (base unit "unit")**

| Table | Key fields | Values |
|---|---|---|
| product | code TOM, name "Canned tomatoes 400 g", base_uom_id = unit | |
| variant | code TOM-D (default) | |
| presentation T1 | code TOM-D-1, single can, FIXED, base_quantity 1 | label "1 unit" |
| presentation T6 | code TOM-D-6, pack of 6 cans, FIXED, base_quantity 6, can_sell true | |
| presentation T12 | code TOM-D-12, box of 12 cans, FIXED, base_quantity 12, can_sell true, can_buy true, can_count true | |
| barcode | T1: EAN_13 9000000000032, normalised 09000000000032, valid | fictional |
| barcode | T6: EAN_13 9000000000049, normalised 09000000000049, valid | fictional |
| barcode | T12: ITF_14 19000000000039, normalised 19000000000039, valid | The case code. Indicator 1, then the first 12 digits of the single can code, then a new check digit. A different GTIN from the single |
| price_entry | PL-STD, T1, min 1, 790 | |
| price_entry | PL-STD, T6, min 1, 4,290 | 6 times 790 is 4,740, saving 450. Per can 715.0000 |
| price_entry | PL-STD, T12, min 1, 8,200 | 12 times 790 is 9,480, saving 1,280. Per can 683.3333 |
| variant_supplier | TOM-D, supplier "Foods B", purchase presentation T12, last purchase price 7,200, preferred | Cost per base unit 7,200 divided by 12 = 600.000000 |
| cost_record | TOM-D, STORE S-B | Average 586.486486 after the receipt below |

Illustrative ledger (future inventory):

| Step | Document | Entered | Base units | On hand after | Average cost per unit after |
|---|---|---|---|---|---|
| 0 | Opening | 100 units (T1) | +100 | 100 | 580.000000 |
| 1 | Receipt, 4 boxes at 7,200 | 4 times T12 | +48 | 148 | (100 times 580 plus 48 times 600) divided by 148 = 86,800 divided by 148 = 586.486486 |
| 2 | Sale | 1 pack (T6), 1 box (T12), 1 single (T1) | -6, -12, -1 = -19 | 129 | unchanged. Cost of goods sold 19 times 586.486486 = 11,143.2432 |

One stock (129 units), one average cost (586.486486), three presentations. Cost per pack 3,518.9189, per box 7,037.8378 (12 times 586.486486 is 7,037.837832, and the exact value is 7,037.837838, a residual of 0.000006, section B10 valuation note).

**Cheese sold by weight (variable weight and scale codes)**

| Table | Key fields | Values |
|---|---|---|
| product | code CHE, base_uom_id = kg | |
| variant | CHE-D (default) | |
| presentation | code CHE-D-KG, VARIABLE, base_quantity 1.000000, min_increment 0.005, can_sell true | |
| barcode | symbology SCALE_ITEM, raw and normalised "00123", scope all stores | Item code that scales print |
| barcode_scale_pattern TEN-20-W | prefix "20", item code 3 to 7, value 8 to 12, WEIGHT, decimals 0, unit g, EAN_13, priority 10 | Same layout as the pattern documented for Loyverse [V S-LOY-04] |
| barcode_scale_pattern TEN-21-P | prefix "21", item code 3 to 7, value 8 to 12, PRICE, decimals 0, EAN_13, tolerance 5, priority 20 | Same layout idea as the price pattern documented for Square [V S-SQU-07] |
| price_entry | PL-STD, CHE-D-KG, min 1, 5,990 per kg | |

### B11.2 Chile profile example set (summary)

| Entity | Count in the example | Where the Chile profile differs from the generic model |
|---|---|---|
| country_profile CL | 1 | Currency, minor digits, rate, rounding, tax mode, all [U] except the separate tax line [V S-SII-10] |
| tax_category and tax_rate | 2 categories, 1 rate | Rate 0.190000 [U] |
| price_list | 3 (PL-STD, PL-STOREB, PL-WHOLESALE) | Inclusive tax mode from the profile |
| product, variant, presentation | 3 products, 3 variants, 7 presentations | None. Structure identical to Mexico |
| barcode | 5 fixed barcodes plus 1 scale item code | None |
| price_entry | 4 for butter in B9.2, plus 3 for tomatoes, 1 pack of butter and 1 cheese | None |

### B11.3 Mexico profile example set

Tenant `T-MX-001` (a fictional tenant). Store `S-M1`. Country profile `MX`. The product structure is identical to B11.1. Only the profile, the currency, the rate, the prices and the barcodes differ.

| Table | Values | Tag |
|---|---|---|
| country_profile MX v1 | currency MXN, minor digits 2, price tax mode INCLUSIVE (profile example), tax display SEPARATE_LINE (inferred, not found for retail receipts), rounding LINE, HALF_UP | Currency and digits [U], mode [U], display [U], rounding [U]. S-MEX-04 prints "MXN 100.00", used only as an indication |
| tax_category / tax_rate | `STANDARD`, rate 0.160000 | [V S-MEX-05] (general rate charged separately). Zero rate, exempt and border rate are [U] |
| unit_of_measure | g, kg, unit as in B11.1 | |
| Butter product, variant, P1 P2 P3 | Same as B11.1 (BUT, BUT-S, 1.000, 0.250, 1.500 kg) | |
| barcode | P2: EAN_13 9000000001015 (valid). P3: EAN_13 9000000001022 (valid) | fictional |
| price_list MX-STD | currency MXN, inclusive | |
| price_entry | P2 42.90. P3 239.00 | 6 times 42.90 is 257.40, pack is 18.40 below |
| Tomato product, T1 T6 T12 | Same as B11.1 | |
| barcode | T1: EAN_13 9000000001039. T6: EAN_13 9000000001046. T12: ITF_14 19000000001036 | fictional |
| price_entry | T1 17.50. T6 94.00. T12 180.00 | |
| cost_record butter (STORE S-M1) | Opening 40.000 kg at 98.000000. Receipt 25.000 kg at 105.000000. Average (3,920 plus 2,625) divided by 65 = 100.692307..., stored 100.692308. Cost per 250 g 25.1731 | Illustrative ledger |
| cost_record tomato (STORE S-M1) | Opening 100 units at 11.000000. Receipt of 4 boxes at 138.00 per box (11.50 per unit, 48 units). Average 11.162162 | Illustrative ledger |
| Price resolution | See B9.3: 6 portions, 10 percent off, line 231.66, net 199.71, tax 31.95 | |

What a second country needs beyond data (not in the model): a fiscal plug-in for documents (functional section 8.3). Mexico document rules (CFDI, stamping by an authorised provider) are not part of the product master [V S-MEX-01, S-MEX-02].

---

## B12. Configuration inheritance applied to product-related settings

The precedence is the one of the functional architecture (section 4.1): platform default, country profile, tenant, store, terminal. The most specific level wins unless a lock applies. A lock by the country profile or at tenant stops the chain (section 4.2). Every resolved value carries its origin. The values below are proposals. "Floor" is the most specific level allowed to set the value.

| Setting key | Meaning | Platform default | Country profile | Tenant | Store | Terminal | Floor | Typical lock |
|---|---|---|---|---|---|---|---|---|
| price.list_assignment | Which price list applies | none | not set | Tenant assignment (data in `price_list_assignment`) | Store assignment | Terminal assignment | Terminal | At tenant (`is_locked`) |
| price.tax_mode_default | Inclusive or exclusive for new lists | `INCLUSIVE` | Sets the value | Allowed only inside what the profile allows | n/a | n/a | Tenant | By profile |
| price.rounding_point | Line or document | `LINE` | May lock | Sets if not locked | n/a | n/a | Tenant | By profile |
| price.rounding_method | Half up, half even, up, down | `HALF_UP` | Sets and usually locks | Sets if not locked | n/a | n/a | Tenant | By profile |
| price.cash_rounding_step | Cash tender step | none | Sets | No | No | No | Profile | By profile |
| price.manual_price_allowed | Cashier may enter a price when none exists | no | not set | Sets | May override | May override | Terminal | At tenant |
| price.max_replica_age | Stale-price warning or block age | 24 h (functional example) | not set | Sets | May override | May override | Terminal | At tenant |
| price.embedded_price_policy | Accept, block or ask on a mismatch of the embedded price | accept with flag | not set | Sets | May override | No | Store | At tenant |
| barcode.check_digit_policy | `STRICT`, `WARN` or `OFF` | `STRICT` | not set | Sets | No | No | Tenant | At tenant |
| barcode.scale_patterns | Scale label readers (data in `barcode_scale_pattern`) | none | not set | Tenant patterns | Store patterns override a tenant pattern | No | Store | No |
| barcode.retired_sale_policy | Block or ask a supervisor when a retired code is scanned | block | not set | Sets | May override | No | Store | At tenant |
| barcode.reuse_cooling_days | Days before a retired code can be reassigned | 0 (proposal 180) | not set | Sets | No | No | Tenant | No |
| inventory.allow_negative_stock | Sell below zero stock | no | not set | Sets | May override | No | Store | At tenant. A `variant_store_setting` value is more specific for one variant and wins over the store level |
| cost.scope | Costing at tenant or store level | `STORE` | not set | Sets | No | No | Tenant | At tenant, and changing it needs a migration |
| cost.method | Weighted average, last, standard, FIFO | `WEIGHTED_AVERAGE` | May lock if a country requires another method [U] | Sets | No | No | Tenant | By profile |
| catalog.required_attributes | Extra mandatory attributes (data in `attribute_definition`) | none | not set | Tenant definitions | No | No | Tenant | No |
| sync.price_horizon_days | Future price days sent to terminals | 30 (illustrative) | not set | Sets | May override | No | Store | No |
| sync.tombstone_retention_days | Days a retired row stays in the feed | 90 (illustrative) | not set | Sets | No | No | Tenant | No |

Worked example. A tenant sets `barcode.check_digit_policy` to `WARN` because its supplier codes have bad check digits. The platform default is `STRICT`. The country profile does not touch it. The result for every terminal of the tenant is `WARN`, with origin "tenant". If the tenant had locked it at `STRICT`, a store value of `WARN` would be ignored and logged as a rejected change.

The units of measure and their decimal precision are data, not configuration. They are defined once per tenant and are not overridden per store.

## B13. Synchronisation implications for the POS local store

The master is the only writer of the catalogue. Terminals never write catalogue, price or cost data (C1). So the catalogue has no write-write conflict between terminals. Conflicts exist only between two catalogue editors, which the master resolves by optimistic concurrency on `row_version` (a stale write is rejected).

### B13.1 What is downloaded to a terminal

| Entity | Downloaded | Scope of the download | Reason |
|---|---|---|---|
| `product`, `variant`, `presentation` | Yes | Sellable in the store (via `variant_store_setting`) and `can_sell`, plus retired rows needed to resolve returns during the retention period | Identification and display |
| `unit_of_measure` | Yes | All of the tenant | Conversion, scale |
| `barcode` | Yes | All active and recently retired | Resolution (B8) |
| `barcode_scale_pattern` | Yes | Store and tenant patterns | B8 |
| `barcode_prefix_rule` | Yes | Platform | B8 |
| `product_category` | Yes | Tenant | Search and default tax |
| `product_tax_assignment`, `tax_category`, `tax_rate` | Yes | The country of the store | Tax computation |
| `country_profile` | Yes | The country of the store, current and next version | Currency, rounding |
| `price_list`, `price_list_assignment` | Yes | Lists that apply to the store, terminal, tenant and the segments in use | B9 |
| `price_entry` | Yes | Versions in force now and versions that start within the price horizon, for the lists that apply | B9, future-dated prices offline |
| `price_override` | Yes | In force or starting within the horizon | B9 |
| `customer_segment` | Yes | Tenant | Choice at the till |
| `variant_store_setting` | Yes | The store | Assortment and negative-stock rule |
| `attribute_definition` | Only `pos_visible` | Tenant | Display |
| `store_ref` | Yes | The store | Context |
| `cost_record`, `cost_event`, `supplier_ref`, `variant_supplier` | **No** | | Margin data stays off lanes (C6) |
| `external_ref`, `audit_log`, `change_feed` | **No** | | Not needed locally |
| Old price versions already replaced | No | | The sale line stores the price it used (C5) |

### B13.2 Mechanics

| Topic | Proposal |
|---|---|
| Version assignment | When a change commits, the master takes the next value of a **per-tenant** counter and writes it as `row_version` and as `seq` in `change_feed`. The cursor of a terminal is the greatest `seq` it applied. |
| Snapshot | A full snapshot of the entities above for one store, labelled with the greatest `seq` at the time. Used at enrolment (functional section 9.8) and after a reset. |
| Delta | All feed entries of the tenant with `seq` greater than the cursor, where `scope_store_id` is empty or equals the store. |
| Apply rule | A terminal applies a record only if the incoming `row_version` is greater than the one it holds. This makes replays and out-of-order deliveries harmless (idempotent). |
| Tombstones | A retired row stays in the feed with operation `RETIRE` and keeps its row in the table. A terminal marks the row retired. A retired row is physically dropped locally only after the retention period. |
| Retention and reset | The feed keeps tombstones for at least the maximum offline duration plus a margin (default illustrative 90 days). A terminal whose cursor is older than the oldest retained entry receives a full snapshot instead of a delta. |
| Future-dated prices | Price entry and override versions that start within the price horizon are sent in advance, so the price changes at `valid_from` even when the terminal is offline (functional section 9.7). |
| Version in use | The terminal reports its cursor as the master version in each heartbeat and writes it on every sale line (C5). The heartbeat of the fleet status contract K9 also carries the time the cursor was applied (round 5, `02-technical-architecture.md` section 3.4). |
| Latest seq and commit time (round 5) | The master answers a cheap query for the greatest `seq` visible to a store, with no entity data, which is the content of a change hint (the hint carries only the new `seq`). It also answers the commit time (`committed_at` of B3.12) of a given `seq`, which equals the `row_version` of the changed row. Both are inputs of the 20 second propagation measurement (`02-technical-architecture.md` section 6.12). |
| Decimals | Transported as strings (or integers of the minor scale), never as binary floating point (A4.3). |
| Ordering of dependent rows | A delta batch is applied in one local transaction so that a presentation and its barcode appear together. |
| Unknown codes | The POS sends unknown-code events (C8). The master never accepts catalogue writes from the POS. |

### B13.3 Illustrative size (not a requirement, Q8 open)

Assume 50,000 variants, 1.5 presentations per variant, 2 barcodes per presentation, 3 applicable price lists and 1.3 price tiers per presentation and list. That gives 75,000 presentations, 150,000 barcodes and 292,500 price entries, about 567,500 rows with the variants, and about 85 MB at an assumed 150 bytes per row (section 21). It is a size for one store download and shows that a terminal can hold the whole store catalogue. The assumption is labelled illustrative and no customer is the basis (Q3, X9).

## B14. Audit

| Rule | Detail |
|---|---|
| What is audited | Every create, change and retire of every table in B3, with the actor, the time, the before and after state, the reason, the source and a correlation id. |
| Append-only | `audit_log` accepts inserts only. `price_entry`, `price_override`, `cost_event` and `change_feed` are append-only by design, so the price and cost history is itself an audit trail. |
| Reason required | Price version, price override, cost event of type `MANUAL`, `IMPORT` or `CORRECTION`, barcode reassignment or reuse, retire and replace of a presentation, and any lock change. |
| Adapter writes | An import writes audit entries with `actor_type` `ADAPTER` and the batch reference. |
| Visibility | Costs and audit are visible by role (functional section 10). They are not sent to terminals. |
| Retention | A tenant policy and the country rule (functional section 10.3, A3), UNCONFIRMED per country [U]. |
| Tamper evidence | A hash chain is used for fiscal events (functional section 10.3). It is not required for catalogue audit in Phase 1 and can be added by an extra column. |

## B15. SAP B1 adapter boundary

### B15.1 Boundary

Q1 decided that SAP B1 is an optional adapter. Q13 is **accepted** (option C of job 002: a price model owned by this product, SAP as an adapter that fills it).

Update 2026-12-03 (D-R8 answered): the import and SAP adapter (roadmap increment 1.8) is deferred and is not in the MVP. This section stays as the boundary design and `external_ref` stays in the model as an extension point. Nothing in it is a Phase 1 scope commitment.

| Aspect | Decision |
|---|---|
| Port | A catalogue import port in the master unit. The SAP adapter is one implementation. A file or API import is another. |
| Direction | Import only, from SAP into the master (optional per tenant). The existing push of CC Suite products to SAP (job 002 section 2.1, Layer A) is outside this model. |
| How it writes | Through the same public API as the user interface. It never writes tables directly, so validations V1 to V12 and the audit apply. |
| Identity | `external_ref` maps every imported entity to its SAP key (item code, price list number, barcode, unit of measure entry). The core tables have no SAP column. |
| Idempotency | An import is an upsert by `external_ref`. A fingerprint (`external_hash`) skips unchanged rows. |
| Ownership | While the adapter is enabled, the fields listed in `external_ref.owned_fields` are read-only in the master, so the next import does not overwrite a manual edit silently. A tenant can release a field. |
| Tenant scoping | Every imported row carries the tenant of the adapter configuration. The SAP mirror tables of the existing system have no `tenant_id` (checked read-only: the `ma_codigos_barra` table of `Database/maestra.script.sql` has the columns code, item number and unit only). The adapter must therefore never copy mirror rows without assigning the tenant. |
| Source of SAP data | Job 002 found the data in the mirror (Service Layer to MySQL). Whether the adapter reads the Service Layer or the mirror is open (OQ-D4-18). |

### B15.2 Mapping (SAP concept to this model)

The SAP table names are those cited by job 002 (sections 2.1 and 2.2). The mapping is a proposal and was **not** validated against live SAP data (job 002 did not query SAP).

| SAP concept (job 002) | This model | Mapping rule | Status |
|---|---|---|---|
| Item master (OITM, `ma_product`) | `product`, default `variant` | Item code becomes product and variant code. Inventory unit becomes the base unit. | Proposal |
| Item active or frozen flag | `status` | Frozen means retired | Proposal |
| Unit of measure and group (OUOM, OUGP, UGP1) | `unit_of_measure`, `presentation` | Each alternate unit of the item group becomes a presentation. `base_quantity` = base quantity divided by alternate quantity of the group definition, relative to the inventory unit. | Proposal |
| Barcode per unit of measure (OBCD) | `barcode` | The barcode of a unit entry goes to the presentation of that entry. Pack barcodes with a "-CF" suffix, excluded by existing queries (job 002 section 3), become barcodes of pack presentations. | Proposal |
| Price list header (OPLN) | `price_list` | Gross-price flag becomes `tax_mode`. Validity dates become `valid_from`, `valid_to`. | Proposal |
| Item price per list (ITM1) | `price_entry` | One entry per item, list and presentation. Decimal type, never the floating type of the mirror. | Proposal |
| List quantity UDFs (`U_Cantidad`, `U_CantidadMax`) | `min_quantity` tiers | Seeded from the UDF. The fixed thresholds 3 and 1000 in the existing feed code are **not** copied. | Proposal, needs job 002 questions 1 and 2 |
| List warehouse UDF (`U_Bodega`) | `price_list_assignment` to store | An explicit assignment replaces the environment variables `LISTA_PRECIOS` and `LISTA_SUCURSALES` | Proposal |
| List type UDF (`U_Tipo`, retail or wholesale) | `customer_segment` and assignment | Wholesale lists map to a segment. The meaning of the values is UNCONFIRMED [U] | Open |
| Tax code (OSTC, `ArTaxCode`) | `tax_category` through a per-tenant mapping table | The adapter does not set rates. Rates come from the country profile. | Proposal |
| Warehouse stock (OITW), min and max | `variant_store_setting` | Min and max in base unit. The SAP quantity on hand is **not** imported (inventory is future). | Proposal |
| Scale flags (`U_CC_UsaBalanza`, `U_CC_EsUnitario`, `U_POS_CodBalanzaMin/May`) | `presentation.quantity_kind`, `SCALE_ITEM` barcodes | Meaning of the flags and codes UNCONFIRMED until sampled [U] | Open |
| Last purchase and average cost (OITM cost fields) | `cost_record`, `cost_event` of type `IMPORT` | Only if the tenant wants SAP as cost owner | Proposal |
| Business partner (supplier, OCRD) | `supplier_ref` | | Proposal |
| Special prices (OSPP, SPP1, SPP2), discount groups (ODSC, OEDG), period and volume discounts | **None** | Not mirrored today (job 002 section 2.2). Out of scope, job 002 option D, gated by its question 4 | Out of scope |

### B15.3 Job 002 logical sketch versus this model

| Job 002 sketch (section 3.2) | This model | Change and why |
|---|---|---|
| `price_list(id, tenant_id, code, name, currency, is_gross, valid_from, valid_to, sap_price_list_no, kind)` | `price_list` | `is_gross` becomes `tax_mode`. The SAP number moves to `external_ref`. `kind` becomes segment assignment. A country is added. |
| `branch_price_list(tenant_id, sucursal_id, price_list_id, priority)` | `price_list_assignment` | Generalised to scopes tenant, store, terminal, segment, with a lock. |
| `product_price(id, tenant_id, product_code, price_list_id, uom_code, price, valid_from, valid_to)` | `price_entry` | Keyed by presentation instead of product code and unit code. Append-only versions. |
| `price_tier(id, product_price_id, min_qty, max_qty, unit_price or discount_pct)` | `price_entry.min_quantity` | A tier is another entry with a larger `min_quantity`. No `max_qty` because the next tier ends the previous one. A discount percent is an override, not a tier. |
| `product_pack(id, tenant_id, product_code, barcode, uom_code, units_per_pack, pack_price)` | `presentation`, `barcode`, `price_entry` | A pack is a presentation with its own barcode and price. |
| `promotion` and `promotion_item` (phase 3) | `price_override` (minimal) | Only the validity and price effect are modelled. The campaign engine is future. |
| `sale_detalle: applied_rule, list_price` | Sale line contract C5 | Defined in section B15.5 (fields the master makes resolvable). |
| "All money as DECIMAL" | Section A4.3 | Kept. |

### B15.4 Findings of job 002 carried forward

| Job 002 finding | How this model carries it |
|---|---|
| D1. Price not persisted | Price is a first-class append-only entity with history. |
| D2. Sale line loses the product reference, value and discount | Contract C5 and the identifiers in B15.5 make every line traceable to presentation, price version and override. |
| D3. `tenant_id` nullable or missing on legacy rows | `tenant_id` is required and part of every key. The adapter assigns it. |
| D4. Catalogue truncated at 1,000 items | Snapshot plus change feed with a cursor, no page cap (B13). |
| D5. Fixed 16 percent tax constant, gross versus net ignored | Tax rate lives only in the country profile. Tax mode is stored per price list. |
| D6. Barcode equal to item code | Real barcodes of all symbologies, with normalisation and resolution (B8). |
| Non-deterministic price (list not filtered, grouping on barcode) | One deterministic algorithm with tie-breaks (B9). |
| Floating-point price column in the mirror | Exact decimals only. |
| Tiers implicit in code (3 and 1000) | Explicit `min_quantity` rows. |
| List to warehouse mapping in environment variables | Explicit assignment data. |
| No validity windows used | `valid_from` and `valid_to` everywhere, sent ahead to terminals. |
| Special prices and discount groups not mirrored | Out of scope, gated by job 002 question 4 (OQ-D4-10). |
| In-app POS price tables to be replaced | Not touched. The POS is a separate unit (Q2). |

Job 002 open questions that still affect the adapter (not answered by `answers.md`): questions 1 and 2 (where wholesale rules live, the 3 and 1000 thresholds), 4 (customer prices), 5 (what "pack" means in SAP, answered in design by presentations), 6 (gross versus net, tax rules) and 9 (which schema). They are open items of the adapter job and not of the master model.

### B15.5 What the sale line must be able to reference (contract C5, input to the POS unit)

`presentation_id`, `variant_id` (derived), quantity in the sold unit, quantity in base unit, `price_list_id`, `price_entry` version row id, `price_override` id and version, exact unit price, rounded amounts, `tax_category_code` and rate, tax mode, master version (cursor), the scanned string and the resolution result, the embedded value and the price mismatch flag when relevant. The master guarantees that all these identifiers stay resolvable (rows are retired, never removed, C4).

## B16. Room for future modules without rebuild

### B16.1 Inventory extension points (not built)

| Future entity | Key | Content | Built now? |
|---|---|---|---|
| Stock location | tenant, id | Belongs to a store. Kinds: default location (one per store in the MVP), warehouse. Option H-B of the functional architecture. | No. Only the rule "stock is per location, a store has one default location". |
| Stock movement (ledger) | tenant, id | location, variant, presentation, quantity entered, quantity in base unit, movement type (receipt, sale, return, adjustment, shrinkage, transfer out, transfer in, count difference), document reference, time, actor | No. Append-only. |
| Stock balance | tenant, location, variant | Cached sum of movements, rebuildable | No |
| Reservation | tenant, id | location, variant, quantity in base unit, owner (order, suspended sale), expiry | No |
| Count session and line | tenant, id | location, counting presentation, counted quantity entered, quantity in base unit, difference | No |
| Transfer | tenant, id | from and to location, lines, state with in-transit | No |
| Lot | tenant, id | variant, code, expiry (GS1 identifiers 10 and 17 [U]) | No |

How the brief's quantities derive from them: physical = sum of movements of the location, reserved = sum of open reservations, available = physical minus reserved, in transit = transfer-out movements without a matching transfer-in. Nothing is stored as an independent column that can drift. Movements carry the presentation (traceability) and always the base quantity (consistency, rule R3).

### B16.2 Table of future modules

| Future module | What it needs from the master | Hook that exists now | What Phase 1 must not do | Rebuild needed? |
|---|---|---|---|---|
| Purchase orders, goods receipt, suppliers | Purchase presentation, supplier item code, last price | `variant_supplier`, `supplier_ref`, `presentation.can_buy`, cost event type `RECEIPT` | Build supplier or purchase tables | No. New tables reference existing keys |
| Shrinkage, adjustments, counts | Counting presentation, base quantity, reason catalogue | `presentation.can_count`, base-unit rule | Store balances | No |
| Warehouses, transfers | Stock location key | Store with default location rule | Add warehouse to prices or terminals | No |
| Picking, packing, order preparation | Sellable presentations, location stock | Presentation entity | | No |
| Online sales, ecommerce | The catalogue as a feed with attributes and a channel | `change_feed`, `attributes`, price list assignment scope | A channel column in prices | Small: a scope type `CHANNEL` in assignments and overrides (enum extension) |
| Promotions management | Campaign rules that produce price effects | `price_override` with `reason_code` and `source_ref` | Campaign tables | No. The module writes overrides, or adds its own tables and a pointer |
| Loyalty | Customer or segment price effect | `customer_segment` scope | Customer table | No |
| Customers and price lists | Customer records bound to segments and lists | Segment scope in assignments and overrides | Customer table | No |
| Profitability reports, cost control | Dated cost and price history | `cost_event`, versioned `price_entry` | | No |
| Accounting and ERP integration | Stable external keys and events | `external_ref`, `change_feed`, UUID identifiers | ERP-specific columns | No |
| Dispatch guides | Product identification, quantities, units | Presentation and base quantity | | No |
| Lot, expiry, serial | Lot key in the ledger | GS1 application identifiers read at the POS | Lot tables | Ledger extension only |
| FIFO cost | Layers per receipt | `cost_event` carries quantity, cost and document | | No. A new cost method value |
| Bundles and kits | Components list of presentations | Presentation entity | | A new `bundle` entity, no change to existing ones |

## B17. Verdict on the four examples and the cases the model does not handle well

### B17.1 Verdict per example

| Example | Records (B11) | Base unit and rule | Stock and cost | Barcode and price | Verdict |
|---|---|---|---|---|---|
| E1 Butter bought per kg, stored in kg, sold as 250 g | P1 1.000, P2 0.250 | kg, scale 3. P2 is a conversion, never a stock | 62.000 kg, average 5,353.846154 per kg. Cost per portion 1,338.4615 (derived). Receipt of 25 kg adds +25.000. Sale of 12 portions issues 3.000 kg. Count of 247 portions shows -0.250 kg, one portion. | P2 has an EAN-13 and a price | **Supported** |
| E2 Pack of 6 units | T1 = 1, T6 = 6 | unit, scale 0 | Pack sale issues 6 units from the one stock | T6 has its own EAN-13 and price 4,290. Pack price is 450 below 6 singles, which the model allows | **Supported** |
| E3 Box of 12 units | T12 = 12 | Same base unit and same variant as E2 | Box receipt of 4 adds 48 units. Box sale issues 12 | T12 has its own ITF-14 and price 8,200 | **Supported** |
| E4 Pack of 6 portions of 250 g | P3 = 1.500 | kg | Two packs issue 3.000 kg. Cost per pack 8,030.7692 | P3 has its own EAN-13 and price 9,990 | **Supported** |

Overall: **the model supports all four**, with one stock and one cost per variant and presentations as immutable conversions.

### B17.2 Cases it does not handle well, and what would change

| Case | Why the model is weak | What would change |
|---|---|---|
| A pack whose price is not a multiple of the unit price | Not a problem. Each presentation has its own price, so 4,290 for 6 cans at 790 each is fine. Mentioned because a model that derives pack price from unit price would fail. | Nothing |
| A kit of different products (a basket with butter, bread and jam) | A presentation belongs to one variant and converts one base unit. A kit draws from several stocks. | A future `bundle` entity with component presentations and quantities. Selling the bundle posts one movement per component. It is added without changing existing tables (B16.2). |
| A box of mixed variants (an assorted box of 12 with 4 flavours) | Same reason | Same bundle entity |
| Fractional leftovers (0.200 kg of butter cannot be sold as a 250 g portion) | The stock is correct and exact, only the portion count is "248 portions and 0.000 kg". A remainder is not a model error. Staff may sell it loose through a variable presentation. | Sell by weight with a `VARIABLE` presentation, or write the remainder off at a count. No model change |
| Weight loss when cutting a block into portions (a 10.000 kg block expected to give 40 portions gives 39 portions and 0.050 kg after a 2 percent loss) | The conversion is exact, so the model assumes no loss. The 0.200 kg loss would appear later as a count difference of 1,070.7692 in value at the average cost 5,353.846154, with no cause recorded. | A future repack or transformation document that consumes 10.000 kg and produces 39 portions plus a loss movement with a reason. The stock stays in kg. |
| Catch-weight: an item sold by count but stocked by weight (a melon of 1.8 kg on average) | A fixed presentation of 1.800 kg would drift. | Sell by weight (`VARIABLE`), or stock by count and record weight as an attribute. A per-sale actual weight is a POS and ledger feature (OQ-D4-7) |
| Different base units for two variants of one product | Forbidden by the base-unit rule | Make them two products |
| Price per kg shown on the shelf for a 250 g portion | Derived: price divided by `base_quantity`. 1,790 divided by 0.250 is 7,160 per kg. Legal display rules are country rules, UNCONFIRMED [U]. | A country profile flag for unit-price display. No new table |
| Packaging cost added to a portion (the tub and label) | Cost per presentation is derived from the base cost only | A presentation cost adder, or a repack document with materials |
| A presentation with `base_quantity` that is not exact at 6 digits (one third of a kg) | Rejected by V2 | Choose gram as the base unit |
| Lot, expiry and serial control | Not in Phase 1 | Ledger extension with a lot key |
| Two suppliers selling the same item in different pack sizes | Fine: two purchase presentations of one variant | Nothing |

Challenge to the brief: the brief asks the model to "evaluate" the three cases as if they were three risks. They are one risk, unit drift (R3), and one solution, the base-unit rule. The only real extension needed later is a transformation document (repack and cutting), not a change of the master.

---

## 18. Compliance with the acceptance criteria

### 18.1 Deliverable 4 criteria (spec section 2.4)

| # | Criterion | Where |
|---|---|---|
| D1 | Product, variant, presentation, unit of measure distinct, with a worked distinction | A2, A2.1, B11 |
| D2 | Conceptual first, logical after review, with tables, cardinalities, indexes, multi-tenant strategy and Mermaid ER | Part A (A3), Part B (B2 to B6), banner at the top |
| D3 | Butter case with data records, base unit, conversion, stock, cost, cost per presentation, receipt, issue, inventory difference | A4.4, B11.1, B17.1 |
| D4 | Box of 12 and pack of 6, one base unit, one stock and one cost, presentations are conversions | A4.1, B11.1, B17.1 |
| D5 | Multiple barcodes per presentation, all types, resolution without duplicates across and within tenants | A5, B3.6, B8 |
| D6 | Pricing (scopes, list, segment, promotions, precedence, tax mode, rounding, scales, history) and costs (last, average, preferred supplier, cost per base unit, history, update rules) | A6, A7, B3.7, B3.8, B9, B10 |
| D7 | Inventory room without tables for future modules beyond extension points | A8, B3.9, B16 |
| D8 | Variable-weight, fractional and decimal products, mandatory, optional, configurable attributes, tax from country profile | A9, A10, A11, B3.5, B3.10 |
| D9 | Chile and Mexico example records | B11.1, B11.2, B11.3, B9.3 |
| D10 | SAP B1 adapter boundary, job 002 findings, Q13 status | B15 |

### 18.2 Cross-cutting criteria (spec section 2.0)

| # | Criterion | Where or how met |
|---|---|---|
| X1 | English, under `docs/pos-platform/` | This file |
| X2 | No code, DDL or SQL. Only Mermaid fences | Section 21 scan |
| X3 | Mermaid for diagrams | A3, B6, B8.4 |
| X4 | No unmarked Chile constant in a generic model | Chile values appear only in sections labelled Chile profile (B9.2, B11.1, B11.2, B8.5 example). Section 21 check |
| X5 | Mexico and Chile tax statements sourced or UNCONFIRMED | A11, B9.3, B11.3, tags on each cell |
| X6 | Status, assumptions, open questions at the top | Header, assumptions table, A13 and section 20 |
| X7 | Options, pros, cons, cost, recommendation, what would change, "Challenge to the brief:" lines | A1, A2, A4.1, A5.1, A6.1, A7, A7.1, A10.1, A12.1 to A12.3, B3.7, B8.5, B9.1, B17 |
| X8 | Canonical terms used consistently | Glossary of `README.md` applied. No conflicting definitions (A2) |
| X9 | No single-customer sizing basis | Assumptions table (Q3), B13.3 |
| X10 | Two deployable units and the contract | Assumptions table (Q2), A1, B13, B15.5 |

## 19. Traceability: requirements of the brief to the model

Mapping of "5.1 to 5.6" is the interpretation stated in section 0, note 2.

| Brief ref | Requirement | Part A | Part B | Verified by |
|---|---|---|---|---|
| 5.0 (brief item 4) | Conceptual and logical model, entities, attributes, relations, cardinalities, constraints, indexes, multi-tenant strategy, pricing, UoM, presentations, barcodes, costs, inventory, ER diagram, example records, evaluate butter, box of 12, pack of 6 | A1 to A12 | B1 to B17 | Sections 18, 21 |
| 5.1 | Multi-tenancy A, B or C compared. RLS alone is not full isolation | A5.1 (uniqueness scope) | B2 (works under every option), B2.4 (engine), `tenant_id` in every key | The decision is ADR-001 in Deliverable 3. This document is neutral |
| 5.2 | Product master is not a classic SKU, price, stock table. Product, variant, presentation, unit of measure distinct. UoM conversions feeding stock, receipts, issues, cost, sold quantities, differences. Variable-weight, fractional, decimal. Mandatory, optional, configurable attributes. Tax info | A2, A4, A9, A10, A11, A12.1, A12.2 | B3.3 to B3.5, B3.10, B7, B10, B11.1, B17 | Section 21 arithmetic |
| 5.3 | Multiple barcodes per presentation or variant: EAN-8, EAN-13, UPC-A, UPC-E, ITF-14, GS1-128, GS1 DataBar, scale codes. Resolution without duplicates | A5, A5.1 | B3.6, B8.1 to B8.5 | Section 21 check digits |
| 5.4 | Pricing: per presentation, tenant, store, list, segment, promotions with validity. Precedence, tax inclusive or exclusive, rounding, discounts, quantity scales, history, audit. Different price per store | A6, A6.1, A11, A12.3 | B3.7, B9, B12, B14 | Section 21 arithmetic |
| 5.5 | Costs: purchase price, inventory cost, sale price. Last cost, weighted average, preferred supplier, cost per base unit, history, update rules | A7, A7.1 | B3.8, B10, B11.1 | Section 21 arithmetic |
| 5.6 | Inventory room: per store and warehouse, base storage unit, min and max, available, reserved, in transit, physical, adjustments, traceability, counts, reconciliation | A1, A8 | B3.9, B16.1 | Extension points only, nothing built |

Further requirements of the brief that touch this deliverable: offline-first and sync with versioning and tombstones (B13), security and audit of price, cost and inventory logs (B14), future modules room (B16.2), no future-roadmap features in Phase 1 (A1), SAP optional adapter and job 002 (B15), Chile only for the MVP with per-country configuration (A11, B3.1, B9.3, B11.3).

## 20. Open questions of Part B (the questions of Part A are in A13)

| Id | Question | Needed by | Default |
|---|---|---|---|
| OQ-D4-15 | Country rule for splitting a rounded tax-inclusive amount into net and tax (net rounded and tax by difference, or tax rounded and net by difference). Needs an accountant or the tax authority, UNCONFIRMED for both profiles [U] | B9.1 step 7 | Net rounded, tax by difference, per profile |
| OQ-D4-16 | Verify the GS1 rules used in B8 (check digit, GTIN-14 normalisation, UPC-E expansion, restricted prefixes, application identifier 01) against the GS1 General Specifications and add the source to `sources.md` | Before implementation | As in B8, tagged [U] |
| OQ-D4-17 | Should a customer segment outrank the store in list precedence? | B9.1 | Segment outranks store |
| OQ-D4-18 | Does the SAP adapter read the Service Layer or the existing mirror? | B15.1 | Service Layer (the mirror has no tenant column) |
| OQ-D4-19 | Which scale vendors and what extra check-digit variants must the scale pattern support | B3.6 | One check digit, as documented in vendor pages |
| OQ-D4-20 | Cooling-off days before a retired barcode can be reused | BC-4 | 180 proposed, 0 platform default |
| OQ-D4-21 | Should price overrides stack in a later phase, and with which rule | A12.3 | No stacking |
| OQ-D4-22 | Is one price list per country enough for a tenant with several countries, or one tenant default per country | B3.7 | One default per tenant and country |
| OQ-D4-23 | Which user roles may change prices, costs and barcodes (permission model of Deliverable 3) | B14 | Per functional section 10 |
| OQ-D4-24 | Retention of tombstones and of price versions on terminals, and the maximum offline period they must cover | B13.2 | 90 days illustrative |
| OQ-D4-25 | Does the platform need a shared, read-only reference of verified GTIN data | A5.1 | No |
| OQ-D4-26 | Engine choice (Q4) and its effect on active-only uniqueness and isolation | B2.4 | Decided in Deliverable 3 |
| OQ-D4-27 | Are product names needed in several languages (Q11) | OQ-D4-8 | One language |
| OQ-D4-28 | Is the 4-digit money scale enough for any target currency | B1 | Yes for the two profiles |

---

## 21. Checks run on this document

Date of the run: 2026-12-01 (UTC). The checks were run by a script outside the repository (`/tmp/d4/checks.py`, not part of the deliverable, because this job writes documents only) on the text of sections before this one, then re-run on the whole file with this section included. The script recomputes every worked example with exact decimals (half up where a rounding is stated), then asserts that the recomputed value appears literally in the document. All results below are the real output of the final run.

### 21.1 Scans

| Check | Result |
|---|---|
| Uppercase SQL keyword scan (30 keywords) over prose and tables | 0 hits |
| SQL statement phrase scan, any case | 0 hits |
| Code fences other than Mermaid | 0. All 3 fences are `mermaid` |
| Mermaid fences balanced | 3 opening, 3 closing |
| Mermaid syntax | All 3 diagrams parse with the Mermaid 10 parser (run outside the repository) |
| Search for the name of the existing customer and for the word that implies a first customer (X9) | 0 hits |
| Chile constants (the Chilean currency code, the Chilean tax name, the Chilean authorisation-file term, the Chilean taxpayer-number term, 19 percent, 0.19, 1.19) | 5 occurrences, all on Chile-labelled lines or under Chile-labelled headings, none outside |
| Source ids | 28 distinct ids cited, 0 missing from `sources.md`: S-BSA-07 S-BSA-08 S-DEF-07 S-DEF-09 S-LIG-05 S-LIG-06 S-LIG-07 S-LOY-04 S-LOY-05 S-LOY-06 S-LOY-13 S-LOY-19 S-LOY-21 S-MEX-01 S-MEX-02 S-MEX-04 S-MEX-05 S-ODO-04 S-ODO-06 S-ODO-07 S-ODO-08 S-SHO-06 S-SII-10 S-SQU-04 S-SQU-06 S-SQU-07 S-SQU-10 S-VEN-08 |

### 21.2 Check digits and normalisation

| Code | Use | Check digit valid |
|---|---|---|
| 9000000000018, 9000000000025 | Butter portion and pack (Chile example) | Yes, Yes |
| 9000000000032, 9000000000049, 19000000000039 | Tomato single, pack, box case code | Yes, Yes, Yes |
| 2000123012506, 2100123029907 | Scale weight and price labels | Yes, Yes |
| 9000000001015, 9000000001022, 9000000001039, 9000000001046, 19000000001036 | Mexico example set | Yes for all |
| 90000010, 090000000018, 0090000000018 | Normalisation examples (B8.1) | Yes for all |

UPC-A 090000000018 and EAN-13 0090000000018 both normalise to 00090000000018. UPC-E 123450 expands to 012000003455 (check digit valid). The ITF-14 codes equal indicator 1, the first 12 digits of the single-unit code, and a recomputed check digit.

### 21.3 Arithmetic recomputed

| Example | Recomputed result | In the document |
|---|---|---|
| Butter opening value, 40.000 kg at 5,200 | 208,000.0000 | Yes |
| Butter receipt, (208,000 plus 25 times 5,600) over 65 kg | Exact 5,353.846153846..., stored 5,353.846154, value 348,000.0000 | Yes |
| Cost per 250 g portion, 5,353.846154 times 0.250 | 1,338.46153850, shown 1,338.4615. Last cost per portion 1,400.0000 | Yes |
| Sale of 12 portions | 3.000 kg issued, cost of goods sold 16,061.5385, on hand 62.000 kg, 248 portions and remainder 0 | Yes |
| Count of 247 portions (61.750 kg) | Difference -0.250 kg, exactly -1 portion, value 1,338.4615 | Yes |
| Pack of 6 portions | 1.500 kg, cost 8,030.7692, two packs issue 3.000 kg, 6 times 1,790 minus 9,990 is 750 | Yes |
| Cutting loss, 10.000 kg with 2 percent loss | 9.800 kg gives 39 portions and 0.050 kg left, loss 0.200 kg valued 1,070.7692 | Yes |
| Tomato receipt, 4 boxes at 7,200 | 600 per unit, 48 units, numerator 86,800, average 586.486486 (exact 586.486486486...) | Yes |
| Tomato costs | Pack 3,518.9189, box 7,037.8378, 12 times 586.486486 is 7,037.837832, residual to exact 0.000006 | Yes |
| Tomato sale of pack, box, single | 19 units issued, 129 on hand, cost of goods sold 11,143.2432 | Yes |
| Pack and box prices | Pack saving 450, per can 715.0000. Box saving 1,280, per can 683.3333 | Yes |
| Box bought at 7,000 for 12 units | 583.333333 per unit, 12 times that is 6,999.999996, residual 0.000004 | Yes |
| Price case 1 | 1,890 times 0.90 is 1,701 | Yes |
| Price case 2 (Chile profile example) | 1,590 times 0.90 is 1,431. Times 6 is 8,586. Net 8,586 over 1.19 is 7,215.126, rounded 7,215. Tax 1,371 | Yes |
| Price case 5 | 3 times 1,690 is 5,070 | Yes |
| Rounding point | 1,745 times 0.90 is 1,570.50. Line of 6 is 9,423 rounded at the line. Unit rounded first (1,571) times 6 is 9,426. Difference 3 | Yes |
| Weight label | 1,250 g is 1.250 kg. Times 5,990 is 7,487.50, rounded 7,488 | Yes |
| Price label | 2,990 over 5,990 is 0.499165, rounded 0.499 kg. 0.499 times 5,990 is 2,989.01, rounded 2,989. Difference 1 | Yes |
| Price per kg of a 250 g portion | 1,790 over 0.250 is 7,160 | Yes |
| Mexico price case | 42.90 times 0.90 is 38.61. Times 6 is 231.66. Net over 1.16 is 199.7069, rounded 199.71. Tax 31.95. Pack 239.00 is 18.40 below six singles | Yes |
| Mexico butter cost | (3,920 plus 2,625) over 65 is 100.692307..., stored 100.692308. Per 250 g 25.1731 | Yes |
| Mexico tomato cost | 138.00 over 12 is 11.50. Average 11.162162 | Yes |
| Illustrative size | 75,000 presentations, 150,000 barcodes, 292,500 price entries, 567,500 rows, 85 MB at 150 bytes per row | Yes |
| Label rule V3 | 250 g times 1 equals 0.250 kg times 1000 | Yes |

Result of the final run: all assertions passed, 0 failures.

### 21.4 What was not checked

- The GS1 rules (check digit, normalisation, restricted prefixes, UPC-E expansion) were computed with the rule as recalled and are UNCONFIRMED against the GS1 specification (OQ-D4-16). The check proves internal consistency of the examples, not conformity to the standard.
- The Chile rate, currency digits, rounding and the Mexico rounding, minor digits and inclusive display are UNCONFIRMED (section A11).
- No live SAP data and no live database was read. The only repository fact re-checked in this run is that the SAP mirror barcode table has no tenant column (section B15.1).
- The multi-tenancy ADR, the technical stack and `02-technical-architecture.md` were not read or edited. This document only states that it works under either isolation option.
- The interpretation of "four examples" and of "sections 5.1 to 5.6 of the brief" (section 0) needs the reviewer's confirmation.

### 21.4 Change log

| Date | Change |
|---|---|
| 2026-12-01 | First issue (job 003). |
| 2026-12-09 | B3.8 aligned with the built cost tables (job 027, E0): `corrects_event_id`, `tenant_cost_setting` and its guard, `retired_at` with the preferred-link rules, the tenant-removal exception to append-only. CR-7 and CR-11 updated. No rule changed. |
