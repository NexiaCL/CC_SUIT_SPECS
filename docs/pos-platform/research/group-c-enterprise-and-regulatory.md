# Group C research: enterprise vendors (Lightspeed, Oracle MICROS, NCR Voyix) and regulatory (Chile SII, Mexico SAT)

Job: 003-pos-platform-discovery, Phase 0. Author: research agent, group C. Access date for every source: 2026-12-01 (`date -u +%F`).
Language: English. Quoted source pages are in English, Spanish or Dutch (see Sources table). No code, no SQL.

Tag legend (from the research brief):

| Tag | Meaning |
|---|---|
| VERIFIED | Official technical source (docs, help center, API reference, pricing page, terms, regulator page) opened during this job. |
| CLAIMED | Marketing page or third party only. |
| UNCONFIRMED | Not found, unreachable, contradictory, search-snippet-only, or from memory. Default tag. |

Rules followed: every URL in the Sources table was opened with `web_fetch` and returned content. URLs that only appeared in search results, or failed to open, are in the Unreachable table and any claim resting on them is UNCONFIRMED. Search-result snippets were used only to find pages to open; they are not treated as evidence unless the page itself was opened.

## 0. Method and limits

- Opened pages: 2026-12-01, via `web_fetch` (full mode) after locating URLs with a web search tool. First guesses of URLs from memory (for example a Lightspeed pricing path and an SII boleta page) returned 404 and are listed as unreachable, not used.
- Thin or blocked documentation:
  - NCR Voyix: all retail technical documentation I tried (docs.ncr.com and developer.ncrvoyix.com Loyalty offline page, Advanced Store POS help on onlinehelp.ncrvoyix.com, Aloha docs) was unreachable (TLS certificate error, empty extraction after a cross-origin redirect). Only two NCR Voyix marketing pages were opened. Almost every NCR Voyix cell is therefore CLAIMED or UNCONFIRMED. This is a limit of access, not proof that NCR Voyix lacks the feature.
  - Oracle: Xstore user guides on docs.oracle.com opened fine. Implementation, security, technical and "Deal Pricing" guides are hosted on My Oracle Support (login required) according to the Oracle index page I saw in search results, so they were not opened. Simphony documentation opened is an older release (18.2 URL path) for offline modes and 19.4 for the introduction. Version drift is possible.
  - Lightspeed: X-Series (Retail) help center and API docs opened. R-Series, S-Series (ShopKeep) and K-Series (restaurant) were not assessed. The pricing page text extracted no plan names or amounts (the page is rendered with scripts), so prices are "not public in opened text".
  - SAT (Mexico): the `omawww.sat.gob.mx` host (Anexo 20 guide, global invoice guide, FAQ PDF) timed out on every attempt. `wwwmat.sat.gob.mx` and `sat.gob.mx/minisitio` pages opened. The global-invoice rule page I opened is titled "Regla 2.7.1.21" while its URL slug says 2.7.1.24 and it cites RMF 2024 reference rules. Treat rule numbering and currency as UNCONFIRMED for the current year.
  - SII (Chile): SII FAQ pages (`/preguntas_frecuentes/...`) opened. The underlying resolutions (Res. Ex. 74/2020, 53/2022, 58/2018, Anexo 1 technical instruction) were not opened, so any detail that lives only in them is UNCONFIRMED.
- Retail versus restaurant product split (requested for Oracle MICROS and NCR Voyix) is stated in each profile.
- Pages requiring login: Oracle My Oracle Support guides. Nothing else asked for a login.

## 1. Lightspeed (prefix S-LIG)

Products covered: Lightspeed Retail (X-Series), the retail product that the opened pricing page, API docs and help center describe. Other Lightspeed lines (R-Series, S-Series, K-Series restaurant) were not opened.

### 1.1 Matrix fields (16)

| Field | Statement | Tag | Sources |
|---|---|---|---|
| Name | The retail pricing page states that its prices "reflect Lightspeed Retail (X-Series)". Product name used in this profile: Lightspeed Retail (X-Series), also called "Retail POS" in the help center. | VERIFIED | S-LIG-02, S-LIG-08 |
| Target market | Vendor says ~146K locations, 100+ countries, retail with multi-store, ecommerce and 24/7 support. | CLAIMED | S-LIG-01 |
| Target market | The Mexico landing page offers paths for retailers and restaurateurs and lists Mexico, Colombia, Costa Rica, El Salvador, Panama, Ecuador, Dominican Republic, Peru and Chile as countries. It does not say what product or service level applies per country. | CLAIMED | S-LIG-10 |
| Commercial model | Subscription with three plan columns on the pricing page; each includes 1 register and shows a Lightspeed Payments card-present rate of 1.5%. The extracted page text gives no plan names, currency, billing period or subscription amounts. Price: not public in opened text. | UNCONFIRMED | S-LIG-02 |
| Commercial model | A "Registers (1 included)" row exists on the pricing page, so extra registers are priced separately (amount not shown). | VERIFIED | S-LIG-02 |
| Commercial model | The 1.5% card-present rate appears on the pricing page. Lightspeed Payments is available only in the USA, Canada, Belgium, the Netherlands, UK, Ireland and Australia, so it does not apply to Chile or Mexico. | VERIFIED | S-LIG-02, S-LIG-08 |
| Offline capability | Limited backup mode, not a full offline solution. Details in 1.2. | VERIFIED | S-LIG-03 |
| Inventory | Catalog has standard products, products with variants and composite products. Partial and full inventory counts exist. | VERIFIED | S-LIG-08 |
| Inventory | Purchase orders, stock transfers between locations, inventory per location, shrink tracking. | CLAIMED | S-LIG-01 |
| Inventory | Pricing page lists Inventory Management, Purchase Orders, Landed Costs and Insights (forecasting) as plan rows. Which plan includes which row was not legible in the extracted text. | UNCONFIRMED | S-LIG-02 |
| Products | Multiple scannable barcodes per standard or variant product. Types: SKU, Custom, EAN, ISBN, ITF, UPC, JAN. The first code captured becomes the primary code on receipts and labels. Secondary codes cannot be exported or edited in bulk by CSV. | VERIFIED | S-LIG-06 |
| Products | Weighted products: price is set per unit of measure, quantity is edited to the scale weight (example: 1.85 kg). | VERIFIED | S-LIG-05 |
| Prices | Price Books: special prices per customer group, per outlet, with start and end dates, optional min/max units for tiered pricing. Vendor docs recommend Promotions over Price Books in most cases. | VERIFIED | S-LIG-07 |
| Prices | Tax: named taxes with a rate, default tax per outlet, per-product tax override. Tax-inclusive versus exclusive display is described by region (USA, Canada exclusive; New Zealand, Australia, UK inclusive). Whether a store in Chile or Mexico can pick inclusive display is not stated. | UNCONFIRMED | S-LIG-09 |
| Branches | Multiple outlets in one account. Outlet records carry default tax, currency, display_prices (example value "exclusive"), time zone and address in the API payload. | VERIFIED | S-LIG-07 |
| Branches | Vendor says new stores can be set up by copying data from an existing store and customers follow shoppers across locations. | CLAIMED | S-LIG-01 |
| Terminals | Registers per outlet. The help center advises against selling on the same register from several devices at once because it breaks reporting. Each register has a cash float on open and a close routine (Cash Management). | VERIFIED | S-LIG-08, S-LIG-03 |
| Tax documents | No fiscal document (boleta, factura, CFDI, SII) is described in the X-Series help center, API pricebook doc or FAQ pages I opened. | UNCONFIRMED | S-LIG-08, S-LIG-09 |
| Integrations | Public REST API with documented Price Books, Promotions, Customer Groups endpoints; versioned (v2026.01 in the opened page). API access is a pricing-page row. | VERIFIED | S-LIG-07, S-LIG-02 |
| Integrations | Integrations named in help articles: Xero (tax mapping), Shopify, WooCommerce and BigCommerce (ecommerce). | VERIFIED | S-LIG-09, S-LIG-05, S-LIG-06 |
| Hardware | Windows 7+ and macOS Mojave+ with Chrome, Edge, Firefox or Safari; iPad iOS 16.6+. Star and Epson receipt printers, Dymo label printers, Honeywell, Zebra, Socket Mobile and Motorola scanners, Star cash drawers or any drawer driven by a supported printer via RJ12. | VERIFIED | S-LIG-08 |
| Apps | Browser POS and an iPad app. A mobile scanner app appears as a pricing-page row ("Mobile Scanner POS App"). | VERIFIED | S-LIG-08, S-LIG-02 |
| Reports | Basic and Advanced reporting with named measures (sales, margin, COGS, items per sale, and so on). Inventory reports are Advanced only. Custom reporting and forecasting appear under "Insights". | VERIFIED | S-LIG-08, S-LIG-02 |
| Differentiators | Unified commerce, Lightspeed Payments, 24/7 support, NuORDER wholesale ordering. | CLAIMED | S-LIG-01 |
| Limitations | Offline is limited (see 1.2). Scanning does not work with scales at the point of sale, only with pre-weighed labels. Embedded-weight barcodes only for UPC-A and EAN-13, one store-wide setting, not per product. | VERIFIED | S-LIG-03, S-LIG-06 |
| Limitations | No documented fiscal document support for Chile or Mexico in the X-Series help center pages opened. | UNCONFIRMED | S-LIG-08 |

