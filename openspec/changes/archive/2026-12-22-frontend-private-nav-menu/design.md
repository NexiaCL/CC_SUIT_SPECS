## Context

`03-frontEnd`'s `LayoutComponent` (`src/app/private/layout/layout.ts` +
`layout.html`) is the private-area shell mounted at `/private` (see `app.routes.ts`).
Its `<aside>` sidebar currently renders nothing but a placeholder comment. Every module
route it should link to already exists and works when navigated to directly:

```
private/operaciones/areas
private/operaciones/solicitudes            (+ /nueva)
private/operaciones/proveedores            (+ /nuevo, /editar/:id, /detalle/:id)
private/ordenes-compra                     (list; + /crear, /editar/:id, /mis-ordenes)
private/ordenes-compra/revision            (roleGuard: admin, super_admin)
private/ordenes-compra/traslado-mercancia/mis-solicitudes
private/ordenes-compra/recepciones
private/inventario                         (dashboard)
private/inventario/lista
private/mermas                             (list; + /crear)
private/configuracion/usuarios             (no guard, matches legacy source)
private/configuracion/products             (roleGuard: admin, product_manager)
private/configuracion/branding             (roleGuard: admin, product_manager)
private/configuracion/sap-integration      (roleGuard: admin, product_manager)
private/configuracion/auth-config          (roleGuard: admin, product_manager)
private/configuracion/tenant-users         (roleGuard: admin, product_manager)
```

The old micro-frontend nav (`03-microFront/repos/cc-mf-aside-navbar/src/app/
components/navbar/helpers/menuItems.ts`) grouped links under: Módulo Compras,
Inventario, Mermas, Traslado mercancía, Operaciones, Configuración. It never linked
`tenant-users` or `products` — `cc-config-front`'s routes defined them, but no nav item
ever pointed at them, in the old app either. Two old-nav items have no route match in
`03-frontEnd` today: "Inventario → Salidas" (`inventarios/products-output`, a confirmed
deliberate drop — `frontend-angular21-consolidation` task 4.2.1 found it was a duplicate
of the Mermas module reached via a second menu path) and "Solicitudes NC"
(notas-credito, never ported, no equivalent route exists).

The app already loads the Material Symbols Outlined icon font globally
(`src/index.html`) but no component currently uses it — this is the first consumer.

`AuthService.getCurrentRole()` already exists and is used by `roleGuard` — the same
method is available for conditional nav rendering.

## Goals / Non-Goals

**Goals:**
- Populate `layout.html`'s `<aside>` with real, grouped navigation links, restoring
  parity with the old nav's structure for every item that still has a route.
- Add "Mantenedor de tenants" and "Mantenedor de productos" as new Configuración menu
  entries (net-new, not a port — the old nav never had them).
- Hide menu items whose target route has a `roleGuard` from users without the required
  role, so the menu itself reflects what a user can actually reach (no dead links that
  redirect away on click).
- Highlight the active route in the sidebar (standard sidebar UX, low cost given
  Angular Router's `routerLinkActive` is already available).

**Non-Goals:**
- No new routes or pages — every link target already exists.
- No change to any route's existing guard/role configuration.
- No re-addition of "Inventario → Salidas" (confirmed dropped, not this change's call to
  reverse) or "Solicitudes NC" (no route exists to link to — flagged as an Open Question
  for product, not silently invented here).
- No collapsible/nested submenu interaction (accordion, flyout, etc.) — the old nav's
  "groups" are visual section headers over a flat link list; this change matches that
  simplicity rather than introducing new interaction patterns.
- No mobile/responsive hamburger behavior — out of scope, matches the current
  `LayoutComponent`'s fixed-width `<aside>` (no responsive behavior exists there today
  either).

## Decisions

**D1 — Old nav item → new route mapping (the concrete menu to build).** Grouped exactly
as the old nav grouped them, using `03-frontEnd`'s existing paths:

