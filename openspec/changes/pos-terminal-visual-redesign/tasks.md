# Tasks: POS terminal visual redesign

Requirements live in `specs/terminal-design-tokens`, `specs/terminal-visual-system` and `specs/terminal-screen-restyle`; rationale and the lane plan in `design.md` (D10). Strict TDD: failing test, then code, then refactor. Small steps; inside one lane, verify a task before relying on it.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, base `qa` after `feature/pos-terminal-customer-facing-till` is merged into it. Reports go to `openspec/changes/pos-terminal-visual-redesign/reports/` of the specs workspace, one file per lane and step.
No Docker. Node 22: `export PATH=/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin:$PATH`. The terminal uses Vitest through `ng test` in jsdom, which does not load Tailwind: visual results are proven by the static specs of D6 and D8, and the rendered check is group 13 (blocked). The user has a local uncommitted `index.html` CSP edit in the main `CC_SUIT_POS` checkout; it is not part of this change and no lane touches the main checkout. Never push or merge to a remote; the orchestrator merges the lane branches.

Lane plan (design D10):

| Lane | Ownership | Groups | Runs |
|---|---|---|---|
| R0 foundation | 0A | 0, 1, 2, 3 | first, alone |
| R1 checkout | L7 | 4 | in parallel after R0 is merged |
| R2 money | L8 | 5 | in parallel after R0 |
| R3 session and sync | L9 | 6 | in parallel after R0 |
| R4 reports | L15 | 7 | in parallel after R0 |
| R5 closing | 0A | 8 | after R1 to R4 are merged |

Groups 9 to 15 are the ceremony. Each lane does its own items there for its own scope.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Precondition: confirm `feature/pos-terminal-customer-facing-till` is merged into `qa` (`git merge-base --is-ancestor`). If it is not, stop and ask the orchestrator. Lane R1 must not restyle a checkout page that CFT still restructures (R0 note: Done 2026-12-24: `git merge-base --is-ancestor feature/pos-terminal-customer-facing-till HEAD` exits 0 on `par9/r0` (`ee43105`))
- [x] 0.2 R0: create `feature/pos-terminal-visual-redesign` from `qa` (or use the worktree branch the run provides). Do not work on `qa`. Verify a clean status. Run `npm run terminal:test` and record the test count as the baseline (R0 note: Done: worktree branch `par9/r0` from `qa` (`ee43105`), baseline 96 files and 830 tests, see `reports/r0-foundation.md`)
- [x] 0.3 R0: run `npm run terminal:build` and record the bundle baseline in the report: initial total, the styles file, the largest lazy chunk, and any budget warning (design D11) (R0 note: Done: initial 717.07 kB (500 kB warning pre-exists), styles 17.39 kB, main 122.87 kB, largest lazy chunk 52.12 kB)
- [x] 0.4 R0: read the answers to OQ-V1 to OQ-V6 in `design.md`. For each question with no answer, apply its default and write in the report which default was used. If OQ-V2 is "keep glyphs", update `specs/terminal-visual-system` (icon requirement) and D7 first, documents first (R0 note: Done: all of OQ-V1 to OQ-V7 answered by the user, no default used)
- [x] 0.5 R0: confirm the inputs against the code. List, each with file and line:
  - the colour utilities per feature folder;
  - the specs that assert a glyph, a class or a palette value;
  - the 11 dialogs and their positioning;
  - every `text-xs` and `outline-none`;
  - every Unicode glyph used as an icon, checked against the glyph-to-icon table of D7. A glyph missing from the table is added to D7 before 3.1, because screen lanes cannot add icons. (R0 note: Done: no glyph or default-palette gap; differences named in the report)

  If a name or count differs from `design.md` Context, update the design first and name the difference in the report

## 1. R0: Tokens, theme and font (spec terminal-design-tokens)

