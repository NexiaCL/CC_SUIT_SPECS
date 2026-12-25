# R4 report: reports and supervisor (Run 10b, 2026-12-24)

Worktree `.factory-worktrees/par10/r4/CC_SUIT_POS`, branch `par10/r4` from `par9/integration` `80a18ca`. Section 7 only, plus the lane share of 9.5, 10 and 11. Baseline measured on the base: 116 files (before the two new design specs).

## Built
- Folder specs `features/reports/reports.design.spec.ts` and `features/supervisor/supervisor.design.spec.ts` (alias-free sources, every table on `data-table`, no glyphs, numeric columns right-aligned, selected-row cue, severity tone map, no signing or register screen), written first: 8 red on the base.
- Reports: nav as a tab strip (`routerLinkActive`, `aria-current="page"`, bold plus `secondary-container`), tills list, till detail movements, variance totals and by-operator tables and sync report tables on `data-table` (numbers `text-right`, `tabular-nums` from the recipe). Row state (OPEN pending/info, CLOSED check/success, MISSING_LOCALLY warning/warning) and confirmation (CONFIRMED check/success, PROVISIONAL pending/neutral, ATTENTION warning/warning) and the sync state lines (OK/WARN/ERROR) are `ui-status-chip` with text. Selected till row: `secondary-container` + bold. Errors on the `error-container` pair, denied view in a `panel` with a warning icon.
- Attention list: severity chip (HIGH error, MEDIUM warning, INFO info), rows as bordered items, selected one on `secondary-container`. No `supervisor/signing` or `supervisor/register` screen.
- Fiscal-mode banner and the `Fiscal: MFL` chip (lane fis) already used icons, container roles and `ui-status-chip`: unchanged.
- READMEs of reports and supervisor name the primitives.

## D9 test edits (task 7.5)
1. `supervisor/attention-page.component.spec.ts`: the icon assertion read the glyph text of the first `aria-hidden` node; it now requires `svg[data-icon][aria-hidden="true"]` inside the severity chip (severity text assertion unchanged).
New, not edits: `tills-page.component.spec.ts` "shows the row state and the confirmation as chips...", and the two folder design specs.

## Mutation checks (9.5), each failed the suite, then restored
- Row state chip text emptied in the tills list: suite red.
- `text-bad` put back in the variance report: reports design spec red.

## Scenario map (10.2)
| Scenario | Test |
|---|---|
| Folder free of legacy names | both design specs, "uses no alias of the old palette" per source |
| Tables on the data-table recipe | `reports.design.spec.ts`, "puts every table on the data-table recipe" |
| Row states with text, not glyphs | `reports.design.spec.ts` "renders row states through the status chip"; `tills-page.component.spec.ts` chip test |
| Severity chip with text | `supervisor.design.spec.ts`; `attention-page.component.spec.ts` "each with an icon and a severity text" |
| Behaviour (keys, live regions, permissions) | existing specs, unedited |
| Real browser, both themes | group 13, blocked |
