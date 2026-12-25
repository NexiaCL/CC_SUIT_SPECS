# R5 report: closing (Run 10c, 2026-12-24)

Worktree `.factory-worktrees/par10/r5/CC_SUIT_POS`, branch `par10/r5` from `par9/integration` `b615618`, commit `9b584c8`. Section 8, the R5 share of 9, 10, 11, 14 and 15. Nothing pushed or merged.

## Aliases removed (14, from `@theme inline` of `styles.css`)
`white`, `black`, `surface-alt`, `ink`, `ink-soft`, `ink-muted`, `idle`, `line`, `brand-700`, `brand-800`, `ok`, `warn`, `bad`, `red-950`. Grep for the names as colour utilities and as `--color-<name>` over `apps`, `packages`, `scripts` and `docs`: no hit left. No source needed an edit (lanes R0 to R4 had retired every use). `design-system.spec.ts` now runs `legacyViolations` over all sources and asserts that none of the names is registered (2 tests red before the removal, green after).

## Per-folder specs (8.3, amended first in design D6 and tasks)
Removed only the alias-only blocks and the colour and size blocks the global spec now covers, in 13 specs (12 folder specs plus `core/shell.design.spec.ts`; 126 tests). Kept the structural tests (recipes, chips, icons, absolute dialogs, numeric alignment, contrast), which the global spec does not make.

## Bundle (8.4, `terminal:build`)
| | Baseline (0.3) | After |
|---|---|---|
| Initial total | 717.07 kB | 760.97 kB |
| Styles | 17.39 kB | 41.99 kB |
| main | 122.87 kB | 128.63 kB |
| Largest lazy chunk | checkout-page 52.12 kB | checkout-page 52.23 kB |
| Font asset | none | 48,368 bytes (outside the initial budget) |
Budget warnings: only the pre-existing 500 kB initial warning. No component declares `styles` or `styleUrl` (asserted by the global spec).

## Gate
terminal:test 118 files, 1090 tests (r4 had 1216: minus the 126 removed alias and duplicate tests, plus 2 new); typecheck 0; lint 0 errors (1 old warning); check:i18n ok; check:design-tokens ok; terminal:build ok; root jest unit: 2 failed (workspaces, shared-files: sibling repo not found, known), 648 passed, golden receipt passed; ownership `0A --base b615618`: 16 paths, 0 outside.

## Mutation checks (9.1), each failed the suite or the check, then restored
hex in a template (1 red), `text-ink-muted` (2 red), `text-xs` on a key cap (1), `:focus-visible` renamed (1), reduced-motion block neutralised (1), token copy edited (`check:design-tokens` exit 1), `--color-outline` set to the `outline-variant` value (2 contrast tests red).

## D9 test edits across all lanes
R0: `ui.spec.ts` (min-h-10 to min-h-12 plus min-w-12), replica-status-slot spec (glyphs to `svg[data-icon]`), customer-zone contrast test onto the token copy. R1: checkout-page spec min-h-11 and min-w-11 to 12, customer-zone allowed set drops `ink`, `ink-soft`. R2: none. R3: `sync-status-slot` and `connectivity-chip` specs (glyph to svg). R4: `attention-page` spec (glyph to svg). R5: removals above (not weakened: the global spec covers them).

## Open questions
OQ-V1 system theme only; V2 11 inline SVG icons; V3 14 px floor and 16 px body; V4 status bar inside the cashier zone; V5 no terminal values in the shared token file; V6 no Ionic components; V7 D9 accepted. All kept as decided.

## Blocked by group 13 (needs an enrolment code and an operator PIN)
Rendered light and dark screenshots, rendered contrast, layout at 1024 x 768 and 1366 x 768, focus ring visibility, reduced-motion behaviour, Inter loading offline, Android WebView following the system theme (activity theme noted by R0), the 1 to 2 m reading of the customer zone.
