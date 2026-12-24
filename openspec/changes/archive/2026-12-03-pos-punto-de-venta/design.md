## Context

CC Suite's frontend (`03-frontEnd`, Angular, single-spa micro-frontend) and backend (`16-CC_SUITE_SERVICES`, ~10 independent serverless microservices on AWS Lambda behind `api-ccsuite.nexia.cl`, each with its own `serverless.yml` `customDomain.basePath`) have no point-of-sale module today. `services-api-ventas` (basePath `ventas`, service `ccsuit-ventas-serv`) already owns sale recording:

- `saveVenta.ts`: resolves/creates `tipoVenta`, `tipoPago`, `caja` (`CajaModel.getOrSave` matching `{sucuId, codigo}`), `vendedor`, `cliente` (all via `getOrSave` upsert helpers), builds per-line `unidadMedida`, calls `checkExiste()` — which rejects a duplicate `{folio, tipvId}` via `VentasModel.getAllFoliosByTipo` — then `guardarVenta()` writes `VentasModel` (table `sale_ventas`) + bulk `Detalle` rows.
- `mantenedores/{empresa,sucursal,vendedor,bodega,cliente,caja,unidadMedida,tipoPago,tipoVenta}` already provide CRUD-ish endpoints for these reference entities.
- `VentasModel` also carries a **separate, pre-existing, asynchronous SAP e-invoicing pipeline** (`esenvsapId`, `envsapexId`, `invoiceRespSap`, `paymentRespSap`, plus batch query methods like `getAllNoProcesadasBoletas`, `getAllProcesadasBoletasError`). This is explicitly out of scope and must not be touched — the new POS boleta flow is a distinct, synchronous, WebSocket-based mechanism that produces its own boleta reference to store alongside the sale, not a replacement for the SAP batch flow.

`services-api-maestra` (basePath `maestra`) already hosts tenant-level configuration under `config/*` (`config/sap`, `config/theming`, `config/auth` — confirmed by convention from earlier phases of this workstream), which is the natural home for the new POS/boleta-provider/printer configuration.

Three Stitch screens define the required UI (project `11007884137226839416`, downloaded to `CC_SUIT_SPECS/stitch/`):

- `pos-vista-supermercado.html` — high-speed scan mode: large barcode-input field, running scanned-line list (qty/unit price/line total), big totals panel, few visual product images (throughput over browsing).
- `pos-vista-moderna.html` — search/browse mode: left sidebar nav (`point_of_sale` "Operaciones", "Órdenes de Compra", "Traslado Mercancía", "Inventario", "Mermas", "Configuración", plus "Cerrar Turno" button confirming a shift/turno concept), top search bar, category-filter pills, bento product grid, right-hand cart panel with client/points, subtotal/tax/discount/total breakdown, a glassmorphism payment modal (Efectivo/Tarjeta/Transferencia tender selection, cash-received + change calculation), and a full-screen success overlay offering "Nueva Venta" / "Imprimir Ticket".
- `pos-configuracion-boletas.html` — admin config: WebSocket section (server URL e.g. `wss://api.ccsuite.billing/v1/pos-ws`, auth token, "Probar Conexión" button, connection-status pill), printer section (model/interface dropdowns, format toggles: QR, logo, auto-cut, admin duplicate), and a live thermal-ticket preview panel styled with a perforated-paper-edge CSS effect (`.thermal-paper`).

Both cashier UIs must share one cart/sale engine so behavior (totals, folio handling, boleta issuance, printing, offline queuing) is not duplicated or allowed to drift between the two visual modes.

## Goals / Non-Goals

**Goals:**
- Let a cashier complete a full sale (scan/search → cart → tender → boleta → print) from either UI mode, fully offline if needed, calling the existing `saveVenta` contract.
- Give tenant admins one screen to configure the boleta WebSocket provider and thermal ticket formatting, with a live preview and a connection test.
- Make offline operation safe against folio collisions across concurrent terminals without inventing a new sale-identity scheme that diverges from `saveVenta`'s existing `{folio, tipvId}` uniqueness check.
- Keep the existing SAP batch invoicing flow, and every other existing screen/module, completely unmodified.

**Non-Goals:**
- Replacing or reconciling with the SAP batch e-invoicing pipeline (`esenvsapId`, batch endpoints) — out of scope.
- Building a general-purpose commercial print driver — the local print-agent is a minimal reference implementation of the contract, not a polished product.
- Inventory/stock decrement logic beyond what `saveVenta`'s existing detail-writing already does — no new stock-reservation system.
- Multi-currency, split-tender-across-more-than-one-method, or loyalty/points logic beyond the display-only "Puntos acumulados" field already shown in the Stitch design.
- A native/packaged installer for the print-agent (Node.js source + run instructions is sufficient for this change).

## Decisions

### 1. One shared POS engine, two presentational shells
`src/app/private/pos/` gets a single `PosSaleFacade`/cart service (line items, qty, totals, tender, folio assignment, boleta call, print call, offline queuing) consumed by two dumb-ish presentational components: `pos-supermercado` (barcode-first) and `pos-moderna` (search/grid-first), matching the two Stitch screens. A `mode` route param or tenant/user preference picks which shell mounts; both bind to the same facade so there is exactly one place that implements totals math, folio logic, and the boleta/print/offline pipeline.
**Alternative considered**: two independent feature modules with duplicated cart logic — rejected, guaranteed drift (e.g., tax calculation) between the two modes.

