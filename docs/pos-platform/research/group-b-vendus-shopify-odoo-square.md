# Research group B: Vendus, Shopify POS, Odoo POS, Square POS

Status: draft research input for `00-market-analysis.md` (Deliverable 1, job 003-pos-platform-discovery). Not a deliverable by itself.
Analysis date (UTC): 2026-12-01. Every access date below is 2026-12-01 (`date -u +%F`).
Assumptions relied on: Q3 (no Comercial Castro sizing), Q5 (Chile and Mexico lens). Q6 to Q13 unanswered; this file adds no competitors.

## How to read this file

- Each competitor has a profile table with the 16 matrix fields (field, statement, tag, source ids), followed by extra tables: offline detail, supermarket checkout fit, product master and pricing, multi-tenant/store/terminal, fiscal support in Chile and Mexico.
- Tags: VERIFIED = official technical source opened in this job (docs, help center, API reference, pricing page). CLAIMED = marketing page or third party only. UNCONFIRMED = not found, unreachable, contradictory, or not opened. Default is UNCONFIRMED.
- Classification rule used: vendor documentation, help-center articles, API references and pricing pages are "official". Landing pages, landing-page FAQs, blog posts, app-store listings, community threads and reseller pages are CLAIMED at most. Search-result snippets of pages that were not opened are not used as evidence.
- Prices carry currency, billing period (when the page states it), plan, source id, access date 2026-12-01 and tag. Nothing is converted between currencies.
- Source ids are in the "Sources" section. Pages that returned errors are in "Unreachable".
- Odoo documentation is versioned. The version is stated in each source title (18.0, saas-18.3, 20.0, master). Behaviour in 20.0 may differ from 18.0.

---

## 1. Vendus (S-VEN)

### 1.1 Profile (16 matrix fields)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Name | Product is branded "Vendus" (POS page title "Vendus by Shine", Spanish site title "Cegid Vendus"). | VERIFIED | S-VEN-03, S-VEN-10 |
| Target market | Small businesses and independent professionals in food service, retail and services, in Portugal (vendus.pt, certified for the Portuguese tax authority AT) and Spain (vendus.es site exists). | CLAIMED | S-VEN-01, S-VEN-03, S-VEN-10 |
| Target market (reach) | "15,000 companies in 5 countries" (Spanish page) and "22 thousand clients" (Portuguese page) are self-reported figures that disagree with each other. Which five countries is not stated on the opened pages. | UNCONFIRMED | S-VEN-01, S-VEN-10 |
| Commercial model | Software subscription (SaaS). Vendus says it sells software only, no hardware, and has no minimum term. 30-day free trial. | CLAIMED | S-VEN-01, S-VEN-03, S-VEN-10 |
| Commercial model (price) | Plans and headline monthly price in EUR, excluding VAT ("acresce IVA"): Base EUR 9 per month, Flex EUR 17 per month, Pro EUR 22 per month (first value displayed per plan, labelled "/ Mês"). | VERIFIED | S-VEN-04, S-VEN-01 |
| Commercial model (price detail) | Two further, lower values are shown per plan (Base 8.33 and 6.25, Flex 16.33 and 10.83, Pro 21.67 and 15.83, EUR, "/ Mês"). The extracted page text does not say which billing term each applies to. | UNCONFIRMED | S-VEN-04 |
| Commercial model (extra POS) | Each additional POS or business unit is an additional subscription on top of the plan. | VERIFIED | S-VEN-04 |
| Offline capability | None. The vendor FAQ states the software is 100% online and cannot be used without an internet connection (Portuguese and Spanish pages). Not confirmed in help-center articles. | CLAIMED | S-VEN-03, S-VEN-10 |
| Inventory | Stock movements: entry, exit, update, transfer between stores/warehouses; minimum-stock alert; bulk and CSV updates; stock shared between stores; stock moves automatically on sale and on purchase documents; stock movement report. | VERIFIED | S-VEN-05 |
| Inventory (plan gating) | "Controlar stock" (stock control) is available only on the Pro plan; Pro lists purchases, stock and lots management. | VERIFIED | S-VEN-08, S-VEN-04 |
| Inventory (lots) | Lots and expiry dates are offered as a product option. | VERIFIED | S-VEN-08, S-VEN-04 |
| Products | Product fields: name, reference, one barcode field, description, image, variation type, goods class, category, brand, type (product/service/shipping), unit (custom or pre-existing), tax rate, price incl. VAT, stock control, stock type, lots/expiry, availability by store. Composite menu products exist. Bulk entry supported. | VERIFIED | S-VEN-08 |
| Products (variants) | Variation groups (for example colour and size). Each combination can have its own price, barcode and stock. | VERIFIED | S-VEN-06 |
| Prices | Product price (PVP) is entered VAT-inclusive. Variation combinations can override price. Discount coupons are advertised. Price lists, customer-segment prices and promotions with validity were not found. | UNCONFIRMED | S-VEN-08, S-VEN-06 |
| Branches | Multiple stores and warehouses per account. Each store corresponds to one invoicing series; several series require several stores and cash registers. | VERIFIED | S-VEN-02, S-VEN-05 |
| Branches (plan) | Multi-warehouse and multi-store appear in the Pro column of the pricing comparison. | VERIFIED | S-VEN-04 |
| Terminals | "Caixas" (registers) belong to a store. Multiple POS are a Pro feature. | VERIFIED | S-VEN-02, S-VEN-04 |
| Terminals (simultaneous devices) | Simultaneous use on tablet and PC is stated in a landing-page FAQ. | CLAIMED | S-VEN-03, S-VEN-10 |
| Tax documents | Portugal: invoice (fatura), simplified invoice, invoice-receipt, receipt, credit note (nota de credito). SAF-T file is generated by the program; automatic SAF-T export is listed in the Base plan. Series are created automatically per store and cannot be edited. Simplified-invoice limits quoted by the vendor: goods up to EUR 1,000 and services up to EUR 100. | VERIFIED | S-VEN-02, S-VEN-04 |
| Tax documents (other documents) | Quotations and transport guides are advertised on the retail landing page. | CLAIMED | S-VEN-01 |
| Tax documents (certification) | "Certified software no. 2230/AT" is shown on vendor pages. The certificate was not checked against the tax authority. | CLAIMED | S-VEN-03 |
| Integrations | Catalogue lists Shopify, WooCommerce, Jumpseller, Shopkit, Weasy, Loja CTT, 24agenda, Cashmatic, Alice, Zarph, MGM Club, Travel Tax Free and others. | CLAIMED | S-VEN-01, S-VEN-03 |
| Integrations (API) | A REST API version 1.0 with API key covers document issuing, document PDFs, products and customers (vendor blog post, not an API reference). The Flex plan lists "Pagamentos, Integracoes e API". | CLAIMED | S-VEN-11 |
| Integrations (API plan) | API access is listed in the Flex plan feature list. | VERIFIED | S-VEN-04 |
| Hardware | The pricing page lists connection to receipt printers, cash drawer, barcode reader, integrated scales and payment terminals (TPA). Barcode readers are generic and need no installation. RS232 scales (or USB adapter) connect through the "Vendus Dispositivos" app. | VERIFIED | S-VEN-04, S-VEN-07, S-VEN-09 |
| Hardware (printers, drawers, vendor claim) | ESC/POS thermal printers over USB, Wi-Fi or Bluetooth; any cash drawer that talks to the printer; Vendus sells software only and no hardware. | CLAIMED | S-VEN-01, S-VEN-03 |
| Hardware (scales) | Tested scale models listed: Generic (Libra), CAS ER Plus, CAS PD II, Dibal (three methods). Pricing page marks "integrated scales" with "new POS coming soon". | VERIFIED | S-VEN-07, S-VEN-04 |
| Apps | Web POS, plus Android and iOS apps on the Flex and Pro plans. | VERIFIED | S-VEN-04 |
| Reports | Sales and activity reports; stock and purchase tracking; filter and export by store, user, product, document or payment method; monthly report by payment type; real-time access. | CLAIMED | S-VEN-01, S-VEN-03 |
| Differentiators | Portuguese tax-authority certification with automatic SAF-T; low entry price; no lock-in; free migration offered. | CLAIMED | S-VEN-01, S-VEN-03 |
| Limitations | Stock control only on Pro. Invoicing series fixed one per store and not editable. | VERIFIED | S-VEN-08, S-VEN-02 |
| Limitations (online only, no hardware) | Online-only operation and no hardware sales, as stated by the vendor FAQ. | CLAIMED | S-VEN-03 |
| Limitations (Chile, Mexico) | No evidence of Chile or Mexico fiscal support on any opened page. | UNCONFIRMED | S-VEN-01, S-VEN-03, S-VEN-04, S-VEN-10 |

