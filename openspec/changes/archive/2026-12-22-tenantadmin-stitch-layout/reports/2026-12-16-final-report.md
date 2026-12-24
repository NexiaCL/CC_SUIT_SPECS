# Final report - tenantadmin-stitch-layout

2026-12-16, branch `feature/tenantadmin-stitch-layout` in `CC_SUIT_SPECS` and `CC_SUIT_TENANT_ADMIN`. Nothing is committed.

## Result

The TENANT_ADMIN console now follows the Stitch layout: fixed sidebar from 1024 px, modal drawer below it, no top bar,
one theme button (system, light, dark), chips and a segmented control instead of `<select>`, pill statuses, icon tiles
in the store detail, one-card fleet list, centred cards on the screens without session. Verified with 317 unit tests,
`npm run verify` (twice, then again after the last edit), 47 script tests, 8 token contract tests and 39 e2e tests
(including the new `layout.spec.ts` and axe in light and dark, with the drawer open). Reports of steps 9 and 10 sit next to
this file. The local database was reset after the e2e run (0 rows in `store` and `terminal`).

## Decisions taken

- Defaults approved by the user: no global search, no client switcher, no environment badge.
- **OQ-L5 (assumption):** the light sidebar is derived from the tokens; Stitch only drew the dark sidebar. Please look at
  the light captures (`reports/screenshots/*-light.png`).
- OQ-L6 to OQ-L8 (search, switcher, badge) stay out, as the table "Stitch elements left out" in `design.md` says.
- OQ-L9: terminals count chip shows loaded rows, with "+" while `next_cursor` exists (S17).
- Found by the e2e run and added to the spec first (scenario "Choice applies on the screens without the sidebar", task
  3.8): the stored theme was applied only once the sidebar existed, so the sign-in page ignored it after a reload. `App`
  now creates `ThemeService`.

## Stitch comparison (task 11.7)

Stitch captures in `reports/screenshots/stitch/` (dark Sucursales, dark Flota, light Sucursales, light Detalle). Ours in
`reports/screenshots/<screen>-<theme>.png`. Every screen was captured in both themes at 1280 x 900, plus the strip and
the open drawer at 390 x 844.

| Screen | Difference | Decision |
|---|---|---|
| All sidebar screens | Stitch has search with ⌘K, client switcher and "Producción" badge | Keep out (defaults) |
| Sidebar footer | Ours adds the theme button row between language and sign-out | Keep (user asked for the single button) |
| Sucursales | Header row, chips, table card, centred "Cargar más": match | Keep |
| Detalle | Stitch lists Estado inside the card and "5 registrados"; ours has the pill next to the title and "N en la lista" | Keep (S17; no total in the API) |
| Detalle | Row actions are icon-only in ours, text plus icon in Stitch | Keep: names carry the terminal code; revisit if users miss the words |
| Detalle | Stitch subtitle has a location icon and the country | Keep: country is in the card |
| Flota | Stitch shows a price pill per row and "Equipos de la sucursal" heading with the warning chip | Keep (the reason lines already carry it) |
| Flota | "Último contacto:" ran into its value in the node card | Fixed (spacing) |
| Light sidebar | Not drawn in Stitch | Assumption OQ-L5 |
| Screens without a Stitch capture in this check | Dialogs, create, settings, sign-in, invitation, config error | Compared with the design description only; captures exist for your review |

Honest limit: only four Stitch screenshots were downloaded and compared by eye; the dialogs and the screens without
session were not compared one by one.

## Bundle and tests

Initial bundle gzip: 99.5 kB at the start, 100.1 kB after the font rule, 108.7 kB now (budget 500 kB). Unit tests 250 to
317.

## Observations outside the scope

- `RequestState`: a response still in flight when the filter changes can replace the result of the new request (stale
  response). It showed up as a flaky e2e step, which now waits for the first list. Not changed because `core` is in the
  MAESTRA drift set; worth its own change.
- For `ThemeService.cycle()` and `next` the test and the code were written together, without a separate red run.

## MAESTRA follow-up

Files to copy into `CC_SUIT_MAESTRA` (core-drift set of TENANT_ADMIN, manifest regenerated):
`src/app/shared/ui/icon.component.ts`, `icons.ts`, `filter-group.component.ts` (new); `badge`, `button`, `alert`,
`dialog`, `text-field` components; `src/app/core/toast/toast-region.component.ts`;
`src/app/core/config/config-error.page.html` (and its new spec) and `core-manifest.sha256`. Not in the set: `shell/`.
MAESTRA still lacks `design-tokens.css` from the tokens change, the Inter font files and the `check-sources` rules.
`check-core-drift` still looks for `web/` (OQ-D3).

## Still open elsewhere

Archive of `tenantadmin-stitch-design-tokens` (the layout spec delta depends on it), its tasks 6.1 and 7.2, and the
tenant user-management proposal.