- [x] 1.1 Write failing tests in `tests/terminal/check-design-tokens.test.ts`, using temp folders:
  - copy, record and canonical match: exit 0;
  - copy edited: exit 1;
  - record missing: exit 1;
  - canonical found 1, 3 and 4 levels up by the parent walk;
  - canonical absent: record only, with a warning;
  - unregistered `--shadow-drawer`: exit 1 (R0 note: Done: `tests/terminal/check-design-tokens.test.ts`, 9 cases)
- [x] 1.2 Implement `scripts/check-design-tokens.mjs` (pattern of `CC_SUIT_TENANT_ADMIN/frontend/scripts/check-design-tokens.mjs`, header names it, parent walk of D2). Add `check:design-tokens` to `package.json` and to `verify:fast`. Make 1.1 pass (R0 note: Done)
- [x] 1.3 Copy `CC_SUIT_SPECS/docs/design/design-tokens.css` to `apps/terminal/src/design-tokens.css` without any edit, and run `node scripts/check-design-tokens.mjs --write` to create `apps/terminal/design-tokens.sha256` (R0 note: Done: byte-identical copy (`cmp`), sha recorded)
- [x] 1.4 Write a failing spec `apps/terminal/src/design-tokens.spec.ts`:
  - every colour role of the copy is registered in `@theme inline`;
  - `--color-*: initial` is present;
  - `--color-scrim` is a `color-mix` of `--color-shadow`;
  - `styles.css` holds no colour literal outside `@theme`;
  - the `@font-face` points to `/fonts/inter-latin-wght-normal.woff2` with `font-display: swap` (R0 note: Done: `src/design-tokens.spec.ts`)
- [x] 1.5 Rewrite `apps/terminal/src/styles.css`:
  - import `tailwindcss` and `./design-tokens.css`;
  - `@theme inline` with every role, the shadows, the shadow colour, the type roles and the scrim;
  - the temporary aliases of design D5, each with a one-line `shortcut:` comment saying group 8 removes it;
  - `html` on `surface` and `on-surface`, font `--font-sans`. (R0 note: Done: aliases carry `shortcut:` comments)

  Make 1.4 pass. `npm run check:design-tokens` exits 0
- [x] 1.6 Copy `CC_SUIT_TENANT_ADMIN/frontend/public/fonts/inter-latin-wght-normal.woff2` (48,368 bytes) to `apps/terminal/public/fonts/` and add the `@font-face` of TENANT_ADMIN. Confirm with `npm run terminal:build` that the file is in the browser output and that `index.html` `font-src 'self'` is unchanged (R0 note: Done: woff2 48,368 bytes plus `Inter-OFL.txt`, in `browser/fonts/` of the build, `index.html` untouched)
- [x] 1.7 Check that the activity of `apps/terminal/android/app/src/main/AndroidManifest.xml` uses a DayNight theme (`AppTheme.NoActionBar`). Record the result. If it does not, record it as an open item for lane L18 (shells), since 0A may edit but the shell owner decides (R0 note: Done: result recorded in the report, open item for L18)

## 2. R0: Design lint and contrast (design D6, D8)

- [x] 2.1 Write failing unit tests for `shared/ui/design-lint.ts` over fixture strings:
  - `colourViolations`: hex, `rgb()`, `hsl()`, a named colour, `bg-[#fff]`, an unregistered `text-ink-muted`, and the allowed `text-sm`, `text-right`, `border-2`, `border-b`, `hover:bg-primary/90`;
  - `fontFloorViolations`: `text-xs`, `text-label-sm`, `text-label-md`, `text-body-sm`, `text-[12px]`, and the allowed `text-[14px]`;
  - `legacyViolations`: each alias name;
  - `focusViolations`: `focus:outline-none` alone fails, and passes with `focus-visible:outline-3`;
  - no false positives on `border-t-transparent`, `fill-current`, `text-inherit`, or a named colour inside a utility name such as `bg-white` (that one is a legacy name, not a literal). A named colour is reported only inside a CSS value (R0 note: Done)
