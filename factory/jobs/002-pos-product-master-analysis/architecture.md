---
job: 002-pos-product-master-analysis
type: analysis-only (no code changed)
targetRepos: [cc-suite-services, cc-frontend]
candidateRepos_not_in_manifest: []        # see "Out of scope": none needs changes
generated_from: static read of repos + openspec (no live DB / no live SAP queried)
---

# Architecture — 002-pos-product-master-analysis

> Scope of this document: analysis to refresh memory of front and back and to decide how far the existing product master can serve the new POS (tiered wholesale prices, unit/retail price, pack discounts). Nothing was modified. No live database, SAP Service Layer or AWS account was queried, so every statement about **data** (how many price lists exist, which UDF values are filled) is marked *unverified*. Statements about **code** were read directly from the files cited.

## 0. Executive verdict

**Extend, do not reuse as-is, and do not start from zero.**

1. The product master the POS reads today (`ProductService` → `GET maestra/products`) is the thinnest layer in the system. It exposes `code, name, unit, category, active` only. `price`, `sapItemCode` and `sapSyncStatus` are accepted by the API but **not persisted** (they have no column in `ma_productos`; see `produtos.model.ts` comment at "tenant CRUD API"). The POS catalog therefore caches `precioUnitario = 0` for every product today.
2. The system already holds a much richer SAP B1 mirror that covers most of what the POS needs: all price lists per item (ITM1), barcodes per unit of measure (OBCD), UoM groups (OUGP/UGP1), price-list headers with **quantity UDFs** (`U_Cantidad`, `U_CantidadMax`, `U_Bodega`, `U_Tipo`), per-warehouse stock and flags (`U_CC_EsUnitario`, `U_CC_UsaBalanza`). The existing in-store POS (Avdicom/ADCM) is already fed retail/wholesale prices from this mirror with a hard-coded quantity threshold.
3. What is **not** mirrored, and not modelled anywhere: SAP special prices (OSPP/SPP1/SPP2), discount groups (ODSC/OEDG), period & volume discounts, and any validity-window or pack-promotion concept in CC Suite. Sale lines can carry a discount (`sale_detalle.deta_descuento`), but the POS never sends it.
4. Feasibility: tiered wholesale + unit price + UoM-based packs are **feasible with the existing SAP mirror** (needs a read model and a pricing engine, no new SAP sync). Pack/bundle *discounts* (promotions), validity dates and non-SAP tenants need **new tables** in the CC Suite master. Details in §3 and §6.
5. Five existing defects block any pricing work and must be fixed first (§3.4, "Phase 0").

## 1. Current state of the POS

### 1.1 Two different "POS" things exist (do not confuse them)

| | In-store legacy POS feed ("Advicom"/"Avdicom", ADCM) | New in-app POS (`pos-punto-de-venta` OpenSpec change) |
|---|---|---|
| Where | `16-CC_SUITE_SERVICES/integracion-api-pos` (copy of the pre-consolidation repo `12-CC-POS-SYNC/repos/cc-pos-sync`, diff = layer names in `serverless.yml` only) | Frontend `03-frontEnd/src/app/private/pos/` + `core/services/pos-*.ts`; backend `services-api-ventas` + `services-api-maestra/config/pos` |
| Direction | SAP B1 Service Layer → MySQL `cc_pos` mirror → external Advicom DB (`centralcastro`, tables `articulos_sap`, `listasprecios_sap`) | Browser → `ventas/saveVenta` (MySQL `ccsuite_ventas`) |
| Price source | `ma_item_prices` (ITM1) filtered by env `LISTA_PRECIOS`, warehouses by env `LISTA_SUCURSALES` | `GET maestra/products` → `product.price` (always empty, see 1.3) |
| Status | Production batch (cron `cc-pos-{stage}` step functions, hourly/daily) | Implemented on branches; steps 5 (curl) and 17 (E2E) **blocked/unchecked** in `tasks.md`; not archived |

`docs/data-model.md` §9 vs §11 already warns about this naming clash.

### 1.2 New POS — how it works today

- Branch state: `03-frontEnd` on `feature/pos-punto-de-venta` (the manifest says integration branch is `master`, which is a stub per `tasks.md` 0.2). `16-CC_SUITE_SERVICES` on `feature/pos-punto-de-venta-backend` (commit `9f31b3f1` adds folio reservation + `config/pos`).
- Routes: `private/pos/moderna`, `private/pos/supermercado`, config screen `private/configuracion/pos-config`. New role `cashier`.
- Shift open (`PosShiftService.openShift`, `core/services/pos-shift.service.ts`): when online, `ProductService.list({active:true,pageSize:1000})` → map to `PosProduct{productoId, barcode=code, nombre, categoria, precioUnitario=price ?? 0}` → IndexedDB store `pos-catalog` (`PosCatalogCacheService`, keyPath `productoId`, index `barcode`, **one price per product, bulk replace**) → reserve 200 folios (`POST ventas/folios/reservar`).
- Cart (`PosCartService`): line total = `precioUnitario * cantidad`; `subtotal = Σ lines`; `impuesto = subtotal * 0.16`; `descuento` is a single cart-level number set by `applyDiscount(monto)`, **never called by any screen** (only the signal exists). No tier, pack or validity logic.
- Sale (`PosSaleService.buildSaveVentaPayload`): sends `folio, fecha, hora, sucuId, tipoVenta, tipoPago, caja, vendedor, cliente, neto, iva, monto, detalle[{productoId, cantidad, precio, unidad:{nombre:'UN'}}]`. Unit of measure is hard-coded `UN`.
- Backend sale write: `services-api-ventas/src/api/ventas/saveVenta.ts` → tables `sale_ventas`, `sale_detalle` in `ccsuite_ventas`. Detail model (`layers/database/.../detalle.model.ts`) has `codPro, cantidad, precio, valor, descuento, codigoImpuesto, porcentaje, uniId`.