| Group | Label | Route |
|---|---|---|
| Órdenes de Compra | Solicitudes de compra | `ordenes-compra` (list) |
| | Crear orden de compra | `ordenes-compra/crear` |
| | Mis órdenes de compra | `ordenes-compra/mis-ordenes` |
| | Revisión OC *(role-gated)* | `ordenes-compra/revision` |
| | Recepciones | `ordenes-compra/recepciones` |
| Inventario | Conteos | `inventario/lista` |
| Mermas | Mermas | `mermas` |
| | Crear merma | `mermas/crear` |
| Traslado mercancía | Solicitudes enviadas | `ordenes-compra/traslado-mercancia/mis-solicitudes` |
| Operaciones | Solicitudes | `operaciones/solicitudes` |
| | Nueva solicitud | `operaciones/solicitudes/nueva` |
| | Mantenedor proveedores | `operaciones/proveedores` |
| | Mantenedor áreas | `operaciones/areas` |
| Configuración | Mantenedor usuarios | `configuracion/usuarios` |
| | Mantenedor de tenants *(new, role-gated)* | `configuracion/tenant-users` |
| | Mantenedor de productos *(new, role-gated)* | `configuracion/products` |
| | Branding *(role-gated)* | `configuracion/branding` |
| | Integración SAP *(role-gated)* | `configuracion/sap-integration` |
| | Configuración de autenticación *(role-gated)* | `configuracion/auth-config` |

"Revisión OC" was commented out in the old nav's source (`menuItems.ts`) rather than
fully removed — but its route exists and is guarded (`admin`, `super_admin`), so it is
included here rather than re-omitted; if product wants it hidden, that's a route/guard
decision, not a nav-wiring one, and easy to remove from this list later. All other
old-nav items not listed above (Home, Reportes — both were icon-only with no route in
the old nav either) are intentionally omitted, matching the old nav's own behavior.

**D2 — Role-based item visibility reads `AuthService.getCurrentRole()` directly in the
template, not a new "menu config" abstraction.** Each gated `<a>` is wrapped in
`@if (allowedFor(['admin', 'product_manager']))`, where `allowedFor(roles: string[])` is
a small `LayoutComponent` method delegating to `authService.getCurrentRole()` — mirroring
exactly the role list already declared in each route's own `data: { roles: [...] }`
(kept as literal, duplicated arrays in the template rather than importing route config,
since Angular route `data` objects aren't statically importable/typed for this purpose).
Alternative considered: build a declarative array of `{ label, route, roles }` objects
and `@for` over it — rejected for this change's size: a flat, explicit template is
easier to visually diff against the D1 table above during review, and this is a
one-time population, not a growing dynamic menu system (revisit if/when the menu grows
enough to need config-driven generation).

**D3 — Icons: Material Symbols Outlined, one per group, plain text links per item.** The
font is already loaded globally but unused. Each group header gets one representative
icon (`<span class="material-symbols-outlined">`); individual links stay plain text —
matches the old nav's actual visual weight (group icons, not per-item icons, per
`menuItems.ts`'s `MenuItemInterface` shape, which only carries an icon at the top
level).

**D4 — Active-route highlighting via `routerLinkActive`, applied per link.** Standard
Angular Router directive, zero new dependencies. Alternative considered: a manually
computed "is this the active route" signal — rejected, `routerLinkActive` is exactly
this and already available (used nowhere else in the app yet, but it's a core Router
API, not a new pattern to introduce).

## Risks / Trade-offs

- **[Role list duplicated between route `data.roles` and the nav template]** (D2) →
  **Mitigation**: both lists are small (≤2 roles each) and visually adjacent to the
  route table in `design.md`; a future change adding a role-gated route must remember to
  update the nav too — flagged here explicitly rather than silently assumed to stay in
  sync.
- **["Solicitudes NC" has no home]** → **Mitigation**: explicitly listed as an Open
  Question below rather than silently dropped; the old nav's item is not deleted from
  this design doc's record of what existed, just not linked because nothing exists to
  link to.
- **[Adding two new, previously-unlinked maintainer entries could surprise users who
  never knew these screens existed]** → **Mitigation**: this is the explicit intent of
  the change (per the user's request) — flagged here only to note it's a deliberate
  behavior change (new screens become discoverable), not a regression.

## Open Questions

- **"Solicitudes NC" (notas de crédito)** — old nav had `ordenes_compra/notas-credito`;
  no equivalent route exists in `03-frontEnd`. Not addressed by this change (no route to
  link to); flagged for product/a future change to decide whether it's still needed.
