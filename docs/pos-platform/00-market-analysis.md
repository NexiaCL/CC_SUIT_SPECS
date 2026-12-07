# Phase 0: Market analysis of POS products

Status: in review (Deliverable 1 of job 003-pos-platform-discovery). Not accepted yet.
Analysis and access date: 2026-12-01 (UTC) for every source.
Assumptions relied on: Q1 (independent SaaS product, SAP B1 only an optional adapter), Q3 (no single customer is a sizing basis), Q5 (Chile first, per-country configuration, Mexico likely second). Q6 (extra competitors) is unanswered, so the additions in section 3 are analyst choices. Q7 to Q13 are unanswered and are not assumed anywhere in this document.
Open questions: see the review gate in section 14.
Companion files: `README.md` (index, glossary, decisions), `sources.md` (all source ids used here), `research/` (the three research notes this document was assembled from).

## 1. Evidence tags and reference format

| Tag | Definition |
|---|---|
| VERIFIED | Confirmed in an official technical source (product documentation, API reference, help center, pricing page, release notes, terms, regulator page) that was actually opened during this job. |
| CLAIMED | Stated only on marketing material (landing pages, blog, press release, case studies) or by a third party (review sites, resellers, app listings, forums) that the vendor does not confirm in technical docs. |
| UNCONFIRMED | Not found, source unreachable, contradictory sources, or only recalled from memory. Default tag when in doubt. An analyst inference is always UNCONFIRMED, even when it is derived from a VERIFIED source. |

Reference format used in every table and paragraph: `[V S-XXX-nn]`, where the letter is the tag (V VERIFIED, C CLAIMED, U UNCONFIRMED) and the ids point to `sources.md`. Several ids are separated by commas. A cell with two tags writes both, for example `[V S-BSA-04; U web POS]`. `[U]` alone means nothing was found to cite. A statement tagged V on a "not supported" claim means an official page states the limit. Where an official page is only silent, the tag is U.

Tags were copied from the research notes. No tag was raised in this document. Where this document compresses several note rows into one cell, the lowest tag among the compressed statements is shown next to the part it covers.

Currencies and units are quoted as the page showed them (UF and CLP for Chile profile vendors, MXN, USD, EUR). Nothing is converted, so no exchange rate is used. Every price below was read on 2026-12-01 and carries its plan name and billing period.

Chile profile note: terms such as IVA (Chilean VAT), UF (inflation-indexed unit), CLP (Chilean peso), CAF (folio-range authorization file from the Chilean tax authority, SII) and RUT (Chilean tax id) appear in this document only as facts reported from Chile-market sources or inside a section marked "Chile profile". They are not defaults of any generic model.

## 2. Method and limits

- Sources were opened on 2026-12-01 with a fetch tool. A search tool was used only to find candidate URLs. Search-result excerpts are not evidence. Where a detail appeared only in an excerpt (for example the Defontana scale-label prefixes), it is UNCONFIRMED.
- No competitor was tested hands-on and no demo account was opened.
- Thin or no official documentation: NCR Voyix (only two marketing pages opened, see below), Toteat (no offline, retail, API or data-model documentation found), Vendus (offline and hardware rest partly on landing-page FAQs), Zplus, Pudú and Aces (landing pages only).
- Pages that were unreachable or require login: all `help.shopify.com` pages tried returned HTTP 403 (Shopify). NCR Voyix technical documentation failed with a TLS certificate error or an empty extraction after a redirect. Oracle implementation, security, technical and deal-pricing guides are on My Oracle Support and need a login. The `omawww.sat.gob.mx` host (Mexican tax authority guides) timed out on every attempt. Some Bsale help articles sit behind a login. The Loyverse and Defontana developer API references were unreadable. See the "Unreachable" section of `sources.md` (34 entries).
- Access limits are not vendor findings. Where this document says a cell for NCR Voyix or Shopify is UNCONFIRMED, it means this research run could not reach the technical documentation. It does not mean the vendor lacks the feature.
- Version and region caveats: Bsale product API pages are the Mexico variant. Odoo documentation is versioned (18.0, saas-18.3, 20.0, master) and its offline behaviour comes from 20.0 only. The Simphony offline page is from the 18.2 documentation set. Loyverse prices were read in USD as served on that day. Lightspeed covers only Retail (X-Series). Oracle is split into Xstore (retail) and Simphony (hospitality).
- Prices that could not be read: Lightspeed pricing text carried no plan names or amounts (script-rendered page). Oracle and NCR Voyix publish no prices. Shopify store-plan prices were not obtained from an opened official page.
- One source id was renamed during merging: the SII list of authorized boleta providers is `S-SII-19` (it was `S-SII-01` in one research note, which clashed with another SII page that keeps `S-SII-01`). Details are in `sources.md`.
- Regulatory pages (SII for Chile, SAT for Mexico) were read only where they opened. The underlying resolutions (for Chile, Res. Ex. 74/2020 with its Anexo 1, and the folio resolutions) and the Mexican technical annexes were not opened, so details that live only there are UNCONFIRMED.

## 3. Competitor set

The brief lists 11 competitors. All 11 have a matrix row and a profile. "Others" in the brief is open because Q6 is unanswered.

| # | Competitor | In brief | Product assessed |
|---|---|---|---|
| 1 | Bsale | yes | Bsale (Chile, also Mexico and Peru) |
| 2 | Defontana | yes | Defontana POS "Tivendo" |
| 3 | Toteat | yes | Toteat (restaurant POS) |
| 4 | Vendus | yes | Vendus (Portugal and Spain focus) |
| 5 | Shopify POS | yes | Shopify Point of Sale and POS Pro |
| 6 | Odoo POS | yes | Odoo Point of Sale (module of Odoo ERP) |
| 7 | Lightspeed | yes | Lightspeed Retail (X-Series) only |
| 8 | Oracle MICROS | yes | Oracle Retail Xstore (retail) and MICROS Simphony (hospitality) |
| 9 | NCR Voyix | yes | Voyix POS (retail), marketing pages only |
| 10 | Square | yes | Square Point of Sale |
| 11 | Loyverse | yes | Loyverse POS and Back Office |
| A1 | Zplus (Chile) | no, added by analyst, not in brief | Cloud POS for minimarkets |
| A2 | Pudú Tecnología (Chile) | no, added by analyst, not in brief | Pudú Punto de Venta |
| A3 | Aces SpA, "Aces Soft" (Chile) | no, added by analyst, not in brief | Hardware kit plus POS software |

Why the three additions: they were found while searching for POS products aimed at Chilean minimarkets and small supermarkets, the closest segment to the first target. Evidence is limited to each vendor's own landing page. All three target small shops, not chains. None appears on the SII list of authorized boleta providers (`S-SII-19`), which does not by itself mean they are not authorized, because the scope of that list is not confirmed [U S-SII-19]. Other POS-oriented names on that list were not assessed. No Mexico-only POS vendor was added, because no source for one was opened (see section 10).

## 4. Competitor profiles

Each profile summarizes what the matrix (section 5) and the thematic sections (6 to 10) say in detail. Statements carry their own tag and sources.

### 4.1 Bsale
- Scope: Chilean SME cloud POS and invoicing with unlimited cash registers on the Estándar and Full plans, sold in Chile, Mexico and Peru [V S-BSA-02, S-BSA-04]. SII lists "Bsale Chile" (provider IMAGINEX) among authorized boleta providers [V S-SII-19].
- Strengths: fixed UF price with 0% sales commission and unlimited users [V S-BSA-02]; open API with webhooks [V S-BSA-12]; composite scale barcodes for weighed items [V S-BSA-07]; price list assignable per branch [V S-BSA-08].
- Offline: only the mobile app price finder works offline [V S-BSA-04]. Web POS offline sales and offline fiscal issuance are not documented [U S-BSA-04, S-BSA-11]. The vendor says it is 100% online [C S-BSA-11].
- Limits: SKU and monthly DTE (electronic tax document) caps per plan [V S-BSA-02]. Whether boletas count toward the DTE cap is not stated [U S-BSA-02].
- Mexico: plan items for CFDI quotas and self-invoicing [V S-BSA-10]. PAC (certified stamping provider) detail not found [U S-BSA-10].

### 4.2 Defontana (Tivendo POS)
- Scope: POS sold with the Defontana ERP suite, aimed at SMEs with in-person sales [C S-DEF-01, S-DEF-06]. Pricing is monthly in UF plus IVA [V S-DEF-01] (Chile profile).
- Strengths: the only competitor with a documented offline mode that keeps selling and defers sending the fiscal document until sync [V S-DEF-03, S-DEF-04]. Unit-of-measure equivalences, packs, suspend and recall, pre-sales, blind close [V S-DEF-09, S-DEF-11, S-DEF-13, S-DEF-14, S-DEF-16].
- Offline: sales are stored locally "suspended" and sent after reconnect. Shift close fails while offline sales are unsynced [V S-DEF-04]. Whether a folio is assigned or the document is signed on the terminal while offline is not documented [U S-DEF-03, S-DEF-04]. The help article calls offline an add-on while the Digital plan lists it as included [U S-DEF-01, S-DEF-03].
- Limits: Digital plan capped at 3 users [V S-DEF-01]. Per-store pricing not documented [U S-DEF-01]. Developer API reference unreadable [U].
- Mexico: a Mexico POS page advertises connection to SAT (Mexican tax authority) with no CFDI detail [C S-DEF-05]. Not on the SII provider list page as opened, scope of that page unconfirmed [U S-SII-19].

### 4.3 Toteat
- Scope: restaurant, bar and chain POS. The pricing page is titled for restaurants, bars and chains [V S-TOT-01]. No retail or supermarket page was found [U S-TOT-05, S-TOT-08]. Fit for supermarket checkout is low and unproven. This is an assessment of the evidence found, not of the product.
- Fiscal: boleta and factura unlimited in all Chile plans, credit notes through a separate portal [V S-TOT-01, S-TOT-07]. SII lists "TOTEAT S.A." [V S-SII-19]. Mexico offers an electronic-invoicing module without naming CFDI [V S-TOT-02; U CFDI naming].
- Offline: "Modo offline" is listed on every plan [V S-TOT-01, S-TOT-02]. Detail is not documented [U]. A marketing page on the Mexican-locale site says the system keeps invoicing and updates on reconnect [C S-TOT-03], and may not describe Chilean boleta behaviour [U S-TOT-03].
- Pricing: Chile plans combine a monthly fixed amount with a percentage of monthly net sales [V S-TOT-01]. Whether the percentage is added to or an alternative to the fixed amount is not stated [U S-TOT-01, S-TOT-04].
- Retail evidence for scale barcodes, retail units, multiple barcodes, suspend and recall: none found [U].

### 4.4 Vendus
- Scope: Portuguese SME invoicing and POS with Spain presence, aimed at food service, retail and services [C S-VEN-01, S-VEN-03, S-VEN-10]. Evidence of Chile or Mexico support: none on any opened page [U S-VEN-01, S-VEN-03, S-VEN-04, S-VEN-10]. Included as a requested reference for a per-country fiscal plug-in.
- Strengths: documented scale integration through a device app, variation groups with their own price, barcode and stock, stock transfers [V S-VEN-06, S-VEN-07, S-VEN-05].
- Fiscal model: Portugal invoices in server-assigned series, one per store, with SAF-T export to the tax authority [V S-VEN-02, S-VEN-04].
- Offline: none, according to the vendor FAQ [C S-VEN-03, S-VEN-10]. Stock control is Pro plan only [V S-VEN-08, S-VEN-04].
- Self-reported customer figures disagree between pages [U S-VEN-01, S-VEN-10].

### 4.5 Shopify POS
- Scope: POS add-on to a Shopify store, with a paid POS Pro tier priced per location [V S-SHO-02]. All `help.shopify.com` pages returned HTTP 403, so official help-center behaviour is UNCONFIRMED unless a developer-docs page covers it. This is an access limit.
- Documented: offline checkout enabled per device by permitted staff and logged [V S-SHO-03]; up to 20 typed barcodes per variant [V S-SHO-06]; POS extensions that can run offline (POS 11.0 and later) [V S-SHO-04].
- Offline detail (what works, what does not, sync, card decline risk) comes from a third-party page [C S-SHO-08].
- Fiscal: no native Chile SII or Mexico CFDI support found [U S-SHO-02, S-SHO-04]. Third-party app listings exist for both [C S-SHO-10, S-SHO-11].
- Weighted selling: merchants report no native weight-based selling [C S-SHO-09].