### 1.2 Offline detail: offline sales versus offline fiscal issuance

| Aspect | Statement | Tag | Sources |
|---|---|---|---|
| Positioning | Offline mode is a backup option when the internet drops, "not intended as a full offline sales solution". The POS switches automatically. | VERIFIED | S-LIG-03 |
| Preconditions | Retail POS does not work offline if the first sync was never completed or the user was not logged in before the connection dropped. | VERIFIED | S-LIG-03 |
| Computer (browser) scope | Only the Sales and Status pages are available. Allowed: new cash sales, new customers, new products, park sales, cancel sales. Not allowed: edit existing customers, gift card sell or redeem, loyalty redemption, view stock levels. No search by product or customer name. Products by barcode scanner or typed SKU, customers by customer code. Hotkey layouts keep working. | VERIFIED | S-LIG-03 |
| iPad scope | Only the Sell screen. Also allowed: quotes, services, items marked for fulfilment or reservation, sales on account. Products and customers are stored locally so normal lookup works. | VERIFIED | S-LIG-03 |
| Where offline sales live | On a computer, completed offline sales are stored in the browser until synced. A "Reset data" action discards unsynced sales and the local copy. | VERIFIED | S-LIG-03 |
| Sync behaviour | Connectivity check every 2 minutes. Sales sync automatically after reconnection, normally within minutes. Failed sales are listed under Status with "Retry errored sales" or "Resync these sales". A JSON export of errored sales can be sent to support. Idempotency or duplicate-prevention mechanism is not described. | VERIFIED | S-LIG-03 |
| Idempotency and conflict rules | Not described in the opened pages. | UNCONFIRMED | S-LIG-03 |
| Offline card payments | Normal integrated payments do not work offline. Only Lightspeed Payments with a WisePOS E smart terminal, if enabled in advance, with per-transaction and total limits; merchant accepts liability for declined or expired offline payments; payments are authorized only after reconnection ("Offline declined" status). These payments are not linked to a sale record and do not affect inventory. Regions listed: UK/Europe, Canada, United States, Australia. | VERIFIED | S-LIG-04 |
| Offline fiscal issuance | No fiscal document concept appears in the offline documentation. Offline fiscal issuance (folios, stamping) is therefore not addressed. | UNCONFIRMED | S-LIG-03, S-LIG-04 |
| Mexico marketing | The Mexico page says the product generates CFDI invoices automatically at the time of sale and global invoices and credit notes. It does not say whether this works offline. | CLAIMED | S-LIG-11 |

### 1.3 Supermarket checkout fit

| Item | Statement | Tag | Sources |
|---|---|---|---|
| Scan workflow | Scan or type SKU, press Enter to add. Same flow offline. Sell screen with hotkeys and quick keys. | VERIFIED | S-LIG-03, S-LIG-06 |
| Weighted and variable-weight items | Embedded weight or price barcodes: prefix "2" (YY must be 20, 02 or 2), five-digit item code, five-digit data (price divided by 100, weight divided by 1000), check digit. UPC-A and EAN-13 only. Enabled per store, not per product. Cannot update scale prices from the POS, but the API can be used to build that. | VERIFIED | S-LIG-06 |
| Weighted by hand | Sell a weighed product by editing the quantity to the scale reading. | VERIFIED | S-LIG-05 |
| Scale integration | Help says scanning is not compatible with scales at the point of sale. A linked help article titled (in Dutch) "Can I connect Retail POS to my scale?" is referenced but was not opened. | VERIFIED | S-LIG-06, S-LIG-05 |
| Multiple barcodes per item | Yes, typed barcodes (SKU, Custom, EAN, ISBN, ITF, UPC, JAN). EAN-8, UPC-E, GS1-128 and GS1 DataBar are not listed. Leading zeros must be preserved exactly. | VERIFIED | S-LIG-06 |
| Units, presentations, packs, fractions | Not documented as a feature. The weighted-product article uses a "1 kg" product sold at fractional quantity, and stock is ordered as multiples of that unit (10 kg = quantity 10). Box and pack conversion to a base unit is not described. | VERIFIED | S-LIG-05 |
| Units, presentations, packs, fractions (conversion model) | A real UoM conversion table (box = 12, pack = 6, unit = 250 g from kg stock) is not documented in opened pages. | UNCONFIRMED | S-LIG-05, S-LIG-08 |
| Keyboard-first | Hotkeys and Enter-to-add are documented. A full keyboard-only cashier flow is not documented. | UNCONFIRMED | S-LIG-03 |
| Suspend and recall | Parking a sale is documented (Getting started FAQ: "parking a sale"); parked and open sales appear in sales history. | VERIFIED | S-LIG-08 |
| Till open, close, reconciliation | Cash float on opening, cash in, cash out, petty cash, register closure to tally end-of-day totals. Cash Management must be enabled for all registers or tills do not prompt on opening. | VERIFIED | S-LIG-08, S-LIG-03 |

### 1.4 Product master and pricing model

| Item | Statement | Tag | Sources |
|---|---|---|---|
| Product, variant, composite | Standard product, product with variants (variant attributes), composite product. | VERIFIED | S-LIG-08 |
| Presentation and UoM | No separate presentation or unit-of-measure entity in opened pages. Weighted products set a price per unit of measure on a product. | UNCONFIRMED | S-LIG-05 |
| Per-store pricing | Price Books can be limited to chosen outlets and customer groups with dates. Promotions are the preferred feature for rule-based discounts. The API payload shows a "BASE" price book of type "General Price Book (All Products)". Price Books are static: a base price change needs explicit Price Book edits. | VERIFIED | S-LIG-07 |
| Per-store tax | Default tax per outlet, override per product. | VERIFIED | S-LIG-09 |
| Tiered and volume pricing | Several Price Book Products for the same product with different min_units and max_units. | VERIFIED | S-LIG-07 |
| Fractional conversion (butter 250 g from kg stock) | Sell by weight at fractional quantity is documented. A 250 g presentation linked to kg stock is not documented. | UNCONFIRMED | S-LIG-05 |
| Bulk import | CSV, XLSX, XLS import; extra barcode columns by type. | VERIFIED | S-LIG-06 |

### 1.5 Multi-tenant, multi-store, multi-terminal

| Item | Statement | Tag | Sources |
|---|---|---|---|
| Account | One account per retailer, reached by store URL, with users, MFA and a user-switching security feature. API payloads carry a retailer_id. | VERIFIED | S-LIG-08, S-LIG-07 |
| Store | Outlet. Per outlet: default tax, currency, price display, time zone, address, Price Books, stock. | VERIFIED | S-LIG-07, S-LIG-09 |
| Terminal | Register under an outlet. Cash management per register. | VERIFIED | S-LIG-03, S-LIG-08 |
| Configurable per level | Account-level: store name, URL, default currency, time zone, tax settings, SKU generation. Setup page states "default currency" at store level while the API sample shows currency on the outlet. Which one wins is not stated. | UNCONFIRMED | S-LIG-08, S-LIG-07 |
| Roles | Custom User Roles and SSO are pricing-page rows. | VERIFIED | S-LIG-02 |

### 1.6 Fiscal support

| Country | Statement | Tag | Sources |
|---|---|---|---|
| Chile (boleta, factura, nota de crédito via SII) | The Lightspeed Mexico landing page lists Chile among its countries. No SII document support is stated in any page opened. | UNCONFIRMED | S-LIG-10, S-LIG-08 |
| Mexico (CFDI) | Mexico marketing page says: automatic CFDI per SAT specifications, catalogs of products/units/payment forms/CFDI use, customer self-invoicing portal, CFDI storage portal, invoice at time of sale, automatic global invoice and credit notes. No technical documentation found for it. Could relate to a partner or legacy product. | CLAIMED | S-LIG-11 |
| Mexico (X-Series docs) | No CFDI, PAC or SAT mention in X-Series help center pages opened. | UNCONFIRMED | S-LIG-08, S-LIG-09 |

### 1.7 Evidence counts (Lightspeed)

VERIFIED 40, CLAIMED 7, UNCONFIRMED 14 (total 61). See section 9 for the combined table.


## 2. Oracle MICROS (prefix S-MIC)

Retail versus restaurant split (important): the opened sources show two different product families under the Oracle brand.

| Product | Segment | Evidence |
|---|---|---|
| Oracle Retail Xstore Point of Service (with Xstore Office as the central console) | Retail. Documentation lives under docs.oracle.com "industries/retail". | VERIFIED (S-MIC-02, S-MIC-04) |
| Oracle MICROS Simphony (Oracle Hospitality Simphony) | Restaurants and hospitality (hotel PMS interface, kitchen display, table management). Oracle marketing also lists retail stores, but the technical introduction I opened covers hospitality peripherals only. | VERIFIED for the hospitality scope (S-MIC-06), CLAIMED for retail (S-MIC-07) |
| MICROS Retail (older line) and Oracle Retail Point-of-Service (Java POS) | Retail. Not assessed beyond appearing in search results. | UNCONFIRMED |

