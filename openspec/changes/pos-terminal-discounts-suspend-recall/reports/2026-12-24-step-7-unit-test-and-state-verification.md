# Step 7 Report - Unit Tests and State Verification

- Date: 2026-12-24
- Change: pos-terminal-discounts-suspend-recall (P08)
- Agent: cc-pos-agent (lane `p08` of run 6, worktree `.factory-worktrees/par6/p08/CC_SUIT_POS`, branch `par6/p08`, base `19e76d6`)

## Commands Executed
- `npm run verify:fast` at the base, before any change (0.2)
- `npx ng test --no-watch --include <spec>` per spec while building; `npx ng test --no-watch` (= `npm run terminal:test`) at the end
- `npm run typecheck`, `npm run lint`, `npm run check:i18n`, `npm run terminal:build`, `npm run check:terminal-build`
- `node scripts/check-lane-ownership.mjs L7 --base 19e76d6`
- a by-hand mutation script (run from the scratch folder, nothing left in the repo)

## Unit Test Results
- Targeted tests (new): client 13, discounts 13, suspend 8, own recall 15, store-wide recall 17, dialogs 4 = 70 passed
- Terminal suite (`npm run terminal:test`): 59 files, 578 passed, 0 failed, 0 skipped
- Typecheck, lint, `check:i18n`: pass. `terminal:build` exit 0, `check:terminal-build` ok, none of `branch-server-fake`, `createInMemoryFetch`, `completeWithTestSigner` is in `apps/terminal/dist`
- `verify:fast` at the base: stops at the root Jest run with 4 failing suites that do not touch this change (`tests/scaffold/workspaces.test.ts`, `tests/terminal/capacitor.test.ts`, `tests/shared/shared-files.test.ts`, `tests/terminal/terminal-serve.test.ts`: nvmrc and sibling clones, `cap sync` diff, port bind). They fail on the untouched base; this change touches no package.
- Notes: TDD was strict for the discount, suspend, recall and store-wide files only in part: `suspended-sales.client.ts` was written before its spec in the same session and then checked by mutation (below); the other specs and files were written together and run until green, so a red run of every test was not recorded.

## Scenario map (6.2)
| Scenario | Test file | Test name |
|---|---|---|
| 5 percent on two packs; Keyboard path | discount.spec.ts | 5 percent on two packs gives 1890.5000, 3781.0000 and 3781 / 3177 / 604, by the keyboard alone |
| Marker | discount.spec.ts | shows the promotion tag on a line priced by a master override; shows the marker "5 %" on a line with a manual discount and no promotion tag |
| Change and remove | discount.spec.ts | F4 on a discounted line offers change and remove; remove restores 1990.0000, change replaces the value |
| 10 percent on three packs | discount.spec.ts | a cashier above the limit needs the approval: 10 percent on three packs gives 5373 / 4515 / 858 and records it |
| No approval available | discount.spec.ts | without a requester the approval error shows and nothing changes |
| Denied | discount.spec.ts | an unknown role is denied with the not-allowed text and nothing changes |
| Requester cancelled | discount.spec.ts | a requester that returns null ... keeps the dialog open with the entered values |
| Out of range | discount.spec.ts | shows the invalid-value text and keeps focus on the value for 0, 101 percent and an amount equal to the price |
| Worse than the promotion | discount.spec.ts | refuses a discount worse than the master promotion and keeps the promotion |
| Tender captured; Double Enter | discount.spec.ts | is disabled with the reason once a tender is captured, and offers the return to the cart before the first tender; applies once on a double Enter |
| Stored (PRICE_MATCH) | discount.spec.ts | carries the reason PRICE_MATCH into the upload body of the completed sale |
| Reason codes and strings | checkout-strings.spec.ts, `check:i18n` | has every dynamic key in es-CL / en |
| Offline recall is local only | recall-store.spec.ts | with the server stopped only the local group shows, the text shows and no claim is sent |
| Cloud answers NOT_SUPPORTED | recall-store.spec.ts | a cloud receiver that answers NOT_SUPPORTED gives local only |
| Slow server does not block | recall-store.spec.ts | a slow server does not block the local group ... |
| Recall at another lane | recall-store.spec.ts | rebuilds it as a new sale (new sequence and UUID, same presentations and quantities) ... |
| Prices recalculated | recall-store.spec.ts | shows "prices were recalculated" when the replica of the recalling terminal has another price |
| Cashier without the permission | recall-store.spec.ts | a cashier without the permission: the claim is released ... |
| Not transferable | recall-store.spec.ts | a sale with null items is not transferable and its claim is released at once |
| Unknown presentation | recall-store.spec.ts | an unknown presentation cancels the new draft, releases the claim and names the code |
| Complete fails | recall-store.spec.ts | when the completion fails 3 times the new draft stays saved ... |
| Two terminals; Lease expired | recall-store.spec.ts | B is granted, C sees heldBy with the holder and no draft; after the lease C is granted |
| Recalled elsewhere; Keep it; Never published | recall-store.spec.ts | offers the cancel with the lines shown, and on confirmation cancels ...; Escape keeps the sale suspended; never offers a sale that was never published; Enter on "Keep it" or on "No" never runs the destructive answer |
| Against the in-memory server; Wrong owner; Version 426; Route table; No secrets in logs | suspended-sales.client.spec.ts | runs publish, list, claim, release and complete ...; surfaces REJECTED when terminal B publishes ...; maps a 426 to REJECTED ...; uses the route table of routes.json ...; logs nothing during a full cycle |
| Version 426 in the dialog | recall-store.spec.ts | a 426 shows "update required" and the local group still works |
| Suspend with a label | suspend.spec.ts | suspends with the label, clears the cart, returns focus to the scan field and publishes version 1 after the commit |
| Branch server down; No branch server | suspend.spec.ts | keeps the suspension when the publish fails ...; makes no request and shows no error ... |
| Empty cart; Tender captured; From tendering | suspend.spec.ts | disables F6 on an empty cart and with a captured tender; from TENDERING with no tender asks to return to the cart, then suspends |
| Retry cadence | suspend.spec.ts | runs retryPublish every 60 s, at most 5 sales per run; handles at most 5 sales in one run |
| No instance; Completed after the instance returns | suspend.spec.ts | suspends a sale that cannot get a document, recalls it ... and completes it once with the original key |
| Order and content | recall-local.spec.ts | lists the suspended sales newest first ... |
| Recall an unpublished sale | recall-local.spec.ts | recalls an unpublished sale locally with no network call and fills the cart |
| Cancel a suspended sale | recall-local.spec.ts | cancels a suspended sale after the confirmation and keeps its sequence used; Delete asks, Enter confirms the cancel ... |
| Recalled with a changed price; Active till | recall-local.spec.ts | re-prices on recall ...; puts the active till on a sale suspended under another till |
| Recalling while the cart has lines | recall-local.spec.ts | refuses to recall while the cart has lines; disables F7 while the cart has lines ... |
| Normal; Held by another; Server silent; Re-suspend | recall-local.spec.ts | claims, resumes and completes the claim ...; is refused when another terminal holds a live claim ...; resumes locally when the server is silent; publishes version 2 when the resumed sale is suspended again |
| Loading and error states, keyboard only, focus and live regions | recall-local.spec.ts, p08-dialogs.spec.ts | F7 lists the own sales, arrows move, Enter recalls ...; shows an error with a retry ...; focus and announcement tests |

