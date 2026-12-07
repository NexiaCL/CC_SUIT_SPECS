# Research Group A: Bsale, Defontana, Toteat, Loyverse (+ additional candidates)

Job: 003-pos-platform-discovery, Phase 0 research input (Group A). Written for the Phase 0 synthesis (`00-market-analysis.md`, `sources.md`).
Analysis date and access date for every source: 2026-12-01 (UTC, from `date -u +%F`).
Language: English. Spanish SII/SAT terms are glossed on first use: boleta (retail receipt), factura (VAT invoice), nota de crédito (credit note), DTE (documento tributario electrónico, electronic tax document), CAF (código de autorización de folios, folio-range authorization file issued by SII), folio (document number), SII (Chilean tax authority), SAT (Mexican tax authority), CFDI (comprobante fiscal digital por Internet, Mexican e-invoice), timbrado (CFDI stamping by a PAC), PAC (certified stamping provider), UF (Chilean inflation-indexed unit), IVA (VAT).

## 0. Evidence rules used

| Tag | Meaning in this file |
|---|---|
| VERIFIED | Official technical source (help center, API docs, pricing page, regulator page) opened successfully on 2026-12-01. |
| CLAIMED | Vendor marketing, landing page, community forum, or third-party statement only. |
| UNCONFIRMED | Not found, unreachable, contradictory, or an analyst inference. Default. |

Conventions:
- Source ids are in the "Sources" section (S-BSA, S-DEF, S-TOT, S-LOY, S-ADD, plus S-SII-19 for the regulator page used across competitors).
- A statement marked "analyst inference" is tagged UNCONFIRMED even when it is derived from a VERIFIED source, because the vendor did not state it.
- Prices are quoted exactly as shown, with currency, billing period, plan, source and the access date 2026-12-01. No conversions were made (UF, CLP, MXN and USD are not converted).
- The counts in section 8 count tag assignments in the tag column of the tables in sections 1 to 4. A row with two tags (for example "VERIFIED (app); UNCONFIRMED (web POS)") counts once for each tag. Section 5 (additional candidates) is counted by inline tags.

## 0.1 Headline findings for the synthesizer

| # | Finding | Tag | Source ids |
|---|---|---|---|
| H1 | Only Defontana documents an offline mode that explicitly keeps selling and defers sending the fiscal document to SII until sync (sales are stored locally "suspended", then sent). The docs do not say whether folios are assigned or documents signed on the terminal while offline. | VERIFIED (deferral). UNCONFIRMED (folio/CAF handling offline) | S-DEF-03, S-DEF-04 |
| H2 | Loyverse offline selling is documented in detail but it has no native Chile or Mexico fiscal documents. Its only Mexico fiscal path found is a third-party "autofacturador" app (customer self-invoicing) fed by a webhook. | VERIFIED (offline); CLAIMED (app) | S-LOY-01, S-LOY-16 |
| H3 | Bsale documents offline only for the mobile app, and only price/stock lookup. Offline sales on the web POS are not documented in the sources opened. | VERIFIED (app); UNCONFIRMED (web POS) | S-BSA-04, S-BSA-11 |
| H4 | Toteat lists "Modo offline" on every plan but publishes no detail. It is a restaurant product. Evidence for supermarket checkout (scale barcodes, retail units, multiple barcodes) was not found. | VERIFIED (listed); UNCONFIRMED (detail and retail fit) | S-TOT-01, S-TOT-02 |
| H5 | Weighted scale barcodes are documented for Bsale, Defontana and Loyverse. Formats differ: Bsale needs a 7-digit product barcode matched with the scale; Loyverse supports EAN-13 prefix 20/02 and UPC-A prefix 2 with a 5-digit SKU and weight in grams. | VERIFIED | S-BSA-07, S-DEF-07, S-LOY-04 |
| H6 | Loyverse models "box purchased, piece sold" and fractional sale (liquid by liter, composite item of a base item) with documented features. This is the closest documented analogue to the butter 250 g case among the four. | VERIFIED | S-LOY-19, S-LOY-20, S-LOY-21 |
| H7 | Bsale and Defontana charge per SKU/DTE/user caps or tiers that matter at supermarket volume (Bsale Estándar: 1,000 DTE and 5,000 SKU included per month/plan; Defontana Digital: 3 users, 2,000 DTE). Whether boletas count against Bsale's DTE cap is not stated. | VERIFIED (caps); UNCONFIRMED (boleta counting) | S-BSA-02, S-DEF-01 |
| H8 | Bsale (as "Bsale Chile", legal entity IMAGINEX) and Toteat appear on SII's page of authorized boleta-issuing providers. Defontana and Loyverse do not appear on that page. | VERIFIED (presence). UNCONFIRMED (what absence means) | S-SII-19 |

## 1. Bsale (Chile; also Mexico and Peru)

### 1.1 Profile (16 matrix fields)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Name | Bsale. Sold by Bsale entities per country; the SII lists the Chilean software as "Bsale Chile" under provider IMAGINEX. | VERIFIED | S-SII-19 |
| Target market | Small and medium businesses and entrepreneurs in Chile, Mexico and Peru. | CLAIMED | S-BSA-01 |
| Target market (app availability) | The mobile app is available in Chile, Peru and Mexico. | VERIFIED | S-BSA-04 |
| Commercial model | SaaS, fixed monthly fee in UF plus IVA in Chile, 0% commission per sale, unlimited users in every plan. | VERIFIED | S-BSA-02 |
| Commercial model: Chile plans | Digital 1.3 UF + IVA per month (2,000 SKU, 500 DTE per month, no POS). Estándar 1.9 UF + IVA per month (5,000 SKU, 1,000 DTE per month, POS, cash close, unlimited cash registers). Full 2.9 UF + IVA per month (5,000 SKU, 2,000 DTE per month, adds online store). Básico 1.5 UF + IVA per month (services, no inventory, no POS). Accessed 2026-12-01. | VERIFIED | S-BSA-02 |
| Commercial model: add-ons | 1,000 extra DTE at 0.3 UF + IVA per month, 5,000 extra SKU at 0.5 UF + IVA per month, one extra branch at 1 UF + IVA per month, one extra warehouse at 0.5 UF + IVA per month. Prices exclude IVA. 30-day free trial. | VERIFIED | S-BSA-02 |
| Commercial model: branch activation | New customers pay 1 UF + IVA to activate a branch, then 1 UF + IVA per month. Existing customers can activate a branch themselves with no activation cost. | VERIFIED | S-BSA-03 |
| Commercial model: older FAQ | The vendor FAQ lists three plans (1.5, 1.9, 2.9 UF + IVA) and does not list the Digital plan. The pricing page is the newer source. | VERIFIED | S-BSA-01, S-BSA-02 |
| Commercial model: Mexico | Mexico plans are monthly with IVA included: Básico 860 MXN, Estándar 1,060 MXN, Full 1,660 MXN per month. | VERIFIED | S-BSA-10 |
| Offline capability | Mobile app: only the price finder works offline, using data from the last sync. Other app features need a connection. Web POS offline sales are not documented in the sources opened. | VERIFIED (app); UNCONFIRMED (web POS) | S-BSA-04 |
| Offline capability (vendor statement) | The vendor says Bsale is 100% online and needs no installation. | CLAIMED | S-BSA-11 |
| Inventory | Real-time inventory, stock taking, stock alerts, series/lot/expiry control, replenishment report and stock card are listed per plan (Estándar and Full; Digital also lists them). | VERIFIED | S-BSA-02 |
| Products | Product with one or more variants. Product flags: allowDecimal (for weighable items), stockControl, classification (0 product, 1 service, 3 pack). Packs can be "closed" (fixed variants and quantities) or "open" (variant chosen at sale). Taxes attach to the product. Documented on the Mexico API variant page. | VERIFIED | S-BSA-05 |
| Prices | Multiple price lists are included in all plans. A default price list can be assigned to each branch and is then used automatically on sale. | VERIFIED | S-BSA-02, S-BSA-08 |
| Branches | One branch included, more are paid. Warehouses are optional extras. Branches separate sales information by location. | VERIFIED | S-BSA-02, S-BSA-03 |
| Terminals | Unlimited cash registers inside a POS on Estándar and Full, no extra cost. | VERIFIED | S-BSA-02 |
| Tax documents | Chile: boleta, guía (dispatch note), nota de débito, nota de crédito, factura (all electronic), cotización. Software authorized by SII. | VERIFIED | S-BSA-14, S-SII-19 |
| Tax documents (Mexico) | Mexico plans include CFDI quotas (1,000 or 2,000 per month), self-invoicing (customers generate their CFDI from the ticket) and "complemento de pago". Stamping/PAC detail not found. | VERIFIED (plan items); UNCONFIRMED (PAC detail) | S-BSA-10 |
| Integrations | API connection included in all plans. Webhooks for documents, products, variants, prices, stock changes and paid documents (activation requested by email). OAuth 2.0 service exists. Optional integrations: Mercado Libre, Shopify (listed "coming soon"), marketplaces, other e-commerce. | VERIFIED | S-BSA-02, S-BSA-12, S-BSA-13 |
| Integrations (accounting) | Accounting integrations named by the vendor: Manager+, Clay, Chipax, SAP. | CLAIMED | S-BSA-01 |
| Hardware | Software only, no equipment sold. Mobile app prints to any Bluetooth printer and to silent-print Sunmi V2 Pro, T2 mini and V2S. Label creation is included in plans. | VERIFIED (app printers, label feature); CLAIMED (no equipment) | S-BSA-04, S-BSA-02, S-BSA-01 |
| Apps | Mobile app (iOS and Android): POS with printing, price/stock lookup with barcode reader, sales and margin reports, inventory, web orders, cash open/close and cash movements, customers, stock consumption and receipts. Spanish only. | VERIFIED | S-BSA-04 |
| Reports | Sales, payments, documents, dynamic sales, stock, replenishment, stock card, multi-brand partners. | VERIFIED | S-BSA-02 |
| Differentiators | Unlimited users with role permissions, no per-sale commission, UF fixed price, open API and webhooks. | VERIFIED | S-BSA-02, S-BSA-12 |
| Limitations | SKU cap (5,000 included) and monthly DTE caps per plan. The pricing page does not say whether boletas count towards the DTE cap (analyst inference: likely, to be confirmed). | VERIFIED (caps); UNCONFIRMED (boleta counting) | S-BSA-02 |
| Limitations | Web POS offline sales and offline fiscal issuance are not documented. | UNCONFIRMED | S-BSA-04, S-BSA-11 |