For a supermarket checkout comparison, Xstore is the relevant product. Simphony is covered for offline architecture reference.

### 2.1 Matrix fields (16)

| Field | Statement | Tag | Sources |
|---|---|---|---|
| Name | Oracle Retail Xstore Point of Service (retail), Oracle Retail Xstore Office (central management), Oracle MICROS Simphony (restaurant and hospitality). | VERIFIED | S-MIC-02, S-MIC-04, S-MIC-06 |
| Target market | Xstore: store operations and associate workflows (sales, returns, web orders, tills, inventory, time and attendance), fashion-oriented engagement features. Simphony: single-property to multi-property enterprise hospitality. | VERIFIED | S-MIC-02, S-MIC-06 |
| Target market | Marketing claims 180+ countries and a 40-year tradition. | CLAIMED | S-MIC-07 |
| Commercial model | Not public in opened pages. No plans, prices or billing periods found. Oracle pages say "get a free consultation". Marketing mentions a "$1 POS hardware" offer for Simphony restaurant hardware without scope or conditions. | UNCONFIRMED | S-MIC-07 |
| Offline capability | Xstore: manual basic sales and returns entered when all mobile servers are offline; feature matrix lists offline sales for Tablet and Handheld only. Simphony: Yellow and Red offline modes with local cache and replay. Details in 2.2. | VERIFIED | S-MIC-01, S-MIC-02, S-MIC-05 |
| Inventory | Xstore feature matrix lists Inventory Replenishment, Location Based Inventory, Physical/Cycle/Supply Counts, Receiving and Shipping on all five device types, and an inventory locator in the sale. | VERIFIED | S-MIC-02 |
| Products | Xstore items: scan or key item ID or UPC, Quick Pick, Item Lookup; style items with size, colour and width dimensions; kits with components; attached items; serialized items. | VERIFIED | S-MIC-03 |
| Prices | Xstore: price adjustments, item price change at sale, discounts, price overrides. A separate "Deal Pricing Guide" is referenced but sits on My Oracle Support (login), not opened. | VERIFIED | S-MIC-02, S-MIC-01 |
| Prices | Per-store price lists or store-specific pricing rules. | UNCONFIRMED | S-MIC-02 |
| Branches | Xstore Office is a central web console for data, configuration and deployments, with granular security and alerts for managing multiple installations. Simphony is configured through the Enterprise Management Console for enterprise, properties, revenue centers and zones. | VERIFIED | S-MIC-04, S-MIC-06 |
| Terminals | Xstore device types: Classic, Desktop, Thin Client (Windows and Linux), Tablet and Handheld (iOS, Android, Windows). Simphony: workstations under a property. | VERIFIED | S-MIC-02, S-MIC-06 |
| Tax documents | Xstore has "Country Packs" (feature row "Global Country Packs" on all five device types). Release notes in the opened page name Country Pack Brazil (tax enhancements), Country Pack France (NF525 fiscal version, tax-free shopping, fashion recycle ID) and an e-invoicing payload that exports PEPPOL IDs. | VERIFIED | S-MIC-02, S-MIC-04 |
| Tax documents | Marketing says Simphony has "localized fiscal, lingual and tax customs". | CLAIMED | S-MIC-07 |
| Integrations | Xstore: Oracle Retail Customer Engagement, Order Broker, Oracle Retail Omnichannel web services. Simphony: credit card drivers, loyalty and gift card interfaces, reporting and analytics, OPERA 5 hotel PMS. | VERIFIED | S-MIC-02, S-MIC-04, S-MIC-06 |
| Hardware | Xstore: barcode scanners (camera scanning on tablet), RFID scanner integration (Zebra DS9808-R), service and self-service scales that print encoded weight labels, networked cash drawers. Simphony: cash drawers, magnetic stripe readers, barcode readers, printers, kitchen display systems. | VERIFIED | S-MIC-02, S-MIC-03, S-MIC-06 |
| Apps | Xstore Classic, Desktop, Thin Client, Tablet, Handheld clients. | VERIFIED | S-MIC-02 |
| Reports | Xstore lists analytical reporting among its maintenance functions. Report catalogue and content were not opened. Simphony offline reports are limited (see 2.2). | VERIFIED | S-MIC-02, S-MIC-05 |
| Differentiators | Enterprise scale, global country packs, central console, deployment variety (Classic to handheld). Vendor words: stable, secure, 180+ countries. | CLAIMED | S-MIC-07 |
| Limitations | Pricing not public. Key implementation, security, technical and deal-pricing guides require My Oracle Support login. Offline sales matrix lists only Tablet and Handheld. No Chile or Mexico country pack was found in the opened pages. | UNCONFIRMED | S-MIC-02, S-MIC-04 |

### 2.2 Offline detail: offline sales versus offline fiscal issuance

| Aspect | Statement | Tag | Sources |
|---|---|---|---|
| Xstore trigger | An "Offline Transactions" button appears when all mobile servers in the configured list are offline, if the system is configured to allow offline transactions. | VERIFIED | S-MIC-01 |
| Xstore scope | Basic sales and returns entered manually: scan or key items, change price, choose from a limited set of tenders (not all tender types), email for receipt. Returns need the original ticket ID, date, store ID and register ID, and manual item entry. | VERIFIED | S-MIC-01 |
| Xstore receipt | On save a UUID QR code is printed. The customer photographs it and can use it to return items or get a receipt when the store is online again. | VERIFIED | S-MIC-01 |
| Xstore review | All offline transactions must be reviewed and approved or rejected before the store can close. | VERIFIED | S-MIC-01 |
| Xstore reconnect | After each transaction a system check tests whether the configured server is back. If another server is online the device goes to Change Server and offline mode is disabled. | VERIFIED | S-MIC-01 |
| Xstore device coverage | Feature matrix: Offline Sales Transactions available for Tablet and Handheld only; Offline Transaction Review listed for Desktop and Tablet; Print Offline Transaction Receipt listed for Desktop, Thin Client, Tablet, Handheld. Offline behaviour of Xstore Classic, Desktop and Thin Client beyond the matrix is not described in opened pages. | VERIFIED | S-MIC-02 |
| Xstore Classic, Desktop, Thin Client full offline | Whether those clients keep selling with a local store server is not documented in opened pages. | UNCONFIRMED | S-MIC-02 |
| Simphony yellow mode | Workstation lost contact with the central database but can reach other workstations and services. Transactions and timekeeping go to an Offline Cache. | VERIFIED | S-MIC-05 |
| Simphony red mode | Workstation has no network. All transaction and timekeeping data are stored in its local DataStore. | VERIFIED | S-MIC-05 |
| Simphony replay | On reconnection the workstation replays transactions to the central database automatically and stays "offline" until the replay queue is empty, then returns online automatically or after confirmation. | VERIFIED | S-MIC-05 |
| Simphony reporting limit | Offline financial reports omit returns, void total, training total, checks carried over, checks begun, checks paid, checks outstanding, error corrections and total net sales. | VERIFIED | S-MIC-05 |
| Offline fiscal issuance (Chile or Mexico) | Not described for Xstore or Simphony in opened pages. | UNCONFIRMED | S-MIC-01, S-MIC-05 |
| Version note | The Simphony offline page is from the 18.2 documentation set; current behaviour may differ. | UNCONFIRMED | S-MIC-05 |

### 2.3 Supermarket checkout fit (Xstore)

| Item | Statement | Tag | Sources |
|---|---|---|---|
| Scan workflow | Scan, key item ID or UPC and press Enter, Quick Pick, Item Lookup. | VERIFIED | S-MIC-03 |
| Weighted and variable-weight | Weight-in-barcode: example prefix 21 with item number and weight in grams, price = item price x weight. Quantity-in-barcode (example prefix 25) and price-in-barcode (example prefix 22). The examples are shown, whether prefixes are configurable is not stated. | VERIFIED | S-MIC-03 |
| GS1 | Manual GS1 entry by application identifier (example AI 01) when a barcode cannot be scanned. | VERIFIED | S-MIC-03 |
| Multiple barcodes per item | Not described in opened pages. | UNCONFIRMED | S-MIC-03 |
| Units, presentations, packs, fractions | Not described in opened pages. Kits and attached items exist, but they are bundles, not UoM conversion. | UNCONFIRMED | S-MIC-03 |
| Keyboard-first | Not described. | UNCONFIRMED | S-MIC-03 |
| Suspend and recall | Feature row "Sale Suspend/Resume Transaction" is available on all five device types. | VERIFIED | S-MIC-02 |
| Till open, close, reconciliation | Feature rows: Count Till, Till Accountability, Till Audit, Cash Pickup, Cash Transfer, Change Float, Mid-day Deposit, Paid In / Paid Out, Print Till Summary Receipt, Tender Exchange, Foreign Currency Maintenance, start and end of day. | VERIFIED | S-MIC-02 |

### 2.4 Product master and pricing model

