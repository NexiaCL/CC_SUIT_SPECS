## Context

The three consoles (`CC_SUIT_TENANT_ADMIN`, `CC_SUIT_ADMIN`, `CC_SUIT_MAESTRA`) are Angular 21 standalone apps with Tailwind v4. Each has a `frontend/src/styles.css` of 16 to 40 lines with its own `@theme` block (brand blue `#1d4ed8`, grey ink and surface values, status colours). None has dark mode. TENANT_ADMIN templates use about 29 distinct colour utility patterns (`border-line` 28 times, `bg-white` 24, `bg-surface-alt` 9, `text-brand-700` 6, plus status classes such as `bg-red-50` and `bg-amber-50`).

The approved visual direction is the Stitch project `8184313551218293133`, which holds two design systems:

| Design system | Mode | Primary | Container primary | Background | Notes |
|---|---|---|---|---|---|
| "Consola de administración" (`assets/4355503f12424abaa90f7972035e8191`) | Light | `#003ba7` | `#2554c7` | `#f8f9ff` | Inter, Material-style colour roles |
| "Consola Operativa Oscura" (`assets/4f7f019d3b544eb283cfa38efb4f8b8d`) | Dark | `#c9d1ff` | `#a5b4fc` | `#11131c` | Inter, tertiary amber `#f5d069` |

Both expose the same set of named roles (`surface`, `surface_container_low`, `on_surface`, `outline_variant`, `error`, and so on). Stitch has screens in both modes for TENANT_ADMIN only.

An existing precedent for keeping copies in step is `frontend/scripts/check-core-drift.mjs` with `core-manifest.sha256`. It still looks for sibling consoles under a `web/` folder, which was renamed `frontend/` in the restructure, so its sibling check silently degrades to a warning. This change does not fix that script, and does not add the tokens to its manifest, to avoid forcing the same edit in MAESTRA now.

## Goals / Non-Goals

**Goals:**
- One token file that reproduces the Stitch colour roles for light and dark, with Inter as the font.
- TENANT_ADMIN renders in both modes from those tokens, following the user's operating-system setting, with a manual override.
- A check fails when an application's copy differs from the canonical file.
- Text and status colours meet WCAG AA contrast in both modes, proven by a test.

**Non-Goals:**
- Changing layout, navigation, copy, routes or behaviour. The top header layout stays (the design system text mentions a left rail; the screens already follow the real layout and the token file carries no layout).
- ADMIN, MAESTRA and the POS terminal. They get their own changes.
- Pulling the tokens from Stitch at build time.
- A shared npm package.

## Decisions

**D1. The canonical file is plain CSS custom properties, owned in `CC_SUIT_SPECS/docs/design/design-tokens.css`.** Each app copies it to `frontend/src/design-tokens.css` and imports it from `styles.css`. Alternatives: a shared package (adds a publish pipeline that does not exist; the user agreed to copies) and generating the file from Stitch on every build (needs credentials in CI and makes builds depend on an external service).

**D2. Role names follow the Stitch names in kebab case (`--color-surface-container-low`, `--color-on-surface`, `--color-outline-variant`, `--color-primary-container`).** This keeps the mapping to the design system one to one and lets a later Stitch update be a data change. Status colours (ok, warn, bad, idle) are not Stitch roles, so they are defined in the same file as `--color-success`, `--color-warning`, `--color-error` (the Stitch `error` role) and `--color-neutral`, each with a container and an `on-` pair, in both modes. The Stitch tertiary amber covers warnings; success green is not in either design system and is added with a note in the file header. This is the one place the file goes beyond Stitch.

**D3. Mode selection.** Light is the default on `:root`. Dark applies under `@media (prefers-color-scheme: dark)` for `:root:not([data-theme="light"])` and for `:root[data-theme="dark"]`. A small theme toggle stores the choice in `localStorage` inside try/catch and falls back to the system setting. Setting `color-scheme` on `:root` makes native controls follow.

