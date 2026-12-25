# R3 report: operator login, lock, approval, sync, connectivity (Run 10, 2026-12-24)

Worktree `.factory-worktrees/par10/r3/CC_SUIT_POS`, branch `par10/r3` from `par9/integration` `9c30524`. Section 6 only, plus the lane share of 9.4, 10 and 11.

## Built
- Folder specs `features/{operator-login,sync-status,fleet-heartbeat}/<name>.design.spec.ts` (alias-free sources, recipes, PIN attributes, no glyphs), written first and red.
- Sign-in and lock page: `panel`, `field` inputs, selected option on `secondary-container` with `primary` text, an outline and a bold name (aria-selected is the hook), `text-error`, `text-on-surface-variant`. PIN fields unchanged: `type="password"`, `inputmode="numeric"`, `autocomplete="off"`.
- Approval dialog: `dialog-scrim` + `dialog-panel` + `field`; the `contained()` absolute/fixed switch is kept (cashier-zone rule).
- Sync page: `panel`, `ui-status-chip` with `ui-icon` per state (OK check/success, BEHIND warning/warning, BLOCKED error/error, UPDATE_REQUIRED arrow-up/info), `uiButton` for "try now" (busy replaces disabled + aria-busy).
- Quarantine view: `panel`, `data-table`, `uiButton`, export dialog on `dialog-panel`; the copy button ref reads `ElementRef` because it is now a component host.
- Sync slot and connectivity chip: `ui-status-chip`. Connectivity S0..S5 = circle-filled/success, circle-half-left/warning, circle-half-right/warning, circle-empty/error, circle-half-bottom/info, error/error. The update-required badge is a chip (arrow-up, info). Live regions still hold only the state text.
- READMEs of sync-status and fleet-heartbeat name the primitive.

## D9 test edits (task 6.5)
1. `sync-status-slot.component.spec.ts`: the icon is read from `svg[data-icon]` inside the status region (and must be `aria-hidden="true"`) instead of the `sync-icon` glyph text. Texts and distinctness (4 states x 2 languages) unchanged.
2. `connectivity-chip.component.spec.ts`: same for the six states (6 distinct `data-icon` names, aria-hidden), instead of the glyph text. A new test (not an edit) asserts the six tones.
No behaviour assertion was edited.

## Mutation checks (9.4), each failed the suite, then restored
- Chip state text emptied (sync slot): 2 specs red.
- `autocomplete="off"` removed from the approval PIN: operator-login design spec red.
- Glyph put back in the connectivity chip: fleet-heartbeat design spec red.

## Scenario map (10.2)
| Scenario | Test file, test name |
|---|---|
| Restyle: behaviour tests unedited | D9 list above (only two icon assertions edited, none about keys, focus, live regions, routes, strings) |
| Restyle: receipt bytes unchanged | N/A for R3 (golden receipt test belongs to R2 and R5; no `packages/**` file touched) |
| Restyle: no new strings | `npm run check:i18n`: consistent; no catalogue in the diff |
| Folder free of legacy names | `operator-login.design.spec.ts`, `sync-status.design.spec.ts`, `fleet-heartbeat.design.spec.ts`: "uses no alias of the old palette" per source |
| Chip states keep their texts | `sync-status-slot.component.spec.ts`: "shows a distinct text and icon for each of the four states, in both languages"; `connectivity-chip.component.spec.ts`: "renders an icon and a text for each of the six states..." and "announces on a change of state only" |
| Chip tones | `connectivity-chip.component.spec.ts`: "maps the six states to six distinct icons and a tone each" (new) |
| Approval lock unchanged | `approval-dialog.component.spec.ts` (unedited) |
| PIN masking and auto-complete kept | `operator-login.design.spec.ts`: "keeps the PIN fields masked, numeric and without autocomplete" |
| Dialog in cashier zone | `operator-login.design.spec.ts`: "puts every field on the field recipe and every dialog on the dialog recipes" (keeps `[class.absolute]="contained()"`) |
| Rendered in a real browser, both themes | group 13, blocked (needs enrolment code and PIN) |