| Item | Statement | Tag | Sources |
|---|---|---|---|
| Product, variant | Style items with dimensions (size, colour, width), kits, attached items, serialized items. | VERIFIED | S-MIC-03 |
| Presentation and UoM | Not described in opened pages. | UNCONFIRMED | S-MIC-03 |
| Per-store pricing | Not described in opened pages. Central management of data and configuration exists in Xstore Office. | UNCONFIRMED | S-MIC-04 |
| Fractional conversion (butter 250 g) | Not described. Weight-based barcode pricing exists. | UNCONFIRMED | S-MIC-03 |

### 2.5 Multi-tenant, multi-store, multi-terminal

| Item | Statement | Tag | Sources |
|---|---|---|---|
| Xstore model | Central Xstore Office manages many installations; stores run Xstore POS on mixed device types; mobile servers are selected by device configuration. A multi-tenant SaaS account model is not described. | VERIFIED | S-MIC-04, S-MIC-01 |
| Simphony model | Enterprise, then property, then revenue center, then zone, configured in the Enterprise Management Console. Can be hosted in Oracle Cloud, self-hosted at multiple properties or in the customer's data centre. | VERIFIED | S-MIC-06 |
| Per-level configuration | Xstore: all menus are configurable per store settings, per the user guide intro. | VERIFIED | S-MIC-02 |

### 2.6 Fiscal support

| Country | Statement | Tag | Sources |
|---|---|---|---|
| Chile (SII) | No Chile country pack or SII document support found in opened Oracle POS pages. | UNCONFIRMED | S-MIC-04, S-MIC-02 |
| Mexico (CFDI) | No Mexico country pack or CFDI support found in opened Oracle POS pages. Oracle's NetSuite and ERP product lines have Mexico e-invoicing guides (seen only as search results, not opened), which are not POS. | UNCONFIRMED | S-MIC-04 |
| General | Xstore documents country-specific compliance as "Country Packs" with Brazil and France named. That is the design precedent for per-country configuration. | VERIFIED | S-MIC-02, S-MIC-04 |

### 2.7 Evidence counts (Oracle MICROS)

VERIFIED 33, CLAIMED 3, UNCONFIRMED 15 (total 51). See section 9 for the combined table.

## 3. NCR Voyix (prefix S-NCR)

Retail versus restaurant split: NCR Voyix markets both retail applications and restaurant applications. In the pages I could open, retail is "Voyix POS" (grocery, convenience and fuel, department and specialty) and the grocery industry page. Restaurant (Aloha) pages and retail technical documentation (Advanced Store) did not open. Access was blocked by a TLS certificate error on onlinehelp.ncrvoyix.com and an empty extraction on developer.ncrvoyix.com after a redirect from docs.ncr.com. Everything below that depends on technical docs is therefore UNCONFIRMED. This is a limitation of this research run.

### 3.1 Matrix fields (16)

| Field | Statement | Tag | Sources |
|---|---|---|---|
| Name | Voyix POS (retail). Other NCR Voyix lines named in search results only: Advanced Store (retail POS for large general merchandise retailers) and Aloha (restaurant). Seen only as search results, pages not opened. | UNCONFIRMED | S-NCR-02 |
| Name | Voyix POS page is titled "Voyix POS: Retail POS System" and covers grocery, convenience and fuel, and specialty retail. | CLAIMED | S-NCR-02 |
| Target market | Grocery, pharmacy, mass merchandise, convenience and fuel, department and specialty retail; "independent retailers to large retail chains". | CLAIMED | S-NCR-01, S-NCR-02 |
| Commercial model | Not public. Pages only offer "Get in touch". No plans or prices. | UNCONFIRMED | S-NCR-01, S-NCR-02 |
| Offline capability | Marketing says Voyix POS for Convenience & Fuel "runs resiliently at the edge, enabling transactions to continue even during network outages". No technical documentation reached. | CLAIMED | S-NCR-02 |
| Inventory | Checkout connects with back-office inventory, pricing, promotions and fulfilment. | CLAIMED | S-NCR-02 |
| Products | Not documented in opened pages. | UNCONFIRMED | S-NCR-02 |
| Prices | "Integrated promotions and pricing engine" executes complex grocery promotions at the POS. | CLAIMED | S-NCR-02 |
| Branches | "Centralized configuration, timely updates and rollback" across lanes and stores. | CLAIMED | S-NCR-02 |
| Terminals | Staffed lanes, self-checkout, mobile shopping and online checkout. | CLAIMED | S-NCR-01, S-NCR-02 |
| Tax documents | Not documented in opened pages for any country. | UNCONFIRMED | S-NCR-01, S-NCR-02 |
| Integrations | "Open platform" and "open platform services", loyalty, digital receipts. | CLAIMED | S-NCR-01, S-NCR-02 |
| Hardware | Own POS hardware portfolio including terminals, scanners and peripherals; scale integration for grocery. | CLAIMED | S-NCR-02 |
| Apps | Voyix Self-Checkout, Digital Commerce, Mobile Shopper, Connected Associate, Digital Receipts. | CLAIMED | S-NCR-02 |
| Reports | Real-time data and AI-driven insights. | CLAIMED | S-NCR-01 |
| Differentiators | Microservices, cloud-to-edge architecture, produce recognition and scale integration, high-volume grocery lanes. | CLAIMED | S-NCR-02 |
| Limitations | Not stated by vendor. Public documentation gap (see Method). | UNCONFIRMED | S-NCR-02 |

### 3.2 Offline detail: offline sales versus offline fiscal issuance

| Aspect | Statement | Tag | Sources |
|---|---|---|---|
| Offline sales | Marketing for the Convenience & Fuel variant claims transactions continue during network outages. No mode, scope or limit is stated. | CLAIMED | S-NCR-02 |
| Sync behaviour | Not documented in opened pages. A NCR Voyix Loyalty page titled "Offline Capability" exists in search results but did not open. | UNCONFIRMED | (unreachable U-04) |
| Offline fiscal issuance | Not documented. | UNCONFIRMED | S-NCR-01, S-NCR-02 |

### 3.3 Supermarket checkout fit

| Item | Statement | Tag | Sources |
|---|---|---|---|
| Scan workflow | Marketing: fast, consistent checkout, "high-speed lanes". No workflow detail. | CLAIMED | S-NCR-01 |
| Weighted and variable-weight | Marketing: "produce recognition and scale integration". No barcode formats described. | CLAIMED | S-NCR-02 |
| Multiple barcodes per item | Not documented. | UNCONFIRMED | S-NCR-02 |
| Units, presentations, packs, fractions | Not documented. | UNCONFIRMED | S-NCR-02 |
| Keyboard-first | Not documented. | UNCONFIRMED | S-NCR-02 |
| Suspend and recall | Not documented. | UNCONFIRMED | S-NCR-02 |
| Till open, close, reconciliation | Not documented. | UNCONFIRMED | S-NCR-02 |

### 3.4 Product master and pricing model

| Item | Statement | Tag | Sources |
|---|---|---|---|
| Product, variant, presentation, UoM | Not documented. | UNCONFIRMED | S-NCR-02 |
| Per-store pricing | Marketing mentions a "single source of truth for pricing, assortment, labor, and financials". | CLAIMED | S-NCR-01 |
| Fractional conversion | Not documented. | UNCONFIRMED | S-NCR-02 |

### 3.5 Multi-tenant, multi-store, multi-terminal

| Item | Statement | Tag | Sources |
|---|---|---|---|
| Model | Chain-oriented: centralized control across lanes and stores. Account and tenant model not described. | CLAIMED | S-NCR-01, S-NCR-02 |

### 3.6 Fiscal support

| Country | Statement | Tag | Sources |
|---|---|---|---|
| Chile (SII) | Not found. | UNCONFIRMED | S-NCR-01, S-NCR-02 |
| Mexico (CFDI) | Not found. Voyix POS marketing says it supports "different retail environments, formats, and regions". No country list. | UNCONFIRMED | S-NCR-02 |

### 3.7 Evidence counts (NCR Voyix)

VERIFIED 0, CLAIMED 17, UNCONFIRMED 16 (total 33). See section 9 for the combined table.


## 4. Chile regulatory (prefix S-SII): boleta electrónica, contingency, CAF

Scope: what the SII says about issuing boletas when the system or connection is down, and about CAF folios. Only SII pages that opened are cited. Resolution texts (Res. Ex. SII 74/2020 and its Anexo 1 technical instruction, Res. 53/2022, and CAF-related resolutions) were not opened, so deadlines and technical details that live only there are UNCONFIRMED.

### 4.1 Boleta electrónica basics