### 4.6 Odoo POS
- Scope: POS app of the Odoo ERP, for shops and restaurants, with per-country localization modules [V S-ODO-01, S-ODO-10, S-ODO-11]. Per-user subscription, with plans One App Free, Standard and Custom [V S-ODO-12]. Price figures could not be mapped to billing terms reliably [U S-ODO-12].
- Strengths: the most documented offline, barcode nomenclature (weight, price and discount patterns), UoM categories, product packagings with their own barcode, suspend and recall, till closing control with difference journal [V S-ODO-02, S-ODO-04, S-ODO-06, S-ODO-07].
- Offline: order creation and management continue from the browser cache and sync on reconnect. Not available offline: invoice generation, new customers, payment terminals, real-time stock sync [V S-ODO-02]. Offline fiscal issuance for Chile or Mexico is not described [U S-ODO-10, S-ODO-11].
- Chile: module for boleta, factura, credit notes, with CAF per document type, valid only once the company has completed SII certification [V S-ODO-10] (Chile profile). Folio allocation across concurrent registers is not described [U S-ODO-10].
- Mexico: CFDI 4.0 signed through a PAC, global invoice, self-invoicing portal, credit note on refund [V S-ODO-11].
- Constraints: scales need an IoT system [V S-ODO-03]. Isolation between SaaS tenants is not described [U S-ODO-12].

### 4.7 Lightspeed (Retail X-Series)
- Scope: browser and iPad retail POS with outlets, registers and price books [V S-LIG-08, S-LIG-07]. Other Lightspeed lines were not assessed.
- Strengths: several typed barcodes per product, embedded weight and price barcodes, Price Books with dates and tiers, parked sales, cash management, public REST API [V S-LIG-06, S-LIG-07, S-LIG-08].
- Offline: described by the vendor as a backup mode, "not intended as a full offline sales solution" [V S-LIG-03]. Idempotency and conflict rules are not described [U S-LIG-03].
- Fiscal: no SII or CFDI support in the help-center pages opened [U S-LIG-08, S-LIG-09]. A Mexico marketing page claims automatic CFDI at the time of sale [C S-LIG-11].
- Prices: not readable in the opened text [U S-LIG-02].

### 4.8 Oracle MICROS
- Scope: two product families under one brand. Oracle Retail Xstore Point of Service (retail, with Xstore Office as the central console) and MICROS Simphony (restaurants and hospitality) [V S-MIC-02, S-MIC-04, S-MIC-06]. Xstore is the relevant one for supermarket checkout. Simphony is used here for offline architecture reference only.
- Strengths: "Country Packs" documented for Brazil and France [V S-MIC-02, S-MIC-04] as a precedent for per-country modules. Till functions, suspend and resume on all device types, weight, quantity and price in barcodes [V S-MIC-02, S-MIC-03].
- Offline: Xstore allows basic sales and returns entered manually when all mobile servers are offline, with a UUID QR receipt and mandatory review before close [V S-MIC-01]. The feature matrix lists offline sales only for tablet and handheld [V S-MIC-02]. Simphony has yellow and red offline modes with automatic replay [V S-MIC-05].
- Fiscal: no Chile or Mexico country pack found in opened pages [U S-MIC-02, S-MIC-04].
- Prices: not public [U S-MIC-07]. Guides on My Oracle Support were not opened (login).

### 4.9 NCR Voyix
- Scope: grocery, convenience and fuel, department and specialty retail, from independent retailers to chains, according to marketing [C S-NCR-01, S-NCR-02].
- Evidence: only two marketing pages were opened. Technical documentation was unreachable (TLS error, empty extraction after redirect). Almost every cell is CLAIMED or UNCONFIRMED because of this access limit. It is not a finding about the product.
- Marketing claims: transactions continue during network outages (for the convenience and fuel variant), integrated promotions and pricing engine, centralized configuration across lanes and stores, produce recognition and scale integration [C S-NCR-02].
- Fiscal support in Chile or Mexico: not found [U S-NCR-01, S-NCR-02]. Prices: not public [U S-NCR-01, S-NCR-02].

### 4.10 Square
- Scope: payments-led POS for sellers in the countries where Square processes payments (Australia, Canada, France, Ireland, Japan, Spain, United Kingdom, United States). Chile and Mexico are not in the list [V S-SQU-03].
- Strengths: documented stock conversion between a stockable variation and sellable-only variations, location price overrides, open tickets, cash management, public APIs [V S-SQU-04, S-SQU-10, S-SQU-12, S-SQU-13, S-SQU-03].
- Offline: offline cash and card payments, uploaded on reconnect, pending payments expire after 72 hours if not uploaded, and for Square Reader (1st and 2nd generation) and Stand the offline session ends after 24 hours until the device reconnects; upload within 24 hours is recommended; merchant carries the risk for declined or expired payments [V S-SQU-01, S-SQU-02].
- Fiscal: no Chile SII or Mexico CFDI support found [U S-SQU-03, S-SQU-11].
- Prices (US page): Square Free USD 0, Plus USD 49, Premium USD 149 per month per location, read 2026-12-01 [V S-SQU-08].

### 4.11 Loyverse
- Scope: free POS with paid add-ons for small businesses worldwide [V S-LOY-03; C S-LOY-22]. Free scope includes POS, 31 days of sales analytics, essential inventory, loyalty and multi-store management [V S-LOY-03].
- Strengths: the most detailed offline documentation among the small-business products, weight barcodes (EAN-13 prefix 20 or 02, UPC-A prefix 2), composite items, box to piece disassembly, blind close by role [V S-LOY-01, S-LOY-04, S-LOY-07, S-LOY-20, S-LOY-21].
- Offline limits: refunds and customer edits are disabled, integrated card terminals and stock display do not work, sign-out is blocked while receipts are unsynced [V S-LOY-01, S-LOY-08].
- Fiscal: no native SII or CFDI documents found [U S-LOY-02, S-LOY-17]. A third-party Mexico self-invoicing app is fed by a webhook [C S-LOY-16].
- Employee permissions are a paid add-on [V S-LOY-03]. The developer API reference was unreadable [U].

### 4.12 Zplus (added by analyst, not in brief)
- Cloud POS aimed at minimarkets, liquor shops and small grocers in Chile [C S-ADD-01].
- Price list (Chile profile): base module 1 UF per month billed in CLP at the day's UF, with 1 store and 1 register. Optional modules per month: electronic boleta and factura 0.4 UF, multi-store 0.5 UF, scales and weighed products 0.25 UF, mobile app 0.2 UF, shifts 0.2 UF. Each extra store 0.5 UF and each extra register 0.25 UF. Read 2026-12-01 [V S-ADD-01].
- Claimed: multi-tenant with data isolated per business, works without internet and syncs later, tax documents sent to SII as soon as there is a network, a catalog of more than 80,000 preloaded Chilean retail products [C S-ADD-01]. No technical documentation was found.

### 4.13 Pudú Tecnología (added by analyst, not in brief)
- POS for minimarkets, grocers and hardware stores in Chile, with restaurant, administrative and pharmacy versions [C S-ADD-02].
- Plans (Chile profile), UF per month plus IVA: Plan Pudú 0.85 UF, Plan Estándar 1.49 UF, Plan Pro 1.99 UF, read 2026-12-01 [V S-ADD-02].
- Claimed: a downloadable "contingency" module that sells without internet and syncs on reconnect, with no detail on how folios or documents are handled offline; scale-label reading; card payments integrated; more than 300 customers (self-reported) [C S-ADD-02].

### 4.14 Aces SpA, "Aces Soft" (added by analyst, not in brief)
- Hardware kits (touch POS, label-printing scale, drawer, scanner) with POS software for minimarkets, grocers, butchers and greengrocers in Chile [C S-ADD-03].
- Chile profile. Claimed: boletas keep being issued to SII "even if the internet drops"; software at 1 UF plus IVA per month with certification included [C S-ADD-03]. Only the landing page was opened, so the offline claim has no technical documentation behind it [U S-ADD-03].
- Chile profile. Claimed: the store page features kits at $500,000, $749,900, $930,000 and $990,000 with IVA included, shows a category line "Desde $460.000", and lists other items up to $1,200,000; the currency is not named on the page [C S-ADD-03; U currency]. Claimed: software "desde 0,7 UF + IVA" in one place, "1 UF + IVA al mes" with certification included in another, and a plan list that reads 0.7, 1.2 and 1.5 UF + IVA per month; the plan names were not read and the page figures disagree, so the software price is [U S-ADD-03]. These are store-page prices, so none is tagged V. The earlier figure of "500,000 to 990,000" matched only the featured kits. See the review gate (section 14).

## 5. Competitor matrix (16 fields)

The matrix has one row per competitor and 16 fields: name, target market, commercial model, offline capability, inventory, products, prices, branches (Matrix A), then terminals, tax documents, integrations, hardware, apps, reports, differentiators, limitations (Matrix B). The two tables share the competitor name. Each cell is compressed from the research notes, so open the cited source for full wording. Every cell carries a tag. Rows 1 to 11 are in the brief. Rows A1 to A3 are added by analyst, not in brief.

### 5.1 Matrix A: market, model, offline, inventory, products, prices, branches