### 1.3 Defects found while tracing price data (all *verified in code*)

| # | Defect | Evidence | Effect |
|---|---|---|---|
| D1 | `price` is not persisted by the tenant CRUD | `produtos.model.ts` `toRow/fromRow` comment: "price/sapItemCode/sapSyncStatus/sapSyncError have no legacy column and are intentionally not persisted"; `list.ts` returns `fromRow` | Product maintainer shows empty price; POS catalog prices are all `0` |
| D2 | `deta_codPro` never filled by POS | POS sends `productoId`; Sequelize attr is `codPro` (`detalle.model.ts`); `bulkCreate` drops unknown keys. `valor` and `descuento` are also not sent | A POS sale line loses its product reference, line total and discount. Unit test mocks hid it (curl/E2E steps blocked) |
| D3 | Tenant scoping of legacy rows | `ma_productos.tenant_id` was added NULLABLE (`maestra-35`); `listPaginated` filters `WHERE tenant_id = ?`; SAP-mirrored rows are written without `tenant_id` (`procesarIntegracion.ts`) | A SAP-mirrored tenant sees an empty POS catalog unless backfilled |
| D4 | Catalog truncation | `pageSize: 1000` in `PosShiftService`; no loop over pages | Catalogs > 1000 items are silently cut |
| D5 | Tax rate and gross/net | `PosCartService.TAX_RATE = 0.16` (copied from the Stitch mock); Chile uses 19% and SAP price lists can be gross (`ma_price_list.IsGrossPrice`) | Wrong IVA, possible double tax. Must be resolved before tier prices matter |
| D6 | Barcode = product code | `pos-shift.service.ts` comment: `Product` has no barcode field | Barcode scan works only if the cashier scans the item code; real EAN/UoM barcodes (`ma_codigos_barra`, `ma_item_bar_code_collection`) are not used |

Related risks seen in passing: `services-api-maestra/src/api/products/serverless.yml` has the API Gateway `authorizer` block **commented out**, and `getTenantIdFromEvent` decodes (does not verify) the bearer token and falls back to `?tenant=` — a caller can pick a tenant. Several SAP integration handlers `console.log` the SAP login object (credentials) — should be removed in any build job touching them. Neither is in this job's scope; both need owner decisions.

## 2. Current product master

### 2.1 Three data layers coexist (naming differs per file: `ccsuite_maestra`, `cc_maestra`, `ccsuit_maestra`, `maestra`, `cc_pos` — treat as environment-specific names, *verify* which are the same physical schema)

**Layer A — Tenant CRUD master (new, SaaS):** `ma_productos` reused by `services-api-maestra/src/api/products/*` (`list/create/update/delete/syncSap`). Fields: `pro_numero_articulo(code), pro_descripcion(name), pro_unidad_medida(unit), pro_grupo(category), pro_inactivo, tenant_id`. The original `products` table (with `price`, `sap_item_code`, `sap_sync_status`) was created in `maestra-29` and **dropped** in `maestra-34`. Sync direction here is CC Suite → SAP (`sapProductSync.ts`: `POST/PATCH Items` with only `ItemCode, ItemName, InventoryUOM, ItgrpCode`).
Endpoints: `GET/POST maestra/products`, `PUT/DELETE maestra/products/{code}`, `POST maestra/products/sync-sap`.
Front: `03-frontEnd/src/app/private/configuracion/products/*` (list, form modal, delete modal; roles `admin`,`product_manager`), `core/services/product.service.ts`, `core/models/product.model.ts`. Legacy micro-frontend copy exists in `03-microFront/repos/cc-config-front` (Angular 17, branch `feature/saas-platform-foundation`), superseded by `03-frontEnd` per `frontend-angular21-consolidation`.

**Layer B — SAP mirror for purchasing/inventory ("cc_maestra"), written by `integracion-api-maestra`:** SAP Service Layer → S3 → SNS/SQS → `procesarIntegracion.ts` (Step Functions `crearIntegracionStep/productosFin/productosError`; hourly `procesarProductosActualizados` incremental by `UpdateDate`; manual `gatillarProceso`). Tables (`Database/maestra.script.sql`):