### 1.2 Offline detail (sales vs fiscal issuance, sync)

| Aspect | Statement | Tag | Source ids |
|---|---|---|---|
| Offline sales (app) | Not available. Only the price finder works offline, showing last-synced data that may be out of date. | VERIFIED | S-BSA-04 |
| Offline sales (web POS) | No documentation found in the pages opened. | UNCONFIRMED | S-BSA-04, S-BSA-11 |
| Offline fiscal issuance | No documentation found. The API document model carries SII fields (`informedSii`, `rcofDate`, `urlTimbre`, `ted`), which suggests issuance and SII reporting happen server-side (analyst inference). | UNCONFIRMED | S-BSA-06 |
| Sync behaviour | Not documented (no offline queue described). | UNCONFIRMED | S-BSA-04 |
| Contingency (Peru) | A Peru help article on "contingency receipts" exists (paper documents used when e-issuance is impossible). It was found only as a search result and not opened, so it is not used. | UNCONFIRMED | none |

### 1.3 Supermarket checkout fit

| Item | Statement | Tag | Source ids |
|---|---|---|---|
| Scan workflow | The mobile app has barcode-reader lookup of price and stock. The web POS scan-to-add flow is not documented in the pages opened. | VERIFIED (app lookup); UNCONFIRMED (POS scan-to-add) | S-BSA-04 |
| Weighted / variable-weight items | Supported with scale composite barcodes: enable "composite barcodes" in general settings, set decimals (quantity decimals and scale decimals must match), enable "allow sale with decimals" per product, and the product barcode in Bsale must be 7 digits and equal to the scale barcode. | VERIFIED | S-BSA-07 |
| Weighted: price-embedded barcodes | Not described (the doc covers weight only). | UNCONFIRMED | S-BSA-07 |
| Multiple barcodes per item | The variant carries a single `barCode` and a `code` (SKU) in the API model. Multiple barcodes per variant not seen. | UNCONFIRMED | S-BSA-05 |
| Units / presentations / packs / fractional | Packs (closed and open) and decimal quantities (`allowDecimal`) exist. No unit-of-measure or conversion model (box to unit, kg to 250 g) found. | VERIFIED (packs, decimals); UNCONFIRMED (conversion) | S-BSA-05 |
| Keyboard-first operation | Not documented. | UNCONFIRMED | none |
| Suspend / recall sale | Not found in the pages opened. | UNCONFIRMED | none |
| Till open / close / reconciliation | Cash close is a plan feature. Default is one close per shift/user; can be configured per branch, several per day, or spanning more than one day. App supports open/close and cash movements. | VERIFIED | S-BSA-02, S-BSA-09, S-BSA-04 |
| Blind close (cashier does not see expected total) | Not found. | UNCONFIRMED | none |

### 1.4 Product master and pricing model

| Aspect | Statement | Tag | Source ids |
|---|---|---|---|
| Product / variant | Two levels: product, then variants (size/colour style). Each variant has description, `barCode`, `code`, costs, stock flags (`unlimitedStock`, `allowNegativeStock`). | VERIFIED | S-BSA-05 |
| Presentation | No separate presentation entity found. Packs combine variants with quantities. | VERIFIED (packs); UNCONFIRMED (presentation entity) | S-BSA-05 |
| Unit of measure | No unit-of-measure entity seen in the product API page. `allowDecimal` marks weighable products. | UNCONFIRMED | S-BSA-05 |
| Per-store pricing | Price lists exist and a default list can be assigned per branch. Per-item per-store override not documented. | VERIFIED (list per branch); UNCONFIRMED (item override) | S-BSA-02, S-BSA-08 |
| Fractional conversion (butter 250 g) | Not documented. Decimal sale of a base product is supported through `allowDecimal` and scale barcodes. | UNCONFIRMED | S-BSA-05, S-BSA-07 |
| Cost | Costs resource per variant exists in the API. | VERIFIED | S-BSA-05 |

### 1.5 Multi-tenant / multi-store / multi-terminal

| Level | Statement | Tag | Source ids |
|---|---|---|---|
| Account | Company instance (`cpnId`) identifies the tenant in webhooks. | VERIFIED | S-BSA-12 |
| Store | Branch ("sucursal", API `office`) and optional warehouses. Price list default per branch. Documents belong to a branch. | VERIFIED | S-BSA-06, S-BSA-08 |
| Terminal | Cash registers ("cajas") inside a POS, unlimited in Estándar and Full. | VERIFIED | S-BSA-01, S-BSA-02 |
| Users and roles | Unlimited users with permission profiles. | VERIFIED | S-BSA-02 |
| Per-level configuration | Cash-close mode is set in general configuration (per issuer or per branch). Other per-level configuration not documented. | VERIFIED | S-BSA-09 |

### 1.6 Fiscal support (Chile SII, Mexico CFDI)

| Aspect | Statement | Tag | Source ids |
|---|---|---|---|
| Chile: authorization | "Bsale Chile" (provider IMAGINEX) is on SII's list of providers authorized for boleta issuance. | VERIFIED | S-SII-19 |
| Chile: documents | Boleta, factura, nota de crédito, nota de débito, guía electrónicas. Certificate included in plan (digital certificate valid for two years per FAQ). | VERIFIED (plan page); CLAIMED (two-year validity) | S-BSA-14, S-BSA-02, S-BSA-01 |
| Chile: CAF/folio handling | Not documented in the pages opened. | UNCONFIRMED | none |
| Chile: credit note | The API documents page states that credit notes and dispatches are created through their own separate API documentation. That separate page was not opened. | VERIFIED (statement on docs page); UNCONFIRMED (credit-note flow) | S-BSA-06 |
| Mexico: CFDI | CFDI quotas and self-invoicing are plan items on the Mexico pricing page. PAC and stamping model not documented. | VERIFIED (plan items); UNCONFIRMED (stamping model) | S-BSA-10 |

## 2. Defontana (Chile; Tivendo POS)

Note: the POS product is named "Tivendo" or "Tvendo" in different pages. Both refer to the Defontana POS.

