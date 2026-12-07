# Sources: Phase 0 market analysis

Status: in review (Deliverable 1, job 003-pos-platform-discovery).
Assumptions relied on: Q3 (no single-customer sizing), Q5 (Chile first, Mexico likely second). Q6 to Q13 are unanswered.
Open questions: see the review gate in `00-market-analysis.md`.

All entries were opened during this job with a fetch tool on 2026-12-01 (ISO 8601, UTC). Pages that could not be opened are in the "Unreachable" section. No cited URL was reproduced from memory. The guessed URLs (rows U-01 to U-03 and U-B-07 to U-B-09) appear only in the "Unreachable" section, are marked as guesses there, and none of them is cited as evidence. Search-result snippets are not sources.

How the three research notes were merged:

- The source ids are the ids used in the notes (`docs/pos-platform/research/group-a-*.md`, `group-b-*.md`, `group-c-*.md`). Nothing was deduplicated or renumbered, with one exception.
- Id collision: group A and group C both used `S-SII-01` for different SII pages. The group C id is kept (`S-SII-01` is the SII FAQ on power cuts). The group A page (the SII list of authorized boleta providers) is listed as `S-SII-19`. Every group A statement that cited the provider list now cites `S-SII-19`.
- Source type values are copied from the notes (their vocabulary differs slightly between notes). Rule used for tags: official documentation, help center, API reference, pricing page and regulator pages can support VERIFIED. Marketing, third-party and community pages support CLAIMED at most.
- Unreachable ids: group C ids (`U-01` to `U-19`) are kept. Group A rows are `U-A-nn` and group B rows are `U-B-nn`, numbered in the order of the notes. Group A and B did not number them.

## Sources

