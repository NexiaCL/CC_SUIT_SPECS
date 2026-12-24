# Design: POS terminal checkout UI (P07)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lane L7, wave 2. Sources: `docs/pos-platform/04-roadmap.md` section 6 (criteria 1, 3, 8, 10; increment 2.3), `docs/pos-platform/01-functional-architecture.md` section 11 (checkout scope), `docs/pos-platform/02-technical-architecture.md` sections 6.8 (crash recovery: the draft is written after each line, recovered at restart) and 8.5, `architecture.md` (gate rows Q7 and OQ-16 for the speed number, R-3), `parallel-plan.md` section 4 (wave 2 gate: 200-sale scripted test), the frozen inputs of `proposal.md`. UX prior art only from the interim in-app POS (no code reuse, architecture risk 6).

## Context

The domain (lines, stamps, state machine, keys, totals, permissions, catalogue and search) is P01. The replica pull and its status are P03. The enrolment, tokens and LAN headers are P04. This change is the lane screen, the keyboard, the glue that makes these work together in the Angular app, and two proofs: speed and the 200-sale offline run. Hardware is behind ports with fakes (Q7 default): the scanner is a keyboard wedge, the scale a port.

## Goals / Non-goals

**Goals**
- A cashier can run a queue with the keyboard alone, with scans arriving at scanner speed and never dropped.
- A sale in progress survives a crash; a refused write never shows a line that was not saved.
- The screen tells the cashier why selling is blocked and what to do.
- 200 scripted sales offline arrive exactly once, on the in-memory store and on SQLite.

**Non-goals**
- Discounts menu, suspend and recall (P08). Tender, receipt, document (P10). Till (P09). Returns (P11). Real peripherals (P22). The branch server hint and poll interval (P18). Playwright runs (P23).

## Decisions

### D1. Folder and components

`apps/terminal/src/app/features/checkout/` (standalone, `ChangeDetectionStrategy.OnPush`, signals, Tailwind v4):
`checkout.routes.ts`, `checkout.providers.ts`, `checkout-page.component.ts`, `scan-input.component.ts`, `cart-grid.component.ts`, `totals-panel.component.ts`, `search-overlay.component.ts`, `quantity-editor.component.ts`, `confirm-dialog.component.ts`, `blocked-banner.component.ts`, `draft-recovery-dialog.component.ts`, `checkout.service.ts` (the facade), `checkout.keymap.ts`, `checkout.commands.ts`, `testing/` (helpers used only by tests). The route `checkout` is the stub created by E3; `checkout/pay` belongs to P10. There is no `format-decimal.ts` here: amounts are formatted with `formatDecimal` imported from `@cc-suit/pos-core` (D4, amendment A-14).

### D2. The facade `CheckoutService`

