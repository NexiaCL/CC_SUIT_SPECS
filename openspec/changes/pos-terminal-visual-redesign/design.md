## Context

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), `apps/terminal`: Angular 21 standalone, signals, Tailwind v4, Vitest via `ng test` in jsdom, Capacitor 8 for Android. State read on 2026-12-24 from `qa` (`382092f`, Run 7 merged) and `feature/pos-terminal-customer-facing-till` (CFT). Update 2026-12-24 (Run 9): `qa` is now `ee43105` and already contains CFT, including its OQ-V4 half: `app.ts` hides the shell bar and menu on `/checkout*` and `checkout-page.component.ts` mounts `<app-status-bar />` and `<app-nav-menu />` inside the cashier zone, tested by `app.spec.ts` and `checkout-page.customer.spec.ts`. R0 therefore only restyles them.

What the code has today:
- `src/styles.css` declares 11 colours in `@theme` (`brand-700`, `brand-800`, `ink`, `ink-soft`, `surface` `#ffffff`, `surface-alt`, `line`, `ok`, `warn`, `bad`, `idle`) and keeps the Tailwind default palette. Templates use `border-line` (46), `text-bad` and `border-bad` (44), `bg-white` (18), `bg-black/40` (12, the dialog scrims), `text-ink*` and `bg-surface-alt`. `text-ink-muted` (8 uses) and `hover:bg-red-950` name no theme colour or a default one. Tailwind v4 drops an unknown utility without an error, so `text-ink-muted` renders in the inherited colour today.
- No dark theme, no font (browser default), one `text-xs`, many `text-sm`, button height 40 px (`min-h-10`), one animation (`animate-spin` in `ui-loading`) with no reduced-motion variant.
- Icons are Unicode glyphs in `aria-hidden` spans next to a text: `✓ ! ✕ …` (replica slot, sync chip and page, reports), `● ◐ ◑ ○ ◒` (connectivity chip), `○ ● !` (tills report). `replica-status-slot.component.spec.ts` asserts the glyphs.
- No production template renders an `ion-*` element. Ionic is a dependency (kit decision `docs/terminal-ui-kit.md`) used only by `shared/ui/ion-button.spec.ts`.
- `shared/ui` has `button` (copied from TENANT_ADMIN before its restyle), `error-panel`, `loading`, `not-found`. `core` has the shell (`app.ts`: status bar, nav menu, `main`), `status-bar`, `nav-menu`, `status-slot-host`.
- 11 dialogs are hand-built `fixed inset-0 bg-black/40` overlays with `uiTrapFocus`. CFT D8 makes the checkout dialogs `absolute inset-0` inside the cashier zone.
- CFT's legibility spec (`customer-zone.component.spec.ts`) reads `styles.css` with a regex for `--color-ink|ink-soft|surface` and tests 7:1 in the light theme only (CFT OQ-CF5 left dark for later).
- Budgets (`angular.json`): initial 500 kB warning and 1 MB error, any component style 4 kB warning. No component uses `styles:`.
- CSP of `index.html`: `font-src 'self'`, `style-src 'self' 'unsafe-inline'`. The user has an uncommitted CSP edit of `index.html` in the main checkout; it is not part of this change.

Inputs: `PRODUCT.md` (two readers at the till, offline is normal, consoles favour consistency), `docs/design/design-tokens.css` and its test (Stitch light and dark roles, success, warning and neutral additions, Inter, radii, spacing, shadows, type scale), the TENANT_ADMIN precedent (`check-design-tokens.mjs`, `@theme inline`, self-hosted `inter-latin-wght-normal.woff2` of 48,368 bytes), the impeccable skill (Operate mode, craft floor), and CFT (cashier zone and shopper zone, 1 to 2 m legibility floor, no operator data in the customer zone). The Stitch POS mocks (`stitch/pos-vista-supermercado.html`, `pos-vista-moderna.html`) were read as layout reference.