| Id | Vendor | Page title | Full URL | Access date | Source type | Page language |
|---|---|---|---|---|---|---|
| S-BSA-01 | Bsale | Preguntas frecuentes (Bsale Chile FAQ) | https://www.bsale.cl/sheet/faq-bsale | 2026-12-01 | Marketing (vendor FAQ) | Spanish |
| S-BSA-02 | Bsale | Precios y planes Bsale (Desde 1,3 UF + IVA al mes) | https://www.bsale.cl/sheet/precios | 2026-12-01 | Pricing page | Spanish |
| S-BSA-03 | Bsale | Sucursal Adicional Bsale | https://www.bsale.cl/product/sucursal-adicional-bsale | 2026-12-01 | Pricing page (add-on) | Spanish |
| S-BSA-04 | Bsale | Preguntas frecuentes - Bsale app | https://ayuda.bsale.io/support/solutions/articles/151000216631-preguntas-frecuentes-bsale-app | 2026-12-01 | Official docs (help center) | Spanish |
| S-BSA-05 | Bsale | Productos y servicios (Documentación API Bsale, Mexico variant) | https://docs.bsale.dev/MX/productos-y-servicios/ | 2026-12-01 | Official docs (API) | Spanish |
| S-BSA-06 | Bsale | Documentos (Documentación API Bsale) | https://docs.bsale.dev/documentos/ | 2026-12-01 | Official docs (API) | Spanish |
| S-BSA-07 | Bsale | Configuración de códigos de barras compuestos | https://ayuda.bsale.io/support/solutions/articles/151000212429-configuraci%C3%B3n-de-c%C3%B3digos-de-barras-compuestos | 2026-12-01 | Official docs (help center) | Spanish |
| S-BSA-08 | Bsale | ¿Cómo asignar una lista de precios a una sucursal? | https://ayuda.bsale.io/support/solutions/articles/151000217908--c%C3%B3mo-asignar-una-lista-de-precios-a-una-sucursal- | 2026-12-01 | Official docs (help center) | Spanish |
| S-BSA-09 | Bsale | ¿Se puede cerrar por turno la caja? | https://imaginex.freshdesk.com/support/solutions/articles/151000017339--se-puede-cerrar-por-turno-la-caja- | 2026-12-01 | Official docs (help center, legacy host) | Spanish |
| S-BSA-10 | Bsale | Precios y planes de Bsale México (Desde $860 MXN al mes) | https://www.bsale.com.mx/sheet/precios | 2026-12-01 | Pricing page | Spanish |
| S-BSA-11 | Bsale | Sistema de punto de venta para pymes (Bsale Chile home) | https://www.bsale.cl/ | 2026-12-01 | Marketing | Spanish |
| S-BSA-12 | Bsale | Webhooks (Documentación API Bsale) | https://docs.bsale.dev/MX/webhooks/ | 2026-12-01 | Official docs (API) | Spanish |
| S-BSA-13 | Bsale | Inicio Documentación API Bsale | https://docs.bsale.dev/ | 2026-12-01 | Official docs (API index) | Spanish |
| S-BSA-14 | Bsale | Plan Estándar | https://www.bsale.cl/product/plan-estandar | 2026-12-01 | Pricing page | Spanish |
| S-DEF-01 | Defontana | Software y Sistema de punto de venta Defontana | https://www.defontana.com/cl/pos-tivendo | 2026-12-01 | Pricing page and marketing | Spanish |
| S-DEF-02 | Defontana | Tivendo S.O.S | https://intercom.help/defontana-pos-tivendo/es/articles/6536604-tivendo-s-o-s | 2026-12-01 | Official docs (help center) | Spanish |
| S-DEF-03 | Defontana | Facturar en modo Offline en Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/6536639-facturar-en-modo-offline-en-tivendo | 2026-12-01 | Official docs (help center) | Spanish |
| S-DEF-04 | Defontana | ¿Como sincronizar las ventas de Tivendo S.O.S? | https://intercom.help/defontana-pos-tivendo/es/articles/11713624-como-sincronizar-las-ventas-de-tivendo-s-o-s | 2026-12-01 | Official docs (help center) | Spanish |
| S-DEF-05 | Defontana | Software y Sistema de punto de venta en México | https://www.defontana.com/mx/punto-de-ventas | 2026-12-01 | Marketing | Spanish |
| S-DEF-06 | Defontana | POS (Defontana Chile) | https://digital.defontana.com/pos | 2026-12-01 | Marketing (FAQ) | Spanish |
| S-DEF-07 | Defontana | Lector de etiquetas para balanzas en Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/9217506-lector-de-etiquetas-para-balanzas-en-tivendo | 2026-12-01 | Official docs (help center) | Spanish |
| S-DEF-08 | Defontana | Crear artículos en Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/5331080-crear-articulos-en-tivendo | 2026-12-01 | Official docs (help center) | Spanish |
| S-DEF-09 | Defontana | Guía: Punto de Venta (Tvendo) — Configuración y Operación | https://intercom.help/defontanaerp/es/articles/15089387-guia-punto-de-venta-tvendo-configuracion-y-operacion | 2026-12-01 | Official docs (help center guide) | Spanish |
| S-DEF-10 | Defontana | Emitir ventas en Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/5331041-emitir-ventas-en-tivendo | 2026-12-01 | Official docs (help center) | Spanish |
| S-DEF-11 | Defontana | Unidades de medida Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/5745325-unidades-de-medida-tivendo | 2026-12-01 | Official docs (help center) | Spanish |
| S-DEF-12 | Defontana | Solicitar Folios Automáticos desde Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/9811013-solicitar-folios-automaticos-desde-tivendo | 2026-12-01 | Official docs (help center) | Spanish |
| S-DEF-13 | Defontana | Suspender y recuperar ventas en Tivendo | https://intercom.help/defontanaerp/es/articles/5331052-suspender-y-recuperar-ventas-en-tivendo | 2026-12-01 | Official docs (help center) | Spanish |
| S-DEF-14 | Defontana | Packs de Artículos Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/5331098-packs-de-articulos-tivendo | 2026-12-01 | Official docs (help center) | Spanish |
| S-DEF-15 | Defontana | Importador CAF Tivendo | https://intercom.help/defontana-pos-tivendo/es/articles/5734820-importador-caf-tivendo | 2026-12-01 | Official docs (help center) | Spanish |
| S-DEF-16 | Defontana | Guía: Punto de Venta (Tivendo) — Configuración, Inventario y Simulación de Ventas | https://intercom.help/defontanaerp/es/articles/15089433-guia-punto-de-venta-tivendo-configuracion-inventario-y-simulacion-de-ventas | 2026-12-01 | Official docs (help center guide) | Spanish |
| S-DEF-17 | Defontana | Defontana ERP e integraciones | https://www.defontana.com/cl/funcionalidades_erp_integraciones | 2026-12-01 | Marketing | Spanish |
| S-TOT-01 | Toteat | Planes y precios para Restaurantes, Bares y Cadenas (Chile) | https://toteat.com/precios | 2026-12-01 | Pricing page | Spanish |
| S-TOT-02 | Toteat | Planes y precios para Restaurantes, Bares y Cadenas (Mexico) | https://toteat.com/es-mx/precios | 2026-12-01 | Pricing page | Spanish |
| S-TOT-03 | Toteat | Facturación electrónica (es-mx) | https://toteat.com/es-mx/productos/boletas-electronicas | 2026-12-01 | Marketing | Spanish |
| S-TOT-04 | Toteat | Toteat vs Fudo en Chile. Qué incluye cada plan | https://toteat.com/comparacion/toteat-vs-fudo | 2026-12-01 | Marketing (vendor comparison) | Spanish |
| S-TOT-05 | Toteat | Todos nuestros productos (Chile) | https://toteat.com/productos | 2026-12-01 | Marketing | Spanish |
| S-TOT-06 | Toteat | Centro de ayuda | https://toteat.com/ayuda | 2026-12-01 | Official docs (help center landing) | Spanish |
| S-TOT-07 | Toteat | ¿Cómo emitir notas de crédito electrónicas? | https://toteat.com/ayuda/facturacion-y-documentos-legales/articulo-ayuda/como-emitir-notas-de-credito-electronicas | 2026-12-01 | Official docs (help center) | Spanish |
| S-TOT-08 | Toteat | Todos nuestros productos (es-MX) | https://www.toteat.com/es-MX/productos | 2026-12-01 | Marketing | Spanish |
| S-TOT-09 | Toteat | Integraciones de Toteat y APIs (es-mx) | https://toteat.com/es-mx/productos/integraciones | 2026-12-01 | Marketing | Spanish |
| S-LOY-01 | Loyverse | Offline use of Loyverse POS | https://help.loyverse.com/help/offline-work-of-pos | 2026-12-01 | Official docs (help center) | English |
| S-LOY-02 | Loyverse | Loyverse Point of Sales Features | https://loyverse.com/features | 2026-12-01 | Marketing (feature list) | English |
| S-LOY-03 | Loyverse | Pricing | https://loyverse.com/pricing | 2026-12-01 | Pricing page | English |
| S-LOY-04 | Loyverse | How to scan barcodes with embedded weight | https://help.loyverse.com/help/barcodes-with-embedded-weight | 2026-12-01 | Official docs (help center) | English |
| S-LOY-05 | Loyverse | How to sell items by weight | https://help.loyverse.com/help/how-sell-items-weight | 2026-12-01 | Official docs (help center) | English |
| S-LOY-06 | Loyverse | How to create and manage multiple stores under one account | https://help.loyverse.com/help/how-create-and-manage-multiple | 2026-12-01 | Official docs (help center) | English |
| S-LOY-07 | Loyverse | Shift management in Loyverse POS | https://help.loyverse.com/help/shift-management-loyverse-pos | 2026-12-01 | Official docs (help center) | English |
| S-LOY-08 | Loyverse | Working with the items list in the POS | https://help.loyverse.com/help/displaying-stock-and-cost-items-pos | 2026-12-01 | Official docs (help center) | English |
| S-LOY-09 | Loyverse | How to sell items using barcode scanners | https://help.loyverse.com/help/how-sell-items-using-barcode | 2026-12-01 | Official docs (help center) | English |
| S-LOY-10 | Loyverse | Loyverse API (POS integration) | https://loyverse.com/en-us/loyverse-pos-api | 2026-12-01 | Marketing | English |
| S-LOY-11 | Loyverse | How to use variants of items | https://help.loyverse.com/help/how-use-variants-items | 2026-12-01 | Official docs (help center) | English |
| S-LOY-12 | Loyverse | How to add barcodes to items | https://help.loyverse.com/help/how-add-barcodes-items | 2026-12-01 | Official docs (help center) | English |
| S-LOY-13 | Loyverse | How to configure taxes in the Back Office | https://help.loyverse.com/help/how-configur-taxes | 2026-12-01 | Official docs (help center) | English |
| S-LOY-14 | Loyverse | Supported printers | https://help.loyverse.com/help/supported-printers | 2026-12-01 | Official docs (help center) | English |
| S-LOY-15 | Loyverse | FAQs about Loyverse API | https://support.loyverse.com/en/articles/8061203-faqs-about-loyverse-api | 2026-12-01 | Official docs (support center) | English |
| S-LOY-16 | Loyverse | Invoicer autofacturador (App Marketplace, Mexico) | https://loyverse.com/marketplace/invoicer | 2026-12-01 | Marketing (third-party app listing) | Spanish |
| S-LOY-17 | Loyverse | Electronic Invoicing for LATAM (App Marketplace) | https://loyverse.com/marketplace/latam | 2026-12-01 | Marketing (third-party app listing) | Spanish |
| S-LOY-18 | Loyverse | Forum topic: integración de facturación electrónica para México | https://loyverse.town/topic/5858-alguien-sabe-si-existe-alguna-integracion-de-facturacion-electronica-para-mexico/ | 2026-12-01 | Third party (community forum) | Spanish |
| S-LOY-19 | Loyverse | How to sell liquids | https://help.loyverse.com/help/how-sell-liquids | 2026-12-01 | Official docs (help center) | English |
| S-LOY-20 | Loyverse | How to order items by boxes, and then sell them by the piece | https://help.loyverse.com/help/how-order-items-by-boxes | 2026-12-01 | Official docs (help center) | English |
| S-LOY-21 | Loyverse | How to create a composite item | https://help.loyverse.com/help/how-create-composite-item | 2026-12-01 | Official docs (help center) | English |
| S-LOY-22 | Loyverse | Loyverse Support Center, Sales (stub page) | https://help.loyverse.com/help/sales | 2026-12-01 | Official docs (help center, stub) | English |
| S-ADD-01 | Zplus | Zplus · Tu negocio, un paso más adelante | https://zplus.cl/ | 2026-12-01 | Marketing and pricing | Spanish |
| S-ADD-02 | Pudú Tecnología | Pudú — Punto de venta y facturación electrónica para tu negocio | https://pudutecnologia.cl/ | 2026-12-01 | Marketing and pricing | Spanish |
| S-ADD-03 | Aces SpA | Punto de Venta, Balanzas y Boleta Electrónica | https://www.acesspa.cl/ | 2026-12-01 | Marketing (store page) | Spanish |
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
| S-LIG-01 | Lightspeed | Retail POS System - Point of Sale Software | https://www.lightspeedhq.com/pos/retail/ | 2026-12-01 | Marketing | English |
| S-LIG-02 | Lightspeed | POS System Price for Retail - Lightspeed Commerce | https://www.lightspeedhq.com/pos/retail/pricing/ | 2026-12-01 | Pricing page (amounts not in extracted text) | English |
| S-LIG-03 | Lightspeed | Verkopen in offline modus (Retail X-Series help center) | https://x-series-support.lightspeedhq.com/hc/nl/articles/25534272395163-Verkopen-in-offline-modus | 2026-12-01 | Official docs (help center). Not re-verified, manual browser check needed (HTTP 403 Cloudflare on a later fetch) | Dutch |
| S-LIG-04 | Lightspeed | Processing payments in standalone and offline mode | https://x-series-support.lightspeedhq.com/hc/en-us/articles/25534087398171-Processing-payments-in-standalone-and-offline-mode | 2026-12-01 | Official docs (help center) | English |
| S-LIG-05 | Lightspeed | Gewogen producten maken en verkopen in Retail POS (X-Series) | https://x-series-support.lightspeedhq.com/hc/nl/articles/25534180905243-Gewogen-producten-maken-en-verkopen-in-Retail-POS-X-Series | 2026-12-01 | Official docs (help center) | Dutch |
| S-LIG-06 | Lightspeed | Adding and editing multiple scannable barcodes | https://x-series-support.lightspeedhq.com/hc/en-us/articles/25534108363547-Adding-and-editing-multiple-scannable-barcodes | 2026-12-01 | Official docs (help center) | English |
| S-LIG-07 | Lightspeed | Pricebooks (X-Series API v2026.01) | https://x-series-api.lightspeedhq.com/v2026.01/docs/pricebooks | 2026-12-01 | Official docs (API) | English |
| S-LIG-08 | Lightspeed | Getting started FAQ (Retail X-Series) | https://x-series-support.lightspeedhq.com/hc/en-us/articles/25534062885659-Getting-started-FAQ | 2026-12-01 | Official docs (help center) | English |
| S-LIG-09 | Lightspeed | Setting up taxes (Retail X-Series) | https://x-series-support.lightspeedhq.com/hc/en-us/articles/25534056135963-Setting-up-taxes | 2026-12-01 | Official docs (help center) | English |
| S-LIG-10 | Lightspeed | POS System - Point of Sale for Retail and Restaurant (Mexico) | https://www.lightspeedhq.com/mx/ | 2026-12-01 | Marketing | Spanish |
| S-LIG-11 | Lightspeed | Retail POS system (Mexico) | https://www.lightspeedhq.com/mx/pos/retail/ | 2026-12-01 | Marketing | Spanish |
| S-MIC-01 | Oracle | Offline Transactions (Xstore POS Mobile guide 25.0) | https://docs.oracle.com/en/industries/retail/retail-xstore-point-of-service/25.0/rpxmo/offline-transactions.htm | 2026-12-01 | Official docs | English |
| S-MIC-02 | Oracle | Introduction to Oracle Retail Xstore POS (26.0, includes Feature Availability table) | https://docs.oracle.com/en/industries/retail/retail-xstore-point-of-service/26.0/rpxmo/introduction-oracle-retail-xstore-pos.htm | 2026-12-01 | Official docs | English |
| S-MIC-03 | Oracle | Entering Items (Xstore POS user guide 21.0) | https://docs.oracle.com/en/industries/retail/retail-xstore-point-of-service/21.0/rpxug/entering-items.htm | 2026-12-01 | Official docs | English |
| S-MIC-04 | Oracle | Oracle Retail Xstore Suite release notes, feature summary (21.0) | https://docs.oracle.com/en/industries/retail/retail-xstore-point-of-service/21.0/rxprh/c_feature_summary.htm | 2026-12-01 | Official docs (release notes) | English |
| S-MIC-05 | Oracle | Online and Offline Communication Modes (Simphony POS user guide, 18.2 path) | https://docs.oracle.com/cd/F10429_01/doc.182/f10214/c_workstation_online_offline_modes.htm | 2026-12-01 | Official docs | English |
| S-MIC-06 | Oracle | Introduction to Simphony (19.4) | https://docs.oracle.com/en/industries/food-beverage/simphony/19.4/simcg/c_simphony_intro.htm | 2026-12-01 | Official docs | English |
| S-MIC-07 | Oracle | Simphony POS Systems (oracle.com/food-beverage/micros) | https://www.oracle.com/food-beverage/micros/ | 2026-12-01 | Marketing | English |
| S-NCR-01 | NCR Voyix | Grocery POS Systems & Retail Software | https://www.ncrvoyix.com/industry/retail/grocery-drug-mass-merchandise | 2026-12-01 | Marketing | English |
| S-NCR-02 | NCR Voyix | Voyix POS: Retail POS System | https://www.ncrvoyix.com/platform/retail-applications/checkout/point-of-sale | 2026-12-01 | Marketing | English |
| S-SII-01 | SII Chile | FAQ: how to issue boletas during power cuts or sporadic situations | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7837.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-02 | SII Chile | FAQ: can non-electronic or manual documents be issued (ID 001.380.6214.007) | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_6214.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-03 | SII Chile | FAQ: non-correlative folios in the SII boleta system | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7870.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-04 | SII Chile | FAQ: are folios assigned one by one (CAF, custody, recovery, annulment) | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_6569.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-05 | SII Chile | FAQ: do I need internet to use the boleta system | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7801.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-06 | SII Chile | FAQ: boletas issued without stamp in the e-Boleta app | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7871.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-07 | SII Chile | FAQ: must electronic boletas be sent to the SII (ID 001.380.7671.006) | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7671.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-08 | SII Chile | FAQ: obligations of boleta issuers | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_6566.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-09 | SII Chile | FAQ: daily sales summary (Resumen de Ventas Diarias) | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7679.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-10 | SII Chile | News: SII publishes resolution on electronic boleta issuance (2020-07-03) | https://www.sii.cl/noticias/2020/030720noti01er.htm | 2026-12-01 | Regulator news | Spanish |
| S-SII-11 | SII Chile | FAQ: paper documents for outages, contingency and offline DTE | https://www.sii.cl/preguntas_frecuentes/factura_electronica/001_003_0891.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-12 | SII Chile | FAQ: "REPARO Fecha CAF Antiguo" message | https://www.sii.cl/preguntas_frecuentes/factura_electronica/001_003_6422.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-13 | SII Chile | FAQ: skipped folio in the SII free invoicing system | https://www.sii.cl/preguntas_frecuentes/factura_electronica/001_003_6491.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-14 | SII Chile | FAQ: validity of CAFs | https://www.sii.cl/preguntas_frecuentes/factura_electronica/001_003_6968.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-15 | SII Chile | FAQ: what to do with expired CAFs (ID 001.003.6970.002) | https://www.sii.cl/preguntas_frecuentes/factura_electronica/001_003_6970.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-16 | SII Chile | FAQ: how to register as boleta issuer with a market solution | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7667.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-17 | SII Chile | FAQ: copy of boleta or payment voucher to the customer | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_8790.htm | 2026-12-01 | Regulator FAQ | Spanish |
| S-SII-18 | SII Chile | Exige tu Boleta - Boleta Electrónica | https://www.sii.cl/destacados/boletas_electronicas/ | 2026-12-01 | Regulator consumer page (partial text extracted) | Spanish |
| S-SII-19 | SII (Chile tax authority) | Autorización de proveedores de emisión de Boleta Electrónica Renamed from S-SII-01 in the group A note (id collision with the group C S-SII-01). | https://www.sii.cl/servicios_online/3785-proveedores_autorizados_be.html | 2026-12-01 | Regulator page | Spanish |
| S-MEX-01 | SAT Mexico | Proveedores Autorizados de Certificación (PAC´S) | https://wwwmat.sat.gob.mx/consulta/76969/proveedores-autorizados-de-certificacion-(pac%C2%B4s)- | 2026-12-01 | Regulator portal | Spanish |
| S-MEX-02 | SAT Mexico | Cancelación de facturas (nuevo esquema de cancelación) | https://wwwmat.sat.gob.mx/consultas/91447/nuevo-esquema-de-cancelacion | 2026-12-01 | Regulator portal | Spanish |
| S-MEX-03 | SAT Mexico | Factura: casos en que no se requiere aceptación del receptor | https://sat.gob.mx/minisitio/Factura/cancela_procesocancelacion.htm | 2026-12-01 | Regulator portal (partial text extracted) | Spanish |
| S-MEX-04 | SAT Mexico | Regla 2.7.1.21 (URL slug regla-2.7.1.24), operations with the public in general | https://wwwmat.sat.gob.mx/articulo/90959/regla-2.7.1.24 | 2026-12-01 | Regulator portal (RMF 2024 text) | Spanish |
| S-MEX-05 | SAT Mexico | Ley del IVA, Artículo 1o | https://wwwmat.sat.gob.mx/articulo/19848/articulo-1 | 2026-12-01 | Regulator portal (law text) | Spanish |
| S-MEX-06 | Odoo | Mexico (fiscal localization), Odoo 18.0 documentation | https://www.odoo.com/documentation/18.0/applications/finance/fiscal_localizations/mexico.html | 2026-12-01 | Vendor official docs | English |
| S-MEX-07 | Solución Factible (PAC) | Factura Electrónica, Huso Horario | https://solucionfactible.com/sfic/capitulos/timbrado/huso_horario.jsp | 2026-12-01 | Third party (PAC vendor page) | Spanish |
| S-GS1-01 | GS1 | GS1 General Specifications Standard, Release 26.0 (Jan 2026) | https://ref.gs1.org/standards/genspecs/ | 2026-12-03 | Official specification | English |

