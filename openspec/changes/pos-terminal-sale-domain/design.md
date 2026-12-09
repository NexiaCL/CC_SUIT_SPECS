# Design: POS terminal sale domain (P01)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lane L1, wave 1. Sources: `architecture.md` (D-3 rule 5, "Notes for the spec writer" items 3 and 6, R-3, R-9, R-10, risk table row R-11), `docs/pos-platform/02-technical-architecture.md` sections 6.3, 6.6, 6.10 (L1, L2), `docs/pos-platform/04-roadmap.md` section 6 (criteria 3 and 4), the frozen inputs of `proposal.md`, and the vendored library read in `../CC_SUIT_MAESTRA/packages/domain/src` (`pricing/totals.ts`, `pricing/types.ts`, `pricing/override.ts`, `conversion.ts`). Tax statements: none are made. Every rate in an example is a fixture value of the vendored library, not a tax rule.

## Context

`architecture.md` D-3 rule 5 says the library has `totalise`, `resolvePrice`, conversion and barcode, and that the sale state machine, the sale idempotency rules, permission evaluation and totals orchestration are written in `packages/pos-core`. E4 fixed the store: four sale statuses, a sequence allocated with the draft, and `complete` that can run once. E5 fixed the key string. E7 fixed the document draft and said the port checks five equalities and never recomputes `quantity * unitPrice` (A-2), so the line-level arithmetic is checked here, against the vendored library, and compared with the totals the port echoes.

## Goals / Non-goals

**Goals**
- One pure definition of a sale that every lane calls. No lane re-derives a key, a total or a transition.
- The completion of a sale is one transaction that also queues the upload, so a sale that is completed and not queued cannot exist (R-9, R-3).
- Totals on the screen, in the draft and in the document are the same numbers, proved over 1,000 generated baskets (criterion 4).

**Non-goals**
- Screens, SQLite, HTTP, timers (the caller passes time through `ClockPort`), the tender and receipt rules (P10), till (P09), return rules (P11), the upload client (P14), the operator login and verifiers (P06), the replica pull (P03).
- Promotions beyond the price rules of the master. Sale-level discounts (YAGNI; a later change).

## Decisions

### D1. Package areas and purity

Code lives in `packages/pos-core/src/{sale,checkout,idempotency,permissions}/`, each behind the `index.ts` barrel E3 created, so `src/index.ts` is not edited. Functions are pure or take ports as arguments (`LocalStore`, `ClockPort`, `SecureRandomPort`, `Sha256Hex`). Nothing imports `node:*`, `window`, `fetch` or a timer. A test lists the import specifiers of the four areas and fails on a forbidden one. `@cc-suit/pos-domain` is imported only through its root barrel and never its `cost` entry (E3 rule).

### D2. Sale states and the store mapping

Six states in `SaleBody.state`: `DRAFT`, `SUSPENDED`, `TENDERING`, `AWAITING_DOCUMENT`, `COMPLETED`, `CANCELLED`. E4 keeps four statuses (OQ-E4-1); P01 maps:

| `SaleBody.state` | `SaleRecord.status` (E4) |
|---|---|
| `DRAFT`, `TENDERING`, `AWAITING_DOCUMENT` | `DRAFT` |
| `SUSPENDED` | `SUSPENDED` |
| `COMPLETED` | `COMPLETED` |
| `CANCELLED` | `CANCELLED` |

Allowed transitions (9 of the 36 ordered pairs; the other 27, including every self pair, are refused with `ILLEGAL_TRANSITION`):

| From | To | Condition |
|---|---|---|
| `DRAFT` | `SUSPENDED` | at least 1 line (an empty cart is cancelled, not suspended); `suspend.count` rises by 1 and `suspend.label` is set from the context (null when none) |
| `DRAFT` | `TENDERING` | at least 1 active line and `totals.gross` above 0 |
| `DRAFT` | `CANCELLED` | none |
| `SUSPENDED` | `DRAFT` | none (resume) |
| `SUSPENDED` | `CANCELLED` | none |
| `TENDERING` | `DRAFT` | `tenderCount` is 0 (the caller passes it; tenders live in `TenderRepository`) |
| `TENDERING` | `CANCELLED` | `tenderCount` is 0 |
| `TENDERING` | `AWAITING_DOCUMENT` | the caller states `tendered >= totals.gross` (P10 computes it) |
| `AWAITING_DOCUMENT` | `COMPLETED` | the document response is recorded and `verifyDocumentAgainstSale` returned `MATCH` (D8) |

`TENDERING` to `SUSPENDED` is refused so that a sale with a captured tender cannot be recalled by another terminal. `AWAITING_DOCUMENT` has no way out except `COMPLETED`: it is the state that "no MFL means sale blocked" lands in after a tender was captured (OQ-P01-4). Before any tender is captured, a sale that cannot get a document stays `DRAFT` or `TENDERING` with `tenderCount` 0 and can be suspended or cancelled; P10 checks signing readiness before the first tender (see P10 design).
A completed or cancelled sale is immutable: every function that changes a sale throws `SALE_IMMUTABLE` (the store code of E4) before it builds anything.

### D3. `SaleBody` (JSON stored in `SaleRecord.body`, version 1)

```ts
interface SaleBody {
  schemaVersion: 1;
  kind: 'SALE' | 'RETURN';            // RETURN is filled by P11; P01 stores it and never interprets reference
  reference: JsonValue | null;        // null for SALE; owned by P11 for RETURN
  state: SaleState;
  tillId: string | null;              // set by P09/P10 when a till is open; null in unit tests
  operatorId: string;
  storeId: string;
  countryCode: string;
  currencyCode: string;
  profileVersion: number;
  masterVersion: string;              // decimal text of `cursorState.appliedSeq` of the replica (E4, amendment A-3; `"0"` when `getCursorState()` is null); stamped on every line too
  lines: SaleLine[];                  // order of entry; voided lines stay
  totals: { gross: string; net: string; tax: string } | null;   // from totalise; null while no active line
  approvals: Approval[];              // see permission-evaluation
  suspend: { count: number; publishedVersion: number | null; label: string | null };   // count of suspensions (the recall version of E5 D12); publishedVersion is the last version published to the branch server, null when never published; label is the cashier's text of at most 40 characters (P08)
  document: DocumentState | null;     // null until a document is requested
}
interface DocumentState { signingKey: string; state: 'REQUESTED' | 'ANSWERED'; kind: 'receipt' | 'invoice' | 'credit_note'; issuedAt: IsoTimestamp | null; series: string | null; number: number | null; typeCode: string | null; documentHash: string | null; instanceKind: string | null; nonFiscal: boolean | null }
```