Ownership (`ownership.json`, pinned by `tests/ownership/ownership.test.ts` at 12 lanes): lane 0A owns `apps/terminal/**`, `scripts/**`, `docs/**`, `tests/**` and the root files and is exempt from the forbidden list; L1 owns `features/enrolment`, L2 `features/replica-status`, L7 `features/checkout`, L8 `features/{till,tender,receipt,returns}`, L9 `features/{sync-status,operator-login,fleet-heartbeat}`, L15 `features/{reports,supervisor}`. `scripts/**`, `package.json` and `docs/**` are forbidden for every lane except 0A and the orchestrator. No lane owns the `nav` or `customer` keys of the catalogues.

## Goals / Non-Goals

**Goals:**
- One visual system for every built screen, from the shared token file, in light and dark.
- The accessibility floor holds on every screen: AA contrast from the tokens, 7:1 in the customer zone in both themes, visible focus, a font-size floor, 48 px targets, reduced motion, never colour alone.
- Tests that fail when a screen goes back to a hard-coded colour, an unregistered utility, a size under the floor or an animation without a reduced-motion fallback.
- Lanes that run in parallel after one foundation lane, inside the existing ownership.

**Non-Goals:**
- Any behaviour change: routes, guards, key map, focus order, live regions, permissions, strings, the customer-view allow-list, the receipt model and its ESC/POS bytes (the golden files stay untouched), the operation queue.
- New screens. The `supervisor/signing`, `supervisor/register` and signing-slot screens that `features/supervisor/README.md` defers to "the design rework" are new behaviour and get their own change.
- Editing the canonical token file or the consoles.
- Adopting Ionic components, a second monitor, a theme toggle (see OQ-V1), the store logo upload (`tenantadmin-store-logo`), new i18n keys.
- A pixel-perfect copy of the Stitch POS mocks.

## Decisions

### D1. Visual direction: Operate mode, restrained, the till scene decides

The terminal is an Operate surface (impeccable): the tool disappears into the task, and familiarity is a feature. The physical scene is a bright supermarket, the cashier at arm's length using the scanner and keys, the shopper 1 to 2 m away.
- **Colour.** Restrained. The `surface` of the token file is the page. `surface-container-lowest` is the working area (cart, forms, tables). `surface-container-low` is the second neutral layer for the shell bars and the cashier toolbar. `primary` is used only for the primary action, the current selection and focus. Status roles (`success`, `warning`, `error`, `neutral`, each with its container) are used only for state. Dividers use `outline-variant`. A control boundary uses `outline` (4.28:1 light, 5.85:1 dark) because `outline-variant` is 1.6:1 and cannot be the only edge of an input.
- **Type.** Inter alone, fixed rem sizes, `tabular-nums` on every amount and quantity. Headings use the token roles `headline-md` (page) and `headline-sm` (section), body text is 16 px.
- **Shape and depth.** `radius-md` for controls, `radius-lg` for panels and dialogs, `shadow-card` and `shadow-drawer` only. No nested cards, no gradients, no glass, no bar down one side of a box, no eyebrow labels.
- **Stitch POS mocks** are a layout reference only (cart table, totals block, command bar with key caps). Their Manrope and Hanken Grotesk fonts, Material Symbols, Google Fonts and Tailwind CDN links, glass panels and gradients are rejected: they break offline use and `font-src 'self'`, and they are on the craft-floor refusal list.
- **Light or dark.** Light is the default because of the store lighting. Dark follows `prefers-color-scheme` as the user asked (D4).

Alternative considered: a dark-first till (common in retail kiosks). Rejected: the craft floor says to pick by the use scene, and the scene is a bright store.

### D2. Token copy and drift check

