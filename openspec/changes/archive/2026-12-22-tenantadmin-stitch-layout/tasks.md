Working notes for every task: use Node 22 (`export PATH=$HOME/.nvm/versions/node/v22.22.3/bin:$PATH`; the shell default is Node 18). Paths without a repository prefix are relative to `CC_SUIT_TENANT_ADMIN/frontend`. Write the failing test first, run it red, then implement. Run `npm run test:unit` after each task that touches a component. The GateGuard hook may ask for the facts and the user quote before the first edit of a file: give them.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `CC_SUIT_TENANT_ADMIN`, create and switch to `feature/tenantadmin-stitch-layout` from the branch that holds the design tokens work (`qa` at commit "fix: diseño"); in `CC_SUIT_SPECS`, create `feature/tenantadmin-stitch-layout` from the current branch
- [x] 0.2 Verify both branches with `git branch --show-current`, and record the starting bundle size from `npm run verify` (expected 99.5 kB gzip) for the final report

## 1. Tokens: elevation, type scale and font (design S12, S13)

- [x] 1.1 In `CC_SUIT_SPECS/docs/design/design-tokens.test.mjs`, add the failing checks: `--color-shadow` in all three theme blocks, the five `--shadow-*` tokens without hex or `rgb()` literals, and the five layout contrast pairs (design, "Contrast pairs added"); run `node --test docs/design/design-tokens.test.mjs` and see it fail
- [x] 1.2 Add `--color-shadow` (light `#0b1c30`, dark `#000000` in both dark blocks) and `--shadow-card`, `--shadow-raised`, `--shadow-primary`, `--shadow-primary-hover`, `--shadow-drawer` with `color-mix()` to `docs/design/design-tokens.css`, with a header note that shadows are an addition derived from the Stitch HTML; run the test until green
- [x] 1.3 Copy the canonical file to `src/design-tokens.css`, run `node scripts/check-design-tokens.mjs --write`, and confirm `npm run check:design-tokens` passes
- [x] 1.4 Write the failing check that `src/styles.css` registers every `--shadow-*` and `--text-*` token (in `scripts/check-design-tokens.test.mjs`, since jsdom does not resolve Tailwind utilities); then register `--color-shadow`, the shadow tokens and the type scale (with its `--line-height`, `--font-weight`, `--letter-spacing` parts) in `@theme inline`
- [x] 1.5 Copy the Inter variable Latin `woff2` from `@fontsource-variable/inter` (pinned version) and its OFL licence to `public/fonts/`, add the `@font-face` (`font-display: swap`, Latin `unicode-range`) to `src/styles.css`; confirm `npm run build` and `npm run check:build` pass and the CSP is unchanged

## 2. Shared primitives (design S11, S14, S15)

- [x] 2.1 Write `src/app/shared/ui/icon.component.spec.ts` first: renders an `svg` with `aria-hidden="true"`, `focusable="false"`, `fill="currentColor"`, the requested size and one `path`; run it red
- [x] 2.2 Create `src/app/shared/ui/icons.ts` with the Material Symbols Outlined 400/0/20 paths and the Apache 2.0 attribution, keys forming the `IconName` union: `admin_panel_settings`, `storefront`, `devices`, `menu`, `close`, `logout`, `arrow_back`, `location_on`, `edit`, `block`, `tag`, `public`, `calendar_today`, `update`, `event_busy`, `add`, `pin`, `power_settings_new`, `schedule`, `check`, `refresh`, `tune`, `expand_more`, `info`, `error`, `warning`, `check_circle`, `brightness_auto`, `light_mode`, `dark_mode`, `content_copy`; then `icon.component.ts`; run the spec green
- [x] 2.3 Add a `check-sources` rule, test first in `scripts/check-sources.test.mjs`, that fails on `material-symbols` class names and on `fonts.googleapis` / `fonts.gstatic` anywhere in `src/`
- [x] 2.4 Write the badge spec first (pill shape, optional `dot` hidden from assistive technology, tones `ok`, `warn`, `bad`, `neutral` with their token pairs), then change `badge.component.ts`
- [x] 2.5 Extend `button.component.spec.ts` first (variants `ghost` and `danger-outline`, `rounded-md`, token shadow on `primary`, the 40 px minimum kept), then change `button.component.ts`
- [x] 2.6 Write `filter-group.component.spec.ts` first (group labelled by the visible label, one `aria-pressed="true"`, check icon on the pressed option, `chips` and `segmented` appearances, emits the value on click), then create `filter-group.component.ts`
- [x] 2.7 Change `alert.component.ts` (icon per kind, 1 px border), `text-field.component.ts` (error icon before the message, live region unchanged), `dialog.component.ts` (`rounded-lg`, `shadow-card`) and `core/toast/toast-region.component.ts` (icon per kind, close icon, shadow token); update or add a spec per component
- [x] 2.8 Run `node scripts/check-core-drift.mjs --write` and list every changed file of `src/app/shared/ui` and `src/app/core` for the MAESTRA follow-up