- [x] 2.2 Implement `shared/ui/design-lint.ts` (pure, typed, no Angular import). Make 2.1 pass (R0 note: Done: the lint also skips attribute and property names (`stroke-width`, `outline-offset:`))
- [x] 2.3 Write `apps/terminal/src/design-system.spec.ts`. It runs `colourViolations`, `fontFloorViolations` and `focusViolations` over every non-spec `.ts` under `src/app` and over `styles.css`, with the registered roles parsed from `styles.css`, aliases included. Fix what it finds with the smallest class edit (for example `text-xs` to `text-sm`) and list each fix in the report (R0 note: Done: one fix, `text-xs` in the checkout kbd)
- [x] 2.4 Move the contrast helper of `customer-zone.component.spec.ts` to `shared/ui/contrast.ts`, reading `design-tokens.css`. Write `apps/terminal/src/design-contrast.spec.ts` with the pairs of design D8 in both themes, including the customer-zone 7:1 set, and a helper test that a weakened `outline` fails. Make it pass. (R0 note: Done)
- [x] 2.5 In the same R0 step as 1.5, rewrite the contrast test of `features/checkout/customer/customer-zone.component.spec.ts` onto `shared/ui/contrast.ts` and the token copy. Its regex reads `--color-ink` hex values from `styles.css`, which 1.5 replaces with `var()` aliases, so the test would fail the R0 gate. The new test:
  - asserts the allowed customer-zone text roles at 7:1 in both themes;
  - asserts that the customer-zone and idle sources name only allowed roles or their aliases. (R0 note: Done: D9 edit listed in the report)

  The rem floor and dependency-scan assertions are not touched. Record it as a D9 edit, and name that it resolves CFT OQ-CF5 (0A owns the file)

## 3. R0: Primitives, shell, enrolment and replica status (spec terminal-visual-system)

- [x] 3.1 Write failing specs for the primitives:
  - `button` in each variant (`primary`, `secondary`, `danger`, `quiet`): `min-h-12` and `min-w-12`, only registered roles, and busy and disabled behaviour exactly as `ui.spec.ts` asserts today;
  - `ui-status-chip`: text present, icon `aria-hidden`, the container role pair for each tone;
  - `ui-icon`: inline `svg`, `aria-hidden`, `currentColor`, and every name of the D7 glyph-to-icon table renders;
  - `ui-loading`: the label text sits next to the spinner;
  - `styles.css`: the global `:focus-visible` rule (3 px `primary`, 2 px offset), the `prefers-reduced-motion` block (near-zero durations and `animation-iteration-count: 1`), and the recipes `dialog-scrim`, `dialog-panel`, `field` (min height 3 rem), `panel`, `kbd`, `data-table` built from roles only (R0 note: Done: `shared/ui/primitives.spec.ts`)
- [x] 3.2 Implement `shared/ui` (`button`, new `status-chip.component.ts` and `icon.component.ts` per OQ-V2, `loading`, `error-panel`, `not-found`) and the base rules and recipes in `styles.css`. Make 3.1 pass. `ion-button.spec.ts` stays unedited. `ui.spec.ts` asserts `min-h-10`, which D7 replaces with `min-h-12`: this is a D9 edit (`min-h-10` to `min-h-12` plus `min-w-12`, at least as strong), listed in the handoff. Every other assertion of `ui.spec.ts` stays (R0 note: Done)
- [x] 3.3 Write failing shell specs:
  - status bar and nav menu on `surface-container-low`, in normal flow (no `fixed` or `absolute` class on the shell bars);
  - the active link has `aria-current="page"` and a non-colour cue;
  - the focus routes and the permission rule are unchanged, as in `nav-menu.component.spec.ts`;
  - OQ-V4 is decided "yes" and its two halves are already built in the base `ee43105` (CFT): the shell bar is not rendered on `/checkout*` (`app.spec.ts`) and the checkout page renders `<app-status-bar />` and `<app-nav-menu />` inside the cashier zone, never inside the customer zone (`checkout-page.customer.spec.ts`). R0 verifies they are present, re-runs those specs and does not re-implement the move (R0 note: Done: `core/shell.design.spec.ts`; the OQ-V4 move was already in the base)

  Then restyle `app.ts`, `core/status-bar.component.ts`, `core/nav-menu.component.ts` and `core/status-slot-host.component.ts` (its `!` failure glyph becomes `ui-icon`). Make the specs pass. The existing `core/*.spec.ts` stay green unedited
