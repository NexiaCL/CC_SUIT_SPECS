## Context

`CC_SUIT_TENANT_ADMIN/frontend` is an Angular 21 standalone console with Tailwind v4. After `tenantadmin-stitch-design-tokens` every colour comes from `src/design-tokens.css` (byte-identical copy of `CC_SUIT_SPECS/docs/design/design-tokens.css`, checked by `check-design-tokens`), and `check-sources` rejects palette classes, `white`/`black`, hex and `rgb()`/`rgba()` literals and URL literals in `src/app`. The CSP of `index.html` allows fonts and images from `'self'` only (`font-src 'self'`, `img-src 'self' data:`). `npm run verify` runs lint, script tests, unit tests, i18n and source checks, core drift, design tokens, build and the bundle check (500 kB gzip budget, 99.5 kB today).

The structure did not change in that work. Today: a header with the app name as text, two rectangular nav links (active = filled `bg-primary`), "Cliente: alias" as plain text, ES and EN as bordered buttons, three theme buttons and a bordered "Cerrar sesión" button; `max-w-6xl`, `px-4 py-6`; native `<select>` status filters; flat cards with `rounded-md` and no shadow; red "bad" badges for closed stores; text buttons for row actions.

### User decisions

- Layout: a **left sidebar**, as in the dark Stitch screens (answer to OQ-L4). This replaces the top bar of the first version of this design; the "contradiction" noted there (the dark list screen used a sidebar while the brief said top bar) is resolved in favour of the sidebar.
- Status colour: "Activa" and "Enrolado" are **green** (OQ-L2).
- Inter is served from the console (OQ-L3).
- The terminals count chip shows the loaded rows with "+" when more pages exist (OQ-L1).
- **Assumption (OQ-L5, not asked):** on the store detail the status pill appears only next to the title, not again inside the detail card.

### Stitch screens inspected (project `8184313551218293133`)

| Screen | Id | Shell | Used for |
|---|---|---|---|
| Sucursales - Modo Oscuro | `b178ee840b7c4d25b42d829ddd555f5a` | Sidebar + top bar (search, Producción) | Shell reference; list body |
| Detalle de sucursal - Modo Oscuro | `7488104c536945f8ad5b5d655b1c4de6` | Sidebar + top bar (search, Producción) | Shell reference (exact classes below); detail body |
| Flota - Modo Oscuro | `c554e957ce2c48e08f7a26d327d8ed8c` | Sidebar + top bar (search, Producción) | Fleet body |
| Crear sucursal - Modo Oscuro | `c12afca482fc4612a8ed18dd403801f6`, `6b16cdcb53fe4bd986565245868dd53f` (identical) | Sidebar + top bar (search only) | Create body |
| Ajustes de flota - Modo Oscuro | `523a80faced24f7baa644261251da7f7` | Sidebar + top bar (search only) | Settings body |
| Diálogos de terminal - Modo Oscuro | `04b11d108b0748d9b5ecd71f13011132` | Sidebar (blurred) with extra items | PIN dialog |
| Iniciar sesión - Modo Oscuro | `f091334a4e224eeebe99cc236c112a75` | None | Sign-in |
| Detalle de sucursal - Rediseño moderno (light) | `e43293d706ad402d91b801b120dfdf2b` | Top bar | Light body reference: detail card, segmented control, row actions, buttons, elevation |
| Sucursales, Crear sucursal, Flota, Ajustes de flota, Diálogos, Iniciar sesión, Crear contraseña (light) | `9187d2be…`, `ab15016a…`, `ed27303e…`, `1cc6e504…`, `c7b2ed2e…`, `f1702461…`, `fa91a7d6…` | Top bar | Light bodies; their top bar is not used |

**The sidebar screens share one shell with small inconsistencies.** Common to all: a fixed left column `w-64` (256 px), `bg-surface-container-low`, `border-r border-outline-variant/40`, split into a top part and a footer with `justify-between`; a brand area; a client block; a vertical nav with "Sucursales" (`storefront`) and "Flota" (`devices`); a footer with "Idioma" plus ES | EN and "Cerrar sesión" with `logout`; a sticky top bar `h-16 bg-surface/90 backdrop-blur-md border-b` on the content column. Differences:

