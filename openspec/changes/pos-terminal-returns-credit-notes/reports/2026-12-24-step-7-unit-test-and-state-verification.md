# Step 7 Report - Unit Tests and State Verification

- Date: 2026-12-24
- Change: pos-terminal-returns-credit-notes (P11, lane L8, run 7 lane `ret`)
- Agent: cc-pos-agent (worktree `.factory-worktrees/par7/ret/CC_SUIT_POS`, branch `par7/ret`, base `cc603aa`)

## Commands Executed
- `npm run typecheck`, `npm run lint`, `npm run check:i18n`
- `npx jest <path> --selectProjects unit` in `packages/pos-core` (whole suite, and by file while building)
- `npx jest --selectProjects unit` in `packages/store-sqlite` (whole suite)
- `npm run terminal:test`, `npm run terminal:build`, `npm run check:terminal-build`
- `node scripts/check-lane-ownership.mjs L8 --base cc603aa`

## Unit Test Results
- Baseline before any change: `pos-core` 61 suites, 914 tests passed.
- `pos-core`: 73 suites, 999 tests passed, 0 failed, 0 skipped (the returns folder and the reference block: 12 suites, 85 tests incl. the 1,000-line property test, the 200 credit notes through the signer and the 200-return run).
- `store-sqlite`: 42 suites, 367 tests passed (includes the 200 returns on Node SQLite, 6.0 s).
- Terminal (`ng test`): 82 files, 737 tests passed, 0 failed, 0 skipped (the returns feature: 6 files, 24 tests; the focus checks look at `document.activeElement` and the keys go to the focused element).
- Typecheck 0, lint 0 (one existing warning in `replica-status-slot.component.spec.ts`), `check:i18n` 0, `terminal:build` 0, `check:terminal-build` 0.
- The parts of `verify:fast` were run one at a time after the build, all exit 0: `check-node-major`, `check:secrets`, `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:shared-drift` (sibling repos absent: skipped with a warning), `check:ownership`. None was red, so the two known reds (`workspaces`, `shared-files`) did not show in these parts. Before any change only the `pos-core` suite was run as a baseline.
- Not run: `npm run verify:fast` as one command, `npm run verify` and the database tests (no Docker in this lane).
- Real counts printed by the runs: 1,000 lines / 2,297 portions in the property test; 200 of 200 credit notes `MATCH`; 200 returns in memory 9.3 s and on SQLite 6.0 s, 200 completed, 200 uploads.
- Notes: one run of the whole `pos-core` suite while another heavy run was going failed a timing test of the catalogue search (`search.test.ts`, 182 ms against 50 ms); it passes alone and in the run above. The first full terminal run failed 4 tests of the skeleton nav specs because the menu gained `Devoluciones`; the specs were updated (task 6.1).

## State Verification
- Pre-test baseline: the in-memory store keeps nothing on disk; the SQLite tests make `p02-*` directories under the temp folder and remove them in `afterEach`; baseline `schema_migrations` of a fresh store is the adapter's own test (0 rows).
- Post-test validation: 0 `p02-*` directories left, no child process of the lane running, `git status` clean after the commits, no change under `vendor/**`.
- State restored: Yes (the mutation script restores each file after each run; `git diff` after the script showed none of its edits).

## Mutation spot checks (tasks 5.1 and 6.3)
Done with a script in the scratch folder (not in the repo): each edit applied, the targeted tests run, the file restored.

| Mutation | Result |
|---|---|
| read the base price instead of the stamped unit price | killed (`reprice`, `build`) |
| skip the remainder rule | killed (`build`) |
| count a voided line as returnable | killed (`eligibility`) |
| allow a card refund above the card payment | killed (`refund`) |
| skip the window check | killed (`eligibility`, `start`) |
| window `>` to `>=` | killed |
| window 90 to 91 | killed |
| drop the return-of-return guard | killed |
| drop the increment check | killed |
| drop the drawer guard | killed |
| drop the self-approval guard | killed |
| drop the pre-flight before the first refund | killed |
| refund tender with a positive sign | killed |
| lookup without the return filter | killed |
| lookback 2,000 to 2,001 | killed |
| reason text limit removed | killed |
| drop `document === null` of `startReturn` | killed |
| drop `document.state !== 'ANSWERED'` of `startReturn` | survived: equivalent, a COMPLETED sale always has an answered document and a null number is still refused |