## 3. Sidebar shell, drawer and theme button (design S1 to S10)

- [x] 3.1 Add `ThemeService.cycle()` with its tests first in `theme.service.spec.ts`: system → light → dark → system, stored as today, storage failure tolerated
- [x] 3.2 Add the i18n keys in `es-CL.json` and `en.json` (`shell.client`, `shell.theme.button` with `{current}` and `{next}`, `shell.theme.status`, `shell.menu.open`, `shell.menu.close`) and run `npm run check:i18n`
- [x] 3.3 Write `shell/sidebar.component.spec.ts` first: brand text, alias block as non-interactive text with `aria-hidden` initials, nav with exactly two links and `aria-current` on the active one, ES/EN `aria-pressed`, one `[data-theme-toggle]` whose name contains the current and next choice, the status region after a click, `data-action="sign-out"`; run red
- [x] 3.4 Create `shell/sidebar.component.ts` (brand, alias block with initials, nav, footer with language, theme and sign-out) and run its spec green
- [x] 3.5 Update `shell.page.spec.ts` first: at desktop width the sidebar column and `main#main`, no `header` top bar, no search; the menu button with `aria-expanded` and `aria-controls`; opening the drawer focuses "Cerrar menú"; Escape, the close button, a backdrop click and a `NavigationEnd` close it and return focus to the menu button; `overflow: hidden` on `<html>` while open; a `matchMedia` change to wide closes it; run red
- [x] 3.6 Rewrite `shell.page.html` and `shell.page.ts`: fixed column `hidden lg:flex w-64`, content `lg:pl-64`, narrow strip with menu button and brand (not sticky), modal `<dialog id="nav-drawer">` rendering the sidebar component; run the shell spec green
- [x] 3.7 Restyle the read-only note as an info alert at the top of `main`
- [x] 3.8 Apply the stored theme from the root component, not only from the sidebar: add the failing `app.spec.ts` case first (stored `light` sets `data-theme` with no shell rendered), then inject `ThemeService` in `App`; found by the e2e reload scenario

## 4. Stores screens

- [x] 4.1 Update `stores.page.spec.ts` first: chip group instead of `<select>` (filter by clicking "Cerrada"), visible caption, `ok` and `neutral` pills with dots, centred "Cargar más"; run red
- [x] 4.2 Change `stores.page.html` and `stores.page.ts` (`setFilter(value)` instead of the DOM event); run green
- [x] 4.3 Write the failing tests for the store detail: country name through `Intl.DisplayNames` with the code fallback, icon tiles for Código, Nombre, País, Creada, Actualizada and the closing time, no Estado in the card, pill next to the title, back link with icon
- [x] 4.4 Change `store-detail.page.html` and `store-detail.page.ts`; remove the "←" from `stores.backToList` and `fleet.backToFleet` in both locales; run green
- [x] 4.5 Update `store-create.page.spec.ts` for the back link and the action row, then change `store-create.page.html` (centred card, divider, right-aligned actions)

## 5. Terminals section and dialogs

- [x] 5.1 Update `terminals.section.spec.ts` first: segmented filter instead of `<select>`, count chip with and without `next_cursor` (design S17), green/amber/neutral pills, pending row with the clock line, no actions on a retired row, icon actions with names that include the code; run red
- [x] 5.2 Add the i18n keys `terminals.count` and `terminals.countMore` in both locales; change `terminals.section.html` and `terminals.section.ts`; run green
- [x] 5.3 Restyle `create-terminal.dialog.html` and `pin.dialog.html` after the Stitch dialogs, keeping the PIN warning as a warning alert; run `pin.dialog.spec.ts`

## 6. Fleet screens

- [x] 6.1 Update `fleet-dashboard.page.spec.ts` first: header row with the settings link, as-of time and refresh button with icons, expand icon following `aria-expanded`, status pill keeping the shape; run red
- [x] 6.2 Change `fleet-dashboard.page.html` (one card with dividers) and `fleet-node.card.html` (grid `sm:grid-cols-2 xl:grid-cols-4`); run green
- [x] 6.3 Update `fleet-settings.page.spec.ts` for the layout, then change `fleet-settings.page.html` (centred card, divider, right-aligned save, notes as alerts)

## 7. Unauthenticated screens

- [x] 7.1 Update `sign-in.page.spec.ts` first (app name above the title inside the card, notices with icons, assertive error region kept, no sidebar), then change `sign-in.page.html`
- [x] 7.2 Update `accept-invitation.page.spec.ts`, then change `accept-invitation.page.html` after "Crear contraseña"
- [x] 7.3 Change `core/config/config-error.page.html` to the centred card with an error icon; regenerate `core-manifest.sha256` with `--write`