`apps/terminal/src/design-tokens.css` is a byte-identical copy of `CC_SUIT_SPECS/docs/design/design-tokens.css`, and `apps/terminal/design-tokens.sha256` records its hash. `scripts/check-design-tokens.mjs` follows the TENANT_ADMIN script (`checkTokens`, `writeHash`, `checkRegistration`, `--write`) with one change: the canonical file is found by walking up the parent folders of the repository root until `CC_SUIT_SPECS/docs/design/design-tokens.css` exists. Fixed candidates cannot work, because `CC_SUIT_SPECS` is 1 level up in a plain checkout, 3 levels up in `.factory-worktrees/027-L9/CC_SUIT_POS` and 4 in `.factory-worktrees/par7/rep/CC_SUIT_POS`. When it is not found, only the recorded hash is checked and a warning is printed, as in TENANT_ADMIN. `package.json` gets `check:design-tokens`, called by `verify:fast`. The test is `tests/terminal/check-design-tokens.test.ts`, next to `check-i18n.test.ts`. Only lane 0A may do this (`scripts/**`, `package.json`).

Alternative considered: reuse the TENANT_ADMIN script byte for byte. Rejected: its two fixed candidate paths are wrong for this layout.

### D3. The canonical file stays unchanged; terminal-only values live in `styles.css`

Any edit of the canonical file forces a re-copy in TENANT_ADMIN, whose check compares byte for byte. The terminal's own values go into `apps/terminal/src/styles.css`, built only from token variables:
- `--color-scrim: color-mix(in srgb, var(--color-shadow) 40%, transparent)` for the dialog backdrop (replaces `bg-black/40`).
- No new size tokens: the customer-zone floors of CFT D6 use Tailwind's rem sizes (`text-xl` to `text-7xl`), which this change keeps.

The terminal's contrast pairs are tested in the terminal (D8), not added to the canonical test.

### D4. Tailwind mapping and themes

`styles.css` imports `tailwindcss` and `./design-tokens.css`, then declares `@theme inline` with `--color-*: initial` and every colour role of the token file, the shadow tokens, the shadow colour and the type roles, as TENANT_ADMIN does. `inline` makes each utility read the custom property at run time, so the dark blocks of the token file switch the whole terminal. `color-scheme` from the token file makes the native controls, the caret and the scrollbars follow the theme. Light is the default and dark follows `prefers-color-scheme`. The token file also honours `data-theme` on `<html>`, but the terminal sets none (OQ-V1). The Android shell's activity theme must be a DayNight theme for the WebView to report dark. The activity uses `AppTheme.NoActionBar` (DayNight) and the base `AppTheme` is `Light`, so a task checks the activity in the manifest.

### D5. Migration with temporary aliases, then removal

`--color-*: initial` removes the Tailwind default palette, so `bg-white` and `bg-black/40` would disappear at once, and the old names (`ink`, `line`, `bad` and the rest) would stop working on every screen not yet migrated. That loss would be silent, because Tailwind v4 drops unknown utilities without an error. The foundation therefore declares the old names as aliases onto the new roles in `@theme inline`:

| Old | New role |
|---|---|
| `white` | `surface-container-lowest` |
| `surface` | no alias: it is a token role, so `bg-surface` moves from `#ffffff` to the token `surface` at once (`#f8f9ff` light) |
| `surface-alt` | `surface-container-low` |
| `ink` | `on-surface` |
| `ink-soft`, `ink-muted`, `idle` | `on-surface-variant` |
| `line` | `outline` (control edges; dividers move to `outline-variant` during the screen lane) |
| `brand-700`, `brand-800` | `primary` |
| `ok`, `warn`, `bad` | `success`, `warning`, `error` |
| `black` | `shadow` (so `bg-black/40` stays about 40 %; aliasing to `scrim`, already 40 %, would mix twice to about 16 %) |
| `red-950` | `on-error-container` |

From the first merge every screen renders from the token roles in both themes. Each screen lane then replaces the old names in its folders. The closing task (group 8) removes the aliases.

Alternative considered: remove the old names at once, as TENANT_ADMIN did. Rejected: TENANT_ADMIN migrated in one lane. Here four lanes run in parallel, and a removal in the foundation would blank every screen that is not yet done.

### D6. Static design lint, parallel-safe

