## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `03-frontEnd`, create feature branch `feature/frontend-private-nav-menu` from the current base branch (verify which branch actually holds the app source first — `master` was found to be an empty scaffold in a prior change; branch from `feature/auth-tenant-alias-login-frontend` or its equivalent up-to-date branch instead, matching the precedent set in `auth-tenant-alias-login`'s tasks.md task 0.2) — `feature/auth-tenant-alias-login-frontend`'s changes were already committed/pushed (confirmed with user, who chose to commit them first); branched from there
- [x] 0.2 Verify branch creation and current branch status (`git status`, `git branch --show-current`) — clean, on `feature/frontend-private-nav-menu`

## 1. `LayoutComponent`: role-visibility helper (TDD)

- [x] 1.1 Update `layout.spec.ts` first: add a test "allowedFor returns true when the current role is in the allowed list" and "allowedFor returns false when there is no token / the role is not in the list", using the same `tokenWithRole(role)` helper pattern already established in `core/guards/role.guard.spec.ts` (set a real token via `authService.setTokens(...)`, no mocking needed since `AuthService` is `providedIn: 'root'`) — confirm it fails (method doesn't exist yet) — confirmed 2 compile errors before implementing
- [x] 1.2 Implement `LayoutComponent.allowedFor(roles: string[]): boolean`, injecting `AuthService` and delegating to `getCurrentRole()` (design.md D2)
- [x] 1.3 Re-run and confirm it passes — 5/5 pass (2 `NG8113` unused-import warnings for `RouterLink`/`RouterLinkActive` are expected until section 2 wires the template)

## 2. `LayoutComponent`: build the nav menu (TDD)

- [x] 2.1 Update `layout.spec.ts`: add tests asserting (a) every unguarded link from design.md's D1 table renders with the correct `href`/`routerLink` for a user with no role set, (b) "Mantenedor de tenants" and "Mantenedor de productos" render for a user with role `product_manager`, (c) all 6 role-gated Configuración/Órdenes-de-Compra items are absent for a user with an unrelated role (e.g. `usuario`) — write first, confirm failures (elements don't exist yet in the empty `<aside>`) — added `data-testid="nav-link-*"` per link (13 ungated + 6 gated = 19, matching D1's full row count) rather than asserting raw `href`, for stable, precise querying; confirmed 3/8 red before implementing
- [x] 2.2 Implement `layout.html`'s `<aside>` per design.md D1's full table: group headers (Órdenes de Compra, Inventario, Mermas, Traslado mercancía, Operaciones, Configuración) each with a `material-symbols-outlined` icon (D3), and `routerLink`/`routerLinkActive` links for every item; wrap each role-gated item's `<a>` in `@if (allowedFor([...]))` using the exact role arrays from each route's own `data.roles` (D1 table)
- [x] 2.3 Re-run and confirm all cases pass — 8/8 pass, no unused-import warnings

## 3. Review and Update Existing Unit Tests (MANDATORY)

- [x] 3.1 Re-run the existing 3 `layout.spec.ts` cases (sidebar/navbar/router-outlet render, profile panel default state, profile panel open) and confirm they still pass unmodified — the `<aside>`'s content changed but `data-testid="sidebar"` and the other asserted elements are untouched — all 3 pass
- [x] 3.2 Search for any other spec that queries `layout.html`'s DOM structure (e.g. e2e-style component tests elsewhere) and confirm none regressed — `grep` found no other spec referencing `LayoutComponent` or the sidebar's DOM

## 4. Run Unit Tests and Verify State (MANDATORY)

- [x] 4.1 Run the full Vitest suite for `03-frontEnd` (`npm test -- --watch=false`) and capture pass/fail counts — 476/477 pass
- [x] 4.2 Confirm 0 new failures (the one pre-existing, unrelated `app.spec.ts` failure documented in `reset-password-frontend-flow`/`auth-tenant-alias-login`'s reports is expected and not a regression from this change) — confirmed, same single pre-existing failure, no new ones
- [x] 4.3 Create report `openspec/changes/frontend-private-nav-menu/reports/<date>-step-4-unit-test-verification.md` (no database involved — pure frontend/DOM change) — see `reports/2026-07-28-step-4-unit-test-verification.md`

## 5. E2E Verification with browser automation (MANDATORY — AGENT MUST EXECUTE)

- [x] 5.1 Start the `03-frontEnd` dev server — started on port 4302
- [x] 5.2 Log in (or seed a token directly via `localStorage`/`AuthService.setTokens` through the dev console, matching whatever is fastest and doesn't require a live backend) as a user with an elevated role (e.g. `admin`) and navigate to any `/private` route; confirm every group and item from design.md's D1 table is visible, including "Mantenedor de tenants" and "Mantenedor de productos" — confirmed via screenshot, all 6 groups and 19 items visible
- [x] 5.3 Click through at least 3 links spanning different groups (e.g. Operaciones → Mantenedor áreas, Configuración → Mantenedor de tenants, Órdenes de Compra → Recepciones) and confirm each navigates to the correct route without a full page reload, and that the sidebar's active-link highlight updates accordingly — confirmed for Mantenedor áreas → Mantenedor de tenants → Recepciones, all SPA navigations, active highlight tracked correctly each time
- [x] 5.4 Simulate a non-elevated role (e.g. no role claim, or a role like `usuario`) and confirm the 6 role-gated items are absent while ungated items remain visible — confirmed via screenshot: Revisión OC + all 5 gated Configuración items hidden, Mantenedor usuarios still visible
- [x] 5.5 Document all navigated URLs, role scenarios, and outcomes in a report at `openspec/changes/frontend-private-nav-menu/reports/<date>-step-5-e2e-verification.md` — see `reports/2026-07-28-step-5-e2e-verification.md`

## 6. Update Technical Documentation (MANDATORY)

- [x] 6.1 If any doc records `03-frontEnd`'s navigation/IA (checked in the proposal phase: none currently do beyond `frontend-angular21-consolidation`'s own tasks.md, which is an archived change record, not living documentation) — no update needed; note this explicitly in the final report rather than silently skipping — confirmed no living doc exists to update; noted here
- [x] 6.2 Note "Solicitudes NC" as an open follow-up (design.md Open Questions) in the change's final report, for product/a future change to pick up — captured in `design.md`'s Open Questions section; no equivalent route exists in `03-frontEnd` today, so nothing was added to the nav for it