| Element | Variants seen |
|---|---|
| Brand | `h-16 px-5 border-b` with tile `w-8 h-8 rounded-lg bg-primary-container text-on-primary` and `admin_panel_settings` (detail, create, settings); no border and `bg-primary` tile (list); a grid icon (fleet); name wraps on two lines (list, fleet, settings) or is truncated "Consola de administr…" (create) |
| Client block | A button `rounded-xl bg-surface-container border-outline-variant/50 px-3 py-2.5` with an initials tile (`AS`, `bg-secondary-container text-on-secondary-container`), the caption "Cliente" (uppercase in list and fleet), the alias, and `unfold_more` |
| Active nav item | `bg-secondary-container/60 text-primary font-semibold` (detail); `bg-secondary-container/40 text-primary border border-primary/20` (list, settings); filled lighter blue (fleet, create screenshots). Items `px-3 py-2.5 rounded-lg gap-3`, 20 px icons, inactive `text-on-surface-variant hover:bg-surface-container` |
| Footer | `p-4 border-t border-outline-variant/40`; "Idioma" label with one "ES \| EN" button (detail), two buttons with `aria-pressed` (list), a globe icon before "Idioma" (settings); "Cerrar sesión" as a plain row (list, detail, fleet) or a bordered button (create, settings) |
| Top bar | Search field `max-w-md` with a `search` icon, placeholder that changes per screen ("Buscar sucursales, códigos o flota…", "…terminales…", "…equipos…", "…terminales o ajustes…") and a `⌘K` key hint; a "Producción" pill on the right with an emerald dot (list, detail, fleet; absent in create and settings) |
| Extra nav items | The dialogs screen shows more items (one of them "Terminales" with a count badge) that have no route in the app |
| Content column | `pl-64`; `main` `max-w-6xl mx-auto px-8 py-8` (detail), `px-6` (list) |

Values of the bodies (from the light modern HTML and the dark detail HTML): page header `mb-8`, `text-headline-lg font-bold`; status pill `px-3 py-1 rounded-full text-label-md font-semibold` with a 6 px dot; detail card `rounded-xl p-6`, grid 1/2/3 columns, `gap-x-8 gap-y-6`, icon tile `w-9 h-9 rounded-lg` (dark: `bg-surface-container border-outline-variant/40`); primary button `min-h-[40px] px-4 rounded-lg bg-primary-container text-on-primary`; segmented control `p-1 rounded-xl bg-surface-container-low border`, pressed item `bg-surface-container-lowest` (dark `bg-surface-container-high`) `text-primary font-semibold shadow-sm`; table header `py-3.5 px-5 text-label-md uppercase tracking-wider`, cells `py-4 px-5`; row actions ghost `px-2.5 py-1.5` with 16 px icons. In Stitch's radius scale `rounded-lg` is 0.5 rem and `rounded-xl` 0.75 rem; in the app (`--radius-md` 0.5 rem, `--radius-lg` 0.75 rem) they are `rounded-md` and `rounded-lg`.

## Goals / Non-Goals

**Goals:**
- A sidebar shell as in the dark Stitch screens, derived for the light theme from the light tokens.
- Every screen body with the structure, spacing, elevation and components of its Stitch screen.
- One theme button instead of three, accessible by name and state.
- A drawer on narrow screens that meets WCAG 2.2 AA (keyboard, focus, Escape, reflow at 320 px).
- Icons without an external font, within the CSP and the source guard.
- Same behaviour, routes, API calls and permissions as today.
- A light and dark screenshot of every migrated screen compared with Stitch.

**Non-Goals:**
- A global search, a client switcher, an environment badge, extra nav items, or any feature Stitch drew without a backing requirement (section "Stitch elements left out"; OQ-L6 to OQ-L8).
- New API fields (for example a total count of terminals).
- `CC_SUIT_ADMIN` and `CC_SUIT_MAESTRA` screens; MAESTRA only receives the shared-core follow-up.
- Pixel-exact equality with Stitch.

## Decisions

**S1. Sidebar shell on wide screens (≥ 1024 px, Tailwind `lg`).** A fixed column `w-64` (a `<div>`, not an `<aside>`, so the labelled `<nav>` inside is the landmark and no complementary region wraps the navigation), full height, `bg-surface-container-low`, `border-r border-outline-variant`, `overflow-y-auto` so the footer stays reachable on short windows; the content column gets `lg:pl-64`. Order inside: brand, client block, `<nav aria-label="Navegación principal">`, footer. `main#main` uses `max-w-6xl mx-auto px-8 py-8` (`px-4` below `sm`). The breakpoint is `lg`, not `md`: at 768 px a 256 px column would leave 512 px for tables. Alternatives: a top bar (the first version of this design; rejected by the user), a collapsible icon rail on desktop (not drawn in Stitch, adds state to persist).