### 1.2 Offline detail

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Offline sales | No offline mode is described. Vendor FAQ says there is no use without internet. | CLAIMED | S-VEN-03, S-VEN-10 |
| Offline fiscal issuance | Not applicable as sales cannot start offline. Whether any local fallback exists was not found. | UNCONFIRMED | S-VEN-03 |
| Sync behaviour | Not applicable, no local store described. Series are assigned automatically per store by the server. | UNCONFIRMED | S-VEN-02 |

### 1.3 Supermarket checkout fit

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Scan workflow | A reader scan of the product barcode identifies the product and adds it to the current sale; the same works in supplier orders and product search. Readers are generic and need no installation. | VERIFIED | S-VEN-09 |
| Weighted / scale barcodes | RS232 scale integration: when a product with a decimal unit is added, the device app fetches the weight from the scale. Price- or weight-embedded label barcodes (EAN-13 prefix 2x) were not found. | VERIFIED | S-VEN-07 |
| Weighted / scale barcodes (label parsing) | Parsing of price- or weight-embedded barcodes. | UNCONFIRMED | S-VEN-07, S-VEN-09 |
| Multiple barcodes per item | One barcode field per product, and one barcode per variation combination. More than one barcode on the same sellable item was not found. | VERIFIED | S-VEN-08, S-VEN-06 |
| Units, presentations, packs, fractional | Units can be custom or pre-existing and can allow decimals. Pack, box or fractional conversion between units was not found. | VERIFIED | S-VEN-08, S-VEN-07 |
| Units conversion (pack, fractional) | Conversion between units of the same product. | UNCONFIRMED | S-VEN-08 |
| Keyboard-first operation | Not found on opened pages. | UNCONFIRMED | S-VEN-01 |
| Suspend and recall | "Multiple simultaneous sales" is advertised. How a sale is parked and recalled is not documented on opened pages. | CLAIMED | S-VEN-01 |
| Till open/close and reconciliation | Open and close registers, cash in and out, movements by payment type, daily cash control by payment type, advertised on landing pages. Variance and blind-count rules not found. | CLAIMED | S-VEN-01, S-VEN-03, S-VEN-10 |

### 1.4 Product master and pricing

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Product / variant | Product with optional variation group (colour/size style). Each combination has price, barcode and stock. | VERIFIED | S-VEN-06 |
| Presentation | A "presentation" concept (box, pack) was not found. | UNCONFIRMED | S-VEN-08 |
| Unit of measure | Free-form unit field, custom units allowed; decimal units used for scale products. No conversion table found. | VERIFIED | S-VEN-08, S-VEN-07 |
| Per-store pricing | Product "availability" can be limited per store. A per-store price was not found. | VERIFIED | S-VEN-08 |
| Per-store pricing (price) | Different price per store. | UNCONFIRMED | S-VEN-08 |
| Fractional conversion (butter 250 g from kg) | Not found. | UNCONFIRMED | S-VEN-08, S-VEN-07 |
| Tax in price | Prices are VAT-inclusive; tax rate per product, "automatic" uses the company default; exemption reason required when rate is 0. | VERIFIED | S-VEN-08 |

### 1.5 Multi-tenant / multi-store / multi-terminal

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Account | One account, with users. Users: Base 2, Flex 5, Pro unlimited. | VERIFIED | S-VEN-04 |
| Store | Store carries: invoicing series (1 per store), register(s), stock configuration (shared stock source), product availability. | VERIFIED | S-VEN-02, S-VEN-05, S-VEN-08 |
| Terminal | "Caixa" (register) under a store; extra POS billed as additional subscription. | VERIFIED | S-VEN-02, S-VEN-04 |
| Permission levels | "Different permission levels" and commissions per user advertised. | CLAIMED | S-VEN-01, S-VEN-10 |
| Tenant isolation model | Not described. | UNCONFIRMED | S-VEN-04 |

### 1.6 Fiscal support, Chile (SII) and Mexico (CFDI)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Chile: boleta, factura, nota de credito (SII) | No evidence that Vendus sells in Chile or issues SII documents. No mention on any opened page. | UNCONFIRMED | S-VEN-01, S-VEN-03, S-VEN-04, S-VEN-10 |
| Mexico: CFDI | No evidence that Vendus sells in Mexico or issues CFDI. No mention on any opened page. | UNCONFIRMED | S-VEN-01, S-VEN-03, S-VEN-04, S-VEN-10 |
| Fiscal model as a reference | Documents are issued in the cloud into server-assigned series per store; SAF-T file goes to the tax authority. Relevant only as an example of a per-country fiscal plug-in for Portugal. | VERIFIED | S-VEN-02 |

---

## 2. Shopify POS (S-SHO)

Note: all `help.shopify.com` pages returned HTTP 403 to the fetch tool (see "Unreachable"). Shopify statements below therefore rest on the pricing page, the changelog, shopify.dev (developer docs), app-store listings and third-party pages. Official help-center behaviour is UNCONFIRMED unless a shopify.dev page covers it.

### 2.1 Profile (16 matrix fields)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Name | Shopify Point of Sale (Shopify POS), with POS Pro as a paid add-on tier. | VERIFIED | S-SHO-02, S-SHO-01 |
| Target market | Retailers of every size: single store, multiple stores, pop-ups and markets; sells omnichannel with the Shopify online store. | CLAIMED | S-SHO-01 |
| Commercial model | Software add-on to a Shopify store plan. Casual in-person selling functions are "included in all plans" and "all locations on paid plans". Limited staff access, simple customer profiles, returns at the original store. | VERIFIED | S-SHO-02 |
| Commercial model (price) | POS Pro: USD 89 per month per location, add-on to the store plan (pricing page text served in Spanish: "USD US$89/mes por sucursal"). | VERIFIED | S-SHO-02 |
| Commercial model (store plan prices) | Price of the underlying Shopify store plans was not obtained from an opened official page. | UNCONFIRMED | S-SHO-02 |
| Commercial model (POS Pro content) | POS Pro adds unlimited staff accounts, staff roles and permissions, detailed customer profiles, returns and exchanges at any location, inventory management, professional retail reports, omnichannel selling. | VERIFIED | S-SHO-02 |
| Offline capability | Offline checkout can be switched on per device by staff with permission; the event is logged. Card payments offline need "offline payments" enabled in POS settings beforehand. | VERIFIED | S-SHO-03 |
| Offline capability (scope) | Details of what works and what does not offline are in 2.2 (third-party source only). | CLAIMED | S-SHO-08 |
| Inventory | Inventory tracked per inventory item; inventory management (counts, purchase orders, low-stock alerts) is a POS Pro feature. Back office "supports more than 1,000 locations" (marketing). | VERIFIED | S-SHO-06, S-SHO-02 |
| Inventory (scale claim) | Back office claim of 1,000+ locations. | CLAIMED | S-SHO-02 |
| Products | Product with variants. A variant has SKU, up to 20 typed barcodes, price, tax flag and tax code, inventory item, unit price measurement, and can require components (bundles). | VERIFIED | S-SHO-06 |
| Prices | Variant price and a contextual pricing field exist in the Admin API. Quantity rules (minimum, maximum, increment) and quantity price breaks exist as API objects linked to variants. Whether they apply at POS checkout was not established. | VERIFIED | S-SHO-06 |
| Prices (per store) | Price per physical location. | UNCONFIRMED | S-SHO-06 |
| Branches | Locations. Back office advertised to support 1,000+ locations. | CLAIMED | S-SHO-02 |
| Terminals | POS runs on mobile and tablet devices (Shopify POS app on iOS and Android). Register details, cash drawer and PIN pad APIs exist for extensions. | VERIFIED | S-SHO-04 |
| Tax documents | No native Chile SII or Mexico CFDI documents found. See 2.6. | UNCONFIRMED | S-SHO-02, S-SHO-04 |
| Integrations | POS UI extensions (tile, action, block targets, Preact/TSX, TOML config), direct Admin GraphQL access from extensions (POS 10.6.0+), app authentication, offline-capable extensions (POS 11.0+). Extension bundle limit 64 KB. | VERIFIED | S-SHO-04 |
| Integrations (ecosystem) | "Integrate existing IMS and OMS", apps and low-code options. | CLAIMED | S-SHO-01, S-SHO-02 |
| Hardware | Scanner sources supported by the POS extension API: camera, external, embedded. | VERIFIED | S-SHO-05 |
| Hardware (vendor claim) | Shopify sells integrated hardware for counter and mobile selling, with "99.9% uptime across the Shopify platform" (marketing). Hardware list and compatibility not read from help center. | CLAIMED | S-SHO-01 |
| Apps | Shopify POS app, available on the App Store and Google Play. | VERIFIED | S-SHO-04 |
| Reports | Retail sales reports and analytics, real-time view across stores (Pro). | VERIFIED | S-SHO-02 |
| Differentiators | One commerce back office for online and in-person; extension platform. | CLAIMED | S-SHO-01, S-SHO-04 |
| Limitations | Extension Scanner API is available only in action (modal) targets; showing the camera scanner returns no success signal. | VERIFIED | S-SHO-05 |
| Limitations (weight, third party) | Merchants report no native weight-based selling and use apps or manual capture. | CLAIMED | S-SHO-09 |