### 2. Folio range reservation, scoped per `{sucuId, cajaId, tipvId}`
`saveVenta.ts`'s existing collision check is `{folio, tipvId}` only — not scoped by sucursal or caja. Two offline terminals in the same tenant naively generating their own sequential folios would collide. New backend capability on `services-api-ventas`: `POST ventas/folios/reservar` `{ sucuId, cajaId, tipvId, cantidad }` → returns `{ folioDesde, folioHasta }`, backed by a new small reservation table (or an atomic increment on a per-`{sucuId,cajaId,tipvId}` counter row) so ranges never overlap across terminals. A terminal calls this once per shift (while online, at "Abrir Turno") for a block sized to expected shift volume, and consumes folios from that block locally while offline. If a terminal exhausts its block while still offline, further sales queue locally with a placeholder folio and get assigned a real folio from a fresh reservation on reconnect, before being sent to `saveVenta`.
**Alternative considered**: client-generated UUID-style folios — rejected, `folio` must stay a human-legible sequential number for boleta/tax compliance, and changing that shape would ripple into the SAP batch flow's own folio-based dedupe.
**Alternative considered**: server-assigns-folio-only-online (no offline folios at all) — rejected, breaks the offline-sales goal entirely.

### 3. Boleta WebSocket client lives in the frontend, not a backend Lambda
API Gateway/Lambda cannot hold a long-lived outbound WebSocket connection to a third-party boleta provider. The POS frontend owns a `BoletaWebSocketService` that connects directly (browser `WebSocket`) using the tenant's configured `wss://` URL + token from `config/pos` (new `services-api-maestra` endpoint), sends the sale payload synchronously at tender time, and awaits the provider's boleta reference before printing. If offline or the provider is unreachable, the sale still completes locally (tender + print proceed with a "boleta pendiente" ticket state) and boleta issuance is retried by the same sync service that drains the offline sale queue.
**Alternative considered**: proxy the WebSocket through a backend Lambda — rejected, adds a hop with no benefit since Lambda can't hold the socket open anyway, and duplicates the SAP-flow's async-relay pattern for no reason.

### 4. Local print-agent contract: HTTP-on-localhost, not WebUSB/WebSerial or `window.print()`
A small Node.js process on the till (`pos-print-agent`, new standalone deliverable, not part of the Angular build) listens on `http://localhost:<port>` and exposes `POST /print` accepting a normalized ticket payload (header, lines, totals, tender, boleta reference/QR, footer) and drives the configured printer via ESC/POS over USB/Ethernet/Bluetooth per the interface selected in the Configuración POS screen. The Angular POS frontend calls this local endpoint after a successful (or offline-pending) sale.
**Alternative considered**: `window.print()` to a CSS-formatted receipt — rejected, does not reliably control cutting/drawer-kick/ESC-POS-specific formatting real thermal printers need, and the Stitch preview panel exists specifically to design an ESC/POS ticket layout, not a browser print stylesheet. **Alternative considered**: WebUSB/WebSerial directly from the browser — rejected, inconsistent cross-browser support (no Safari/Firefox) and doesn't cover network/Bluetooth printers, whereas a local agent handles all three interfaces uniformly.

### 5. Offline storage: IndexedDB catalog cache + outbox queue
At "Abrir Turno" (shift start, must be online), the terminal bulk-fetches the active sucursal's product catalog + prices into IndexedDB (`pos-catalog` store) and reserves a folio range (Decision 2). Every sale is written to an IndexedDB `pos-outbox` store first (status `pending`), then immediately attempted against `saveVenta`; on success it's marked `synced`, on failure (offline or error) it stays `pending`. A `PosSyncService` drains `pending` outbox entries against `saveVenta` whenever connectivity returns (via `navigator.onLine` + periodic retry), relying on `saveVenta`'s own `{folio, tipvId}` duplicate check as the idempotency backstop if a sync retry double-sends.
**Alternative considered**: a full local-first CRDT/replication engine — rejected as far beyond what a single-till offline queue needs.

### 6. New route, no changes to existing routing/guards structure
POS mounts as a new lazy route `private/pos` (both shells) and `private/configuracion/pos-config` for the admin screen, following the existing `configuracion.routes.ts` pattern and the existing `roleGuard`. No changes to `layout.ts`'s section/collapse behavior or to any other existing route.

## Risks / Trade-offs

- **[Risk]** A terminal exhausts its offline folio reservation mid-shift with no connectivity to request more → **Mitigation**: queue those sales with a locally-unique placeholder folio (clearly flagged, never sent to `saveVenta` as-is) and assign the real reserved folio only at sync time, right before the `saveVenta` call; ticket/print can still show a provisional number.
- **[Risk]** Boleta provider is unreachable at tender time but the terminal is otherwise online → **Mitigation**: sale completes and prints with a "boleta pendiente" state; `PosSyncService` retries boleta issuance independently of the `saveVenta` sync, and the printed ticket format includes a placeholder area for the boleta QR/reference that can be reprinted once obtained (per the Stitch preview's ticket layout, which already reserves that region).
- **[Risk]** IndexedDB catalog cache goes stale if prices change mid-shift while offline → **Mitigation**: cache is refreshed at every "Abrir Turno"; out of scope to push live price updates to an offline terminal mid-shift (documented as an accepted limitation, not solved by this change).
- **[Risk]** Local print-agent is a new unmanaged process per till (not centrally deployed/updated) → **Mitigation**: scoped explicitly as a minimal reference implementation (Non-Goal: no installer/updater), documented as an operational responsibility for whoever provisions the till machine.
- **[Trade-off]** Splitting cart logic into a shared facade with two shells adds one layer of indirection compared to two fully independent screens → accepted, it's the only way to guarantee totals/folio/offline behavior can't drift between the two UI modes (Decision 1).
