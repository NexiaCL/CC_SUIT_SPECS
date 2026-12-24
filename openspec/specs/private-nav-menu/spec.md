# private-nav-menu Specification

## Purpose
TBD - created by archiving change frontend-private-nav-menu. Update Purpose after archive.
## Requirements
### Requirement: Sidebar renders a grouped navigation menu
The system SHALL render, in `03-frontEnd`'s private layout sidebar, a grouped set of
navigation links covering Órdenes de Compra, Inventario, Mermas, Traslado mercancía,
Operaciones, and Configuración, per the mapping in `design.md` D1.

#### Scenario: Authenticated user opens any private page
- **WHEN** an authenticated user navigates to any route under `/private`
- **THEN** the sidebar SHALL display all group headers and their linked items, and each
  link SHALL navigate to its corresponding existing route without a full page reload

### Requirement: Configuración includes the tenant and product maintainer entries
The system SHALL include "Mantenedor de tenants" (`configuracion/tenant-users`) and
"Mantenedor de productos" (`configuracion/products`) as menu entries under
Configuración, in addition to the existing "Mantenedor usuarios" entry.

#### Scenario: User with the required role views Configuración's menu items
- **WHEN** an authenticated user whose role is `admin` or `product_manager` views the
  sidebar
- **THEN** "Mantenedor de tenants" and "Mantenedor de productos" SHALL both be visible
  and SHALL link to `configuracion/tenant-users` and `configuracion/products`
  respectively

### Requirement: Role-gated menu items are hidden from users without the required role
The system SHALL hide a menu item from the sidebar when its target route's role guard
would deny the current user, rather than showing a link that redirects away on click.

#### Scenario: User without the required role views Configuración
- **WHEN** an authenticated user whose role is neither `admin` nor `product_manager`
  views the sidebar
- **THEN** "Mantenedor de tenants", "Mantenedor de productos", "Branding", "Integración
  SAP", and "Configuración de autenticación" SHALL NOT be rendered, while "Mantenedor
  usuarios" (ungated) SHALL still be visible

#### Scenario: User without the required role views Órdenes de Compra
- **WHEN** an authenticated user whose role is neither `admin` nor `super_admin` views
  the sidebar
- **THEN** "Revisión OC" SHALL NOT be rendered

### Requirement: The active route is visually highlighted in the sidebar
The system SHALL visually distinguish the sidebar link matching the current route from
other links.

#### Scenario: User is on a page reachable from the sidebar
- **WHEN** the current route matches a sidebar link's target path
- **THEN** that link SHALL render with an active-state style distinct from other links