Holds `currentSale` (a signal of `SaleBody | null`), `saleId`, and a FIFO **operation queue**: every user action and every scan event becomes an operation run one at a time, so 20 scans in the same tick give 20 lines in order and none is dropped. Each operation: compute the new body with a P01 function, write it with `saleRepository.updateDraft` inside `store.transaction`, and only then publish the new body to the signal. A write error (`StoreError`) keeps the previous body, shows the banner `checkout.error.notSaved` and does not add the line. The first successful line creates the draft (`startSale` of P01, which allocates the sequence), so an empty screen burns no sequence number. Cart size limit, quantity errors and permission results come from P01 and are shown with their code text.
`submitCode(text)` parses `^(?:(\d{1,4}(?:[.,]\d{1,3})?)\*)?(.+)$`: an optional quantity prefix with `*` (`3*7800000000011`), then the code. The quantity prefix is applied to the line it creates; for a scale-embedded or price-embedded code it is refused (`checkout.error.prefixNotAllowed`). The code goes to the vendored `resolveBarcode` through `CatalogueCache.replicaPort()`; found presentation gives `addLineFromResolution`; `UNKNOWN_CODE` shows "code not found" (with the code, at most 64 characters, escaped), calls `recordUnknownCodeScan` of P01 (with `normalizedCode` and `symbology` from the resolution) and keeps focus in the scan field; `NOT_SOLD_HERE` and the retired states show their own texts. The scanner arrives either as keyboard input in the scan field (wedge) or through `ScannerPort.onScan`; both end in `submitCode`.
Weighted items: when the resolved presentation is `VARIABLE` and the code carries no quantity, the service calls `ScalePort.readWeight({timeoutMs: 2000})`; an unstable reading is retried every 200 ms until stable or 2,000 ms; a `SCALE_TIMEOUT` or `DEVICE_OFFLINE` opens the quantity editor in typed-weight mode with the message `checkout.scale.typeWeight` (OQ-P07-4: a typed weight is allowed and the line's `source` stays `SCAN` or `SEARCH`; a later supervisor rule can restrict it). The editor validates the quantity with P01 before closing.
Draft written after each line is the rule of doc 3 section 6.8; at page start `recoverDrafts()` reads `listByStatus('DRAFT', {limit: 5})`; drafts with no active line are cancelled silently (`cancelSale`); drafts with lines open the recovery dialog (a draft whose body state is `TENDERING` or `AWAITING_DOCUMENT` is stored with status `DRAFT` (P01 mapping), so `listByStatus('DRAFT')` returns it, and it resumes on `checkout/pay`, the pay screen of P10, with that sale id and is not loaded into the cart: this is the recovery P10 depends on; others: resume the newest with Enter, discard with Delete after a confirmation, or choose another with the arrows).

### D3. Key map (OQ-P07-1)

Data in `checkout.keymap.ts`, shown on screen and tested:

| Key | When | Action |
|---|---|---|
| any text, `Enter` | scan field focused | `submitCode` |
| `n*code` | scan field | quantity prefix |
| `F2` or `/` | scan field empty | open search |
| `ArrowUp`, `ArrowDown` | scan field empty | move the line selection |
| `F3` | a line selected | edit quantity |
| `F8` or `Delete` | scan field empty and a line selected | void the line (confirm with `Enter`, cancel with `Esc`) |
| `F9` | cart has an active line | go to pay (`checkout/pay`) |
| `Esc` | scan field has text | clear it |
| `Esc` twice | scan field empty | ask to cancel the sale |
| `F4`, `F6`, `F7` | reserved | discount, suspend, recall (P08, through `CHECKOUT_COMMANDS`) |
| `Ctrl+L` | anywhere | lock the session (P06) |

`F1`, `F5`, `F11` and `F12` are left to the browser and the shell. Every command is also a button with its key printed on it (touch fallback, minimum target 44 by 44 CSS pixels). `CHECKOUT_COMMANDS` is a multi-provider token (`{ id, key, labelKey, enabled: () => boolean, run }`) declared here; P08 adds its three commands through it.
The scan field keeps focus: after every operation, dialog close and navigation back, focus returns to it (a test asserts `document.activeElement`).

### D4. Totals, display and formats

The grid shows line number, description, quantity with the sold unit (`3 x PACK-250G`, `1.500 kg`), unit price, a discount marker, and the rounded line gross. The totals panel shows the gross total prominently, and the item count. The base quantity is in the line's detail row (`0.750000 kg`) so criterion 3 is visible. Amounts are formatted by `formatDecimal(amount, minorDigits, locale)`, imported from `@cc-suit/pos-core` (owned by P01, `packages/pos-core/src/checkout/format.ts`, amendment A-14; this change keeps no copy). It is a pure string function (no `Number`): groups the integer part by 3 with the locale's separator (es-CL `.`, en `,`), uses the locale's decimal mark (es-CL `,`, en `.`), pads or checks to `minorDigits` of the country profile (0 for CLP in the fixtures), and refuses a text that is not a decimal string with a thrown error caught by the grid as `—` (the grid catches the error; the function belongs to P01). Examples: `5970` gives `5.970` in es-CL and `5,970` in en; `1.500000` for a quantity shows `1,500` (es-CL, scale 3 for kg) and `1.500` (en).

### D5. Start gate (`CheckoutGate`)

`CheckoutGate` (a computed signal) combines, in order: the `SaleStartGate` of P01/P06 (default closed), the replica (`ReplicaStatusService.canSell` of P03: `NEVER_SYNCED` gives `NO_REPLICA`, `BLOCK` gives `REPLICA_TOO_OLD`), and the till (`TillContext.activeTill()` null gives `NO_TILL`). The first failing reason is shown in `BlockedBannerComponent` with its action text: `NO_OPERATOR` and `SESSION_LOCKED` ("sign in"), `REVOKED` ("sign in again"), `LEASE_EXPIRED` ("connect this terminal to a server"), `SNAPSHOT_EXPIRED` ("connect to refresh operators"), `NO_REPLICA` ("prices are loading" with the loading state), `REPLICA_TOO_OLD` ("prices are older than the limit: connect to update"), `NO_TILL` ("open the till"). With `till.open` the action text is a link to `/till` (change `pos-terminal-navigation-menu`, D4). The gate decides only whether a **new** sale may start: with at least one line in the cart the cashier can finish the sale (open sales finish, doc 3 section 8.5). A `WARN` level shows the replica age in the status bar slot of P03 and does not block (criterion 10, warning half). With the gate closed and an empty cart, the scan field is disabled, the banner is `role="alert"`, and scans from the scanner port are ignored and **counted** in the banner ("2 scans ignored").

### D6. Providers and the replica trigger

`checkout.providers.ts`:
1. `REPLICA_CLIENT` (token of P03) is built when the credential exists: `createReplicaClient({ store, transport: createHttpFeedTransport({ baseUrl, storeId, fetch, authorize, maxSchemaVersion: 1 }), sha256, clock, storeId, supportedSchemaVersions: {min: 1, max: 1}, policy, onApplied })`, with the types of P03 as amended (the cursor state carries `appliedSeq`, A-3; `fetch` is `HttpPort['fetch']`, A-8). `baseUrl` is the branch server when `TerminalConfig.branchServerBaseUrl` is set, otherwise `masterBaseUrl`. For the branch server, `fetch` is `createLanFetch({ deviceAuth, baseFetch })` of P04 (amendment A-2): it adds the LAN headers and, on a 401, calls `recoverLanAuth()` once and repeats the request once; P07 builds no proof and hashes no body. For the master, `fetch` is the plain `HttpPort` fetch and `authorize` returns the bearer token of `deviceAuth.accessToken()`. When a sync still returns `AUTH_REQUIRED`, the trigger refreshes with `deviceAuth.accessToken()` (cloud) or calls `recoverLanAuth()` (LAN) and repeats once. `deviceAuth`, `createLanFetch` and `recoverLanAuth` are declared here as a structural port type satisfied by the P04 functions.
2. A fixed-interval trigger calls `requestSync()` at start and every `REPLICA_POLL_SECONDS` (default 15, a placeholder stop-gap; P18 derives the interval from the 20 s target and the hint and replaces this trigger, OQ-P07-2), with the `Retry-After` of a `TRANSIENT` result added to the next delay and a jitter of up to 20 percent.
3. `CatalogueCache` (P01) is created after the first applied page and `refresh()` runs on every `onApplied`.
4. `OperatorContext`, `TillContext`, `SaleStartGate` and `ApprovalRequester` are **read** (optional injection, fail-closed defaults of P01) and not provided here; P06 and P09 provide them.
5. `CHECKOUT_COMMANDS` entries for search, quantity, void, pay and cancel.
6. `CHECKOUT_READY` is the function the page awaits before it opens (credential read, catalogue cache built). Its factory reads `CHECKOUT_RUNTIME` **when the token is created**, inside the injection context, and the function it returns only uses that runtime; the page calls it from `ngOnInit`, where `inject()` is no longer allowed (NG0203). The page test replaces the token with a fake, so only a test of the real providers can see this.
Without a credential nothing starts and the route shows the blocked banner `NO_OPERATOR`.

### D7. Speed proof (criterion 8)

`features/checkout/testing/scan-timing.spec.ts` (Vitest) builds a catalogue of 50,000 presentations and 100,000 price entries, a `CheckoutService` over `createInMemoryStore` and then over the Node SQLite adapter (the second only in the Jest-hosted `slow` project because Vitest here runs in a browser-like environment; the helper is shared), emits 200 scans through the fake `ScannerPort` one after another, and measures with `performance.now()` the time from the scan event to the moment the signal holds the new line **and** the store write has committed. It prints and writes to the report `p50`, `p95`, `max` for each store. Pass bound: `p95` at most 50 ms (placeholder; the budget for the whole path is the 150 ms scan-to-line target of `architecture.md` OQ-16, itself a placeholder, of which render and paint use the rest). The browser render measurement (event to frame) on the reference machine and Android is **not** run here: it is the Playwright spec `scan-to-line-timing` written by P23, which reports p50, p95, max and the target in a table. Numbers are labelled "reference machine, not a requirement".

### D8. 200 offline sales (criterion 1, gate W2)

`features/checkout/testing/offline-200.spec.ts` (and the same body in the Jest `slow` project for SQLite):
1. Stores: in-memory and, second run, the Node SQLite adapter on a temporary file. Catalogue: the fixture catalogue of P01 (butter 3 x 250 g among 40 presentations) in the replica. Network: `fetch` is a spy that throws, and the replica trigger is not started (the run starts "with the network cut"); the test asserts 0 fetch calls at the end.
2. Script (seed 20261204, sale `i` from 1 to 200): 1 fixed-presentation line by scan with a `*` prefix; if `i % 2 = 0` a second line by search, quantity edited to a value from 2 to 5; if `i % 3 = 0` a weighted line (scale fake `1.500` kg); if `i % 10 = 0` a manual 5 percent discount on line 1 (within the cashier limit, no approval), and if `i % 50 = 0` a 10 percent discount instead, approved through a fake `ApprovalRequester` that returns a supervisor approval; if `i % 7 = 0` an extra line is scanned and voided; then tender and completion.
   Counts of the script: 66 sales with a weighted line (3, 6, ..., 198), 20 with a discount of which 4 (50, 100, 150, 200) are approved ones, 28 with a voided line (7, 14, ..., 196), 100 with two product lines.
3. Completion uses `testing/complete-with-test-signer.ts`, a **test-only** helper (OQ-P07-6): `TENDERING` (P01 transition), one cash `TenderRepository.record` for the total, `buildDocumentDraft`, `createTestSigner().port.sign` through a `FiscalGateway` adapter, `FiscalJournalRepository.appendRequest` and `recordResponse`, `verifyDocumentAgainstSale`, then `completeSale`. It repeats the order of the real flow of P10 and is replaced by it in P23; this is repeated code, flagged.
4. Assertions: 200 `COMPLETED` sales with sequences 1 to 200 without a gap; 200 `sale.completed` events, chain verified; 200 queue entries `PENDING` at level 0 with 200 distinct keys; every sale's lines carry the stamps of criterion 3; the butter sale has base quantity `0.750000`; totals of the completed sales equal the echoed totals (200 `MATCH`).
5. "After the network returns": the queue is drained through the reference driver of `@cc-suit/sync-core/conformance` into `createInMemorySyncServer({role: 'CLOUD'})`; the server holds exactly 200 `SALE` items, a second drain changes nothing (`ALREADY_KNOWN` for all 200), and the high-water mark of the terminal is 200. If the driver accepts only the in-memory store, the SQLite run first copies the 200 entries into a fresh in-memory store with `list` and `enqueue` (documented limitation, the drain logic is the same).
6. Timing: the in-memory run is expected under 60 seconds and the SQLite run under 120 seconds on the reference machine (placeholders that catch a quadratic loop, not requirements).

**Differences found in the build (2026-12-15).**
- The service has no discount command, so the run applies `applyManualDiscount` in the domain and goes to tender through the domain for the 20 sales with a discount (the service would overwrite the discounted sale with its own copy).
- The weighted line of the script is a scale label of the catalogue (source `SCALE`), not a typed weight from the scale fake.
- The identities of the run are UUIDs (the signing key and the sync contract require them) and the catalogue fixture takes the tenant as a parameter; the clock moves 5 s per sale so that the queue entries have distinct times and the server sees the sequences in order.
- The drain runs in a Node process of its own (`testing/drain-entries.cjs`, loaded with jiti): the in-memory server finds the contract files from `__dirname`, which the ESM runner of the terminal does not give. The proposed Jest `slow` project was not needed.
- The timing test spreads its 200 scans over sales of 100 lines (a sale holds at most `MAX_LINES` = 172).
- The SQLite run (item 1, second store) waits for `tender.sqlite.ts` and `fiscal-journal.sqlite.ts`, which are stubs of other lanes.
- The queue also would hold `AUDIT_EVENT` entries for unknown codes; the run has none, and asserts so.
- Shared files touched, one line each: `apps/terminal/tsconfig.json` (alias `@cc-suit/test-signer`), `tsconfig.app.json` (excludes `src/**/testing/**`), `tsconfig.spec.json` (includes it).

### D9. Accessibility and the UX rules

The cart is `role="grid"` with `aria-rowcount`; the selected row has `aria-selected="true"`; adding, voiding and a blocked scan are announced in a polite live region ("Added Butter 250 g, 3, total 5.970") and an assertive one for errors; colour is never the only signal (icons and text); contrast follows the shell's palette (checked with the Tailwind tokens, not by a new colour); focus is visible; dialogs trap focus and restore it. Loading state while the store opens and the catalogue loads (the first sync shows "Loading prices"); every error has a visible text and, when it can be retried, a retry button; buttons are disabled while their operation runs; a double press of `F9` or `Enter` runs once (the operation queue ignores a second `pay` while the first runs). Strings are `checkout.*` keys in `es-CL.json` and `en.json` (lane L7 owns the key); a test asserts that every key used by the feature exists in both files and that no string literal with letters is rendered by a template outside the catalogue.

### D10. End-to-end specs (written by P23, listed here)

`scan-adds-line`, `quantity-prefix`, `weighted-item-with-scale`, `weighted-item-typed`, `void-line-with-confirm`, `search-add`, `unknown-code-feedback`, `blocked-stale-replica`, `blocked-no-till`, `draft-recovery-after-reload`, `keyboard-only-sale-to-pay`, `scan-to-line-timing`. The scanner is the keyboard wedge (typed text and Enter), no real device.

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Fast scans interleave and a line is lost | Lost sale line | FIFO operation queue, 20-scans-in-one-tick test (D2) |
| A refused write shows a line | Cashier sells what is not saved | Publish after the commit only (D2) |
| Crash with a sale open | Lost work | Draft after each line, recovery dialog (D2) |
| Browser steals function keys | Commands do not work | Avoided `F1`, `F5`, `F11`, `F12`; every command is also a button |
| Scan speed target not met on the reference terminal | Cashiers reject the product | Two measurements, in-process here and in the browser in P23, numbers reported (D7) |
| Gate too strict or too loose | Cannot sell, or sells with stale data | Reason shown, finish rule, tenant policy from P03 |
| Test helper drifts from the real flow of P10 | 200-sale proof proves less | Replaced in P23; same order of steps, listed (D8, OQ-P07-6) |

## Resolved by S-1 amendments and remaining notes

1. **Amount formatter.** Resolved by S-1 amendment A-14: `formatDecimal` is owned by P01 and imported from `@cc-suit/pos-core`; this change deletes its own copy. One parity test (task 1.1) runs `packages/pos-core/conformance/sale/format-vectors.json` against the import the screens use.
2. **Replica client assembly** (D6 items 1 to 3) stays in this change (P03 OQ-P03-4, decided there). It uses P03 as amended: A-3 (the applied sequence is `ReplicaCursorState.appliedSeq`, no reserved replica record), A-8 (`HttpPort['fetch']`) and A-2 (`createLanFetch` and `recoverLanAuth` of P04, no proof code here).
3. **A replica poll trigger** is a stop-gap until P18 (OQ-P07-2).
4. **Context contracts** (`OperatorContext`, `SaleStartGate`, `TillContext`, `ApprovalRequester`, `FiscalGateway`) come from P01 D12. P06 and P09 implement them in other waves; until then the fail-closed defaults make the screen show the blocked banner, which the tests use as a feature.
5. **`CatalogueCache.search` and `CatalogueCache.resolvePresentation`** are provided by P01 (search results and recalled items have no barcode).
6. **The E5 reference driver** is assumed to accept any `LocalStore`; if it does not, the SQLite run uses the copy described in D8 item 5.
7. **`apps/terminal/e2e/`** is not in lane L7's owned paths; the Playwright specs of D10 are written by P23.
8. **Recovery of `TENDERING` and `AWAITING_DOCUMENT` drafts** into `checkout/pay` is required by P10 (its D6); it is specified here (D2, requirement "Draft recovery", scenarios "A sale already in payment") and tested in task 2.7.

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P07-1 | Key map | D3 | Data in one file |
| OQ-P07-2 | Replica poll interval until P18 | 15 s with jitter | P18 replaces the trigger |
| OQ-P07-3 | Stale rule for a sale in progress | Blocks only the start of a sale | A tenant option later |
| OQ-P07-4 | Typed weight when the scale fails | Allowed, message shown | Needs supervisor approval (P08 pattern) |
| OQ-P07-5 | Timing numbers | p95 50 ms in process, 150 ms scan-to-line labelled | Constants |
| OQ-P07-6 | Duplicated completion helper | Test-only, replaced in P23 | P10 exposes a testing entry point |
| OQ-P07-7 | Maximum lines on screen | 200 (P01 `MAX_LINES`) | Follows P01 |

## Differences found by the first real run (2026-12-22)

- **The page never opened on a real build.** `CHECKOUT_READY` was provided as `() => () => inject(CHECKOUT_RUNTIME).ready()`: the `inject()` ran when the page called the function from `ngOnInit`, outside the injection context, so Angular threw NG0203, `load()` caught it without a log and the page showed "No se pudo cargar la venta" with a retry that failed the same way. The page specs replaced the token with a fake, so no test reached the real factory. Fixed in D6 item 6 and task 4.2. The silent `catch` of `load()` hid the cause; it was found with a temporary log and the page still logs nothing (a logging port for the terminal is a separate decision).

## Added after the first real run: the shopper reads this screen (2026-12-22)

The checkout page is split into a customer zone and a cashier zone, and its dialogs are `absolute` over the cashier
zone, by the change `pos-terminal-customer-facing-till` (not archived yet). Nothing in D1 to D9 above is removed; the
banner, the key hints, the operator name and the notices stay in the cashier zone.