`schemaVersion` is 1; a reader that meets another value throws `SALE_BODY_VERSION_UNSUPPORTED`. The stored body is the working state of the sale. What travels up is a projection of it, `buildSaleUploadBody` (D7), because the K5 mapper of P13 reads fixed root paths (`completedAt`, `currency`, `lines[].lineNo`, `total`, `tenders[]`) and must not see voided lines. `canonicalJson` of E4 is used wherever a hash is needed. A test measures the canonical JSON of a completed sale with `MAX_LINES` active lines and fails above 262,144 bytes (the E5 item limit). `MAX_LINES` was 200 (placeholder, OQ-P01-6) and is 172 after the size test of task 2.6 (worst-case lines: 200 character description, manual discount and override reference on every line; 173 lines measured 262,349 bytes); each line stores a whole `PriceQuote`, so if the measured size is over the limit the build lowers `MAX_LINES` to the largest value that fits, records the number in the report, and does not change the limit.

### D4. Lines and the C5 stamps

```ts
interface SaleLine {
  lineId: Uuid; lineNumber: number;               // 1.., never renumbered, gaps left by voids are kept
  status: 'ACTIVE' | 'VOIDED'; voidedAt: IsoTimestamp | null; voidReason: string | null;
  presentationId: string; variantId: string; productId: string; descriptionSnapshot: string;
  enteredQuantity: string;                        // quantity in the sold unit (presentations), Decimal string
  soldUnitCode: string;                           // code of the presentation (for example PACK-250G or KG)
  baseQuantity: string;                           // scale 6, from toBaseQuantity (the butter case: "0.750000")
  baseUnitCode: string;
  quote: PriceQuote;                              // the whole quote of the vendored library: price list id, entry row id and key, version number, tier, override reference, tax category code and rate, tax mode, master version, exact and rounded amounts
  manualDiscount: { type: 'PERCENT_OFF' | 'AMOUNT_OFF'; value: string; reasonCode: string; approvalId: Uuid | null } | null;
  source: 'SCAN' | 'SEARCH' | 'SCALE' | 'PRICE_EMBEDDED' | 'RETURN';       // RETURN: a line built from an original sale's stamps by P11
}
```

Criterion 3 asks the line to store presentation id, quantity in the sold unit and in the base unit, price list, price version, tax category and master version. They are `presentationId`, `enteredQuantity`, `baseQuantity`, `quote.priceListId`, `quote.entryRowId` with `quote.entryKey` and `quote.entryVersionNo`, `quote.taxCategoryCode` and `quote.masterVersion`. `PriceQuote` is stored whole, so a later audit can replay `resolvePrice`. A line is never priced twice with different snapshots: quantity edits re-run `resolvePrice` with the line's own `quote.masterVersion` snapshot if the replica has not changed, and otherwise with the new one and the line's `masterVersion` is updated together (a test pins this: a replica change during a sale re-stamps the whole sale at the next edit, never one line).

Operations (all return the new `SaleBody` and the event records the caller must write; none writes by itself except where stated):

| Function | Rule |
|---|---|
| `addLineFromResolution(body, resolution, quantity, deps)` | `resolution` is a `ResolutionResult` of the vendored `resolveBarcode` with status found. FIXED presentation: quantity must be whole, `toBaseQuantity` gives the base quantity. VARIABLE: quantity is the weight in the sold unit and must be a multiple of `minIncrement`. A scale-embedded code carries its own quantity. Failure codes are the library codes (`FIXED_QUANTITY_NOT_WHOLE`, `NOT_MULTIPLE_OF_INCREMENT`, `QUANTITY_NOT_POSITIVE`, `NOT_REPRESENTABLE`) wrapped in `SaleDomainError` with the same code |
| `changeQuantity(body, lineId, quantity, deps)` | same checks; a voided line refuses with `LINE_VOIDED`; re-prices the line; keeps `manualDiscount` and re-applies it |
| `voidLine(body, lineId, reasonCode, at)` | sets `VOIDED`; the line stays in `lines`; `totals` are recomputed without it; a second void refuses with `LINE_VOIDED`; voiding the last active line leaves `totals` null |
| `applyManualDiscount(body, lineId, discount, deps)` | see D5 |
| `removeManualDiscount(body, lineId, deps)` | re-prices without it |
| `markSuspendPublished(body, version)` | sets `suspend.publishedVersion` (only when `version` equals `suspend.count`); used by P08 after a successful publish to the branch server |
| `buildSuspendSummary(body, label)` | returns the recall summary of E5 D12 (D4b) |