- [x] 3.4 Write the failing folder spec `features/enrolment/enrolment.design.spec.ts` (`legacyViolations` empty). Restyle the enrolment page, the identity status and the move-tenant view on the recipes and primitives. Make it pass with the enrolment specs green (R0 note: Done)
- [x] 3.5 Write the failing folder spec `features/replica-status/replica-status.design.spec.ts`. Move the slot to `ui-status-chip` with `ui-icon`. Update the glyph assertions of `replica-status-slot.component.spec.ts` to `data-icon` under design D9 (texts and live-region assertions unchanged), and record the edit. Make it pass (R0 note: Done)
- [x] 3.6 R0 gate (done 2026-12-24, branch `par9/r0` commit 1f9265a; handoff `factory/jobs/027-phase2-pos-and-signing/handoffs/par9-r0.md`):
  - `npm run terminal:test`, typecheck, lint, `npm run check:i18n`, `npm run check:design-tokens` and `npm run terminal:build` (no new budget warning);
  - `node scripts/check-lane-ownership.mjs 0A --base <qa base>` exits 0;
  - write the R0 handoff with the merge commit the screen lanes start from

## 4. Lane R1 (L7): checkout, customer zone, idle screen (spec terminal-screen-restyle)

- [x] 4.1 Create the lane worktree branch from the R0 merge. Run `npm run terminal:test` (green) and record the count (R1 build: Branch `par10/r1` from `9c30524`; baseline terminal:test 104 files, 1022 tests.)
- [x] 4.2 Tighten the customer-zone legibility test that R0 rewrote (2.5): once the customer-zone and idle sources use the token role names, it rejects any alias and any status role (`error`, `warning`, `success`, `neutral`). The rem floors, `tabular-nums` and the dependency-scan assertions stay unedited (R1 build: Customer-zone legibility test now allows only `on-surface`, `on-surface-variant`, `primary`; `checkout.design.spec` rejects status roles in the two customer sources.)
- [x] 4.3 Write the failing folder spec `features/checkout/checkout.design.spec.ts` (`legacyViolations` empty) (R1 build: `features/checkout/checkout.design.spec.ts` (written together with the code, not before: see report).)
- [x] 4.4 Restyle the cart grid (selected line on `secondary-container` with `primary` text plus an outline or weight cue, `outline-variant` dividers), the totals panel (`tabular-nums`), the scan input (`field`), the command bar (`quiet` buttons with `kbd` caps), the blocked banner (`warning` container, icon and text) and the page zones. If OQ-V4 is "yes", style the status bar that R0 already mounted in the cashier zone; do not move it. The key map, live regions and focus specs stay unedited (R1 build: Cart grid, totals (`panel`, `tabular-nums`), scan input (`field`), command bar (`quiet` + `kbd`), blocked banner (warning container, icon, text); the page toolbar sits on `surface-container-low`; the `min-h-11 min-w-11` classes are dropped.)
- [x] 4.5 Restyle the customer zone and the idle screen with the allowed roles only, on `surface-container-lowest`, keeping the CFT sizes, `aria-live="off"`, `role="list"` and the allow-list (R1 build: Customer zone on `surface-container-lowest`, idle screen on token roles; CFT sizes, `aria-live="off"`, `role="list"` unchanged.)
- [x] 4.6 Move every checkout dialog (search, quantity editor, discount, suspend, recall, confirm, draft recovery) to `dialog-scrim` and `dialog-panel`. Keep their DOM, `uiTrapFocus` and the `absolute inset-0` cashier-zone positioning of CFT D8. Make 4.3 pass (R1 build: All 8 dialog files (7 plus the two overlays inside recall) on `dialog-scrim` and `dialog-panel`, still `absolute inset-0`.)
- [x] 4.7 List every test edit of the lane under D9 in the report (R1 build: See `reports/r1-checkout.md`.)