### 2.2 Offline detail

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Offline sales mode | "Offline checkout" per device, enabled by permitted staff, event logged in the store activity log. | VERIFIED | S-SHO-03 |
| Offline card payments | Optional, must be enabled in POS settings before connectivity is lost. | VERIFIED | S-SHO-03 |
| Offline: what works | Cash, custom payment methods set up in advance, chip and contactless card payments if pre-enabled and within limits, cached products in cart, preconfigured discounts, receipt printing, barcode scanners. | CLAIMED | S-SHO-08 |
| Offline: what does not | Tap to Pay, swiped or manually keyed cards, creating new products or customers, real-time inventory across locations, shipping orders, full reports. | CLAIMED | S-SHO-08 |
| Offline extensions | Extensions can run offline (`runs_offline = true`, POS 11.0+). Storage, Scanner, Cash Drawer, PIN pad, Camera, Connectivity, Navigation, Action, Device, Locale and Toast APIs work offline. Direct API access and app authentication do not. Register-details, product-details, cart line, order-details and post-purchase targets run offline. | VERIFIED | S-SHO-04 |
| Sync behaviour | Offline orders upload automatically on reconnect; each device syncs on its own; reconciliation by timestamps; no extra fee. | CLAIMED | S-SHO-08 |
| Decline risk | An offline card payment is authorised only on upload; the merchant carries the loss. Per-transaction and per-device daily limits are set in admin. | CLAIMED | S-SHO-08 |
| Offline fiscal issuance | Nothing found about fiscal documents offline. Fiscal documents come from third-party apps (see 2.6). | UNCONFIRMED | S-SHO-04 |

### 2.3 Supermarket checkout fit

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Scan workflow | Scanner API (camera, external, embedded sources) exists for extensions. Native scan-to-cart flow is documented only in the help center, which was unreachable. | VERIFIED | S-SHO-05 |
| Scan workflow (native) | Native checkout scan speed and flow. | UNCONFIRMED | S-SHO-05 |
| Weighted / scale barcodes | No native support evidenced. Merchants describe app workarounds and manual-capture payment adjustments. Scale-label barcode parsing not found. | CLAIMED | S-SHO-09 |
| Multiple barcodes per item | A variant supports up to 20 barcodes, each with a type validated against its format standard. | VERIFIED | S-SHO-06 |
| Units, presentations, packs, fractional | Variant unit price measurement (value, unit, reference value, reference unit) used to compute a unit price, for example per 100 ml. Pack and fractional conversion of stock not found. | VERIFIED | S-SHO-07, S-SHO-06 |
| Units conversion (stock) | Stock conversion between a bulk unit and a sold fraction. | UNCONFIRMED | S-SHO-06, S-SHO-07 |
| Keyboard-first operation | Not found; the POS app targets mobile and tablet devices. | UNCONFIRMED | S-SHO-04 |
| Suspend and recall | A draft-order details screen exists as an extension target. Whether it works as parked sale and recall at the counter was not established. | UNCONFIRMED | S-SHO-05 |
| Till open/close and reconciliation | A register-details screen and a Cash Drawer API exist for extensions. Open/close and reconciliation workflow not documented on opened pages. | UNCONFIRMED | S-SHO-04 |

### 2.4 Product master and pricing

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Product / variant | Product holds variants (option combinations); variant is the sellable unit with own price, SKU, barcodes, inventory item. | VERIFIED | S-SHO-06 |
| Presentation | No separate presentation entity found. | UNCONFIRMED | S-SHO-06 |
| Unit of measure | Only a unit price measurement for display of unit price; no UoM conversion entity found. | VERIFIED | S-SHO-07 |
| Per-store pricing | Not established. | UNCONFIRMED | S-SHO-06 |
| Fractional conversion (butter 250 g from kg) | Not found. Third-party thread suggests variants plus apps. | UNCONFIRMED | S-SHO-06, S-SHO-09 |
| Tax data on variant | `taxable` flag and `taxCode` field on variant. | VERIFIED | S-SHO-06 |

### 2.5 Multi-tenant / multi-store / multi-terminal

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Account | A Shopify store (shop) is the tenant. Multiple countries need separate stores unless multi-entity on the Plus plan was described in a help-center page that was not opened. | UNCONFIRMED | S-SHO-02 |
| Store | Location. POS Pro is priced per location. Returns at any location need Pro. | VERIFIED | S-SHO-02 |
| Terminal | POS device running the POS app; registers and cash drawers exposed in extension APIs. | VERIFIED | S-SHO-04 |
| Staff | POS staff are not authenticated users for extension app authentication purposes. Staff roles and permissions are in POS Pro. | VERIFIED | S-SHO-04, S-SHO-02 |

### 2.6 Fiscal support, Chile (SII) and Mexico (CFDI)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Chile: boleta, factura, nota de credito (SII) | No native support found. An app-store listing titled "Conexion directa al SII. Boletas, facturas y notas de credito" (e-Boletas, developer Programa Emprender LLC) exists. Its POS compatibility and offline behaviour were not shown on the opened page. | CLAIMED | S-SHO-10 |
| Chile: native | Native SII documents in Shopify or Shopify POS. | UNCONFIRMED | S-SHO-02, S-SHO-04 |
| Mexico: CFDI | App-store listing "CFDI Express" states CFDI 4.0 invoices from online and Shopify POS orders, self-invoicing, credit notes and monthly global invoice on some plans, and "works with Shopify POS". It is a third-party app, in Spanish only. | CLAIMED | S-SHO-11 |
| Mexico: native | Native CFDI in Shopify or Shopify POS. | UNCONFIRMED | S-SHO-02, S-SHO-04 |
| Country availability of Shopify POS in Chile and Mexico | Shopify help pages on country requirements and Shopify Payments for Mexico returned HTTP 403. | UNCONFIRMED | S-SHO-02 |

---

## 3. Odoo POS (S-ODO)

All Odoo statements cite the documentation version shown in the source title. Odoo POS, Chile and Mexico localization are separate modules of an ERP product.

