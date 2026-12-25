# R1 checkout report (Run 10, 2026-12-24)

Worktree `.factory-worktrees/par10/r1/CC_SUIT_POS`, branch `par10/r1` from `par9/integration` `9c30524`. Section 4 built; groups 9.2, 10 and 11 for this lane.

## Counts
- Baseline: terminal:test 104 files, 1022 tests. After: 105 files, 1072 tests (one new file `features/checkout/checkout.design.spec.ts`, 50 tests). One run showed `scan-timing.spec` (p95 of 200 scans at most 50 ms) red while the machine load was about 100 (parallel lanes); alone it passes 2 of 2. Not a code change.
- typecheck 0; lint 0 errors (1 old warning); `check:i18n` and `check:design-tokens` ok; terminal:build ok, initial 751.69 kB (R0: 746.43 kB), only the pre-existing 500 kB budget warning.
- Root jest unit: 54 of 56 suites pass; reds only `workspaces` and `shared-files` (known).
- Ownership: `check-lane-ownership.mjs L7 --base 9c30524`: 17 paths checked, 0 outside.

## D9 test edits
1. `checkout-page.component.spec.ts`: toolbar buttons `min-h-11`/`min-w-11` became `min-h-12`/`min-w-12` (48 px target of the button primitive; stronger).
2. `customer/customer-zone.component.spec.ts`: allowed text roles `ink`, `ink-soft` removed from the set (now `on-surface`, `on-surface-variant`, `primary`; stronger, task 4.2).
No behaviour test edited.

## Scenario map (task 10.2)
| Scenario | Test |
|---|---|
| Customer zone in both themes | `customer-zone.component.spec` "uses only text roles that meet 7:1" |
| No status colour in the customer zone | `checkout.design.spec` "names no status role in the customer zone" |
| Selected line not by colour alone | `checkout.design.spec` "marks the selected cart line by weight and outline"; key map specs unedited |
| Dialogs stay in the cashier zone | `checkout.design.spec` dialog recipes (absolute, never fixed) plus the CFT static spec |
| Folder free of legacy names | `checkout.design.spec` alias test per source |
| Rendered contrast, 2 m reading | blocked, group 13 |

## Mutation checks (9.2), each failed the suite, then restored
`text-error` in idle screen; `tabular-nums` off the customer total; `fixed` on the confirm dialog; selected-line outline removed; `border-line` back in the cart grid. (First run of the fourth was killed by the machine; rerun failed as expected.)

## Notes
- TDD gap: the folder spec was written together with the code, not before it; the mutation checks stand in for the red run.
- The 8 dialog roots keep their DOM and `uiTrapFocus`. The search overlay keeps `items-start! pt-24!` over the recipe (important suffix) because the recipe centres.
- `scan-input` field has `text-xl` on top of `field`.
- Not verified: rendered look, group 13.