Jsdom does not load Tailwind, so no unit test can read a computed colour or size. The lint reads sources instead. `shared/ui/design-lint.ts` exports pure functions over a source text and the set of registered roles (parsed from the `@theme inline` block of `styles.css`):
- `colourViolations`: a hex, `rgb()` or `hsl()` literal, or an arbitrary colour value (`bg-[#..]`), anywhere outside `design-tokens.css` and the `@theme` block; a named CSS colour (`white`, `red`) only inside a CSS value (a rule of `styles.css` or a `[style.*]` binding), never inside a utility name; and any colour utility (`bg-`, `text-`, `border-`, `ring-`, `outline-`, `divide-`, `fill-`, `stroke-`, `placeholder-`, `caret-`, `accent-`, `decoration-`, with variants and `/opacity`) whose name is not a registered role. Size, alignment and width suffixes (`text-sm`, `text-right`, `border-2`, `border-b`) and the keywords `transparent`, `current` and `inherit` (`border-t-transparent` of the spinner, `currentColor` of the icons) are recognised and allowed. This catches an undefined name such as `ink-muted`, which a deny-list of old names would miss.
- `fontFloorViolations`: `text-xs`, `text-label-sm`, `text-label-md`, `text-body-sm`, and an arbitrary `text-[..]` size under 14 px.
- `legacyViolations`: any alias name of D5.
- `focusViolations`: `outline-none` or `focus:outline-none` without a `focus-visible:` replacement in the same class list.

`src/design-system.spec.ts` (0A) runs `colourViolations`, `fontFloorViolations` and `focusViolations` over every non-spec `.ts` file under `src/app` and over `styles.css`. Aliases count as registered until group 8. Each screen lane adds a spec in its own folder (for example `features/till/till.design.spec.ts`) that asserts `legacyViolations` is empty for its folders. These are new files, so parallel lanes never edit the same line. Group 8 removes the aliases, makes the global spec assert `legacyViolations` too, and deletes only the alias-only tests of the per-folder specs (the `it.each(sources)` blocks the global spec now covers). The folder specs stay for the checks the global spec does not make (recipes, chips, no `fixed` in checkout, icons, right-aligned numbers). Build note R5: deleting whole files would have lost those structural checks.

Alternative considered: one allow-list of migrated folders in the global spec. Rejected: four lanes deleting adjacent lines of one file conflict at merge.

### D7. Shared primitives and global base rules

In `shared/ui` (0A):
- `button`: variants `primary`, `secondary`, `danger`, and a `quiet` variant for toolbar commands, on token roles. Height and width at least 48 px (`min-h-12 min-w-12`). States: hover, active, disabled and busy (`aria-busy`, unchanged). The `variant`, `busy` and `disabled` inputs keep their names and meaning.
- `status-chip` (new): icon, text and tone (`neutral`, `success`, `warning`, `error`, `info`) on the container role pairs, which the canonical test covers. Never colour alone. The slots and report rows use it.
- `icon` (new, per OQ-V2): an inline SVG set authored in one stroke and weight, `aria-hidden="true"`, `currentColor`. No icon font, no library, no network. The names are a typed union. The set covers every glyph the terminal uses today, and it is named by shape where the glyph carries no fixed meaning, so no state is reinterpreted. Screen lanes cannot add icons (`shared/ui` is 0A), so R0 builds the whole set:

| Glyph | Used in (state) | Icon |
|---|---|---|
| `✓` | replica `FRESH`, sync `OK`, sync report `OK`, tills report `CONFIRMED` | `check` |
| `!` | status-slot failure marker (`core/status-slot-host`), replica `WARN`, sync `BEHIND`, sync report `WARN`, tills report other state and unconfirmed, attention `MEDIUM` | `warning` |
| `✕` | replica `BLOCK`, sync `BLOCKED`, sync report `ERROR`, connectivity `S5`, attention `HIGH` | `error` |
| `…` | replica `NEVER_SYNCED`, sync chip with no state yet | `pending` |
| `↑` | sync `UPDATE_REQUIRED` | `arrow-up` |
| `i` | attention `INFO` | `info` |
| `●` | connectivity `S0`, tills report `CLOSED` | `circle-filled` |
| `○` | connectivity `S3`, tills report `OPEN` | `circle-empty` |
| `◐` `◑` `◒` | connectivity `S1`, `S2`, `S4` | `circle-half-left`, `circle-half-right`, `circle-half-bottom` |
- `loading`, `error-panel`, `not-found`: restyled on the roles. The spinner gets a static form under reduced motion and keeps its text.