### 3.1 Profile (16 matrix fields)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Name | Odoo Point of Sale (app "POS", part of Odoo ERP). | VERIFIED | S-ODO-01, S-ODO-12 |
| Target market | "Shops and restaurants"; the app runs on any device with a web browser. Localization modules exist for Chile (SII) and Mexico (SAT). | VERIFIED | S-ODO-01, S-ODO-10, S-ODO-11 |
| Commercial model | Per-user subscription. Plans on the pricing page: One App Free (USD 0, one app, unlimited users, Odoo Online), Standard (all apps, Odoo Online), Custom (all apps, plus Odoo Studio, multi-company, external API, hosting on Odoo Online, Odoo.sh or on-premise). POS is listed among apps in Standard and Custom. | VERIFIED | S-ODO-12 |
| Commercial model (price figures) | Figures displayed in USD per user per month: Standard 7.25 and 9.10 (discounted) and 8.95 and 11.20 (regular); Custom 13.40 and 16.40 (discounted) and 16.40 and 20.40 (regular). Footnote: the discount is valid for 12 months for initially ordered users. Light user: USD 2.90. | VERIFIED | S-ODO-12 |
| Commercial model (billing term mapping) | Which figure applies to yearly or monthly billing is not clear from the extracted text, and a third-party snippet gives a different mapping. Use only after reading the live page. | UNCONFIRMED | S-ODO-12 |
| Commercial model (multi-company licensing) | The page FAQ says both that the free plan allows multiple companies and that adding companies switches the database to Custom. The two statements conflict. | UNCONFIRMED | S-ODO-12 |
| Offline capability | POS offline mode keeps order creation and management working during an internet outage (docs version 20.0; the 18.0 landing text says the app works "even if you are temporarily offline"). Details in 3.2. | VERIFIED | S-ODO-02, S-ODO-01 |
| Inventory | Product moves are registered in stock automatically; data consolidated across shops. Units of measure with categories, purchase UoM, product-specific packagings. | VERIFIED | S-ODO-01, S-ODO-06, S-ODO-07 |
| Products | Product form: barcode field, unit of measure, purchase UoM, sales price, "Available in POS", "To weigh with scale". Variants and pricelist rules by product, category or variant. | VERIFIED | S-ODO-04, S-ODO-03, S-ODO-06, S-ODO-08 |
| Prices | Pricelists: "Multiple prices per product" (fixed prices, min quantity, date range) or "Advanced price rules" (percentage, formula based on sales price, cost or another pricelist, extra fee, rounding, margins). Selectable per POS, default pricelist per POS, pricelist can follow the customer. Applies database-wide. | VERIFIED | S-ODO-08, S-ODO-09 |
| Branches | One POS configuration per shop; each POS gets its own cash payment method and cash journal. Multi-company needs the Custom plan (see licensing conflict above). | VERIFIED | S-ODO-02, S-ODO-12 |
| Terminals | The POS register opens a session. A session can be opened only once per browser; several users can be logged into one session; employees can switch from an open register. | VERIFIED | S-ODO-01, S-ODO-02 |
| Tax documents | Chile: e-invoicing and electronic receipts (boletas) with SII, POS module `l10n_cl_edi_pos`. Mexico: CFDI 4.0 with PAC, POS module `l10n_mx_edi_pos`. See 3.6. | VERIFIED | S-ODO-10, S-ODO-11 |
| Integrations | Other Odoo apps; External API (Custom plan only). Payment terminals include Adyen and Stripe for refunds. | VERIFIED | S-ODO-12, S-ODO-02 |
| Hardware | Payment terminals, cash drawers, customer displays, scales, barcode scanners, ePOS printers, electronic shelf labels. Scales need an IoT system. Customer display needs 6-inch minimum diagonal. | VERIFIED | S-ODO-03 |
| Apps | Browser-based POS on any device; Android app with dual-screen support via the "Point of Sale Mobile" module (saas-18.3 docs). | VERIFIED | S-ODO-01, S-ODO-03 |
| Reports | Session reports with orders, receipt number, customer, employee, total, status; order overview across sessions. Chile: F29 proposal and tax balance reports. Mexico: electronic accounting, DIOT and audit reports (module description). | VERIFIED | S-ODO-01, S-ODO-10, S-ODO-11 |
| Differentiators | One ERP with POS, inventory, accounting and country localization. Default barcode nomenclature already includes weight, price and discount patterns. Chile and Mexico POS localization modules exist. | VERIFIED | S-ODO-04, S-ODO-10, S-ODO-11 |
| Limitations | Offline: no invoice generation, no new customers, no payment terminals, no real-time stock sync, limited preloaded data. Scale requires IoT. Chile features require the company to have completed SII certification. Mexico: positive and negative lines cannot be mixed in one POS session. | VERIFIED | S-ODO-02, S-ODO-03, S-ODO-10, S-ODO-11 |

### 3.2 Offline detail (docs version 20.0)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Offline sales mode | Order creation and management stay functional. Data loaded at session start (products, customers) is kept in the browser cache. | VERIFIED | S-ODO-02 |
| Where offline orders live | Orders created offline are stored in the browser cache and synced to the backend on reconnect. The docs warn not to close or reload the browser or clear the cache until synced. | VERIFIED | S-ODO-02 |
| Not available offline | Generating invoices (requested invoices are generated after reconnect), registering customers, detailed product information, real-time stock sync, payment terminals, on-demand data loading. | VERIFIED | S-ODO-02 |
| Local devices offline | Printers and scales on the local network keep working if the network is unchanged. | VERIFIED | S-ODO-02 |
| Cache sizing | System parameters `point_of_sale.limited_product_count` and `point_of_sale.limited_customer_count` control how many records are preloaded; a larger count lengthens register opening. Products load favorites first, then services, then most recently updated. | VERIFIED | S-ODO-02 |
| Catalogue size limit | The 18.0 docs say only a limited number of products load when the session opens and "Search more" is used for the rest. | VERIFIED | S-ODO-01 |
| Offline fiscal issuance (Chile boleta/factura) | Not described in the Chile page. The generic rule above says invoices requested offline are generated after reconnect. Offline folio use from a local CAF is not documented. | UNCONFIRMED | S-ODO-10, S-ODO-02 |
| Offline fiscal issuance (Mexico CFDI) | Not described in the Mexico page. The CFDI is signed by a PAC online; same generic rule applies. | UNCONFIRMED | S-ODO-11, S-ODO-02 |
| Conflict handling and idempotency | Not described. | UNCONFIRMED | S-ODO-02 |

### 3.3 Supermarket checkout fit

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Scan workflow | Enable the barcode feature in Inventory settings; scan adds the product to the cart; scanning again increments quantity; the barcode can also be typed in the search bar; scanner can log employees in. A webcam can act as scanner. | VERIFIED | S-ODO-05, S-ODO-02 |
| Weighted / scale barcodes | Default nomenclature has "Weighted Barcodes 3 Decimals" `(21).....{NNDDD}` (EAN-13), "Price Barcodes 2 Decimals" `23.....{NNNDD}` and "Discount Barcodes" `22{NN}`. Example: `2112345015002` is a 1.5 kg item. The product barcode is stored with weight digits `00000`. Nomenclature rules can be added; rules add parsing but custom development is needed to auto-fill other fields. | VERIFIED | S-ODO-04 |
| Weighted via integrated scale | Product flagged "To weigh with scale" and priced per kg; unit of measure must be kg; database needs at least three decimals for EU compliance; scale connects through IoT; price computed from weight. | VERIFIED | S-ODO-03 |
| Multiple barcodes per item | A single Barcode field on the product form is documented. Packagings have their own barcode (see 3.4). Several barcodes on one product were not found in opened pages. | VERIFIED | S-ODO-05, S-ODO-07 |
| Units, presentations, packs, fractional | UoM categories with a reference unit and ratios (for example box of 6). Packagings per product (6-pack, 12-pack, case) with contained quantity and own barcode. Option to group same-UoM products on the POS register and customer display. | VERIFIED | S-ODO-06, S-ODO-07 |
| Selling a packaging or alternate UoM at the POS | How the POS selects a packaging or an alternate UoM on a line was not found. | UNCONFIRMED | S-ODO-06, S-ODO-07 |
| Keyboard-first operation | Docs mention "," and "." as decimal separators from the keyboard and that cash is the default payment method when an amount is typed. A shortcut list was not found. | UNCONFIRMED | S-ODO-01 |
| Suspend and recall | An icon puts the current order aside and starts a new one; ongoing orders are switched by their numbers; the orders screen lists active orders and loads them back. | VERIFIED | S-ODO-02 |
| Till open/close and reconciliation | Opening control with opening cash; Cash In/Out with reason; closing control showing order count, totals and expected amounts by payment method; coin and bill counting; difference posted to a cash difference journal; setting "maximum difference" blocks closing and requires a manager. | VERIFIED | S-ODO-02, S-ODO-01 |
| Price and quantity control | "Price Control" setting restricts price changes to POS managers. | VERIFIED | S-ODO-02 |

