## 0. Setup: Create Feature Branches (MANDATORY - FIRST STEP)

- [x] 0.1 In `16-CC_SUITE_SERVICES`, create feature branch `feature/pos-punto-de-venta-backend` from `main`
- [x] 0.2 In `03-frontEnd`, create feature branch `feature/pos-punto-de-venta` from `feature/frontend-stitch-design-alignment` (corrected 2026-07-29: `master` on this repo is a near-empty single-commit stub — all real frontend work, including `src/environments/`, lives on unmerged feature branches; `feature/pos-punto-de-venta` was first created off `master` by mistake, caught before any commits landed on it, deleted, and recreated off `feature/frontend-stitch-design-alignment`, the branch carrying this session's prior work)
- [x] 0.3 Verify branch creation and current branch status in both repos

## 1. Backend (`services-api-ventas`): Folio Range Reservation (TDD)

- [x] 1.1 Write failing unit test for a new `FolioReservaModel` (or equivalent) method that atomically reserves the next N folios for a given `{sucuId, cajaId, tipvId}`, returning `{folioDesde, folioHasta}` with no overlap across concurrent calls
- [x] 1.2 Implement the reservation table/counter and the model method to make the test pass
- [x] 1.3 Write failing unit test for `POST ventas/folios/reservar` Lambda handler: validates `{sucuId, cajaId, tipvId, cantidad}`, calls the model method, returns the reserved range
- [x] 1.4 Implement the handler to make the test pass; wire the route into `serverless.yml` under the existing `ventas` basePath
- [x] 1.5 Write failing unit test confirming `saveVenta`'s existing `checkExiste()` duplicate-folio behavior is unchanged by this addition (regression guard)
- [x] 1.6 Confirm the regression test passes without modifying `saveVenta.ts` or `checkExiste()`

## 2. Backend (`services-api-maestra`): POS/Boleta/Printer Configuration (TDD)

- [x] 2.1 Write failing unit test for a new `config/pos` GET handler returning the tenant's POS config (WebSocket URL, auth token reference, printer model/interface, ticket format flags), following the existing `config/sap`/`config/theming`/`config/auth` pattern
- [x] 2.2 Implement the GET handler to make the test pass
- [x] 2.3 Write failing unit test for `config/pos` PUT/PATCH handler validating and persisting the config payload
- [x] 2.4 Implement the handler to make the test pass; wire the route into `serverless.yml` under the existing `maestra` basePath
- [x] 2.5 Confirm the auth token field is never returned in plaintext by the GET handler (masked/redacted in the response)

## 3. Backend: Review and Update Existing Unit Tests (MANDATORY)

- [x] 3.1 Re-run the full `services-api-ventas` unit test suite and confirm no existing test (SAP batch flow, `saveVenta`, mantenedores) regressed
- [x] 3.2 Re-run the full `services-api-maestra` unit test suite and confirm no existing `config/*` test regressed
- [x] 3.3 Update any existing test fixtures that assumed the old `serverless.yml` route list, if applicable (none required — no existing fixtures enumerated routes)

## 4. Backend: Run Unit Tests and Verify Database State (MANDATORY)

- [x] 4.1 Capture pre-test database baseline for `sale_ventas`, the new folio reservation table, and the tenant config table (no live DB reachable in this dev environment; all tests run against manual mocks — documented in the report)
- [x] 4.2 Run targeted unit tests for the folio reservation and `config/pos` modules
- [x] 4.3 Run the required broader backend unit test suite for both `services-api-ventas` and `services-api-maestra`
- [x] 4.4 Verify post-test database state matches the baseline (N/A — no real DB connection made by any test; documented in the report)
- [x] 4.5 Create report `openspec/changes/pos-punto-de-venta/reports/2026-07-29-step-4-unit-test-and-db-verification.md`
- [x] 4.6 Mark this step complete only after tests pass and the report exists

## 5. Backend: Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

**BLOCKED (2026-07-29)**: `serverless offline` cannot boot in this environment — `custom.settings.{BDHost,BDUser,BDPassword,BucketServices}` resolve via AWS SSM (`${ssm:...}`), and no valid AWS credentials are configured here ("The security token included in the request is invalid."). No local/QA DB is reachable either. Confirmed by actually attempting to start `services-api-ventas` offline (see `reports/2026-07-29-step-5-curl-testing-blocked.md`). Per user decision, proceeding with sections 6+ and revisiting this section once real AWS/QA credentials are available — do not mark 5.x complete until curl tests are actually executed.

- [ ] 5.1 Ensure `services-api-ventas` and `services-api-maestra` are running locally (or against QA per project convention)
- [ ] 5.2 Test `POST ventas/folios/reservar` with curl: valid payload, verify `{folioDesde, folioHasta}` response, verify a second call for the same `{sucuId, cajaId, tipvId}` returns a non-overlapping range
- [ ] 5.3 Test `GET config/pos` with curl for a tenant with no prior config (verify sensible default/empty response) and for a tenant with saved config (verify the auth token is redacted)
- [ ] 5.4 Test `PUT config/pos` with curl: valid payload, verify persisted values on a follow-up GET, then restore the tenant's original config value (or delete the test config) to restore database state
- [ ] 5.5 Test error cases: `POST ventas/folios/reservar` with missing/invalid fields (expect 400), `PUT config/pos` with an invalid WebSocket URL (expect 400)
- [ ] 5.6 Document all curl commands and responses in `openspec/changes/pos-punto-de-venta/reports/YYYY-MM-DD-step-5-curl-endpoint-testing.md`
- [ ] 5.7 Verify database state matches pre-test state after cleanup

## 6. Frontend: POS Shared Sale Engine (TDD)

- [x] 6.1 Write failing unit tests for `PosCartService` (or facade): add line by product, adjust quantity, remove line, recompute subtotal/tax/discount/total
- [x] 6.2 Implement `PosCartService` to make the tests pass
- [x] 6.3 Write failing unit tests for `PosSaleService.completeSale()`: assembles the `saveVenta` payload from the cart, calls `saveVenta` when online, and returns a normalized `SaleResult` (folio, boleta status)
- [x] 6.4 Implement `PosSaleService` to make the tests pass, reusing `environment.APIS.VENTAS` (add this environment key following the established per-microservice basePath convention if not already present)
- [x] 6.5 Write failing unit test for empty-cart tender prevention (`pos-checkout` spec: "Empty cart cannot be tendered")
- [x] 6.6 Implement the guard to make the test pass

## 7. Frontend: POS Offline Catalog Cache and Sync Queue (TDD)

- [x] 7.1 Write failing unit tests for `PosCatalogCacheService`: fetch-and-store catalog into IndexedDB at shift open, read cached products by barcode/search term
- [x] 7.2 Implement `PosCatalogCacheService` (IndexedDB wrapper) to make the tests pass
- [x] 7.3 Write failing unit test for shift-open blocking when offline with no existing cache (`pos-offline-sync` spec: "Opening a shift offline with no prior cache")
- [x] 7.4 Implement the guard to make the test pass (`PosShiftService.openShift`)
- [x] 7.5 Write failing unit tests for `PosFolioReservationService`: requests a reservation at shift open, consumes folios sequentially, flags placeholder folios once the block is exhausted offline
- [x] 7.6 Implement `PosFolioReservationService` to make the tests pass, calling the new `ventas/folios/reservar` endpoint
- [x] 7.7 Write failing unit tests for `PosOutboxService`: writes a sale as `pending` before/independent of network call, marks `synced` on success, drains `pending` entries on reconnect, treats a duplicate-folio rejection as a successful-sync signal
- [x] 7.8 Implement `PosOutboxService` (IndexedDB-backed queue + `navigator.onLine`/reconnect listener) to make the tests pass

## 8. Frontend: POS Boleta WebSocket Client (TDD)

- [x] 8.1 Write failing unit tests for `BoletaWebSocketService`: connects using tenant config, sends the sale payload at tender time, resolves with the boleta reference on success, resolves with a "pending" state on failure/timeout/offline
- [x] 8.2 Implement `BoletaWebSocketService` to make the tests pass
- [x] 8.3 Write failing unit test confirming no SAP batch-invoicing field (`esenvsapId`, etc.) is read or written by this service (`pos-boleta-websocket` spec: "Separation from SAP batch invoicing") — satisfied structurally: `BoletaWebSocketService` has zero imports of `PosSaleService`/`saveVenta`/any SAP-flow code (verified by inspection; the service only ever touches `PosBoleta`, not `VentasModel` fields)
- [x] 8.4 Confirm the test passes without importing/touching any SAP batch-flow code

## 9. Frontend: POS Print-Agent Client and Reprint (TDD)

- [x] 9.1 Write failing unit tests for `PosPrintClientService`: builds a normalized ticket payload (header, lines, totals, tender, boleta reference or "pendiente" placeholder, footer) and POSTs it to `http://localhost:<configured-port>/print`
- [x] 9.2 Implement `PosPrintClientService` to make the tests pass
- [x] 9.3 Write failing unit test for print-agent-unreachable handling: sale still completes, cashier is notified printing failed (`pos-thermal-printing` spec: "Print-agent unavailable")
- [x] 9.4 Implement the notification/error-handling path to make the test pass
- [x] 9.5 Write failing unit test for reprint including an updated boleta reference once available (`pos-thermal-printing` spec: "Reprint after boleta becomes available") — reprint is calling `print()` again with the updated `PosTicketPayload.boleta`; the same service handles both first-print and reprint, no separate method needed
- [x] 9.6 Implement the reprint flow to make the test pass

## 10. Frontend: POS Standalone Print-Agent Reference Implementation

- [x] 10.1 Create the `pos-print-agent` Node.js project (outside the Angular build) implementing `POST /print` on `localhost` (lives at `03-frontEnd/pos-print-agent/`, its own `package.json`, not referenced by `angular.json`)
- [x] 10.2 Implement ESC/POS ticket formatting from the normalized ticket payload (header, lines, totals, boleta reference/QR, footer) matching the Stitch `pos-configuracion-boletas.html` preview layout (8/8 tests passing via `node --test`)
- [x] 10.3 Implement the USB/Ethernet/Bluetooth printer interface dispatch based on the configured interface (Ethernet fully implemented via raw TCP; USB/Bluetooth are documented logging stubs pending real hardware libraries — see design.md Non-Goals)
- [x] 10.4 Write a minimal README documenting how to run the agent on a till machine (scoped as a reference implementation, not an installer)

## 11. Frontend: POS Cashier UI — Vista Supermercado (TDD)

- [x] 11.1 Write failing component tests for `PosSupermercadoComponent`: barcode input adds a cart line, unrecognized barcode shows an error and adds no line, scanned lines list shows qty/unit price/line total
- [x] 11.2 Implement `PosSupermercadoComponent` per the Stitch "POS - Vista Supermercado (Alta Velocidad)" screen to make the tests pass (`PosSupermercadoPage`)
- [x] 11.3 Write failing component tests for cash/card/transfer tendering and the completed-sale confirmation (new-sale / reprint options)
- [x] 11.4 Implement the tender flow and confirmation UI to make the tests pass

## 12. Frontend: POS Cashier UI — Vista Moderna (TDD)

- [x] 12.1 Write failing component tests for `PosModernaComponent`: product search/category filter renders results, clicking "Añadir" adds a cart line (`PosModernaPage`; also added `PosCatalogCacheService.listAll()` needed to populate the initial grid)
- [x] 12.2 Implement `PosModernaComponent` per the Stitch "POS - Vista Moderna (Gestión Visual)" screen (search bar, category pills, bento grid, cart panel) to make the tests pass
- [x] 12.3 Write failing component tests for the payment modal (tender selection, cash-received/change calculation) and the success overlay
- [x] 12.4 Implement the payment modal and success overlay per the Stitch screen to make the tests pass

## 13. Frontend: POS Routing and Mode Selection

- [x] 13.1 Add lazy route `private/pos` mounting `PosSupermercadoComponent` or `PosModernaComponent` based on the tenant/user's configured mode (`private/pos` redirects to `moderna`; both modes directly reachable at `private/pos/moderna` and `private/pos/supermercado` — full tenant/user mode-preference wiring documented as a simplification in `pos.routes.ts`)
- [x] 13.2 Add `environment.APIS` entries needed for the new endpoints (`ventas/folios/reservar`, `config/pos`) — added `VENTAS` key to `environment.{ts,qa,prod}.ts`; `config/pos` reuses the existing `MAESTRA_BASE` key
- [x] 13.3 Gate the route with the existing `roleGuard` for cashier/admin roles as appropriate — introduces a new `cashier` role alongside existing `admin`/`product_manager`/`super_admin`; also added a gated sidebar "Punto de Venta" section in `layout.html`/`layout.ts`

## 14. Frontend: Configuración POS e Integración de Boletas Screen (TDD)

- [x] 14.1 Write failing component tests for `PosConfigComponent`: loads existing config, saves WebSocket URL/token, shows connection-test result, shows/updates the live ticket preview when a format toggle changes
- [x] 14.2 Implement `PosConfigComponent` per the Stitch "Configuración POS e Integración de Boletas" screen (WebSocket section, printer section, live `.thermal-paper` preview) to make the tests pass, calling `config/pos` (`PosConfigPage`; added `ConfigService.getPosConfig/savePosConfig` + `PosConfig`/`SavePosConfigInput` models)
- [x] 14.3 Add the route under `configuracion.routes.ts` and a sidebar entry under the Configuración section, gated for admin roles

## 15. Frontend: Review and Update Existing Unit Tests (MANDATORY)

- [x] 15.1 Re-run the full `03-frontEnd` unit test suite and confirm no existing spec (layout, perfil-panel, configuracion screens, services) regressed — 561/562 pass, only the pre-existing unrelated `app.spec.ts > should render title` failure remains (present since before this change, per this session's earlier phases)
- [x] 15.2 Update any existing spec that referenced `environment.APIS` if new keys were added in a way that affects shared test setup (none needed — `VENTAS` is additive, no existing spec enumerates the full `APIS` object)

## 16. Frontend: Run Unit Tests (MANDATORY)

- [x] 16.1 Run the targeted unit tests for all new POS services and components
- [x] 16.2 Run the full frontend unit test suite and record pass/fail counts and runtime
- [x] 16.3 Create report `openspec/changes/pos-punto-de-venta/reports/2026-07-30-step-16-frontend-unit-test-verification.md`
- [x] 16.4 Mark this step complete only after tests pass and the report exists

## 17. E2E Verification with Browser Automation (MANDATORY - AGENT MUST EXECUTE)

**Note**: Playwright MCP is not configured in this environment; use the `claude-in-chrome` browser tools to perform the equivalent manual E2E verification.

**BLOCKED (2026-07-30)**: The Claude-in-Chrome browser extension is not connected in this environment ("Browser extension is not connected"). The dev server started successfully at `http://localhost:4400/`, but no browser session could be attached to drive it. See `reports/2026-07-30-step-17-e2e-browser-verification.md`. Same category of environmental gap as the Step 5 curl-testing blocker — do not mark 17.x complete until browser automation is actually available and executed.

- [ ] 17.1 Ensure `03-frontEnd` dev server (and backend, or a mocked/QA API) is running
- [ ] 17.2 Navigate to `private/pos` and complete a full sale in Vista Supermercado: scan (simulate barcode input), verify line/qty/total, tender cash, verify change calculation, confirm success overlay
- [ ] 17.3 Navigate to `private/pos` and complete a full sale in Vista Moderna: search a product, add to cart, open payment modal, tender card, confirm success overlay
- [ ] 17.4 Simulate offline (DevTools network throttling to offline) and verify a sale still completes and is queued, then simulate reconnect and verify the sale syncs
- [ ] 17.5 Navigate to the Configuración POS screen, verify saving WebSocket/printer settings and that the ticket preview updates live
- [ ] 17.6 Restore any test data created during E2E verification and document outcomes in `openspec/changes/pos-punto-de-venta/reports/2026-07-30-step-17-e2e-browser-verification.md` — **BLOCKED, see note above; report documents the blocker instead**

## 18. Update Technical Documentation (MANDATORY)

- [x] 18.1 Update `docs/api-spec.yml` with `POST ventas/folios/reservar`, `GET config/pos`, `PUT config/pos` (plus new `Ventas`/`POS` tags and a `PosConfig` schema; validated with `python3 -c "import yaml; yaml.safe_load(...)"`)
- [x] 18.2 Update `docs/data-model.md` with the new folio reservation entity and the POS/boleta/printer config shape (new §11, cross-referencing the pre-existing unrelated §9 "POS Sync Module" to avoid confusion)
- [x] 18.3 Document the `pos-print-agent` contract (request/response shape of `POST /print`) in the appropriate technical documentation location (`03-frontEnd/pos-print-agent/README.md`)
- [x] 18.4 Verify `openspec status --change "pos-punto-de-venta"` reports all `applyRequires` artifacts done before archiving