Source ids by prefix: BSA Bsale, DEF Defontana, TOT Toteat, LOY Loyverse, ADD additional candidates (added by analyst, not in brief), VEN Vendus, SHO Shopify, ODO Odoo, SQU Square, LIG Lightspeed, MIC Oracle, NCR NCR Voyix, SII Chile tax authority (regulator), MEX Mexico tax authority (regulator) and the Odoo Mexico localization page.

## Unreachable

Attempt date for each row is 2026-12-01 unless the row says otherwise. Any claim that depended on one of these pages is UNCONFIRMED. Some rows record pages that were found only as search-result snippets and not opened. For the Shopify rows the cause is HTTP 403 on every `help.shopify.com` page tried. For the NCR Voyix rows the cause is a TLS certificate error or an empty extraction after a redirect. These are access limits of this research run, not findings about the vendors.

| Id | Vendor | URL attempted | Attempt date | Result | Claims left UNCONFIRMED |
|---|---|---|---|---|---|
| U-A-01 | Bsale | https://ayuda.bsale.app/support/solutions/articles/151000195107-preguntas-frecuentes-bsale-app | 2026-12-01 | HTTP 302 to a login (OAuth) page on another origin. Not followed. The same article was read on `ayuda.bsale.io` instead. | None (equivalent article opened as S-BSA-04). |
| U-A-02 | Bsale | https://bsalehelp.zendesk.com/hc/es/articles/218952927--C%C3%B3mo-generar-una-boleta-o-factura-en-el-Punto-de-Venta-POS- | 2026-12-01 | Returned a login page ("Imaginex"). No article content. | How to issue boleta/factura at the POS (web POS flow, scan-to-add, offline behaviour). |
| U-A-03 | Loyverse | https://developer.loyverse.com | 2026-12-01 | "Could not extract readable content". | API object model, scopes and rate limits. |
| U-A-04 | Loyverse | https://developer.loyverse.com/docs/ | 2026-12-01 | Page returned only a sign-in shell. | API reference details. |
| U-A-05 | Defontana | https://defontana.atlassian.net/wiki/spaces/CDAV2/pages/19923368 | 2026-12-01 | "Could not extract readable content". | SID API method list and capabilities. |
| U-B-01 | Shopify | https://help.shopify.com/en/manual/sell-in-person/shopify-pos/faq | 2026-12-01 | HTTP 403 | Supported devices, countries and POS availability in Chile and Mexico |
| U-B-02 | Shopify | https://help.shopify.com/en/manual/sell-in-person/shopify-pos/selling-offline | 2026-12-01 | HTTP 403 | Official offline overview |
| U-B-03 | Shopify | https://help.shopify.com/manual/sell-in-person/shopify-pos/selling-offline | 2026-12-01 | HTTP 403 | Same, alternate URL form |
| U-B-04 | Shopify | https://help.shopify.com/en/manual/sell-in-person/shopify-pos/selling-offline/offline-features | 2026-12-01 | HTTP 403 | Official list of what works offline |
| U-B-05 | Shopify | https://help.shopify.com/en/manual/sell-in-person/shopify-pos/selling-offline/offline-checkout | 2026-12-01 | HTTP 403 | Official offline checkout rules and limits |
| U-B-06 | Shopify | https://help.shopify.com/en/manual/payments/shopify-payments/supported-countries/mexico | 2026-12-01 | HTTP 403 | Shopify Payments and POS availability in Mexico |
| U-B-07 | Odoo | https://www.odoo.com/documentation/18.0/applications/sales/point_of_sale/configuration/pos_proxy.html | 2026-12-01 | HTTP 404 (URL guessed, does not exist) | none; offline behaviour taken from the 20.0 page instead |
| U-B-08 | Odoo | https://www.odoo.com/documentation/18.0/applications/sales/point_of_sale/offline.html | 2026-12-01 | HTTP 404 (URL guessed, does not exist) | none; same as above |
| U-B-09 | Odoo | https://www.odoo.com/documentation/18.0/applications/sales/point_of_sale/products/barcode.html | 2026-12-01 | HTTP 404 (URL guessed, does not exist) | none; barcode behaviour taken from the 18.0 shop/barcode page and the master nomenclature page |
| U-B-10 | Square | https://developer.squareup.com/reference/square/objects/CatalogItemVariation | 2026-12-01 | Opened but no readable content extracted | Catalog variation field detail (sellable/stockable by measurement unit); stock-conversion page used instead |
| U-01 | Lightspeed | https://www.lightspeedhq.com/pos/pricing/ | 2026-12-01 | HTTP 404 (URL guessed from memory) | nothing |
| U-02 | SII | https://www.sii.cl/factura_electronica/factura_mercado/boleta_electronica.htm | 2026-12-01 | HTTP 404 (URL guessed from memory) | nothing |
| U-03 | SAT | https://www.sat.gob.mx/portal/public/tramites/factura-electronica | 2026-12-01 | page returned no extractable content (URL guessed) | nothing |
| U-04 | NCR Voyix | https://www.docs.ncr.com/retail/ncr-voyix-loyalty/userguide/topics/nvl-offline (redirects to developer.ncrvoyix.com) | 2026-12-01 | cross-origin redirect, then empty extraction | NCR offline sync (UNCONFIRMED) |
| U-05 | NCR Voyix | https://onlinehelp.ncrvoyix.com/Retail/Solutions/AdvancedStore/Release_6.8_R36/HTML/Topics/POS-Features/1-GettingStarted/1-Overview/1-PosGetStarted-Overview.htm (and R34 variant) | 2026-12-01 | TLS certificate could not be verified | NCR Advanced Store docs (UNCONFIRMED) |
| U-06 | NCR Voyix | https://developer.ncrvoyix.com/restaurant/aloha-cloud/using/understanding_order_methods (redirected from docs.ncr.com) | 2026-12-01 | empty extraction | NCR Aloha offline (UNCONFIRMED) |
| U-07 | SAT | http://omawww.sat.gob.mx/tramitesyservicios/Paginas/documentos/PregFrecCFDIVer4_0.pdf | 2026-12-01 | timeout 30 s, twice | CFDI 4.0 FAQ |
| U-08 | SAT | http://omawww.sat.gob.mx/tramitesyservicios/Paginas/documentos/GuiallenadoCFDIglobal311221.pdf | 2026-12-01 | timeout 30 s, twice | CFDI 4.0 global invoice fill-in guide |
| U-09 | SAT | http://omawww.sat.gob.mx/tramitesyservicios/Paginas/anexo_20.htm | 2026-12-01 | timeout 30 s, twice | CFDI 4.0 sole valid version date |
| U-10 | SAT | http://omawww.sat.gob.mx/informacion_fiscal/factura_electronica/Documents/cfdi/PyRFactElect.pdf | 2026-12-01 | timeout 30 s | global invoice FAQ |
| U-11 | SAT | https://www.sat.gob.mx/articulo/77748/regla-2.7.5.1 | 2026-12-01 | HTTP 403 | nothing |
| U-12 | SAT | https://www.sat.gob.mx/articulo/90959/regla-2.7.1.24 (www host) | 2026-12-01 | timeout 30 s (the wwwmat host copy opened as S-MEX-04) | nothing |
| U-13 | SAT | https://www.sat.gob.mx/aplicacion/75169/servicio-de-facturacion-cfdi-version-4.0-(vigente-a-partir-del-1-de-enero-de-2022) | 2026-12-01 | HTTP 403 | free SAT invoice service |
| U-14 | SAT | http://omawww.sat.gob.mx/informacion_fiscal/factura_electronica/Paginas/verificacion_comprobantes.aspx | 2026-12-01 | timeout 30 s | 24-hour duty to issue invoice after a transaction (only seen in snippet) |
| U-15 | SAT | http://m.sat.gob.mx/informacion_fiscal/obligaciones_fiscales/personas_morales/no_lucrativas/Paginas/comprobantes_simplificados.aspx | 2026-12-01 | timeout 30 s | nothing |
| U-16 | SII | https://www.sii.cl/preguntas_frecuentes/bol_electr_vtas_serv/001_380_7807.htm | 2026-12-01 | search snippet only, page not opened. Snippet says the daily summary is still mandatory, contradicting S-SII-09 | recorded as contradiction |
| U-17 | Oracle | NetSuite and ERP "Mexico Electronic Invoicing" guides on docs.oracle.com | 2026-12-01 | search snippets only, pages not opened | recorded as lead, not evidence |
| U-18 | SAT | https://sat.gob.mx/minisitio/EstimulosFiscalesFronteraNorteSur/region_fronteriza_norte_iva/en_que_consiste.html and https://wwwmat.sat.gob.mx/articulo/38511/criterio-9/iva/nv | 2026-12-01 | search snippets only, pages not opened | IVA 8% border and 0% and exempt |
| U-19 | SAT | http://m.sat.gob.mx/informacion_fiscal/preguntas_frecuentes/Paginas/factura_cfdi.aspx | 2026-12-01 | search snippets only, page not opened | CSD and LCO |

Pages named in the notes as not attempted, so not cited: Shopify Admin plan pricing page, Vendus API reference site, Square multi-barcode and tax articles, Odoo IoT and receipt-printer pages, Odoo POS keyboard-shortcut documentation, Defontana and Loyverse API references (unreadable). These are the first pages to open in a follow-up.