**Build notes of S2 (decisions taken where the text was silent; code and tests follow them).**
- `deps` of the line functions: `PricingDeps { cache, tenantId, terminalId, at }`; `addLineFromResolution` adds `newLineId` (the sale domain draws no random numbers) and an optional `source` (`SCAN` default, `SEARCH`); a scale code sets `SCALE` or `PRICE_EMBEDDED` itself. `voidLine(body, lineId, reasonCode, at, deps)` and `removeManualDiscount` also take `deps`: the totals need the profile of the cache and a replica change re-stamps at any edit. `applyManualDiscount` takes the decision of `evaluatePermission` as `deps.permission.decision` and an optional `deps.approval` (the caller evaluates; `evaluatePermission` is written in section 7). The functions return the new `SaleBody` only: this change names no event record for them.
- The cache gains `presentationDetail(presentationId)` (variant, product, name, code, kind, base quantity, increment, base unit and its code), status ignored, so an edit of a line never needs a sellable flag. `PresentationRow` carries `minIncrement`.
- New codes: `PRICE_UNAVAILABLE` (the price engine status in `details.status`), `PRESENTATION_UNKNOWN`, `QUANTITY_INVALID` (a library quantity code the sale domain has no name for, `details.libraryCode`), `PERMISSION_DENIED`, `SALE_NOT_EDITABLE` (a line edit in `SUSPENDED`, `TENDERING` or `AWAITING_DOCUMENT`: fail closed; `COMPLETED` and `CANCELLED` stay `SALE_IMMUTABLE`), `SUSPEND_VERSION_STALE`, `MIXED_TAX_MODES`, `REFERENCE_REQUIRED`, `REFERENCE_NOT_ALLOWED` (a reference on a kind other than `credit_note`), `DOCUMENT_ROUNDING_UNALLOCATABLE`. The library codes `NOT_MULTIPLE_OF_RESOLUTION` and `EXCEEDS_STORAGE_SCALE` map to `NOT_REPRESENTABLE`.
- An amount discount is bounded by the base price of the line (`quote.basePrice`), the price the override applies to; "below the unit price" of the spec reads as that. The synthetic override ends one day after the instant the caller passes; a re-price uses the new instant.
- `buildSuspendSummary` removes control characters, keeps at most 40 characters and throws `LABEL_INVALID` when nothing is left; it throws `TRANSITION_CONDITION_FAILED` for a sale with no active line. `markSuspendPublished` throws `SALE_IMMUTABLE` for a finished sale.

### D4b. Recall summary

`buildSuspendSummary(body, label)` returns `{ v: 1, label: string (1 to 40 characters, control characters removed), lineCount: number, total: string, currency: string, items: { p: string (presentation id), q: string (entered quantity) }[] | null }`. `items` lists the active lines in order when there are at most 40 of them, else null (the sale can then be recalled only by the terminal that suspended it). The canonical JSON of a summary with 40 items of 10-character quantities is `40 x (6 + 36 + 7 + 10 + 2 + 1) = 2,480` bytes plus about 150 for the other members, under the 4,096 bytes of E5 D12; a test measures the largest case and fails above 4,096. The summary carries no price, no tender, no operator name and no customer data.

Caps: 200 active lines (`MAX_LINES`), quantity at most 6 decimals (library rule). `descriptionSnapshot` is the presentation name at the time of the scan, at most 200 characters (the port `Text200`), control characters removed.

### D5. Manual discount through the library, not beside it

A manual discount must change tax and rounding exactly as a price override does, or the displayed total and the document total can differ (R-10). Decision: the discount is a synthetic `OverrideVersion` added for that line to a copy of the `PricingSnapshot`: `id` and `overrideKey` `manual:<lineId>`, `versionNo` 1, `scopeType` `TERMINAL`, `scopeId` the terminal id, `priceListId` null, `presentationId` of the line, type `PERCENT_OFF` or `AMOUNT_OFF` (per unit of the presentation), `value`, `minQuantity` `"0"`, `validFrom` the sale instant, `validTo` the sale instant plus 1 day, `priority` 0, `isActive` true, `reasonCode` `MANUAL_DISCOUNT`. The library picks one override by scope specificity (`TERMINAL` first), then priority (lowest first) (`override.ts`, OQ-D4-21: never stacked), so the manual one wins. Consequences, all tested:
1. A manual discount replaces a master override on that line. It is refused with `DISCOUNT_WORSE_THAN_PRICE` when the discounted unit price is not below the current unit price (so a cashier cannot remove a better promotion). OQ-P01-1.
2. Example (fixture values): butter line, unit price 1,990.0000 per pack, 3 packs, inclusive, rate 0.190000. Without discount: gross 5,970, net 5,017, tax 953. With `PERCENT_OFF` 10: unit price 1,791.0000, exact line 5,373.0000, gross 5,373, net 4,515 (5,373 / 1.19 = 4,515.126), tax 858. 4,515 + 858 = 5,373.
3. `value` bounds: percent 0 exclusive to 100 inclusive; amount above 0 and below the unit price. Outside: `DISCOUNT_VALUE_INVALID`.
4. The discount needs permission evaluation (D9) before it is applied; `applyManualDiscount` takes the `Approval` the caller obtained and refuses with `APPROVAL_REQUIRED` when `evaluatePermission` says so and no approval is passed.

### D6. Catalogue reader (a piece the architecture list does not name)

The terminal needs, with no IO per scan, a synchronous view of the replica for `resolveBarcode` (`ReplicaPort` of the vendored library is synchronous) and a `PricingSnapshot` for `resolvePrice`. Nothing in P02, P03 or P07 owns that adapter, and P07 cannot (its paths are `features/checkout/**`). It is placed here, in `packages/pos-core/src/checkout/catalogue/`, because the lane owns the area and the code is pure:
`createCatalogueCache(replica: ReplicaRepository, options): Promise<CatalogueCache>` reads the K4 entity types the consumer expectations list (`vendor/k4/contracts/k4/consumer/terminal-sale.expect.json` and `terminal-pricing.expect.json`) through `list(entityType, {afterId, limit: 1000})` into memory and exposes `replicaPort()` (the vendored `ReplicaPort`), `pricingSnapshot()`, `masterVersion()` and `refresh()`. `resolvePresentation(presentationId)` returns the same resolution value that `resolveBarcode` returns for a found presentation (presentation, variant, product, units, scale information), so a line can be added from a search result (P07) or from a recalled sale's item list (P08) without a barcode; it returns null for an unknown, retired or unsellable presentation. `search(query, {limit})` serves the cashier's text search (P07): a folded-text index (one lower-case, accent-free string per sellable presentation, matched by substring per token, bounded top-N insertion) built at `build` and `refresh()` over the names and codes of products, variants and presentations, folded to lower case without accents (`normalize('NFD')` and removal of combining marks), prefix matches ranked before substring matches. `refresh()` is called by the app when the replica reports a new applied sequence (P03 emits it after `setCursorState`); it rebuilds into new maps and swaps them in one assignment, so a scan during a refresh sees the old or the new set and never a mix. `masterVersion()` is the decimal text of `ReplicaCursorState.appliedSeq` read through `replica.getCursorState()` (E4, amendment A-3), and `"0"` when the cursor state is null (a fresh store); no reserved replica record is read. Retired rows stay for the lookups the library needs (a retired barcode answers `RETIRED`, which the returns rule of P11 uses). Memory is bounded by the K4 allowlist; a budget test builds a cache from 50,000 presentations, 60,000 barcodes and 100,000 price entries generated in the test and asserts it completes in under 5,000 ms and holds the expected counts (the time is a labelled placeholder to catch an accidental quadratic loop, not a requirement).

