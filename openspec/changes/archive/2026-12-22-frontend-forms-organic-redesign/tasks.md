## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `03-frontEnd`, verify which branch holds the current, up-to-date app source (check the most recent feature branch for uncommitted work first, per the precedent from the last 4 changes); create feature branch `feature/frontend-forms-organic-redesign` from there — `feature/frontend-tenant-theming-refresh`'s work was already committed/pushed; branched from there
- [x] 0.2 Verify branch creation and current branch status (`git status`, `git branch --show-current`) — clean, on `feature/frontend-forms-organic-redesign`

## 1. Public auth screens: apply the refined input/label/button recipe (fields only — containers already gridded/glass from frontend-tenant-theming-refresh)

- [x] 1.1 Update `login.page.html`, `forgot-password.page.html`, `reset-password.page.html`: replace each input/select/label with design.md D2's recipe; replace each submit/secondary button with D6's recipe — containers already have the glass treatment (D5), leave those classes as-is — also updated the two `text-brand-blue underline` links to `text-brand-primary` since these screens already use the new tokens elsewhere (heading gradient)
- [x] 1.2 Run `login.page.spec.ts`, `forgot-password.page.spec.ts`, `reset-password.page.spec.ts` and confirm all pass unmodified (class-only change) — 16/16 pass

## 2. private/operaciones: areas, solicitudes, proveedores

- [x] 2.1 `area-form-modal.html`: apply D2 (fields/labels), D5 (modal container), D6 (buttons) — no grid needed (2 fields only, per design.md Non-Goals reasoning)
- [x] 2.2 Run `area-form-modal`'s spec (check `areas-list.page.spec.ts` or a dedicated spec file for modal coverage) and confirm it passes — 7/7 pass
- [x] 2.3 `nueva-solicitud.page.html`: apply D2 to all fields; existing `grid grid-cols-2/3` columns stay as-is; apply D4's bordered sub-section to the conditional tipo-de-mantención/proveedor/fecha block; apply D5 to the page container; apply D6 to buttons
- [x] 2.4 Run `nueva-solicitud.page.spec.ts` and confirm it passes — 5/5 pass
- [x] 2.5 `nuevo-proveedor.page.html` and `editar-proveedor.page.html`: apply D2 to all fields; existing grid columns stay; apply D4's bordered sub-section to each repeatable contact row; apply D5 to the page container; apply D6 to buttons
- [x] 2.6 Run `nuevo-proveedor.page.spec.ts` and `editar-proveedor.page.spec.ts` and confirm both pass — 13/13 pass
- [x] 2.7 `editar-experto-modal.html`: apply D2, D5, D6 (grid D3 if it has 2+ short pairable fields — check field count first) — 4 pairable fields, applied D3 grid
- [x] 2.8 Run its associated spec and confirm it passes — 9/9 pass (editar-experto-modal.spec.ts + detalle-proveedor.page.spec.ts)

## 3. private/ordenes-compra: crear/editar (surface + buttons only, per Non-Goals), traslado filter, contacto-modal

- [x] 3.1 `crear-orden-compra.page.html` and `editar-orden-compra.page.html`: apply D5 (page container) and D6 (buttons) only — do NOT apply D2/D3 field-grid changes to the search/cart UI, per design.md's explicit Non-Goal (not a classic field-list form)
- [x] 3.2 Run `crear-orden-compra.page.spec.ts` and `editar-orden-compra.page.spec.ts` and confirm both pass — 22/22 pass
- [x] 3.3 `mis-solicitudes-traslado.page.html` (simple filter form): apply D2 to its Folio/Estado fields, D6 to any action button — filter bars stay `flex` (not a grid), just refresh the field styling — also refreshed D5 on its two card sections and D2 on the sucursal select, and updated `text-brand-blue` → `text-brand-primary` for consistency (already touching this file)
- [x] 3.4 Run its spec and confirm it passes — 9/9 pass
- [x] 3.5 `contacto-modal.html`: apply D2, D3 (if 2+ pairable fields), D5, D6
- [x] 3.6 Run its associated spec and confirm it passes — 3/3 pass

