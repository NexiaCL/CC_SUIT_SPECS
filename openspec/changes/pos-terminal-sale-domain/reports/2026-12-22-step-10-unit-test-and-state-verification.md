# Step 10 Report - Unit Tests and State Verification (sections 9 to 13)

- Date: 2026-12-22
- Change: pos-terminal-sale-domain
- Agent: cc-pos-agent, lane par-ver (worktree `.factory-worktrees/par/ver/CC_SUIT_POS`, branch `par/ver`, head `4d2594d`)
- Two specs added in this lane sit in folders owned by other lanes (`features/checkout/` L7, `features/receipt/` L8): new files only, no edit of an existing file.
- Machine: shared with the three other parallel lanes; load average 55 to 75 during the runs. Node 22.22.3.

## Commands Executed
- `npm run test:unit --workspace @cc-suit/pos-core` (and, for the load-dependent failure, `npx jest --selectProjects unit --runInBand src/checkout/catalogue/search.test.ts` twice)
- `npm run terminal:test`; the `verify:fast` components of the P02 report; the mutation runs below (`npx jest --selectProjects unit --maxWorkers=2 <path>` in `packages/pos-core`)

## Unit Test Results
- 10.1 No database is used by this change; no container was started.
- `test:unit` of pos-core: 61 suites, 60 passed, 1 failed; 914 tests, 913 passed, 1 failed, 0 skipped; 127 s. The failure is `src/checkout/catalogue/search.test.ts` "answers 100 two-token queries on 50,000 presentations in under 50 ms each": 154 ms at a load average of 74 (four lanes running Jest at once). Alone with `--runInBand`, twice: 9 of 9 passed. Not a defect of the code; the 50 ms bound is a placeholder that a loaded machine can break.
- `src/identity/lan-surface.test.ts` (the known failure of the brief) passed here.
- The two files the stopped lane saved in `44866a2` were run and pass: `src/checkout/format.test.ts` (in the 913; its 38 vectors and the rule tests) and `apps/terminal/.../checkout/testing/complete-with-test-signer.spec.ts` (in the 508). Both stay.
- Terminal: 53 files, 508 passed. Broader suite: components in the P02 report, not green outside this branch.

## Mutation spot check by hand (task 9.3)
| # | Rule | Mutation | Run | Result |
|---|---|---|---|---|
| 1 | Approval limit is inclusive | `compare(limit) <= 0` to `< 0` in `permissions/evaluate.ts` | `src/permissions` | killed: 11 failed |
| 2 | A cart holds 172 lines | `activeCount >= MAX_LINES` to `>` in `checkout/lines.ts` | `src/checkout/lines` | killed: 1 failed ("refuses line 173 with CART_FULL") |
| 3 | Half rounds away from zero | `charAt(minorDigits) >= '5'` to `> '5'` in `checkout/format.ts` | `src/checkout/format` | killed: 6 failed (vector cases) |
| 4 | A sequence starts at 1 | `parts.sequence >= 1` to `>= 0` in `idempotency/keys.ts` | `src/idempotency/keys` | killed: 1 failed ("throws KEY_PART_INVALID for zero") |
| 5 | A completed sale is not completed twice | drop the `SALE_ALREADY_COMPLETED` guard in `sale/complete.ts` | `src/sale/complete` | killed: 1 failed |
| 6 | A tender blocks the way back | `tenderCount !== 0` to `=== 99` in `sale/transitions.ts` | `src/sale` | killed: 3 failed |
| 7 | A label is at most 40 characters | `MAX_LABEL_LENGTH = 40` to `41` | `src/sale` | killed: 1 failed |
All restored; `git status` clean after each.

## State Verification
Same as the P02 report: no store file is used; no leftover process; `vendor/**` equal to `par/base`; 26 generated `.js` files from the root unit run removed, `git status` clean. State restored: Yes.

## Scenario to test map (task 9.2)
Mapping method: every scenario of `specs/*/spec.md` was matched to the test whose name and body best fit its WHEN and THEN lines (a scored name search, then by hand). Rows ending in `~` had a weak name match and were checked by hand against the WHEN/THEN text; the other rows were matched by name only and not re-read line by line. A scenario with no test of its own would be written `GAP`; there is none.

