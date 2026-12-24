# Steps 5.5, 7.2 and 8 leftovers - scenario map and what only needs test runs

- Date: 2026-12-22
- Change: pos-terminal-checkout-ui
- Agent: cc-pos-agent, lane par-ver (worktree `.factory-worktrees/par/ver/CC_SUIT_POS`, branch `par/ver`, head `4d2594d`)
- Two specs added in this lane sit in folders owned by other lanes (`features/checkout/` L7, `features/receipt/` L8): new files only, no edit of an existing file.
- Machine: shared with the three other parallel lanes; load average 55 to 75 during the runs. Node 22.22.3.

## Commands Executed
`npm run terminal:test` (53 files, 508 passed, 0 skipped); `npm run test:unit --workspace @cc-suit/store-sqlite` run as its parts (crash 8 passed 1 failed, unit 349 passed, see the P02 report); the `verify:fast` components of the P02 report.

## 7.2 Scenario to test map (79 scenarios, four specs)
Mapping method: every scenario of `specs/*/spec.md` was matched to the test whose name and body best fit its WHEN and THEN lines (a scored name search, then by hand). Rows ending in `~` had a weak name match and were checked by hand against the WHEN/THEN text; the other rows were matched by name only and not re-read line by line. A scenario with no test of its own would be written `GAP`; there is none.

Rows where the first-pass name match was replaced by a hand-chosen test (10: Each key, Reserved function keys, Large and small, Check, Prefix, Search and add, Slash inside a code, Empty cart, Not in the bundle, A provider is used).