### 2.1 Profile (16 matrix fields)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Name | Defontana POS (Tivendo), sold with the Defontana ERP suite. | CLAIMED | S-DEF-01 |
| Target market | Any business with in-person sales: retail, clothing, hardware, minimarkets, restaurants, cafes. Aimed at SMEs. | CLAIMED | S-DEF-06 |
| Commercial model | SaaS monthly in UF + IVA. POS plans: Digital 2 UF, Pro 2.5 UF, Avanzado 3.5 UF, Full 5.5 UF, all "+ IVA / monthly". Accessed 2026-12-01. | VERIFIED | S-DEF-01 |
| Commercial model: Digital plan contents | POS, 3 users, 2,000 DTE, 20,000+ SKUs, unlimited locales and warehouses, guía de despacho, quotations, sales/movement reports, iOS/Android app, "SOS", barcode generator, "+1 POS integrated", access to Defontana Academy. | VERIFIED | S-DEF-01 |
| Commercial model: higher plans | Pro adds label generator, collections, credit, +1 UF extra ERP connection. Avanzado adds price increase, critical stock, +1 e-commerce. Full adds sales BI, exchange ticket, points accumulation, gift card, +1 marketplace. | VERIFIED | S-DEF-01 |
| Commercial model: ERP link | The page says the POS connects to the ERP for 1 UF; higher plans list "+1 UF additional ERP connection". The meaning of each "+1 POS integrated" line is not explained. | UNCONFIRMED | S-DEF-01 |
| Offline capability | "Tivendo S.O.S." lets a cash register download the data needed to issue sale documents and keep invoicing without internet. Offline details in section 2.2. | VERIFIED | S-DEF-02, S-DEF-03, S-DEF-04 |
| Offline capability: plan contradiction | The Digital plan lists "SOS" as included. The offline help article says the function is "additional to the initial plan". These conflict. | UNCONFIRMED | S-DEF-01, S-DEF-03 |
| Inventory | Stock decreases per sale in real time. Boleta can be issued with or without stock decrease. Negative stock can be enabled. Stock movements via document types (opening, purchase receipt). Several warehouses per local. | VERIFIED | S-DEF-09, S-DEF-16 |
| Inventory (vendor statement) | Each transaction decrements stock in real time. | CLAIMED | S-DEF-06 |
| Products | Article with code, name, unit, price, optional barcode, taxes, classification. Internal barcode field for articles without an external barcode. Bulk import via Excel. | VERIFIED | S-DEF-08, S-DEF-09, S-DEF-16 |
| Prices | Single sale price per article edited in the article list. Price lists are advertised for wholesale and preferential prices. Price list mechanics not documented in pages opened. | VERIFIED (single price); CLAIMED (price lists) | S-DEF-16, S-DEF-01 |
| Branches | Locales and warehouses. Digital plan lists unlimited locales and warehouses. A local is assigned a warehouse. Roles are granted per local. | VERIFIED | S-DEF-01, S-DEF-09, S-DEF-16 |
| Terminals | Cash registers created per local with type Sale, Pre-sale or Mixed. The device is configured as a "caja" before offline use. | VERIFIED | S-DEF-09, S-DEF-03 |
| Tax documents | Boleta electrónica (with or without stock decrease), factura electrónica, nota de crédito (increases stock), guía de despacho, cotización. Folios loaded as CAF files. | VERIFIED | S-DEF-09, S-DEF-15, S-DEF-01 |
| Integrations | E-commerce connectors listed in a help guide: Shopify, Falabella, PrestaShop, Ripley and others. ERP connection. APIs advertised. | VERIFIED (connectors); CLAIMED (APIs) | S-DEF-16, S-DEF-17 |
| Integrations: API reference | Defontana's developer API wiki page ("SID") returned no readable content. | UNCONFIRMED | none |
| Hardware | Works from a computer, tablet or browser device. Supports ticket printers, barcode readers and cash drawers. | CLAIMED | S-DEF-06 |
| Apps | Mobile app (iOS and Android) listed as a plan item. | VERIFIED (plan item) | S-DEF-01 |
| Reports | Sales and movement reports (Digital). Sales BI in Full. End-of-shift summary by payment method and cash movements. | VERIFIED | S-DEF-01, S-DEF-09 |
| Differentiators | Native ERP integration (sales, inventory, accounting, invoicing), preload "S.O.S." offline, unit-of-measure equivalences, pre-sale vouchers. | CLAIMED | S-DEF-06, S-DEF-01 |
| Limitations | Digital plan limited to 3 users. SOS is described as an add-on in the help article. Offline CAF handling not documented. | VERIFIED (3 users, SOS add-on wording); UNCONFIRMED (CAF offline) | S-DEF-01, S-DEF-03 |

### 2.2 Offline detail (sales vs fiscal issuance, sync)

| Aspect | Statement | Tag | Source ids |
|---|---|---|---|
| Preparation | Must download all "S.O.S." data options beforehand (Settings, Tivendo S.O.S., "Download data") and have the cash register device configured. Data must be kept updated to invoice offline. | VERIFIED | S-DEF-02, S-DEF-03 |
| Offline sales | The system shows that S.O.S. is active and lets the cash register continue invoicing without internet. | VERIFIED | S-DEF-03 |
| Storage and state | Offline sales are stored locally on the device where they were made and remain "suspended" until synced. | VERIFIED | S-DEF-04 |
| Offline fiscal issuance | Documents are sent to the server after reconnect (automatically, or manually with "send to server" per document or "send all"), and the server forwards them for SII reception. Documents are "issued correctly" only after sync. The offline fiscal issuance is therefore deferred, not completed at the counter. | VERIFIED | S-DEF-03, S-DEF-04 |
| Folio / CAF while offline | Whether a folio is assigned or the document signed on the terminal while offline is not documented. | UNCONFIRMED | S-DEF-03, S-DEF-04 |
| What the customer receives offline | Not documented (provisional ticket vs boleta). | UNCONFIRMED | none |
| Shift close | Closing the shift fails while offline sales are unsynced. All sales must be emitted and synced first. | VERIFIED | S-DEF-04 |
| Conflict and duplicates | No description of duplicate prevention or conflict resolution. | UNCONFIRMED | S-DEF-04 |
| CAF administration | CAF files are requested from the SII portal and loaded in an "Importador CAF". Folios can also be requested from inside the POS (Reports, Sales, Request folios, or Settings, CAF importer), requiring a user permission. | VERIFIED | S-DEF-15, S-DEF-12 |

### 2.3 Supermarket checkout fit

| Item | Statement | Tag | Source ids |
|---|---|---|---|
| Scan workflow | Products are found by initials, code or barcode scan; then customer and document type; then payment (multiple payment methods, change calculation). | VERIFIED | S-DEF-10, S-DEF-16 |
| Weighted / variable-weight items | A scale-label reader exists with three label formats: product by weight, product by unit, and a "complementary code" (voucher number and total price). | VERIFIED | S-DEF-07 |
| Weighted: prefix and field layout | The fixed prefixes "25" and "27" appear in a search-result excerpt of that page only, not in the text returned when the page was opened (images and format text were stripped). | UNCONFIRMED | S-DEF-07 |
| Multiple barcodes per item | Only an "internal barcode" field is documented. Multiple barcodes not documented. | UNCONFIRMED | S-DEF-16 |
| Units / presentations / packs / fractional | Units of measure can be created with equivalences (example: one box equals 12 eggs) so the system converts quantities. Packs group articles into one sale unit with fixed quantities and a price. How stock and cost are held after conversion is not described. | VERIFIED (equivalences, packs); UNCONFIRMED (stock/cost handling) | S-DEF-11, S-DEF-14 |
| Keyboard-first operation | Not documented. | UNCONFIRMED | none |
| Suspend / recall sale | Suspend a sale (articles, customer, document type) without issuing a document, and recall it later. Pre-sales can be created and recalled, including by scanning the pre-sale voucher barcode. | VERIFIED | S-DEF-13, S-DEF-16 |
| Till open / close / reconciliation | Open shift with initial cash. Cash in/out movements. Close shift and close cash register, with sales history by payment method. Optional "blind close" hides amounts from the cashier. Only one payment method should be Cash for correct breakdown. | VERIFIED | S-DEF-09, S-DEF-16 |
| Credit note at POS | Credit note for return with reason and original folio, with cash or administrative return type. | VERIFIED | S-DEF-09 |

### 2.4 Product master and pricing model

| Aspect | Statement | Tag | Source ids |
|---|---|---|---|
| Product / variant | Single "article" entity. No variant dimension found in the pages opened. | UNCONFIRMED | S-DEF-08 |
| Presentation / UoM | "Unit of measure" master, shared with the ERP, with optional equivalences between units (box to eggs). Article is created with a UoM. | VERIFIED | S-DEF-11, S-DEF-08 |
| Pack | Pack entity with member articles and quantities, a price and an internal code. | VERIFIED | S-DEF-14 |
| Per-store pricing | Price lists are advertised. Per-store price and per-local price lists not documented. | CLAIMED (lists); UNCONFIRMED (per-store) | S-DEF-01 |
| Fractional conversion (butter 250 g) | Conversion by UoM equivalence is supported in principle. Behaviour for cost and stock not documented. | UNCONFIRMED | S-DEF-11 |
| Document pricing | "Factura en bruto" option so boletas and facturas use the same VAT-inclusive price. | VERIFIED | S-DEF-09, S-DEF-16 |

### 2.5 Multi-tenant / multi-store / multi-terminal

| Level | Statement | Tag | Source ids |
|---|---|---|---|
| Account | Company account (ERP tenant). Users are tied to RUT, with sellers and roles. | VERIFIED | S-DEF-09 |
| Store | Local with an assigned warehouse. Roles are granted per local. | VERIFIED | S-DEF-09, S-DEF-16 |
| Terminal | Cash register ("caja") per local (Sale, Pre-sale, Mixed). A device is configured as a "caja". | VERIFIED | S-DEF-09, S-DEF-03 |
| Per-level configuration | Documents and payment methods configured at account level. Roles per local. | VERIFIED | S-DEF-09 |

### 2.6 Fiscal support (Chile SII, Mexico CFDI)

