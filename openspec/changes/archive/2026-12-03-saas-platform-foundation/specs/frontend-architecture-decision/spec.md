## ADDED Requirements

### Requirement: MF layout preloading
The root-config SHALL preload the three layout micro-frontends (header, aside-navbar, footer) immediately at bootstrap, before any route activation, to eliminate the flash of unstyled content and reduce perceived load time on first navigation.

#### Scenario: Layout MFs preloaded on bootstrap
- **WHEN** the root-config bootstraps
- **THEN** header, aside-navbar, and footer MFs are registered and mounted before any route-based MF is loaded

#### Scenario: Layout MFs already mounted on route change
- **WHEN** a user navigates from one module to another
- **THEN** the layout MFs remain mounted (not re-mounted) and only the content MF changes

---

### Requirement: Module Federation evaluation and pilot
The team SHALL evaluate replacing SystemJS + manual import maps with Webpack 5 Module Federation for one pilot MF (cc-inventario-front). The evaluation SHALL produce a documented decision: adopt, defer, or reject, with rationale. If adopted, the pilot SHALL serve as the template for other MFs.

#### Scenario: Pilot MF built with Module Federation
- **WHEN** cc-inventario-front is configured with Module Federation exposes and the root-config is updated to consume it
- **THEN** the MF loads without SystemJS and the import map entry for cc-inventario-front is removed

#### Scenario: Module Federation pilot does not break other MFs
- **WHEN** cc-inventario-front is migrated to Module Federation
- **THEN** all other MFs (still on SystemJS) continue to load and function correctly alongside it

---

### Requirement: Angular shared singleton declaration
The root-config SHALL declare Angular core packages (zone.js, @angular/core, @angular/common, @angular/router) as shared singletons in the Webpack configuration (or Module Federation shared config) to prevent multiple Angular instances from loading simultaneously.

#### Scenario: Single Angular instance at runtime
- **WHEN** two or more Angular MFs are active simultaneously
- **THEN** the browser loads only one instance of `@angular/core` and `zone.js` (verified via browser devtools network tab)

#### Scenario: Version mismatch detected
- **WHEN** an MF declares a different compatible Angular version in its shared config
- **THEN** Module Federation resolves the highest compatible version and logs a warning; it does NOT load two instances

---

### Requirement: Import map configuration per environment
The root-config SHALL support external import maps per environment (`local`, `qa`, `prod`) loaded from a JSON file (e.g., S3 or CDN), replacing the current hardcoded local import map in `index.ejs`. The local import map (localhost ports) SHALL only be injected when `isLocal = true`.

#### Scenario: Production import map loaded from CDN
- **WHEN** the root-config is built for production (`isLocal = false`)
- **THEN** `index.html` includes `<script type="systemjs-importmap" src="/importmap.json">` pointing to the CDN-hosted file

#### Scenario: Local import map injected for development
- **WHEN** the root-config is built with `isLocal = true`
- **THEN** the import map is inlined in the HTML with localhost port entries for each MF

---

### Requirement: Micro-frontend vs. single-app architecture decision documentation
The team SHALL produce a documented architecture decision record (ADR) comparing the current micro-frontend approach against a unified single Angular application with lazy-loaded feature modules. The ADR SHALL cover: DX impact, deploy independence, performance, migration cost, and team structure fit. The ADR becomes the reference for future architecture discussions.

#### Scenario: ADR produced and accessible
- **WHEN** the architecture analysis is complete
- **THEN** the ADR is committed to `suitspects/docs/adr-frontend-architecture.md` and linked from the project README

#### Scenario: Decision favors micro-frontend with improvements
- **WHEN** the ADR concludes that micro-frontend is the right architecture
- **THEN** the performance improvements (preload, Module Federation, shared singletons) are the implementation path, with no migration work planned

#### Scenario: Decision favors single Angular app
- **WHEN** the ADR concludes that a single Angular app is preferable
- **THEN** a separate change proposal is created for the migration, and the current MF improvements are scoped to bridge the gap during the migration period

---

### Requirement: Elimination of duplicate mermas route
The `microfrontend-layout.html` SHALL have a single `<route path="#/private/mermas">` entry. The duplicate entry (currently at lines 47-49 and 54-56) SHALL be removed.

#### Scenario: Only one mermas route in layout
- **WHEN** `microfrontend-layout.html` is parsed by single-spa-layout
- **THEN** there is exactly one route definition for `#/private/mermas` and the MF mounts once

#### Scenario: Mermas navigation works after deduplication
- **WHEN** a user navigates to `#/private/mermas`
- **THEN** the mermas MF loads and renders correctly with no console errors about duplicate routes