| Capability | Scenario | Test (file:line, test name) |
|---|---|---|
| checkout-accessibility-and-i18n | Each key | `apps/terminal/src/app/features/checkout/checkout.keymap.spec.ts:49` "runs each key in its condition" |
| checkout-accessibility-and-i18n | Focus returns | `apps/terminal/src/app/features/checkout/checkout-page.component.spec.ts:74` "returns focus to the scan field after the search overlay, the editor and a confirmation close" |
| checkout-accessibility-and-i18n | Reserved function keys | `apps/terminal/src/app/features/checkout/checkout.keymap.spec.ts:23` "never uses the keys left to the browser and the shell" |
| checkout-accessibility-and-i18n | Buttons mirror keys | `apps/terminal/src/app/features/checkout/checkout-page.component.spec.ts:102` "mirrors every command with a button that shows its key and has a 44 by 44 target" |
| checkout-accessibility-and-i18n | Added line | `apps/terminal/src/app/features/checkout/checkout-page.component.spec.ts:60` "announces additions in the polite region and errors in the assertive one" ~ |
| checkout-accessibility-and-i18n | Error | `apps/terminal/src/app/features/checkout/checkout-page.component.spec.ts:60` "announces additions in the polite region and errors in the assertive one" ~ |
| checkout-accessibility-and-i18n | Grid semantics | `apps/terminal/src/app/features/checkout/checkout-page.component.spec.ts:23` "renders the grid roles and aria-rowcount 4 for 3 active lines and 1 voided" |
| checkout-accessibility-and-i18n | Parity with the P01 vectors | `apps/terminal/src/app/features/checkout/format-parity.spec.ts:37` "${vector.id}: throws ${vector.code}" |
| checkout-accessibility-and-i18n | Examples | `apps/terminal/src/app/features/checkout/format-parity.spec.ts:49` "spec examples: 5970 and 1234567.5" |
| checkout-accessibility-and-i18n | Quantity | `apps/terminal/src/app/features/checkout/checkout-page.component.spec.ts:49` "shows quantity with unit, unit price, gross and the base quantity of the detail row (es-CL)" ~ |
| checkout-accessibility-and-i18n | Bad input | `apps/terminal/src/app/features/checkout/checkout-strings.spec.ts:44` "shows a dash for a text that is not a decimal string" ~ |
| checkout-accessibility-and-i18n | Large and small | `packages/pos-core/src/checkout/format.test.ts:90` "formats 999999999999.99 and 0.01 with 2 digits for en" |
| checkout-accessibility-and-i18n | No Number conversion | `apps/terminal/src/app/features/checkout/checkout-static.spec.ts:40` "never converts through Number, parseFloat, unary plus or toFixed" |
| checkout-accessibility-and-i18n | Loading | `apps/terminal/src/app/features/checkout/checkout-page.component.spec.ts:119` "shows the loading state and a disabled scan field while the store opens" |
| checkout-accessibility-and-i18n | Load failure | `apps/terminal/src/app/features/checkout/checkout-page.component.spec.ts:135` "shows a load failure with a retry button that reopens" |
| checkout-accessibility-and-i18n | Buttons disabled while running | `apps/terminal/src/app/features/checkout/checkout-page.component.spec.ts:151` "disables the command buttons while an operation runs" |
| checkout-accessibility-and-i18n | Check | `npm run check:i18n` (exit 0, output in the report) |
| checkout-accessibility-and-i18n | Literal text | `apps/terminal/src/app/features/checkout/checkout-static.spec.ts:74` "renders no literal text node with letters" |
| checkout-scan-and-lines | Burst | `apps/terminal/src/app/features/checkout/checkout.service.lines.spec.ts:36` "a burst of 20 scans in one tick gives 20 lines in order, in the screen and in the store" ~ |
| checkout-scan-and-lines | Write fails | `apps/terminal/src/app/features/checkout/checkout.service.lines.spec.ts:67` "a write failure keeps the cart, shows checkout.error.notSaved and the next scan works" |
| checkout-scan-and-lines | Draft created by the first line | `apps/terminal/src/app/features/checkout/checkout.service.lines.spec.ts:19` "creates no sale and uses no sequence while nothing is scanned" |
| checkout-scan-and-lines | Sale takes the active till | `apps/terminal/src/app/features/checkout/checkout.service.lines.spec.ts:104` "takes the tillId of the active till, and null without a till context" |
| checkout-scan-and-lines | Sequence after the first line | `apps/terminal/src/app/features/checkout/checkout.service.lines.spec.ts:19` "creates no sale and uses no sequence while nothing is scanned" |
| checkout-scan-and-lines | Plain scan | `apps/terminal/src/app/features/checkout/checkout.service.scan.spec.ts:9` "plain scan adds the butter with quantity 1" ~ |
| checkout-scan-and-lines | Prefix | `apps/terminal/src/app/features/checkout/checkout.service.scan.spec.ts:16` "prefix 3* gives entered 3 and base quantity 0.750000" |
| checkout-scan-and-lines | Prefix on a price-embedded code | `apps/terminal/src/app/features/checkout/checkout.service.scan.spec.ts:29` "refuses a prefix on a scale-embedded code and adds no line" |
| checkout-scan-and-lines | Unknown code | `apps/terminal/src/app/features/checkout/checkout.service.scan.spec.ts:48` "an unknown code shows the code, logs 1 event, queues 1 AUDIT_EVENT and keeps no sale" |
| checkout-scan-and-lines | Long code | `apps/terminal/src/app/features/checkout/checkout.service.scan.spec.ts:62` "a 300-character code is shown cut to 64 characters, is not recorded and does not crash" |
| checkout-scan-and-lines | Scanner port and keyboard | `apps/terminal/src/app/features/checkout/checkout.service.scan.spec.ts:77` "the scanner port and the keyboard end in the same path" |
| checkout-scan-and-lines | Search and add | `apps/terminal/src/app/features/checkout/checkout.service.flow.spec.ts:12` "lists results, moves with the arrows and adds the highlighted one" |
| checkout-scan-and-lines | Slash inside a code | `apps/terminal/src/app/features/checkout/checkout.keymap.spec.ts:62` "does not run them in a wrong condition" |
| checkout-scan-and-lines | No results | `apps/terminal/src/app/features/checkout/checkout.service.flow.spec.ts:38` "no results shows nothing to add and Enter does nothing" ~ |
| checkout-scan-and-lines | Stable weight | `apps/terminal/src/app/features/checkout/checkout.service.edit.spec.ts:33` "a stable 1.500 gives entered 1.500, base 1.500000 and gross 3735" |
| checkout-scan-and-lines | Unstable then stable | `apps/terminal/src/app/features/checkout/checkout.service.edit.spec.ts:46` "unstable twice then stable uses the stable reading after 3 reads" |
| checkout-scan-and-lines | Scale offline | `apps/terminal/src/app/features/checkout/checkout.service.edit.spec.ts:68` "scale offline opens typed-weight mode; 1.502 is refused and 1.505 accepted" |
| checkout-scan-and-lines | Edit to 4 | `apps/terminal/src/app/features/checkout/checkout.service.edit.spec.ts:99` "editing the butter to 4 gives gross 7960 and updates the totals" |
| checkout-scan-and-lines | Fraction on a fixed presentation | `apps/terminal/src/app/features/checkout/checkout.service.edit.spec.ts:108` "2.5 on a fixed presentation is refused with the FIXED_QUANTITY_NOT_WHOLE text and the line is unchanged" |
| checkout-scan-and-lines | Void with confirm | `apps/terminal/src/app/features/checkout/checkout.service.edit.spec.ts:115` "void with confirm voids the line, hides it from the active list and counts it" ~ |
| checkout-scan-and-lines | Void cancelled | `apps/terminal/src/app/features/checkout/checkout.service.edit.spec.ts:127` "void cancelled changes nothing" ~ |
| checkout-scan-and-lines | Void above the limit | `apps/terminal/src/app/features/checkout/checkout.service.edit.spec.ts:146` "a void above the limit with an approval voids the line and records the approval in the sale" |
| checkout-scan-and-lines | Reload with a draft | `apps/terminal/src/app/features/checkout/checkout.service.flow.spec.ts:67` "a reload with a draft of 2 lines resumes the same sale id with its lines" ~ |
| checkout-scan-and-lines | A sale already in payment | `apps/terminal/src/app/features/checkout/checkout.service.flow.spec.ts:139` "a draft in TENDERING or AWAITING_DOCUMENT navigates to pay and is not loaded into the cart" |
| checkout-scan-and-lines | Empty drafts | `apps/terminal/src/app/features/checkout/checkout.service.flow.spec.ts:90` "cancels 3 empty drafts silently and opens no dialog" |
| checkout-scan-and-lines | Discard | `apps/terminal/src/app/features/checkout/checkout.service.flow.spec.ts:106` "discard asks for confirmation, cancels the draft and keeps the sequence used" |
| checkout-scan-and-lines | Pay | `apps/terminal/src/app/features/checkout/checkout.service.flow.spec.ts:121` "F9 saves TENDERING and navigates once, even when pressed twice in the same tick" |
| checkout-scan-and-lines | Double press | `apps/terminal/src/app/features/checkout/checkout-page.component.spec.ts:164` "a double press of F9 runs once" ~ |
| checkout-scan-and-lines | Empty cart | `apps/terminal/src/app/features/checkout/checkout.service.flow.spec.ts:132` "an empty cart does not go to pay and canPay is false" |
| checkout-speed-and-offline-run | Bound | `apps/terminal/src/app/features/checkout/scan-timing.spec.ts:101` "p95 of 200 scans over 50,000 presentations and 100,000 price entries is at most 50 ms (in-memory store)" |
| checkout-speed-and-offline-run | The test is labelled | `apps/terminal/src/app/features/checkout/scan-timing.spec.ts:101` "p95 of 200 scans over 50,000 presentations and 100,000 price entries is at most 50 ms (in-memory store)" |
| checkout-speed-and-offline-run | The measurement is not trivially zero | `apps/terminal/src/app/features/checkout/scan-timing.spec.ts:108` "a store slowed by 10 ms per write gives a p50 of at least 10 ms (the measurement is not trivially zero)" |
| checkout-speed-and-offline-run | Script counts | `apps/terminal/src/app/features/checkout/testing/offline-script.spec.ts:18` "has 20 sales with a manual discount, 4 of them 10 percent and approved (50, 100, 150, 200)" |
| checkout-speed-and-offline-run | Stored | `apps/terminal/src/app/features/checkout/testing/offline-200.spec.ts:62` "holds 200 PENDING queue entries at level 0 with 200 distinct keys" |
| checkout-speed-and-offline-run | Stamps and the butter case | `apps/terminal/src/app/features/checkout/testing/offline-200.spec.ts:72` "stamps every active line and shows 0.750000 for the butter 3 x 250 g sale" |
| checkout-speed-and-offline-run | Totals match the port | `apps/terminal/src/app/features/checkout/testing/offline-200.spec.ts:101` "matches the totals of the document against the sale 200 times and never touches the network" |
| checkout-speed-and-offline-run | No network | `apps/terminal/src/app/features/checkout/testing/offline-200.spec.ts:101` "matches the totals of the document against the sale 200 times and never touches the network" ~ |
| checkout-speed-and-offline-run | Arrival exactly once | `apps/terminal/src/app/features/checkout/testing/offline-200.spec.ts:107` "drains the 200 SALE entries into the reference server: ALREADY_KNOWN x200 the second time and a high-water mar" |
| checkout-speed-and-offline-run | Restart in the middle | `apps/terminal/src/app/features/checkout/testing/offline-200.spec.ts:115` "gives the same final counts when the script stops after sale 100 and a new session continues on the same store" ~ |
| checkout-speed-and-offline-run | Time guard | `apps/terminal/src/app/features/checkout/testing/offline-200.spec.ts:111` "finishes within ${IN_MEMORY_BUDGET_MS / 1000} s (a guard against a quadratic loop)" ~ |
| checkout-speed-and-offline-run | Not in the bundle | `npm run terminal:build` and `check:terminal-build` (task 5.6, report 2026-12-15) |
| checkout-speed-and-offline-run | Order | `apps/terminal/src/app/features/checkout/testing/complete-with-test-signer.spec.ts:29` "records the tender, journals the request, journals the answer and completes, in that order" |
| checkout-start-gate-and-wiring | Reasons in order | `apps/terminal/src/app/features/checkout/checkout-gate.spec.ts:46` "shows the first failing reason in order: start gate, replica, till" |
| checkout-start-gate-and-wiring | Default is closed | `apps/terminal/src/app/features/checkout/checkout-gate.spec.ts:40` "is closed by default with reason NO_OPERATOR and a disabled scan field" |
| checkout-start-gate-and-wiring | Sale in progress | `apps/terminal/src/app/features/checkout/checkout-gate.spec.ts:66` "a sale in progress is not blocked when the replica becomes BLOCK" |
| checkout-start-gate-and-wiring | Warning level | `apps/terminal/src/app/features/checkout/checkout-gate.spec.ts:83` "a WARN level allows selling and shows no banner" |
| checkout-start-gate-and-wiring | Stale block with the tenant policy | `apps/terminal/src/app/features/checkout/checkout-gate.spec.ts:59` "stale replica with an empty cart blocks the start and tells the cashier to connect" |
| checkout-start-gate-and-wiring | Ignored scans are counted | `apps/terminal/src/app/features/checkout/checkout-gate.spec.ts:89` "counts the scans ignored while closed and adds no line" |
| checkout-start-gate-and-wiring | The banner is announced | `apps/terminal/src/app/features/checkout/checkout-gate.spec.ts:105` "the banner has role alert" ~ |
| checkout-start-gate-and-wiring | Base URL choice | `apps/terminal/src/app/features/checkout/checkout-replica.spec.ts:101` "uses the branch server through createLanFetch when the configuration has one" |
| checkout-start-gate-and-wiring | Trigger cadence | `apps/terminal/src/app/features/checkout/checkout-replica.spec.ts:145` "calls requestSync 11 times over ten 15 s ticks (start and ten ticks)" |
| checkout-start-gate-and-wiring | Throttled | `apps/terminal/src/app/features/checkout/checkout-replica.spec.ts:163` "waits at least the Retry-After of a throttled run" ~ |
| checkout-start-gate-and-wiring | Auth recovery | `apps/terminal/src/app/features/checkout/checkout-replica.spec.ts:173` "recovers the authorisation once and repeats the sync once on AUTH_REQUIRED" ~ |
| checkout-start-gate-and-wiring | No own LAN proof | `apps/terminal/src/app/features/checkout/checkout-static.spec.ts:81` "contains no proof, body hash or key registration of its own" |
| checkout-start-gate-and-wiring | Cache refresh | `apps/terminal/src/app/features/checkout/checkout-replica.spec.ts:201` "has no cache before the replica holds a page, creates it after, and refreshes it so a scan sees the new price" |
| checkout-start-gate-and-wiring | The page can wait for the runtime | `apps/terminal/src/app/features/checkout/checkout.providers.spec.ts:13` "resolves and calls ready() of the runtime when it is called outside an injection context" |
| checkout-start-gate-and-wiring | No credential | `apps/terminal/src/app/features/checkout/checkout-replica.spec.ts:90` "builds nothing and sends nothing without a credential" ~ |
| checkout-start-gate-and-wiring | Static check | `apps/terminal/src/app/features/checkout/checkout-static.spec.ts:95` "every inject of the four contracts passes { optional: true }" ~ |
| checkout-start-gate-and-wiring | A provider is used | `apps/terminal/src/app/features/checkout/checkout-gate.spec.ts:33` "is open with every input open: no banner and the scan field is enabled" |
| checkout-start-gate-and-wiring | A command is added | `apps/terminal/src/app/features/checkout/checkout-commands.page.spec.ts:23` "an extra command on F6 shows a button and the key runs it" ~ |
| checkout-start-gate-and-wiring | Key conflict | `apps/terminal/src/app/features/checkout/checkout.commands.spec.ts:22` "refuses two commands on one key and names the key" ~ |