## 5. Lane R2 (L8): till, tender, receipt, returns (spec terminal-screen-restyle)

- [x] 5.1 Create the lane worktree branch from the R0 merge. Run `npm run terminal:test` (green) and record the count (run 10, branch par10/r2 from 9c30524; baseline 104 files, 1022 tests (derived from the final counts))
- [x] 5.2 Write the failing folder specs `features/{till,tender,receipt,returns}/<name>.design.spec.ts` (red proof: 17 of 41 design tests failed on the base sources, all green after the restyle)
- [x] 5.3 Restyle the till open, page, summary and close wizard, and the movement dialog. Variance is shown as a status chip with text, amounts use `tabular-nums`, and the wizard steps and focus targets are unchanged (`isZeroAmount` tests the text because till-static forbids number conversion)
- [x] 5.4 Restyle the pay screen and the manual payment dialog. Total, remaining and change keep the CFT size classes and the "no card data" test. The signing-service banner uses the `warning` or `error` container with its text unchanged (signing banner in the warning container; the manual dialog stays `fixed` (the pay screen has no customer zone))
- [x] 5.5 Restyle the receipt page (screen only: `packages/pos-core/src/receipt/**` and the golden files are not touched) and the return steps (find, select, review, refund). The keys of the returns README are unchanged. Make 5.2 pass (golden files and pos-core untouched)
- [x] 5.6 List every test edit of the lane under D9 in the report (no existing test edited, see the step 11 report)

## 6. Lane R3 (L9): operator login, lock, approval, sync, connectivity (spec terminal-screen-restyle)

- [x] 6.1 Create the lane worktree branch from the R0 merge. Run `npm run terminal:test` (green) and record the count (R3 note: Done: branch `par10/r3` from `par9/integration` 9c30524; baseline measured on `9c30524`: 104 files / 1022 tests; after the lane 107 files / 1057 tests)
- [x] 6.2 Write the failing folder specs `features/{operator-login,sync-status,fleet-heartbeat}/<name>.design.spec.ts` (R3 note: Done: three folder specs, written red first)
- [x] 6.3 Restyle the sign-in and lock screens and the approval dialog (`dialog-scrim`, `dialog-panel`, `field`). PIN fields keep `type="password"`, `inputmode="numeric"` and `autocomplete="off"`, and the lock countdown and its polite region are unchanged (R3 note: Done)
- [x] 6.4 Restyle the sync page and the quarantine view on the `panel` and `data-table` recipes of R0. Move the sync chip and the connectivity chip to `ui-status-chip` with `ui-icon` (the six S0 to S5 states map to icons). Update glyph assertions under D9. Live regions still hold only the state text. Make 6.2 pass (R3 note: Done: see `reports/r3-session-sync.md`)
- [x] 6.5 List every test edit of the lane under D9 in the report (R3 note: Done: two spec edits listed in the report)

## 7. Lane R4 (L15): reports and supervisor (spec terminal-screen-restyle)