| Aspect | Statement | Tag | Source ids |
|---|---|---|---|
| Chile: authorization | Defontana was not found on SII's page of authorized boleta providers. The page's scope and completeness are not confirmed. | UNCONFIRMED | S-SII-19 |
| Chile: documents | Boleta, factura, nota de crédito and guía de despacho are configurable. Digital certificate loaded in settings (boletas enabled immediately, facturas in 4 to 5 business days, per the help guide). | VERIFIED | S-DEF-09 |
| Chile: SII connection | The vendor says documents are generated and stamped when the sale is closed and connected to SII. | CLAIMED | S-DEF-06, S-DEF-01 |
| Chile: CAF | CAF import and automatic folio request exist (see 2.2). | VERIFIED | S-DEF-15, S-DEF-12 |
| Mexico: CFDI | A Mexico POS page says branches are connected in real time to SAT and offers "Venta SOS". No CFDI, PAC or timbrado detail found. | CLAIMED | S-DEF-05 |

## 3. Toteat (Chile, also Mexico and other Latin American markets; restaurants)

Honest fit assessment for supermarkets: low and unproven. Every public page found describes a restaurant, bar and café product (tables, comandas, kitchen display, recipes, delivery apps). No supermarket or retail page was found, and no scale barcode, retail barcode or retail unit-of-measure evidence was found. The fiscal and offline features exist, but their retail applicability is unknown.

### 3.1 Profile (16 matrix fields)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Name | Toteat. SII lists "TOTEAT S.A." as provider of software "Toteat". | VERIFIED | S-SII-19 |
| Target market | Restaurants, bars and chains. Pricing page title: "Plans and prices for Restaurants, Bars and Chains". | VERIFIED | S-TOT-01 |
| Target market (supermarket fit) | No retail or supermarket page found. Product pages describe tables, comandas, KDS, kiosk, QR menu, delivery. | UNCONFIRMED | S-TOT-05, S-TOT-08 |
| Commercial model (Chile) | Three plans in Chilean pesos: Básico from $39,900/month plus 0.7% of monthly net sales + IVA; Avanzado from $69,900/month plus 0.5% of monthly net sales + IVA; Corporativo from $179,900/month plus 0.35% of monthly net sales + IVA. Accessed 2026-12-01. | VERIFIED | S-TOT-01 |
| Commercial model (reading of the percentage) | The page shows the fixed amount and the percentage together. Whether the percentage is charged on top of the fixed amount or is an alternative is not stated. A vendor comparison page says the price is a monthly subscription. | UNCONFIRMED | S-TOT-01, S-TOT-04 |
| Commercial model (currency) | The pricing page shows "$" only. The vendor comparison page says prices are published in Chilean pesos before IVA. | CLAIMED | S-TOT-04 |
| Commercial model (Mexico) | Mexico plans: Básico from $980/month + IVA, Avanzado from $1,680/month + IVA, Corporativo from $2,880/month + IVA. Currency not stated on the page ("$" only). Add-ons: kiosk $850/month per kiosk, electronic invoicing $250/month per branch, CEDIS environment $1,000/month per branch. | VERIFIED (amounts); UNCONFIRMED (currency) | S-TOT-02 |
| Offline capability | "Modo offline" is listed in every plan, Chile and Mexico. No further technical detail on the pricing pages. | VERIFIED (listed); UNCONFIRMED (detail) | S-TOT-01, S-TOT-02 |
| Offline capability (marketing) | A marketing page says the system keeps selling and invoicing offline, saves everything and updates when the connection returns. | CLAIMED | S-TOT-03 |
| Inventory | Chile: stock control from Avanzado, ingredients and recipe costing, transfers between branches and multi-location inventory reports in Corporativo. Mexico: basic inventory control in all plans, advanced inventory from Avanzado. | VERIFIED | S-TOT-01, S-TOT-02 |
| Products | Menu and recipe centered ("ingredients and recipe cost"). Retail product model not documented. | VERIFIED (recipes); UNCONFIRMED (retail model) | S-TOT-01 |
| Prices | Per-store pricing not documented. Mexico plans list "multi-branch menu management" from Avanzado. | VERIFIED (menu mgmt, MX); UNCONFIRMED (price rules) | S-TOT-02 |
| Branches | Corporativo: multi-location operations, branch transfers, multi-location inventory reporting, API for inventory, purchases and sales, named key account manager. | VERIFIED | S-TOT-01 |
| Terminals | Unlimited tables and devices ("mesas y equipos") in all plans. Unlimited users. | VERIFIED | S-TOT-01 |
| Tax documents (Chile) | Boleta and factura electrónica (unlimited) in all plans. Credit notes are issued through a separate portal called DTEadmin ("Toteat DTE"). | VERIFIED | S-TOT-01, S-TOT-07 |
| Tax documents (Mexico) | "Factura electrónica ilimitada" is an extra cost on Básico and Avanzado, included in Corporativo. CFDI and PAC are not named. | VERIFIED (item); UNCONFIRMED (CFDI mapping) | S-TOT-02 |
| Integrations | Delivery apps (3, 8 or unlimited by plan), digital payment methods, payment terminals, APIs for inventory, purchases and sales (Corporativo only). Mexico integrations page lists Rappi, Picker express, Odoo, Kushki, Mercado Pago Checkout, Detecno, Cluvi, Justo, Uber Eats. | VERIFIED (plan items); CLAIMED (partner descriptions) | S-TOT-01, S-TOT-02, S-TOT-09 |
| Hardware | Comanda printers, printer reinstallation service, NFC waiter card reader, self-service kiosk. No scale, barcode scanner or cash drawer information found. | VERIFIED (listed items); UNCONFIRMED (retail peripherals) | S-TOT-01, S-TOT-02 |
| Apps | Cloud POS used from tablet, phone, computer or POS terminal. "Toteat Go" mobile POS is advertised. | CLAIMED | S-TOT-05 |
| Reports | "Strategic reports" in all plans. Real-time sales, margins, consumption per store, shift or dish are advertised. | VERIFIED (plan item); CLAIMED (detail) | S-TOT-01, S-TOT-05 |
| Differentiators | Restaurant operations features and many delivery integrations. | CLAIMED | S-TOT-05, S-TOT-09 |
| Limitations | No retail evidence. Percentage-of-sales pricing element (reading unclear). API only in Corporativo. | VERIFIED (API tier, pricing element); UNCONFIRMED (retail) | S-TOT-01, S-TOT-06 |

### 3.2 Offline detail (sales vs fiscal issuance, sync)

| Aspect | Statement | Tag | Source ids |
|---|---|---|---|
| Offline sales | "Modo offline" listed in all plans. Behaviour, scope and limits not documented in the pages opened. | VERIFIED (listed); UNCONFIRMED (detail) | S-TOT-01 |
| Offline fiscal issuance | Marketing says the system keeps invoicing and updates on reconnect. It does not say whether the document is signed offline or deferred. | CLAIMED | S-TOT-03 |
| Sync behaviour | Not documented. | UNCONFIRMED | none |
| Folio/CAF handling | Not documented. | UNCONFIRMED | none |
| Marketing page scope | The offline marketing statement is on the Mexican-locale page (`es-mx`) and mentions "facturas", so it may not describe Chile boleta behaviour. | UNCONFIRMED | S-TOT-03 |

### 3.3 Supermarket checkout fit

| Item | Statement | Tag | Source ids |
|---|---|---|---|
| Scan workflow | No evidence found. | UNCONFIRMED | none |
| Weighted / variable-weight items | No evidence found. | UNCONFIRMED | none |
| Multiple barcodes per item | No evidence found. | UNCONFIRMED | none |
| Units / presentations / packs / fractional | Recipes and ingredient costing exist (restaurant model). Retail units and packs not found. | UNCONFIRMED | S-TOT-01 |
| Keyboard-first operation | No evidence found. | UNCONFIRMED | none |
| Suspend / recall sale | Open tables and comandas exist (restaurant model). A retail suspend/recall of baskets is not documented. | UNCONFIRMED | S-TOT-05 |
| Till open / close / reconciliation | "Cierres de caja" are advertised as part of the POS system. No detail. | CLAIMED | S-TOT-05 |
| Overall fit (analyst assessment) | Not built for supermarket checkout. The restaurant data model (menu, recipe, table) differs from a retail catalog. | UNCONFIRMED | S-TOT-01, S-TOT-05 |

### 3.4 Product master and pricing model

| Aspect | Statement | Tag | Source ids |
|---|---|---|---|
| Product / variant / presentation / UoM | Not documented. Ingredients, recipes and menu items are mentioned. | UNCONFIRMED | S-TOT-01 |
| Per-store pricing | Not documented. | UNCONFIRMED | none |
| Fractional conversion (butter 250 g) | Recipe/ingredient consumption exists as a concept (ingredient quantity per dish). Conversion rules not documented. | UNCONFIRMED | S-TOT-01 |

### 3.5 Multi-tenant / multi-store / multi-terminal