| Topic | Statement | Tag | Sources |
|---|---|---|---|
| Obligation | Electronic boleta of sales and services is mandatory by law from 2021: boletas only issue electronically; may be delivered printed or virtual. | VERIFIED | S-SII-18 |
| Start dates (submission) | The obligation to send boletas to the SII is mandatory from 2021-01-01 for taxpayers already enabled as electronic issuers and from 2021-03-01 for the rest. | VERIFIED | S-SII-07 |
| Start dates (Res. 74 requirements) | The news item on Res. 74 says its requirements apply from 2020-09-01 for electronic-invoice issuers and 2021-03-01 for the rest. | VERIFIED | S-SII-10 |
| Who can issue | Taxpayers must have started activities and be First Category taxpayers (Art. 20 Income Tax Law). Being enrolled in electronic invoicing is no longer required for boletas. | VERIFIED | S-SII-10, S-SII-16 |
| Issuing paths | (a) SII's free "Sistema de Emisión de Boletas Electrónicas" (web and e-Boleta mobile app). (b) Own or market software, which must pass an SII certification: test set, download boleta folios, send requested files, review, then a compliance declaration by the legal representative. | VERIFIED | S-SII-10, S-SII-16 |
| Content | Separate VAT amount and total shown; virtual representation is the general rule and the printed copy is optional in the resolution summary. A copy, printed or virtual, must be handed to the customer at each in-person sale. | VERIFIED | S-SII-10, S-SII-17 |
| Electronic stamp | The electronic stamp (timbre) on the boleta representation is optional; boletas without it are equally valid. | VERIFIED | S-SII-06 |
| Submission to SII | Every issued boleta must be sent to the SII in digital format per Anexo 1 of Res. 74/2020. The Res. 74 news summary says each boleta "must be sent electronically to the SII immediately" after generation. Exact timing rule and any modification by Law 21.256 are in the resolution (not opened). | VERIFIED | S-SII-07, S-SII-08, S-SII-10 |
| Submission timing detail | Maximum delay and sanction, and how it applies when the POS is offline. | UNCONFIRMED | S-SII-07 |
| Daily sales summary | From August 2022 (Res. 53/2022) the obligation to send the Resumen de Ventas Diarias is eliminated for all taxpayers; the sales ledger is fed from boletas received. A different FAQ entry seen only in search results (not opened) still described the summary as mandatory, so the SII site may be inconsistent. | VERIFIED | S-SII-09 |
| Market-software duty | Systems must be able to receive messaging from the SII and the taxpayer must keep signatories and software provider data current. | VERIFIED | S-SII-08 |

### 4.2 Contingency and offline rules

| Topic | Statement | Tag | Sources |
|---|---|---|---|
| Manual documents | A taxpayer authorized for boletas must issue all documentation electronically at the establishment, except in cases of "justified contingency" that prevent normal electronic issuance, where the boleta may be issued manually. The page does not define "justified contingency" beyond the power-outage FAQ below. | VERIFIED | S-SII-02 |
| Power outage and sporadic situations | If electronic boletas cannot be issued due to momentary power cuts, no power supply, blackouts and "other sporadic situations", issue one electronic boleta summarizing the total sales made during the contingency period once normal operation is restored. If the buyer wants a copy, ask for their data and issue it afterwards, separately from the summary boleta. | VERIFIED | S-SII-01 |
| Internet loss: SII app | The SII's own e-Boleta mobile app can issue both online and in cases of intermittent connection. If connection drops while using the app, issuing continues. | VERIFIED | S-SII-05 |
| Internet loss: SII web system | Issuing from the SII web requires an internet connection. | VERIFIED | S-SII-05 |
| Offline boletas without stamp | When the e-Boleta app has intermittent internet, the boleta is issued without electronic stamp. After reconnection, the boletas issued with stamp are visible in the daily sales summary. | VERIFIED | S-SII-06 |
| Offline folio ranges | The SII's boleta system downloads independent folio ranges so it can operate online and offline from the mobile app, "for which jumps may occur in the folios issued". Correlative folios are not required. This FAQ is about the SII's own system. Whether the same tolerance applies to third-party POS software is not stated. | VERIFIED | S-SII-03 |
| Third-party POS offline with no connection at all | Any SII page saying that a certified third-party POS may issue boletas offline against locally held folios, how long, and when it must be submitted. | UNCONFIRMED | (none found) |
| Factura contingency | For electronic invoices: after a contingency, issue all the invoices once the system recovers, stating the operation's original issue date. Paper documents, even pre-stamped, cannot be used. An "Offline" mode for DTE issuance is possible if the invoicing solution supports it; the SII's free system offers it for despatch guides only. | VERIFIED | S-SII-11 |

### 4.3 CAF (Código de Autorización de Folios) requirements

| Topic | Statement | Tag | Sources |
|---|---|---|---|
| What it is | Folios are requested on the SII website by the authorized signatory or "firmante". Quantity follows the taxpayer's request, not one-by-one automatic assignment. Authorization is delivered as an electronic file, the CAF. | VERIFIED | S-SII-04 |
| Custody | The taxpayer must keep the CAF in safe custody, preventing malicious use by third parties. | VERIFIED | S-SII-04 |
| Recovery | If the download fails, the taxpayer can request recovery of folios on the SII website. | VERIFIED | S-SII-04 |
| Unused folios | Folios that were not or will not be used must be annulled by the taxpayer. | VERIFIED | S-SII-04 |
| Validity | CAFs authorized from 2018-07-01 are valid six months from authorization date. CAFs authorized earlier were valid 18 months with a hard cap of 2018-12-31. The FAQ does not say which document types it covers. | VERIFIED | S-SII-14 |
| Expired CAF | The SII rejects, on reception, DTEs that use folios from an expired CAF. Unused folios from expired CAFs must be annulled. | VERIFIED | S-SII-15 |
| Old-CAF warning | For factura, liquidation invoice, purchase invoice, credit note and debit note, the SII issues a "reparo" when the CAF is older than 24 months at signature date. This sits awkwardly beside the six-month validity FAQ; the two pages are not reconciled in the opened text. | UNCONFIRMED | S-SII-12, S-SII-14 |
| Gaps | In the SII free invoicing system, skipped folios from failed issuance attempts are annulled automatically. Scope is that system only. | VERIFIED | S-SII-13 |
| Boleta CAF specifics | Whether CAFs are separate per document type and per establishment or point of sale; maximum range per request; whether a single CAF may be split across terminals; the SII's rules on signing boleta DTEs offline. These live in the resolutions and the SII "timbraje" pages, not opened. | UNCONFIRMED | (none found) |
| Terminal-level exclusivity | No SII page opened says folios must be unique per terminal, and none states an explicit duplicate-folio rule. The "two terminals never share a folio" rule in the brief is a design constraint, not an SII text I opened. | UNCONFIRMED | S-SII-03, S-SII-04 |

### 4.4 What the SII says about issuing when the system or connection is down (summary)

| Situation | Official position found | Tag | Sources |
|---|---|---|---|
| Power cut or similar sporadic cause | Issue one summary electronic boleta for the whole contingency after recovery. Individual copies later on request. | VERIFIED | S-SII-01 |
| "Justified contingency" generally | Manual boleta allowed, definition not on the page. | VERIFIED | S-SII-02 |
| Internet loss in SII's own mobile app | Keep issuing, boleta without stamp, folios from independently downloaded ranges, gaps tolerated. | VERIFIED | S-SII-05, S-SII-06, S-SII-03 |
| Internet loss with a certified third-party POS | No SII page found. | UNCONFIRMED | (none found) |
| Factura during contingency | Issue after recovery with original issue date; offline modes allowed only if the solution contemplates them. | VERIFIED | S-SII-11 |
| Immediate submission duty vs offline | Res. 74 news says send immediately. Reconciliation with offline operation not found. | UNCONFIRMED | S-SII-10 |

### 4.5 Evidence counts (Chile / SII)

VERIFIED 28, CLAIMED 0, UNCONFIRMED 7 (total 35). See section 9 for the combined table.

## 5. Mexico regulatory (prefix S-MEX): CFDI 4.0 basics for POS

Scope: official SAT pages that opened. The SAT's `omawww.sat.gob.mx` host (Anexo 20, global invoice guide, FAQ PDFs) was unreachable (timeouts), so many technical details live in sources I could not open. Where a statement depends on those, it is UNCONFIRMED.

### 5.1 CFDI basics, timbrado and PAC

| Topic | Statement | Tag | Sources |
|---|---|---|---|
| Current version | CFDI 4.0 is the only valid version since 2023-04-01. Seen only in a search-result snippet of an SAT Anexo 20 page that did not open. The opened SAT cancellation page uses 4.0-era reason codes and Odoo documentation describes CFDI 4.0 (see 5.4). | UNCONFIRMED | (unreachable U-09) |
| PAC role | A Proveedor Autorizado de Certificación (PAC) is a legal entity authorized by SAT to generate and process fiscal receipts electronically outside the issuer's tax address. It validates the XML against the technical standard, must send SAT a copy of each CFDI it validates, and after validation "timbra" (certifies) the file, which turns it into a valid digital invoice. | VERIFIED | S-MEX-01 |
| Free SAT service | SAT offers a free invoice generator; seen only in a page that returned 403. | UNCONFIRMED | (unreachable U-13) |
| Real-time stamping required? | No opened official SAT page states a rule that every sale must be stamped in real time. The opened global-invoice rule shows that ordinary public-in-general sales can be backed by a receipt from the point-of-sale system and rolled into a periodic CFDI (see 5.2). | UNCONFIRMED | S-MEX-04 |
| Freshness window at stamping | A PAC validates that the issue date in the CFDI is not older than 72 hours and uses local time of the issue place. Source is a PAC vendor page (third party). | CLAIMED | S-MEX-07 |
| Offline implication | Because a PAC must certify the XML, a named-customer CFDI cannot be completed with no connectivity. A POS can queue the invoice and stamp it when it reconnects, within the issue-date freshness window if that 72 h rule holds. | UNCONFIRMED | S-MEX-01, S-MEX-07 |
| Taxpayer-side prerequisites | Issuer needs digital seal certificate (CSD) registered in SAT's list of obligated taxpayers (LCO) before a PAC can certify. Seen only in SAT FAQ results that did not open. | UNCONFIRMED | (unreachable U-19) |