## 8. Review and Update Existing Unit Tests (MANDATORY)

- [x] 8.1 Review every unit and script spec for assertions on the removed header, classes, the `<select>` filters, the three theme buttons and the "←" copy; update only those selectors, keep behaviour and text assertions
- [x] 8.2 Confirm `npm run lint` and `npm run check:i18n` pass with no new `eslint-disable`

## 9. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 9.1 Record that the change touches no database, API or migration; capture the row counts of `stores` and `terminals` in the local database (`npm run db:up` in `backend/`) before the run
- [x] 9.2 Run the targeted specs (shared/ui, shell, stores, terminals, fleet, auth), then `npm run verify` twice in `frontend/`, and `node --test docs/design/design-tokens.test.mjs` in `CC_SUIT_SPECS`; record counts, runtime and the bundle size against 0.2
- [x] 9.3 Re-check the row counts; restore if they changed
- [x] 9.4 Write `reports/YYYY-MM-DD-step-9-unit-test-and-db-verification.md` in this change folder with commands, totals, the database comparison and the "no database change" statement; mark 9 done only after the report exists

## 10. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 10.1 Start the backend (`npm run dev` in `backend/` with the env from `backend/.env.example`) and the built console
- [x] 10.2 With curl, sign in through the local issuer and call `GET /v1/stores?status=closed&limit=25` and `GET /v1/stores/{id}/terminals?status=retired`, confirming the status codes and shapes the new filters and the count chip rely on (`next_cursor`); no write endpoint is called, so no state to restore
- [x] 10.3 Record the commands and responses in `reports/YYYY-MM-DD-step-10-curl.md`

## 11. E2E Testing with Playwright (MANDATORY - AGENT MUST EXECUTE)

- [x] 11.1 Update `e2e/errors.spec.ts` and `e2e/session.spec.ts` to click the "Activa"/"Cerrada" chips instead of `selectOption`, and `e2e/main-flow.spec.ts` for the back-link name without "←"; check that `e2e/a11y.spec.ts`, `e2e/fleet.spec.ts` and `e2e/session.spec.ts` still find "Flota" in the desktop sidebar
- [x] 11.2 Rewrite `e2e/theme.spec.ts` for `[data-theme-toggle]`: cycle order, accessible name, stored choice after reload, axe in dark on every screen listed in the spec
- [x] 11.3 Add `e2e/layout.spec.ts`: at 1280 × 900 the sidebar, no top bar and the keyboard path; at 390 × 844 the menu button, drawer open with focus on "Cerrar menú", Tab wrap inside the drawer, Escape returns focus, navigation closes it, axe with the drawer open; at 320 × 640 no horizontal page scroll and the skip link to `main#main`
- [x] 11.4 Extend `e2e/a11y.spec.ts` to store create, fleet settings, accept-invitation and the config error screen in light
- [x] 11.5 Run `npm run e2e` (database up, Node 22); confirm every spec passes; clean or list the test rows left in the local database
- [x] 11.6 Take light and dark screenshots of every screen in design S19 with a temporary spec (1280 × 900, and 390 × 844 for the strip and the open drawer), save them to `reports/screenshots/<screen>-<theme>.png`, then delete the temporary spec
- [x] 11.7 Download the matching Stitch screenshots with the Stitch MCP (`download_file`, decoded with `jq`, not `curl`) into `reports/screenshots/stitch/`: the dark sidebar screens for dark, the light screens for the light bodies; compare each pair by eye and list every difference with keep or fix, marking the derived light sidebar as an assumption; fix the "fix" items in the task of their screen and re-capture

## 12. Update Technical Documentation (MANDATORY)

- [x] 12.1 Update `docs/frontend-standards.md` (section "CC Suite consoles — design tokens" or a new sibling "CC Suite consoles — layout"): sidebar shell at `lg`, drawer on narrow screens with its accessibility rules, no top bar unless a feature needs it, icon registry and the ban on icon fonts, elevation tokens, the Stitch-to-app radius mapping (`rounded-lg` → `rounded-md`, `rounded-xl` → `rounded-lg`), the single theme button
- [x] 12.2 Update the README of `CC_SUIT_TENANT_ADMIN/frontend` for the font asset and the new `check-sources` rule
- [x] 12.3 Write the MAESTRA follow-up note in the final report with the exact file list from 2.8 and 7.3 and the still-missing `design-tokens.css` copy
- [x] 12.4 Write `reports/YYYY-MM-DD-final-report.md`: result, decisions taken, the Stitch comparison table, bundle before and after, the assumption OQ-L5 and the open questions OQ-L6 to OQ-L9 with their answers or defaults