### 3.4 Product master and pricing

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Product / variant | Product with variants; pricelist rules can target all products, a category, a product or a variant. | VERIFIED | S-ODO-08 |
| Presentation (packaging) | Packaging is product-specific: name, contained quantity, UoM, flags for sales and purchase, optional barcode, optional company. Packagings can be reserved in full or partially in outgoing stock moves. | VERIFIED | S-ODO-07 |
| Unit of measure | UoM categories with a reference unit; conversion only inside one category. A product has one UoM, used to sell and also to track inventory, plus a separate purchase UoM. Conversion happens between purchase UoM, sales order UoM and stock UoM. | VERIFIED | S-ODO-06 |
| Base unit rule | Stock is tracked in the product UoM (the sold unit), not in a separate hidden base unit. | VERIFIED | S-ODO-06 |
| Per-store pricing | Each POS lists the pricelists available and a default. The pricelist doc presents "POS-specific prices" as a use. A pricelist type (multiple prices or advanced rules) applies to the whole database. | VERIFIED | S-ODO-08 |
| Pricelist rounding and fees | Rounding method (multiple of a value) and extra fee, for example price ending in .99. | VERIFIED | S-ODO-08 |
| Fractional conversion (butter 250 g from kg) | Mechanism exists through UoM categories (weight units) and conversion on purchase and stock moves. A POS line sold as a 250 g unit while stock is in kg was not documented. | UNCONFIRMED | S-ODO-06, S-ODO-07 |
| Discounts | Manual line discount, global order discount, time-limited discounts through pricelists. | VERIFIED | S-ODO-09 |

### 3.5 Multi-tenant / multi-store / multi-terminal

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Account / database | Pricing is per user, per database. Multi-company is a Custom plan feature (licensing text conflicts, see profile). | VERIFIED | S-ODO-12 |
| Store | A POS configuration (shop) with its own settings, cash payment method and journal; settings include pricelists, payment methods, devices, price control, authorised cash difference, coins and bills (can be limited to one POS). | VERIFIED | S-ODO-02, S-ODO-08 |
| Terminal | Register session in a browser; multiple employees per session; access levels Supervised, Restrictive, Cashier, Manager for employees. | VERIFIED | S-ODO-01, S-ODO-02 |
| Company-level objects | Packagings can be limited to one company. | VERIFIED | S-ODO-07 |
| Tenant isolation (SaaS) | Isolation between databases or tenants is not described in the opened pages. | UNCONFIRMED | S-ODO-12 |

### 3.6 Fiscal support, Chile (SII) and Mexico (CFDI)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Chile: modules | `l10n_cl` (accounting under SII rules), `l10n_cl_edi` (generate and receive electronic receipts and invoices), `l10n_cl_edi_exports`, `l10n_cl_edi_stock` (delivery guides), `l10n_cl_edi_factoring`, `l10n_cl_reports`, and the POS module `l10n_cl_edi_pos`. | VERIFIED | S-ODO-10 |
| Chile: precondition | All features are available only if the company already completed the SII "Sistema de Facturacion de Mercado" certification process. | VERIFIED | S-ODO-10 |
| Chile: boleta (electronic receipt, type 39) | Needs its own CAF. Anonymous final consumer partner with generic RUT 66666666-6. Receipts can also go to specific partners. | VERIFIED | S-ODO-10 |
| Chile: POS | POS module lets the customer choose the document type, adds fiscal fields on contacts, can print a QR or 5-digit code on the ticket so the customer requests an invoice later through the portal, and detects tax-exempt sales. Products need "Available in POS". | VERIFIED | S-ODO-10 |
| Chile: factura | Electronic invoice via the "Invoice" option at payment, with customer fiscal data. | VERIFIED | S-ODO-10 |
| Chile: nota de credito | Refund creates a credit note referencing the original receipt or invoice. For anonymous final-consumer boletas the credit note must be made in the Accounting app; for specific customers it can be done from the POS session. | VERIFIED | S-ODO-10 |
| Chile: folios (CAF) | A CAF is required per document type, uploaded in the database; production and test CAFs differ; CAFs are shared across all journals, so one active CAF per document type serves all journals; error case "CAF expired, signing date more than 6 months after CAF date" is documented. | VERIFIED | S-ODO-10 |
| Chile: folio allocation per terminal | How folios are split across concurrent registers or held offline is not described. | UNCONFIRMED | S-ODO-10 |
| Chile: POS journals | "For retail stores it is common to have one journal per POS." | VERIFIED | S-ODO-10 |
| Mexico: modules | `l10n_mx` (accounting), `l10n_mx_edi` (CFDI generation and validation, send to a PAC), `l10n_mx_reports`, optional `l10n_mx_edi_extended`, `l10n_mx_edi_stock`, `l10n_mx_edi_landing`, `l10n_mx_edi_sale`, `l10n_mx_edi_pos`, `l10n_mx_edi_website_sale`. | VERIFIED | S-ODO-11 |
| Mexico: CFDI version and signing | CFDI version 4.0 per SAT Annex 20; signing through a PAC with credentials in settings and CSD certificates; PAC test environment available. | VERIFIED | S-ODO-11 |
| Mexico: POS | Invoice from the POS payment screen with usage and "CFDI to public" option; PDF and invoice emailed; self-invoicing portal via QR code or URL on the receipt; global invoice built from POS orders with a chosen periodicity; credit note signed automatically on refund. | VERIFIED | S-ODO-11 |
| Mexico: constraints | Positive and negative lines cannot be mixed in one POS session; on a SAT validation error the customer receives a pro-forma invoice; global invoices group by physical address taken from the POS journal; total rounding uses an added rounding line that changes paid amount but not the CFDI amount. | VERIFIED | S-ODO-11 |
| Mexico: invoices to foreign or incomplete customers | Invoices with a country other than Mexico or without ZIP code are classified "CFDI to public" with a generic customer. | VERIFIED | S-ODO-11 |
| Mexico: legal statements | Statements about Mexican law beyond what the doc itself says (for example deadlines) are not made here. | UNCONFIRMED | S-ODO-11 |

---

## 4. Square POS (S-SQU)