### 5.2 Global invoice for retail public sales ("factura global")

Source page title is "Regla 2.7.1.21" with URL slug 2.7.1.24 and cites RMF 2024. Rule numbers shift between years, so check the current RMF before relying on the number.

| Topic | Statement | Tag | Sources |
|---|---|---|---|
| Rule | Taxpayers may issue a daily, weekly or monthly CFDI listing the amounts of each operation with the general public in the period and the folio or operation number of the receipts issued, using the generic RFC. Bimonthly applies to taxpayers formerly in the RIF regime. Persons in the Simplified Trust Regime include only the total amount of the period. | VERIFIED | S-MEX-04 |
| Generic RFC | The generic RFC key is defined in rule 2.7.1.23 (text not opened). Values like XAXX010101000 for public in general are given by third parties. | UNCONFIRMED | S-MEX-04 |
| Receipts for public-in-general sales | Must satisfy art. 29-A CFF items I and III, total value, quantity and class of goods or service description, and when applicable machine/system registration number and fiscal logo. | VERIFIED | S-MEX-04 |
| Allowed forms of public receipt | (I) printed originals and copies with pre-printed consecutive folio; (II) cash-register audit records with consecutive order and daily total reviewed and signed; (III) receipts issued by electronic registering equipment that has an electronic accounting register of daily value and taxes, a device accumulating daily values, authority access to the device data, capacity to issue the required receipts and automatic end-of-day accounting entries and a daily global report. | VERIFIED | S-MEX-04 |
| Delivery deadline | The CFDI may be sent to SAT or to the PCCFDI no later than 24 hours after the close of operations of the day, week, month or bimester. | VERIFIED | S-MEX-04 |
| Tax breakdown | In global CFDIs, the IVA and IEPS amounts must be separated. | VERIFIED | S-MEX-04 |
| Small amounts | If the buyer does not ask for a receipt, the issuer is not obliged to issue one for public-in-general operations below MXN 100.00. | VERIFIED | S-MEX-04 |
| Deferred payments | Rules for operations paid in parts or deferred: accrual-basis taxpayers reflect the full operation in the corresponding global invoice, cash-basis taxpayers reflect only amounts received. | VERIFIED | S-MEX-04 |
| Exclusions | The facility does not apply to taxpayers in rule 2.6.1.2, and fuel stations using SAT-authorized electronic wallets follow rule 3.3.1.7. | VERIFIED | S-MEX-04 |
| CFDI 4.0 global invoice fields | CFDI 4.0 global invoice has a specific guide ("Guía de llenado del CFDI global 4.0"); content not opened. Odoo documentation describes the generic customer, usage S01 and the global invoice flow (see 5.4). | UNCONFIRMED | (unreachable U-08) |

### 5.3 Cancellation and IVA

| Topic | Statement | Tag | Sources |
|---|---|---|---|
| Cancellation reasons | Four codes: 01 issued with errors, with related document; 02 issued with errors, without relation; 03 operation not carried out; 04 nominative operation related to a global invoice. | VERIFIED | S-MEX-02 |
| Substitution | Substitution requires code 01 and the folio fiscal of the replacing document. | VERIFIED | S-MEX-02 |
| Receiver acceptance | When acceptance is required the receiver is notified in the Buzón Tributario and has three business days to accept or reject; silence counts as acceptance and the invoice is cancelled ("positiva ficta"). When acceptance is not required, cancellation is immediate. | VERIFIED | S-MEX-02 |
| Where | Cancellation requests are made through the SAT portal or through a PAC; a PAC can do it in bulk. | VERIFIED | S-MEX-02 |
| No-acceptance cases | A list of CFDI that do not need receiver acceptance includes: payroll, egreso, traslado, retentions, CFDI issued by federal entities, CFDI to RIF taxpayers, those cancelled within the next business day after issue, operations with public in general, CFDI received by foreign residents, acquirer and primary-sector cases, and financial-system CFDI. The page also lists a CFDI "for a total value of $1,000.00", but the qualifier (above or below) was lost in extraction. | UNCONFIRMED | S-MEX-03 |
| Legal basis cited | Art. 29-A CFF and RMF 2024 rules 2.7.1.34, 2.7.1.35, 2.7.1.47, 3.13.33. | VERIFIED | S-MEX-02 |
| IVA general rate | Art. 1 of the IVA Law: 16% applied to the values in the Law, IVA is never part of those values, it is charged expressly and separately to buyers. | VERIFIED | S-MEX-05 |
| IVA 0%, exempt, northern border 8% | Existence of 0% and exempt acts, and a 50% credit for the northern border region giving 8%, appear in SAT search-result snippets only. | UNCONFIRMED | (unreachable U-18) |
| Price display | Art. 1 says IVA is charged separately; it does not state whether shelf prices must be tax inclusive. Retail practice (inclusive prices with IVA broken out on receipt) not confirmed by an opened SAT page. | UNCONFIRMED | S-MEX-05 |
| Currency | Odoo's Mexico localization docs say MXN is the main currency, mandatory for all Mexican companies, and invoices in other currencies are possible. This is a vendor statement about the law, not an SAT page. | CLAIMED | S-MEX-06 |
| Rounding | SAT rounding rules for CFDI amounts and decimals were not found in any opened page. | UNCONFIRMED | (none found) |

### 5.4 Who supports CFDI at the POS (competitors and notable POS vendors in Mexico)

| Vendor / product | CFDI at POS evidence | Tag | Sources |
|---|---|---|---|
| Lightspeed (Mexico marketing) | Claims automatic CFDI, global invoice and credit notes, self-invoicing portal. No technical doc. | CLAIMED | S-LIG-11 |
| Lightspeed Retail (X-Series help center) | No CFDI mention in opened pages. | UNCONFIRMED | S-LIG-08 |
| Oracle Xstore | Country packs documented for Brazil and France in the opened release notes; no Mexico pack found. | UNCONFIRMED | S-MIC-04 |
| Oracle MICROS Simphony | No CFDI doc found in opened pages. | UNCONFIRMED | S-MIC-06, S-MIC-07 |
| NCR Voyix | Nothing found. | UNCONFIRMED | S-NCR-01, S-NCR-02 |
| Odoo (notable vendor, added by analyst, not in brief group C) | Official docs list a Mexican localization with the module "Mexican Localization for the Point of Sale" (l10n_mx_edi_pos), CFDI 4.0 fields, a PAC-based signing flow, "CFDI to public" invoices to a generic customer with usage S01, global invoice, cancellation reasons 01 to 04 with receiver acceptance (up to 72 hours in practice), and MXN as main currency. | VERIFIED | S-MEX-06 |
| Other Mexico POS vendors | No other vendor documentation was opened. | UNCONFIRMED | (none) |

### 5.5 Evidence counts (Mexico / SAT)

VERIFIED 16, CLAIMED 3, UNCONFIRMED 16 (total 35). See section 9 for the combined table.

## 6. Per-country configurable dimensions this implies

This section is a design inference from the tagged evidence above, not a factual claim about any vendor or regulator. Rows are not counted in the evidence totals. Chile and Mexico are given as example profiles only (Q5: Chile first, Mexico likely second).