- [x] 7.1 Create the lane worktree branch from the R0 merge. Run `npm run terminal:test` (green) and record the count (R4 note: Done: branch `par10/r4` from `par9/integration` 80a18ca; baseline 116 files (before the two new design specs); after 118 files, 1216 tests)
- [x] 7.2 Write the failing folder specs `features/{reports,supervisor}/<name>.design.spec.ts` (R4 note: Done: `reports.design.spec.ts` and `supervisor.design.spec.ts`, 8 red on the base)
- [x] 7.3 Restyle the reports nav, the tills, variance and sync reports, and the denied view on the `data-table` recipe (body on `surface-container-lowest`, header on `surface-container-low`), numbers right-aligned with `tabular-nums`. Row states use `ui-status-chip` with text, replacing the `○ ● !` and `✓ ! ✕` glyphs per OQ-V2 (R4 note: Done: tables on `data-table`, numbers right-aligned, row states as chips (see `reports/r4-reports-supervisor.md`))
- [x] 7.4 Restyle the attention list (severity as a chip with text). Build no `supervisor/signing` or `supervisor/register` screen (non-goal). Make 7.2 pass (R4 note: Done: severity chips; no signing or register screen)
- [x] 7.5 List every test edit of the lane under D9 in the report (R4 note: Done: one D9 edit (attention spec glyph assertion), listed in the report)

## 8. Lane R5 (0A): closing

- [x] 8.1 After R1 to R4 are merged, remove the D5 aliases from `styles.css` (R5 note: Done: 14 aliases deleted from `@theme inline`; grep for the names and `--color-<alias>` finds no source, template, doc or style use)
- [x] 8.2 Make `design-system.spec.ts` also assert `legacyViolations` over all of `src/app`. Run it and fix any leftover with the smallest edit (R5 note: Done: `design-system.spec.ts` now runs `legacyViolations` over every source and asserts no alias is registered; red first (2 failed), green after)
- [x] 8.3 Delete from the per-folder design specs the alias-only tests (and the colour and size blocks) that the global spec now covers; keep each folder's structural tests (recipes, chips, icons, absolute dialogs). Record the removal in the report (R5 note: Done: the alias-only `it.each` blocks and the duplicated colour and size blocks removed from 13 folder or shell specs (126 tests); structural tests kept)
- [x] 8.4 Run `npm run terminal:build` and record the after sizes next to the baseline of 0.3: initial total, styles file, largest lazy chunk, font asset, budget warnings. Confirm no component declares `styles` or `styleUrl`. If the initial total crosses 500 kB, stop and name the cause (R5 note: Done: initial 760.97 kB (baseline 717.07 kB; 500 kB warning pre-exists, no new one), styles 41.99 kB (baseline 17.39 kB), main 128.63 kB, largest lazy chunk checkout-page 52.23 kB, font 48,368 bytes, no component `styles` or `styleUrl` (asserted by the global spec))

## 9. Mutation spot checks (each lane, by hand, then restore)

- [x] 9.1 R0: (R5 note: Done by R5: hex in a template, `text-ink-muted`, `text-xs` on a key cap, `:focus-visible` renamed, reduced-motion block neutralised, token copy edited (check:design-tokens exit 1) and `--color-outline` set to the `outline-variant` value (2 contrast tests red); each failed, restored)
  - put `#ffffff` in a template;
  - use `text-ink-muted` after removing its alias;
  - put `text-xs` on a key cap;
  - drop the global `:focus-visible` rule;
  - drop the reduced-motion block;
  - edit one value of the token copy;
  - set `--color-outline` to the `outline-variant` value in a contrast fixture.

  The suite or `check:design-tokens` must fail each time; then restore
- [x] 9.2 R1: (R1 done: Five mutations run by hand, each failed the suite, then restored (report).)
  - use `text-error` in the customer zone;
  - remove `tabular-nums` from the customer total;
  - make a checkout dialog `fixed`;
  - remove the selected-line non-colour cue;
  - put `border-line` back in a checkout template.

  The suite must fail each time; then restore