| Table | SAP origin | Notes |
|---|---|---|
| `ma_productos` | OITM subset | `ItemCode, ItemName, QuantityOnStock, Frozen, UoM group code, BarCode, InventoryItem, Mainsupplier, group name, ArTaxCode, U_CC_DespCentr` |
| `ma_lista_precios` | ITM1 | `lip_numero_articulo, lip_numero_lista, lip_precio FLOAT, lip_currency`. **All price lists** per item |
| `ma_lista_precio_general` | OPLN (service-layer `PriceLists`) | `numero, nombre, activo_sap, prime_currency, u_cantidad, u_cantidad_max`. **No** `U_Bodega`, `U_Tipo`, `ValidFrom/To` here |
| `ma_codigos_barra` | OBCD | `co_codigo, co_numero_articulo, co_unidad_medida, co_unidad_medida_sap_id (UoMEntry)` |
| `ma_grupos_medida`, `ma_unidades_medidas` | OUGP/UGP1, OUOM | group code, alternate unit, base quantity (`gru_cantidad_base`) |
| `ma_productos_stock_locales` | OITW | per sucursal stock, min/max, flags `ccUsaBalanza`, `ccEsUnitario`, `ccCobertura` (UDFs) |
| `ma_impuestos` | OSTC | `imp_code, imp_rate` |
| `ma_grupos`, `ma_proveedor`, `ma_sucursales` | OITB, OCRD, OWHS | |

Read APIs over it (`services-api-maestra`, basePath `maestra`): `getProductosAll`, `productos?codigoBarra=`, `productos/{sucuId}`, `get-productos-by-sucursal-categoria/`, `getCodigoBarra/{codigo}`, `productos/codigosbarra/...`, `sap/um`, `sap/umg`, `getStockProduct`. Model: `layers/database/.../models/produtos.model.ts` (`Productos`).
Correctness note: `Productos.list()` joins `ma_lista_precios` **without filtering `lip_numero_lista`** and `GROUP BY codigoBarra`, so the returned `precio` is whichever list row MySQL picks (non-deterministic). `getProductosBySucursal` hard-codes list `1`. Both are unsuitable as a POS price source as they stand.

**Layer C — Full SAP item mirror for the POS feed ("cc_pos"), written by `integracion-api-pos` (ex `cc-pos-sync`):** `Database/script.sql` of `12-CC-POS-SYNC` (merged into `16-CC_SUITE_SERVICES/Database` — *verify*):

| Table | SAP origin | Notable columns |
|---|---|---|
| `ma_product` | full OITM | ~250 columns incl. `SalesUnit, SalesItemsPerUnit, SalesQtyPerPackUnit, SalesPackagingUnit, ValidFrom/To, Frozen, U_POS_CodBalanzaMin/May, U_POS_CodGenSAP ("codmultiprecio"), U_CC_Categoria1..6, U_CC_Margen, U_CC_UnidMed, U_CC_TipEnv, U_CC_Contenido` |
| `ma_item_prices` | ITM1 | `PriceList, Price DECIMAL(65,3), Currency, BasePriceList, Factor, U_Capacidad, U_CapacidadMax` |
| `ma_price_list` | OPLN | `PriceListNo, PriceListName, IsGrossPrice, Active, ValidFrom, ValidTo, BasePriceList, Factor, **U_Cantidad, U_CantidadMax, U_Bodega, U_Tipo**` |
| `ma_item_bar_code_collection` | OBCD | `Barcode, UoMEntry, AbsEntry` |
| `ma_item_unit_of_measurement_collection` | ITM9 | per item UoM type, `UoMEntry`, default barcode, dimensions |
| `ma_unit_of_measurements`, `ma_unit_of_measurement_groups`, `ma_uom_group_definition_collection` | OUOM, OUGP, UGP1 | `AlternateQuantity, BaseQuantity` |
| `ma_item_warehouse_info_collection` | OITW | per warehouse stock, UDFs |
| `ma_tax_codes`, `ma_tax_codes_lines` | OSTC/STC1 | `EffectiveRate` |
| `ma_envio_artisap` | (control) | push queue to Advicom, state/ msg |
| `ma_categoria/sub_categoria/segmento` | UDT/UDF | |

### 2.2 SAP B1 mirror — what is mirrored vs not

Mechanism: SAP **Service Layer** REST (`layers/utils/.../lib/sapUtils.ts`, `/b1s/v1/...`) → JSON to S3 → SNS/SQS → Lambda upsert (`guardarOActualizar`). **No direct SQL on the SAP HANA/SQL Server DB.** Handler envs `SAP_URL/SAP_USER/SAP_PASS/SAP_COMPANYDB` (values not recorded here). The tenant SaaS path (`config/sap`, KMS-encrypted per tenant) is separate and used only by Layer A's push-to-SAP.

