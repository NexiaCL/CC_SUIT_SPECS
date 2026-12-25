## Why

After Run 7 every planned screen of the POS terminal (`CC_SUIT_POS`, `apps/terminal`) works, but each one uses the plain palette of the scaffold (`styles.css`: `brand-700`, `ink`, `line`, `bad` and the Tailwind defaults `bg-white`, `bg-black/40`). There is no dark theme, the font is the browser default, icons are Unicode glyphs, and one class (`text-ink-muted`, 8 uses) is not defined at all, so Tailwind v4 drops it with no error. The consoles already use the shared Stitch tokens (`CC_SUIT_SPECS/docs/design/design-tokens.css`, changes `tenantadmin-stitch-design-tokens` and `tenantadmin-stitch-layout`). The user decided on 2026-12-24 to apply the visual redesign to every built terminal screen now that the functions are in place.

## What Changes

- The terminal keeps a byte-identical copy of the canonical token file and its sha256, checked by a new `scripts/check-design-tokens.mjs` (pattern of TENANT_ADMIN, adapted to the POS layout) that runs in `verify:fast`.
- `styles.css` maps the Tailwind colour, type and shadow utilities to the token roles (`@theme inline`), self-hosts Inter (same 48 KB file as TENANT_ADMIN) and follows `prefers-color-scheme` for the dark theme.
- During the migration the old palette names stay as aliases onto the new roles, so no screen loses its colours while the lanes run. The last task removes the aliases.
- `shared/ui` gets the primitives every screen reuses (button, dialog frame, status chip, badge, icon, loading, error panel), and `core` restyles the shell (status bar, navigation menu).
- Every built screen is restyled with the same visual system: checkout with the customer zone and the idle screen, tender and receipt, till, returns, reports and the supervisor attention list, sync status and quarantine, operator login and lock, approval dialog, enrolment, the status chips and all dialogs.
- New static tests: no colour utility outside the registered token roles and no colour literal, a font-size floor, `motion-reduce` on every animation, focus-visible styling on every interactive primitive, and contrast computed from the token file for the terminal's own pairs, including 7:1 in the customer zone in both themes.
- No behaviour change: routes, key map, focus order, live regions, strings, permissions, receipts (ESC/POS bytes) and the customer-view allow-list stay as they are. Tests that assert behaviour are not edited. Tests that assert a presentation detail this change replaces (a class name, a palette hex value, a glyph) are updated, and each edit is listed in the report.

## Capabilities

### New Capabilities
- `terminal-design-tokens`: the token copy and its drift check, the Tailwind mapping, the light and dark themes, the self-hosted font, the colour lint and the contrast tests of the terminal.
- `terminal-visual-system`: the shared primitives and the shell, with the accessibility floor (contrast, focus, font size, touch target, reduced motion), icons, dialogs and component states.
- `terminal-screen-restyle`: the restyle of each built screen on the visual system, with no behaviour change, and the customer-zone floors in both themes.

### Modified Capabilities
- None. The canonical token file and its main spec `frontend-design-tokens` are not changed. The legibility spec of `pos-terminal-customer-facing-till` is not archived yet, so this change adds its dark-theme requirement as a new requirement and does not modify that spec.

## Impact

- Repo `CC_SUIT_POS`, agent `cc-pos-agent`, base `qa` after `feature/pos-terminal-customer-facing-till` is merged into it.
- Files: `apps/terminal/src/styles.css`, new `apps/terminal/src/design-tokens.css` and `apps/terminal/design-tokens.sha256`, `apps/terminal/public/fonts/`, `apps/terminal/src/app/{core,shared/ui}/**`, the templates under `apps/terminal/src/app/features/**`, `scripts/check-design-tokens.mjs`, `package.json` (`check:design-tokens` in `verify:fast`), `tests/scripts/`, `docs/terminal-ui-kit.md`.
- No API, data, contract, store, sync, i18n key or dependency change. Ionic is not adopted for these screens: no production screen renders an `ion-*` element today.
- Bundle: the initial CSS grows by the token file and the new utilities (measured before and after, must stay under the 500 kB warning of `angular.json`); the font is a separate 48 KB asset, outside the initial budget, shipped inside the app so it works offline.
- Lanes: one foundation lane (0A), then up to four screen lanes in parallel (L7, L8, L9, L15) on the existing `ownership.json`, then a closing task in 0A.