### 4.1 Profile (16 matrix fields)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Name | Square (Square Point of Sale app, with retail, full-service, quick-service, bar, bookings and standard modes). | VERIFIED | S-SQU-01, S-SQU-09 |
| Target market | Sellers in countries where Square processes payments: Australia, Canada, France, Ireland, Japan, Spain, United Kingdom, United States. Elsewhere only external and cash payment methods are available. Chile and Mexico are not in the list. | VERIFIED | S-SQU-03 |
| Commercial model | Subscription plans per location plus card-processing fees. Hardware sold separately. Plans: Square Free, Square Plus, Square Premium; Plus and Premium are priced per active location; all plans include all POS modes. KDS and Kiosk devices have extra fees. | VERIFIED | S-SQU-09, S-SQU-08 |
| Commercial model (price, US) | Square Free USD 0 per month per location, Square Plus USD 49 per month per location, Square Premium USD 149 per month per location (United States page). | VERIFIED | S-SQU-08 |
| Commercial model (processing fees, US) | In person tap, dip or swipe: Free 2.6% + USD 0.15, Plus 2.5% + USD 0.15, Premium 2.4% + USD 0.15. Online: Free 3.3% + USD 0.30, Plus 2.9% + USD 0.30, Premium 2.9% + USD 0.30. | VERIFIED | S-SQU-08 |
| Commercial model (billing period) | The page says "per month" but not whether an annual option exists. | UNCONFIRMED | S-SQU-08 |
| Offline capability | Offline payments (cash and card) can be allowed; the support page says uploads on reconnect "within 24 hours (no later than 72 hours)"; the detailed limits by hardware are in 4.2. Details in 4.2. | VERIFIED | S-SQU-01, S-SQU-02 |
| Inventory | Inventory is the sum of adjustments since the last physical count with states such as IN_STOCK, SOLD, WASTE, UNLINKED_RETURN; cross-location transfers; stock conversion between a stockable variation and sellable-only variations. | VERIFIED | S-SQU-05, S-SQU-04 |
| Products | Item library with items, variations (SKU, price), unit types, and a Catalog API. | VERIFIED | S-SQU-04, S-SQU-06, S-SQU-10 |
| Prices | Location-specific price overrides, created in Square Dashboard only (not in the POS app); items marked "Varies by location". Price points per variation. Pricelists and customer-segment pricing were not found. | VERIFIED | S-SQU-10 |
| Branches | Multiple locations under one master account; each has its own profile, hours, bank account, time zone, language. 300-location limit per master account. A location can start from another location's item library. A created location cannot be deleted, only deactivated. | VERIFIED | S-SQU-11 |
| Terminals | Devices are managed per location with device codes; modes (settings sets) are assigned to devices. | VERIFIED | S-SQU-11, S-SQU-01 |
| Tax documents | No Chile SII or Mexico CFDI support found. Square does not process payments in either country. | VERIFIED | S-SQU-03 |
| Tax documents (other fiscal formats) | Fiscal documents or receipts for other countries, for example Spain, were not opened. | UNCONFIRMED | S-SQU-03 |
| Integrations | Catalog, Inventory, Orders, Payments and Locations APIs; OAuth; Mobile Payments SDK and Terminal API. | VERIFIED | S-SQU-03, S-SQU-04, S-SQU-05 |
| Hardware | Square Register, Square Terminal, Square Handheld; Square Reader contactless and chip 1st generation does not support offline payments (pricing footnote). Barcode scanners, label-printing scales (which print the barcode and do not connect to Square directly), cash drawers. | VERIFIED | S-SQU-01, S-SQU-06, S-SQU-07, S-SQU-08, S-SQU-13 |
| Apps | Square Point of Sale app with modes (full service, quick service, bar, retail, bookings, standard) and Square Register. Square recommends moving from the separate Restaurants, Retail and Appointments POS apps to the single latest POS app. | VERIFIED | S-SQU-02, S-SQU-09 |
| Reports | Location-specific reporting; cash drawer reports; offline payment status in Transactions; "Advanced reporting" is a Premium feature. | VERIFIED | S-SQU-11, S-SQU-13, S-SQU-08 |
| Differentiators | Documented stock conversion between stockable and sellable-only variations; documented public APIs for catalog, inventory, orders and payments. | VERIFIED | S-SQU-04, S-SQU-03, S-SQU-05 |
| Limitations | POS apps need internet at all times "to function optimally". Pending offline payments expire after 72 hours; the offline session ends after 24 hours for Square Reader (1st and 2nd generation) and Stand; merchant liability. Payment processing unavailable in Chile and Mexico. Price overrides cannot be set from the POS app. Item modifiers do not work with barcode scanners. | VERIFIED | S-SQU-01, S-SQU-03, S-SQU-10, S-SQU-06 |

### 4.2 Offline detail

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Offline sales mode | When allowed, an offline session starts automatically when the device loses connectivity; a banner shows a countdown (not shown during a Square service disruption). A failed payment is retried once before offline mode starts. | VERIFIED | S-SQU-01 |
| Accepted offline | Cash and card from most major card brands; chip or contactless card advised. | VERIFIED | S-SQU-01 |
| Not available offline | EBT/SNAP, Afterpay, Cash App Pay, Square gift cards, Tap to Pay on iPhone and Android, manually entered card numbers. | VERIFIED | S-SQU-01 |
| Sync behaviour | Payments upload automatically on reconnect; status moves from pending to completed or declined. Pending payments expire after 72 hours and cannot be recovered. For Square Reader (1st and 2nd generation) and Stand, the offline session ends after 24 hours and must reconnect; Register, Terminal and Handheld must upload within 72 hours. Uploading within 24 hours is recommended. Do not sign out, delete the app, switch mode or location, or factory reset while payments are pending. | VERIFIED | S-SQU-01, S-SQU-02 |
| Risk | The seller is responsible for expired, declined or disputed offline payments; Square does not contact customers. Offline payments cannot be refunded until uploaded. | VERIFIED | S-SQU-01, S-SQU-02 |
| Default change | Square states offline payments are enabled automatically on all devices from April 2026 unless the seller opts out. | VERIFIED | S-SQU-01 |
| Inventory sync | Offline sales are reported with their original timestamps and applied in time order relative to physical counts and API changes. | VERIFIED | S-SQU-05 |
| Offline catalogue and price data | Which catalogue data is cached on the device is not described in opened pages. | UNCONFIRMED | S-SQU-01 |
| Offline fiscal issuance | Not applicable to the opened pages; no fiscal document issuing described. | UNCONFIRMED | S-SQU-01 |

### 4.3 Supermarket checkout fit

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Scan workflow | A connected barcode scanner adds the scanned item to the sale (shown in the sell-by-weight article). | VERIFIED | S-SQU-06 |
| Weighted / scale barcodes | Three options: manual weight entry, connected scale, or a label-printing scale whose barcode embeds price. Square reads UPC-A and EAN-13 with a five-digit SKU/PLU and a five-digit price field, plus check digit; the scale must embed price, not weight. Item SKU must match the PLU on the scale. | VERIFIED | S-SQU-06, S-SQU-07 |
| Weight units | The United Kingdom help article lists gram, pound and ounce as weight unit types (kilogram not listed in that article). | VERIFIED | S-SQU-06 |
| Multiple barcodes per item | Not found. | UNCONFIRMED | S-SQU-06, S-SQU-07 |
| Units, presentations, packs, fractional | Stock conversion: a stockable variation (bottle) and sellable-only variations (glass) with a conversion rate; both variations need the same SKU; selling two glasses reduces stock by 2/5 bottle. Items with modifiers are not scannable (use variations with their own SKU or PLU). | VERIFIED | S-SQU-04, S-SQU-06 |
| Keyboard-first operation | Not found. | UNCONFIRMED | S-SQU-06 |
| Suspend and recall | Open Tickets: create, edit and save an order and complete later; usable from any logged-in device on the account; limit 500 items per ticket; tickets older than 180 days are removed. | VERIFIED | S-SQU-12 |
| Till open/close and reconciliation | Cash management add-on: start a drawer with starting cash, record paid in and out, view expected cash, end the drawer and record actual cash; session auto-ends after 30 days open with 7 days idle. Drawer cannot be started from Dashboard. | VERIFIED | S-SQU-13 |

### 4.4 Product master and pricing

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Product / variant | Item with variations; variation holds SKU and price. | VERIFIED | S-SQU-10, S-SQU-04 |
| Presentation | Modelled through additional variations with their own unit; stock conversion links them. | VERIFIED | S-SQU-04 |
| Unit of measure | Measurement unit objects; stockable and sellable-only variations are defined by unit and conversion. | VERIFIED | S-SQU-04 |
| Base unit rule | The stockable variation carries the inventory; sellable-only variations are computed from it through the conversion rate. | VERIFIED | S-SQU-04 |
| Per-store pricing | Location price overrides in Dashboard for single-price items and for variations. | VERIFIED | S-SQU-10 |
| Fractional conversion (butter 250 g from kg) | Pattern is supported in principle by stockable plus sellable-only variations, shown in the docs with bottle and glass. A weight-based example (kg to 250 g) is not in the opened docs. | UNCONFIRMED | S-SQU-04, S-SQU-06 |