| Level | Statement | Tag | Source ids |
|---|---|---|---|
| Account | Account with multiple locations; Corporativo adds multi-location operations and a key account manager. | VERIFIED | S-TOT-01 |
| Store | Locations (locales). Transfers between branches and multi-location inventory in Corporativo. | VERIFIED | S-TOT-01 |
| Terminal | "Equipos" (devices) unlimited in all plans. | VERIFIED | S-TOT-01 |
| Per-level configuration | Not documented beyond menu management multi-branch (Mexico). | UNCONFIRMED | S-TOT-02 |

### 3.6 Fiscal support (Chile SII, Mexico CFDI)

| Aspect | Statement | Tag | Source ids |
|---|---|---|---|
| Chile: authorization | "TOTEAT S.A." is on SII's list of providers authorized for boleta issuance. | VERIFIED | S-SII-19 |
| Chile: documents | Boleta and factura electrónica unlimited in all plans. Credit notes via DTEadmin, after checking that the original document was received by SII. | VERIFIED | S-TOT-01, S-TOT-07 |
| Chile: CAF/folio handling | Not documented. | UNCONFIRMED | none |
| Mexico: CFDI | Electronic invoicing is a paid module or included in Corporativo. CFDI, PAC and SAT are not named in the pages opened. | UNCONFIRMED | S-TOT-02 |

## 4. Loyverse (global; free POS with paid add-ons)

### 4.1 Profile (16 matrix fields)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Name | Loyverse POS and Back Office. | VERIFIED | S-LOY-03 |
| Target market | Small businesses worldwide (help center tagline). Features page covers retail, restaurants and cafés. | CLAIMED | S-LOY-22, S-LOY-02 |
| Commercial model | Free POS plus optional paid add-ons, shown in USD on the page as retrieved: Unlimited sales history $7 USD/month or $70 USD/year per store; Employee management $5 USD/month or $50 USD/year per employee; Advanced inventory $25 USD/month or $250 USD/year per store. Prices exclude taxes. 14-day free trial per add-on. Accessed 2026-12-01. | VERIFIED | S-LOY-03 |
| Commercial model: free scope | Free: POS, sales analytics for the last 31 days, essential inventory, loyalty, customer display, kitchen display, multi-store management, integrations. | VERIFIED | S-LOY-03 |
| Offline capability | Sales and shifts continue offline. Details in 4.2. | VERIFIED | S-LOY-01 |
| Inventory | Free: track stock of items and components, low-stock alerts. Paid Advanced inventory: purchase orders and stock transfers. Composite items and production (assembly and disassembly). Inventory counts and stock adjustments listed on the features page. | VERIFIED (free scope, paid add-on); CLAIMED (counts, adjustments, production feature list) | S-LOY-03, S-LOY-21, S-LOY-20, S-LOY-02 |
| Products | Item with up to 3 option dimensions and up to 200 variant combinations. Variant has its own SKU, barcode, price, cost, and per-store price and stock. Items sold by piece or by weight. Composite items (components with quantities, up to 3 nesting levels). CSV import and export. | VERIFIED | S-LOY-11, S-LOY-05, S-LOY-21 |
| Prices | Price set per item, per variant, and per store (item card "Stores" section). Price lists and customer segment pricing not found. | VERIFIED (per store); UNCONFIRMED (lists, segments) | S-LOY-06, S-LOY-11 |
| Branches | Multiple stores under one account, free of charge. Store details (name, address, phone, VAT, description) print on receipts. Employee access per store. Reports per store or all stores. | VERIFIED | S-LOY-03, S-LOY-06 |
| Terminals | POS devices are created and assigned to a store. Number limit not stated. | VERIFIED (assignment); UNCONFIRMED (limit) | S-LOY-06 |
| Tax documents | Receipts and tax settings only: taxes included in the price or added to the price, per item and per store. No native boleta/factura/CFDI documents found. | VERIFIED (tax settings); UNCONFIRMED (no native fiscal documents) | S-LOY-13 |
| Integrations | REST API with endpoints for stores, customers, inventory, items, receipts and webhooks (three ways to create them). Only paid receipts are available via API. Payment systems cannot be integrated through the API. App marketplace (accounting, e-commerce, e-invoicing, marketing). | VERIFIED (FAQ); CLAIMED (marketplace claims) | S-LOY-15, S-LOY-10 |
| Integrations: API reference | The developer reference site returned no readable content. | UNCONFIRMED | none |
| Hardware | Receipt printers (list by model and interface for Android and iOS), barcode scanners in keyboard (HID) mode, built-in device camera scanning, Sunmi and iMin Android terminals with built-in printers, cash drawer. | VERIFIED (printers, scanner mode, Sunmi/iMin); CLAIMED (cash drawer, camera) | S-LOY-14, S-LOY-09, S-LOY-02 |
| Apps | POS apps for iPhone, iPad, Android phone and tablet. Back Office in a web browser. | CLAIMED | S-LOY-02, S-LOY-03 |
| Reports | Sales analytics for 31 days free, unlimited history paid. Shift reports, receipts history, tax report, export to spreadsheets. | VERIFIED (31 days, shift reports); CLAIMED (tax report, export) | S-LOY-03, S-LOY-07, S-LOY-02 |
| Differentiators | Free core POS, multi-store at no charge, weight barcodes, offline selling, box-to-piece disassembly. | VERIFIED | S-LOY-03, S-LOY-01, S-LOY-04, S-LOY-20 |
| Limitations | No native SII or CFDI documents found. Refunds and customer edits disabled offline. Stock levels not shown offline. Employee permissions are a paid add-on. | VERIFIED (offline limits, add-on); UNCONFIRMED (fiscal absence) | S-LOY-01, S-LOY-08, S-LOY-03 |

### 4.2 Offline detail (sales vs fiscal issuance, sync)

| Aspect | Statement | Tag | Source ids |
|---|---|---|---|
| Offline sales | Sales transactions are processed and recorded offline. Shifts continue. | VERIFIED | S-LOY-01 |
| Storage and sync | Offline receipts are stored on the device and marked "Unsynced". They sync automatically when the internet returns, or manually from the three-dots menu (not possible offline). | VERIFIED | S-LOY-01 |
| Sign-out | Signing out is blocked while unsynced receipts exist on the device. | VERIFIED | S-LOY-01 |
| Refunds | Refund button disabled offline. | VERIFIED | S-LOY-01 |
| Customers | New customer registration and editing disabled offline. Recently registered customers can be added to a ticket. | VERIFIED | S-LOY-01 |
| Open tickets | Created and managed offline, but not synced to other devices until online. | VERIFIED | S-LOY-01 |
| Card terminals | Integrated card terminals do not work offline. | VERIFIED | S-LOY-01 |
| Stock display | Stock levels and negative-stock alerts are not shown offline. Items list also hides stock quantities offline. | VERIFIED | S-LOY-01, S-LOY-08 |
| Offline fiscal issuance | No native fiscal document. The Mexico self-invoicing app is fed by a webhook after each sale, which implies it needs connectivity and works after the sale (analyst inference). | UNCONFIRMED | S-LOY-16 |
| Duplicate prevention / conflict handling | Not documented. | UNCONFIRMED | S-LOY-01 |

### 4.3 Supermarket checkout fit

| Item | Statement | Tag | Source ids |
|---|---|---|---|
| Scan workflow | Scanner in keyboard (HID) mode adds the item to the ticket. Scanning the same barcode again adds one to the quantity. Phone camera scanning also works. | VERIFIED | S-LOY-09, S-LOY-02 |
| Weighted / variable-weight items | "Barcodes with embedded weight": EAN-13 (prefix 20 or 02) and UPC-A (prefix 2), pattern prefix + 5-digit SKU + 5-digit weight in grams + checksum. Setting must be enabled in Back Office and the item must be "sold by weight". | VERIFIED | S-LOY-04 |
| Weighted: price-embedded barcodes | Not described (weight format only). | UNCONFIRMED | S-LOY-04 |
| Sold by weight (manual) | Item price is per unit of weight. The POS shows a keypad to type the weight. Line total is price per unit times weight. | VERIFIED | S-LOY-05 |
| Multiple barcodes per item | Docs describe one "Barcode" field per item (or variant). Multiple barcodes per item not documented. | UNCONFIRMED | S-LOY-12, S-LOY-11 |
| Units / presentations / packs / fractional | Composite items with a quantity per component (for example, a 0.5 L item made of a base liquid item). Box items ordered as a composite with "Use production", then disassembled into pieces. Liquids sold by fractional quantity of a base measure (0.5 for 500 ml). | VERIFIED | S-LOY-19, S-LOY-20, S-LOY-21 |
| Keyboard-first operation | Hardware scanner works as keyboard. POS shortcut keys and keyboard-only flow not documented. | UNCONFIRMED | S-LOY-09 |
| Suspend / recall sale | "Open tickets": create, save and edit orders, pay later. | VERIFIED | S-LOY-02, S-LOY-01 |
| Till open / close / reconciliation | Shifts record opening cash, pay ins, pay outs, cash sales, refunds and closing balance. At close the POS shows expected vs actual cash and the difference. A role setting hides the expected amount from cashiers (blind close). Shift reports are in Back Office with export. | VERIFIED | S-LOY-07 |