| SAP B1 concept | Table (SQL name) | Service Layer entity | Mirrored? |
|---|---|---|---|
| Item master | OITM | `Items` | Yes (B subset, C full) |
| Price lists per item | ITM1 | `Items.ItemPrices` | **Yes** (B: all lists; C: all lists) |
| Price list header | OPLN | `PriceLists` | **Yes**, incl. UDFs `U_Cantidad/U_CantidadMax/U_Bodega/U_Tipo` (B only `u_cantidad*`; C all) |
| Barcodes | OBCD | `BarCodes`, `Items.ItemBarCodeCollection` | Yes |
| UoM / groups | OUOM, OUGP, UGP1 | `UnitOfMeasurements`, `UnitOfMeasurementGroups` | Yes |
| Item UoM data | ITM9 | `Items.ItemUnitOfMeasurementCollection` | Yes (C) |
| Item groups | OITB | `ItemGroups` | Yes |
| Stock per warehouse | OITW | `Items.ItemWarehouseInfoCollection` | Yes |
| Tax codes | OSTC/STC1 | `SalesTaxCodes` | Yes |
| **Special prices per BP/item (OSPP, SPP1, SPP2)** | OSPP/SPP1/SPP2 | `SpecialPrices` (+ `SpecialPricesDataAreas`, `SpecialPricesQuantityAreas`) | **No** (grep for `SpecialPrices|DiscountGroups|PeriodAndVolume|OSPP|SPP1` finds nothing in 16, 12, 05, 04, 03-frontEnd; only unrelated `DiscountPercent` in WMS openapi) |
| **Discount groups** | ODSC/OEDG | `DiscountGroups` | **No** |
| **Period & volume discounts** | SPP1/SPP2 | inside `SpecialPrices` | **No** |
| Sales price validity per list | OPLN.ValidFrom/To | `PriceLists.ValidFrom/ValidTo` | Only in C (`ma_price_list`), not used by any consumer |

*Unverified:* exact Service Layer entity/field names for special prices and discount groups depend on the SAP B1 version/patch installed; confirm with a `GET /b1s/v1/$metadata` before any build job.

### 2.3 How the current SAP-fed retail/wholesale logic actually works (important finding)

In `procesarEnvioADCMProductos.ts` (and `layers/utils/.../calculoFinanciero.ts: calcularCantidad`), the company already encodes **tiered pricing as separate SAP price lists**: each price list has `U_Tipo` (1 or 11 = retail "minorista", anything else = wholesale "mayorista") and `U_Bodega` (warehouse it applies to). For each (item, list) the sync writes to Advicom `listasprecios_sap{LPLISTA, LPCODIGO, LPPRECIO, LPCANTIDAD, LPTIPO}` where:

| Item kind (from OITW UDFs) | retail list → `LPCANTIDAD` | wholesale list → `LPCANTIDAD` |
|---|---|---|
| Unit item | 1 | **3** (hard-coded) |
| Weighed item (`U_CC_UsaBalanza=Y`, not unitary) | 1 | **1000** (g, hard-coded) |
| Scale-labelled unit (`UsaBalanza=Y` and `EsUnitario=Y`) | 1 | 3 |

`LPTIPO = (LPCANTIDAD==1 ? 1 : 2)`. `U_Cantidad/U_CantidadMax` on the price list are mirrored but **not used** by `calcularCantidad`. Conclusion: the business already thinks in "one price list = one quantity tier per warehouse", but the threshold is a constant in code, only one wholesale tier exists, and there is no bundle/pack discount.

## 3. Gap analysis vs the POS requirements

Legend: ✔ available · ◐ partially (data exists, no consumer / defects) · ✘ missing.

| Requirement | Data in system | In CC Suite master API | In POS cache / cart | Gap and verdict |
|---|---|---|---|---|
| **Unit / retail price** | ✔ ITM1 in B and C (`ma_lista_precios`, `ma_item_prices`) | ✘ tenant CRUD drops `price` (D1); legacy `list()` price non-deterministic; `productos/{sucuId}` list 1 only | ◐ `precioUnitario` single number, all 0 today | **Reuse mirror, fix API.** New endpoint returning price per (product, list, sucursal) |
| **Price per branch / list** | ◐ list→warehouse mapping lives in `ma_price_list.U_Bodega` (C) and in env vars `LISTA_PRECIOS`,`LISTA_SUCURSALES`; `ma_sucursales.sucu_code` = SAP warehouse | ✘ | ✘ | **Extend.** Need an explicit `branch ↔ price list` mapping table (tenant-scoped) instead of env vars/UDF |
| **Wholesale by quantity (tiers)** | ◐ one list per tier (`U_Tipo`, `U_Cantidad`, `U_CantidadMax`); real tier thresholds not read (hard-coded 3/1000) | ✘ | ✘ | **Extend.** Model tiers explicitly (`min_qty`, `max_qty`, price or % off); seed from SAP lists. *Unverified:* which `U_Cantidad` values are really filled in production |
| **Pack / UoM pack price** | ✔ barcode per UoM (`co_unidad_medida_sap_id`), group `BaseQuantity`; pack barcodes often marked `-CF` (excluded by queries) | ◐ `getCodigoBarra`, `codigosbarra` return `cantidadBase` | ✘ barcode=code, UoM fixed `UN` | **Reuse mirror**: scanning a pack barcode → qty = `BaseQuantity` units, price = unit price × qty or its own price |
| **Pack / bundle *discounts* (promotion: "3 for X", combos)** | ✘ not in SAP mirror, not in CC Suite | ✘ | ✘ (`applyDiscount` unused) | **New tables** (promotion header + rule + validity) or mirror SAP special prices / period-volume discounts if that is where Finance keeps them |
| **Validity dates** | ◐ `PriceLists.ValidFrom/To` (C only), `ma_product.ValidFrom/To`, `Frozen` | ✘ | ✘ | **New columns** in the new price/promo tables; evaluate with sale date, including offline (cache must carry windows) |
| **SAP special prices / discount groups (customer-specific)** | ✘ not mirrored | ✘ | ✘ | Only if business needs customer-specific pricing at POS. **Open question Q4** |
| **Discount persisted on sale line** | ✔ column `sale_detalle.deta_descuento`, `valor` | ✔ model | ✘ POS does not send; D2 | **Fix payload + add `price_source`/applied rule for audit** |
| **Offline** | n/a | n/a | ◐ one price per product in IndexedDB | Cache must hold tiers/packs/windows; pricing engine must run offline (pure function) |
| **Non-SAP tenants** | n/a | ◐ CRUD exists but drops price | ✘ | Price tables must be CC Suite-owned and editable; SAP is one optional source (spec `sap-b1-optional-connector`) |

