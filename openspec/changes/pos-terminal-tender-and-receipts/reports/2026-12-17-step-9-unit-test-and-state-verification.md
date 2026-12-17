# Unit tests and state verification (sections 6 to 13)

Date: 2026-12-17. Node 22.22.3. Lane L8, worktree `.factory-worktrees/027-L8/CC_SUIT_POS`, branch `factory/027-L8` (head `daeace5`). L8 up to the SQLite and 200-sale commits was merged into `factory/027-phase2-pos-and-signing` at `8dd05c6`; three later L8 commits (`31fe592`, `eaeb62d`, `daeace5`) are not merged yet. Nothing is pushed.

## Results

| Check | Result |
|---|---|
| `npm run test:unit --workspace @cc-suit/pos-core` (9.2) | 53 suites, 757 tests: 756 passed, **1 failed**, 0 skipped. The failure is the timing test `src/checkout/catalogue/search.test.ts` (100 two-token queries on 50,000 presentations under 50 ms each): 98.5 ms on the first run, 64.3 ms on a second run, with other agent sessions running. It is the P01 catalogue, not this change |
| `npm run test:conformance --workspace @cc-suit/store-sqlite` (9.3) | 1 suite, 78 tests passed, 0 skipped |
| `npm run terminal:test` (9.4) | 45 files, 461 tests passed, 0 skipped. A first run showed 12 failed files caused by 72 untracked `.js` files emitted next to the `.ts` sources in the integration worktree (the shared `node_modules` links its `packages/`); they were deleted and the run was repeated |
| `npm run terminal:build` and `check:terminal-build` (7.1) | ok: policy present, no cost markers, no conformance mutants |
| `check-lane-ownership L8 --base factory/027-phase2-pos-and-signing` (13.1) | `9 paths checked, 0 outside`, exit 0 |
| `check-lane-ownership L8 --base e1fa13c` (start of P10) | `77 paths checked, 7 outside`, exit 1: `ownership.json` (forbidden) and six shared `store-sqlite` paths (`package.json`, `src/adapter/wipe.ts`, `tests/conformance/conformance-pattern.test.ts`, `tests/store/sqlite-store.test.ts`, `tests/store/wipe.test.ts`, `tests/support/conformance-blocks.ts`). They come from `df7d20b` and `7985057`, which register the `tender` conformance block and give the two SQLite tests to L8; the integrator has to accept them (see open items) |
| `verify:fast` (9.5) | **Not green**, for reasons outside this change, the same as in the P09 report. Typecheck passes once the gateway dependencies are installed. Lint fails (113 errors, 1 warning): `expect` and `it` not defined in `replica-status-slot.component.spec.ts`, and ESLint walking `services/gateway/dist` and `services/sync/dist`. The steps after lint did not run on L8. On the integration branch, 12 root tests fail (workspaces, ownership overlap, changelogs, serverless, shared drift, vendor, structure, verify chain) |
| `npm run verify` (Docker) | Not run: the lane has no Docker slot |

## State after the tests (9.1, 9.6)

The L8 worktree had no changed file after the runs and no test process was left running. The tests write to temporary store folders that they remove; the folder list was not recorded before the run (the 9.1 baseline was not taken), so "equal to baseline" is checked only as: no changed or untracked file in L8, none under `vendor/**`, no child process.

## Mutation spot checks (7.2, 8.3), by hand, the file restored each time

Each mutation was applied by a script, the targeted suite was run, and the file was restored (`git diff` empty after each). "Killed" means the suite exited with a failure; the failing assertion was not read for each case.

| Mutation | Suite | Result |
|---|---|---|
| reprint: drop the audit write | pos-core payments and receipt | killed |
| reprint: skip the permission check | same | killed |
| reprint: allow a sale that is not completed | same | killed |
| request document: complete on `MISMATCH` | same | killed |
| request document: accept a non-fiscal answer under `requireFiscalGrade` | same | killed |
| card guard `containsCardData` never detects | device-ports | killed |
| `MAX_TENDERS` 10 to 11 | pos-core | killed |
| `MAX_REFERENCE_LENGTH` 64 to 65 | pos-core | killed |
| tender limit comparison `>=` to `>` | pos-core | killed |
| SQLite tender repository without the card guard | store-sqlite | killed |
| `issuedAt` taken again from the clock on the request | pos-core | killed |

Not done: "print before the journal response" and "rebuild the draft on retry" at the screen level (`receipt.service.ts`, the tender page), and constant swaps in the receipt renderer.