### D7. Keys, atomic completion, sequence recovery

```ts
interface SaleKeyParts { terminalId: Uuid; sequence: number; uuid: Uuid }     // uuid = SaleRecord.saleId
saleKeyString(parts): string      // "SALE:" + terminalId + ":" + sequence + ":" + uuid   (E5 D4; 80 characters for sequence 1, 81 for 42)
signingKeyOf(parts): string       // "SIGN:" + terminalId + ":" + sequence + ":" + uuid  (same length, own prefix)
```

`signingKeyOf` is the pure function of `architecture.md` item 3 and answers OQ-FP-2 with the default "derived, not hashed": the prefix `SIGN:` keeps it apart from the upload key, the characters are inside the port alphabet `[A-Za-z0-9._:-]`, the length is 80 to 95 characters for sequences of 1 to 16 digits (port limit 16 to 128, A-3). Same sale gives the same key forever; two sales never share one (the sequence and the UUID are unique per sale). A return or credit note is its own `SaleRecord` with its own sequence and UUID, so its signing key differs from the sale it refers to.
`saleKeyString` is checked against `contracts/sync-v1/vectors/keys.json` of E5 in a test (the file is read, not copied).

**Upload body** `buildSaleUploadBody(body, tenders, ids, completedAt)` returns a closed JSON object (version 1) that satisfies the paths P13 reads (`pos-sync-sale-events-k5` D3 and D7, group B, written in parallel, not an S-1 contract):
`{ schemaVersion: 1, kind, saleId, terminalId, sequence, reference, storeId, tillId, operatorId, completedAt, currency, countryCode, profileVersion, masterVersion, lines: [{ lineNo, variantId, presentationId, productId, quantityBase, enteredQuantity, soldUnitCode, baseUnitCode, unitPrice, lineTotal, taxCategoryCode, taxRate, taxMode, priceListId, entryRowId, entryKey, entryVersionNo, manualDiscount }], voids: [{ lineNo, voidedAt, reasonCode }], total, net, tax, tenders: [{ method, amount, currency, referenceText }], document: { signingKey, kind, issuedAt, series, number, typeCode, documentHash, instanceKind, nonFiscal }, approvals }`. The root member `kind` is `SALE` or `RETURN` and is mandatory (E5 `sync-wire-contract`, amendment A-12: the body of a `SALE` upload item has the root member `kind` with the value `SALE` or `RETURN`; the ingest validator rejects any other value with `BODY_KIND_INVALID`). A return (`kind` `RETURN`) is a sale-aggregate document that takes the next terminal sequence and travels as a `SALE` upload item with the same key string and the same root paths, its `reference` set (the object `reference.originalSaleKey` with `terminalId`, `sequence`, `uuid`, copied verbatim from `SaleBody.reference`, which P11 fills), **positive line amounts and a positive `total` (the credit note) and negative tender amounts** (amendment A-28: reports and K5 branch on `kind` and never infer the sign; P11 builds the return lines positive and the tenders negative, and P01 does not flip any sign). `buildSaleUploadBody` copies `SaleBody.kind` verbatim, throws `UPLOAD_BODY_KIND_INVALID` for any other value, and a test feeds the produced body of each kind to `saleKindValidator` of the E5 conformance fixtures (accepted) and a `REFUND` body (rejected). Consumers that read the root paths (P11, P12 validator, P13 `pos.sale.completed` and `pos.return.completed`, P20 revenue) branch on `kind`.
`lines` holds the active lines only (a voided line appears in `voids`), `lineNo` is the sale's own line number, `quantityBase` is `baseQuantity` of the line (C5), `lineTotal` the rounded gross after the allocation of D8, `total` is `totals.gross`, `net` and `tax` the other two totals; `tenders` is read from `TenderRepository.listBySale` inside the same transaction (the store port; the tender rules are P10) and keeps `referenceText` (P13 never copies it into K5). The whole `PriceQuote` is not uploaded: the stamps that criterion 3 names are, flattened. `contracts/k5/sale-body-expectation.json` (owned by P13, `pos-sync-sale-events-k5` D7 as amended, same repository) is the single source of the sale body paths and a frozen input of this change's tests; P01 keeps no copy of the list (the former `K5_READ_PATHS` constant is removed). A test reads the file and checks that every path of it is present in the output of `buildSaleUploadBody` with the listed JSON type, once for a sale (`kind` `SALE`, the paths with `appliesTo` `RETURN` excluded) and once for a return (`kind` `RETURN`, every path including the return-only `reference.originalSaleKey.terminalId`, `reference.originalSaleKey.sequence`, `reference.originalSaleKey.uuid`, and the root `kind`). The upload projection carries `reference` (`null` for a sale, the object above for a return); this resolves the open point of P13 about the projection of `reference`. If the file is missing the test fails (no skip); until P13 merges, the test reads the copy that the lane base provides and the real file is checked at P23.

**Atomic completion** `completeSale(store, deps, input)`: inside one `store.transaction`: (1) read the tenders of the sale, (2) `sale.complete(saleId, { body: completedBody, completedAt })`, (3) `eventLog.append({ type: 'sale.completed', chained: true, payload: { saleId, key, documentHash } })`, (4) `uploadQueue.enqueue({ kind: 'SALE', idempotencyKey: saleKeyString, body: buildSaleUploadBody(...) })`. Three writes (the read is not a write), so a fault at write 1, 2 or 3 leaves none (E4 `FaultPlan`). Calling it for a sale already completed throws `SALE_ALREADY_COMPLETED` and writes nothing. A re-run after an `INJECTED_FAULT` completes once.
The event log entry is hash-chained because the completion is a fiscal event (doc 3 section 6.7). The upload item hash and the batch are made by P14 from the queue entry; this change does not call the network.