### 3.1 Options

| Option | What | Pros | Cons | Verdict |
|---|---|---|---|---|
| A. Reuse as-is | Persist `price` in `ma_productos`/new column, POS uses it | smallest | Cannot express tiers, packs, windows, branches; still flat price | Rejected: fails 4 of 5 requirements |
| B. Read-only façade over the SAP mirror | New `pos catalog` endpoint joining B/C (`ma_lista_precios`, `ma_codigos_barra`, `ma_grupos_medida`, `ma_price_list`, `ma_productos_stock_locales`) | No new sync, reuses data already refreshed hourly/daily, matches how Advicom works today | Only works for SAP tenants; thresholds still implicit; no promotions; two mirror DBs with different columns (B lacks `U_Bodega/U_Tipo`) | Good for phase 1, not sufficient alone |
| **C. CC Suite price model (recommended)** | New tenant-scoped tables: price list, product price (list/uom/validity), quantity tier, pack, promotion; SAP adapter **fills** them for SAP tenants (from B/C), maintainers fill them for others; POS reads one denormalised catalog | Single contract for POS; supports offline snapshot, validity, audit; works with and without SAP; promotions can be added later without touching SAP | New tables, migration, sync mapping, maintainer UI | **Recommended** |
| D. Mirror SAP special prices/discount groups too | New Service Layer pulls (`SpecialPrices`, `DiscountGroups`) into C tables | Faithful to SAP if discounts live there | Needs SAP metadata check, BP-level pricing needs customer identification at POS | Optional phase, gated by Q4 |

### 3.2 Proposed logical model (illustrative, to be refined by the spec writer; names in English per project rules)

```
price_list(id, tenant_id, code, name, currency, is_gross, valid_from, valid_to, sap_price_list_no NULL, kind[retail|wholesale])
branch_price_list(tenant_id, sucursal_id, price_list_id, priority)             -- replaces env LISTA_PRECIOS/LISTA_SUCURSALES and U_Bodega
product_price(id, tenant_id, product_code, price_list_id, uom_code, price DECIMAL(18,4), valid_from, valid_to)
price_tier(id, product_price_id, min_qty DECIMAL(18,3), max_qty NULL, unit_price OR discount_pct)   -- seeded from SAP U_Cantidad/U_CantidadMax or the 3/1000 constants
product_pack(id, tenant_id, product_code, barcode, uom_code, units_per_pack, pack_price NULL)       -- from OBCD+UGP1
promotion(id, tenant_id, name, type[bundle|x_for_y|pct], valid_from, valid_to, branch_scope) + promotion_item(...)  -- CC Suite owned, phase 3
sale_detalle: add applied_rule VARCHAR, list_price DECIMAL (audit); keep deta_descuento
```
All money as DECIMAL (the mirror uses FLOAT in `ma_lista_precios`; do not copy that).

### 3.3 Pricing engine placement
One pure function `priceCart(lines, catalogSnapshot, saleDate)` shared by the POS front (offline) and re-evaluated server-side in `saveVenta` (reject or flag if totals differ). Placement in front: `core/services/pos-pricing.service.ts` consumed by `PosCartService`; placement in back: new helper in `services-api-ventas/src/lib` first; promote to the `utils` layer only if a second service needs it (per `16-CC_SUITE_SERVICES/CLAUDE.md`). Prefer shared logic in the layer only after the front/back implementations are proven identical by a shared fixture of test vectors.

### 3.4 Phase 0 prerequisites (must precede any pricing feature)
D1 persist price (or replace by the model above), D2 map `codPro`/`valor`/`descuento` in `saveVenta` contract and POS payload, D3 backfill/derive `tenant_id`, D4 paginate catalog, D5 tax rate and gross/net per price list, D6 real barcodes.

## 4. Required changes by repo