| Competitor (field: name) | Target market | Commercial model | Offline capability | Inventory | Products | Prices | Branches |
|---|---|---|---|---|---|---|---|
| 1 Bsale. SII lists "Bsale Chile" (provider IMAGINEX) [V S-SII-19] | SMEs in Chile, Mexico, Peru [C S-BSA-01]. App offered in Chile, Peru, Mexico [V S-BSA-04] | SaaS, UF + IVA per month (Chile profile), 0% sales commission, unlimited users. Estándar 1.9 UF + IVA/month incl. POS, 1,000 DTE, 5,000 SKU, read 2026-12-01 [V S-BSA-02]. Mexico Estándar 1,060 MXN/month, IVA included, read 2026-12-01 [V S-BSA-10] | App: only price finder offline [V S-BSA-04]. Web POS offline sales not documented [U S-BSA-04]. Vendor says 100% online [C S-BSA-11] | Real-time stock, counts, alerts, lot/serial/expiry, stock card per plan [V S-BSA-02] | Product with variants, allowDecimal, packs (closed or open), tax per product (API, Mexico variant) [V S-BSA-05] | Multiple price lists in all plans, default list per branch [V S-BSA-02, S-BSA-08]. Per-item per-store override [U S-BSA-08] | 1 branch included, extra branch 1 UF + IVA/month, optional extra warehouses [V S-BSA-02, S-BSA-03] |
| 2 Defontana POS "Tivendo", sold with the ERP suite [C S-DEF-01] | Any business with in-person sales, SMEs [C S-DEF-06] | Chile profile: SaaS in UF + IVA per month: Digital 2 UF, Pro 2.5, Avanzado 3.5, Full 5.5. Digital: 3 users, 2,000 DTE, read 2026-12-01 [V S-DEF-01] | "Tivendo S.O.S.": keeps selling offline, sales stored suspended, sent after sync [V S-DEF-03, S-DEF-04]. Plan inclusion contradictory [U S-DEF-01, S-DEF-03] | Stock decrement per sale, optional negative stock, several warehouses per local [V S-DEF-09, S-DEF-16] | Article with code, UoM, optional barcode, taxes, packs, Excel import [V S-DEF-08, S-DEF-14, S-DEF-16]. Variants [U S-DEF-08] | One price per article [V S-DEF-16]. Price lists advertised [C S-DEF-01]. Per-store [U] | Locals with a warehouse each, Digital lists unlimited locales [V S-DEF-01, S-DEF-09] |
| 3 Toteat. SII lists "TOTEAT S.A." [V S-SII-19] | Restaurants, bars, chains [V S-TOT-01]. Retail or supermarket page [U S-TOT-05] | Chile plans, monthly "$" + % of monthly net sales + IVA: Básico from 39,900 + 0.7%, Avanzado from 69,900 + 0.5%, Corporativo from 179,900 + 0.35%, read 2026-12-01 [V S-TOT-01]. Currency CLP per vendor comparison page [C S-TOT-04]. Percentage reading [U S-TOT-01] | "Modo offline" listed in every plan [V S-TOT-01, S-TOT-02]. Detail [U]. Marketing says keeps selling and invoicing [C S-TOT-03] | Stock control from Avanzado, ingredients and recipe cost, transfers in Corporativo [V S-TOT-01] | Menu and recipe centred [V S-TOT-01]. Retail model [U] | Per-store price rules [U]. Mexico: multi-branch menu management from Avanzado [V S-TOT-02] | Corporativo: multi-location operations, transfers, key account manager [V S-TOT-01] |
| 4 Vendus (product brand; "Vendus by Shine") [V S-VEN-03, S-VEN-10] | Small businesses in food service, retail, services, Portugal and Spain [C S-VEN-01, S-VEN-03, S-VEN-10] | SaaS. EUR per month excl. VAT, first displayed values: Base 9, Flex 17, Pro 22, read 2026-12-01 [V S-VEN-04, S-VEN-01]. Other displayed values, billing term [U S-VEN-04]. Extra POS billed as extra subscription [V S-VEN-04] | None, vendor FAQ says 100% online [C S-VEN-03, S-VEN-10] | Movements, transfers, minimum alerts, lots. Stock control Pro only [V S-VEN-05, S-VEN-08, S-VEN-04] | Product with variation groups, one barcode field, units (custom, decimal) [V S-VEN-08, S-VEN-06] | VAT-inclusive price, variation override [V S-VEN-08, S-VEN-06]. Price lists, segments, validity promotions [U] | Multi-store and multi-warehouse in Pro [V S-VEN-02, S-VEN-04, S-VEN-05] |
| 5 Shopify POS and POS Pro tier [V S-SHO-01, S-SHO-02] | Retailers of every size, omnichannel [C S-SHO-01] | Add-on to a Shopify store plan. POS Pro USD 89/month per location, read 2026-12-01 [V S-SHO-02]. Store plan prices [U S-SHO-02] | Offline checkout per device, staff-enabled, logged [V S-SHO-03]. What works and not [C S-SHO-08]. Help center 403 [U] | Per inventory item. Counts, purchase orders, alerts are POS Pro [V S-SHO-06, S-SHO-02] | Product with variants: SKU, up to 20 typed barcodes, tax flag/code, unit price measurement, bundles [V S-SHO-06] | Variant price, contextual pricing, quantity rules and price breaks as API objects [V S-SHO-06]. Per-location price [U S-SHO-06] | Locations. 1,000+ locations in back office [C S-SHO-02] |
| 6 Odoo Point of Sale, app of Odoo ERP [V S-ODO-01, S-ODO-12] | Shops and restaurants. Chile and Mexico localization modules [V S-ODO-01, S-ODO-10, S-ODO-11] | Per-user subscription. Plans One App Free, Standard, Custom [V S-ODO-12]. USD per-user figures shown, billing-term mapping unclear, not used [U S-ODO-12] | Order creation and management continue, browser cache, sync on reconnect (docs 20.0) [V S-ODO-02] | Stock moves automatic, UoM categories, purchase UoM, packagings [V S-ODO-01, S-ODO-06, S-ODO-07] | Variants, barcode, UoM, "To weigh with scale" [V S-ODO-03, S-ODO-04, S-ODO-06, S-ODO-08] | Pricelists: fixed prices, min quantity, dates, or formula rules with rounding and fees. Pricelist per POS [V S-ODO-08, S-ODO-09] | One POS configuration per shop. Multi-company on Custom, licensing text conflicts [V S-ODO-02, S-ODO-12; U S-ODO-12] |
| 7 Lightspeed Retail (X-Series) [V S-LIG-02, S-LIG-08] | Multi-store retail, ~146K locations claimed [C S-LIG-01]. Mexico page lists Chile and Mexico among countries [C S-LIG-10] | Subscription, 3 plan columns, 1 register included. Plan names and amounts not in opened text [U S-LIG-02]. Extra registers priced separately [V S-LIG-02]. Lightspeed Payments not available in Chile or Mexico [V S-LIG-02, S-LIG-08] | Backup mode, not a full offline solution [V S-LIG-03] | Counts, composite products, variants [V S-LIG-08]. Purchase orders and transfers [C S-LIG-01] | Standard, variant, composite. Several typed barcodes. Weighted products priced per unit [V S-LIG-08, S-LIG-06, S-LIG-05] | Price Books per customer group and outlet, dates, tiers. Tax default per outlet [V S-LIG-07, S-LIG-09] | Multiple outlets, each with tax, currency, display, time zone [V S-LIG-07] |
| 8 Oracle MICROS: Xstore (retail), Simphony (hospitality) [V S-MIC-02, S-MIC-04, S-MIC-06] | Xstore: store operations. Simphony: hospitality [V S-MIC-02, S-MIC-06]. 180+ countries [C S-MIC-07] | Not public [U S-MIC-07] | Xstore: manual basic sales and returns when servers offline, offline sales only tablet and handheld. Simphony: yellow and red modes with replay [V S-MIC-01, S-MIC-02, S-MIC-05] | Replenishment, location-based inventory, counts, receiving, shipping [V S-MIC-02] | Items by ID or UPC, style items (size, colour, width), kits, serialized [V S-MIC-03] | Price adjustments, overrides, discounts [V S-MIC-02]. Per-store price rules [U S-MIC-02] | Xstore Office central console. Simphony: enterprise, property, revenue center, zone [V S-MIC-04, S-MIC-06] |
| 9 NCR Voyix: Voyix POS (retail) [C S-NCR-02]. Other lines [U] | Grocery, pharmacy, mass, convenience and fuel, specialty, independents to chains [C S-NCR-01, S-NCR-02] | Not public, "Get in touch" [U S-NCR-01, S-NCR-02] | Marketing: transactions continue in outages (convenience and fuel variant), no detail [C S-NCR-02] | Checkout connects to back-office inventory [C S-NCR-02] | Not documented [U S-NCR-02] | "Integrated promotions and pricing engine" [C S-NCR-02] | Centralized configuration across lanes and stores [C S-NCR-02] |
| 10 Square (Square Point of Sale app) [V S-SQU-01, S-SQU-09] | Sellers in AU, CA, FR, IE, JP, ES, UK, US. Chile and Mexico not listed [V S-SQU-03] | Subscription per location + card fees. US page: Free USD 0, Plus USD 49, Premium USD 149 per month per location, read 2026-12-01 [V S-SQU-08, S-SQU-09] | Offline payments, upload on reconnect, pending expire after 72 hours, offline session ends after 24 hours on Reader and Stand hardware, merchant liability [V S-SQU-01, S-SQU-02] | Adjustments model, transfers, stock conversion [V S-SQU-04, S-SQU-05] | Item, variations (SKU, price), unit types, Catalog API [V S-SQU-04, S-SQU-06, S-SQU-10] | Location price overrides, Dashboard only [V S-SQU-10] | Master account up to 300 locations [V S-SQU-11] |
| 11 Loyverse POS and Back Office [V S-LOY-03] | Small businesses worldwide [C S-LOY-02, S-LOY-22] | Free POS + add-ons in USD, excl. taxes: Unlimited sales history 7/month per store, Employee management 5/month per employee, Advanced inventory 25/month per store, read 2026-12-01 [V S-LOY-03] | Sales and shifts continue, receipts "Unsynced", auto sync [V S-LOY-01] | Free essential stock and alerts, composites. Advanced inventory add-on: purchase orders, transfers [V S-LOY-03, S-LOY-20, S-LOY-21] | Item with up to 3 options, 200 variants, own SKU, barcode, price, cost. Sold by piece or weight. Composite items [V S-LOY-05, S-LOY-11, S-LOY-21] | Price per item, variant and store [V S-LOY-06]. Price lists, segments [U S-LOY-11] | Multiple stores at no charge [V S-LOY-03, S-LOY-06] |
| A1 Zplus (added by analyst, not in brief) [C S-ADD-01] | Minimarkets, liquor shops, small grocers, Chile [C S-ADD-01] | Base 1 UF/month in CLP at the day's UF, 1 store + 1 register, modules and extras priced in UF/month, read 2026-12-01 [V S-ADD-01] | Claims offline with later sync [C S-ADD-01] | Not described [U S-ADD-01] | Claims 80,000+ preloaded Chilean retail products [C S-ADD-01] | Not described [U S-ADD-01] | Multi-store module 0.5 UF/month, extra store 0.5 UF/month [V S-ADD-01] |
| A2 Pudú Tecnología (added by analyst, not in brief) [C S-ADD-02] | Minimarkets, grocers, hardware stores, Chile [C S-ADD-02] | Plans in UF/month + IVA: Pudú 0.85, Estándar 1.49, Pro 1.99, read 2026-12-01 [V S-ADD-02] | Claims downloadable "contingency" module, sync on reconnect [C S-ADD-02] | Not described [U S-ADD-02] | Not described [U S-ADD-02] | Promotions claimed [C S-ADD-02] | Not described [U S-ADD-02] |
| A3 Aces SpA, "Aces Soft" (added by analyst, not in brief) [C S-ADD-03] | Minimarkets, grocers, butchers, greengrocers, Chile [C S-ADD-03] | Software "desde 0,7 UF" and "1 UF" + IVA/month, incl. certification, figures disagree on the page [C S-ADD-03; U]. Featured kits 500,000 to 990,000, category "Desde 460.000", IVA included, currency not named, read 2026-12-01 [C S-ADD-03; U currency] | Claims boletas continue if internet drops, no technical doc [C S-ADD-03; U] | Stock tracking claimed [C S-ADD-03] | Not described [U S-ADD-03] | Not described [U S-ADD-03] | Not described [U S-ADD-03] |

### 5.2 Matrix B: terminals, tax documents, integrations, hardware, apps, reports, differentiators, limitations