**S2. No top bar on wide screens.** The Stitch top bar holds only the search and the "Producción" pill, both left out (S7). Rendering an empty sticky bar would waste 64 px, so the content starts at the top. If OQ-L6 or OQ-L8 add a feature later, the bar comes back with it.

**S3. Brand area.** `h-16 px-5 border-b`, tile `size-8 rounded-md bg-primary-container text-on-primary` with `admin_panel_settings` (the variant used by three of five screens), the app name in `text-title-md font-bold` that wraps to two lines instead of truncating (the create screen's "Consola de administr…" loses the name). Text, not a link: the nav already holds the routes.

**S4. Client block.** The alias exists today (`auth.alias()`), so it stays, drawn as Stitch's block (initials tile, caption "Cliente", alias) but as a non-interactive `<div>`: no `unfold_more` and no button, because there is nothing to switch to (OQ-L7). The initials are the first letters of the first two words of the alias split on `-`, `_` or space, uppercased, `aria-hidden`; the caption and the alias are text. The alias wraps rather than truncating.

**S5. Nav items.** `routerLink` items `flex min-h-10 items-center gap-3 rounded-md px-3 py-2.5 text-label-lg` with 20 px icons (`storefront`, `devices`); inactive `text-on-surface-variant hover:bg-surface-container hover:text-on-surface`; active (`routerLinkActive`) `bg-secondary-container text-primary font-semibold` plus `aria-current="page"`. Opaque `bg-secondary-container` instead of Stitch's `/40`–`/60` so the pair is contrast-tested (5.97 light, 6.23 dark); the filled shape and the weight make the state visible without relying on hue. Only the two items with routes are shown.

**S6. Footer.** `p-4 border-t`: a row "Idioma" with the ES | EN group (two buttons, `aria-pressed`, `data-locale`, an `aria-hidden` "|"; the single "ES | EN" button of the detail screen cannot show the active language); a row "Tema" with the theme button (S8), built like the language row because Stitch has no theme control; "Cerrar sesión" as a full-width ghost row with `logout`, `data-action="sign-out"`. All targets at least 40 px high.

**S7. Light sidebar is derived (assumption).** Stitch draws the sidebar only in dark. The light sidebar uses the same roles from the light tokens: `surface-container-low` (`#eff4ff`) column, `outline-variant` border, `secondary-container` (`#bdcafe`) active item with `primary` text. The light screen bodies follow the light Stitch screens; the shell in light is compared with the dark sidebar screens translated by role, and the report names this as an assumption for the user's review.

**S8. Theme button.** One `<button data-theme-toggle>` with an icon for the current choice (`brightness_auto`, `light_mode`, `dark_mode`) and the visible text of the current choice; a click calls a new `ThemeService.cycle()` (system → light → dark → system) built on the existing `set()`, so storage key `console.theme`, `data-theme` and the try/catch stay. Accessible name from `shell.theme.button`: "Tema: {current}. Cambiar a {next}" / "Theme: {current}. Switch to {next}". A visually hidden `role="status"` region says "Tema: {current}" after a change, because a changed name on the focused element is not announced reliably. `data-theme-choice` carries the current choice for tests. No `aria-pressed` (a three-state cycle is not a toggle). Alternatives: a menu with three items (more keyboard handling for three options), a `<select>` (does not match the footer), three buttons (the crowding the user rejected).

**S9. Narrow screens (< 1024 px): top strip and drawer.** A strip `h-14` at the top of the content column holds a menu button (`menu` icon, accessible name "Abrir menú", `aria-expanded`, `aria-controls="nav-drawer"`, 40 × 40) and the brand. The desktop column is `hidden lg:flex`, so only one navigation landmark exists at a time. The menu button opens the same sidebar content inside a native modal `<dialog id="nav-drawer">` anchored to the left, `w-[min(18rem,calc(100vw-3rem))]`, full height, `overflow-y-auto`, with a close button first ("Cerrar menú", `close` icon). The native modal gives the focus trap, the inert background and Escape; the code returns focus to the menu button on every close. The drawer closes on Escape, the close button, a click on the backdrop, a navigation (`NavigationEnd`), sign-out, and when the window grows to `lg` (a `matchMedia` listener). The strip is not sticky, so at 320 × 640 and at 400 % zoom it scrolls away. A modal `<dialog>` does not stop the page behind it from scrolling, so the shell sets `overflow: hidden` on `<html>` while the drawer is open and removes it on close. Alternatives: a custom `<aside>` with `inert` on `main` and a hand-written focus trap (more code, the same result as `<dialog>`); keeping the sidebar visible at all widths (fails reflow at 320 px); a bottom tab bar (not drawn in Stitch).

**S10. Skip link and landmarks.** The skip link in `app.html` stays first in the DOM and moves focus to `main#main`, skipping the sidebar or the strip. Landmarks: the labelled `nav` and `main`; the sidebar column itself is not a landmark. The page title strategy is unchanged.

**S11. Icons as inline SVG from a typed registry.** `shared/ui/icon.component.ts` (`<ui-icon name="add" [size]="18" />`) renders `<svg viewBox="0 -960 960 960" fill="currentColor" aria-hidden="true" focusable="false">` with one path from `shared/ui/icons.ts`, a `const` map whose keys form the `IconName` union, so an unknown name is a compile error. Paths are Material Symbols Outlined, weight 400, fill 0, optical size 20 (Apache 2.0, attribution in the file header), copied by hand from `@material-symbols/svg-400` at a pinned version (no runtime dependency). Every icon is decorative. About 32 icons; estimated 5 to 7 kB gzip. Alternatives: the Google Fonts stylesheet (blocked by the CSP and the URL guard, third-party request, ligature text read by screen readers and visible before the font loads); a self-hosted subset of the icon font (needs a subsetting tool in the build and keeps the ligature problems); SVG files as `<img>` (no `currentColor`); the full icon font package (hundreds of kB).

**S12. Elevation and type-scale tokens in the canonical file.** `check-sources` forbids the `rgba()` literals Stitch uses and dark shadows need another colour, so shadows become tokens in `docs/design/design-tokens.css`: a colour role `--color-shadow` (light `#0b1c30`, dark `#000000`, in both dark blocks) and `--shadow-card`, `--shadow-raised` (segmented pressed item, secondary buttons), `--shadow-primary`, `--shadow-primary-hover` and `--shadow-drawer`, built with `color-mix()` on `--color-shadow` or `--color-primary-container`. `styles.css` registers them in `@theme inline` and registers the existing type scale (`--text-headline-lg` with its line height, weight and letter spacing) so `text-headline-lg`, `text-label-md` and the others exist as utilities. Spacing stays on Tailwind's default scale, whose steps equal the `--space-*` values. Alternatives: arbitrary values per template (rejected by the guard, duplicated); a second token file (breaks the one-canonical-file rule).

**S13. Inter is self-hosted.** One variable `woff2` (Latin subset, covers Spanish) from `@fontsource-variable/inter` at a pinned version goes to `frontend/public/fonts/` with its OFL licence; an `@font-face` with `font-display: swap` and the Latin `unicode-range` goes into `styles.css`. Allowed by `font-src 'self'`; not counted by the initial-bundle check. About 60 kB once, cached.

**S14. Shared primitives in `shared/ui`, shell in `shell/`.** New in `shared/ui`: `icon.component.ts`, `icons.ts`, `filter-group.component.ts` (a `role="group"` labelled by a visible label, buttons with `aria-pressed`, exactly one pressed, `appearance` `chips` for stores and `segmented` for terminals; the pressed option shows a `check` icon as well as its colour). Changed: `badge.component.ts` (pill with an optional decorative dot), `button.component.ts` (`rounded-md`, token shadows, variants `ghost` and `danger-outline`), `alert.component.ts` (icon per kind, 1 px border), `dialog.component.ts` (`rounded-lg`, shadow token), `text-field.component.ts` (error icon), `core/toast/toast-region.component.ts` (icon per kind, shadow token), `core/config/config-error.page.html` (centred card). New in `shell/`: `sidebar.component.ts` (brand, client block, nav, footer; used by the desktop column and the drawer) and the drawer logic in `shell.page.ts`. The sidebar stays in `shell/`, outside the drift set, because MAESTRA's navigation differs. Alternative: primitives outside the drift set (rejected: the catalogue console will take the same layout).

**S15. Status pill tones.** Active store and enrolled terminal: `ok` tone (`success-container` / `on-success-container`, dot `success`), green as the user chose and as Stitch dark; pending enrolment: `warn` (`warning-container`, equal to Stitch's dark tertiary); closed store and retired terminal: `neutral` (Stitch draws both neutral; today closed is red). Stitch's translucent emerald (`emerald-500/15`) is outside the tokens and not used. The fleet keeps its traffic-light tones and its shapes (circle, triangle, octagon, dash) inside the pill, so colour is never the only cue.

**S16. Detail card and country.** Fields: Código (`tag`), Nombre (`storefront`), País (`public`), Creada (`calendar_today`), Actualizada (`update`) and, for a closed store, Cerrada el (`event_busy`, not in Stitch, kept because the data exists). Estado is not repeated in the card (assumption OQ-L5); the pill sits next to the title. The country is shown by name with `Intl.DisplayNames(locale, { type: 'region' })`, falling back to the code; the subtitle is "name · country" with `location_on`.

**S17. Terminals count chip.** The API returns pages with `next_cursor` and no total. The chip shows the rows loaded for the current filter, with "+" when `next_cursor` is not null ("5 en la lista", "50+ en la lista"); the copy avoids "registrados" because a filtered count is not the number registered.

**S18. Focus and motion.** The global `:focus-visible` outline (3 px `--color-primary`) stays instead of Stitch's `ring-2`. Transitions use `duration-150` and are removed by the existing `prefers-reduced-motion` rule, including the drawer slide-in.

**S19. Visual comparison.** A temporary Playwright spec (deleted after use; the config keeps screenshots off for security) captures each screen at 1280 × 900 in light and dark: sign-in (expired notice and error), accept-invitation (with and without token), config error, stores list, store create (field error), store detail with terminals in three states, create-terminal, PIN, rename and confirm dialogs, fleet (one store expanded), fleet settings (field error and saved note), and at 390 × 844 the strip and the open drawer. Each is compared by eye with its Stitch screen (dark: the sidebar screens; light: the light bodies plus the derived sidebar) and the differences are recorded with keep or fix. No real PIN appears; the seed uses test data.

### Stitch elements left out

| Element | Screens | Reason | Cost of adding it later |
|---|---|---|---|
| Global search with "⌘K" (OQ-L6) | All sidebar screens | No search feature or endpoint. The list APIs filter by status only; the terminals API is per store | High: a backend search over stores and terminals (or loading every page), a results UI, keyboard shortcut handling that does not clash with screen readers, i18n |
| Client switcher (`unfold_more`) (OQ-L7) | All sidebar screens | Users belong to one tenant and the token carries one `tenant_id`; there is nothing to switch to | High: multi-tenant membership in the identity issuer, a token exchange per tenant, a tenant picker; crosses `CC_SUIT_ADMIN` and the issuer |
| "Producción" environment badge (OQ-L8) | List, detail, fleet | The runtime `config.json` has no environment name | Low: an optional `environment` field in `config.json` per stack, a neutral chip in the strip or sidebar, its i18n |
| Top bar on wide screens | All sidebar screens | Holds only the three items above | Returns with any of them |
| Extra nav items ("Terminales" with a badge and others) | Diálogos (dark) | No such routes | Per item: a route and its screen |
| Emerald status colours | Sidebar screens | Outside the tokens; the `success` roles give the same green and are contrast-tested | None |
| Truncated app name | Crear sucursal (dark) | Hides the name; wraps instead | None |
| Row actions on a retired terminal | Detail (both) | The API rejects changes to a retired terminal (`TERMINAL_RETIRED`); actions stay hidden | None |
| "5 registrados" as a total | Detail (both) | No total in the API; loaded count instead (S17) | Low to medium: a `total` in the list response |
| Input placeholders "Ej. suc-providencia-01" and hint "De 1 a 20 letras" | Crear sucursal | Invented copy contradicting the real rule (code up to 40 characters) | None |
| "Variantes de error" panel | Crear sucursal | A design-review artefact | None |
| "Un equipo no responde." chip in the panel | Flota | Duplicates the reason lines of the row | None |
| PIN warning as plain text | Diálogos | The one-time PIN notice stays a warning alert (`docs/security-pin.md`) | None |
| Read-only note at the bottom | Ajustes de flota | Kept above the form so the user learns it before editing | None |

Everything else exists today: "Cerrar sucursal", "Actualizada" (`updated_at`), country (`country_code`), "Cargar más" (cursor paging), "PIN válido hasta" (`pin_expires_at`), the fleet as-of time and reason lines, and the tenant alias.

### Contrast pairs added to the contract test

`on-primary` on `primary-container` (6.62 light / 6.59 dark), `primary` on `secondary-container` (5.97 / 6.23, active nav), `on-surface-variant` on `surface-container-low` (8.51 / 10.07, sidebar text), `primary` on `surface-container-lowest` (9.62 / 12.88), `error` on `surface-container-lowest` (6.46 / 11.34). Status pills use pairs already tested (`on-success-container`, `on-warning-container`, `on-neutral-container`). Control borders keep `outline` (4.49 / 6.08); `outline-variant` only marks card edges and dividers.

### Files in the core-drift set (MAESTRA follow-up)

New or changed in `CC_SUIT_TENANT_ADMIN/frontend`, to be copied by a MAESTRA change: `src/app/shared/ui/icon.component.ts` (new), `src/app/shared/ui/icons.ts` (new), `src/app/shared/ui/filter-group.component.ts` (new), `src/app/shared/ui/badge.component.ts`, `src/app/shared/ui/button.component.ts`, `src/app/shared/ui/alert.component.ts`, `src/app/shared/ui/dialog.component.ts`, `src/app/shared/ui/text-field.component.ts`, `src/app/shared/ui/confirm-dialog.component.ts` (only if its action row changes), `src/app/core/toast/toast-region.component.ts`, `src/app/core/config/config-error.page.html`, plus `core-manifest.sha256` regenerated with `--write`. Not in the drift set: `shell/` (sidebar, drawer, theme button). MAESTRA also still lacks `design-tokens.css` from the tokens change.

## Risks / Trade-offs

- [Stitch sidebar screens disagree in details (active style, brand icon, footer buttons)] → The dark detail screen's classes are the reference; each choice is in S3 to S6.
- [The light sidebar has no Stitch screen] → Derived by role (S7); flagged in the report for the user's review.
- [Drawer accessibility (focus trap, return, Escape, scroll lock)] → Native modal `<dialog>`, unit tests for open, close and focus return, an e2e at 390 × 844 and at 320 × 640 with axe and keyboard steps.
- [Two renderings of the nav (desktop column and drawer) drift apart] → One `sidebar` component used by both.
- [Specs drive the `<select>` filters, the theme buttons and the header] → Unit specs and `e2e/errors.spec.ts`, `e2e/session.spec.ts`, `e2e/theme.spec.ts`, `e2e/a11y.spec.ts` (nav link "Flota" may sit in the drawer at narrow widths) and `e2e/main-flow.spec.ts` ("← Volver a las sucursales") are updated in the task of the component they drive. The Playwright desktop project is 1280 px wide, so the nav stays in the desktop column there.
- [Shared UI diverges further from MAESTRA] → The drift sibling check still only warns (OQ-D3 of the tokens change); the final report lists the files.
- [Bundle grows] → Estimated +7 to +12 kB gzip (icons, sidebar, drawer, utilities); `check-build` stays the gate; before and after are recorded.
- [Comparison by eye is subjective] → Each difference is written down with keep or fix.
- [An earlier unit run in the tokens change failed once (18 failures, not reproduced)] → Run `npm run verify` twice at the end and report both.

## Migration Plan

1. Tokens first (canonical file, contract test, copy, `styles.css` registration, font).
2. Shared primitives with their unit tests.
3. Sidebar, drawer and theme button, then screen by screen, running unit tests after each.
4. e2e updates, axe in both themes, narrow-screen tests, screenshots and comparison.
5. Rollback is a revert: no data, API or infrastructure is involved.

## Open Questions

- **OQ-L6.** Add a global search ("⌘K")? Default: no; cost in the table above.
- **OQ-L7.** Add a client switcher? Default: no; it needs multi-tenant identity.
- **OQ-L8.** Show the environment ("Producción", "QA") from `config.json`? Default: no; low cost if wanted.
- **OQ-L9.** The light sidebar is derived from the light tokens (S7). Accept it, or design it in Stitch first? Default: accept and review in the screenshots.
- **OQ-L5 (assumption).** Status pill only next to the title on the store detail. Default applied; reversible in one template.