### 4.5 Multi-tenant / multi-store / multi-terminal

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Account | Master account, with up to 300 locations. | VERIFIED | S-SQU-11 |
| Store | Location with its own profile, hours, bank account, time zone, language, and optional copy of another location's item library. Plan fees can apply per location. | VERIFIED | S-SQU-11, S-SQU-09 |
| Terminal | Device assigned by device code and mode to a location. A device signed in with a device code cannot switch location. | VERIFIED | S-SQU-11 |
| Currency and country | Payments are processed in the seller's currency set by the location. A seller account is tied to its country of activation for payments. | VERIFIED | S-SQU-03 |
| Tenant isolation | Not described. | UNCONFIRMED | S-SQU-11 |

### 4.6 Fiscal support, Chile (SII) and Mexico (CFDI)

| Field | Statement | Tag | Source ids |
|---|---|---|---|
| Chile: payments availability | Chile is not in the list of countries where Square payment processing is supported. | VERIFIED | S-SQU-03 |
| Chile: boleta, factura, nota de credito (SII) | No support found on opened pages. | UNCONFIRMED | S-SQU-03, S-SQU-11 |
| Mexico: payments availability | Mexico is not in the list of supported payment-processing countries. | VERIFIED | S-SQU-03 |
| Mexico: CFDI | No support found on opened pages. | UNCONFIRMED | S-SQU-03, S-SQU-11 |

---

## 5. Sources

All pages below were opened successfully with the fetch tool on 2026-12-01. "Source type" follows the classification rule at the top of this file.

| Id | Vendor | Page title | Full URL | Access date | Source type | Page language |
|---|---|---|---|---|---|---|
| S-VEN-01 | Vendus | Software de Faturacao e POS para Venda a Retalho - Vendus | https://www.vendus.pt/software-faturacao-venda-retalho/ | 2026-12-01 | Marketing (landing page with plan table and FAQ) | Portuguese |
| S-VEN-02 | Vendus | Perguntas Frequentes sobre Faturacao Online - Vendus | https://www.vendus.pt/faq/ | 2026-12-01 | Official help (vendor FAQ on invoicing, series, SAF-T) | Portuguese |
| S-VEN-03 | Vendus | POS Software - Vendus by Shine | https://www.vendus.pt/pos-software/ | 2026-12-01 | Marketing (landing page with plan table and FAQ) | Portuguese |
| S-VEN-04 | Vendus | Precos para Software de Faturacao, POS e Restauracao - Vendus | https://vendus.pt/planos-precos/ | 2026-12-01 | Pricing page | Portuguese |
| S-VEN-05 | Vendus | Como gerir Stock? - Vendus | https://www.vendus.pt/ajuda/gerir-stock/ | 2026-12-01 | Official help center | Portuguese |
| S-VEN-06 | Vendus | Como Gerir Tamanhos e Cores no Vendus? | https://www.vendus.pt/ajuda/gestao-tamanhos-cores/ | 2026-12-01 | Official help center | Portuguese |
| S-VEN-07 | Vendus | Como integrar a minha balanca? - Vendus | https://www.vendus.pt/ajuda/integrar-balanca/ | 2026-12-01 | Official help center | Portuguese |
| S-VEN-08 | Vendus | Como adicionar produtos ou servicos? - Vendus | https://www.vendus.pt/ajuda/como-adicionar-produtos-ou-servicos/ | 2026-12-01 | Official help center | Portuguese |
| S-VEN-09 | Vendus | Utilizar leitor codigo de barras no Computador - Vendus | https://www.vendus.pt/ajuda/utilizar-leitor-codigo-de-barras-no-computador/ | 2026-12-01 | Official help center | Portuguese |
| S-VEN-10 | Vendus | Software TPV Facturacion Online - Cegid Vendus | https://www.vendus.es/software-punto-de-venta/ | 2026-12-01 | Marketing (landing page with FAQ) | Spanish |
| S-VEN-11 | Vendus | API Disponivel - Vendus | https://www.vendus.pt/blog/api-disponivel/ | 2026-12-01 | Marketing (vendor blog post, undated on page) | Portuguese |
| S-SHO-01 | Shopify | Point of Sale (POS) for Business | https://www.shopify.com/pos | 2026-12-01 | Marketing | English |
| S-SHO-02 | Shopify | POS System Pricing - Shopify | https://www.shopify.com/pos/pricing | 2026-12-01 | Pricing page (content returned in Spanish) | Spanish |
| S-SHO-03 | Shopify | Enable Offline Checkout from POS Device Setting | https://changelog.shopify.com/posts/enable-offline-checkout-from-pos-device-setting | 2026-12-01 | Official release notes | English |
| S-SHO-04 | Shopify | POS UI extensions (shopify.dev, API version 2026-10) | https://shopify.dev/docs/api/pos-ui-extensions | 2026-12-01 | Official developer docs | English |
| S-SHO-05 | Shopify | Scanner API (shopify.dev, API version 2026-10) | https://shopify.dev/docs/api/pos-ui-extensions/latest/target-apis/platform-apis/scanner-api | 2026-12-01 | Official developer docs | English |
| S-SHO-06 | Shopify | ProductVariant - GraphQL Admin (API version 2026-10) | https://shopify.dev/docs/api/admin-graphql/latest/objects/productvariant | 2026-12-01 | Official API reference | English |
| S-SHO-07 | Shopify | UnitPriceMeasurement - GraphQL Admin (API version 2026-10) | https://shopify.dev/docs/api/admin-graphql/latest/objects/UnitPriceMeasurement | 2026-12-01 | Official API reference | English |
| S-SHO-08 | First Pier (reseller/implementer, not Shopify) | Shopify POS Offline Mode: Yes, You Can Take Cards (2026) | https://www.firstpier.com/resources/shopify-pos-offline-mode | 2026-12-01 | Third party | English |
| S-SHO-09 | Shopify Community (user forum) | How to sell products by weight and adjust pricing accordingly? | https://community.shopify.com/c/shopify-apps/by-by-weight/m-p/2379477 | 2026-12-01 | Third party (forum reply by an app vendor) | English |
| S-SHO-10 | Programa Emprender LLC via Shopify App Store | Conexion directa al SII. Boletas, facturas y notas de credito. (e-Boletas, listing in German UI) | https://apps.shopify.com/e-boleta?locale=de | 2026-12-01 | Third party (app listing) | German UI, Spanish title |
| S-SHO-11 | Acromatico Development via Shopify App Store | CFDI Express - Mexican Invoice (CFDI 4.0 for POS and online) | https://apps.shopify.com/cfdi-express | 2026-12-01 | Third party (app listing) | English UI, app text Spanish |
| S-ODO-01 | Odoo | Point of Sale - Odoo 18.0 documentation | https://www.odoo.com/documentation/18.0/applications/sales/point_of_sale.html | 2026-12-01 | Official docs (18.0) | English |
| S-ODO-02 | Odoo | Workflow - Odoo 20.0 documentation (Point of Sale use, includes "Offline POS") | https://www.odoo.com/documentation/20.0/applications/sales/point_of_sale/use.html | 2026-12-01 | Official docs (20.0) | English |
| S-ODO-03 | Odoo | Hardware - Odoo saas-18.3 documentation | https://www.odoo.com/documentation/saas-18.3/applications/sales/point_of_sale/pos_hardware.html | 2026-12-01 | Official docs (saas-18.3) | English |
| S-ODO-04 | Odoo | Default barcode nomenclature - Odoo master documentation | https://www.odoo.com/documentation/master/applications/inventory_and_mrp/barcode/operations/barcode_nomenclature.html | 2026-12-01 | Official docs (master) | English |
| S-ODO-05 | Odoo | Barcodes - Odoo 18.0 documentation (Point of Sale) | https://www.odoo.com/documentation/18.0/applications/sales/point_of_sale/shop/barcode.html | 2026-12-01 | Official docs (18.0) | English |
| S-ODO-06 | Odoo | Units of measure - Odoo 18.0 documentation | https://www.odoo.com/documentation/18.0/applications/inventory_and_mrp/inventory/product_management/configure/uom.html | 2026-12-01 | Official docs (18.0) | English |
| S-ODO-07 | Odoo | Packaging - Odoo 18.0 documentation | https://www.odoo.com/documentation/18.0/applications/inventory_and_mrp/inventory/product_management/configure/packaging.html | 2026-12-01 | Official docs (18.0) | English |
| S-ODO-08 | Odoo | Pricelists - Odoo 18.0 documentation (Point of Sale) | https://www.odoo.com/documentation/18.0/applications/sales/point_of_sale/pricing/pricelists.html | 2026-12-01 | Official docs (18.0) | English |
| S-ODO-09 | Odoo | Discounts - Odoo 18.0 documentation (Point of Sale) | https://www.odoo.com/documentation/18.0/applications/sales/point_of_sale/pricing/discounts.html | 2026-12-01 | Official docs (18.0) | English |
| S-ODO-10 | Odoo | Chile - Odoo 18.0 documentation | https://www.odoo.com/documentation/18.0/applications/finance/fiscal_localizations/chile.html | 2026-12-01 | Official docs (18.0) | English |
| S-ODO-11 | Odoo | Mexico - Odoo master documentation | https://www.odoo.com/documentation/master/applications/finance/fiscal_localizations/mexico.html | 2026-12-01 | Official docs (master) | English |
| S-ODO-12 | Odoo | Odoo Pricing / Discover Odoo Plans | https://www.odoo.com/pricing | 2026-12-01 | Pricing page | English |
| S-SQU-01 | Square | Process offline payments - Square Support Center (US) | https://squareup.com/help/us/en/article/7777-process-card-payments-with-offline-mode | 2026-12-01 | Official help center | English |
| S-SQU-02 | Square | View offline payments - Square Support Center (US) | https://squareup.com/help/us/en/article/8551-view-offline-payments | 2026-12-01 | Official help center | English |
| S-SQU-03 | Square | International Development (Square Developer) | https://developer.squareup.com/docs/international-development | 2026-12-01 | Official developer docs | English |
| S-SQU-04 | Square | Enable Stock Conversion (Square Developer) | https://developer.squareup.com/docs/inventory-api/enable-stock-conversion | 2026-12-01 | Official developer docs | English |
| S-SQU-05 | Square | Inventory API Process Flow (Square Developer; fetched in selective mode, "offline" sections) | https://developer.squareup.com/docs/inventory-api/how-it-works | 2026-12-01 | Official developer docs | English |
| S-SQU-06 | Square | Sell items by weight - Square Support Centre (United Kingdom) | https://api.squareup.com/help/gb/en/article/6694-sell-items-by-weight | 2026-12-01 | Official help center | English |
| S-SQU-07 | Square | Set up your barcode label printing scale - Square Support Center (US) | https://api.squareup.com/help/us/en/article/7419-scanning-bar-codes-from-label-printing-scales-on-point-of-sale | 2026-12-01 | Official help center | English |
| S-SQU-08 | Square | Square Processing Fees, Plans, and Software Pricing (US) | https://squareup.com/us/en/pricing | 2026-12-01 | Pricing page | English |
| S-SQU-09 | Square | Switch to the new Square subscription plans - Square Support Center (US) | https://squareup.com/help/us/en/article/8569-switch-to-the-new-square-subscription-plans | 2026-12-01 | Official help center | English |
| S-SQU-10 | Square | Create item price overrides - Square Support Center (US) | https://squareup.com/help/us/en/article/8242-create-item-price-overrides-for-multiple-locations-in-square-dashboard | 2026-12-01 | Official help center | English |
| S-SQU-11 | Square | Create and manage multiple locations - Square Support Center (US) | https://squareup.com/help/us/en/article/5580-manage-multiple-locations-with-square | 2026-12-01 | Official help center | English |
| S-SQU-12 | Square | Create and edit open tickets - Square Support Center (US) | https://squareup.com/help/us/en/article/5337-use-open-tickets-with-square | 2026-12-01 | Official help center | English |
| S-SQU-13 | Square | Start and end a cash drawer session - Square Support Center (US) | https://squareup.com/help/us/en/article/8344-start-and-end-a-cash-drawer-session | 2026-12-01 | Official help center | English |