In `styles.css`:
- Global `:focus-visible` outline: 3 px `primary` with a 2 px offset (9.2:1 light, 12.4:1 dark on `surface`). Native links of the nav menu get it with no per-component class.
- `@media (prefers-reduced-motion: reduce)`: animation and transition durations set to near zero and `animation-iteration-count: 1`. Without the count, an infinite animation at near-zero duration would strobe, which is a flashing hazard. One rule instead of a variant on each class.
- `@utility` recipes: `dialog-scrim`, `dialog-panel`, `field` (input on `surface-container-lowest`, `outline` edge, `on-surface` text, 48 px height), `panel`, `kbd` (key caps of the command bar) and `data-table` (dense tables of the reports, sync and quarantine screens: body on `surface-container-lowest`, header on `surface-container-low`, `outline-variant` dividers, `tabular-nums`). The same component looks the same on every screen, and the recipe lives in one place.
- `@font-face` Inter from `/fonts/inter-latin-wght-normal.woff2`, the same 48,368-byte file as TENANT_ADMIN, `font-display: swap`, falling back to `system-ui`. `apps/terminal/public/fonts/` is shipped in the build and in the Android assets, so the font works offline and needs no CSP change.

The `dialog-scrim` and `dialog-panel` recipes carry colour, radius, shadow and padding only: no `position` and no `inset`, so each component keeps its own `fixed` or `absolute` and the static "no `fixed` in checkout" test still sees it. Dialogs keep their DOM, their `uiTrapFocus` directive and their positioning. Checkout dialogs stay `absolute inset-0` in the cashier zone (CFT D8); the others stay `fixed`. Only their classes change, to `dialog-scrim` and `dialog-panel`.

Alternative considered: a `ui-dialog` component wrapping every dialog. Rejected: it changes the DOM that the focus-trap and dialog specs assert, which is a behaviour risk for a visual change.

### D8. Contrast from the tokens, terminal pairs

`shared/ui/contrast.ts` parses `design-tokens.css` (light block, system dark block) and computes the WCAG ratio. It is the helper of CFT's spec, moved into `shared/ui` so specs share it. `src/design-contrast.spec.ts` (0A) asserts in both themes:
- every pair the terminal uses: `on-surface` and `on-surface-variant` on `surface`, `surface-container-lowest`, `surface-container-low` and `surface-container`; `primary` on the same; each `on-X-container` on `X-container` for the chip tones; `on-primary` on `primary`; `on-error` on `error`: 4.5 or more;
- `outline` on `surface` and `surface-container-lowest`, and `primary` (focus ring) on every surface: 3 or more;
- the customer zone's allowed roles (`on-surface`, `on-surface-variant`, `primary` on `surface`, `surface-container-lowest`, `surface-container`): 7 or more. Today these range from 8.0:1 to 17.2:1. The light status roles are 5.5 to 6.5:1, so the customer zone must not use them for text. The checkout lane's spec asserts that the customer-zone sources name only the allowed roles.

### D9. Test-edit policy

All existing tests keep passing. A lane may edit an existing test only when the test asserts a presentation detail that this change replaces: a class name, a palette value read from `styles.css`, or a glyph character. The new assertion must be at least as strong. A glyph `✓` becomes `data-icon="check"`, and the text next to it is still asserted. Each such edit is listed in the lane report with the file, the old and new assertion, and the reason. A test that asserts behaviour, the key map, focus, live regions, the ESC/POS goldens, i18n parity, the customer-view allow-list or the CFT dependency scan is never edited. If one fails, the restyle changed behaviour and is wrong.

### D10. Lane plan