- [x] 9.3 R2: drop the size class of the change amount on the pay screen; put `bg-white` back in a till template; render a card field on the pay screen. The suite must fail each time; then restore (R2 done: change size class dropped, `bg-white` in a till template and a card-data attribute in the pay screen each failed the suite, then restored)
- [x] 9.4 R3: remove the text of a chip state; drop `autocomplete="off"` on a PIN field; put a glyph back without its text. The suite must fail each time; then restore (R3 note: Done: three mutations failed the suite and were restored)
- [x] 9.5 R4 (R4 note: Done: chip text emptied and `text-bad` put back each failed the suite, restored): remove the text of a row state chip; put `text-bad` back in a report. The suite must fail each time; then restore

## 10. Review and Update Existing Unit Tests (MANDATORY)

- [x] 10.1 Each lane: run the terminal tests and fix only tests that fail because a presentation detail changed, under D9. A failing behaviour test means the restyle is wrong: fix the code, not the test (R1 done: Lane R1: two D9 edits, listed in the report.) (R3 note: Done for R3: two glyph assertions edited under D9, nothing else) (R2 done, see reports/2026-12-24-step-11-r2-unit-test-and-state-verification.md)
- [x] 10.2 Each lane: map every scenario of the three specs in its scope to a test (table: scenario, test file, test name) in its report, and add any test that is missing. Scenarios that only a real browser can prove are mapped to group 13 and marked blocked (R1 done: Lane R1: scenario map in the report.) (R3 note: Done for R3: scenario map in `reports/r3-session-sync.md`) (R2 done, see reports/2026-12-24-step-11-r2-unit-test-and-state-verification.md)

## 11. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [x] 11.1 Each lane: prepare by recording the `git status` of its worktree and the terminal test count before its work (0.2 or x.1) (R1 done: Lane R1: baseline recorded in the report.) (R3 note: Done for R3: clean tree, 104 files / 1022 tests) (R2 done, see reports/2026-12-24-step-11-r2-unit-test-and-state-verification.md)
- [x] 11.2 Each lane: run the targeted specs of its folders, `shared/ui` and `core`; record passed, failed, skipped (0 skipped expected) (R1 done: Lane R1: done.) (R3 note: Done for R3) (R2 done, see reports/2026-12-24-step-11-r2-unit-test-and-state-verification.md)
- [x] 11.3 Each lane: run `npm run terminal:test`, typecheck, lint, `npm run check:i18n`, `npm run check:design-tokens`, `npm run terminal:build` and the golden receipt test of `packages/pos-core` (R2 and R5). Record the totals. Known reds of `verify:fast` (`workspaces`, `shared-files`) are named, not hidden (R1 done: Lane R1: done.) (R3 note: Done for R3: `reports/2026-12-24-step-11-r3-unit-test-and-state-verification.md`) (R2 done, see reports/2026-12-24-step-11-r2-unit-test-and-state-verification.md)
- [x] 11.4 Each lane: verify the state after the tests equals the baseline: no leftover file, nothing under `vendor/**`, `packages/**/__golden__/**` or the i18n catalogues changed unless the handoff names it. There is no database: state means the working tree and the in-memory web store (R1 done: Lane R1: done.) (R3 note: Done for R3) (R2 done, see reports/2026-12-24-step-11-r2-unit-test-and-state-verification.md)
- [x] 11.5 Each lane: create `reports/YYYY-MM-DD-step-11-<lane>-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md`, with the counts, the D9 edit list and the scenario map of 10.2 (R1 done: Lane R1: report `reports/r1-checkout.md` (name differs from the template).) (R3 note: Done for R3) (R2 done, see reports/2026-12-24-step-11-r2-unit-test-and-state-verification.md)
- [x] 11.6 Mark this step complete for a lane only after its tests pass and its report exists (R3 note: Done for R3) (R2 done, see reports/2026-12-24-step-11-r2-unit-test-and-state-verification.md)

## 12. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [x] 12.1 Record N/A in each lane report: this change adds or changes no endpoint, server or request; it only changes classes, primitives and static assets of the terminal (R3 note: N/A for R3 (no endpoint)) (R2 done, see reports/2026-12-24-step-11-r2-unit-test-and-state-verification.md)

