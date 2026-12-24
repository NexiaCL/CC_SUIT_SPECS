## Why

Tenants currently have no point-of-sale capability in CC Suite — sales at physical cash registers must be recorded through some external system, disconnected from the same inventory, product catalog, and tenant configuration the rest of the back-office already manages. `services-api-ventas` already has the domain groundwork for this (`saveVenta`/`listarVenta`/`obtenerVenta`, plus `caja`/`cliente`/`vendedor`/`tipoPago`/`tipoVenta` mantenedores), but there is no frontend and no way for a cashier to actually use it. Retail and supermarket-style tenants need two different cashier experiences (a high-speed scan-and-total flow for supermarket checkout, and a search-driven flow for a mouse/keyboard till), a way to configure real-time electronic-receipt ("boleta") issuance and thermal-ticket printing per tenant, and — critically — the ability to keep selling when the internet connection drops, since a till going dark on a lost connection is not acceptable for a checkout line.

## What Changes

- **New POS frontend module** (`03-frontEnd`, lazy route `/private/pos`) implementing two UI modes generated in Stitch — "POS - Vista Supermercado (Alta Velocidad)" (barcode-scan-first, large touch targets) and "POS - Vista Moderna (Gestión Visual)" (product search, richer product cards) — both driving the same underlying cart/sale engine and both calling the existing `saveVenta` endpoint.
- **New "Configuración POS e Integración de Boletas" screen** under Configuración (per the matching Stitch screen): per-tenant settings for (a) the real-time electronic-receipt WebSocket provider (server URL + auth token, connection test) and (b) thermal printer/ticket formatting (printer model, connection interface, QR/logo/auto-cut/admin-duplicate toggles), with a live ticket preview.
- **New real-time boleta-electrónica WebSocket client**, run from the POS frontend (not the backend — API Gateway Lambdas can't hold a persistent outbound WebSocket connection to a third-party provider). This is a **new, separate flow** from `services-api-ventas`'s existing SAP invoicing (`esenvsapId`, batch/async `getAllNoProcesadasBoletas`) — that flow stays untouched; the POS ticket's electronic receipt is obtained synchronously, in real time, at time of sale.
- **New local print-agent contract** (and a minimal reference implementation) for thermal ticket printing: the POS frontend can't reliably drive USB/Ethernet/Bluetooth thermal printers from a browser, so a small local process on the till runs an HTTP listener on `localhost` that receives the ticket payload and drives the printer via ESC/POS.
- **Offline-first POS operation**: at shift start (while online), the terminal caches the active sucursal's product catalog and prices into IndexedDB. Sales are always written locally first, then queued for sync; a sync service drains the queue against the existing `saveVenta` endpoint when connectivity returns, relying on `saveVenta`'s existing folio-uniqueness rejection (`getAllFoliosByTipo`) as the retry-safety mechanism. A cashier can complete an entire shift — scan, total, tender, print — with zero connectivity.
- **Backend additions to `services-api-ventas`**: none required for the core sale-recording path (`saveVenta`/`caja`/`cliente`/`vendedor` already cover it). New capability needed only for **folio range reservation** (a terminal must reserve an exclusive block of folios per document type while online, to consume safely offline without colliding with another terminal — see design.md's collision-risk discussion) and for the tenant-level **POS/boleta-provider configuration** (added to `services-api-maestra`'s existing `config` API, alongside `config/sap`/`config/theming`/`config/auth`, not to `services-api-ventas`).

## Capabilities

### New Capabilities
- `pos-checkout`: the two POS UI modes, cart/line-item management, tendering, and calling `saveVenta` to record a sale.
- `pos-offline-sync`: local catalog caching, local-first sale writes, the sync queue, and folio-range reservation to make offline collision-safe.
- `pos-boleta-websocket`: per-tenant WebSocket client configuration and runtime connection to an external electronic-receipt provider, invoked synchronously during checkout to obtain the authorized boleta before printing.
- `pos-thermal-printing`: the local print-agent contract, ticket formatting options, and the Configuración POS screen that manages printer settings and previews the ticket.

### Modified Capabilities
(none — no existing spec capabilities exist yet in this repo to modify; `services-api-ventas`'s existing SAP invoicing behavior is explicitly left unmodified, not extended)

## Impact

- **Backend repo** (`16-CC_SUITE_SERVICES`):
  - `services-api-ventas`: new folio-range reservation endpoint(s); existing `saveVenta`, `listarVenta`, `obtenerVenta`, and all `mantenedores/*` (caja, cliente, vendedor, tipoPago, tipoVenta, unidadMedida) are reused as-is.
  - `services-api-maestra`: new `config/pos` (WebSocket provider settings) and `config/printer` (or a combined `config/pos` payload) endpoints, mirroring the existing `config/sap`/`config/theming`/`config/auth` pattern.
- **Frontend repo** (`03-frontEnd`):
  - New `src/app/private/pos/` module: mode-selection, Vista Supermercado, Vista Moderna, shared cart/sale services, IndexedDB catalog cache + sync queue service, boleta WebSocket client service, print-agent client service.
  - New `src/app/private/configuracion/pos-config/` screen (WebSocket + printer settings, ticket preview), new `configuracion.routes.ts` entry, new sidebar link.
  - New `environment.APIS` entries as needed for the new endpoints (following this session's already-established per-microservice basePath convention).
- **New standalone deliverable**: a minimal local print-agent (Node.js process) — not part of the Angular app, run separately on each till machine. Scoped as a small reference implementation, not a full commercial print-driver product.
- No impact to existing Operaciones/Órdenes de Compra/Inventario/Mermas/Configuración screens or to `services-api-ventas`'s existing SAP invoicing batch flow.
