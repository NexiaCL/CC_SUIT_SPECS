# R0 foundation report (Run 9, 2026-12-24)

Worktree `.factory-worktrees/par9/r0/CC_SUIT_POS`, branch `par9/r0` from `qa` `ee43105`. Groups 0 to 3 built; groups 4 to 8 untouched.

## Baseline (tasks 0.2, 0.3), on `ee43105`
- `npm run terminal:test`: 96 files, 830 tests.
- `npm run terminal:build`: initial total 717.07 kB (the 500 kB budget warning already existed), styles 17.39 kB, main 122.87 kB, largest lazy chunk `checkout-page-component` 52.12 kB.
- After R0: 104 files, 1017 tests; initial total 746.43 kB (+29.36 kB), styles 41.43 kB (+24.04 kB: token roles, aliases, recipes), main 123.93 kB (+1.06 kB). No new warning. The font is a separate 48,368-byte asset in `browser/fonts/`.

## Decisions (task 0.4)
OQ-V1 to OQ-V7 were answered by the user on 2026-12-24 and recorded in `design.md`. No default was used.

## Input check (task 0.5), differences from `design.md` Context
- Colour utilities (non-spec sources): `border-line` 48, `text-bad` 35, `bg-black/40` 12, `bg-white` 16, `text-ink-muted` 8, `text-ink-soft` 5, `text-ink` 3, `bg-surface` 1, `bg-surface-alt` 2, `border-bad` 7, `text-ok` 2, `text-white` 2, `border-brand-700` 2, `outline-brand-700` 3, one each of `bg-bad`, `bg-brand-700`, `bg-brand-800`, `bg-red-950`. Every default-palette name in use is in the D5 table: no gap.
- `text-xs`: one (`checkout-page.component.ts` kbd), changed to `text-sm`. `outline-none`: none.
- Dialogs with `bg-black/40`: checkout 8 `absolute` (recall has 3), `tender/manual-payment-dialog` and `till/till-movement-dialog` `fixed`, `operator-login/approval-dialog` (own overlay). Count differs slightly from "11": 12 scrim uses.
- Glyph icons: `fleet-heartbeat/connectivity-chip`, `sync-status/sync-state-view` and slot, `reports/sync-page` and `tills-page`, `supervisor/attention-page`, `replica-status` slot, `core/status-slot-host`. All are in the D7 table (the slot-host `!` was added to the row of `warning`). No glyph is missing.
- Context was stale: `qa` already holds CFT, including the OQ-V4 move. Design and tasks updated first. D11 amended: the 500 kB warning pre-exists.

## Task 1.7 (Android theme)
`AndroidManifest.xml` sets the application theme `@style/AppTheme` (parent `Theme.AppCompat.Light.DarkActionBar`) and the activity theme `@style/AppTheme.NoActionBarLaunch` (parent `Theme.SplashScreen`, no `postSplashScreenTheme`). `AppTheme.NoActionBar` is DayNight but the manifest does not reference it. The WebView may therefore not report dark on a device. Open item for lane L18 (shells); not edited.

## D9 test edits
1. `shared/ui/ui.spec.ts`: `min-h-10` became `min-h-12` plus `min-w-12` (D7, 48 px target).
2. `features/replica-status/replica-status-slot.component.spec.ts`: the glyph assertions `✓ ! ✕ …` became `svg[data-icon]` names `check warning error pending`, plus `aria-hidden="true"` on the svg; texts and live-region assertions unchanged.
3. `features/checkout/customer/customer-zone.component.spec.ts`: the light-only regex on `styles.css` became `shared/ui/contrast` over the token copy, both themes, 7:1 on `surface` and `surface-container-lowest`, and the text roles named by the customer-zone and idle sources must be in the allowed set. Resolves CFT OQ-CF5. The luminance helpers moved to `shared/ui/contrast.ts`.
4. Source edit, not a spec: `features/checkout/checkout-page.component.ts` kbd `text-xs` to `text-sm` (task 2.3, font floor).

## Spec and artifact edits before code (CLAUDE.md section 7)
`design.md`: Context update, D7 table row and recipe positioning rule, D11 baseline, OQ decisions. `tasks.md`: 3.2 (`ui.spec.ts`), 3.3 (OQ-V4 already built).

## Unverified
Rendered contrast and layout at 1024 x 768, dark rendering on a device, focus visibility and the font loading on Android need group 13 (an enrolment code and an operator PIN).