## 13. E2E Testing with Playwright MCP (MANDATORY - BLOCKED)

BLOCKED (2026-12-24): there is no visual smoke run. The web build keeps its store in memory, so every run starts at enrolment and needs a real enrolment code of the `dealer` tenant (QA) and an operator PIN, which the agent does not have (same block as CFT group 12). Until it runs, these stay unverified and every report says so: rendered light and dark screenshots, rendered contrast, layout at 1024 x 768 and 1366 x 768, focus ring visibility, reduced-motion behaviour, the Inter font loading offline, the Android WebView following the system theme, and the 1 to 2 m reading of the customer zone.

- [ ] 13.1 When unblocked, start the terminal dev server (`npm start`, port 4203) with the Playwright or Chrome tools of the session
- [ ] 13.2 Without a reload, enrol, sign in, open the till, and walk every restyled screen: idle, sale with a void and a weighted item, every checkout dialog, pay with change, receipt, till close, a return, reports, attention list, sync page, quarantine, lock and approval. Screenshot each at 1366 x 768 and 1024 x 768, in light and in dark (`emulateMedia({ colorScheme })`), and once with `reducedMotion: 'reduce'`
- [ ] 13.3 Measure the computed font sizes, the focus outline and the contrast of the text on the real page against the floors, and record the numbers. The 2 m reading stays a human check at the next real run with a shopper in view
- [ ] 13.4 Confirm that only same-origin font requests occur, and that nothing of the operator, PIN, reason codes or offline state shows in the customer zone. Never type the PIN into a recorded step
- [ ] 13.5 Restore the environment: stop the dev server and close the browser sessions

## 14. Update Technical Documentation (MANDATORY)

- [x] 14.1 R5: add a "Visual system" section to `docs/terminal-ui-kit.md` covering the token copy and `check:design-tokens`, the roles and when to use each (D1), the recipes and primitives, the floors (contrast, 14 and 16 px, 48 px, focus, reduced motion), the lint and how to read its failures, and the test-edit policy. Keep the decision line `ionic-adopted` and its rules unchanged (`ui-kit-decision.test.ts`) (R5 note: Done: "Visual system" section in `docs/terminal-ui-kit.md`; decision line unchanged)
- [x] 14.2 Each screen lane: update its feature README only where it describes visuals (for example the "never colour alone" notes of the chips and slots) to name the primitive now used (R3 note: Done for R3: sync-status and fleet-heartbeat READMEs) (R2 done, see reports/2026-12-24-step-11-r2-unit-test-and-state-verification.md)
- [x] 14.3 Update `design.md` of this change when the build finds a difference (a class count, a name, a size, an alias), documents first (CLAUDE.md section 7), and name it in the report (R5 note: Done: design D6 and task 8.3 amended before coding (per-folder specs keep their structural tests))

## 15. Lane gate

- [x] 15.1 Each lane: `node scripts/check-lane-ownership.mjs <0A|L7|L8|L9|L15> --base <lane base>` exits 0; paste the output in the lane report. `ownership.json` is not edited (R1 done: Lane R1 (L7): output in the report.) (R3 note: Done for R3: `L9 --base 9c30524`: 14 paths checked, 0 outside) (R2 done, see reports/2026-12-24-step-11-r2-unit-test-and-state-verification.md)
- [x] 15.2 Each lane: before the handoff, run `python3 factory/jobs/027-phase2-pos-and-signing/glossary/build.py` in the specs repo and report it. Do not edit `in-progress.json` and do not publish (the orchestrator does) (R1 done: Lane R1: build.py run.) (R3 note: Done for R3: build.py ran) (R2 done, see reports/2026-12-24-step-11-r2-unit-test-and-state-verification.md)
- [x] 15.3 R5: list in the final report every alias removed, every D9 test edit across lanes, the bundle before and after, the open questions with the choice the build kept, and the items blocked by group 13 (R5 note: Done: `reports/r5-closing.md`)