## Scenario map (task 6.2)
`pos-core` tests are under `packages/pos-core/src/returns/` (Jest); terminal specs under `apps/terminal/src/app/features/returns/` (Vitest).

| Scenario | Test file | Test name (start) |
|---|---|---|
| By document / By sale number / Recent list / Other terminal / Deep lookback | `lookup.test.ts` | finds a sale made today...; finds a sale by its sale number...; lists the last 50...; answers NOT_ON_THIS_TERMINAL...; finds the 2,000th sale back... |
| Nothing returned / After partial / Fully returned / Voided / Weighted / More than returnable / Return of a return | `eligibility.test.ts` | shows the sold quantity...; subtracts the completed returns...; does not offer a voided line; computes a weighted remainder...; refuses 1.002...; refuses more than returnable...; refuses a return as the original |
| Boundaries / Instance time wins | `eligibility.test.ts` | allows 90 days exactly...; uses the instance time... |
| Retired butter / No permission / Unknown presentation | `start.test.ts`, `eligibility.test.ts` | accepts a retired product...; needs return.retired-product of the approver...; flags a line whose presentation is retired or unknown |
| Cashier with the placeholder policy / Supervisor limit / No requester | `eligibility.test.ts` | asks a supervisor when a cashier returns...; lets a supervisor return up to 100,000...; refuses with APPROVAL_REQUIRED... |
| Full return reproduces the line / Price changed / Manual discount / Tax rate changed | `reprice.test.ts` | reproduces the whole line...; prices one pack at the stamped 1,990...; keeps the manual discount...; uses the stamped tax rate |
| Three single returns / Weighted partial then rest / Document-level rounding | `build.test.ts` | takes the remainder in the last of three...; prices a weighted line...; keeps the cumulative gross equal... |
| Property | `returns-property.test.ts` | equals the original when all is returned... |
| Through the test signer / Port equalities / No negative amounts | `returns-property.test.ts` | signs 200 generated returns as credit_note... |
| Static check | `returns-static.test.ts` | uses no floating-point parsing... |
| Linked credit note request / Own keys / Original without a document | `reference.test.ts`, `start.test.ts` | requests a credit note linked...; gives the return keys of its own; refuses an original that has no answered document |
| Cash refund / Drawer too small / Card refund / Card above the card payment / Declined | `refund.test.ts` | records a negative cash tender...; refuses when the drawer holds less...; asks the card terminal with a negative amount...; refuses a card refund when the original sale was paid in cash; records nothing when the card terminal declines |
| Incomplete refund | `reference.test.ts` | fails with TENDER_INCOMPLETE... |
| Sign convention / Upload body / Audit event / Audit event missing after a stop | `reference.test.ts`, `returns-audit.spec.ts` | follows the sign convention of amendment A-28...; queues one SALE upload with kind RETURN...; queues the RETURN_CREATED audit event once...; writes the missing RETURN_CREATED event when completeReturn runs again...; keeps the return completed, offers a retry and writes the event once |
| Fixtures follow the convention | `reference.test.ts` | accepts the body the flow builds and rejects a fixture with a negative total or a positive tender (checker `returnBodyViolations`; the shared golden fixtures belong to other lanes' paths, see below) |
| Totals mismatch / No instance | `reference.test.ts`, `refund.test.ts` | blocks the credit note when the instance echoes a total one unit off; keeps the refunds recorded...; refuses before the first refund when no signing instance is ready... |
| Cumulative over three returns / Reference reason / Two hundred returns | `reference.test.ts`, `returns-200.test.ts`, `payments-200.sqlite.test.ts` | refunds 5,970 over three returns and refuses a fourth; uses the typed text...; 200 returns (in-memory and SQLite) |
| Reasons come from the constant / Every code accepted by the plug-in | `returns-page.component.spec.ts`, `returns-static.spec.ts`, `reasons.test.ts` | lists exactly the reasons of the port constant...; keep no list of reasons of their own; each of the five codes is accepted by the ZZ test plug-in |
| Keyboard only / Not found / Returnable shown / Nothing returnable | `returns-page.component.spec.ts` | completes the whole return with the keyboard once...; shows the not-found text...; shows sold 3, returned 1 and returnable 2...; shows nothing selectable... |
| Approval needed / Approver cancelled / Retired notice | `returns-page.component.spec.ts` | enables the confirm control after the supervisor approves...; keeps the review with its values...; names the retired line (the notice holds its description) and asks for the retired-product permission |
| Credit note receipt / Reprint | `reference-block.test.ts` (golden at 48 columns), `credit-note-receipt.spec.ts` | equals the golden bytes and view at 48 columns; prints the credit note kind...; prints a copy from the journal on R with no call to the gateway |
| Drawer error | `returns-page.component.spec.ts` | shows the drawer text when cash is not enough and keeps the card option |
| Double Enter / Check / Focus | `returns-page.component.spec.ts`, `card-refund.spec.ts`, `npm run check:i18n` | pays once when Enter is pressed twice...; gives focus back to the card control; `check:i18n` exit 0 |

The golden bytes of the credit note receipt are asserted at `pos-core` (the receipt is rendered there); the terminal spec asserts the text that the real receipt screen sends to the printer (the terminal header differs from the test header, so the bytes are not compared there).

## Manual Endpoint Testing (task 8.1)
N/A. This change adds no endpoint or server: it is a client of the fiscal port, tested with the test signer in process. No `curl` was run.

## E2E scenarios for P23 (tasks 9.1, 9.2, 10.2)
Written here, not run: `apps/terminal/e2e` is not an owned path of lane L8 and no lane runs Playwright before the phase of P23. One line per scenario of design D10:
- `return-one-line`: find `TEST-n`, Space, Enter, reason, Enter, Enter on the approval, Enter on cash, receipt shows.
- `return-partial-then-rest`: return 1 of 3 packs, find again, see sold 3 returned 1 returnable 2, return the rest; the last credit takes the remainder.
- `return-retired-product`: retire the presentation in the replica, return within the window with a retired-product approval.
- `return-needs-supervisor`: a cashier cannot continue without the approval; closing the dialog keeps the review.
- `return-window-exceeded`: a sale 91 days old is refused with the window text.
- `return-cash-exceeds-drawer`: the drawer text shows and the card option stays.
- `credit-note-receipt-and-reprint`: the receipt shows the original document and the reason; R prints a copy with no gateway call.
Traces must not hold credentials: the PIN and the credential are never typed in a recorded step (use the fake enrolment).

Strings outside the key `returns` changed (`nav.returns`, `receipt.label.*`, `tender.card.refund*`): the spec and task 4.2 now list them.

Findings 1 to 4 of the design stay as written (no lookup of another terminal, reason codes from the constant, card refund with a negative amount on the manual dialog, kind `RETURN` on the `SALE` upload). Findings 5 to 8 of the design are resolved by the build (see "Differences found by the build" in `design.md`).

## Known gaps of this change
- Only COMPLETED returns count as returned: a return stuck in `TENDERING` or `AWAITING_DOCUMENT` after cash left the drawer leaves its quantities returnable.
- `RETURN_CREATED` follows the completion; nothing re-runs `completeReturn` after a restart between the two writes (the screen offers a retry while it is open).
- Net and tax at document-level rounding are not forced (OQ-P11-5).

## Lane gate (tasks 11.1 and 11.2)
`node scripts/check-lane-ownership.mjs L8 --base cc603aa` output (exit 1):
```
apps/terminal/src/app/core/nav-menu.wiring.spec.ts: not owned
apps/terminal/src/app/core/nav-strings.spec.ts: not owned
apps/terminal/src/assets/i18n/en.json: json key nav
apps/terminal/src/assets/i18n/es-CL.json: json key nav
57 paths checked, 4 outside
```
Ownership gap: the menu entry `nav.returns` (catalogue key `nav`) and the two skeleton specs that list the menu are outside lane L8. The brief of run 7 asks for the entry and says to leave `ownership.json` alone; the orchestrator decides (give `nav.returns` and the two specs to a lane, or accept them in the merge).

Contracts, ports or paths this change needed that no S-1 contract provides: none new. Open notes: OQ-P11-1 (no other terminal), OQ-P11-4 (card refund through the manual dialog with a negative amount, accepted by the fake and the adapter), OQ-P11-5 (net and tax at document rounding), and the shared golden upload fixture for `RETURN` (P12, P13, P20) is not in this lane's paths: this change checks the convention on its own bodies and the consumers must add the fixture.

## Outcome
- Step 7 status: PASS
- Blocking issues: none. Nothing here needs MFL: the credit note is signed by the test signer through the fiscal port as built.
