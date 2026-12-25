# Design: POS terminal returns and credit notes (P11)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`), lane L8, wave 2 (after P10). Sources: `docs/pos-platform/04-roadmap.md` section 6 (increment 2.7, criterion 6), `docs/pos-platform/02-technical-architecture.md` section 6.6 (returns across terminals: the return stores a reference to the original sale; cumulative returned quantity is checked when the branch server is reachable, at sync otherwise; amount limits bound the loss), 7.6 and 8.5, `architecture.md` (R-10, "Sale without a document"), E7 design D4.2 (`credit_note`, `CorrectionReference`), D8 (`CorrectionPolicy`), D9 (test signer `T-CRN`), P01 design D3, D4, D8, D9, P10 design D3, D4, D5. Tax and legal wording is UNCONFIRMED: which correction option applies, and whether a credit note is the legal form, belongs to the country plug-in (OQ-5, OQ-17); this change only issues the document the port offers.

## Context

A credit note in the port is a document of kind `credit_note` with a non-null `reference` naming the original document and a reason; its amounts are non-negative decimals (the port has no negative amounts). In this platform a return is its own `SaleRecord` (own sequence, UUID, signing key and upload key), so the exactly-once and signing rules are the sale rules unchanged. The original sale's lines carry the stamps of criterion 3 (the whole `PriceQuote`), which is why a return can be priced without the catalogue.

## Goals / Non-goals

**Goals**
- A return never refunds more than was sold, in quantity or in money, even over several partial returns.
- The credit note's amounts come from the original line, so a price change or a retired product does not change what is refunded.
- Permissions and limits apply; every return is audited and linked to the original sale and document.

**Non-goals**
- Returns of sales made on another terminal or before the local data was kept (OQ-P11-1). Exchanges, store credit, restocking (stock is a later phase). Annulling a credit note. Cash-back on card refunds beyond the original tender mix. The cumulative check across terminals (server side).

## Decisions

### D1. Layout

`packages/pos-core/src/returns/`: `lookup.ts`, `eligibility.ts`, `reprice.ts`, `build.ts`, `refund.ts`, `reference.ts`, `errors.ts`. Addition in `src/receipt/`: `reference-block.ts`. `apps/terminal/src/app/features/returns/`: `returns.routes.ts`, `returns.providers.ts`, `returns-page.component.ts` and the step components `find-sale`, `select-lines`, `review`, `refund`. Strings `returns.*`.

### D2. The return sale record

`startReturn(store, deps, input)` (`input`: `originalSaleId`, `selection` of `{ originalLineNo, quantity }`, `reasonCode`, `reasonText`, the `actor` with roles and policy, `tillId`, the store and master facts, the country profile, `isActivePresentation`, `increments` and `requestApproval`) checks the original, the window, the quantities and the permission, prices the credit (D4) and creates a `SaleRecord` with `createDraft` (new sequence and UUID) whose `SaleBody` has `kind: 'RETURN'`, `tillId` of the active till, and `reference`:
```ts
interface ReturnReference {
  schemaVersion: 1;
  originalSaleKey: { terminalId: Uuid; sequence: number; uuid: Uuid };   // the original sale's key parts
  originalDocument: { kind: 'receipt' | 'invoice'; series: string | null; number: number; issuedAt: IsoTimestamp; typeCode: string | null };
  lines: { originalLineNo: number; quantity: string; retiredProduct: boolean;
           gross: string; net: string | null; tax: string | null }[];   // what this line refunded; net and tax are null at DOCUMENT rounding
  reasonCode: ReturnReasonCode;             // D6
  reasonText: string | null;                // at most 200 characters, no control characters
}
```
The lines of the return are `SaleLine`s with `source: 'RETURN'`, the original `presentationId`, `descriptionSnapshot`, `soldUnitCode`, `enteredQuantity` and `baseQuantity` of the **returned** quantity, and a `quote` built by D4. The state machine, totals, draft, completion and upload of P01 apply unchanged; the stored `totals` are the credit note's (positive). Tenders of a return are **refund** tenders with negative amounts (E4's `DecimalString` allows them; the upload body carries them).

### D3. Finding the original sale and what can still be returned