### cc-suite-services (`16-CC_SUITE_SERVICES`)
- `Database/` — new Liquibase changesets for the model in §3.2 (in the schema chosen by Q6) and `sale_detalle` audit columns. One changeset per table, no edits to existing changesets.
- `layers/database/.../models/` — new models; fix `Productos.list()` (filter list) or stop using it for POS; **layer change = redeploy of every service** (contract, see §5).
- `services-api-maestra` — new `pos-catalog` read endpoint (per sucursal, paginated or full snapshot with ETag/updatedSince), maintainers for price list / tier / pack (phase 3); fix `price` persistence (D1); re-enable/verify authorizer on `products/*` (separate decision).
- `integracion-api-maestra` and/or `integracion-api-pos` — adapter that maps SAP lists (`ma_lista_precios`, `ma_price_list`, `ma_codigos_barra`, UoM groups) into the new tables when `tenant_config.sap_enabled`; decide which of the two integrations owns it (they are two copies of the same sync domain). Remove credential `console.log` while touching them.
- `services-api-ventas` — extend `saveVenta` payload (`codPro`, `valor`, `descuento`, `uom`, `appliedRule`) and optional server-side re-pricing; keep `checkExiste()` folio behaviour (regression guard already exists).
- `docs` (this repo, `CC_SUIT_SPECS`): `data-model.md` §11, `api-spec.yml`.

### cc-frontend (`03-frontEnd`)
- `core/models/pos.model.ts`: `PosProduct` becomes catalog entry with `prices[]`, `tiers[]`, `packs[]`, `validFrom/To`; `PosCartLine` carries `appliedRule`, `listPrice`, `lineDiscount`.
- `core/services/pos-catalog-cache.service.ts`: bump `DB_VERSION`, new stores/indexes (barcode→pack), keep bulk replace; `pos-shift.service.ts`: use new endpoint, remove 1000 cap.
- `core/services/pos-cart.service.ts` + new `pos-pricing.service.ts`: tiers, pack, validity; tax from config not constant (D5).
- `pos-sale.service.ts`: payload fix (D2), UoM from line.
- POS pages (`pos-supermercado.page.*`, `pos-moderna.page.*`): show tier/pack hint and discount per line; handle pack barcode scan.
- `private/configuracion/products/*`: price columns/maintainers (phase 3). Update specs/tests (Vitest) accordingly.
- `pos-print-agent`: ticket lines should print list price, discount, rule (only if business wants it).

## 5. Shared contracts impacted

`factory/config.yaml` `sharedContracts` lists only DTE contracts. This job reveals contracts that should be added so future jobs get propagation checks (recommendation, not applied):

| Contract | Owner in scope | Consumer | Verdict | Reason |
|---|---|---|---|---|
| `database` Lambda layer (models) | cc-suite-services | all 17 services | **verify** | Adding models is additive; changing `Productos.list()` shape or `ItemPrices`/`PriceList` models affects `integracion-api-pos`, `integracion-api-maestra`, `services-api-maestra`, `inventario-api`, `services-api-oc/tm`. Check `rg "Productos\b|ListaPrecio|PriceList"` per service before change |
| `maestra/products` response `{items,total,page,pageSize}` | cc-suite-services | cc-frontend (`ProductService`, products list), legacy `03-microFront/cc-config-front` | **compatible** if new fields are additive | Existing consumers read `code,name,unit,category,price,active` only |
| `maestra/productos`, `getProductosAll`, `getCodigoBarra` (legacy shapes: `precio`, `cantidadBase`, `unidadMedida`) | cc-suite-services | cc-frontend Mermas/OC/Inventario screens, mobile `02-CC_Inventario/cc-inventario-mobile` | **verify** | Do not change their shapes; add new endpoint instead |
| `ventas/saveVenta` request | cc-suite-services | cc-frontend POS; legacy sales import (`04-CC_Ventas`) | **compatible** if new detail fields are optional | `bulkCreate` ignores unknown keys; adding `codPro/valor/descuento` makes them persist. Check `listarVenta/obtenerVenta` consumers and SAP batch pipeline (`esenvsapId`) read `deta_precio/valor` — **verify** the batch invoice builder tolerates non-zero `deta_descuento` |
| `cc_pos` mirror tables and Advicom push (`listasprecios_sap`) | cc-suite-services | external Advicom DB `centralcastro` | **verify** (high) | Do not alter `calcularCantidad` semantics or `LISTA_PRECIOS` env without business sign-off: it changes live in-store prices |
| IndexedDB `pos-catalog` schema | cc-frontend | terminals with existing caches | **propagate** | Version bump and migration; first online shift reopens catalog |
| `pos-print-agent` ticket payload | cc-frontend | local agent per till | **compatible** if lines gain optional fields | Agent is deployed manually per till |

## 6. Phased plan (recommended)

| Phase | Content | Repos | Exit criteria |
|---|---|---|---|
| **0 Fix & verify** | D1–D6; run the blocked curl/E2E steps of `pos-punto-de-venta` against QA; confirm real data in QA/prod (Q1–Q3) | both | A POS sale of 1 product persists product ref, price, tax correctly |
| **1 Read model (SAP tenants)** | Price/branch/tier/pack tables, SAP adapter from existing mirror, `pos-catalog` endpoint, POS cache + pricing engine for retail vs wholesale (thresholds from `U_Cantidad`) and UoM packs | both | Same item shows retail price at qty<N and wholesale at ≥N; pack barcode scans as N units; works offline |
| **2 Server validation & audit** | `saveVenta` re-prices, stores applied rule/list price/discount; reports | backend, front | Mismatch rejected or flagged |
| **3 CC-managed pricing** | Maintainers for lists/tiers/packs/promotions with validity; non-SAP tenants | both | Tenant without SAP can configure all of the above |
| **4 (optional) SAP special prices & discount groups** | Mirror `SpecialPrices`/`DiscountGroups`, customer-aware pricing | backend (+front customer lookup) | Only if Q4 = yes |