---

## 6. Unreachable

Attempt date for every row: 2026-12-01. Claims that depended on these pages are UNCONFIRMED in this file.

| Vendor | URL attempted | Result | Dependent claim left UNCONFIRMED |
|---|---|---|---|
| Shopify | https://help.shopify.com/en/manual/sell-in-person/shopify-pos/faq | HTTP 403 | Supported devices, countries and POS availability in Chile and Mexico |
| Shopify | https://help.shopify.com/en/manual/sell-in-person/shopify-pos/selling-offline | HTTP 403 | Official offline overview |
| Shopify | https://help.shopify.com/manual/sell-in-person/shopify-pos/selling-offline | HTTP 403 | Same, alternate URL form |
| Shopify | https://help.shopify.com/en/manual/sell-in-person/shopify-pos/selling-offline/offline-features | HTTP 403 | Official list of what works offline |
| Shopify | https://help.shopify.com/en/manual/sell-in-person/shopify-pos/selling-offline/offline-checkout | HTTP 403 | Official offline checkout rules and limits |
| Shopify | https://help.shopify.com/en/manual/payments/shopify-payments/supported-countries/mexico | HTTP 403 | Shopify Payments and POS availability in Mexico |
| Odoo | https://www.odoo.com/documentation/18.0/applications/sales/point_of_sale/configuration/pos_proxy.html | HTTP 404 (URL guessed, does not exist) | none; offline behaviour taken from the 20.0 page instead |
| Odoo | https://www.odoo.com/documentation/18.0/applications/sales/point_of_sale/offline.html | HTTP 404 (URL guessed, does not exist) | none; same as above |
| Odoo | https://www.odoo.com/documentation/18.0/applications/sales/point_of_sale/products/barcode.html | HTTP 404 (URL guessed, does not exist) | none; barcode behaviour taken from the 18.0 shop/barcode page and the master nomenclature page |
| Square | https://developer.squareup.com/reference/square/objects/CatalogItemVariation | Opened but no readable content extracted | Catalog variation field detail (sellable/stockable by measurement unit); stock-conversion page used instead |

Not attempted or not opened (so not cited): Shopify Admin plan pricing page, Vendus API reference (api documentation site), Square multi-barcode and tax articles, Odoo IoT and receipt-printer pages, Odoo POS keyboard-shortcut documentation. These are the pages to open first in a follow-up.

---

## 7. Evidence counts

Counted by script over the statement tables of sections 1 to 4 (each table row is one statement; rows in the profile, offline, supermarket, product master, multi-tenant and fiscal tables are all included).

| Competitor | VERIFIED | CLAIMED | UNCONFIRMED | Total statements |
|---|---|---|---|---|
| Vendus | 29 | 16 | 15 | 60 |
| Shopify POS | 26 | 15 | 16 | 57 |
| Odoo POS | 55 | 0 | 11 | 66 |
| Square POS | 42 | 0 | 10 | 52 |
| All four | 152 | 31 | 52 | 235 |

Reading notes:

- Shopify has the lowest VERIFIED share on operational behaviour because every `help.shopify.com` page returned HTTP 403. Its VERIFIED rows come from the pricing page, changelog and shopify.dev.
- Odoo has the most VERIFIED rows because its documentation is public and versioned. Mixed versions (18.0, saas-18.3, 20.0, master) are used. The offline section is from 20.0 only.
- Vendus offline and hardware statements rest partly on landing-page FAQs, hence CLAIMED.
- A VERIFIED tag on a "no / not supported" statement means an official page states the limit. Where an official page is only silent, the tag is UNCONFIRMED.