Rows where the first-pass name match was replaced by a hand-chosen test (20: Locale separators, Quantity scale, Below half, Bad text, Every vector passes, Consumer parity, Short query, Fixed presentation with a fraction, Variable presentation off the increment, Zero and negative, Seven decimals, Completing twice, Document not matching, Input is not mutated, Mapping table, Unknown version, Two lines, Numerically equal, textually different, All match, Members).

| Capability | Scenario | Test (file:line, test name) |
|---|---|---|
| amount-formatting | Locale separators | `packages/pos-core/src/checkout/format.test.ts:49` "value case %s" |
| amount-formatting | Quantity scale | `packages/pos-core/src/checkout/format.test.ts:49` "value case %s" |
| amount-formatting | Large integer part | `packages/pos-core/src/checkout/format.test.ts:95` "keeps every digit of an integer part above 2^53" |
| amount-formatting | No floating point | `packages/pos-core/src/checkout/format.test.ts:155` "uses no Number(, parseFloat, toFixed, Intl or BigInt" |
| amount-formatting | Half rounds away from zero | `packages/pos-core/src/checkout/format.test.ts:61` "rounds half away from zero with carry through the integer part" |
| amount-formatting | Carry | `packages/pos-core/src/checkout/format.test.ts:61` "rounds half away from zero with carry through the integer part" |
| amount-formatting | Below half | `packages/pos-core/src/checkout/format.test.ts:49` "value case %s" |
| amount-formatting | Negative zero | `packages/pos-core/src/checkout/format.test.ts:70` "prints negative zero without a sign" ~ |
| amount-formatting | Bad text | `packages/pos-core/src/checkout/format.test.ts:53` "error case %s" |
| amount-formatting | Bad digits and locale | `packages/pos-core/src/checkout/format.test.ts:104` "checks the amount before the digits and the digits before the locale" |
| amount-formatting | Every vector passes | `packages/pos-core/src/checkout/format.test.ts:49` "value case %s" |
| amount-formatting | Ids are unique and counts are pinned | `packages/pos-core/src/checkout/format.test.ts:41` "pins the counts and the unique ids" |
| amount-formatting | Consumer parity | `packages/pos-core/src/checkout/format.test.ts:159` "resolves from the package barrel..." (Object.is) and `apps/terminal/src/app/features/till/till-format-parity.spec.ts` (the vectors through the barrel); spec note added |
| amount-formatting | Exported from the barrel | `packages/pos-core/src/checkout/format.test.ts:159` "resolves from the package barrel and leaves src/index.ts unchanged" |
| catalogue-reader | Fixture page | `packages/pos-core/src/checkout/catalogue/catalogue.test.ts:33` "builds the view from the records of vendor/k4 snapshot-page.json" |
| catalogue-reader | Barcode lookup | `packages/pos-core/src/checkout/catalogue/catalogue.test.ts:107` "resolves a stored code with no repository call after the build" |
| catalogue-reader | Retired barcode | `packages/pos-core/src/checkout/catalogue/catalogue.test.ts:129` "reports a retired barcode after refresh" |
| catalogue-reader | Unknown code | `packages/pos-core/src/checkout/catalogue/catalogue.test.ts:123` "reports an unknown code" ~ |
| catalogue-reader | Concurrent lookup | `packages/pos-core/src/checkout/catalogue/catalogue.test.ts:162` "lookups during a refresh see the old or the new price, never an error" |
| catalogue-reader | Accents and case | `packages/pos-core/src/checkout/catalogue/search.test.ts:44` "ignores accents and case and matches every token" |
| catalogue-reader | Ranking | `packages/pos-core/src/checkout/catalogue/search.test.ts:56` "ranks names that start with the query, then words that start with it, then the rest" |
| catalogue-reader | Retired and unsellable | `packages/pos-core/src/checkout/catalogue/search.test.ts:143` "returns null for an unknown, retired or unsellable presentation" |
| catalogue-reader | Short query | `packages/pos-core/src/checkout/catalogue/search.test.ts:81` "returns nothing for a query of fewer than 2 characters" |
| catalogue-reader | Limit | `packages/pos-core/src/checkout/catalogue/search.test.ts:88` "honours the limit: 20 by default, 51 is refused" ~ |
| catalogue-reader | Large catalogue | `packages/pos-core/src/checkout/catalogue/search.test.ts:97` "answers 100 two-token queries on 50,000 presentations in under 50 ms each with no repository call" |
| catalogue-reader | Known presentation | `packages/pos-core/src/checkout/catalogue/search.test.ts:127` "equals the resolution of the scanned butter line" |
| catalogue-reader | Unknown, retired, unsellable | `packages/pos-core/src/checkout/catalogue/search.test.ts:143` "returns null for an unknown, retired or unsellable presentation" |
| catalogue-reader | No replica yet | `packages/pos-core/src/checkout/catalogue/catalogue.test.ts:81` "is "0" and the snapshot is empty on an empty replica; a price lookup fails closed" |
| catalogue-reader | After an apply | `packages/pos-core/src/checkout/catalogue/catalogue.test.ts:95` "follows the cursor state at refresh" ~ |
| catalogue-reader | Fresh store | `packages/pos-core/src/checkout/catalogue/catalogue.test.ts:72` "is "0" for a null cursor state and reads no reserved record" |
| catalogue-reader | Large catalogue | `packages/pos-core/src/checkout/catalogue/budget.test.ts:31` "builds from 50,000 presentations, 60,000 barcodes and 100,000 price entries in under 5,000 ms" |
| checkout-lines-and-stamps | Butter, 3 packs of 250 g | `packages/pos-core/src/checkout/lines.test.ts:8` "stamps 3 packs of 250 g with the whole quote" |
| checkout-lines-and-stamps | Butter priced | `packages/pos-core/src/checkout/lines.test.ts:8` "stamps 3 packs of 250 g with the whole quote" |
| checkout-lines-and-stamps | Stamps present | `packages/pos-core/src/checkout/lines.test.ts:30` "stamps the price version, the tax category and the master version of the cache" |
| checkout-lines-and-stamps | Weighted item | `packages/pos-core/src/checkout/lines.test.ts:68` "prices 1.500 kg of tomatoes" |
| checkout-lines-and-stamps | Scale-embedded code | `packages/pos-core/src/checkout/lines.test.ts:76` "uses the quantity of a scale-embedded code and never asks the caller" |
| checkout-lines-and-stamps | Fixed presentation with a fraction | `packages/pos-core/src/checkout/lines.test.ts:100` "refuses %s and leaves the sale unchanged" |
| checkout-lines-and-stamps | Variable presentation off the increment | `packages/pos-core/src/checkout/lines.test.ts:100` "refuses %s and leaves the sale unchanged" |
| checkout-lines-and-stamps | Zero and negative | `packages/pos-core/src/checkout/lines.test.ts:100` "refuses %s and leaves the sale unchanged" |
| checkout-lines-and-stamps | Seven decimals | `packages/pos-core/src/checkout/lines.test.ts:100` "refuses %s and leaves the sale unchanged" |
| checkout-lines-and-stamps | Totals after a void | `packages/pos-core/src/checkout/lines.test.ts:161` "voids the butter line: totals 3,735 / 3,139 / 596 and both lines stay" |
| checkout-lines-and-stamps | Last line voided | `packages/pos-core/src/checkout/lines.test.ts:182` "gives null totals when the last active line is voided and then refuses to start tendering" |
| checkout-lines-and-stamps | Numbers are stable | `packages/pos-core/src/checkout/lines.test.ts:191` "never reassigns a line number: line 1 voided, the new line is number 3" ~ |
| checkout-lines-and-stamps | Line 173 | `packages/pos-core/src/checkout/lines.test.ts:199` "refuses line 173 with CART_FULL (MAX_LINES + 1) and accepts line 172" |
| checkout-lines-and-stamps | Ten percent on butter | `packages/pos-core/src/checkout/discount.test.ts:30` "takes 10 percent off the butter: 1,791.0000 / 5,373 / 4,515 / 858" |
| checkout-lines-and-stamps | Discount worse than a promotion | `packages/pos-core/src/checkout/discount.test.ts:77` "is refused when worse than a promotion and the line keeps the master override" |
| checkout-lines-and-stamps | Discount survives a quantity edit | `packages/pos-core/src/checkout/discount.test.ts:50` "keeps the discount through a quantity edit to 4: 1,791.0000 and 7,164.0000" |
| checkout-lines-and-stamps | Removal restores the price | `packages/pos-core/src/checkout/discount.test.ts:59` "restores the price on removal: 1,990.0000" |
| checkout-lines-and-stamps | Price changed during a sale | `packages/pos-core/src/checkout/discount.test.ts:139` "re-prices both lines at the next edit and updates every master version together" |
| checkout-lines-and-stamps | Two lines | `packages/pos-core/src/checkout/suspend.test.ts:21` "summarises the two-line sale" |
| checkout-lines-and-stamps | 41 lines | `packages/pos-core/src/checkout/suspend.test.ts:43` "gives null items for 41 lines and keeps the count" |
| checkout-lines-and-stamps | Size | `packages/pos-core/src/checkout/suspend.test.ts:50` "lists 40 lines and stays within 4,096 bytes with 10-character quantities" |
| checkout-lines-and-stamps | Label cleaned | `packages/pos-core/src/checkout/suspend.test.ts:57` "cleans the label: at most 40 characters and no control character" |
| checkout-lines-and-stamps | Current version | `packages/pos-core/src/checkout/suspend.test.ts:76` "marks the current version" |
| checkout-lines-and-stamps | Stale | `packages/pos-core/src/checkout/suspend.test.ts:80` "refuses a stale version" ~ |
| permission-evaluation | Cashier within limit | `packages/pos-core/src/permissions/permissions.test.ts:11` "allows a cashier discount within the limit" |
| permission-evaluation | Cashier above limit | `packages/pos-core/src/permissions/permissions.test.ts:15` "asks for approval above the limit, naming approval.grant" |
| permission-evaluation | Supervisor covers it | `packages/pos-core/src/permissions/permissions.test.ts:23` "lets a supervisor cover 10 percent but not 25" |
| permission-evaluation | Not granted | `packages/pos-core/src/permissions/permissions.test.ts:28` "asks for approval when the permission is not granted" ~ |
| permission-evaluation | Unknown role | `packages/pos-core/src/permissions/permissions.test.ts:36` "denies an unknown role and an empty role list" |
| permission-evaluation | Approval cannot be approved | `packages/pos-core/src/permissions/permissions.test.ts:41` "never lets approval.grant be approved" |
| permission-evaluation | Variance limit | `packages/pos-core/src/permissions/permissions.test.ts:52` "measures the variance of a blind close against 1000 for a cashier" |
| permission-evaluation | Supervisor variance limit | `packages/pos-core/src/permissions/permissions.test.ts:57` "measures the variance of a review close against 10000 for a supervisor" |
| permission-evaluation | Missing value | `packages/pos-core/src/permissions/permissions.test.ts:86` "treats a missing or malformed value as LIMIT_EXCEEDED, never ALLOW" |
| permission-evaluation | Permission with no limit | `packages/pos-core/src/permissions/permissions.test.ts:91` "allows a permission with no limit" ~ |
| permission-evaluation | Two roles | `packages/pos-core/src/permissions/permissions.test.ts:97` "lets cashier plus supervisor discount 20 percent" |
| permission-evaluation | Empty roles | `packages/pos-core/src/permissions/permissions.test.ts:36` "denies an unknown role and an empty role list" |
| permission-evaluation | Boundary | `packages/pos-core/src/permissions/permissions.test.ts:105` "compares 20000 and 20000.01 as decimals" ~ |
| permission-evaluation | Tenant table comes from role definitions | `packages/pos-core/src/permissions/permissions.test.ts:138` "follows a tenant table (policyTableFrom shape) and never consults the default for it" |
| permission-evaluation | Table values | `packages/pos-core/src/permissions/permissions.test.ts:113` "has the placeholder values and the label" ~ |
| permission-evaluation | Manager has every permission | `packages/pos-core/src/permissions/permissions.test.ts:128` "gives the manager all 15 permissions" |
| permission-evaluation | Self approval | `packages/pos-core/src/permissions/permissions.test.ts:196` "refuses an approval by the operator of the sale" ~ |
| permission-evaluation | Recorded | `packages/pos-core/src/permissions/permissions.test.ts:188` "appends the approval with the scope as given" ~ |
| sale-idempotency-and-completion | Sequence 1 | `packages/pos-core/src/idempotency/keys.test.ts:38` "has 80 characters for sequence 1" |
| sale-idempotency-and-completion | Sequence 42 | `packages/pos-core/src/idempotency/keys.test.ts:44` "has 81 characters for sequence 42 and equals the documented text" |
| sale-idempotency-and-completion | Vectors agree | `packages/pos-core/src/idempotency/keys.test.ts:50` "matches every SALE vector of keys.json of the upload contract" |
| sale-idempotency-and-completion | Bad parts | `packages/pos-core/src/idempotency/keys.test.ts:72` "throws KEY_PART_INVALID for %s" |
| sale-idempotency-and-completion | Same sale, same key | `packages/pos-core/src/idempotency/keys.test.ts:92` "is deterministic and differs from the sale key of the same parts" ~ |
| sale-idempotency-and-completion | Different sales, different keys | `packages/pos-core/src/idempotency/keys.test.ts:103` "gives 10,000 distinct keys for 50 terminals and sequences 1 to 200, none equal to a sale key" |
| sale-idempotency-and-completion | Length | `packages/pos-core/src/idempotency/keys.test.ts:98` "has 80 characters for one digit and 95 for sixteen digits" ~ |
| sale-idempotency-and-completion | Return has its own key | `packages/pos-core/src/idempotency/keys.test.ts:118` "gives a return its own key because it has its own sequence and uuid" |
| sale-idempotency-and-completion | Happy path | `packages/pos-core/src/sale/complete.test.ts:37` "completes the sale, appends one chained event and queues one SALE entry of level 0" |
| sale-idempotency-and-completion | Fault at each write | `packages/pos-core/src/sale/complete.test.ts:70` "a fault at write %i leaves the sale AWAITING_DOCUMENT and nothing else, and a rerun completes once" |
| sale-idempotency-and-completion | Completing twice | `packages/pos-core/src/sale/complete.test.ts:84` "refuses a second completion with SALE_ALREADY_COMPLETED and changes nothing" |
| sale-idempotency-and-completion | Document not matching | `packages/pos-core/src/sale/complete.test.ts:92` "refuses a document that was only requested" |
| sale-idempotency-and-completion | Queue body is the upload projection | `packages/pos-core/src/sale/complete.test.ts:58` "queues the upload projection read with the tenders of the same transaction, under the size limit, with no Pric" |
| sale-idempotency-and-completion | Paths and types | `packages/pos-core/src/sale/upload-body.test.ts:31` "has the paths and types of the two-line sale with a cash tender of 10,000" |
| sale-idempotency-and-completion | Voided line is not in `lines` | `packages/pos-core/src/checkout/lines.test.ts:161` "voids the butter line: totals 3,735 / 3,139 / 596 and both lines stay" |
| sale-idempotency-and-completion | Root member kind | `packages/pos-core/src/sale/upload-body.test.ts:90` "throws UPLOAD_BODY_KIND_INVALID for REFUND, which the validator also rejects" |
| sale-idempotency-and-completion | Every path of the frozen expectation file is present for a sale | `packages/pos-core/src/sale/upload-body.test.ts:156` "exists (a missing file fails this test; it is never skipped and no copy of the path list is kept here)" |
| sale-idempotency-and-completion | Every path of the frozen expectation file is present for a return | `packages/pos-core/src/sale/upload-body.test.ts:183` "has every path of the file, with its type, in the body of a return" |
| sale-idempotency-and-completion | The expectation file is missing | `packages/pos-core/src/sale/upload-body.test.ts:156` "exists (a missing file fails this test; it is never skipped and no copy of the path list is kept here)" |
| sale-idempotency-and-completion | Sign convention of a return | `packages/pos-core/src/sale/upload-body.test.ts:96` "changes no sign of a return: positive lines and total, negative tenders as given" |
| sale-idempotency-and-completion | Stamps survive the projection | `packages/pos-core/src/checkout/lines.test.ts:30` "stamps the price version, the tax category and the master version of the cache" |
| sale-idempotency-and-completion | Unknown code | `packages/pos-core/src/idempotency/events.test.ts:28` "appends one event and queues one AUDIT_EVENT entry with the key rule" |
| sale-idempotency-and-completion | No symbology | `packages/pos-core/src/idempotency/events.test.ts:41` "omits symbology when the scan has none (never null)" |
| sale-idempotency-and-completion | Fault at either write | `packages/pos-core/src/idempotency/events.test.ts:67` "a fault at write %i leaves neither the event nor the queue entry" |
| sale-idempotency-and-completion | Inside a caller's transaction | `packages/pos-core/src/idempotency/events.test.ts:75` "inside a caller transaction that then throws, nothing remains, and the store form refuses to nest" |
| sale-idempotency-and-completion | Three kinds | `packages/pos-core/src/idempotency/events.test.ts:94` "keeps the three kinds under their own prefix with consecutive sequences in one log" |
| sale-idempotency-and-completion | Deterministic event id | `packages/pos-core/src/idempotency/events.test.ts:106` "is idempotent for a deterministic event id and refuses another payload under it" |
| sale-idempotency-and-completion | Same id, other payload | `packages/pos-core/src/idempotency/events.test.ts:106` "is idempotent for a deterministic event id and refuses another payload under it" |
| sale-idempotency-and-completion | Limits | `packages/pos-core/src/idempotency/events.test.ts:51` "refuses a code of 65 characters and a symbology of 33 and writes nothing" ~ |
| sale-idempotency-and-completion | Two hundred sales | `packages/pos-core/src/payments/payments-200.test.ts:28` "completes every sale once, prints a receipt with its number and total, and the till adds up" |
| sale-idempotency-and-completion | Restored terminal | `packages/pos-core/src/idempotency/recovery.test.ts:29` "raises 40 to 57 so the next draft is 58 and logs one event with from and to" |
| sale-idempotency-and-completion | Mark below the counter | `packages/pos-core/src/idempotency/recovery.test.ts:38` "changes nothing for a mark below the counter, or equal to it" |
| sale-idempotency-and-completion | Fault during recovery | `packages/pos-core/src/idempotency/recovery.test.ts:46` "leaves the floor when the event log append fails" ~ |
| sale-state-machine | Exhaustive table | `packages/pos-core/src/sale/state-machine.test.ts:77` "succeeds for exactly 9 of the 36 ordered pairs and refuses the other 27" |
| sale-state-machine | Condition not met | `packages/pos-core/src/sale/state-machine.test.ts:105` "refuses DRAFT to TENDERING when totals.gross is "0" or totals are null" ~ |
| sale-state-machine | Tender captured blocks the way back | `packages/pos-core/src/sale/state-machine.test.ts:112` "refuses TENDERING to DRAFT and to CANCELLED when a tender is captured" |
| sale-state-machine | Tender captured cannot be suspended | `packages/pos-core/src/sale/state-machine.test.ts:121` "refuses TENDERING to SUSPENDED whatever the tender count" ~ |
| sale-state-machine | Suspension count and label | `packages/pos-core/src/sale/state-machine.test.ts:161` "counts suspensions, keeps the published version and clears the label" |
| sale-state-machine | Label limits | `packages/pos-core/src/sale/state-machine.test.ts:175` "accepts a 40 character label and refuses 41 characters, an empty one and a control character" |
| sale-state-machine | Empty cart is not suspended | `packages/pos-core/src/sale/state-machine.test.ts:140` "refuses an empty cart for SUSPENDED" |
| sale-state-machine | Input is not mutated | `packages/pos-core/src/sale/state-machine.test.ts:151` "does not mutate its argument on success" |
| sale-state-machine | Mapping table | `packages/pos-core/src/sale/state-machine.test.ts:184` "maps the six states onto the four store statuses" |
| sale-state-machine | Store and body agree | `packages/pos-core/src/sale/sale-store.test.ts:75` "cancels a draft, a suspended sale and a sale in tendering with no tender" |
| sale-state-machine | Completed sale refuses an edit | `packages/pos-core/src/checkout/lines.test.ts:227` "a %s sale refuses every edit with SALE_IMMUTABLE" |
| sale-state-machine | Cancelled sale keeps its sequence | `packages/pos-core/src/sale/sale-store.test.ts:139` "gives the draft after a cancelled draft the next sequence (7 then 8)" |
| sale-state-machine | Unknown version | `packages/pos-core/src/sale/body.test.ts:57` "throws SALE_BODY_VERSION_UNSUPPORTED for version 2" |
| sale-state-machine | Size of a full cart | `packages/pos-core/src/sale/sale-store.test.ts:152` "keeps the canonical JSON of a completed MAX_LINES sale within 262,144 bytes" |
| sale-totals-and-port-check | Two lines | `packages/pos-core/src/sale/totals.test.ts:6` "sums the two lines of the spec through the vendored library" |
| sale-totals-and-port-check | No floating point | `packages/pos-core/src/sale/boundaries.test.ts:79` "uses no arithmetic operator on an amount variable outside integer counters" |
| sale-totals-and-port-check | Draft of the two-line sale | `packages/pos-core/src/sale/document-draft.test.ts:48` "validates against sign.request.schema.json of the vendored port" |
| sale-totals-and-port-check | Voided line not in the draft | `packages/pos-core/src/sale/document-draft.test.ts:67` "renumbers over the active lines only and the sale keeps its own numbers" |
| sale-totals-and-port-check | Rounding at document level | `packages/pos-core/src/sale/document-draft.test.ts:111` "allocates the difference by largest remainder and ties to the lowest line number" |
| sale-totals-and-port-check | Mixed tax modes | `packages/pos-core/src/sale/document-draft.test.ts:154` "refuses one inclusive and one exclusive line with MIXED_TAX_MODES" |
| sale-totals-and-port-check | Credit note draft | `packages/pos-core/src/sale/document-draft.test.ts:173` "requires a reference for a credit note and refuses one on any other kind" |
| sale-totals-and-port-check | Test signer echo equals POS total | `packages/pos-core/src/sale/verify-document.test.ts:19` "matches the totals the test signer echoes" |
| sale-totals-and-port-check | One unit off | `packages/pos-core/src/payments/request-document.test.ts:317` "blocks a document one unit off: journalled, event written, nothing completed" |
| sale-totals-and-port-check | Numerically equal, textually different | `packages/pos-core/src/sale/verify-document.test.ts:34` "compares exact decimals, not text" |
| sale-totals-and-port-check | Three differences | `packages/pos-core/src/sale/verify-document.test.ts:38` "lists three differences" |
| sale-totals-and-port-check | Port rejects first | `packages/pos-core/src/sale/verify-document.test.ts:55` "the port answers TOTALS_MISMATCH first when the draft total is one unit above the lines, and no document exist" |
| sale-totals-and-port-check | All match | `packages/pos-core/src/sale/baskets.test.ts:32` "ends MATCH for every basket: sums recomputed with Decimal, five equalities, test signer, comparison" |
| sale-totals-and-port-check | The test can fail | `packages/pos-core/src/sale/baskets.mutant.test.ts:6` "fails when computeTotals rounds each line half-down" |
| sale-totals-and-port-check | Generator is deterministic | `packages/pos-core/src/sale/baskets.test.ts:6` "gives byte-equal output for the same seed and different output for another" |
| terminal-context-contracts | Members | `apps/terminal/src/app/features/checkout/pos-core-contract.spec.ts:6` "assigns an Angular signal to ReadSignal<T> and reads the current value through it" |
| terminal-context-contracts | No Angular | `packages/pos-core/src/checkout/context.test.ts:94` "has no Angular import anywhere in pos-core" |
| terminal-context-contracts | Usable as a token | `packages/pos-core/src/checkout/context.test.ts:22` "has five abstract classes usable as tokens (a class is a function value)" |
| terminal-context-contracts | Defaults deny | `packages/pos-core/src/checkout/context.test.ts:60` "has defaults that deny" |
| terminal-context-contracts | Fiscal default makes no call | `packages/pos-core/src/checkout/context.test.ts:77` "makes the default fiscal gateway answer NO_INSTANCE without any call" |
| terminal-context-contracts | Optional injection | `packages/pos-core/src/checkout/context.test.ts:130` "uses the default when there is no provider, whatever the order of providers" |
| terminal-context-contracts | Shape | `packages/pos-core/src/checkout/context.test.ts:51` "does not compile an approval request whose amount is a number" |