## Mutation spot checks (5.2 and 6.3), restored after each
| Mutation | Result |
|---|---|
| publish a summary before the suspension commits | caught (suspend.spec.ts) |
| a 409 `DENIED` is never read (second claim looks granted) | caught (recall-store.spec.ts) |
| complete the claim before saving the rebuilt draft | caught (recall-store.spec.ts) |
| skip the `sale.recall.any` permission check | caught (recall-store.spec.ts) |
| resume an own sale the list showed as held by another terminal (local guard flipped; test: the link drops before Enter) | caught (recall-local.spec.ts). A first version of this mutant survived because the claim route denied it too; the test with the link down closed that gap |
| Enter on a button of a confirmation runs the overlay answer | caught (recall-store.spec.ts) |
| the completion warning only on the closed dialog | caught (recall-store.spec.ts, assertive region of the page) |
| the false "recalled elsewhere" prompt after a re-suspend | caught (recall-local.spec.ts) |
| retry comparison `<` changed to `<=` | caught (suspend.spec.ts) |
| drop the guard "cart has lines" of recall | caught (recall-local.spec.ts) |
| retries per run 5 changed to 6 | caught (suspend.spec.ts) |
| drop the `DENY` check of the discount | caught (discount.spec.ts) |

## Playwright scenarios for P23 (9.1, 9.2) and the residual risk (10.2)
Design D9, by name: `discount-within-limit`, `discount-needs-approval`, `suspend-and-recall-same-lane`, `recall-at-another-lane`, `recall-denied-held-by-other`, `offline-recall-local-only`, `blocked-sale-suspended-then-completed`. `apps/terminal/e2e/` is outside lane L7, so no spec file was written and none was run. Traces must not hold credentials: the fake enrolment is used, the PIN and the credential are never typed into a recorded step.
Defects found by the review and fixed (2026-12-24): Enter on "Keep it" or "No" ran the destructive answer (the overlays now answer from a button only, "Keep it" is focused first); the completion warning was set on the closed dialog (now on the screen notice); a recalled-then-re-suspended own sale was offered for cancellation as "recalled elsewhere" (the design's fallback is built: a sale suspended more than once is not offered by absence and resumes locally on a 404). Open for E5: the re-list rule of D12.
Residual double-completion risk (E5 D12): when the server is silent an own published sale resumes locally without a claim, so another terminal could still recall and complete the entry. The cloud ingest sees two different sales (different keys), never one counted twice. Accepted; the test "resumes locally when the server is silent" states it.

## Manual endpoint testing (8.1)
N/A: this change adds no endpoint or server; it is a client of routes 5 to 9 tested against a fake of the branch server. No branch server dev container was running, so no `curl` was made.

## Needed but not in an S-1 contract (11.2)
1. E5 D12 re-list rule for a publish with a higher version after a completed claim (design, differences item 2).
2. An amount limit for `sale.discount.apply` in the policy table (differences item 4).
3. A re-stamp and a till change on resume in P01 (differences item 3).
4. Three menu entries when `pos-terminal-navigation-menu` meets this change (differences item 9).

## Database State Verification
- Pre-test baseline: no database is used by this change.
- Post-test validation: no change under `vendor/**`, `git status` clean, no leftover process or file (the mutation script lived in the scratch folder).
- State restored: Yes (nothing to restore)

## Lane gate
`node scripts/check-lane-ownership.mjs L7 --base 19e76d6` -> `34 paths checked, 0 outside`

## Outcome
- Step 7 status: PASS
- Blocking issues: none. Open for the integration: the E5 re-list rule and the menu entries above.