## 4. private/inventario

- [x] 4.1 `inventario-form-modal.html`: apply D2, D5, D6 (grid D3 if applicable) — 2 fields, no grid (matches area-form-modal's pattern)
- [x] 4.2 Run its associated spec and confirm it passes — 5/5 pass (`lista-inventario.page.spec.ts`)

## 5. private/mermas

- [x] 5.1 `nueva-merma.page.html`: apply D2 to its top-row fields (existing `grid grid-cols-2` stays); apply D5 to the page container; apply D6 to buttons
- [x] 5.2 Run `nueva-merma.page.spec.ts` and confirm it passes — 6/6 pass
- [x] 5.3 `editar-merma.page.html`: apply D5 (container) and D6 (buttons) only, per Non-Goals — it's inline table editing, not a field-list form; do not apply D2/D3 to the per-row table inputs
- [x] 5.4 Run `editar-merma.page.spec.ts` and confirm it passes — 3/3 pass

## 6. private/configuracion: usuarios, products, tenant-users, branding, sap-integration, auth-config

- [x] 6.1 `usuario-form-modal.html`: apply D2 to all 7 fields inside a D3 grid (`grid grid-cols-1 gap-4 sm:grid-cols-2`); apply D5, D6 — widened modal to `max-w-lg` to give the 2-col grid room; Sucursal spans both columns
- [x] 6.2 Run its associated spec and confirm it passes — 20/20 pass (usuario-form-modal + usuario-change-password-modal + usuarios-list specs together)
- [x] 6.3 `usuario-change-password-modal.html`: apply D2, D5, D6 (grid D3 if 2+ pairable fields) — kept password fields stacked (not gridded), matching the established convention on `reset-password.page.html` (password fields read better full-width)
- [x] 6.4 Run its associated spec and confirm it passes — included in 6.2's run
- [x] 6.5 `product-form-modal.html`: apply D2 within a D3 grid (5 fields: Código, Nombre, Unidad, Categoría, Precio); apply D5, D6 — Precio spans both columns
- [x] 6.6 Run its associated spec and confirm it passes — 27/27 pass (product + tenant-user specs together)
- [x] 6.7 `tenant-user-create-modal.html`: apply D2 (3 fields — grid D3 optional given small count, use judgment matching design.md's "don't force a grid on 2-3 fields if it doesn't read naturally" spirit); apply D5, D6 — applied D3 grid (E-mail spans both columns, Nombre/Rol paired)
- [x] 6.8 Run its associated spec and confirm it passes — included in 6.6's run
- [x] 6.9 `branding.page.html`: apply D2 to the color-picker/logo fields (currently `space-y-4` inside a 2-col outer grid — the outer grid stays, inner fields get D2 styling); apply D5 to both the outer container and the preview panel if it has its own surface; apply D6 to the save button — color/file inputs kept their native browser rendering (no border/padding recipe applies meaningfully to `type="color"`/`type="file"`), only labels/button/containers restyled
- [x] 6.10 Run `branding.page.spec.ts` and confirm it passes — 8/8 pass
- [x] 6.11 `sap-integration.page.html`: apply D2 to all 4 fields (existing `grid grid-cols-2` stays); apply D5, D6
- [x] 6.12 Run `sap-integration.page.spec.ts` and confirm it passes — 6/6 pass
- [x] 6.13 `auth-config.page.html`: apply D2 to all fields (existing `grid grid-cols-3` for keycloak variant stays); apply D5, D6
- [x] 6.14 Run `auth-config.page.spec.ts` and confirm it passes — 8/8 pass

## 7. Delete/deactivate confirm modals (surface + buttons only — no data-entry fields to grid)

- [x] 7.1 `area-delete-modal`, `usuario-delete-modal`, `product-delete-modal`, `tenant-user-deactivate-modal` (and any other confirm-only modal found during implementation): apply D5 (container) and D6 (buttons) only — these have no form fields, just confirmation text and action buttons — `area-delete-modal` and `usuario-delete-modal` also have a confirm-text input (D2 applied to those)
- [x] 7.2 Run each modal's associated spec and confirm all pass — 8/8 pass across `usuario-delete-modal.spec.ts`, `tenant-user-deactivate-modal.spec.ts`, `product-delete-modal.spec.ts` (no separate spec for `area-delete-modal` — covered by `areas-list.page.spec.ts` in section 2)

## 8. Review and Update Existing Unit Tests (MANDATORY)

- [x] 8.1 Run the full Vitest suite for `03-frontEnd` and confirm 0 new failures beyond the one pre-existing, unrelated `app.spec.ts` failure already documented in prior changes' reports — 482/483 pass
- [x] 8.2 Spot-check that no spec anywhere asserts on the literal old class strings (`border-gray-300 px-2 py-1`, `rounded bg-brand-blue px-3 py-1`, etc.) that would now fail after the redesign — grep specs for these strings before considering this step done — 0 matches

## 9. Run Unit Tests and Verify State (MANDATORY)

- [x] 9.1 Run the full Vitest suite (`npm test -- --watch=false`) and capture pass/fail counts — 482/483 pass
- [x] 9.2 Run `npm run build` (development configuration, per established precedent) and confirm it completes with no new errors — builds cleanly
- [x] 9.3 Create report `openspec/changes/frontend-forms-organic-redesign/reports/<date>-step-9-unit-test-verification.md` (no database involved — pure frontend template change, no backend touched) — see `reports/2026-07-28-step-9-unit-test-verification.md`

## 10. E2E Verification with browser automation (MANDATORY — AGENT MUST EXECUTE)

- [x] 10.1 Start the `03-frontEnd` dev server — started on port 4304
- [x] 10.2 Navigate to `/login` and confirm the refined field styling (larger padding, rounded-lg, focus ring) renders correctly — screenshot — confirmed
- [x] 10.3 Seed a token (localStorage, per established precedent) with an elevated role; navigate to and screenshot at least 4 representative touched surfaces spanning different patterns: one modal with the new 2-column grid (e.g. `usuario-form-modal` via Configuración → Mantenedor usuarios → Nuevo Usuario), one page-level form with the new sub-section grouping (`nuevo-proveedor` or `nueva-solicitud`), one page-level form that already had a grid and just got field-style refresh (`sap-integration`), and one out-of-scope surface confirming it only got surface/button styling, not a forced grid (`crear-orden-compra` or `editar-merma`) — all 4 confirmed via screenshot
- [x] 10.4 Interact with at least one gridded modal form: click into a field, confirm the focus ring renders, tab between fields, confirm the 2-column layout holds at desktop width and collapses to 1 column at a narrow viewport (resize or use a mobile viewport check) — focus ring confirmed via zoomed screenshot; grid collapse confirmed at 400×800 viewport
- [x] 10.5 Document all navigated URLs, screenshots, and outcomes in a report at `openspec/changes/frontend-forms-organic-redesign/reports/<date>-step-10-e2e-verification.md` — see `reports/2026-07-28-step-10-e2e-verification.md`

## 11. Update Technical Documentation (MANDATORY)

- [x] 11.1 No living doc currently records `03-frontEnd`'s form styling conventions (confirmed in the proposal phase) — no update needed; note this explicitly in the final report — confirmed, noted here
- [x] 11.2 Note in the final report which surfaces were deliberately excluded from the grid-layout convention (`crear-orden-compra`, `editar-orden-compra`, `editar-merma`) and why (design.md Non-Goals), so it's clear this was a scoping decision, not incomplete coverage — captured in `design.md`'s Non-Goals section and confirmed live via E2E screenshot (step 10.3)