Rows whose evidence is a command, not a test: "Check" (`npm run check:i18n`, exit 0) and "Not in the bundle" (`terminal:build` and `check:terminal-build`, task 5.6, report of 2026-12-15; not re-run in this pass). "Large and small" is covered by the pos-core test that the spec itself cites.

## 5.5 Not done: blocked by the SQLite fiscal journal
The 200-sale run on the Node SQLite adapter needs the document half (`requestDocument` through the test signer). `packages/store-sqlite/src/repositories/fiscal-journal.sqlite.ts` is still the `NOT_IMPLEMENTED` stub (aggregate of P24, area `fiscal`). The tender half runs on SQLite (`store-sqlite/tests/store/payments-200.sqlite.test.ts`, passing), and that file holds a sentinel test ("the document half still waits for the SQLite fiscal journal: remove this test and run the whole script when it exists") that fails the day the journal exists. 5.5 stays open until then.

## 8 State and runs
- 8.1 Baseline: temporary store folders `p02-*`: 0; `schema_migrations` of a fresh store file: the table does not exist before `migrate()` (0 rows). After the runs: 0 folders, no leftover process.
- 8.3 `npm run test:slow --workspace @cc-suit/store-sqlite` cannot run: the package has no `test:slow` script (the earlier report of 2026-12-15 says the same, and design line 93 says the Jest `slow` project was not needed). What it was meant to run is the SQLite 200-sale run, which is 5.5. 8.3 is therefore tied to 5.5, left open, and its text in `tasks.md` carries that note. The SQLite unit project of the store (349 passed) and its conformance blocks (78 passed) did run.
- 8.4 `verify:fast` not run as a chain; components and exit codes in the P02 report.
- 8.7 left open (needs 5.5 and 8.4 as the change states them).
- State: one difference from the baseline (26 generated `.js` files from the root unit run), removed; `git status` clean.

## Findings
- The terminal suite grew by two files in this lane (`checkout/pos-core-contract.spec.ts`, `receipt/receipt-load-guard.spec.ts`): 508 tests.
- Spec/task bug: task 8.3 names a script that does not exist (above).

## Outcome
- Step 8 status: OPEN (5.5, 8.3, 8.4, 8.7 open).
- Tasks ticked: 7.2, 8.1. Open: 5.5 (blocked, P24), 8.3 (tied to 5.5), 8.4, 8.7.