Each phase is a separate factory job; phase 0 is a bug-fix job and should come first.

## 7. Open questions for the user

1. **Where do wholesale and pack rules live today in SAP?** Separate price lists per tier (`U_Tipo`, `U_Cantidad`), SAP period/volume discounts (SPP1/SPP2), discount groups, or only in Advicom? Please export: `PriceLists` with `U_*` values and 10 sample items with their `ItemPrices`.
2. Is the 3 (units) / 1000 (grams) wholesale threshold a business rule or a placeholder? Should it become `U_Cantidad` per list?
3. Which tenants use the POS: Comercial Castro with SAP only, or also non-SAP tenants? (decides CC-managed pricing urgency)
4. Customer-specific prices/discount groups needed at the till (identify customer on the sale)?
5. "Pack" means (a) a unit of measure/barcode (box of 6) priced per pack, (b) "buy N, pay less" promotion, or (c) combo of different products?
6. Prices gross or net? Which IVA rate/exempt rules (`ma_impuestos`, `ArTaxCode`)? Must the POS honour `IsGrossPrice` per list?
7. Price changes mid-shift while offline: accept the existing limitation (design.md, catalog refreshed at shift open) or add a push/refresh?
8. Is `12-CC-POS-SYNC/cc-pos-sync` still deployed alongside `16-.../integracion-api-pos`? Which one owns the live `cron` jobs and the `centralcastro` push? (double deploy risk)
9. Which schema should hold the new tables (`ccsuite_maestra` vs `cc_pos` vs `ccsuite_ventas`) and are `ccsuite_maestra`/`cc_maestra`/`ccsuit_maestra` the same physical database?
10. Integration branch for `03-frontEnd`: manifest says `master` but `tasks.md` 0.2 says `master` is a stub and real work lives on feature branches. Merge `feature/pos-punto-de-venta` first or branch from it?

## 8. Risks (ordered by severity)

1. **Live in-store prices.** Changing `calcularCantidad`, `LISTA_PRECIOS`, or the `ItemPrices`/`PriceList` models in the shared layer changes what Advicom receives. Detect: diff of `listasprecios_sap` before/after in QA; keep new logic additive.
2. **Wrong totals at the till** (D5 tax 16%, gross/net, FLOAT prices, price 0 from D1). Detect: golden test vectors per tax/gross combination before shipping tiers.
3. **Lost product reference in sales** (D2) — already possible on any POS sale made from the branch; check for existing rows with empty `deta_codPro` in QA.
4. **Tenant isolation**: legacy mirror tables have no `tenant_id`; unauthenticated tenant override (`?tenant=`) on products endpoints. Detect: call `GET maestra/products?tenant=X` without token on QA.
5. **Offline staleness**: price windows and tiers in IndexedDB can be outdated; offline sale may use an expired promotion. Detect: store `catalogVersion`/`generatedAt` in each sale; server flags older-than-N-hours.
6. **Two SAP sync copies** (`integracion-api-maestra` vs `integracion-api-pos`, plus legacy repos `05-CC_Maestra`, `12-CC-POS-SYNC`) can diverge; and two mirror schemas with different columns (B lacks `U_Bodega/U_Tipo`).
7. **SAP Service Layer load**: price/discount mirrors can be large (items × lists); existing flow already uses `odata.nextLink` paging and hourly incremental by `UpdateDate`; special prices have no `UpdateDate` filter assumption — *unverified*.
8. **Unverified data assumptions** (Q1, Q2): nothing was queried live.

## 9. Out of scope (considered, not needing changes)

| Repo | Reason |
|---|---|
| `04-CC_Ventas/repos/cc-service-import-sales` | Pre-consolidation source of `services-api-ventas`; consolidated copy in `16-` is the live code (per `MIGRATION_NAMING.md`). Check only if still deployed (Q8) |
| `05-CC_Maestra/repos/cc_maestra` | Pre-consolidation source of `services-api-maestra`/`integracion-api-maestra` (branch `feature/saas-platform-foundation`). Same note |
| `12-CC-POS-SYNC/repos/cc-pos-sync` | Pre-consolidation source of `integracion-api-pos`; README documents the Advicom env knobs (`listaPreciosFilter`, `listadoSucursales`). Read-only reference |
| `03-microFront/repos/*` (`cc-config-front`, etc.) | Legacy single-spa micro-frontends (Angular 16/17); products maintainer duplicated there, superseded by `03-frontEnd` |
| `14-CC-INTEGRACIONES` | BCI, WMS, datamart; only `DiscountPercent` in SAP document APIs, unrelated to item master |
| `02-CC_Inventario`, `11-Datamart`, `13-...` | Consume product data read-only; no pricing ownership. Datamart sales schema should be checked in phase 2 if `deta_descuento` starts being populated (**verify**) |
| `DTE-FTN-SII`, `DTE-SII-BRIDGE` | Tax documents; affected only if boleta lines must show discounts (check with job 001 owners) |