| Dimension | What must be configurable per country (or per legal entity) | Chile profile example | Mexico profile example | Evidence basis |
|---|---|---|---|---|
| Tax documents | Catalogue of document types the POS can issue, which are mandatory, which are summarizing (global/period) versus per transaction, their issue and submission timing, and whether a type can be queued offline. | Boleta, factura, nota de crédito; summary boleta after a contingency. | CFDI de ingreso, egreso, global CFDI, cancellation reasons. | S-SII-01, S-SII-11, S-MEX-04, S-MEX-02 |
| Document lifecycle | Issue, stamp or certify, submit, cancel or correct, with who performs each step (taxpayer system, SII or SAT portal, PAC). Per-country state machines differ. | Submit to SII immediately per Res. 74 summary; no PAC. | PAC certifies, SAT receives a copy; cancellation request with receiver acceptance. | S-SII-10, S-MEX-01, S-MEX-02 |
| Numbering authority | Who allocates numbers, in what form, validity and exhaustion rules, whether the authority tolerates gaps, whether numbers are issued centrally or locally. | CAF folio ranges per document type from the SII, expiry, annulment of unused folios; gaps tolerated in SII's own system. | UUID/folio fiscal assigned by the PAC at stamping; local series are an issuer choice (not confirmed in opened pages). | S-SII-04, S-SII-14, S-SII-03, S-MEX-01 |
| Taxes | Tax types, rates, effective dates, inclusive or exclusive display, separate tax lines on receipts, exemptions, per-product and per-store overrides. | VAT amount shown separately on the boleta. | IVA 16% general rate; 0%, exempt and border rate unconfirmed; IVA and IEPS separated in global CFDI. | S-SII-10, S-MEX-05, S-MEX-04 |
| Currency | Base currency, minor unit digits, optional foreign currency, exchange-rate source. | Chilean peso. Decimal handling not confirmed in opened SII pages. | MXN primary, foreign currency invoices possible. | S-MEX-06 |
| Rounding | Rounding point (line, tax line, document), rounding method, cash rounding for coins, and whether the fiscal document must equal the displayed total. | Not found in opened pages. | Not found in opened pages. | UNCONFIRMED |
| Fiscal rules | Thresholds under which a document is optional, offline or contingency policy, mandatory customer data, retention periods, receipt copy duty, electronic stamp optionality. | Copy to customer at each in-person sale; stamp optional on boleta representation. | No document below MXN 100 if not requested (public in general); 24 h to send the global CFDI after period close. | S-SII-17, S-SII-06, S-MEX-04 |
| Customer identification | Required customer fields per document type, generic customer identifiers for anonymous sales. | Name and details requested only for later copies in contingency. | Generic public-in-general customer for global invoice. | S-SII-01, S-MEX-04 |
| Certification and credentials | Per-tenant or per-legal-entity digital certificates, signatory authorization, software certification status, PAC or authority credentials. | Digital certificate for the legal representative, SII certification of own software. | CSD and PAC account. | S-SII-16, S-SII-08, S-MEX-01 |
| Offline and contingency policy | What can be sold, what can be issued, what must wait, maximum offline duration, and what summary documents to issue afterwards. | Summary boleta for the contingency; manual boleta in justified contingency. | Queue named-customer CFDI for stamping; public sales go to global CFDI. | S-SII-01, S-SII-02, S-MEX-04 |
| Calendar and time | Time zone per store and tax-calendar rules for deadlines, since issue-date windows use local time. | Not confirmed. | Local-time issue date and PAC freshness check (claimed). | S-MEX-07 |
| Legal entity versus tenant | A tenant may own several legal entities in several countries. Document series, certificates and CAF must be bound to the legal entity and establishment, not the tenant. | Establishment ("sucursal") scope of CAF is unconfirmed. | Issue place (postal code) scope. | S-SII-02, S-MEX-07 |
| Language and receipt layout | Mandatory receipt texts, QR or stamp content, language. | PDF417 stamp optional on boleta. | CFDI representation requirements not opened. | S-SII-06 |

Mapping to the brief's wording: tax documents, taxes, currency, rounding, fiscal rules and numbering authority are the six dimensions the user listed in Q5. Customer identification, certification credentials, offline policy, calendar and legal-entity binding are added because the evidence above shows they differ by country.


## 7. Sources

All pages were opened with `web_fetch` on 2026-12-01 and returned content. "Third party" means not the vendor or regulator.

| Id | Vendor | Page title | Full URL | Access date | Source type | Page language |
|---|---|---|---|---|---|---|
| S-LIG-01 | Lightspeed | Retail POS System - Point of Sale Software | https://www.lightspeedhq.com/pos/retail/ | 2026-12-01 | marketing | en |
| S-LIG-02 | Lightspeed | POS System Price for Retail - Lightspeed Commerce | https://www.lightspeedhq.com/pos/retail/pricing/ | 2026-12-01 | pricing page (amounts not in extracted text) | en |
| S-LIG-03 | Lightspeed | Verkopen in offline modus (Retail X-Series help center) | https://x-series-support.lightspeedhq.com/hc/nl/articles/25534272395163-Verkopen-in-offline-modus | 2026-12-01 | official docs (help center); not re-verified, manual browser check needed | nl |
| S-LIG-04 | Lightspeed | Processing payments in standalone and offline mode | https://x-series-support.lightspeedhq.com/hc/en-us/articles/25534087398171-Processing-payments-in-standalone-and-offline-mode | 2026-12-01 | official docs (help center) | en |
| S-LIG-05 | Lightspeed | Gewogen producten maken en verkopen in Retail POS (X-Series) | https://x-series-support.lightspeedhq.com/hc/nl/articles/25534180905243-Gewogen-producten-maken-en-verkopen-in-Retail-POS-X-Series | 2026-12-01 | official docs (help center) | nl |
| S-LIG-06 | Lightspeed | Adding and editing multiple scannable barcodes | https://x-series-support.lightspeedhq.com/hc/en-us/articles/25534108363547-Adding-and-editing-multiple-scannable-barcodes | 2026-12-01 | official docs (help center) | en |
| S-LIG-07 | Lightspeed | Pricebooks (X-Series API v2026.01) | https://x-series-api.lightspeedhq.com/v2026.01/docs/pricebooks | 2026-12-01 | official docs (API) | en |
| S-LIG-08 | Lightspeed | Getting started FAQ (Retail X-Series) | https://x-series-support.lightspeedhq.com/hc/en-us/articles/25534062885659-Getting-started-FAQ | 2026-12-01 | official docs (help center) | en |
| S-LIG-09 | Lightspeed | Setting up taxes (Retail X-Series) | https://x-series-support.lightspeedhq.com/hc/en-us/articles/25534056135963-Setting-up-taxes | 2026-12-01 | official docs (help center) | en |
| S-LIG-10 | Lightspeed | POS System - Point of Sale for Retail and Restaurant (Mexico) | https://www.lightspeedhq.com/mx/ | 2026-12-01 | marketing | es |
| S-LIG-11 | Lightspeed | Retail POS system (Mexico) | https://www.lightspeedhq.com/mx/pos/retail/ | 2026-12-01 | marketing | es |
| S-MIC-01 | Oracle | Offline Transactions (Xstore POS Mobile guide 25.0) | https://docs.oracle.com/en/industries/retail/retail-xstore-point-of-service/25.0/rpxmo/offline-transactions.htm | 2026-12-01 | official docs | en |
| S-MIC-02 | Oracle | Introduction to Oracle Retail Xstore POS (26.0, includes Feature Availability table) | https://docs.oracle.com/en/industries/retail/retail-xstore-point-of-service/26.0/rpxmo/introduction-oracle-retail-xstore-pos.htm | 2026-12-01 | official docs | en |
| S-MIC-03 | Oracle | Entering Items (Xstore POS user guide 21.0) | https://docs.oracle.com/en/industries/retail/retail-xstore-point-of-service/21.0/rpxug/entering-items.htm | 2026-12-01 | official docs | en |
| S-MIC-04 | Oracle | Oracle Retail Xstore Suite release notes, feature summary (21.0) | https://docs.oracle.com/en/industries/retail/retail-xstore-point-of-service/21.0/rxprh/c_feature_summary.htm | 2026-12-01 | official docs (release notes) | en |
| S-MIC-05 | Oracle | Online and Offline Communication Modes (Simphony POS user guide, 18.2 path) | https://docs.oracle.com/cd/F10429_01/doc.182/f10214/c_workstation_online_offline_modes.htm | 2026-12-01 | official docs | en |
| S-MIC-06 | Oracle | Introduction to Simphony (19.4) | https://docs.oracle.com/en/industries/food-beverage/simphony/19.4/simcg/c_simphony_intro.htm | 2026-12-01 | official docs | en |
| S-MIC-07 | Oracle | Simphony POS Systems (oracle.com/food-beverage/micros) | https://www.oracle.com/food-beverage/micros/ | 2026-12-01 | marketing | en |
| S-NCR-01 | NCR Voyix | Grocery POS Systems & Retail Software | https://www.ncrvoyix.com/industry/retail/grocery-drug-mass-merchandise | 2026-12-01 | marketing | en |
| S-NCR-02 | NCR Voyix | Voyix POS: Retail POS System | https://www.ncrvoyix.com/platform/retail-applications/checkout/point-of-sale | 2026-12-01 | marketing | en |
| S-SII-01 | SII Chile | FAQ: how to issue boletas during power cuts or sporadic situations | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7837.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-02 | SII Chile | FAQ: can non-electronic or manual documents be issued (ID 001.380.6214.007) | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_6214.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-03 | SII Chile | FAQ: non-correlative folios in the SII boleta system | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7870.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-04 | SII Chile | FAQ: are folios assigned one by one (CAF, custody, recovery, annulment) | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_6569.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-05 | SII Chile | FAQ: do I need internet to use the boleta system | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7801.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-06 | SII Chile | FAQ: boletas issued without stamp in the e-Boleta app | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7871.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-07 | SII Chile | FAQ: must electronic boletas be sent to the SII (ID 001.380.7671.006) | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7671.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-08 | SII Chile | FAQ: obligations of boleta issuers | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_6566.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-09 | SII Chile | FAQ: daily sales summary (Resumen de Ventas Diarias) | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7679.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-10 | SII Chile | News: SII publishes resolution on electronic boleta issuance (2020-07-03) | https://www.sii.cl/noticias/2020/030720noti01er.htm | 2026-12-01 | regulator news | es |
| S-SII-11 | SII Chile | FAQ: paper documents for outages, contingency and offline DTE | https://www.sii.cl/preguntas_frecuentes/factura_electronica/001_003_0891.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-12 | SII Chile | FAQ: "REPARO Fecha CAF Antiguo" message | https://www.sii.cl/preguntas_frecuentes/factura_electronica/001_003_6422.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-13 | SII Chile | FAQ: skipped folio in the SII free invoicing system | https://www.sii.cl/preguntas_frecuentes/factura_electronica/001_003_6491.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-14 | SII Chile | FAQ: validity of CAFs | https://www.sii.cl/preguntas_frecuentes/factura_electronica/001_003_6968.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-15 | SII Chile | FAQ: what to do with expired CAFs (ID 001.003.6970.002) | https://www.sii.cl/preguntas_frecuentes/factura_electronica/001_003_6970.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-16 | SII Chile | FAQ: how to register as boleta issuer with a market solution | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7667.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-17 | SII Chile | FAQ: copy of boleta or payment voucher to the customer | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_8790.htm | 2026-12-01 | regulator FAQ | es |
| S-SII-18 | SII Chile | Exige tu Boleta - Boleta Electrónica | https://www.sii.cl/destacados/boletas_electronicas/ | 2026-12-01 | regulator consumer page (partial text extracted) | es |
| S-MEX-01 | SAT Mexico | Proveedores Autorizados de Certificación (PAC´S) | https://wwwmat.sat.gob.mx/consulta/76969/proveedores-autorizados-de-certificacion-(pac%C2%B4s)- | 2026-12-01 | regulator portal | es |
| S-MEX-02 | SAT Mexico | Cancelación de facturas (nuevo esquema de cancelación) | https://wwwmat.sat.gob.mx/consultas/91447/nuevo-esquema-de-cancelacion | 2026-12-01 | regulator portal | es |
| S-MEX-03 | SAT Mexico | Factura: casos en que no se requiere aceptación del receptor | https://sat.gob.mx/minisitio/Factura/cancela_procesocancelacion.htm | 2026-12-01 | regulator portal (partial text extracted) | es |
| S-MEX-04 | SAT Mexico | Regla 2.7.1.21 (URL slug regla-2.7.1.24), operations with the public in general | https://wwwmat.sat.gob.mx/articulo/90959/regla-2.7.1.24 | 2026-12-01 | regulator portal (RMF 2024 text) | es |
| S-MEX-05 | SAT Mexico | Ley del IVA, Artículo 1o | https://wwwmat.sat.gob.mx/articulo/19848/articulo-1 | 2026-12-01 | regulator portal (law text) | es |
| S-MEX-06 | Odoo | Mexico (fiscal localization), Odoo 18.0 documentation | https://www.odoo.com/documentation/18.0/applications/finance/fiscal_localizations/mexico.html | 2026-12-01 | vendor official docs | en |
| S-MEX-07 | Solución Factible (PAC) | Factura Electrónica, Huso Horario | https://solucionfactible.com/sfic/capitulos/timbrado/huso_horario.jsp | 2026-12-01 | third party (PAC vendor page) | es |