| Competitor | Terminals | Tax documents | Integrations | Hardware | Apps | Reports | Differentiators | Limitations |
|---|---|---|---|---|---|---|---|---|
| 1 Bsale | Unlimited cash registers on Estándar and Full [V S-BSA-02] | Chile: boleta, factura, nota de crédito and débito, guía [V S-BSA-14, S-SII-19]. Mexico: CFDI quotas, self-invoicing [V S-BSA-10]. PAC detail [U S-BSA-10] | API in all plans, webhooks, OAuth 2.0 [V S-BSA-02, S-BSA-12, S-BSA-13]. Accounting integrations named [C S-BSA-01] | App prints to Bluetooth printers and Sunmi V2 Pro, T2 mini, V2S [V S-BSA-04]. Software only [C S-BSA-01] | iOS/Android app: POS, lookup, cash open/close, reports. Spanish only [V S-BSA-04] | Sales, payments, documents, stock, replenishment, stock card [V S-BSA-02] | Unlimited users, 0% commission, fixed UF price, open API [V S-BSA-02, S-BSA-12] | SKU and DTE caps [V S-BSA-02]. Boleta counting [U S-BSA-02]. Web POS offline and offline fiscal [U S-BSA-04] |
| 2 Defontana | Registers per local: Sale, Pre-sale, Mixed [V S-DEF-09, S-DEF-03] | Chile: boleta, factura, nota de crédito, guía, cotización, CAF import (Chile profile) [V S-DEF-09, S-DEF-12, S-DEF-15]. Mexico: SAT connection advertised, no CFDI detail [C S-DEF-05] | E-commerce connectors (Shopify, Falabella, PrestaShop, Ripley) [V S-DEF-16]. APIs advertised [C S-DEF-16, S-DEF-17]. API reference [U] | Printers, barcode readers, drawers [C S-DEF-06] | iOS/Android app is a plan item [V S-DEF-01] | Sales and movement reports, BI in Full, shift summary [V S-DEF-01, S-DEF-09] | Native ERP link, S.O.S. preload, UoM equivalences [C S-DEF-01, S-DEF-06] | Digital limited to 3 users [V S-DEF-01]. Offline CAF handling [U S-DEF-03] |
| 3 Toteat | Unlimited tables and devices, unlimited users [V S-TOT-01] | Chile: boleta and factura unlimited, credit notes via DTEadmin [V S-TOT-01, S-TOT-07]. Mexico: e-invoicing module, CFDI not named [V S-TOT-02; U CFDI] | Delivery apps, payment terminals, API in Corporativo only [V S-TOT-01]. Mexico partner list [V S-TOT-02; C S-TOT-09] | Comanda printers, NFC waiter card reader, kiosk [V S-TOT-01, S-TOT-02]. Retail peripherals [U] | Cloud POS on tablet, phone, computer; "Toteat Go" [C S-TOT-05] | "Strategic reports" in all plans [V S-TOT-01] | Restaurant operations, delivery integrations [C S-TOT-05, S-TOT-09] | No retail evidence [U S-TOT-05]. API tier and % of sales pricing element [V S-TOT-01] |
| 4 Vendus | Registers ("caixas") under a store. Multiple POS Pro [V S-VEN-02, S-VEN-04] | Portugal: invoice, simplified invoice, invoice-receipt, receipt, credit note, SAF-T [V S-VEN-02, S-VEN-04]. Chile and Mexico [U S-VEN-01, S-VEN-04] | API in Flex plan [V S-VEN-04]. Catalogue (Shopify, WooCommerce, others) [C S-VEN-01, S-VEN-03] | Printers, drawer, reader, integrated scales, payment terminals listed. RS232 scales via device app [V S-VEN-04, S-VEN-07, S-VEN-09]. Software only [C S-VEN-01] | Web POS. Android and iOS on Flex and Pro [V S-VEN-04] | Sales, stock, purchase reports, export [C S-VEN-01, S-VEN-03] | Portuguese certification claimed, low entry price, no lock-in [C S-VEN-01, S-VEN-03] | Stock control Pro only, one series per store, not editable [V S-VEN-08, S-VEN-02]. Online only [C S-VEN-03] |
| 5 Shopify POS | POS app on iOS and Android. Register, cash drawer, PIN pad extension APIs [V S-SHO-04] | Native Chile or Mexico documents [U S-SHO-02, S-SHO-04]. Third-party app listings for SII and CFDI [C S-SHO-10, S-SHO-11] | POS UI extensions, Admin GraphQL, offline-capable extensions [V S-SHO-04]. IMS and OMS [C S-SHO-01] | Scanner sources: camera, external, embedded (extension API) [V S-SHO-05]. Integrated hardware sold [C S-SHO-01] | Shopify POS app, App Store and Google Play [V S-SHO-04] | Retail reports, real-time across stores (Pro) [V S-SHO-02] | One back office for online and in person, extension platform [C S-SHO-01, S-SHO-04] | Scanner API in modal targets only [V S-SHO-05]. No native weight selling per merchants [C S-SHO-09]. Help-center behaviour [U] |
| 6 Odoo POS | Register session per browser, several users per session [V S-ODO-01, S-ODO-02] | Chile: boleta, factura, credit note, POS module [V S-ODO-10]. Mexico: CFDI 4.0 via PAC, POS module [V S-ODO-11] | Other Odoo apps. External API on Custom. Adyen and Stripe terminals [V S-ODO-12, S-ODO-02] | Payment terminals, drawers, displays, scales (IoT), scanners, ePOS printers, shelf labels [V S-ODO-03] | Browser POS. Android app via mobile module (saas-18.3) [V S-ODO-01, S-ODO-03] | Session reports, order overview. Chile and Mexico tax reports [V S-ODO-01, S-ODO-10, S-ODO-11] | ERP + POS + localizations. Barcode nomenclature with weight, price, discount [V S-ODO-04, S-ODO-10, S-ODO-11] | Offline: no invoices, new customers, terminals, live stock. Scale needs IoT. Chile needs SII certification. Mexico: no mixed positive and negative lines [V S-ODO-02, S-ODO-03, S-ODO-10, S-ODO-11] |
| 7 Lightspeed | Registers per outlet, cash management [V S-LIG-03, S-LIG-08] | Chile SII and Mexico CFDI in help center [U S-LIG-08, S-LIG-09]. Mexico marketing claims automatic CFDI [C S-LIG-11] | Public REST API, Xero, Shopify, WooCommerce, BigCommerce [V S-LIG-05, S-LIG-06, S-LIG-07, S-LIG-09] | Star and Epson printers, scanners, drawers. Browser and iPad [V S-LIG-08] | Browser POS, iPad app, mobile scanner row [V S-LIG-02, S-LIG-08] | Basic and Advanced reporting, Insights [V S-LIG-02, S-LIG-08] | Unified commerce, payments, support [C S-LIG-01] | Offline limited. Scanning not compatible with scales, embedded weight only UPC-A and EAN-13, store-wide setting [V S-LIG-03, S-LIG-06] |
| 8 Oracle MICROS | Xstore: Classic, Desktop, Thin Client, Tablet, Handheld. Simphony workstations [V S-MIC-02, S-MIC-06] | "Country Packs", Brazil and France named [V S-MIC-02, S-MIC-04]. Chile or Mexico pack [U S-MIC-02, S-MIC-04] | Oracle Retail services, Simphony interfaces [V S-MIC-02, S-MIC-04, S-MIC-06] | Scanners (camera on tablet), RFID, scales that print weight labels, drawers [V S-MIC-02, S-MIC-03] | Five Xstore client types [V S-MIC-02] | Analytical reporting listed, catalogue not opened [V S-MIC-02] | Enterprise scale, country packs, central console [C S-MIC-07] | Prices not public. Guides behind login. Offline sales listed only tablet and handheld [U S-MIC-02, S-MIC-04] |
| 9 NCR Voyix | Staffed lanes, self-checkout, mobile, online [C S-NCR-01, S-NCR-02] | Not documented for any country [U S-NCR-01, S-NCR-02] | "Open platform", loyalty, digital receipts [C S-NCR-01, S-NCR-02] | Own hardware portfolio, scale integration [C S-NCR-02] | Self-checkout, digital commerce, mobile shopper, digital receipts [C S-NCR-02] | Real-time data, AI insights [C S-NCR-01] | Microservices, cloud-to-edge, produce recognition [C S-NCR-02] | Not stated by vendor. Documentation access gap, not a vendor finding [U S-NCR-02] |
| 10 Square | Devices by device code and mode per location [V S-SQU-01, S-SQU-11] | Payments not available in Chile or Mexico [V S-SQU-03]. SII and CFDI support [U S-SQU-03, S-SQU-11] | Catalog, Inventory, Orders, Payments, Locations APIs, OAuth, Terminal API [V S-SQU-03, S-SQU-04, S-SQU-05] | Register, Terminal, Handheld, scanners, label-printing scales, drawers. Reader gen 1 no offline [V S-SQU-01, S-SQU-06, S-SQU-07, S-SQU-08, S-SQU-13] | POS app with modes (retail and others) and Register [V S-SQU-02, S-SQU-09] | Location reports, cash drawer reports. Advanced reporting Premium [V S-SQU-08, S-SQU-11, S-SQU-13] | Stock conversion, public APIs [V S-SQU-03, S-SQU-04, S-SQU-05] | Internet needed "to function optimally", 72-hour expiry of pending offline payments (24-hour offline session on Reader and Stand hardware), no payments in Chile and Mexico, no price overrides from POS app [V S-SQU-01, S-SQU-03, S-SQU-06, S-SQU-10] |
| 11 Loyverse | POS devices assigned to a store [V S-LOY-06]. Limit [U S-LOY-06] | Tax settings only. Native boleta, factura, CFDI [U S-LOY-02, S-LOY-13, S-LOY-17] | REST API, webhooks [V S-LOY-15]. Marketplace [C S-LOY-10]. API reference [U] | Receipt printers, HID scanners, Sunmi and iMin [V S-LOY-09, S-LOY-14]. Drawer, camera [C S-LOY-02] | iOS and Android POS, web Back Office [C S-LOY-02, S-LOY-03] | 31-day analytics free, shift reports [V S-LOY-03, S-LOY-07] | Free core, free multi-store, weight barcodes, offline, box to piece [V S-LOY-01, S-LOY-03, S-LOY-04, S-LOY-20] | Offline: no refunds, no customer edits, no stock display. Permissions are a paid add-on [V S-LOY-01, S-LOY-03, S-LOY-08] |
| A1 Zplus | 1 register included, extra 0.25 UF/month [V S-ADD-01] | Boleta and factura module 0.4 UF/month [V S-ADD-01]. Claims sending to SII once online [C S-ADD-01] | Not described [U S-ADD-01] | Scales and weighed products module 0.25 UF/month [V S-ADD-01] | Mobile app module 0.2 UF/month [V S-ADD-01]. Browser POS claimed [C S-ADD-01] | Not described [U S-ADD-01] | Claims multi-tenant isolation, offline, preloaded catalog [C S-ADD-01] | No technical documentation found [U S-ADD-01] |
| A2 Pudú | Not described [U S-ADD-02] | Claims boleta and factura sent to SII on each sale [C S-ADD-02] | Card payments (Transbank, Getnet, Mercado Pago Point) claimed [C S-ADD-02] | Barcode reader and scale-label reading claimed [C S-ADD-02] | Restaurant, administrative, pharmacy versions claimed [C S-ADD-02] | Not described [U S-ADD-02] | 300+ customers and 690,000+ accepted documents, self-reported [C S-ADD-02] | No technical documentation found [U S-ADD-02] |
| A3 Aces | Kit includes touch POS [C S-ADD-03] | Boleta electrónica claimed [C S-ADD-03] | Not described [U S-ADD-03] | Kits: touch POS, label-printing scale, drawer, scanner [C S-ADD-03] | Not described [U S-ADD-03] | Not described [U S-ADD-03] | Hardware plus software bundle [U S-ADD-03] | Only a landing page opened [U S-ADD-03] |

## 6. Supermarket checkout fit

Per competitor, evidence for the seven checkout items in the spec. "Not documented" means not found in the pages opened and is UNCONFIRMED.

| Competitor | Scan workflow | Weighted and scale barcodes | Multiple barcodes | Units, presentations, fractional | Keyboard-first | Suspend and recall | Till open, close, reconciliation |
|---|---|---|---|---|---|---|---|
| Bsale | App lookup by scanner [V S-BSA-04]. POS scan-to-add [U] | Composite barcodes: 7-digit product barcode matched to the scale, decimals must match [V S-BSA-07]. Price-embedded [U] | One `barCode` per variant in the API [U S-BSA-05] | Packs and decimals [V S-BSA-05]. Conversion [U] | [U] | [U] | Cash close per shift, per branch or multi-day, app open/close and movements [V S-BSA-02, S-BSA-04, S-BSA-09]. Blind close [U] |
| Defontana | Search by initials, code or scan, then customer, document, payment [V S-DEF-10, S-DEF-16] | Scale-label reader, three formats (weight, unit, complementary code) [V S-DEF-07]. Prefix layout [U S-DEF-07] | Internal barcode field only [U S-DEF-16] | UoM equivalences (a box of 12 eggs), packs [V S-DEF-11, S-DEF-14]. Stock and cost after conversion [U S-DEF-11] | [U] | Suspend and recall, pre-sales, pre-sale voucher scan [V S-DEF-13, S-DEF-16] | Open shift with cash, movements, close, optional blind close [V S-DEF-09, S-DEF-16] |
| Toteat | [U] | [U] | [U] | [U S-TOT-01] | [U] | Open tables and comandas are a restaurant model [U S-TOT-05] | "Cierres de caja" advertised, no detail [C S-TOT-05] |
| Vendus | Scan adds the product, generic readers [V S-VEN-09] | RS232 scale weight via device app [V S-VEN-07]. Label parsing [U S-VEN-07] | One per product, one per variation [V S-VEN-06, S-VEN-08] | Custom and decimal units [V S-VEN-08]. Pack or fractional conversion [U S-VEN-08] | [U S-VEN-01] | "Multiple simultaneous sales" advertised [C S-VEN-01] | Open/close, cash in/out, by payment type advertised [C S-VEN-01, S-VEN-03, S-VEN-10]. Variance rules [U] |
| Shopify POS | Scanner API for extensions [V S-SHO-05]. Native flow [U S-SHO-05] | No native support per merchants [C S-SHO-09] | Up to 20 typed barcodes per variant [V S-SHO-06] | Unit price measurement for display [V S-SHO-06, S-SHO-07]. Stock conversion [U] | [U S-SHO-04] | Draft order screen exists as extension target, recall [U S-SHO-05] | Register details and cash drawer APIs. Workflow [U S-SHO-04] |
| Odoo POS | Barcode adds, scanning again increments, scanner can log employees in [V S-ODO-02, S-ODO-05] | Nomenclature: weight (3 decimals), price (2 decimals), discount patterns. Scale via IoT [V S-ODO-03, S-ODO-04] | One field on the product. Packagings have their own barcode [V S-ODO-05, S-ODO-07] | UoM categories, packagings (6-pack, 12-pack, case) [V S-ODO-06, S-ODO-07]. Selling a packaging at the POS [U S-ODO-06, S-ODO-07] | Decimal separators from keyboard. Shortcut list [U S-ODO-01] | Put order aside, switch by number, orders screen [V S-ODO-02] | Opening cash, cash in/out, closing control by payment method, difference journal, maximum difference blocks closing [V S-ODO-01, S-ODO-02] |
| Lightspeed | Scan or type SKU and Enter, hotkeys, quick keys [V S-LIG-03, S-LIG-06] | Embedded weight or price, UPC-A and EAN-13 prefix 2, store-wide setting. Weighed by hand [V S-LIG-05, S-LIG-06] | Several typed barcodes (SKU, EAN, ITF, UPC, JAN, others). EAN-8, UPC-E, GS1-128, GS1 DataBar not listed [V S-LIG-06] | A "1 kg" product sold at fractional quantity [V S-LIG-05]. Box and pack conversion [U S-LIG-05, S-LIG-08] | Hotkeys and Enter documented. Full keyboard-only flow [U S-LIG-03] | Parking a sale [V S-LIG-08] | Cash float, in/out, petty cash, closure [V S-LIG-03, S-LIG-08] |
| Oracle Xstore | Scan or key item ID or UPC and Enter, Quick Pick, Item Lookup [V S-MIC-03] | Weight, quantity and price in barcode (examples prefix 21, 25, 22). Configurability not stated [V S-MIC-03] | [U S-MIC-03] | Kits and attached items are bundles [V S-MIC-03]. UoM conversion [U S-MIC-03] | [U S-MIC-03] | Suspend/Resume on all five device types [V S-MIC-02] | Count till, till audit, cash pickup, float change, paid in/out, start and end of day [V S-MIC-02] |
| NCR Voyix | "High-speed lanes" [C S-NCR-01] | "Produce recognition and scale integration" [C S-NCR-02] | [U S-NCR-02] | [U S-NCR-02] | [U S-NCR-02] | [U S-NCR-02] | [U S-NCR-02] |
| Square | Connected scanner adds the item [V S-SQU-06] | Manual weight, connected scale, or label scale that embeds price (UPC-A or EAN-13, 5-digit PLU, 5-digit price). SKU must match PLU [V S-SQU-06, S-SQU-07] | [U S-SQU-06, S-SQU-07] | Stock conversion: stockable variation and sellable-only variations with a rate [V S-SQU-04, S-SQU-06] | [U S-SQU-06] | Open Tickets, up to 500 items, removed after 180 days [V S-SQU-12] | Cash management add-on: starting cash, paid in/out, expected vs actual [V S-SQU-13] |
| Loyverse | HID scanner adds item, re-scan adds one [V S-LOY-09]. Camera scanning [C S-LOY-02] | EAN-13 prefix 20 or 02 and UPC-A prefix 2: 5-digit SKU, 5-digit weight in grams. Manual weight keypad [V S-LOY-04, S-LOY-05]. Price-embedded [U S-LOY-04] | One barcode field per item or variant [U S-LOY-11, S-LOY-12] | Composite items, box to piece, fractional liquid [V S-LOY-19, S-LOY-20, S-LOY-21] | Scanner acts as keyboard. Shortcuts [U S-LOY-09] | Open tickets [V S-LOY-01, S-LOY-02] | Shifts, expected vs actual, blind close by role [V S-LOY-07] |
| Zplus (added) | Barcode scan flow claimed [C S-ADD-01] | Scales module priced [V S-ADD-01] | [U S-ADD-01] | [U S-ADD-01] | [U S-ADD-01] | [U S-ADD-01] | Shifts module priced [V S-ADD-01]. Cash open/close claimed [C S-ADD-01] |
| Pudú (added) | [U S-ADD-02] | Scale-label reading claimed [C S-ADD-02] | [U S-ADD-02] | [U S-ADD-02] | [U S-ADD-02] | [U S-ADD-02] | Shift open/close claimed [C S-ADD-02] |
| Aces (added) | [U S-ADD-03] | Label-printing scale in kit [C S-ADD-03] | [U S-ADD-03] | [U S-ADD-03] | [U S-ADD-03] | [U S-ADD-03] | [U S-ADD-03] |