Findings of the map:
- **Test added** (`324b452`): "Members" of `terminal-context-contracts` asks for a check in the terminal's Vitest suite that an Angular `signal` is assignable to `ReadSignal<T>`; none existed. `apps/terminal/src/app/features/checkout/pos-core-contract.spec.ts` assigns `signal(1)` to `ReadSignal<number>` and reads it after a `set`. The type half was proved: with the line changed to `ReadSignal<string>`, `ng test` of the file fails with `TS2322: Type 'WritableSignal<number>' is not assignable to type 'ReadSignal<string>'` (and so does `tsc --noEmit -p apps/terminal/tsconfig.spec.json`); restored, it passes.
- **Spec bug, edited first**: "Consumer parity" of `amount-formatting` assumes a consumer re-export that no longer exists. `format.test.ts` asserts `Object.is` of the barrel and module exports; `till-format-parity.spec.ts` runs the vectors through the barrel. `checkout/format-parity.spec.ts` imports the module path `@cc-suit/pos-core/src/checkout/format`, which the terminal test runner loads as a second copy of the module (an `Object.is` of the two paths is false there; found by a probe test, then dropped). A note was added to the scenario. This is a test-runner artefact of a deep import, not of the production bundle, which imports the barrel.

## Curl (11.1) and E2E (12.1)
- 11.1 N/A: this change adds no HTTP endpoint, handler or server. The domain functions are in-process. No `curl` was run.
- 12.1 N/A: this change has no screen. The screens that use it are written by other changes and run in P23. No lane runs Playwright before wave 6.