`findSale({ by: 'DOCUMENT' | 'SALE_NUMBER' | 'RECENT', ... })` reads this terminal's completed sales only:
- `DOCUMENT`: series and number typed (or scanned from the receipt's printed text): scans `listByStatus('COMPLETED', {afterSequence, limit: 200})` pages backwards from the last sequence (`getSequenceState`) for at most 2,000 sales (placeholder) comparing `body.document.series` and `number`.
- `SALE_NUMBER`: `findByKey(terminalId, sequence)`.
- `RECENT`: the last 50 completed non-return sales with time, document number and total.
A sale that is not found says so: `checkout.returns.notOnThisTerminal` ("return it at the terminal that sold it, or ask a supervisor"; OQ-P11-1: no route of E5 or P15 looks up another terminal's sale; a branch-server lookup would be a new contract).
**Returnable quantity** per original active line: `sold - returned`, where `returned` is the sum of `reference.lines[].quantity` of COMPLETED `RETURN` sales whose `originalSaleKey` equals the original's, found by paging `listByStatus('COMPLETED', {afterSequence: original.sequence})` (a return is always later than its sale). A line with nothing returnable is shown but cannot be selected. The check is local; across terminals it happens at sync and a breach is flagged for supervisor review (doc 3 section 6.6; server side, not here).
**Return window** (OQ-P11-2): `returnWindowDays` 90 (placeholder, chosen equal to the K4 retired-row retention default, OQ-F13); the age is `now - document.issuedAt` (the sale time when there is no document). At 90 days exactly it is allowed; at 90 days and 1 ms it is refused with `RETURN_WINDOW_EXCEEDED`; no override in Phase 2.
**Retired product**: a line whose presentation is retired or unknown in the replica (`CatalogueCache.resolvePresentation(id)` returns null, P01) is returned from its own stamps and flagged `retiredProduct: true`; within the window it is accepted when the operator (or an approver) holds `return.retired-product`; otherwise `RETIRED_PRODUCT_APPROVAL_REQUIRED`. This is acceptance criterion 6, second sentence.
**Limits**: `evaluatePermission(policy, roles, { permission: 'return.create', amount: credit gross })` (limit `maxReturnAmount`; with the placeholder policy a cashier has no `return.create`, so a supervisor approval is needed for every return, and a supervisor approves up to 100,000, a manager above) through the `ApprovalRequester` (context `RETURN`); a retired line needs the approver to hold `return.retired-product` as well (`APPROVER_LIMIT` otherwise).

### D4. Pricing the credit note from the stamps (`repriceFromQuote`)

For a returned quantity `q` of an original line with stamped `quote`, the credit amounts are computed by the vendored engine from a snapshot rebuilt from the stamp: a profile (`currencyCode`, `currencyMinorDigits`, `roundingPoint`, `roundingMethod`, `profileVersion`, `priceTaxModeDefault` = `quote.taxMode`, no cash step), one price list and one price entry whose `unitPrice` is `quote.unitPrice` (the exact unit price after the original override or manual discount), one tax category and rate (`quote.taxCategoryCode`, `quote.taxRate`), one assignment at tenant scope valid from the epoch, then `resolvePrice` with quantity `q` and `at` equal to the original sale's instant. The catalogue is never read, so today's price, a retired product or a tax change cannot alter the refund.
**Remainder rule**: let `R` be the gross already refunded for that line by earlier completed returns (read from the `gross`, `net` and `tax` members of the `reference.lines` of those returns, which `buildReturnLines` writes from the allocated line amounts of the return's document; found in the same page scan as the returned quantities). If `q` equals the quantity still returnable (the **last** portion), the line's gross is `original gross - R`; with a profile that rounds at `LINE` the net and the tax are the original net and tax minus those already refunded (so the cumulative equals the original exactly); with a profile that rounds at `DOCUMENT` only the gross has the remainder rule and the net and tax come from `totalise` over the return's quotes (the cumulative may differ from the original by at most one minor unit per tax group; OQ-P11-5, UNCONFIRMED). A full return in one go therefore reproduces the original line exactly. Worked example (fixture values, recomputed in the test): butter 3 x 1,990, original gross 5,970, net 5,017, tax 953. Return 1: gross 1,990, net 1,672, tax 318. Return 2: the same. Return 3 (the last one): gross 5,970 - 3,980 = 1,990, net 5,017 - 3,344 = 1,673, tax 953 - 636 = 317. Cumulative gross 5,970, net 5,017, tax 953.
The credit note `totals` are `totalise` of the return quotes (or the sums by the remainder rule at `LINE`), and `buildDocumentDraft` (P01) maps them to the port's `Totals` with `kind: 'credit_note'`, `reference` from D5. `verifyDocumentAgainstSale` (P01) compares them with the echo as for a sale.

### D5. The reference and the document

`buildCorrectionReference(returnBody)` returns the port's `CorrectionReference`: `originalKind` (from `reference.originalDocument.kind`), `originalSeries`, `originalNumber`, `originalIssuedAt` (the original document's instance time), `reasonCode` (D6), `reasonText` (a fixed text from the reason when none is typed, at most 200 characters). `requestDocument` of P10 is called with `kind: 'credit_note'` and this reference. The port requires a non-null reference (`/document/reference`), so a return with no original document (the original was never issued a document: impossible for a completed sale) is refused `ORIGINAL_HAS_NO_DOCUMENT`. The correction **option** (withdraw or credit note, ADR-007 AN-1 and AN-2) is the plug-in's business: this change always requests a credit note because that is what the roadmap asks (criterion 6); if the instance answers that a credit note is not allowed (`DOCUMENT_KIND_NOT_ALLOWED`), the return stays `AWAITING_DOCUMENT` with a definite refusal (P10 outcome) and a supervisor must act (OQ-P10-5).

### D6. Reasons

The reason list of the screen is the constant `STANDARD_CREDIT_NOTE_REASON_CODES` exported by `@cc-suit/fiscal-port` (S-1 amendment A-15; vendored with the E7 copy): `DEFECTIVE`, `WRONG_ITEM`, `CHANGED_MIND`, `PRICE_ERROR`, `OTHER`, each with a code and a description. The terminal keeps no list of its own and asks for no E7 spec update: every plug-in's `CorrectionPolicy.reasonCodes` includes these five, the plug-in conformance suite fails a plug-in that omits one, the `ZZ` test plug-in lists exactly these five, and the instance validates the code against its plug-in. The screen shows the translated label of each code (`returns.reason.<code>`), and `reasonText` falls back to the fixed text of the reason. A code outside the constant is not offered; if an instance still answers `VALIDATION_ERROR` at `/document/reference/reasonCode`, the screen shows the code text and the sale stays `AWAITING_DOCUMENT` (P10 `DEFINITE_REFUSAL`).

### D7. Refund and the till

A return follows the order of effects of P10 with refunds as the tenders: `TENDERING` with `remaining = gross`, then refund captures, then `AWAITING_DOCUMENT`, then the document, then completion.
- **Cash refund** `captureRefundCash({saleId, amount})`: amount up to `remaining`; the drawer must hold it: `REFUND_EXCEEDS_DRAWER` when the expected cash of the till (P09) is below the amount (the cashier pays the rest by card or asks a supervisor to put cash in); one transaction: `tender.record` with `method` `CASH`, amount `-amount`, `referenceText` `CASH:REFUND`; `appendRefundMovement` (`REFUND_CASH`, `-amount`); the drawer opens after the commit.
- **Card refund** `captureRefundCard({saleId, amount})`: through `PaymentTerminalPort.confirmExternalPayment` with a **negative** `amount` (the type is `DecimalString`, which allows a sign; the manual adapter of P10 shows "refund" when the amount is negative; OQ-P11-4: E4 does not define refunds on the port, and the fake accepts any decimal; if it rejects negatives this change asks for an E4 spec update); approved gives `tender.record` (`CARD_EXTERNAL`, `-amount`, reference) and `REFUND_CARD_EXTERNAL`; declined records nothing. A refund by card is allowed only up to the amount originally paid by card on the original sale (the sum of that sale's `CARD_EXTERNAL` tenders minus earlier card refunds), so a return cannot turn a cash sale into a card refund; cash may refund any amount up to the drawer.
- The sum of refund tenders must equal the credit gross to proceed (`TENDER_INCOMPLETE` otherwise). A cash rounding step does not apply to a refund (OQ-P10-2 applies to payments only).
- `RETURN` sale completion uses `completeSale` (P01, upload kind `SALE`); the upload body has the root member `kind` with the value `RETURN` (part of the E5 `SALE`-kind contract, amendment A-12), `reference`, positive `lines` and `total`, negative `tenders`. After completion an `AUDIT_EVENT` of type `RETURN_CREATED` is queued with `{ returnSaleId, originalSaleKey, approvalId, reasonCode, retiredProduct, amount }`. Build finding: `requestDocument` of P10 calls `completeSale` of P01 inside itself and `sale/` is not an owned path of this lane, so the event cannot share the completion transaction. `completeReturn` (a wrapper over `requestDocument`) writes it **after** the outcome `COMPLETED`, through `recordUploadedEvent` with the deterministic id `deterministicEventId('AUDIT_EVENT', 'RETURN_CREATED:<return sale id>')` and a payload read only from the stored body, so a call repeated after a stop between the completion and the event writes the missing event and a repeat of a finished return writes nothing new (the store returns the existing entry for a known id with the same payload, and the queue key is built from that entry). Writing it before the completion is possible but would audit a return that never completes, and sharing the completion transaction needs a change in `sale/`: so it follows. Known gap: nothing re-runs `completeReturn` by itself after a stop between the completion and the event write. The terminal catches the failure, sees the sale `COMPLETED`, shows the phase `AUDIT_PENDING` with a retry button, and the retry (the same call) writes the event once; after an app restart at that point nothing retries it: the return stays completed with no event (a view that lists completed returns without a `RETURN_CREATED` would find it; none is planned here).

### D8. Receipt of a credit note

The receipt model of P10 gets an optional `reference` member for a return: `{ originalLabel: "<kind label> <series>-<number>", originalIssuedAt, reasonLabel }`, printed under the document block, and the document kind label is the credit note's. Refund tenders print as `Refund cash` and `Refund card` with positive amounts. The reprint of P10 works for a return (the journal holds the response). Golden bytes for one credit note receipt at 48 columns live in `src/receipt/__golden__/`.

### D9. Screens

Route `returns` (E3 stub), children in `returns.routes.ts` (build note: the reason list is the second mode of the `select-lines` component, not a fifth component, and the credit note has a manual retry button instead of the automatic timer of the pay screen): **find** (a field for the receipt number typed as `series-number` or the sale number, Enter searches, the recent list below with arrows), **select** (the lines with sold, returned and returnable quantities; Space or Enter selects a line and opens the quantity field; `F8` selects all returnable; the reason list; a retired-product notice), **review** (the credit note lines, totals, the approval request, the refund method with the amount left), **refund** (cash or card with the P10 manual dialog), **document and receipt** (the P10 states and the `receipt` route). Keyboard-first with the rules of P07, `returns.*` strings, loading and error states, disabled buttons while running, a double Enter runs once, live announcements, dialogs trap focus.

### D10. End-to-end specs (written by P23, listed here)

`return-one-line`, `return-partial-then-rest`, `return-retired-product`, `return-needs-supervisor`, `return-window-exceeded`, `return-cash-exceeds-drawer`, `credit-note-receipt-and-reprint`.

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Refund larger than the sale | Loss | Returnable quantities, remainder rule, cumulative gross never above original (property test over 1,000 baskets) |
| Refund priced from today's catalogue | Wrong amount | Pricing from stamps only; the catalogue is not read for amounts (test with a changed and a retired product) |
| Revenue counted twice or with the wrong sign downstream | Wrong reports | `kind` `RETURN` in the upload body; findings for P13, P12, P20 |
| A cash sale refunded onto a card | Fraud | Card refunds limited to the card amount of the original |
| Cross-terminal double return | Over-refund | Local check; server check at sync flagged; amount limits |
| Return of a sale from another terminal impossible | Customer sent away | Documented limitation; supervisor path later |
| Credit note refused by the instance | Customer waiting | P10 outcomes and supervisor message |

## Resolved by S-1 amendments and remaining notes

1. **No lookup of another terminal's sale.** Doc 3 section 6.6 assumes the branch server can check cumulative returns; E5 has no route for it and P15 lists none. Default: local only (OQ-P11-1). A new route on the branch server would be a spec update of E5 and P15. Not changed by the amendments.
2. **Reason codes.** Resolved by S-1 amendment A-15: the screen uses `STANDARD_CREDIT_NOTE_REASON_CODES` from `@cc-suit/fiscal-port`; the request for an E7 spec update is withdrawn.
3. **A refund through `PaymentTerminalPort`** with a negative amount (D7, OQ-P11-4) is not defined by E4. Not changed by the amendments.
4. **Returns on the `SALE` upload kind.** Resolved by S-1 amendment A-12: the `SALE` body root member `kind` (`SALE` or `RETURN`) is part of the E5 contract; the ingest validator (P12) rejects any other value with `BODY_KIND_INVALID`, and revenue and K5 events branch on it (P13 `pos.return.completed`, P20). This change only writes `kind: 'RETURN'`.
5. **`completeSale` and the return audit event** need one transaction; if P01 does not expose the transactional part, the order in D7 is used.
6. **`SaleLine.source` `RETURN`, `DocumentState.kind` and `issuedAt`** are in P01's types because of this change and P10 (P01 design D3, D4).
7. **Sync-time cumulative check** is server-side work (P12 or P20), not planned in the list; flagged.
8. **Amount formatter.** Resolved by S-1 amendment A-14: screens and the reference block import `formatDecimal` from `@cc-suit/pos-core` (P01).
9. **Sign convention (E5 vs P11 note).** Resolved by S-1 amendment A-28: a `RETURN` body has positive line amounts and a positive `total` (the credit note, the same sign as the port's non-negative decimals) and negative tender amounts (the refunds). The earlier note that the E5 example and this change differed on the sign is closed: the E5 example and its fixtures follow this convention, and this change writes no other. P13 maps the values as they are, P20 branches on `kind`.

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-P11-1 | Returns of sales from other terminals | Not supported in Phase 2 | New branch-server route |
| OQ-P11-2 | Return window | 90 days from the document time (placeholder) | Constant or tenant data |
| OQ-P11-3 | Reason codes | Resolved by A-15: `STANDARD_CREDIT_NOTE_REASON_CODES` | None |
| OQ-P11-4 | Card refund through the port | Negative amount, manual dialog | E4 update |
| OQ-P11-5 | Net and tax remainder with document-level rounding | Gross only, at most 1 unit per tax group (UNCONFIRMED) | Plug-in rule |
| OQ-P11-6 | Window for retired products | Same as the general window | Separate setting |
| OQ-P11-7 | Maximum lookback scanned | 2,000 sales | Constant |

## Differences found by the build (2026-12-24)

Written after the code, as the build report names them; the artifacts above already carry the first three.

1. **Reference lines carry amounts** (D2, D4): `gross`, `net`, `tax` per returned line, so the next return can take the remainder.
2. **`RETURN_CREATED` is written after the completion** (D7), with a deterministic event id, because `requestDocument` calls `completeSale` and `sale/` is not an owned path of this lane; the screen has the phase `AUDIT_PENDING` and a retry for the gap between the two writes.
3. **`startReturn` takes the whole selection** (D2), not only the original sale id: the quantities, the reason and the permission check are one unit of work, so nothing is written when any of them fails.
4. **Receipt labels** (D8): `ReceiptLabels` gets an optional member `returns` (`original`, `reason`, `refundMethods`, `reasons`) and the model a member `reference`; existing sale receipts and their goldens are byte-identical. The cash refund tender stores `CASH:REFUND` (`CASH_REFUND_REFERENCE` in `payments/methods.ts`), which a receipt does not print.
5. **A fully returned line** gives `QUANTITY_EXCEEDS_RETURNABLE` (not `LINE_NOT_RETURNABLE`), as the cumulative scenario asks; `LINE_NOT_RETURNABLE` is a line number the sale does not have.
6. **Card refund headroom** counts the card tenders of the original sale less the card refunds of its completed returns and of the return in progress.
7. **Finding (not redesigned)**: only COMPLETED returns count as returned. A return that stays `TENDERING` or `AWAITING_DOCUMENT` after cash left the drawer leaves its quantities returnable until it completes.
8. **Ownership gap**: the menu label `nav.returns` and the two skeleton specs that list the menu (`core/nav-strings.spec.ts`, `core/nav-menu.wiring.spec.ts`) are outside the lane's owned paths; they were edited because the brief of run 7 asks for the entry.
9. **Strings outside the key `returns`**: `nav.returns`, `receipt.label.original`, `receipt.label.reason`, `receipt.label.refund.CASH`, `receipt.label.refund.CARD_EXTERNAL`, `tender.card.refundTitle`, `tender.card.refundAmount` (the `return-screens` spec and task 4.2 now say so). `receipt` and `tender` are keys of lane L8; `nav` is not.