| Lane | Ownership | Scope | Starts |
|---|---|---|---|
| R0 foundation | 0A | token copy, sha, `check-design-tokens`, `package.json`, `styles.css` (theme, aliases, base rules, recipes, font), `shared/ui` (button, status-chip, icon, loading, error-panel, not-found, design-lint, contrast), `core` (shell, status bar, nav menu, slot host), the status-bar move into the checkout cashier zone if OQ-V4 is "yes", the rewrite of CFT's contrast test onto the token copy, the global specs, and the two small feature folders `enrolment` (L1) and `replica-status` (L2) | first, after CFT is merged into the base |
| R1 checkout | L7 | `features/checkout`: sale screen, cart grid, totals, scan input, blocked banner, command bar, search, quantity editor, discount, suspend, recall, confirm and draft-recovery dialogs, customer zone, idle screen | after R0 is merged |
| R2 money | L8 | `features/{till,tender,receipt,returns}`: till open, page, summary, close wizard, movement dialog; pay screen and manual payment dialog; receipt page; returns find, select, review, refund | after R0 |
| R3 session and sync | L9 | `features/{operator-login,sync-status,fleet-heartbeat}`: sign-in, lock, approval dialog; sync page, quarantine view, sync chip; connectivity chip | after R0 |
| R4 reports | L15 | `features/{reports,supervisor}`: reports nav, tills, variance, sync report, denied view; attention list | after R0 |
| R5 closing | 0A | remove aliases, strict global lint, bundle measure, docs, final gate (group 8) | after R1 to R4 are merged |

`enrolment` and `replica-status` go in R0 because a screen lane that touched L9, L1 and L2 paths could not pass a single `check-lane-ownership.mjs` run. Both folders are small (26 and 4 class lists), and the enrolment page is the first screen the shell shows. `ownership.json` is not changed. Each lane runs `check-lane-ownership.mjs <lane> --base <R0 merge>` and gets the result exit 0. A lane that needs a string adds none (non-goal). If one is unavoidable, it goes in the lane's own namespace and the lane names it in its handoff.

### D11. Bundle budget

Task 0 records the sizes from `npm run terminal:build`: initial total, the styles file, and the largest lazy chunk. Group 8 records them again. The gate:
- no new budget warning;
- the initial-budget warning already exists before this change (baseline of Run 9 on `ee43105`: initial total 717.07 kB, styles 17.39 kB, main 122.87 kB, largest lazy chunk `checkout-page-component` 52.12 kB, 830 tests in 96 files). The gate is no new warning and the delta against those numbers is recorded; bringing the total under 500 kB is out of scope;
- no component gets a `styles:` block (the 4 kB budget stays unused).

The styles file grows by the token file (about 7 kB raw before minification) and the utilities used. The JS grows only by the icon set and `status-chip`. The font is a separate 48 kB asset, outside the initial budget, and the report states it. If the initial total grows by more than the styles file and the icon set can explain, the lane stops and the report names the cause.

## Risks / Trade-offs

- [Visuals cannot be checked by a test in jsdom, and the Playwright run is blocked] → the static lint, the token contrast spec and the floor tests cover what code can prove. The E2E group lists the screenshots and measurements to take when an enrolment code and an operator PIN are available. Until then, rendered contrast, layout at 1024 x 768 and 1366 x 768, dark rendering, focus visibility, reduced motion and the 2 m reading are unverified, and the report says so.
- [48 px buttons and 16 px body take more room at 1024 x 768] → the checkout keeps the stacked layout of CFT under 1024 px. The floor specs and the existing page specs that check the visible regions catch a missing element. The real-screen check waits for the E2E run.
- [The alias `line` → `outline` makes dividers heavier until the screen lane moves them to `outline-variant`] → accepted for the interval between R0 and R1 to R4. The closing task removes every alias.
- [The OS dark setting on an Android till flips the till to dark] → that is the requested behaviour. OQ-V1 covers a per-terminal override.
- [Glyph to SVG changes the assertions of a few specs] → D9 policy, listed in the reports. If OQ-V2 is answered "keep glyphs", no spec changes for icons.
- [CFT not merged before R1] → task 0.1 makes it a precondition. R1 would otherwise restyle a page that CFT restructures.
- [A screen lane drifts into behaviour] → D9: behaviour tests are never edited, and the mutation spot checks of each lane include a "behaviour unchanged" probe.