## Documentation (13.1 to 13.3)
- 13.1 `packages/pos-core/conformance/sale/README.md` (commit `b8a95e3`) has the sections the task names: public functions, error codes, the placeholder policy table, the 1,000-basket test, the golden fixtures with the regeneration command, `formatDecimal` with `format-vectors.json`. Its list of 33 codes equals `SALE_DOMAIN_ERROR_CODES`.
- 13.2 `SaleDomainError` codes (33, from `packages/pos-core/src/sale/errors.ts`): ILLEGAL_TRANSITION, TRANSITION_CONDITION_FAILED, LABEL_INVALID, SALE_IMMUTABLE, SALE_BODY_VERSION_UNSUPPORTED, LIMIT_INVALID, LINE_VOIDED, LINE_NOT_FOUND, CART_FULL, FIXED_QUANTITY_NOT_WHOLE, NOT_MULTIPLE_OF_INCREMENT, QUANTITY_NOT_POSITIVE, NOT_REPRESENTABLE, DISCOUNT_VALUE_INVALID, DISCOUNT_WORSE_THAN_PRICE, APPROVAL_REQUIRED, PERMISSION_DENIED, PRICE_UNAVAILABLE, PRESENTATION_UNKNOWN, QUANTITY_INVALID, SALE_NOT_EDITABLE, SUSPEND_VERSION_STALE, MIXED_TAX_MODES, REFERENCE_REQUIRED, REFERENCE_NOT_ALLOWED, DOCUMENT_ROUNDING_UNALLOCATABLE, KEY_PART_INVALID, COMPLETION_PRECONDITION_FAILED, SALE_ALREADY_COMPLETED, UPLOAD_BODY_KIND_INVALID, EVENT_PAYLOAD_INVALID, APPROVAL_SELF, APPROVAL_PERMISSION_MISMATCH. `FormatDecimalError` has its own: FORMAT_AMOUNT_INVALID, FORMAT_MINOR_DIGITS_INVALID, FORMAT_LOCALE_UNSUPPORTED.
- 13.3 `design.md` of this change: no difference found; unchanged. One scenario of `specs/amount-formatting` was edited (above).

## Outcome
- Step 10 status: FAIL as the task defines completion (10.3 and 10.6 open): 913 of 914 pos-core tests pass, the one failure is load-dependent and passes alone.
- Tasks ticked: 9.1, 9.2, 9.3, 10.1, 10.2, 10.4, 10.5, 11.1, 12.1, 13.1, 13.2, 13.3.
- Left open: **10.3** (`verify:fast` not run as a chain), **10.6** (not complete while the load-dependent timing test and the red `verify:fast` components are unexplained by an approved exception; the change's own tests pass when run alone).
- Blocking issues: none in this change.