## 10. Notes for the spec writer
- English identifiers; Spanish only in UI copy (repo rules).
- Follow OpenSpec rules: any post-apply change goes into the change artifacts first; `pos-punto-de-venta` is not archived, so Phase 0 fixes belong in that change's specs/tasks, phase 1+ in a new change (e.g. `pos-pricing-model`).
- Use TDD, parameterized queries, DECIMAL money, no secrets in logs (`securityRules` in manifest).
- Keep `saveVenta` folio uniqueness check (`checkExiste`) and the SAP batch invoicing pipeline untouched.
- Any new endpoint under `maestra` must enforce authorizer + verified tenant (do not copy the commented-authorizer pattern).

## 11. targetRepos for the future build job(s)

```yaml
targetRepos: [cc-suite-services, cc-frontend]
```
- `cc-suite-services` — files that must change: `Database/maestra.script.sql` (new changesets), `layers/database/nodejs/node_modules/database/src/model/models/produtos.model.ts` (D1, list filter), `services-api-ventas/src/api/ventas/saveVenta.ts`, new `services-api-maestra/src/api/pos-catalog/*`.
- `cc-frontend` — `src/app/core/services/pos-shift.service.ts`, `pos-cart.service.ts`, `pos-sale.service.ts`, `pos-catalog-cache.service.ts`, `src/app/core/models/pos.model.ts`.
- No other sibling repo is added (see §9). `dte-*` repos not in scope.

## 12. Memory refresh (to save per repo; memory files were NOT edited)

None of the repos currently has `.claude/memory/MEMORY.md` (checked `16-CC_SUITE_SERVICES`, `03-frontEnd`, `12-CC-POS-SYNC`, `05-CC_Maestra`, `04-CC_Ventas`, `14-CC-INTEGRACIONES`, `03-microFront`). `graphify-out` exists in `16-` and `03-frontEnd` (graph.json built 2026-11-20); not queried because the `graphify` CLI was not used here — all findings come from direct file reads.

### cc-suite-services
- Product data lives in three layers: tenant CRUD on `ma_productos` (`services-api-maestra/src/api/products`), SAP mirror "B" (`integracion-api-maestra` → `ma_productos, ma_lista_precios, ma_lista_precio_general, ma_codigos_barra, ma_grupos_medida, ma_productos_stock_locales`), full SAP item mirror "C" (`integracion-api-pos` → `ma_product, ma_item_prices, ma_price_list, ma_item_bar_code_collection, ma_item_unit_of_measurement_collection, uom group tables`).
- SAP is read through Service Layer (`layers/utils/.../sapUtils.ts`), never SQL. Not mirrored: SpecialPrices, DiscountGroups, period/volume discounts.
- SAP price lists encode tiers: `U_Tipo` (1/11 retail), `U_Bodega`, `U_Cantidad`, `U_CantidadMax`; `calcularCantidad` hard-codes wholesale threshold 3 units / 1000 g and pushes to Advicom `listasprecios_sap`.
- `Productos.list()` joins price lists unfiltered (non-deterministic price); `price` is not persisted by the tenant CRUD; `ma_productos.tenant_id` is nullable and unfilled for SAP rows.
- `saveVenta`: detail model attr is `codPro`; POS sends `productoId` (dropped); `valor`/`descuento` never sent.
- `integracion-api-pos` is a copy of legacy `cc-pos-sync`; `products/*` endpoints have the authorizer commented out and tenant fallback via `?tenant=`.
- Several integration handlers log the SAP login object: remove when touched.

### cc-frontend
- POS code: `private/pos/*`, `core/services/pos-*.ts`, `core/models/pos.model.ts`, config screen `private/configuracion/pos-config`, agent `pos-print-agent/`.
- Catalog cache = IndexedDB `pos-catalog` (one price per product), filled from `ProductService.list(pageSize 1000)` at shift open; barcode = product code; cart tax constant 16% (should be 19% / per-list gross-net); `applyDiscount` exists but is unused; UoM fixed `UN`.
- Branch `feature/pos-punto-de-venta` carries the real work; `master` is a stub (manifest says master).
- `pos-punto-de-venta` steps 5 (curl) and 17 (E2E) are unchecked/blocked; not archived.
- Product maintainer: `private/configuracion/products/*` (roles admin, product_manager), `price` field exists in form but is not stored by backend.

### Sibling repos (informational, not targets)
- `12-CC-POS-SYNC/cc-pos-sync`, `05-CC_Maestra/cc_maestra`, `04-CC_Ventas/cc-service-import-sales`: pre-consolidation sources, now copied into `16-CC_SUITE_SERVICES` (see `MIGRATION_NAMING.md`). Their `CLAUDE.md` files are generic stubs; cc-pos-sync README documents the Advicom env knobs.
- `03-microFront/repos/cc-config-front` (Angular 17, single-spa) has a legacy products maintainer.