Observations:
- Scale barcode formats differ per vendor and need per-vendor configuration (digits, decimals, prefix, weight versus price) [V S-BSA-07, S-DEF-07, S-LOY-04, S-ODO-04, S-LIG-06, S-SQU-07].
- Multiple barcodes on one sellable item are documented for Lightspeed (typed), Shopify (up to 20) and Odoo (packagings with own barcode) [V S-LIG-06, S-SHO-06, S-ODO-07]. Most others show a single barcode field or nothing [U].
- Keyboard-first operation is documented in full by none. The best evidence is Lightspeed hotkeys with Enter-to-add [V S-LIG-03] and Odoo keyboard decimal entry [U S-ODO-01].
- Blind close is documented for Defontana and Loyverse [V S-DEF-09, S-LOY-07]. Odoo documents a maximum-difference rule that requires a manager [V S-ODO-02].

## 7. Product master and pricing

How each competitor models product, variant, presentation and unit of measure (working definitions are in the README glossary). Competitors use these words differently. For example Odoo calls a presentation a "packaging", Square models it as a variation, Loyverse as a composite item.

| Competitor | Product and variant | Presentation | Unit of measure and conversion | Per-store pricing | Butter case (250 g sold, stock in kg) |
|---|---|---|---|---|---|
| Bsale | Product with variants, packs [V S-BSA-05] | No presentation entity, packs combine variants [V S-BSA-05; U entity] | No unit entity seen, `allowDecimal` for weighable [U S-BSA-05] | Default price list per branch [V S-BSA-02, S-BSA-08]. Item override [U] | Not documented [U S-BSA-05, S-BSA-07] |
| Defontana | One article entity, variants [U S-DEF-08] | Pack entity with member articles [V S-DEF-14] | UoM master shared with ERP, equivalences [V S-DEF-11] | Price lists advertised [C S-DEF-01]. Per-store [U] | Equivalence in principle, stock and cost not documented [U S-DEF-11] |
| Toteat | Menu and recipe model [V S-TOT-01]. Retail model [U] | [U] | [U] | [U] | [U S-TOT-01] |
| Vendus | Variation groups with own price, barcode, stock [V S-VEN-06] | [U S-VEN-08] | Free-form unit, decimals. No conversion table found [V S-VEN-08] | Availability per store [V S-VEN-08]. Price per store [U] | [U S-VEN-07, S-VEN-08] |
| Shopify POS | Product with variants [V S-SHO-06] | [U S-SHO-06] | Unit price measurement for display only [V S-SHO-07] | [U S-SHO-06] | [U S-SHO-06, S-SHO-09] |
| Odoo POS | Variants, pricelist rules by product, category, variant [V S-ODO-08] | Product-specific packaging with quantity, UoM, barcode [V S-ODO-07] | UoM categories with a reference unit. Stock tracked in the product UoM (the sold unit), purchase UoM separate [V S-ODO-06] | Pricelists selectable per POS with a default [V S-ODO-08] | Mechanism exists via weight UoM categories. A 250 g POS line over kg stock not documented [U S-ODO-06, S-ODO-07] |
| Lightspeed | Standard, variant, composite [V S-LIG-08] | [U S-LIG-05] | Price per unit of measure on weighted products [V S-LIG-05]. Conversion table [U] | Price Books per outlet, group, dates, tiers [V S-LIG-07] | Fractional sale documented [V S-LIG-05]. 250 g presentation linked to kg stock [U S-LIG-05] |
| Oracle Xstore | Style items, kits, attached, serialized [V S-MIC-03] | [U S-MIC-03] | [U S-MIC-03] | [U S-MIC-04] | [U S-MIC-03] |
| NCR Voyix | [U S-NCR-02] | [U S-NCR-02] | [U S-NCR-02] | "Single source of truth" claimed [C S-NCR-01] | [U S-NCR-02] |
| Square | Item, variations (SKU, price) [V S-SQU-04, S-SQU-10] | Additional variations with their own unit, linked by stock conversion [V S-SQU-04] | Measurement units. The stockable variation carries inventory, sellable-only variations derive from it by rate [V S-SQU-04] | Location price overrides, Dashboard only [V S-SQU-10] | Bottle and glass pattern (2 glasses reduce stock by 2/5 bottle) [V S-SQU-04, S-SQU-06]. A weight example [U S-SQU-04] |
| Loyverse | Item, up to 3 options, 200 variants, per-variant SKU, barcode, price, cost [V S-LOY-11] | No presentation entity, boxes and packs are separate composite items [V S-LOY-20, S-LOY-21] | Sold by piece or weight. No general conversion table [V S-LOY-05; U S-LOY-19] | Price, stock, tax per store [V S-LOY-06, S-LOY-13] | Base item plus composite with a quantity of the base (0.5 L example) [V S-LOY-19, S-LOY-21]. Butter mapping is an analyst reading [U S-LOY-19]. Box of 25 disassembled into pieces [V S-LOY-20] |
| Added candidates | [U S-ADD-01, S-ADD-02, S-ADD-03] | [U] | [U] | [U] | [U] |

