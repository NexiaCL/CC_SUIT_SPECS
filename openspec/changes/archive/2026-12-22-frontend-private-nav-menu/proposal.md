## Why

`03-frontEnd`'s private layout (`src/app/private/layout/layout.html`) has a sidebar
`<aside>` whose entire body is a placeholder comment
(`<!-- navigation links go here as modules are ported -->`) — it renders no links at
all. Every module route (Operaciones, Órdenes de Compra, Inventario, Mermas,
Configuración) already exists and works, but is only reachable by typing a URL directly;
there is no menu. `frontend-angular21-consolidation`'s own tasks.md (§5, "Navigation
parity verification") confirmed route-level parity with the old `03-microFront` app but
never populated the actual nav markup — this change closes that gap.

Additionally, two Configuración screens — the tenant maintainer (`tenant-users`) and the
product maintainer (`products`) — already exist as fully built, role-gated pages
(`private/configuracion/tenant-users/`, `private/configuracion/products/`) but were
**never linked from any menu, in either the old or the new app** (confirmed: the legacy
`cc-mf-aside-navbar`'s `menuItems.ts` only ever linked `Mantenedor usuarios` under
Configuración, not tenant-users or products, even though `cc-config-front`'s own routes
already defined them). This proposal adds them to the new nav as new, explicit menu
entries — not a like-for-like port of the old nav, since the old nav never had them.

## What Changes

- Populate `layout.html`'s `<aside>` with a real navigation menu, structured to match
  the old `cc-mf-aside-navbar`'s top-level groups and their linked items, using
  `03-frontEnd`'s already-existing route paths (see `design.md` for the exact
  old-item → new-route mapping and the items intentionally left out).
- Add two new menu entries under "Configuración" that never existed in any prior nav:
  "Mantenedor de tenants" (`private/configuracion/tenant-users`) and "Mantenedor de
  productos" (`private/configuracion/products`).
- Role-gate menu items whose underlying route already has a `roleGuard` (`revision`,
  `products`, `branding`, `sap-integration`, `auth-config`, `tenant-users`) so they are
  hidden from users without the required role, instead of visible-but-redirecting.
- **Not a change**: no new routes, no new pages, no changes to any route's existing
  guard/role configuration — this is menu wiring only.

## Capabilities

### New Capabilities
- `private-nav-menu`: the populated sidebar navigation in `03-frontEnd`'s
  `LayoutComponent` — grouped menu structure, links to existing routes, and role-based
  visibility for gated items.

### Modified Capabilities
(none — no existing spec covers `03-frontEnd`'s navigation; `frontend-monolith-app`'s
spec, if synced, describes route parity generically but not nav markup specifically)

## Impact

- **Affected code**: `03-frontEnd` only — `src/app/private/layout/layout.html`,
  `src/app/private/layout/layout.ts` (to read the current role for conditional
  rendering), and `src/app/private/layout/layout.spec.ts`.
- **No backend changes.**
- **No new routes**: every linked path in the new menu already exists in
  `app.routes.ts`/the module route files (verified in `design.md`'s mapping table).
- **Out of scope**: "Inventario → Salidas" and "Solicitudes NC" (notas de crédito) from
  the old nav have no corresponding route in `03-frontEnd` today (the former was a
  confirmed, deliberate drop per `frontend-angular21-consolidation` task 4.2.1; the
  latter was never ported) — neither is added to the new menu, and `design.md` flags
  "Solicitudes NC" as an open question for product, not silently dropped.
