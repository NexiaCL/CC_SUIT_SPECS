## Why

The change `tenantadmin-stitch-design-tokens` moved the tenant console (`CC_SUIT_TENANT_ADMIN/frontend`) to the colours, typography and radii of the approved Stitch design, but kept the old structure: a plain header with six bordered buttons, native `<select>` filters, flat cards without elevation and text-only actions. The user prefers the Stitch layout ("me gusta mas el layout de stitch, por lo que se deberia implementar ese diseño") and chose the left sidebar of the dark Stitch screens (project `8184313551218293133`, "Sucursales - Modo Oscuro" `b178ee840b7c4d25b42d829ddd555f5a` and the other dark screens) as the shell. The final report of the tokens change also records that the header is crowded and that five screens were never compared with Stitch.

## What Changes

- Replace the header with a left sidebar on wide screens: brand (logo tile and application name), the tenant alias block, a vertical navigation ("Sucursales", "Flota") with the active item filled, and a footer with ES | EN, one theme button and "Cerrar sesión". On screens narrower than 1024 px the sidebar becomes a drawer opened by a menu button.
- Replace the three theme buttons (Sistema, Claro, Oscuro) with one button that cycles system, light and dark, keeps the `ThemeService` and the `localStorage` key `console.theme`, and announces the current choice in its accessible name.
- Restructure every screen body after its Stitch counterpart: stores list (visible caption, status filter as chips, green/neutral status pills with a dot, "Abrir" action, centred "Cargar más"), store detail (back link with arrow, title with status pill, subtitle with location icon, detail card with icon tiles, "Terminales" with a count chip, segmented status filter, primary "Agregar terminal", uppercase table header, row actions with icons, "PIN válido hasta" with a clock icon), store create, fleet, fleet settings, the terminal dialogs, sign-in, accept-invitation and the configuration error screen.
- Add an icon component with inline SVG paths of the Material Symbols used by the screens; the Google Fonts icon font is not loaded.
- Add elevation (shadow) tokens, register the type scale as Tailwind utilities, and serve the Inter font from the console.
- Leave out Stitch elements with no backing feature: the global search with "⌘K", the client switcher, the "Producción" environment badge, extra nav items and the desktop top bar that holds them (design.md, "Stitch elements left out", with the cost of each).
- Compare every migrated screen with its Stitch screenshot in light and dark, including the drawer and the screens the tokens change did not capture.
- **BREAKING (visual and test hooks only)**: the header, the theme buttons `[data-theme-choice]` and the filter `<select>` elements disappear; specs that drive them change. No route, API, data or copy meaning changes; two copy strings lose their leading "←" because the arrow becomes an icon.

## Capabilities

### New Capabilities
- `tenantadmin-console-layout`: the structure of the tenant console after Stitch: sidebar shell and drawer, navigation, theme button, page patterns, status pills, filter chips and segmented control, detail card, tables and row actions, dialogs, unauthenticated screens, icons, narrow-screen behaviour, accessibility guarantees and the visual comparison with Stitch.

### Modified Capabilities
- `frontend-design-tokens`: adds elevation tokens, the shadow colour role, the registration of the type scale, the contrast pairs of the layout and the self-hosted Inter font. The capability is still in the unarchived change `tenantadmin-stitch-design-tokens`; that change must be archived first so these requirements are added to its spec.

## Impact

- `CC_SUIT_SPECS`: `docs/design/design-tokens.css` and `docs/design/design-tokens.test.mjs`, `docs/frontend-standards.md` (sidebar shell, drawer, icons, elevation).
- `CC_SUIT_TENANT_ADMIN/frontend`: `src/design-tokens.css` and `design-tokens.sha256` (copy), `src/styles.css`, `src/app/shell/*` (new sidebar component, drawer, theme button), `src/app/stores/*`, `src/app/terminals/*`, `src/app/fleet/*`, `src/app/auth/*`, `src/app/core/config/config-error.page.html`, `src/app/core/toast/toast-region.component.ts`, `src/app/shared/ui/*` (new icon and filter-group components; changed badge, button, alert, dialog, text field), i18n files, `public/fonts/` (Inter), unit specs, `e2e/theme.spec.ts`, `e2e/errors.spec.ts`, `e2e/session.spec.ts`, `e2e/main-flow.spec.ts`, `e2e/a11y.spec.ts`, a new `e2e/layout.spec.ts`, `core-manifest.sha256`.
- Shared core: files under `src/app/shared/ui` and `src/app/core` are in the core-drift set with `CC_SUIT_MAESTRA`; MAESTRA needs a follow-up change that copies them (exact list in design.md).
- No backend, API, database, infrastructure or pipeline change. The bundle grows by the icon paths, the sidebar and new styles; the size check in `npm run verify` stays the gate.