## 8. Unreachable and search-only

Attempt date for every row: 2026-12-01. A claim depending on any row is UNCONFIRMED.

| Id | Vendor | URL tried | Result | Used for |
|---|---|---|---|---|
| U-01 | Lightspeed | https://www.lightspeedhq.com/pos/pricing/ | HTTP 404 (URL guessed from memory) | nothing |
| U-02 | SII | https://www.sii.cl/factura_electronica/factura_mercado/boleta_electronica.htm | HTTP 404 (URL guessed from memory) | nothing |
| U-03 | SAT | https://www.sat.gob.mx/portal/public/tramites/factura-electronica | page returned no extractable content (URL guessed) | nothing |
| U-04 | NCR Voyix | https://www.docs.ncr.com/retail/ncr-voyix-loyalty/userguide/topics/nvl-offline (redirects to developer.ncrvoyix.com) | cross-origin redirect, then empty extraction | NCR offline sync (UNCONFIRMED) |
| U-05 | NCR Voyix | https://onlinehelp.ncrvoyix.com/Retail/Solutions/AdvancedStore/Release_6.8_R36/HTML/Topics/POS-Features/1-GettingStarted/1-Overview/1-PosGetStarted-Overview.htm (and R34 variant) | TLS certificate could not be verified | NCR Advanced Store docs (UNCONFIRMED) |
| U-06 | NCR Voyix | https://developer.ncrvoyix.com/restaurant/aloha-cloud/using/understanding_order_methods (redirected from docs.ncr.com) | empty extraction | NCR Aloha offline (UNCONFIRMED) |
| U-07 | SAT | http://omawww.sat.gob.mx/tramitesyservicios/Paginas/documentos/PregFrecCFDIVer4_0.pdf | timeout 30 s, twice | CFDI 4.0 FAQ |
| U-08 | SAT | http://omawww.sat.gob.mx/tramitesyservicios/Paginas/documentos/GuiallenadoCFDIglobal311221.pdf | timeout 30 s, twice | CFDI 4.0 global invoice fill-in guide |
| U-09 | SAT | http://omawww.sat.gob.mx/tramitesyservicios/Paginas/anexo_20.htm | timeout 30 s, twice | CFDI 4.0 sole valid version date |
| U-10 | SAT | http://omawww.sat.gob.mx/informacion_fiscal/factura_electronica/Documents/cfdi/PyRFactElect.pdf | timeout 30 s | global invoice FAQ |
| U-11 | SAT | https://www.sat.gob.mx/articulo/77748/regla-2.7.5.1 | HTTP 403 | nothing |
| U-12 | SAT | https://www.sat.gob.mx/articulo/90959/regla-2.7.1.24 (www host) | timeout 30 s (the wwwmat host copy opened as S-MEX-04) | nothing |
| U-13 | SAT | https://www.sat.gob.mx/aplicacion/75169/servicio-de-facturacion-cfdi-version-4.0-(vigente-a-partir-del-1-de-enero-de-2022) | HTTP 403 | free SAT invoice service |
| U-14 | SAT | http://omawww.sat.gob.mx/informacion_fiscal/factura_electronica/Paginas/verificacion_comprobantes.aspx | timeout 30 s | 24-hour duty to issue invoice after a transaction (only seen in snippet) |
| U-15 | SAT | http://m.sat.gob.mx/informacion_fiscal/obligaciones_fiscales/personas_morales/no_lucrativas/Paginas/comprobantes_simplificados.aspx | timeout 30 s | nothing |
| U-16 | SII | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7807.htm | search snippet only, page not opened. Snippet says the daily summary is still mandatory, contradicting S-SII-09 | recorded as contradiction |
| U-17 | Oracle | NetSuite and ERP "Mexico Electronic Invoicing" guides on docs.oracle.com | search snippets only, pages not opened | recorded as lead, not evidence |
| U-18 | SAT | https://sat.gob.mx/minisitio/EstimulosFiscalesFronteraNorteSur/region_fronteriza_norte_iva/en_que_consiste.html and https://wwwmat.sat.gob.mx/articulo/38511/criterio-9/iva/nv | search snippets only, pages not opened | IVA 8% border and 0% and exempt |
| U-19 | SAT | http://m.sat.gob.mx/informacion_fiscal/preguntas_frecuentes/Paginas/factura_cfdi.aspx | search snippets only, page not opened | CSD and LCO |

## 9. Evidence counts per competitor and regulator

Counts are tagged statement rows in sections 1 to 5 of this file (table rows with a tag cell). The design-inference table in section 6 is not counted. A multi-claim row counts once.

| Subject | VERIFIED | CLAIMED | UNCONFIRMED | Total |
|---|---|---|---|---|
| Lightspeed | 40 | 7 | 14 | 61 |
| Oracle MICROS | 33 | 3 | 15 | 51 |
| NCR Voyix | 0 | 17 | 16 | 33 |
| Chile / SII | 28 | 0 | 7 | 35 |
| Mexico / SAT | 16 | 3 | 16 | 35 |


## 10. Open questions for the synthesis step

1. The Lightspeed pricing page text carried no amounts. If a price comparison is required, a browser-rendered capture of that page is needed. Until then prices stay "not public in opened text".
2. NCR Voyix technical documentation was unreachable from this environment. A retry from another network or with login is needed before NCR cells can be raised above CLAIMED.
3. SII: confirm in Res. Ex. 74/2020 Anexo 1 and the folio (timbraje) resolutions: submission deadline for boletas, whether a third-party POS may issue offline against locally held folios, whether CAF scope is per establishment, and what a "justified contingency" means for boletas.
4. SAT: confirm in the Anexo 20 guide and current RMF whether CFDI for named customers must be stamped at the time of sale and the 72-hour window, and the current rule number for public-in-general receipts (page title and URL disagree).
5. The six-month CAF validity FAQ and the 24-month "reparo" FAQ appear inconsistent for invoice document types, and neither names boleta types.