### 4.4 Product master and pricing model

| Aspect | Statement | Tag | Source ids |
|---|---|---|---|
| Product / variant | Item with up to 3 options and 200 combinations; variant with own SKU, barcode, price, cost, store stock. | VERIFIED | S-LOY-11 |
| Presentation | No separate presentation entity. Packs/boxes are modelled as separate composite items. | VERIFIED (composite approach) | S-LOY-20, S-LOY-21 |
| Unit of measure | "Sold by" piece or weight with price per unit of weight. No general UoM conversion table documented. | VERIFIED (sold by); UNCONFIRMED (conversion table) | S-LOY-05, S-LOY-19 |
| Per-store pricing | Price, in-stock and low-stock threshold can be set per store on an item. | VERIFIED | S-LOY-06 |
| Fractional conversion (butter 250 g) | Documented pattern: a base item with stock, plus a composite item with quantity of the base per unit (liquids example, 0.5 L). A 250 g butter item built from a kilogram base item follows the same pattern (analyst mapping). | VERIFIED (liquids pattern); UNCONFIRMED (butter mapping) | S-LOY-19, S-LOY-21 |
| Box and pack | Box of 25 bottles ordered as a composite item, received, then disassembled; piece stock updates. | VERIFIED | S-LOY-20 |
| Cost | Composite item cost computed from component cost and quantity. | VERIFIED | S-LOY-21 |
| Taxes | Tax rate per tax, included or added, assigned to items, per store. | VERIFIED | S-LOY-13 |

### 4.5 Multi-tenant / multi-store / multi-terminal

| Level | Statement | Tag | Source ids |
|---|---|---|---|
| Account | One Loyverse account owns stores, items, customers, employees. | VERIFIED | S-LOY-06 |
| Store | Stores with receipt details. Per-store price, stock, taxes, employee access, reports. | VERIFIED | S-LOY-06, S-LOY-13 |
| Terminal | POS devices assigned to a store. Terminal-level configuration not documented. | VERIFIED (assignment); UNCONFIRMED (config) | S-LOY-06 |
| Customers across stores | Managed centrally. Points earned and redeemed in any store. Purchase history visible only for the current store. | VERIFIED | S-LOY-06 |
| Access control | Employee access rights (roles) is a paid add-on. | VERIFIED | S-LOY-03 |

### 4.6 Fiscal support (Chile SII, Mexico CFDI)

| Aspect | Statement | Tag | Source ids |
|---|---|---|---|
| Chile: SII documents | No Chile e-invoicing integration found on the Loyverse pages opened. Absence cannot be proven. | UNCONFIRMED | S-LOY-02, S-LOY-17 |
| Chile: payments | The features page lists SumUp as available in Chile (card payments, not fiscal). | CLAIMED | S-LOY-02 |
| LATAM e-invoicing | A marketplace app by AlphaPOS provides e-invoicing for Latin America, currently only for Panama (DGI). | CLAIMED | S-LOY-17 |
| Mexico: CFDI | A marketplace app "Invoicer autofacturador" (developer Aztecapps Technologies) lets customers self-generate a CFDI via URL or QR on the ticket; Loyverse sends receipts to it through a webhook; priced from 299 MXN per month. | CLAIMED | S-LOY-16 |
| Mexico: native CFDI | A Loyverse forum answer (April 2023) said there was no specific Mexico e-invoicing connection. Later posts mention third-party development. | CLAIMED | S-LOY-18 |
| Mexico: SAT compliance | The app says it follows SAT guidelines. Not independently confirmed. | CLAIMED | S-LOY-16 |

## 5. Additional candidates (added by analyst, not in brief)

Q6 (extra competitors) is unanswered. These three were found while searching for POS products aimed at Chilean minimarkets and small supermarkets. Evidence is limited to each vendor's own landing page opened on 2026-12-01. All three target small shops, not chains. None appears on SII's boleta provider page (S-SII-19), which does not by itself mean they are not authorized, because the page's scope is not confirmed.

### 5.1 Zplus (Chile)

Added by analyst, not in brief. Zplus is a cloud (browser) POS aimed at minimarkets, botillerías (liquor shops), "supermercados de barrio" and small grocers in Chile [CLAIMED S-ADD-01]. The base module costs 1 UF per month, billed in CLP at the day's UF, with 1 store and 1 cash register included; optional modules per month: electronic boleta and factura 0.4 UF, multi-store 0.5 UF, scales and weighed products 0.25 UF, mobile app 0.2 UF, shifts 0.2 UF; each extra store 0.5 UF and each extra cash register 0.25 UF [VERIFIED S-ADD-01, pricing section of the vendor page, accessed 2026-12-01]. The page says it is multi-tenant with data isolated per business, works without internet by saving sales on the device and syncing later, and sends tax documents to SII "as soon as there is network" (deferred fiscal sending) [CLAIMED S-ADD-01]. It claims a catalog of more than 80,000 pre-loaded Chilean retail products, a barcode-scan flow, cash open/close with shifts and an offline mode; no technical documentation was found for these [CLAIMED S-ADD-01]. Relevance: closest price and feature fit to a small-supermarket checkout among the additions; its multi-tenant, offline-first positioning is similar to the target platform [UNCONFIRMED, analyst inference].

### 5.2 Pudú Tecnología (Chile)

Added by analyst, not in brief. Pudú sells a POS for minimarkets, grocers, hardware stores and shops ("Pudú Punto de Venta"), plus restaurant, administrative and pharmacy versions, with boleta/factura sent to SII on each sale, barcode reader and scale-label reading, integrated card payment (Transbank, Getnet, Mercado Pago Point), shift open/close and promotions [CLAIMED S-ADD-02]. It offers a downloadable "contingency" module that keeps selling without internet and syncs automatically on reconnect, with no detail on how folios or documents are handled offline [CLAIMED S-ADD-02]. Plans in UF per month, plus IVA: Plan Pudú 0.85 UF, Plan Estándar 1.49 UF, Plan Pro 1.99 UF; the page also shows approximate CLP values (not used here) [VERIFIED S-ADD-02, plan section, accessed 2026-12-01]. The page claims more than 300 customers and more than 690,000 documents accepted by SII [CLAIMED S-ADD-02]. Relevance: it is one of the few small-retail products whose page describes a separate offline "contingency" download, which is the feature most relevant to the offline fiscal risk [UNCONFIRMED, analyst inference].

### 5.3 Aces SpA, "Aces Soft" (Chile)

Added by analyst, not in brief. Aces SpA sells hardware kits (touch POS, scale that prints barcode labels, cash drawer, scanner) together with "Aces Soft", a POS software with boleta electrónica, stock and credit ("fiado") tracking for minimarkets, grocers, butchers and greengrocers [CLAIMED S-ADD-03]. The page says the cash register keeps issuing boletas to SII "even if the internet drops" and prices the software at "1 UF + IVA al mes" with certification included in one place and "desde 0,7 UF + IVA" in another; the page figures disagree [CLAIMED S-ADD-03; UNCONFIRMED which plan]. Hardware kit prices are listed with "$" and IVA included: featured kits from $500,000 to $990,000, a category line "Desde $460.000", other items up to $1,200,000; the currency is not named on the page [CLAIMED S-ADD-03, store page, accessed 2026-12-01; currency UNCONFIRMED]. Only the landing page was opened; there is no technical documentation on offline behaviour, so the claim stays marketing-only [UNCONFIRMED]. Relevance: shows a hardware-plus-software bundle model common among Chilean small-retail vendors [UNCONFIRMED, analyst inference].

Other POS-oriented names appear on SII's list (S-SII-19). They were not assessed.

## 6. Cross-competitor observations (for the Mexico lens and conclusions)

| # | Observation | Tag | Source ids |
|---|---|---|---|
| X1 | Mexico: Bsale sells a CFDI-quota plan with self-invoicing in Mexico. Defontana advertises SAT connectivity for Mexico. Toteat sells an electronic-invoicing module in Mexico without naming CFDI. Loyverse has only third-party self-invoicing apps. | VERIFIED (Bsale plan items); CLAIMED (Defontana, Loyverse); UNCONFIRMED (Toteat CFDI naming) | S-BSA-10, S-DEF-05, S-TOT-02, S-LOY-16 |
| X2 | Configuration pattern seen across vendors: tax lists, document types and payment methods are account-level; roles and price lists attach to locales or branches. Terminal-level configuration was rarely documented. | VERIFIED (Defontana, Bsale, Loyverse) | S-DEF-09, S-BSA-08, S-LOY-06 |
| X3 | Fiscal offline: Defontana shows the deferral pattern (store offline, send after sync, block shift close until synced). Where folios are assigned in that flow is not documented by any of the four. | VERIFIED (deferral); UNCONFIRMED (folio assignment) | S-DEF-03, S-DEF-04 |
| X4 | Scale barcodes formats differ per vendor and each needs per-vendor configuration (digits, decimals, prefix). A platform needs configurable scale-barcode patterns. | VERIFIED | S-BSA-07, S-DEF-07, S-LOY-04 |
| X5 | Pricing pattern in Chile: UF-indexed monthly SaaS with caps (Bsale, Defontana, Zplus, Pudú) versus CLP subscription plus a percentage of sales (Toteat). | VERIFIED | S-BSA-02, S-DEF-01, S-TOT-01, S-ADD-01, S-ADD-02 |

