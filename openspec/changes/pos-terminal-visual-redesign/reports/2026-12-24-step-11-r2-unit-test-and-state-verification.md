# Step 11 Report - Unit Tests and State Verification (lane R2)

- Date: 2026-12-24
- Change: pos-terminal-visual-redesign (section 5, plus the lane share of 9, 10, 11)
- Agent: cc-pos-agent (lane r2, Run 10), branch `par10/r2`, commit c3ac026, base 9c30524

## Commands Executed
- `npm run terminal:test`, `npm run typecheck`, `npm run lint`, `npm run terminal:build`, `npm run check:i18n`, `npm run check:design-tokens`
- `npx jest --selectProjects unit --maxWorkers=2`
- `node scripts/check-lane-ownership.mjs L8 --base 9c30524`

## Unit Test Results
- Baseline on 9c30524: 104 files, 1022 tests (same number as lane R3 measured; derived here from the final counts).
- After the lane: terminal 108 files, 1071 tests (+4 design specs with 41 tests, +8 `isZeroAmount` cases). Passed, 0 failed, 0 skipped. One full run showed the `scan-timing` p95 spec at 65 ms under a machine load of 37 to 86 (other lanes running); it passed alone and in the earlier full run.
- Red proof (5.2): with the base sources and the new specs, 17 of 41 design tests failed; the `isZeroAmount` spec failed to compile. Green after the restyle.
- Root jest unit project: 54 suites passed, 2 failed (`workspaces`, `shared-files`: known reds), 648 tests passed, 3 skipped, 2 failed. The golden receipt test is inside this run and passed; `packages/**` is not in the diff.
- typecheck 0 errors; lint 0 errors, 1 old warning (replica spec); i18n consistent; design-tokens ok.
- terminal:build: initial total 751.69 kB (r0: 746.43 kB; the 500 kB warning pre-exists), styles 41.54 kB.
- Ownership L8: 19 paths checked, 0 outside.

## D9 test edits
None. Existing tests were not edited. Added: `till.design.spec.ts`, `tender.design.spec.ts`, `receipt.design.spec.ts`, `returns.design.spec.ts`, and `isZeroAmount` cases in `till-amount-input.spec.ts` (new tests only).

## Mutation checks (9.3)
Change `text-7xl` dropped on the pay-screen change; `field text-xl` replaced by `bg-white` in `till-open`; a card-data attribute (`cvv`) in the pay-screen input. Each failed the suite (1, 2 and 1 tests), then restored. A real `autocomplete="cc-number"` input would hit the same regex; not run separately.

## Scenario map (10.2)
| Scenario | Test |
|---|---|
| Behaviour tests unedited | no existing spec in the diff (git) |
| Receipt bytes unchanged | `packages/pos-core` golden test (root jest), no file in the diff |
| No new strings | `npm run check:i18n` |
| Folder spec (till) | `till.design.spec.ts` "uses no alias..." per source |
| Pay screen sizes kept | `tender.design.spec.ts` "keeps the CFT size classes..." and existing `tender-page.customer.spec.ts` |
| Close wizard steps unchanged | existing `till-close-wizard.component.spec.ts` (unedited) |
| Variance chip with text | `till.design.spec.ts` "...variance in a chip with its text" |
| Return and refund states | `returns.design.spec.ts` (data-table, field, requesting chip, error container) |
| Rendered layout, contrast, focus | blocked (group 13) |

## Differences and notes
- Spec edit first (CLAUDE.md section 7): the requirement "refund states use a status chip" now says refund in progress is a chip and failures use the error container with an icon.
- Till and manual payment dialogs stay `fixed`: they are outside the checkout and the pay screen has no customer zone. The return quantity input inlines the field recipe because the recipe's `w-full` conflicts with `w-28`; `select-lines` quantity input is therefore not covered by the field assertion.
- No README of till, tender, receipt, returns describes visuals (14.2).

## Outcome
- Step 11 status: PASS. Blocking issues: none. Group 13 stays blocked.