**Events that travel up** `recordUploadedEvent(store, deps, { kind, type, payload, chained, eventId? })` (an optional `eventId` makes a repeat idempotent: E4 returns the existing entry for a known `eventId` with the same type and payload, and the queue returns the existing entry for the same key and body; `deterministicEventId(kind, discriminator, sha256)` builds a v4-shaped id from a hash for callers such as P24 that need that; it runs its own `store.transaction`) and `recordUploadedEventIn(tx, deps, { kind, type, payload, chained, eventId? })` (which uses the repositories of a transaction the caller already opened, because a nested transaction is refused with `NESTED_TRANSACTION`, so P09 can open a till and write its event atomically) serve the three other upload kinds of E5 D4 (`TILL_EVENT`, `SIGNING_JOURNAL`, `AUDIT_EVENT`), whose key parts are the event log `seq` and `eventId`: in one transaction it appends the event log entry, then enqueues an upload entry with `idempotencyKey` `<kind>:<terminalId>:<seq>:<eventId>` and body `{ type, at, payload }`. Two writes; a fault at either leaves none. P09 (till), P24 (signing journal) and P07 (audit) call it, so the key rule exists once. `recordUnknownCodeScan(store, deps, { normalizedCode, symbology })` is the first user: `kind` `AUDIT_EVENT`, `type` `UNKNOWN_CODE_SCANNED`, `payload` `{ normalizedCode, symbology }` (the names P13 D7 reads; `normalizedCode` at most 64 characters, `symbology` at most 32 characters and the member is **omitted** when the scan has none, because P13 D7 types it "string or absent", never null). P07 calls it when the barcode resolution reports `UNKNOWN_CODE`; the call does not need a connection (the queue holds it).

**Sequence recovery** `recoverSequenceFloor(store, deps, terminalId, highWaterMark)`: in one transaction `sale.raiseSequenceFloor` and, only when the floor rose, an event log entry `sale.sequence.recovered` with `{ from, to }`. A mark at or below the local last sequence changes nothing and writes no event. P14 calls it after `getHighWaterMark` answers a counter rollback (E5 D8).

### D8. Totals, the document draft and the port comparison

`computeTotals(lines, profile, options)` calls `totalise` of the vendored library over the quotes of the active lines and returns `{ gross, net, tax }` at the currency's minor digits. The profile is the `COUNTRY_PROFILE` record of the replica (`CatalogueCache.profile()`).
`buildDocumentDraft(body, deps): DocumentDraft` (type of E7) maps: `kind` `receipt` (or `invoice`, `credit_note` chosen by the caller), `currency`, `taxMode` from the quotes (all lines of one sale share one mode; a sale with mixed modes refuses with `MIXED_TAX_MODES`), `issuedAt` the caller's claim, `lines[]` from active lines in order with `lineNumber` renumbered 1..n over active lines only (the port requires strictly increasing from 1 without gaps; the sale keeps its own numbers), `quantity` = `enteredQuantity`, `unit` the sold unit code, `unitPrice` the exact unit price at its stored scale, `discount` the per-line manual discount amount (gross unit price times quantity minus line amount, `"0"` when none), `lineTotal` the rounded gross of the line, `taxCode` the tax category code; `taxBreakdown[]` one entry per (category, rate) with `base` the net, `amount` the tax, `rate` as a percentage text; `totals` `{ subtotal: net, taxTotal: tax, total: gross }`; `receiver` null unless the caller passes one; `reference` null unless `credit_note`.
Document rounding (OQ-P01-2): when the profile rounds at `LINE`, each `lineTotal` is the rounded gross of its quote and the sum equals `totals.gross` by construction. When it rounds at `DOCUMENT`, line amounts are exact and may not add to the rounded total; the draft then allocates the difference by largest remainder over the active lines at the currency minor digits, ties to the lowest line number, so that `sum(lineTotal)` equals `totals.total` (the port's equality 1). This allocation is UNCONFIRMED against any tax rule and is a configuration of the Chile plug-in later (M02); the default is written so the port check never fails for a rounding reason.
Group sums: base and amount per tax code are the sums of the net and tax of the lines of the group after the same allocation, and the test asserts equalities 4 and 5 of the port (D4.2 of E7) over the generated baskets.

`verifyDocumentAgainstSale(body, response): { outcome: 'MATCH' } | { outcome: 'MISMATCH'; differences: { field: 'total' | 'subtotal' | 'taxTotal'; own: string; echoed: string }[] }` compares, as exact decimals (not as text), `body.totals.gross` with `response.document.totals.total`, `net` with `subtotal`, `tax` with `taxTotal`. `MATCH` needs all three equal. On `MISMATCH` the caller (P10) must not print, must not complete the sale and must raise a visible error; the document stays unfiscalised and the case goes to the event log as `document.totals.mismatch` (payload: field names and the two values, no line data). This is the scenario that the S-1 review asked P01 and P10 to carry: POS compares its own totals, computed with the vendored domain library, with the totals the fiscal port echoes. The test signer checks only the five arithmetic equalities and echoes `totals`, so the comparison is where a wrong line-level calculation is caught.

### D9. Permission evaluation

```ts
type Permission = 'sale.create' | 'sale.line.void' | 'sale.discount.apply' | 'sale.suspend' | 'sale.recall.any' | 'till.open' | 'till.close.blind' | 'till.close.review' | 'till.cash.move' | 'return.create' | 'return.retired-product' | 'receipt.reprint' | 'approval.grant' | 'report.till' | 'report.sync';
interface RolePolicy { permissions: Permission[]; limits: { maxDiscountPercent: string; maxLineVoidAmount: string; maxCashMovement: string; maxReturnAmount: string; maxVarianceAmount: string } }
type PolicyTable = Record<string, RolePolicy>;     // keyed by role name
evaluatePermission(policy: PolicyTable, roles: string[], request: { permission: Permission; amount?: string; percent?: string }): { decision: 'ALLOW' } | { decision: 'REQUIRES_APPROVAL'; needs: Permission; reason: 'LIMIT_EXCEEDED' | 'NOT_GRANTED' } | { decision: 'DENY'; reason: 'UNKNOWN_ROLE' | 'NOT_GRANTED' }
```
Which limit a permission is measured against (`LIMIT_OF`): `sale.discount.apply` against `maxDiscountPercent` (request `percent`), `sale.line.void` against `maxLineVoidAmount`, `till.cash.move` against `maxCashMovement`, `return.create` and `return.retired-product` against `maxReturnAmount`, `till.close.blind` and `till.close.review` against `maxVarianceAmount` (request `amount`, the absolute variance); every other permission has no limit. A request that carries no value for its limit (for example a discount with no `percent`) is `REQUIRES_APPROVAL LIMIT_EXCEEDED`, never `ALLOW`. Rules: the union of the permissions of the operator's roles applies; a limit is the maximum over the roles; a request with no role known in the table is `DENY UNKNOWN_ROLE`; a permission not granted but obtainable through `approval.grant` of another operator is `REQUIRES_APPROVAL NOT_GRANTED`; a request above a limit with the permission granted is `REQUIRES_APPROVAL LIMIT_EXCEEDED`. `approval.grant` itself is never approvable (`DENY`). An `Approval` is `{ approvalId: Uuid; permission; approverId; approvedAt; scope: 'ONLINE' | 'OFFLINE'; limitSnapshot: { percent?: string; amount?: string } }`; creating one is P06 (supervisor verifier), recording it in `SaleBody.approvals` is here.
**Source of the table (amendment A-4).** The table the terminal evaluates comes from the tenant's role definitions: E4 `OperatorSnapshot.roleDefinitions` is stored by `OperatorRepository.replaceSnapshot` and read with `OperatorRepository.getRoleDefinitions()`, and P06 `policyTableFrom(roleDefinitions)` turns them into a `PolicyTable` and provides it through `OperatorContext.policy()`. P01 does not read the repository and does not map definitions; it only evaluates the table it is given. `DEFAULT_POLICY_TABLE` stays as the **fail-closed default** used when no definition is stored (the default of `NO_OPERATOR_CONTEXT` and P06's fallback with its notice), never as the tenant's policy. Default table `DEFAULT_POLICY_TABLE` (placeholders, labelled; OQ-P01-3): roles `cashier`, `supervisor`, `manager`. Cashier: `sale.create`, `sale.line.void`, `sale.discount.apply`, `sale.suspend`, `till.open`, `till.close.blind`, `till.cash.move`, `receipt.reprint`; limits discount 5 percent, line void 20,000 (currency units), cash movement 50,000, return 0 (a return needs approval), variance 1,000. Supervisor adds `sale.recall.any`, `till.close.review`, `return.create`, `return.retired-product`, `approval.grant`, `report.till`, `report.sync`; discount 20 percent, line void 200,000, cash movement 500,000, return 100,000, variance 10,000. Manager has every permission; discount 100 percent, the other limits 9,999,999,999. These numbers are not recommendations. The role names of the default are placeholders; a tenant that names its roles otherwise gets its own table from `roleDefinitions` (A-4), and a role the table does not know is `DENY UNKNOWN_ROLE`.