## Scenario map (8.2)

Test files: `pc` is `packages/pos-core/src`, `sq` is `packages/store-sqlite/tests`, `ui` is `apps/terminal/src/app/features`. "closest" means no test carries the scenario name and the listed test covers it in part.

### tender-capture

| Scenario | Test file | Test |
|---|---|---|
| Exact cash | `pc/payments/capture.test.ts` | records an exact payment, its movement and opens the drawer once |
| Change | same | gives the change and keeps only the sale amount in the drawer |
| Partial cash | same | takes a partial amount and leaves the sale in TENDERING |
| Cash rounding step | same, `cash.test.ts` | rounds to the cash step: change 290 and a movement of 9,710 |
| No step | `pc/payments/cash.test.ts` | has adjustment 0 in every tender when the profile has no step |
| Reference text never looks like a card number | `cash.test.ts` | keeps the largest reference at 38 characters and never reads as a card number |
| Drawer failure | `capture.test.ts` | keeps the tender and returns a warning when the drawer fails |
| Atomicity | same | leaves no tender, no movement and no drawer call when the store fails at write 2 |
| Approved | same | records an approved payment with its reference and its movement |
| Declined | same | records nothing for a declined payment and names the reason |
| More than the remaining | same | refuses more than the remaining amount before asking the terminal |
| Card number in the reference | same | keeps the tender with a null reference and writes a local event when the port rejects a card number; drops a card-like reference that an adapter returns |
| Reference longer than 64 | same | shortens a reference of 65 characters to 64; lets the fake terminal refuse 65 |
| Cash then card | same | captures cash then card to exactly zero remaining |
| Eleventh tender | same | refuses the eleventh tender with TENDER_LIMIT |
| Wrong state | same | `it.each` over the states, and refuses capture for a completed sale with SALE_NOT_TENDERING |
| Closed till | same | refuses capture with a closed till as SALE_TILL_CLOSED |
| Minor digits | same | refuses an amount with the wrong minor digits |
| No instance | same | refuses the first capture with NO_SIGNING_SERVICE and the reason |
| Suspend instead | same | leaves the sale TENDERING with 0 tenders, and P01 refuses to suspend it |
| After a first tender | same | skips the check once a tender exists |
| Static check | `pc/payments/payments-static.test.ts` | no parseFloat, Number( or toFixed; no operator arithmetic on amounts; no formatter file |

### document-request-flow

| Scenario | Test file | Test |
|---|---|---|
| Happy path order | `pc/payments/request-document.test.ts` | moves the sale, journals the request, signs, journals the answer, stamps and completes, in that order |
| Totals match | same | echoes the total 9,705 and puts the series, number, type code and hash in the sale body |
| Incomplete tender | same | refuses a sale whose tenders do not cover the total, and writes nothing |
| Called twice | same | returns COMPLETED for a completed sale without calling the gateway again |
| Credit note | same | completes a credit note for a return sale paid back with a negative tender |
| Missing reference | same | refuses a credit note with no reference and writes nothing |
| Document stamps in the body | same | stamps the kind and the issue time of the answered document |
| Retry after a retryable error | same | answers RETRYABLE three times for NO_INSTANCE and completes on the fourth |
| Crash after the response | same | does not call the gateway when the answer is already journalled |
| Crash after the request | same | a stop right after the call that signed is repaired too (and the `it.each` over the stop points) |
| Two events | same | queues the two SIGNING_JOURNAL events in order and then the sale |
| Atomic with the journal | same | writes the sale move, the request and the event together: a fault at write 2 leaves none |
| No personal data | same | carries no receiver data for an invoice |
| One unit off | same, `payments-200.test.ts` | blocks a document one unit off: journalled, event written, nothing completed |
| Event content | same | same test (closest) |
| Retry gives the same | same | gives the same outcome on a retry, from the journalled response, with one event |
| No instance, then available | same | sends the same document, issuedAt included, after NO_INSTANCE |
| Definite refusal | same | answers DEFINITE_REFUSAL for VALIDATION_ERROR and keeps the sale awaiting |
| Unknown code | `pc/payments/error-classes.test.ts` | classes an unknown code by its status class / by its retry hint first |
| Table covered | same | covers every code of the vendored catalogue |
| Response lost after commit | `request-document.test.ts` | consults after the answer was lost after the commit and completes with the stored document |
| Never reached the instance | same | consults after a transport error before the commit, repeats once and consumes one number |
| Another instance has it | same | is in doubt when another instance holds the key, then completes once the key is answered |
| Journal state names | none found | **gap**: no test names the journal states of this scenario; to check |
| Hash differs | same | refuses with PAYLOAD_HASH_DIFFERS when the consulted hash is not the journalled one |
| Test document in production | same | refuses a test document under requireFiscalGrade |
| Default is production-safe | `ui/tender/tender.providers.spec.ts` | defaults the production guard to fail closed |
| Development | `request-document.test.ts` | completes the same answer when requireFiscalGrade is false |
| Default gateway | same, `tender.providers.spec.ts` | never completes a sale with the unavailable gateway; blocks the sale |
| Pre-flight avoids the card case | `capture.test.ts` | does not ask the card terminal when the pre-flight fails |
| 1,000 baskets | `pc/payments/payments-baskets.test.ts` | pays each in cash and ends COMPLETED with its comparison MATCH |
| 200 sales | `pc/payments/payments-200.test.ts` | completes every sale once, prints a receipt with its number and total, and the till adds up; recovers the lost answer; refuses every test document under requireFiscalGrade |

### receipt-rendering

| Scenario | Test file | Test |
|---|---|---|
| Two-line sale | `pc/receipt/model.test.ts` | lists the two lines of the spec with the exact texts in es-CL |
| Voided line absent | same | leaves a voided line out |
| Discount shown | same | shows the discounted line total and the percent of a manual discount |
| Instance time wins | same | uses the instance time of the document, not the time of the sale |
| Nothing forbidden | same | carries nothing forbidden: no PIN, verifier, credential, cost field or long digit run |
| English | same | formats with the English separators and labels |
| Header bytes | `pc/receipt/render.test.ts`, `model.test.ts` | starts with init and the code page; keeps at most four header lines of 48 characters |
| Line width | `render.test.ts` | the 48 and 32 column cases |
| Long description | same | wraps a description of 70 characters on word boundaries |
| No drawer pulse | same | never carries the drawer pulse |
| Golden bytes | `pc/receipt/golden.test.ts` | equals the committed bytes and the committed view |
| Spanish characters | `pc/receipt/cp858.test.ts`, `render.test.ts` | maps the 14 Spanish samples; encodes the Spanish characters |
| Unmapped | `cp858.test.ts` | replaces an unmapped character by 3F and warns once for each |
| Round trip | same | round-trips every byte from 80 to FF through the test copy of the mapping |
| QR | `render.test.ts` | prints a QR through the native commands |
| PDF417 | same | prints a PDF417 through the native commands |
| Text barcode of the test signer | same | prints the text barcode of the test signer as text lines |
| Image form | same | prints the image form as a line and a warning |
| Verification text | same | prints the verification text after the barcode |
| Test signer receipt | same | prints the non-fiscal banner twice, bold and centered |
| Copy | `render.test.ts`, `model.test.ts` | prints the copy line and the reprint time only for a copy; marks a copy with the time of the reprint |
| Fiscal grade document | `render.test.ts` | prints no banner for a fiscal-grade document of a local instance |
| Deterministic | same | is deterministic |
| Boundaries | `pc/receipt/receipt-boundaries.test.ts` | no node module, no Angular, no clock, no random source |

### receipt-reprint-and-screens

| Scenario | Test file | Test |
|---|---|---|
| Paper out | `pc/receipt/reprint.test.ts` | `it.each` over PAPER_OUT and the other device errors |
| Job ids | same | prints the original under its job id; prints a copy under the job id with the timestamp |
| Offline after a restart | same | prints a copy from the journal with the same document number and never calls the gateway (the restart itself is not exercised: closest) |
| Audit first | same | writes the audit event before printing, with identifiers only; AUDIT_WRITE_FAILED prints nothing |
| Permission | same | is refused without the permission and prints nothing |
| No document | same | fails with RECEIPT_NO_DOCUMENT |
| Not completed | same | fails with SALE_NOT_COMPLETED |
| Keyboard-only cash sale | `ui/tender/tender-page.component.spec.ts` | pays with Alt+C, the amount, Enter, Enter on the change and Enter on the receipt type, and completes once |
| No signing service | same | shows the banner with the reason, disables the fields and returns to the cart |
| Retry loop | same | retries every 5 seconds up to 12 times, then offers the manual retry |
| Persistent errors | same | the `it.each` over the error texts (closest) |
| Double Enter | same | captures one tender when Enter is pressed twice on the confirm step |
| Invoice | same | asks for an invoice with F2, takes the receiver and requests an invoice |
| Approve | `ui/tender/manual-payment-terminal.adapter.spec.ts` | shows the amount and approves with the typed reference on Enter |
| Decline | same, `tender-page.component.spec.ts` | declines with the reason CANCELLED on Escape; records nothing for a declined card payment |
| Card number typed | `manual-payment-terminal.adapter.spec.ts` | refuses a card number, shows the message and does not approve until the text is changed |
| Provider override | same | bind PAYMENT_TERMINAL_PORT to the manual adapter and not to a fake |
| Completed sale | `ui/receipt/receipt-page.component.spec.ts` | shows the change and the document of a completed cash sale and prints the original once |
| Reprint key | same | reprints a copy on R, queues the audit event and announces it |
| New sale | same | goes to a new sale on Enter |
| Check | `check:i18n` and `ui/tender/tender-static.spec.ts` | closest: the string and static checks; no test is named after this scenario |
| Announcement | `tender-page.component.spec.ts` | announces the amount, the method and the remaining amount in the polite region |

### tender-sqlite-repository

| Scenario | Test file | Test |
|---|---|---|
| Schema | `sq/schema/tender-schema.test.ts` | creates the table, the index by sale and the two triggers, and reaches schema 320 |
| Range | same, `sq/check-store-migrations.test.ts` | keeps the earlier till migrations, with 320 after 300 and 301 |
| Append only | `tender-schema.test.ts` | refuses an update and a delete with TENDER_APPEND_ONLY |
| Constraints | same | refuses a lower-case method, a currency of two letters and a reference of 65 characters |
| Conformance | `sq/conformance/conformance-pattern.test.ts` | registers the implemented blocks, including `tender`; the conformance script passes 78 tests |
| Card-like reference | `sq/repositories/tender.sqlite.test.ts` | refuses a card-like reference with CARD_DATA_REJECTED and leaves the table unchanged |
| Order | same | lists three tenders with equal timestamps in record order |
| Negative amounts for refunds | same | accepts a negative amount for a refund and lists it |

The map was built from the test titles, not by running each test against its scenario. One scenario has no test (journal state names); five are marked closest.

## Manual endpoint testing (10.1)

Not applicable: this change adds no endpoint and no server. It is a client of the fiscal port, tested in process with the test signer; the signer's HTTP handler is exercised by its own conformance suite in the MFL repository. No `curl` was run.

## Playwright (11.1, 11.2, 12.2)

The specs are not written and not run: `apps/terminal/e2e/` does not exist and the folder is not in the L8 owned paths. P23 writes them. Scenarios of design D9: `pay-cash-with-change`, `pay-card-external`, `split-payment`, `no-signing-service-blocks-payment`, `document-retry-until-available`, `receipt-printed-with-document-number`, `reprint-offline`, `print-failure-then-retry`. Traces must not hold credentials: the PIN and the credential are never typed in a recorded step; use the fake enrolment.

Open items of the design: OQ-P10-4 (barcode image form, not printed, warning; raster path in P22) and OQ-P10-5 (correction of a tender and the supervisor path for a card paid without a document, not built).

## Differences found by the build (12.3) and open items

- The credit-note success scenario needed a RETURN-sale test with a negative tender; `eaeb62d` reads the negative amounts and adds the credit note, stamp and refused-test-document tests.
- The 1,000-basket support repeats the P01 catalogue builder on purpose (not exported there); the 200-sale script repeats the P07 rules on purpose (lane rule).
- The receipt model prints the discount as a percent only.
- A partial cash amount that reaches the remaining amount but not the rounded cash due is refused with `AMOUNT_INVALID`.
- `NO_INSTANCE` has retry hint `none` in the vendored catalogue; the classifier special-cases it and `KEY_SIGNED_ELSEWHERE` as retryable.
- 6.3 stays open: the document half of the 200 sales cannot run on SQLite until `fiscal-journal.sqlite.ts` exists (P24); a test in `payments-200.sqlite.test.ts` fails the day it does.
- 0.2 stays open: `verify:fast` is not green on this branch, for the reasons above.
- The integrator has to accept the seven paths that the lane check reports outside L8 against the start of P10 (13.2): `ownership.json`, `store-sqlite/package.json`, `src/adapter/wipe.ts`, `tests/conformance/conformance-pattern.test.ts`, `tests/store/sqlite-store.test.ts`, `tests/store/wipe.test.ts`, `tests/support/conformance-blocks.ts`. No contract or port was needed that S-1 does not provide.
- The three L8 commits after the merge `8dd05c6` are not in the integration branch.