Observations:
- Three competitors document a base-unit rule: Odoo (stock in the product's UoM) [V S-ODO-06], Square (the stockable variation holds stock) [V S-SQU-04], Loyverse (base item holds stock, composite draws from it) [V S-LOY-19, S-LOY-21].
- No competitor documents the exact butter example (bought per kg, stored in kg, sold as 250 g units) with receipt, cost and inventory-difference behaviour. The closest are Loyverse, Square and Odoo, each by a different mechanism. Cost per presentation is documented only for Loyverse composites [V S-LOY-21].
- Per-store pricing with evidence: Loyverse, Square, Lightspeed (Price Books by outlet), Odoo (pricelists per POS), Bsale (list per branch). Other competitors: not documented [U].
- Tax-inclusive price handling: Vendus prices are VAT-inclusive [V S-VEN-08], Defontana offers a gross-invoice option [V S-DEF-09], Loyverse taxes can be included or added per item and store [V S-LOY-13], Lightspeed describes inclusive or exclusive display by region [U S-LIG-09].

## 8. Multi-tenant, multi-store, multi-terminal

| Competitor | Account | Store | Terminal | Configurable per level | Tenant isolation |
|---|---|---|---|---|---|
| Bsale | Company instance (`cpnId`) in webhooks [V S-BSA-12] | Branch with default price list, optional warehouses [V S-BSA-06, S-BSA-08] | Registers inside a POS, unlimited on Estándar and Full [V S-BSA-01, S-BSA-02] | Cash-close mode per issuer or branch [V S-BSA-09]. Other levels [U] | [U] |
| Defontana | Company account of the ERP. Users tied to RUT (Chile profile) [V S-DEF-09] | Local with a warehouse. Roles per local [V S-DEF-09, S-DEF-16] | Register per local (Sale, Pre-sale, Mixed) [V S-DEF-03, S-DEF-09] | Documents and payment methods at account level, roles per local [V S-DEF-09] | [U] |
| Toteat | Account with several locations [V S-TOT-01] | Locations, transfers in Corporativo [V S-TOT-01] | Devices, unlimited [V S-TOT-01] | [U S-TOT-02] | [U] |
| Vendus | Account with users (Base 2, Flex 5, Pro unlimited) [V S-VEN-04] | One invoicing series, registers, stock source, product availability [V S-VEN-02, S-VEN-05, S-VEN-08] | Register under a store, extra POS billed as subscription [V S-VEN-02, S-VEN-04] | Permission levels advertised [C S-VEN-01, S-VEN-10] | [U S-VEN-04] |
| Shopify POS | Shop is the tenant, multi-country needs separate shops unless a plan feature not opened applies [U S-SHO-02] | Location. POS Pro priced per location [V S-SHO-02] | POS device with register and cash drawer APIs [V S-SHO-04] | Staff roles in POS Pro [V S-SHO-02, S-SHO-04] | [U] |
| Odoo POS | Database. Multi-company on Custom, text conflicts [V S-ODO-12; U] | POS configuration per shop: pricelists, payment methods, devices, price control, cash difference [V S-ODO-02, S-ODO-08] | Register session in a browser, employee access levels (Supervised, Restrictive, Cashier, Manager) [V S-ODO-01, S-ODO-02] | Packagings can be limited to one company [V S-ODO-07] | Not described [U S-ODO-12] |
| Lightspeed | One account per retailer, retailer id in API, MFA [V S-LIG-07, S-LIG-08] | Outlet: default tax, currency, price display, time zone, Price Books, stock [V S-LIG-07, S-LIG-09] | Register under an outlet [V S-LIG-03, S-LIG-08] | Store currency versus outlet currency, which wins [U S-LIG-07, S-LIG-08]. Custom user roles [V S-LIG-02] | [U] |
| Oracle MICROS | Xstore Office manages many installations [V S-MIC-04]. SaaS tenant model [U] | Xstore: store settings per store. Simphony: enterprise, property, revenue center, zone [V S-MIC-02, S-MIC-06] | Mixed device types, servers chosen by device configuration [V S-MIC-01, S-MIC-04] | Menus configurable per store settings [V S-MIC-02] | [U] |
| NCR Voyix | Chain-oriented central control [C S-NCR-01, S-NCR-02]. Account model [U] | [C S-NCR-02] | Lanes [C S-NCR-02] | [U] | [U] |
| Square | Master account, up to 300 locations [V S-SQU-11] | Location with own profile, hours, bank account, time zone, language, optional copy of another location's item library [V S-SQU-11] | Device by device code and mode, cannot switch location [V S-SQU-11] | Currency per location, seller tied to country for payments [V S-SQU-03] | [U S-SQU-11] |
| Loyverse | One account owns stores, items, customers, employees [V S-LOY-06] | Per-store price, stock, taxes, employee access, reports [V S-LOY-06, S-LOY-13] | POS devices assigned to a store. Terminal-level configuration [U S-LOY-06] | Customers central, history only for the current store. Access rights paid [V S-LOY-03, S-LOY-06] | [U] |
| Zplus (added) | Claims multi-tenant, data isolated per business [C S-ADD-01] | Multi-store module [V S-ADD-01] | [U S-ADD-01] | [U] | [C S-ADD-01] |

Cross-vendor pattern: tax lists, document types and payment methods are set at account level, while roles and price lists attach to locals or branches. Terminal-level configuration is rarely documented [V S-DEF-09, S-BSA-08, S-LOY-06]. Isolation between SaaS tenants is not described by any competitor except a marketing claim by Zplus [C S-ADD-01].

## 9. Offline: sales and fiscal issuance, analysed separately

Offline sales and offline fiscal issuance are different capabilities. A product can keep selling while the legal document waits.

### 9.1 Offline sales

| Competitor | Mode and scope | What does not work offline | Sync behaviour |
|---|---|---|---|
| Bsale | App: price finder only [V S-BSA-04]. Web POS [U] | Other app functions need a connection [V S-BSA-04] | [U S-BSA-04] |
| Defontana | S.O.S.: data downloaded beforehand, device configured as register, keeps selling [V S-DEF-02, S-DEF-03] | Shift close fails while offline sales are unsynced [V S-DEF-04] | Stored locally "suspended", sent automatically or manually after reconnect [V S-DEF-03, S-DEF-04]. Duplicate prevention [U S-DEF-04] |
| Toteat | Listed in all plans [V S-TOT-01, S-TOT-02]. Scope [U] | [U] | [U] |
| Vendus | None [C S-VEN-03, S-VEN-10] | Everything [C S-VEN-03] | Not applicable [U S-VEN-02] |
| Shopify POS | Offline checkout per device, optional offline card payments [V S-SHO-03]. Works: cash, preset methods, cached products, printing, scanners [C S-SHO-08] | Tap to Pay, keyed cards, new products or customers, real-time inventory [C S-SHO-08]. Extension direct API access and app authentication [V S-SHO-04] | Orders upload on reconnect, each device on its own, timestamps [C S-SHO-08]. Offline card is authorized on upload, merchant carries the loss [C S-SHO-08] |
| Odoo POS | Order creation and management from browser cache (docs 20.0) [V S-ODO-02] | Invoices, new customers, payment terminals, live stock, on-demand data [V S-ODO-02] | Sync on reconnect. Do not close or reload the browser before sync [V S-ODO-02]. Conflicts and idempotency [U] |
| Lightspeed | Backup mode, not a full offline solution. Browser: Sales and Status pages. iPad: Sell screen [V S-LIG-03] | Edit customers, gift cards, loyalty, stock levels, product search by name [V S-LIG-03]. Integrated card payments [V S-LIG-04] | Check every 2 minutes, auto sync, "Retry errored sales". Idempotency [U S-LIG-03] |
| Oracle | Xstore: manual basic sales and returns with limited tenders, UUID QR receipt, review before close [V S-MIC-01]. Offline sales matrix tablet and handheld only [V S-MIC-02]. Simphony: local cache, local DataStore [V S-MIC-05] | Simphony offline financial reports omit returns, voids and net sales totals [V S-MIC-05] | Simphony replays to the central database until the queue is empty [V S-MIC-05]. Xstore other clients [U S-MIC-02] |
| NCR Voyix | Marketing only [C S-NCR-02]. Access limit, see section 2 | [U] | [U] |
| Square | Offline cash and card payments, auto start when connectivity is lost [V S-SQU-01] | EBT, Afterpay, Cash App Pay, gift cards, Tap to Pay, keyed cards [V S-SQU-01] | Upload on reconnect, pending expire after 72 hours, offline session ends after 24 hours on Reader and Stand hardware, no refunds until uploaded, offline sales applied in time order for inventory [V S-SQU-01, S-SQU-02, S-SQU-05] |
| Loyverse | Sales and shifts continue [V S-LOY-01] | Refunds, customer registration and edits, card terminals, stock display, cross-device open tickets [V S-LOY-01, S-LOY-08] | "Unsynced" receipts, automatic sync, sign-out blocked until synced [V S-LOY-01]. Duplicates and conflicts [U] |
| Zplus, Pudú, Aces (added) | Offline claimed by each [C S-ADD-01, S-ADD-02, S-ADD-03] | [U] | Sync on reconnect claimed [C S-ADD-01, S-ADD-02] |

### 9.2 Offline fiscal issuance

| Competitor | What is documented | Tag and sources |
|---|---|---|
| Bsale | Not documented. The API document model carries fields for SII reporting, which suggests server-side issuance (analyst inference) | [U S-BSA-06] |
| Defontana | Documents are sent to the server after reconnect and are "issued correctly" only after sync. Issuance is deferred, not completed at the counter. Whether a folio is assigned or the document signed on the terminal offline is not documented. What the customer receives offline is not documented | [V S-DEF-03, S-DEF-04; U folio handling, customer copy] |
| Toteat | Marketing says invoicing continues and updates on reconnect. Whether the document is signed offline or deferred is not stated, and the page is from the Mexican-locale site | [C S-TOT-03; U] |
| Vendus | Not applicable, no offline sales | [U S-VEN-03] |
| Shopify POS | Nothing found. Fiscal documents come from third-party apps | [U S-SHO-04] |
| Odoo POS | Generic rule: invoices requested offline are generated after reconnect. Chile and Mexico specifics, and offline folio use from a local CAF (Chile profile), are not described | [V S-ODO-02; U S-ODO-10, S-ODO-11] |
| Lightspeed | No fiscal concept in the offline documentation. Mexico marketing claims CFDI at the time of sale, offline unknown | [U S-LIG-03, S-LIG-04; C S-LIG-11] |
| Oracle | Not described for Xstore or Simphony | [U S-MIC-01, S-MIC-05] |
| NCR Voyix | Not documented (access limit) | [U S-NCR-01, S-NCR-02] |
| Square | No fiscal document issuing described | [U S-SQU-01] |
| Loyverse | No native fiscal document. Mexico self-invoicing app is fed by a webhook after each sale, which implies it works after the sale (analyst inference) | [U S-LOY-16] |
| Zplus | Claims tax documents are sent to SII as soon as there is a network | [C S-ADD-01] |
| Pudú | Claims a "contingency" module, no detail on folios or documents offline | [C S-ADD-02] |
| Aces | Claims boletas keep being issued to SII if internet drops. Landing page only | [C S-ADD-03; U] |

Reading: the only vendor documentation that explicitly describes keeping sales going while deferring the fiscal document to sync is Defontana [V S-DEF-03, S-DEF-04]. Odoo documents a generic after-reconnect rule [V S-ODO-02]. No competitor documents folio assignment or signing on a terminal with no connectivity [U]. Absence from the pages opened is not proof that no vendor does it.

### 9.3 What the regulators say (Chile profile and Mexico profile)

Chile profile (SII, Chilean tax authority). Resolution texts were not opened.

| Topic | Position found | Tag and sources |
|---|---|---|
| Power cut or other sporadic cause | Issue one summary electronic boleta for the contingency period after recovery. Individual copies later, on request | [V S-SII-01] |
| "Justified contingency" | Manual boleta allowed. The term is not defined on the page | [V S-SII-02] |
| SII's own mobile app with intermittent internet | Keeps issuing. Boleta without electronic stamp. Folios from independently downloaded ranges, jumps may occur, correlative folios not required (this FAQ concerns the SII system) | [V S-SII-03, S-SII-05, S-SII-06] |
| Certified third-party POS with no connection at all | No SII page found on issuing against locally held folios, for how long, and when to submit | [U] |
| Submission | Every boleta must be sent to the SII per the resolution annex. A news summary says "immediately". The timing rule and how it applies offline were not found | [V S-SII-07, S-SII-10; U timing] |
| Factura contingency | Issue after recovery stating the original issue date. Pre-stamped paper cannot be used. Offline DTE mode is possible if the solution supports it | [V S-SII-11] |
| CAF (Chile profile) | Requested by the authorized signatory in the quantity asked. Kept in safe custody. Unused folios must be annulled. Validity six months for CAFs authorized from 2018-07-01. Expired CAF folios are rejected on reception | [V S-SII-04, S-SII-14, S-SII-15] |
| CAF scope and terminals (Chile profile) | Whether CAFs are separate per establishment or point of sale, whether one CAF may be split across terminals, offline signing rules. No page states a unique-folio-per-terminal rule. That rule in the brief is a design constraint, not an SII text opened | [U] |
| Conflicting pages (Chile profile) | A six-month validity FAQ and a 24-month "old CAF" warning are not reconciled in the opened text. A search-only snippet contradicts the elimination of the daily sales summary | [U S-SII-12, S-SII-14; U-16] |

Mexico profile (SAT, Mexican tax authority). The `omawww.sat.gob.mx` host did not open.

| Topic | Position found | Tag and sources |
|---|---|---|
| PAC role | A PAC (certified stamping provider) validates the XML, sends SAT a copy and stamps ("timbra") it, which makes it a valid invoice | [V S-MEX-01] |
| Offline implication | Because a PAC must certify the XML, a named-customer CFDI cannot complete with no connectivity. A POS can queue and stamp on reconnect, within the issue-date freshness window if the 72-hour rule holds | [U S-MEX-01, S-MEX-07] |
| Issue-date window | PAC validates that the issue date is not older than 72 hours, local time of the issue place. Source is a PAC vendor page | [C S-MEX-07] |
| Real-time stamping of every sale | No opened SAT page states such a rule | [U S-MEX-04] |
| Public-in-general sales (Mexico profile) | A daily, weekly or monthly global CFDI may list the period's operations, backed by receipts from the point-of-sale system. Receipt forms allowed include electronic registering equipment with daily accounting. CFDI to SAT or PCCFDI within 24 hours after the period closes. No receipt obliged below MXN 100.00 if the buyer does not ask. IVA and IEPS separated in global CFDI | [V S-MEX-04] |
| Cancellation | Four reason codes. Receiver acceptance within three business days in some cases, silence counts as acceptance. Public-in-general operations are in the no-acceptance list | [V S-MEX-02; U S-MEX-03 for the full list] |
| Rule numbering | Page title "Regla 2.7.1.21", URL slug 2.7.1.24, text cites RMF 2024. Check the current year before relying on the number | [U S-MEX-04] |

## 10. Chile and Mexico lens

### 10.1 Who supports Chilean and Mexican fiscal documents

| Competitor | Chile (boleta, factura, nota de crédito via SII) | Mexico (CFDI) |
|---|---|---|
| Bsale | Documents in plan, SII lists "Bsale Chile" [V S-BSA-14, S-SII-19]. CAF and folio handling not documented [U] | CFDI quotas and self-invoicing in plans [V S-BSA-10]. PAC detail [U] |
| Defontana | Documents and CAF import documented [V S-DEF-09, S-DEF-12, S-DEF-15]. On the SII provider page [U S-SII-19] | SAT connection advertised [C S-DEF-05]. CFDI detail [U] |
| Toteat | Boleta and factura, credit notes via DTEadmin. SII lists "TOTEAT S.A." [V S-TOT-01, S-TOT-07, S-SII-19] | E-invoicing module sold. CFDI, PAC, SAT not named [V S-TOT-02; U] |
| Vendus | [U S-VEN-01, S-VEN-04] | [U S-VEN-01, S-VEN-04] |
| Shopify POS | Native [U S-SHO-02]. Third-party app listing [C S-SHO-10] | Native [U]. Third-party app listing "CFDI Express" [C S-SHO-11] |
| Odoo POS | Module with boleta, factura, credit note. Requires completed SII certification [V S-ODO-10] | Module with CFDI 4.0, PAC, global invoice, self-invoicing [V S-ODO-11] |
| Lightspeed | Lists Chile among countries on a Mexico page, no SII document stated [C S-LIG-10; U S-LIG-08] | Marketing claims CFDI, global invoice, credit notes [C S-LIG-11]. Help center [U S-LIG-08, S-LIG-09] |
| Oracle | Country pack [U S-MIC-02, S-MIC-04] | Country pack [U S-MIC-02, S-MIC-04] |
| NCR Voyix | [U S-NCR-01, S-NCR-02] | [U S-NCR-01, S-NCR-02] |
| Square | Payments not available [V S-SQU-03]. SII [U] | Payments not available [V S-SQU-03]. CFDI [U] |
| Loyverse | None found [U S-LOY-02, S-LOY-17] | Third-party self-invoicing app, webhook fed [C S-LOY-16, S-LOY-18] |
| Zplus, Pudú, Aces (added) | Claim boleta and factura to SII [C S-ADD-01, S-ADD-02, S-ADD-03] | [U] |

Only Bsale and Odoo document both Chile and Mexico fiscal documents in official sources opened [V S-BSA-10, S-BSA-14, S-ODO-10, S-ODO-11]. Oracle documents country packs as a concept (Brazil, France named) [V S-MIC-02, S-MIC-04]. No Mexico-only POS vendor was assessed, and no other Mexican POS vendor documentation was opened [U].

### 10.2 Per-country configurable dimensions

This table is a design inference from the evidence above. It is not a factual claim about any vendor or regulator, the table as a whole is inference. Only the example Chile and Mexico cells carry tags, for the cited facts they restate, and those tags are not counted in the evidence totals. The generic column is the requirement (X4). Chile and Mexico columns are example profiles only. The last column lists the evidence rows each dimension rests on.

| Dimension | What must be configurable per country (or per legal entity) | Chile profile example | Mexico profile example | Evidence basis |
|---|---|---|---|---|
| Tax documents | Catalogue of issuable document types, which are mandatory, which are per-transaction versus summarizing (global or period), issue and submission timing, whether a type can be queued offline | Boleta, factura, nota de crédito. Summary boleta after a contingency [V S-SII-01, S-SII-11] | CFDI of income and of credit, global CFDI [V S-MEX-02, S-MEX-04] | 9.3, 10.1 |
| Document lifecycle | Issue, stamp or certify, submit, cancel or correct, and who does each step (own system, tax authority portal, PAC) | Submit to SII, no PAC [V S-SII-10] | PAC certifies, SAT gets a copy, cancellation with receiver acceptance [V S-MEX-01, S-MEX-02] | 9.3 |
| Numbering authority | Who allocates numbers and in what form, validity and exhaustion, gap tolerance, central or local issue | CAF ranges per document type, expiry, annulment of unused folios, gaps tolerated in the SII's own system [V S-SII-03, S-SII-04, S-SII-14] | The PAC validates, sends SAT a copy and stamps ("timbra o certifica") the CFDI [V S-MEX-01]. Assignment of a fiscal folio (UUID) at stamping, and local series as an issuer choice, are not stated in the opened pages [U] | 9.3, Odoo [V S-ODO-10] |
| Taxes | Tax types, rates, effective dates, inclusive or exclusive display, separate tax lines, exemptions, per-product and per-store overrides | VAT amount shown separately on the boleta [V S-SII-10] | General IVA rate 16%, charged separately [V S-MEX-05]. 0%, exempt and border rate [U] | 7, 9.3 |
| Currency | Base currency, minor-unit digits, optional foreign currency, exchange-rate source | Chilean peso. Decimal handling [U] | MXN primary, foreign-currency invoices possible, per vendor documentation [C S-MEX-06] | 9.3 |
| Rounding | Rounding point (line, tax line, document), method, cash rounding, whether the fiscal document must equal the displayed total | [U] | Odoo adds a rounding line that changes the amount paid but not the CFDI amount [V S-ODO-11]. SAT rule [U] | 7 |
| Fiscal rules | Thresholds under which a document is optional, contingency policy, mandatory customer data, retention, receipt copy duty, stamp optionality | Copy to the customer at each in-person sale. Electronic stamp on the representation optional [V S-SII-06, S-SII-17] | No document below MXN 100.00 if not requested. 24 hours to send the global CFDI after period close [V S-MEX-04] | 9.3 |
| Customer identification | Required fields per document type, generic identifiers for anonymous sales | Generic final-consumer identifier used by Odoo (Chile profile) [V S-ODO-10]. Details for copies requested after a contingency [V S-SII-01] | Generic public-in-general customer for global invoices [V S-MEX-04, S-ODO-11] | 10.1 |
| Certification and credentials | Per-tenant or per-legal-entity certificates, signatory authorization, software certification status, authority or PAC credentials | Digital certificate of the legal representative, SII certification of own software [V S-SII-08, S-SII-16] | Digital seal certificate and PAC account [V S-ODO-11; U S-MEX-01 for SAT prerequisites] | 9.3 |
| Offline and contingency policy | What can be sold, issued, deferred, maximum offline duration, summary documents after recovery | Summary boleta, manual boleta in justified contingency [V S-SII-01, S-SII-02] | Queue named-customer CFDI for stamping, public sales into global CFDI [U S-MEX-01; V S-MEX-04] | 9.1, 9.2, 9.3 |
| Calendar and time | Time zone per store and tax-calendar rules for deadlines | [U] | Local time of the issue place, PAC freshness check (claimed) [C S-MEX-07] | 9.3 |
| Legal entity versus tenant | A tenant may own several legal entities in several countries. Series, certificates and numbering authorizations bind to the legal entity and establishment, not to the tenant | CAF scope per establishment [U] | Issue place scope [C S-MEX-07] | 8, 9.3 |
| Language and receipt layout | Mandatory receipt texts, stamp or QR content, language | Stamp optional on the boleta [V S-SII-06] | CFDI representation requirements not opened [U] | 9.3 |

Oracle's "Country Packs" and Odoo's per-country localization modules are existing precedents for packaging country rules separately from the POS core [V S-MIC-02, S-MIC-04, S-ODO-10, S-ODO-11]. Vendus shows the same idea for Portugal (server-assigned series per store, SAF-T) [V S-VEN-02].

## 11. Conclusions

Basis labels: V means the conclusion rests mainly on VERIFIED statements, C mainly on CLAIMED, U mainly on UNCONFIRMED statements or on analyst inference. A conclusion that is an inference from absence is always U. Row references point to the matrices (5.1 = Matrix A, 5.2 = Matrix B) and to sections 6 to 10.

### 11.1 Standard features (what nearly every competitor offers)

| # | Feature | Evidence | Basis |
|---|---|---|---|
| a1 | Several stores or locations under one account | Bsale, Defontana, Toteat (Corporativo), Vendus (Pro), Shopify, Odoo, Lightspeed, Oracle, Square, Loyverse (Matrix A, Branches; section 8) [V S-BSA-02, S-DEF-01, S-TOT-01, S-VEN-04, S-SHO-02, S-ODO-02, S-LIG-07, S-MIC-04, S-SQU-11, S-LOY-06] | V |
| a2 | Barcode scanning that adds the item to the sale | Section 6 [V S-DEF-16, S-VEN-09, S-ODO-05, S-LIG-06, S-MIC-03, S-SQU-06, S-LOY-09] | V |
| a3 | Till or shift open and close with cash in and out | Section 6 [V S-BSA-09, S-DEF-09, S-ODO-02, S-LIG-08, S-MIC-02, S-SQU-13, S-LOY-07] | V |
| a4 | Per-store or per-outlet price or price-list control | Section 7 [V S-BSA-08, S-ODO-08, S-LIG-07, S-SQU-10, S-LOY-06] | V |
| a5 | Mobile or tablet app and an API or webhooks | Matrix B [V S-BSA-04, S-BSA-12, S-SHO-04, S-LIG-07, S-SQU-03, S-LOY-15] | V |
| a6 | Weighted-item selling via scale barcodes or manual weight | Section 6 [V S-BSA-07, S-DEF-07, S-ODO-04, S-LIG-06, S-MIC-03, S-SQU-07, S-LOY-04] | V |
| a7 | Offline selling is not standard. Documented in full only by a minority, limited or partial by the rest | Section 9.1 [V S-DEF-03, S-LOY-01, S-ODO-02, S-LIG-03, S-SQU-01; C S-VEN-03; S-LIG-03 not re-verified, manual browser check needed] | V for the individual limits, U for the generalisation |

### 11.2 Competitive advantages observed

| # | Advantage | Held by | Basis |
|---|---|---|---|
| b1 | Free core POS with free multi-store and detailed offline selling | Loyverse (Matrix A row 11; section 9.1) [V S-LOY-01, S-LOY-03] | V |
| b2 | Fiscal localization as separate modules for Chile and Mexico inside an ERP | Odoo (section 10.1) [V S-ODO-10, S-ODO-11] | V |
| b3 | Offline mode that defers the fiscal document until sync and blocks shift close until synced | Defontana (section 9.2) [V S-DEF-03, S-DEF-04] | V |
| b4 | Stock conversion between a stockable and sellable-only variations | Square (section 7) [V S-SQU-04] | V |
| b5 | Several typed barcodes per product, Price Books with dates and tiers | Lightspeed (sections 6, 7) [V S-LIG-06, S-LIG-07] | V |
| b6 | Open API and webhooks, unlimited users and registers at a fixed UF price in Chile | Bsale (Matrix A row 1) [V S-BSA-02, S-BSA-12] | V |
| b7 | Country packs as a documented concept | Oracle (section 10.2) [V S-MIC-02, S-MIC-04] | V |
| b8 | Scale-barcode nomenclature with weight, price and discount patterns that can be extended | Odoo (section 6) [V S-ODO-04] | V |

### 11.3 Gaps (what competitors do not offer or document, or do poorly)

Gaps are statements about the documents opened. They are inferences from absence and carry the tag U unless a VERIFIED statement states the limit itself.

| # | Gap | Evidence | Tag and basis |
|---|---|---|---|
| c1 | No competitor documents folio assignment or signing of a fiscal document on a terminal with no connectivity. Defontana documents deferral, Odoo a generic after-reconnect rule | Section 9.2 [V S-DEF-03, S-DEF-04, S-ODO-02] | U for the gap, V for the deferral statements. NCR Voyix and Shopify gaps are access limits |
| c2 | No competitor documents the butter case end to end (kg in, kg stock, 250 g sold, cost per presentation, inventory differences). Three offer a mechanism by pattern (Loyverse, Square, Odoo) | Section 7 [V S-LOY-19, S-SQU-04, S-ODO-06; U butter mapping] | U |
| c3 | Offline sales scope is limited by product design: Lightspeed backup mode, Loyverse no refunds and no stock view, Odoo no invoices, Square 72-hour expiry of pending payments and a 24-hour offline session on Reader and Stand hardware, Shopify and Square offline card risk carried by the merchant | Section 9.1 [V S-LIG-03, S-LOY-01, S-ODO-02, S-SQU-01; C S-SHO-08] | V for the limits |
| c4 | Idempotency and duplicate-sale prevention on sync are not described by Defontana, Loyverse, Odoo or Lightspeed | Section 9.1 [U S-DEF-04, S-LOY-01, S-ODO-02, S-LIG-03] | U |
| c5 | Scale-barcode support is partial and per vendor: Bsale and Loyverse weight only, Square price only, Lightspeed one store-wide setting, Shopify no native support per merchants | Section 6 [V S-BSA-07, S-LOY-04, S-SQU-07, S-LIG-06; C S-SHO-09] | V for formats, C for Shopify |
| c6 | Multiple barcodes per sellable item are not documented for Bsale, Defontana, Vendus, Loyverse, Square | Section 6 [U S-BSA-05, S-DEF-16, S-LOY-12; V S-VEN-08] | U |
| c7 | Terminal-level configuration is rarely documented. Per-store pricing is not documented for Defontana, Toteat, Vendus, Shopify, Oracle | Sections 7, 8 [V S-DEF-09, S-BSA-08, S-LOY-06; U] | U |
| c8 | Few products serve Chile and Mexico fiscal rules with official documentation, and only as ERP modules (Odoo) or plan items (Bsale) | Section 10.1 [V S-ODO-10, S-ODO-11, S-BSA-10, S-BSA-14] | U for the gap |
| c9 | Keyboard-first operation is documented in full by none | Section 6 [V S-LIG-03; U S-ODO-01] | U |
| c10 | Supermarket checkout evidence is thin for Toteat (restaurant), Shopify (mobile and tablet focus), Vendus (no offline), and unreachable for NCR Voyix | Sections 4, 6 [V S-TOT-01; C S-NCR-02; U] | U. Partly an access limit |

### 11.4 Differentiation opportunities

These are opportunities inferred from the gaps. They are not features of any competitor and have not been validated with customers.

| # | Opportunity | Rests on | Tag and basis |
|---|---|---|---|
| d1 | Offline selling that stays complete (refunds, customers, stock view) with a per-country offline fiscal policy | c1, c3, section 9.3 | U (inference) |
| d2 | Country behaviour as configuration with a Chile profile first and a Mexico profile next, bound to the legal entity | c8, section 10.2, Oracle country packs and Odoo localizations [V S-MIC-02, S-ODO-10] | U (inference), precedents V |
| d3 | A product model in which presentations (box, pack, fraction) convert to one stock unit, with multiple barcodes per presentation | c2, c6, Square and Odoo patterns [V S-SQU-04, S-ODO-07] | U (inference) |
| d4 | Documented duplicate-sale protection and visible sync status for the cashier | c4 | U (inference) |
| d5 | Configurable scale-barcode patterns (weight or price, digits, prefix) | c5 [V S-BSA-07, S-DEF-07, S-LOY-04, S-ODO-04, S-LIG-06, S-SQU-07] | V for the format variety, U for the opportunity |
| d6 | Exclusive fiscal-number ranges per terminal as a visible, auditable feature | c1, section 9.3 CAF (Chile profile) and Odoo allocation not described [U S-ODO-10] | U (inference) |

### 11.5 Proposed positioning statement

A multi-tenant, offline-first checkout platform for supermarkets that treats the fiscal rules of each country as configuration, starting with Chile and ready for Mexico, and keeps a precise product model (presentations, units, scale barcodes) behind a fast scan-first till.

Basis: positioning is an analyst proposal derived from gaps c1 to c8. It rests mainly on UNCONFIRMED inference. The VERIFIED parts are the competitor limits in section 9 and the precedents in 11.2. It needs user review (Q10 commercial model and Q8 scale are open).

### 11.6 Match, Improve, Differentiate

| Column | Item | Evidence behind it | Tag | Rows and sources |
|---|---|---|---|---|
| Match | Scan-to-add with repeat-scan quantity increment | Loyverse and Odoo document it | V | Section 6 [V S-LOY-09, S-ODO-02] |
| Match | Weighted items by scale barcode and manual weight entry | Seven competitors document one or both | V | Section 6, a6 [V S-LOY-04, S-ODO-04, S-LIG-06, S-SQU-07] |
| Match | Suspend and recall of a sale | Defontana, Odoo, Lightspeed, Oracle, Square, Loyverse | V | Section 6 [V S-DEF-13, S-ODO-02, S-LIG-08, S-MIC-02, S-SQU-12, S-LOY-01] |
| Match | Till open and close with expected versus actual cash and blind close by role | Loyverse, Defontana, Odoo | V | Section 6 [V S-LOY-07, S-DEF-09, S-ODO-02] |
| Match | Per-store price and stock | Loyverse, Square, Lightspeed, Odoo | V | Section 7 [V S-LOY-06, S-SQU-10, S-LIG-07, S-ODO-08] |
| Match | API and webhooks | Bsale, Loyverse, Square, Lightspeed | V | Matrix B [V S-BSA-12, S-LOY-15, S-SQU-03, S-LIG-07] |
| Improve | Offline sales scope: refunds, customer edits, stock view and longer than 24 hours (Square Reader and Stand sessions) or 72 hours (Square pending-payment expiry) | Loyverse, Odoo, Lightspeed, Square limits | V | Section 9.1, c3 [V S-LOY-01, S-ODO-02, S-LIG-03, S-SQU-01] |
| Improve | Barcode model: several barcodes per presentation of one product, beyond Lightspeed typed barcodes and Odoo packaging barcode | Single barcode field in several products | U for the single-barcode finding, V for Lightspeed and Odoo | Section 6, c6 [V S-LIG-06, S-ODO-07; U S-BSA-05, S-DEF-16] |
| Improve | Unit conversion so that stock and cost sit in one unit while the sold unit differs, with a documented end-to-end example | Patterns exist (Loyverse, Square, Odoo), no end-to-end example | V for patterns, U for end-to-end | Section 7, c2 [V S-LOY-19, S-SQU-04, S-ODO-06] |
| Improve | Scale barcode support: both weight and price, configurable | Partial coverage per vendor | V | Section 6, c5 [V S-BSA-07, S-LOY-04, S-SQU-07, S-LIG-06] |
| Differentiate | Per-country offline fiscal policy as configuration | No competitor documents it, Defontana documents deferral only | U (absence), V for deferral | Section 9.2, c1, d1 [V S-DEF-03, S-DEF-04] |
| Differentiate | Fiscal rules per country bound to the legal entity, Chile first then Mexico | Odoo and Bsale document both countries, Oracle country packs, none as a SaaS multi-tenant offering with legal-entity binding | U (inference), precedents V | Section 10, c8, d2 [V S-ODO-10, S-ODO-11, S-BSA-10, S-MIC-02] |
| Differentiate | Visible duplicate-sale protection and per-terminal fiscal-number ranges | Not described by the competitors that document offline | U | Section 9.1, c4, d4, d6 [U S-DEF-04, S-ODO-10] |

## 12. Evidence totals per competitor

Counts are of tagged statements in the three research notes, not of cells in the matrices above. They tell how much of each competitor's evidence is VERIFIED. They are not a quality score of the product.

Unit: Group A counts tag assignments (a row with two tags, for example "VERIFIED (app); UNCONFIRMED (web POS)", counts once per tag). Group B and C count one tag per table row (the note's count of statement rows). The profile, offline, checkout, product master, tenant and fiscal tables of each competitor are all included. Design-inference tables are not counted.

Sanity check done in this job: the tag columns of the research notes were recounted with a script (rows per competitor and tag occurrences). All counts match the notes, with one difference. The Oracle MICROS note reports UNCONFIRMED 15 and total 51. The recount of the Oracle statement tables gives UNCONFIRMED 14 and total 50 (VERIFIED 33 and CLAIMED 3 unchanged). The extra row in the note is probably the "MICROS Retail (older line)" row in the introductory product table, which is not a statement table. This document uses the recount (14 and 50).

| Competitor | Note | VERIFIED | CLAIMED | UNCONFIRMED | Total | VERIFIED share |
|---|---|---|---|---|---|---|
| Bsale | A | 40 | 5 | 22 | 67 | 60% |
| Defontana | A | 35 | 10 | 15 | 60 | 58% |
| Toteat | A | 22 | 8 | 26 | 56 | 39% |
| Vendus | B | 29 | 16 | 15 | 60 | 48% |
| Shopify POS | B | 26 | 15 | 16 | 57 | 46% |
| Odoo POS | B | 55 | 0 | 11 | 66 | 83% |
| Lightspeed | C | 40 | 7 | 14 | 61 | 66% |
| Oracle MICROS | C | 33 | 3 | 14 | 50 | 66% |
| NCR Voyix | C | 0 | 17 | 16 | 33 | 0% |
| Square | B | 42 | 0 | 10 | 52 | 81% |
| Loyverse | A | 42 | 11 | 14 | 67 | 63% |
| Subtotal, 11 brief competitors | | 364 | 92 | 173 | 629 | 58% |
| Zplus (added) | A, inline tags | 1 | 3 | 1 | 5 | 20% |
| Pudú (added) | A, inline tags | 1 | 3 | 1 | 5 | 20% |
| Aces (added) | A, inline tags | 0 | 3 | 2 | 5 | 0% |
| Subtotal, 3 added | | 2 | 9 | 4 | 15 | 13% |
| Reference only: SII (Chile regulator) | C | 28 | 0 | 7 | 35 | 80% |
| Reference only: SAT (Mexico regulator) | C | 16 | 3 | 16 | 35 | 46% |

Reading the totals:
- Odoo POS and Square have the highest VERIFIED share because their documentation is public and versioned. The share is not a measure of fit.
- NCR Voyix has no VERIFIED statement because its technical documentation was unreachable. This is an access limit.
- Shopify POS has a lower VERIFIED share on operational behaviour because every help-center page returned HTTP 403. Its VERIFIED rows come from the pricing page, the changelog and developer documentation.
- Toteat has the weakest technical evidence for retail use. Most retail-relevant cells are UNCONFIRMED.
- The added candidates rest on landing pages. Their few VERIFIED statements are price lists.
- Different tables in a note can restate the same fact. Totals are counts of tagged statements and double counting across the tables of one competitor is possible. They are not counts of independent facts.

## 13. Implications for later deliverables

These points flag what the later documents need to take from Phase 0. They are not decisions.

- Deliverable 2 (functional architecture): the dimensions in 10.2 are the starting list for the country-configuration model (F6). Chile and Mexico evidence is in sections 9.3 and 10.
- Deliverables 2 and 3: offline selling and offline fiscal issuance are separate concerns in every competitor reviewed. Defontana's deferral and the regulator pages in 9.3 are the only documented patterns, so the offline fiscal question stays open until the SII and SAT points in section 14 are confirmed.
- Deliverable 3: the idempotency and duplicate-sale gap (c4) and the numbering-authority handling (c1, 9.3) need explicit treatment, because no competitor documents them.
- Deliverable 4 (product master): section 7 gives how competitors use product, variant, presentation and unit of measure. The butter case has no documented end-to-end analogue (c2). Scale barcode patterns (c5) and multiple barcodes (c6) need an explicit approach.
- Deliverable 5 (roadmap): the market-data risk applies to this document itself. Competitor features and prices change, so entries need a refresh date.

## 14. Review gate

Status: in review. Phase 0 is not accepted until the user answers or waives the items below. The README status table shows Phase 0 as "in review". No later deliverable starts before acceptance.

### 14.1 Open questions for the user

1. Q6: Which competitors beyond the 11 matter to the business (for example local supermarket POS vendors, or Mexico-only vendors)? The three additions (Zplus, Pudú, Aces) are analyst choices. Keep, replace or drop them?
2. Q7: Hardware (scales with embedded-weight barcodes, thermal printers, scanners, payment terminals). Not assumed in this document.
3. Q8: Expected scale (tenants, stores, terminals, transactions per day). Not assumed.
4. Q9: Are boleta, factura and nota de crédito the only documents at checkout? Is an offline emission policy known to the business? Section 9 reports only what sources say.
5. Q10: Commercial model (per terminal, per store, per transaction). Competitor models are listed in Matrix A, none is adopted.
6. Q11: Languages and currencies beyond Spanish and the Chilean peso. Not assumed.
7. Q12: Data residency, personal data and card-data scope. Not assumed.
8. Q13: Is the job 002 recommendation (own price model with an SAP adapter) accepted? Not used in Phase 0.

### 14.2 Competitors with thin evidence

| Competitor | Why evidence is thin | What would raise it |
|---|---|---|
| NCR Voyix | Only two marketing pages opened. Technical documentation unreachable (TLS error, empty extraction). Access limit, not a vendor finding | Retry from another network or with a login |
| Shopify POS | All `help.shopify.com` pages returned HTTP 403. Offline detail is third-party. Access limit, not a vendor finding | Open the help-center offline and country pages, or capture them in a browser |
| Toteat | Restaurant product. No retail, offline-detail, API or data-model documentation found | Ask the vendor for retail documentation or drop it from the supermarket comparison |
| Vendus | No Chile or Mexico evidence. Offline and hardware partly landing-page FAQ | Confirm whether it sells outside Iberia, otherwise keep as a reference for country plug-ins only |
| Oracle MICROS | Guides on My Oracle Support need a login. No Chile or Mexico pack found. Prices not public | Login access, or a vendor conversation |
| Lightspeed | Pricing amounts not in the extracted text. Only X-Series assessed | Browser-rendered capture of the pricing page |
| Zplus, Pudú, Aces | Landing pages only | Vendor documentation or demos |

### 14.3 Items to confirm against regulators

1. SII, Res. Ex. 74/2020 Anexo 1 and folio (timbraje) resolutions: the boleta submission deadline, whether a third-party POS may issue offline against locally held folios, whether the numbering authorization scope is per establishment, and the meaning of "justified contingency" for boletas.
2. SII (Chile profile): reconcile the six-month CAF validity FAQ with the 24-month old-CAF warning, and the contradictory daily-summary FAQ seen only as a search snippet.
3. SAT: whether CFDI for named customers must be stamped at the time of sale, the 72-hour window, and the current rule number for public-in-general receipts.
4. Mexico profile: rounding rules and the 0%, exempt and border IVA rates. Not found in opened pages.

### 14.4 Housekeeping items for the reviewer

- S-LIG-03 (Lightspeed offline help page) returned HTTP 403 to QA and again at the time of the QA fixes. Not re-verified, manual browser check needed. Its tag is unchanged until a browser check is done.
- The id `S-SII-01` was used by two notes for different pages. The provider-list page is now `S-SII-19` (see `sources.md`).
- The Aces hardware-kit prices came from a store page and were first tagged V. They are now CLAIMED (QA finding F1), and the Aces software price is UNCONFIRMED because the page gives "desde 0,7 UF" and "1 UF" in different places.
- Square's row "Tax documents" in the research note carries a V tag for the fact that payments are not available in Chile or Mexico. This document uses V only for that fact and U for fiscal support.
- Group A counts tag assignments, groups B and C count rows. The difference is small (rows with two tags are rare).