## 7. Method and limits

- All pages were opened on 2026-12-01 with the fetch tool, with a search tool used only to find candidate URLs. Search-result excerpts are not sources. Where a detail appeared only in an excerpt (Defontana scale-label prefixes), it is tagged UNCONFIRMED.
- Thin or no public technical documentation: Toteat (no offline, retail, API or data-model documentation found; help center landing page only); Loyverse API reference (developer site unreadable); Defontana API (wiki page unreadable); Bsale web POS (help center pages partly behind login).
- Bsale API pages for products are the Mexico variant (`api.bsale.com.mx`). The Chile variant of the product page was not separately opened; the shape of the model is assumed similar but unconfirmed for Chile.
- Bsale help articles on the `imaginex.freshdesk.com` host were treated as official because "IMAGINEX" is the provider name for "Bsale Chile" on the SII page (S-SII-19).
- Loyverse pricing was read in USD as served on 2026-12-01. Other regions may show other currencies; this was not checked.
- Toteat pricing in Mexico shows "$" without a currency name.
- Defontana help-center "guides" are dated May 2026 and based on live training sessions; they are official but informal.
- No competitor was tested hands-on. No demo account was opened.
- No code or SQL appears in this file.

## 8. Evidence counts per competitor

Unit: tag assignments in the tag column of the profile and extra-section tables (sections 1 to 4). Rows with two tags count once per tag.

| Competitor | Rows | VERIFIED | CLAIMED | UNCONFIRMED | Total tag assignments |
|---|---|---|---|---|---|
| Bsale | 56 | 40 | 5 | 22 | 67 |
| Defontana | 55 | 35 | 10 | 15 | 60 |
| Toteat | 46 | 22 | 8 | 26 | 56 |
| Loyverse | 56 | 42 | 11 | 14 | 67 |

Additional candidates (section 5), inline tags in each paragraph. Tags that carry a trailing note in the same bracket, such as an analyst-inference flag, are counted under the tag shown first.

| Candidate | VERIFIED | CLAIMED | UNCONFIRMED |
|---|---|---|---|
| Zplus (Chile) | 1 | 3 | 1 |
| Pudú Tecnología (Chile) | 1 | 3 | 1 |
| Aces SpA, "Aces Soft" (Chile) | 0 | 3 | 2 |

Reading the counts: VERIFIED statements mostly come from pricing pages, help-center articles, API docs and the SII page. Toteat has the weakest technical evidence (most retail-relevant cells UNCONFIRMED). Loyverse has strong evidence for offline, weighted items and units but little for fiscal documents.

## 9. Sources