**Build notes of S2 for D8 and D11.** `buildDocumentDraft(body, { kind, issuedAt, profile, receiver?, reference? })` totals the active lines itself with `computeTotals`; the tax breakdown totalises each (category, rate) group on its own with `totalise`, which is how the library rounds a group, so the group sums equal the totals at either rounding point. In exclusive mode `lineTotal` is the net of the line (the port's equality 2 is `total = sum(lineTotal) + taxTotal`) and the allocation target is `totals.net`. The allocation (`document-allocation.ts`) cuts each exact amount down to the minor digits and gives the missing units to the largest remainders, ties to the lowest position; it throws when the missing units are negative or more than one per line. `verifyDocumentAgainstSale` lists differences in the order `total`, `subtotal`, `taxTotal` and treats an echo that is not a decimal as a difference. The generator `conformance/sale/baskets.mjs` is an ES module that also prints its JSON (`node baskets.mjs [seed]`); the Jest tests run it in a child process because Jest runs CommonJS, and the test files live in `src/sale/` (the unit project matches `src`, `tests` and `test-support` only).

### D10. Golden fixtures and the conformance folder

`packages/pos-core/conformance/sale/` (outside `src/`, never bundled) holds `fixtures/sale-completed-butter.json`, `fixtures/sale-completed-weighted.json`, `fixtures/sale-with-discount.json`, `fixtures/sale-voided-line.json`, and `baskets.mjs` (the seeded generator of D11). The fixtures are the `SaleBody` plus the queue entry body of completed sales and are the sample payloads P12 (ingest validator) and P13 (K5 mapping) can read. They are generated by a script in the conformance folder and a test fails when the generated text differs from the committed text.

### D11. The 1,000-basket generator

A deterministic generator (a 32-bit linear congruential generator, multiplier 1664525, increment 1013904223, seed 20261204) builds 1,000 baskets of 1 to 12 lines from a catalogue of 40 presentations (20 FIXED with base quantities 0.25, 0.5, 1, 6, 12; 10 VARIABLE with min increment 0.005; 10 with a second tax category or rate), quantities 1 to 9 for FIXED and 0.005 to 9.995 in steps of 0.005 for VARIABLE, with a manual percent discount on one line in every 20 baskets and a voided line in every 15. The catalogue uses fixture rates and two profiles (one rounding at `LINE`, one at `DOCUMENT`; 500 baskets each). The expected sums are recomputed in the test with `Decimal` from the vendored library, not copied from the code under test.

### D12. Context contracts shared by the terminal lanes

Lanes L7 and L8 run in the same wave and cannot import each other's feature files, and P06 (wave 3) must supply what P07 to P11 (wave 2) consume. Angular injection tokens declared in a feature folder would force a cross-lane import. Decision: the contracts are **abstract classes in `pos-core`**, which Angular accepts as injection tokens without an Angular import in `pos-core` (`provide: OperatorContext, useValue: ...`), and every consumer injects them with `{ optional: true }` and falls back to a fail-closed default exported next to the class. Order of providers therefore never matters.
`ReadSignal<T>` is `() => T` (an Angular signal is assignable to it). All in `packages/pos-core/src/checkout/context.ts`:

| Class | Members | Fail-closed default | Provided by | Consumed by |
|---|---|---|---|---|
| `OperatorContext` | `operator(): ReadSignal<OperatorView \| null>` (`{operatorId, displayName, roles}`), `policy(): ReadSignal<PolicyTable>` | `NO_OPERATOR_CONTEXT` (operator null, `DEFAULT_POLICY_TABLE`) | P06 | P07, P08, P09, P10, P11 |
| `SaleStartGate` | `state(): ReadSignal<{ allowed: boolean; reason: StartBlockReason \| null }>` with `StartBlockReason` one of `NO_OPERATOR`, `SESSION_LOCKED`, `REVOKED`, `LEASE_EXPIRED`, `SNAPSHOT_EXPIRED`, `REPLICA_TOO_OLD`, `NO_REPLICA`, `NO_TILL` | `CLOSED_SALE_START_GATE` (allowed false, reason `NO_OPERATOR`) | P06 (operator, lease, snapshot); P07 adds the replica and till conditions on top | P07 |
| `TillContext` | `activeTill(): ReadSignal<{ tillId: string; openedAt: IsoTimestamp; operatorId: string } \| null>` | `NO_TILL_CONTEXT` (null) | P09 | P07, P10, P11 |
| `ApprovalRequester` | `request(req: ApprovalRequest): Promise<Approval \| null>` with `ApprovalRequest { permission; amount?; percent?; saleId: Uuid \| null; requesterId: Uuid; context: 'DISCOUNT' \| 'VOID' \| 'RETURN' \| 'TILL' \| 'RECALL' \| 'OTHER' }` | `REFUSING_APPROVAL_REQUESTER` (always null) | P06 | P08, P09, P11 |
| `FiscalGateway` | `sign(request, options?)`, `consult(request, options?)` (types of `@cc-suit/fiscal-port`, `PortResult`), `readiness(): ReadSignal<{ ready: boolean; reason: 'OK' \| 'NO_INSTANCE' \| 'LEASE_EXPIRED' \| 'UNKNOWN'; detail: string \| null; updateRequired: boolean; instanceKind: 'local' \| 'standby' \| 'cloud' \| 'test' \| null; level: 'N0' \| 'N1' \| null }` (`detail` carries the instance's blocker code, for example `custody_locked`; `updateRequired` is true when no common API major exists) | `UNAVAILABLE_FISCAL_GATEWAY`: `sign` and `consult` return `{ ok: false, error: { code: 'NO_INSTANCE', retryHint: 'none', origin: 'client' } }` without calling anything, `readiness` not ready with reason `NO_INSTANCE` | P24 and P25 (real); tests and development wiring (the test signer through an adapter written in P10) | P10, P11 |

The default of `FiscalGateway` is how "no MFL means the sale is blocked" holds before any instance exists: with no provider the sale cannot get a document. `ApprovalRequest` and `Approval` are defined in `permissions` of this change; P06 imports them. `StartBlockReason` is the list P06 uses (its `CAN_START_SALE` is `SaleStartGate`).
The abstract classes carry no logic and no Angular import; a test asserts that `pos-core` still has no `@angular` import and that each default object satisfies its class shape.

### D13. Shared amount formatter (amendment A-14)

One owner formats decimal strings for display: P01, in `packages/pos-core/src/checkout/format.ts`, with the vector table `packages/pos-core/conformance/sale/format-vectors.json` (lane L1, wave 1; both paths are inside the owned areas, see `parallel-plan.md` section 6 and E3 `lane-ownership-check`). It is exported from `checkout/index.ts` and therefore from the root barrel `@cc-suit/pos-core` (E3 re-exports each area barrel, so `src/index.ts` is not edited). P07, P09, P10, P11 and P19 import it and keep no formatter; P07 and P09 each run the vector file against their own re-export (parity test). P09 no longer owns `payments/format.ts`.

```ts
type AmountLocale = 'es-CL' | 'en';
formatDecimal(amount: string, minorDigits: number, locale: AmountLocale): string
class FormatDecimalError extends Error { code: 'FORMAT_AMOUNT_INVALID' | 'FORMAT_MINOR_DIGITS_INVALID' | 'FORMAT_LOCALE_UNSUPPORTED' }
```

Rules (all string arithmetic: no `Number`, `parseFloat`, `toFixed`, `Intl` or `BigInt`; the function is pure and does no IO):
1. `amount` is a canonical decimal string `^-?(0|[1-9][0-9]*)(\.[0-9]+)?$` of at most 64 characters. Anything else (empty text, spaces, `+1`, `1e3`, `12,5`, `.5`, `5.`, `007`, `1.2.3`, `NaN`) throws `FORMAT_AMOUNT_INVALID`. The error message never echoes the input.
2. `minorDigits` is an integer from 0 to 6, else `FORMAT_MINOR_DIGITS_INVALID`. It is the number of fraction digits of the output for money and the display scale for a quantity (P07 formats `0.750000` with 3).
3. Fewer fraction digits than `minorDigits`: pad with zeros (`2.5` with 2 gives `2.50`). More: round **half away from zero** on the digit string (`0.005` with 2 gives `0.01`, `-1990.5` with 0 gives `-1991`), with carry through the integer part (`999.995` with 2 gives `1000.00`). The rounding is a display rule only; the totals of a sale are never derived from formatted text, and amounts shown are normally already rounded by the library at the currency's minor digits.
4. Integer part grouped by 3 digits from the right, always when it has 4 or more digits (no minimum-grouping exception). Separators: `es-CL` groups with `.` and uses `,` as the decimal mark; `en` groups with `,` and uses `.`. No decimal mark when `minorDigits` is 0. Output is ASCII only: no currency symbol, no non-breaking space, no spaces.
5. A negative value keeps a leading `-` before the first digit in both locales. A value that rounds to zero is printed without the sign (`-0.4` with 0 gives `0`; `-0` gives `0`).
6. Any other locale throws `FORMAT_LOCALE_UNSUPPORTED` (the app maps its i18n locale to one of the two before calling).
7. Integer parts of any length are supported (no precision loss above 2^53): the test formats `12345678901234567890.123456`.

The vector file is `{ "version": 1, "cases": [{ "id", "amount", "minorDigits", "locale", "expected" }], "errorCases": [{ "id", "amount", "minorDigits", "locale", "code" }] }`, with 24 value cases and 14 error cases (listed in `specs/amount-formatting/spec.md`). The test of P01 runs every case against `formatDecimal`; a second test fails when a case id repeats or when a consumer's re-export is not the same function object (`Object.is`) as the barrel export. The static test of D1 forbids `Number(`, `parseFloat` and `toFixed` in `format.ts`.

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Upload body differs from what P13 and P20 read | Every sale unmappable | Frozen-input test over `contracts/k5/sale-body-expectation.json` for a sale and for a return (D7) |
| Totals differ between screen and document (R-10) | A document signed with another total | `verifyDocumentAgainstSale` over 1,000 baskets and the blocking rule (D8) |
| A sale completed but not queued (R-3, R-9) | Revenue lost | One transaction of three writes, fault test at each write (D7) |
| Key collision between upload and signing | One key means two things | Prefixes `SALE:` and `SIGN:`, test that they differ for every sample |
| Manual discount hides a better promotion | Margin loss | `DISCOUNT_WORSE_THAN_PRICE` (D5) |
| Catalogue cache stale after a replica apply | Old price on a line | `refresh()` swaps whole maps; the line stamps `masterVersion`, so the stale stamp is visible in the sale (D4, D6) |
| A lane forgets the optional injection and crashes without a provider | Start-up error in production | Lint rule in the tests of P07 to P11 that every `inject(<context class>)` passes `{ optional: true }` |
| A consumer keeps its own formatter and shows another number than the vectors | Two formats of one amount | One owner and one vector file; P07 and P09 parity tests (D13) |
| Policy numbers taken as recommendations | Wrong limits in production | Labelled placeholders used only as the fail-closed default; the tenant table arrives through `roleDefinitions` (A-4, OQ-P01-3) |
| Rounding allocation at document level is wrong in law | Wrong printed line totals | UNCONFIRMED, isolated in one function, the Chile plug-in may replace it (OQ-P01-2) |

## Resolved by S-1 amendments and still open

Resolved by S-1 amendment (register in `factory/jobs/027-phase2-pos-and-signing/s1-review.md`, section "S-1 amendments"):

1. Resolved by S-1 amendment A-4: the policy table beside the operator snapshot. `OperatorSnapshot.roleDefinitions` and `OperatorRepository.getRoleDefinitions()` exist in E4; P06 builds the `PolicyTable` with `policyTableFrom`; `DEFAULT_POLICY_TABLE` is only the fail-closed default (D9).
2. Resolved by S-1 amendment A-3: the applied sequence. `ReplicaCursorState.appliedSeq` is the source of `masterVersion` (D3, D6); no reserved replica record.
3. Resolved by S-1 amendment A-12: returns on the `SALE` upload kind. The body root member `kind` is `SALE` or `RETURN`, validated by E5 (`BODY_KIND_INVALID`); consumers branch on it (D7).
4. Resolved by S-1 amendment A-14: the shared amount formatter. P01 owns `formatDecimal` (D13).
5. Resolved by S-1 amendment A-2: P01 builds no LAN proof and imports nothing from `identity/`; P04 owns `DeviceAuth`, `lanHeaders`, `createLanFetch`, `registerLanKey` and `recoverLanAuth`.

Still open (not S-1 contracts, recorded here and in the report):

6. **No change owns the catalogue reader of D6.** It is placed in this lane's area (`pos-core/src/checkout/`) by this change. The S-3 reviewer should confirm that the list of `architecture.md` accepts the addition.
7. **`runStoreConformance` has no filter.** Not used by P01 (it tests against the in-memory store only), noted for P02.
8. **The sale body is not in an S-1 contract beyond the root member `kind`** (E5 treats the rest as opaque). P13 (`pos-sync-sale-events-k5` D7) owns `contracts/k5/sale-body-expectation.json`, the single source of those paths; D7 of this change tests against it (no second list).
9. **No change produces `TILL_EVENT`, `SIGNING_JOURNAL` or `AUDIT_EVENT` queue entries except through `recordUploadedEvent`.** It is added here (D7) so P07, P09 and P24 share one key rule.

## Findings for other changes (S-3 comparison with P13 and E5; not edited here)

- **P13 D7 `kind` path: resolved.** P13 D7 as amended lists the root `kind` and the return-only `reference.originalSaleKey.*` paths; P01 produces them and tests them against the file (D7). No action left for P13.
- **`symbology` type.** P13 D7 types `payload.symbology` "string or absent" while its `pos.unknown-code.scanned` data accepts "string 1 to 32 or null". P01 omits the member when absent (D7), which satisfies both.
- **P13 key length bound.** P13 states a `SALE` key has 81 to 106 characters; with a 1-digit sequence it has 80 (5 + 36 + 1 + 1 + 1 + 36). Not changed here.

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P01-1 | Manual discount with a master override on the line | Replaces it, refused if worse (D5) | Stacking rule becomes a library change in MAESTRA, outside this job |
| OQ-P01-2 | Allocation of the rounding difference when the profile rounds per document | Largest remainder, ties to the lowest line (D8) | One function replaced by the plug-in policy |
| OQ-P01-3 | Role names, permissions and limits | Tenant table from `roleDefinitions` through P06 (A-4); `DEFAULT_POLICY_TABLE` placeholders only as the fail-closed default (D9) | Numbers of the default change in one constant |
| OQ-P01-4 | A card payment approved and then no document | The sale stays `AWAITING_DOCUMENT` and is retried (D2); supervisor resolution is not built | A later change adds a supervisor "refund and cancel" path |
| OQ-P01-5 | Signing key equals the sale key verbatim or a derived string | `SIGN:` prefix, same parts (D7) | One function; the port treats the key as opaque |
| OQ-P01-6 | Maximum lines per sale | 172 active lines (200 placeholder lowered by the size test, task 2.6) | One constant |