**D4. Tailwind bridge.** `@theme` in `styles.css` maps the Tailwind colour names used by the templates to the new custom properties, so templates change by class rename only where a name no longer exists. Old names are removed rather than aliased, so a leftover `bg-white` or `bg-red-50` fails a lint check instead of staying light-only in dark mode. The mapping is `bg-white` to `bg-surface-container-lowest`, `bg-surface-alt` to `bg-surface`, `border-line` to `border-outline-variant`, `text-ink` to `text-on-surface`, `text-ink-soft` to `text-on-surface-variant`, `bg-brand-700` to `bg-primary`, `text-brand-700` to `text-primary`.

**D5. Drift check.** `scripts/check-design-tokens.mjs` compares `src/design-tokens.css` with the canonical file when it is found next to the checkout (`../../CC_SUIT_SPECS/docs/design/design-tokens.css`, and the `.factory-worktrees` form used by the core drift script). A difference is an error. If the canonical file is not found the check passes with a warning, as the core drift check does. It also records the file's sha256 in `design-tokens.sha256` so an edit of the local copy alone is caught even without the sibling.

**D6. Contrast test.** A unit test parses the token file, resolves each text and background pair (`on-surface` on `surface`, `on-primary` on `primary`, `on-error-container` on `error-container`, and so on) in both modes and asserts a ratio of at least 4.5 (3 for large text and borders used as the only boundary of a control). It replaces the comment in `styles.css` that claims such a test exists.

**D7. Visual check.** Playwright takes screenshots of the sign-in, stores and fleet screens in both modes (`page.emulateMedia({ colorScheme })`) and the review compares them with the Stitch screenshots by eye. No pixel diff, because Stitch output is not pixel-exact.

## Risks / Trade-offs

- **Stitch screens were generated, not hand-drawn, and contain sample data and one typo ("abarrote-sur").** → Only colours, typography and radii are taken from them. Copy stays as in `es-CL.json`.
- **Green for success is not defined by either Stitch design system.** → It is added as an explicit exception, to be confirmed by the user when reviewing the screenshots.
- **Copies can still drift between apps.** → The hash check covers each app against the canonical file; it is only as strong as the canonical file being found in CI. The release pipeline does not check out `CC_SUIT_SPECS`, so in CI only the recorded hash is verified. Accepted, and stated in the task for the documentation.
- **Removing old class names makes the migration touch many templates.** → The change is mechanical, covered by existing unit and e2e tests, and a lint script lists any remaining old class.
- **Dark mode on dialogs and the `dialog::backdrop`** uses a hard-coded rgb value today. → It moves to a token.
- **The shared UI components carry colour classes and are part of the core drift set.** Ten files under `src/app/shared/ui` (badge, alert, dialog, text field, error panel, confirm and rename dialogs, loading, status dot, and the toast region under `core/toast`) are hashed by `check-core-drift` and meant to be byte-identical with MAESTRA. Migrating them is required (they are the most visible parts of every screen), and it changes `core-manifest.sha256` of TENANT_ADMIN. → The manifest is regenerated here with `--write`. MAESTRA keeps the old classes until its own change, which copies the same files, so the two consoles diverge for that interval. Today the sibling comparison does not run (it looks for the old `web/` folder, OQ-D3), so nothing fails now; when OQ-D3 is fixed the check will report the divergence until MAESTRA migrates, which is the correct signal. The final report lists the files MAESTRA must copy.

## Migration Plan

1. Write the canonical file and its contrast test first (red, then green).
2. Copy it into TENANT_ADMIN, wire `styles.css`, add the drift check.
3. Rename the colour classes template by template, running unit tests after each group.
4. Take light and dark screenshots and compare with Stitch.
5. Rollback is a revert of the change: no data, API or infrastructure is involved.

## Open Questions

- **OQ-D1.** Is the success green acceptable as an addition to the two Stitch design systems, or should it be added to Stitch first? Default if unanswered: keep it in the file and add it to the design system later.
- **OQ-D2.** Should the theme toggle appear in the header for every user, or only follow the system setting? Default: a small toggle in the header, since the user asked for dark mode as a visible feature.
- **OQ-D3.** `check-core-drift.mjs` still looks for `web/`. Fix it in a separate change that also updates MAESTRA's manifest.