## Migration Plan

1. Merge CFT into the base. R0 lays the tokens, aliases, base rules, primitives, shell, enrolment and replica status, then merges.
2. R1 to R4 run in parallel worktrees from the R0 merge, each in its own folders, and merge in any order.
3. R5 removes the aliases, tightens the lint, measures the bundle and updates the docs.
4. Rollback is a revert of the merge commits. No data, store, API or contract is touched, and the web build keeps its store in memory.

## Open Questions

- **OQ-V1. Theme control.** Follow `prefers-color-scheme` only, or also add a manual toggle or a per-terminal setting? **Recommendation:** system setting only for now. A till is a shared kiosk, a toggle on the cashier screen is one more thing to press by mistake, and `data-theme` is already supported by the token file for a later `TerminalConfig` setting. **Decided 2026-12-24 (user, "yes to all"): system theme only, no toggle.**
- **OQ-V2. Icons.** Replace the Unicode glyphs (`✓ ! ✕ … ● ◐ ◑ ○ ◒`) with an inline SVG set in `shared/ui`, accepting the D9 edits of the specs that assert glyphs? Or keep the glyphs? **Recommendation:** replace them. Glyphs render differently on each Android font, and impeccable's craft floor refuses them. The set is 11 authored icons (the D7 table) with no dependency. Default if unanswered: replace. **Decided 2026-12-24 (user, "yes to all"): replace the glyphs with 11 inline SVGs (the D7 table).**
- **OQ-V7. Test-edit policy (D9).** The brief says all existing tests keep passing. D9 allows edits to tests that assert a presentation detail (class, palette value, glyph), with an assertion at least as strong and each edit listed in the report. At least one edit is needed even if OQ-V2 keeps the glyphs: CFT's legibility spec reads `--color-ink` hex values from `styles.css`, which this change replaces (task 2.4). **Recommendation:** accept D9. Behaviour tests stay untouched, and the edits are listed. **Decided 2026-12-24 (user, "yes to all"): D9 accepted; every edit listed in the handoff and the report.**
- **OQ-V3. Font-size floor on the cashier side.** **Recommendation:** 14 px minimum for secondary labels and key caps, 16 px for body text. The customer-zone floors of CFT D6 (total 4 rem, last line 2 rem, rows 1.25 rem) stay as they are, as placeholders to measure at the first real run. **Decided 2026-12-24 (user, "yes to all"): 14 px minimum and 16 px body on the cashier side.**
- **OQ-V4. Status bar on the checkout screen.** The shell renders the status bar across the top of every page, so on the sale screen it sits above the customer zone too. The shopper can then read the offline and replica chips, which CFT D4 meant to keep on the cashier side. Should the shell status bar be hidden on `/checkout` (as the nav menu already does on its focus routes) and `<app-status-bar />` mounted inside the cashier zone instead? **Recommendation:** yes, with R0 doing both halves in one merge. 0A owns the checkout page, and R1 then only styles the bar. Split across R0 and R1, the cashier would see no offline or price-age chip between the two merges, which would be a behaviour regression. It is a layout move with no change to the chips, and it completes CFT D4. Default if unanswered: leave the bar where it is and record it as a CFT follow-up. **Decided 2026-12-24 (user, "yes to all"): yes: the status bar moves into the cashier zone, R0 does both halves.**
- **OQ-V5. Canonical token additions.** Should the scrim or any terminal value go into the canonical file? **Recommendation:** no. Keep them in the terminal's `styles.css` (D3) so the consoles do not have to re-copy. **Decided 2026-12-24 (user, "yes to all"): no terminal values in the shared token file.**
- **OQ-V6. Ionic components.** Restyle with Ionic components (`ion-item`, `ion-modal`)? **Recommendation:** no. No screen uses them, and adopting them now would change the DOM and focus behaviour. The kit decision line stays `ionic-adopted` for a later need. **Decided 2026-12-24 (user, "yes to all"): no Ionic components in the restyle.**