| Id | Vendor | Page title | Full URL | Access date | Source type | Page language |
|---|---|---|---|---|---|---|
| S-BSA-01 | Bsale | Preguntas frecuentes (Bsale Chile FAQ) | https://www.bsale.cl/sheet/faq-bsale | 2026-12-01 | marketing (vendor FAQ) | Spanish |
| S-BSA-02 | Bsale | Precios y planes Bsale (Desde 1,3 UF + IVA al mes) | https://www.bsale.cl/sheet/precios | 2026-12-01 | pricing page | Spanish |
| S-BSA-03 | Bsale | Sucursal Adicional Bsale | https://www.bsale.cl/product/sucursal-adicional-bsale | 2026-12-01 | pricing page (add-on) | Spanish |
| S-BSA-04 | Bsale | Preguntas frecuentes - Bsale app | https://ayuda.bsale.io/support/solutions/articles/151000216631-preguntas-frecuentes-bsale-app | 2026-12-01 | official docs (help center) | Spanish |
| S-BSA-05 | Bsale | Productos y servicios (Documentación API Bsale, Mexico variant) | https://docs.bsale.dev/MX/productos-y-servicios/ | 2026-12-01 | official docs (API) | Spanish |
| S-BSA-06 | Bsale | Documentos (Documentación API Bsale) | https://docs.bsale.dev/documentos/ | 2026-12-01 | official docs (API) | Spanish |
| S-BSA-07 | Bsale | Configuración de códigos de barras compuestos | https://ayuda.bsale.io/support/solutions/articles/151000212429-configuraci%C3%B3n-de-c%C3%B3digos-de-barras-compuestos | 2026-12-01 | official docs (help center) | Spanish |
| S-BSA-08 | Bsale | ¿Cómo asignar una lista de precios a una sucursal? | https://ayuda.bsale.io/support/solutions/articles/151000217908--c%C3%B3mo-asignar-una-lista-de-precios-a-una-sucursal- | 2026-12-01 | official docs (help center) | Spanish |
| S-BSA-09 | Bsale | ¿Se puede cerrar por turno la caja? | https://imaginex.freshdesk.com/support/solutions/articles/151000017339--se-puede-cerrar-por-turno-la-caja- | 2026-12-01 | official docs (help center, legacy host) | Spanish |
| S-BSA-10 | Bsale | Precios y planes de Bsale México (Desde $860 MXN al mes) | https://www.bsale.com.mx/sheet/precios | 2026-12-01 | pricing page | Spanish |
| S-BSA-11 | Bsale | Sistema de punto de venta para pymes (Bsale Chile home) | https://www.bsale.cl/ | 2026-12-01 | marketing | Spanish |
| S-BSA-12 | Bsale | Webhooks (Documentación API Bsale) | https://docs.bsale.dev/MX/webhooks/ | 2026-12-01 | official docs (API) | Spanish |
| S-BSA-13 | Bsale | Inicio Documentación API Bsale | https://docs.bsale.dev/ | 2026-12-01 | official docs (API index) | Spanish |
| S-BSA-14 | Bsale | Plan Estándar | https://www.bsale.cl/product/plan-estandar | 2026-12-01 | pricing page | Spanish |
| S-DEF-01 | Defontana | Software y Sistema de punto de venta Defontana | https://www.defontana.com/cl/pos-tivendo | 2026-12-01 | pricing page and marketing | Spanish |
| S-DEF-02 | Defontana | Tivendo S.O.S | https://intercom.help/defontana-pos-tivendo/es/articles/6536604-tivendo-s-o-s | 2026-12-01 | official docs (help center) | Spanish |
| S-DEF-03 | Defontana | Facturar en modo Offline en Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/6536639-facturar-en-modo-offline-en-tivendo | 2026-12-01 | official docs (help center) | Spanish |
| S-DEF-04 | Defontana | ¿Como sincronizar las ventas de Tivendo S.O.S? | https://intercom.help/defontana-pos-tivendo/es/articles/11713624-como-sincronizar-las-ventas-de-tivendo-s-o-s | 2026-12-01 | official docs (help center) | Spanish |
| S-DEF-05 | Defontana | Software y Sistema de punto de venta en México | https://www.defontana.com/mx/punto-de-ventas | 2026-12-01 | marketing | Spanish |
| S-DEF-06 | Defontana | POS (Defontana Chile) | https://digital.defontana.com/pos | 2026-12-01 | marketing (FAQ) | Spanish |
| S-DEF-07 | Defontana | Lector de etiquetas para balanzas en Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/9217506-lector-de-etiquetas-para-balanzas-en-tivendo | 2026-12-01 | official docs (help center) | Spanish |
| S-DEF-08 | Defontana | Crear artículos en Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/5331080-crear-articulos-en-tivendo | 2026-12-01 | official docs (help center) | Spanish |
| S-DEF-09 | Defontana | Guía: Punto de Venta (Tvendo) — Configuración y Operación | https://intercom.help/defontanaerp/es/articles/15089387-guia-punto-de-venta-tvendo-configuracion-y-operacion | 2026-12-01 | official docs (help center guide) | Spanish |
| S-DEF-10 | Defontana | Emitir ventas en Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/5331041-emitir-ventas-en-tivendo | 2026-12-01 | official docs (help center) | Spanish |
| S-DEF-11 | Defontana | Unidades de medida Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/5745325-unidades-de-medida-tivendo | 2026-12-01 | official docs (help center) | Spanish |
| S-DEF-12 | Defontana | Solicitar Folios Automáticos desde Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/9811013-solicitar-folios-automaticos-desde-tivendo | 2026-12-01 | official docs (help center) | Spanish |
| S-DEF-13 | Defontana | Suspender y recuperar ventas en Tivendo | https://intercom.help/defontanaerp/es/articles/5331052-suspender-y-recuperar-ventas-en-tivendo | 2026-12-01 | official docs (help center) | Spanish |
| S-DEF-14 | Defontana | Packs de Artículos Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/5331098-packs-de-articulos-tivendo | 2026-12-01 | official docs (help center) | Spanish |
| S-DEF-15 | Defontana | Importador CAF Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/5734820-importador-caf-tivendo | 2026-12-01 | official docs (help center) | Spanish |
| S-DEF-16 | Defontana | Guía: Punto de Venta (Tivendo) — Configuración, Inventario y Simulación de Ventas | https://intercom.help/defontanaerp/es/articles/15089433-guia-punto-de-venta-tivendo-configuracion-inventario-y-simulacion-de-ventas | 2026-12-01 | official docs (help center guide) | Spanish |
| S-DEF-17 | Defontana | Defontana ERP e integraciones | https://www.defontana.com/cl/funcionalidades_erp_integraciones | 2026-12-01 | marketing | Spanish |
| S-TOT-01 | Toteat | Planes y precios para Restaurantes, Bares y Cadenas (Chile) | https://toteat.com/precios | 2026-12-01 | pricing page | Spanish |
| S-TOT-02 | Toteat | Planes y precios para Restaurantes, Bares y Cadenas (Mexico) | https://toteat.com/es-mx/precios | 2026-12-01 | pricing page | Spanish |
| S-TOT-03 | Toteat | Facturación electrónica (es-mx) | https://toteat.com/es-mx/productos/boletas-electronicas | 2026-12-01 | marketing | Spanish |
| S-TOT-04 | Toteat | Toteat vs Fudo en Chile. Qué incluye cada plan | https://toteat.com/comparacion/toteat-vs-fudo | 2026-12-01 | marketing (vendor comparison) | Spanish |
| S-TOT-05 | Toteat | Todos nuestros productos (Chile) | https://toteat.com/productos | 2026-12-01 | marketing | Spanish |
| S-TOT-06 | Toteat | Centro de ayuda | https://toteat.com/ayuda | 2026-12-01 | official docs (help center landing) | Spanish |
| S-TOT-07 | Toteat | ¿Cómo emitir notas de crédito electrónicas? | https://toteat.com/ayuda/facturacion-y-documentos-legales/articulo-ayuda/como-emitir-notas-de-credito-electronicas | 2026-12-01 | official docs (help center) | Spanish |
| S-TOT-08 | Toteat | Todos nuestros productos (es-MX) | https://www.toteat.com/es-MX/productos | 2026-12-01 | marketing | Spanish |
| S-TOT-09 | Toteat | Integraciones de Toteat y APIs (es-mx) | https://toteat.com/es-mx/productos/integraciones | 2026-12-01 | marketing | Spanish |
| S-LOY-01 | Loyverse | Offline use of Loyverse POS | https://help.loyverse.com/help/offline-work-of-pos | 2026-12-01 | official docs (help center) | English |
| S-LOY-02 | Loyverse | Loyverse Point of Sales Features | https://loyverse.com/features | 2026-12-01 | marketing (feature list) | English |
| S-LOY-03 | Loyverse | Pricing | https://loyverse.com/pricing | 2026-12-01 | pricing page | English |
| S-LOY-04 | Loyverse | How to scan barcodes with embedded weight | https://help.loyverse.com/help/barcodes-with-embedded-weight | 2026-12-01 | official docs (help center) | English |
| S-LOY-05 | Loyverse | How to sell items by weight | https://help.loyverse.com/help/how-sell-items-weight | 2026-12-01 | official docs (help center) | English |
| S-LOY-06 | Loyverse | How to create and manage multiple stores under one account | https://help.loyverse.com/help/how-create-and-manage-multiple | 2026-12-01 | official docs (help center) | English |
| S-LOY-07 | Loyverse | Shift management in Loyverse POS | https://help.loyverse.com/help/shift-management-loyverse-pos | 2026-12-01 | official docs (help center) | English |
| S-LOY-08 | Loyverse | Working with the items list in the POS | https://help.loyverse.com/help/displaying-stock-and-cost-items-pos | 2026-12-01 | official docs (help center) | English |
| S-LOY-09 | Loyverse | How to sell items using barcode scanners | https://help.loyverse.com/help/how-sell-items-using-barcode | 2026-12-01 | official docs (help center) | English |
| S-LOY-10 | Loyverse | Loyverse API (POS integration) | https://loyverse.com/en-us/loyverse-pos-api | 2026-12-01 | marketing | English |
| S-LOY-11 | Loyverse | How to use variants of items | https://help.loyverse.com/help/how-use-variants-items | 2026-12-01 | official docs (help center) | English |
| S-LOY-12 | Loyverse | How to add barcodes to items | https://help.loyverse.com/help/how-add-barcodes-items | 2026-12-01 | official docs (help center) | English |
| S-LOY-13 | Loyverse | How to configure taxes in the Back Office | https://help.loyverse.com/help/how-configur-taxes | 2026-12-01 | official docs (help center) | English |
| S-LOY-14 | Loyverse | Supported printers | https://help.loyverse.com/help/supported-printers | 2026-12-01 | official docs (help center) | English |
| S-LOY-15 | Loyverse | FAQs about Loyverse API | https://support.loyverse.com/en/articles/8061203-faqs-about-loyverse-api | 2026-12-01 | official docs (support center) | English |
| S-LOY-16 | Loyverse | Invoicer autofacturador (App Marketplace, Mexico) | https://loyverse.com/marketplace/invoicer | 2026-12-01 | marketing (third-party app listing) | Spanish |
| S-LOY-17 | Loyverse | Electronic Invoicing for LATAM (App Marketplace) | https://loyverse.com/marketplace/latam | 2026-12-01 | marketing (third-party app listing) | Spanish |
| S-LOY-18 | Loyverse | Forum topic: integración de facturación electrónica para México | https://loyverse.town/topic/5858-alguien-sabe-si-existe-alguna-integracion-de-facturacion-electronica-para-mexico/ | 2026-12-01 | third party (community forum) | Spanish |
| S-LOY-19 | Loyverse | How to sell liquids | https://help.loyverse.com/help/how-sell-liquids | 2026-12-01 | official docs (help center) | English |
| S-LOY-20 | Loyverse | How to order items by boxes, and then sell them by the piece | https://help.loyverse.com/help/how-order-items-by-boxes | 2026-12-01 | official docs (help center) | English |
| S-LOY-21 | Loyverse | How to create a composite item | https://help.loyverse.com/help/how-create-composite-item | 2026-12-01 | official docs (help center) | English |
| S-LOY-22 | Loyverse | Loyverse Support Center, Sales (stub page) | https://help.loyverse.com/help/sales | 2026-12-01 | official docs (help center, stub) | English |
| S-SII-19 | SII (Chile tax authority) | Autorización de proveedores de emisión de Boleta Electrónica | https://www.sii.cl/servicios_online/3785-proveedores_autorizados_be.html | 2026-12-01 | regulator page | Spanish |
| S-ADD-01 | Zplus | Zplus · Tu negocio, un paso más adelante | https://zplus.cl/ | 2026-12-01 | marketing and pricing | Spanish |
| S-ADD-02 | Pudú Tecnología | Pudú — Punto de venta y facturación electrónica para tu negocio | https://pudutecnologia.cl/ | 2026-12-01 | marketing and pricing | Spanish |
| S-ADD-03 | Aces SpA | Punto de Venta, Balanzas y Boleta Electrónica | https://www.acesspa.cl/ | 2026-12-01 | marketing (store page) | Spanish |

## 10. Unreachable

| Vendor | URL attempted | Attempt date | Result | Claims affected (now UNCONFIRMED) |
|---|---|---|---|---|
| Bsale | https://ayuda.bsale.app/support/solutions/articles/151000195107-preguntas-frecuentes-bsale-app | 2026-12-01 | HTTP 302 to a login (OAuth) page on another origin. Not followed. The same article was read on `ayuda.bsale.io` instead. | None (equivalent article opened as S-BSA-04). |
| Bsale | https://bsalehelp.zendesk.com/hc/es/articles/218952927--C%C3%B3mo-generar-una-boleta-o-factura-en-el-Punto-de-Venta-POS- | 2026-12-01 | Returned a login page ("Imaginex"). No article content. | How to issue boleta/factura at the POS (web POS flow, scan-to-add, offline behaviour). |
| Loyverse | https://developer.loyverse.com | 2026-12-01 | "Could not extract readable content". | API object model, scopes and rate limits. |
| Loyverse | https://developer.loyverse.com/docs/ | 2026-12-01 | Page returned only a sign-in shell. | API reference details. |
| Defontana | https://defontana.atlassian.net/wiki/spaces/CDAV2/pages/19923368 | 2026-12-01 | "Could not extract readable content". | SID API method list and capabilities. |
