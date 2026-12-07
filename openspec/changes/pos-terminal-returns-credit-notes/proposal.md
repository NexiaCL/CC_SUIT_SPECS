# POS terminal returns and credit notes (P11)

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P11 of `architecture.md`. Roadmap increment 2.7 (returns and credit notes through the fiscal port). Acceptance criterion 6, doc 3 section 6.6 (returns across terminals), risk R-10 (totals), the amount limits of doc 3 section 8.5.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.7 (first acceptance test: linked credit note request).
- **Wave**: 2. Lane L8 (last of P09, P10, P11).
- **Depends on**: P10 (document request flow, receipt rendering, tender repository, the manual card adapter), P09 (refund movements, till), P01 (sale body, keys, totals, permissions, upload body), E7 (`credit_note` kind, `CorrectionReference` and `STANDARD_CREDIT_NOTE_REASON_CODES`), E5 (the `SALE` kind with body `kind` `SALE` | `RETURN`), E4, and `formatDecimal` of P01 (S-1 amendment A-14).
- **Depended on by**: P19 (till and sales views include returns), P23 (criterion 6).
- **Frozen inputs** (consumed, never edited):
  - `openspec/changes/pos-mfl-fiscal-port` (E7): document kind `credit_note` (the test signer's `T-CRN`, reference required), `CorrectionReference` (`originalKind`, `originalSeries`, `originalNumber`, `originalIssuedAt`, `reasonCode`, `reasonText`), `VALIDATION_ERROR` at `/document/reference` for a missing reference, decimals non-negative, `CorrectionPolicy.reasonCodes` (plug-in data that, by S-1 amendment A-15, includes the five standard codes) and the exported constant `STANDARD_CREDIT_NOTE_REASON_CODES` of `@cc-suit/fiscal-port` (`DEFECTIVE`, `WRONG_ITEM`, `CHANGED_MIND`, `PRICE_ERROR`, `OTHER`, each with a description; the `ZZ` test plug-in lists exactly these five).
  - `openspec/changes/pos-terminal-store-contract` (E4): `SaleRepository` (`listByStatus`, `get`, `findByKey`, `getSequenceState`), `TenderRepository` (negative amounts), `FiscalJournalRepository`, `PaymentTerminalPort`, `DrawerPort`.
  - `openspec/changes/pos-sync-upload-contract` (E5): the upload kinds stay `SALE`, `TILL_EVENT`, `SIGNING_JOURNAL`, `AUDIT_EVENT`; the body of a `SALE` item has the root member `kind` with the value `SALE` or `RETURN`, a return is a sale-aggregate document and takes the next terminal sequence, the key string and gap rules are the same, and the ingest validator rejects any other value with `BODY_KIND_INVALID` (S-1 amendment A-12).
  - `vendor/pos-domain`: `resolvePrice`, `totalise`, `PriceQuote`, `CountryProfile`, `Decimal`.
  - Same-repo changes of earlier waves and of the lane: `pos-terminal-sale-domain` (P01), `pos-terminal-till` (P09: `appendRefundMovement`), `pos-terminal-tender-and-receipts` (P10: `requestDocument` with `credit_note`, `buildReceiptModel`, `renderReceipt`, `printReceipt`, the manual card adapter). Amount formatting is `formatDecimal(amount, minorDigits, locale)` imported from `@cc-suit/pos-core` (owned by P01, amendment A-14; this change keeps no formatter).
- **Owned paths** (lane L8, `parallel-plan.md` section 6): `packages/pos-core/src/returns/**`, an addition to `packages/pos-core/src/receipt/**` (the reference block of a credit note receipt; the lane owns the area), `apps/terminal/src/app/features/returns/**`, the i18n key `returns`.

## Why

A customer brings an item back. The platform must find the original sale, refund only what was sold and not already returned, price the refund from what the original line recorded (not from today's catalogue), issue a credit note linked to the original document through the fiscal port, pay the refund out of the drawer or on the card terminal, and leave an audit trail. The roadmap adds one case: a product that has since been retired from the catalogue can still be returned within the retention period.

## What Changes

- **Lookup and eligibility** (`pos-core/src/returns`): find an original sale on this terminal by receipt number (series and number), by sale number or from the recent list; per-line returnable quantity (sold minus already returned); the return window; the retired-product case with its permission; amount limit and approval.
- **Credit note pricing**: lines built from the original line's stamped quote through the vendored engine, the last partial return takes the remainder so the cumulative refund never exceeds the original.
- **Refund and document**: a `RETURN` sale record (own key, linked by `reference`), refund tenders (cash with a `REFUND_CASH` movement, external card by confirmation), the document request of P10 with kind `credit_note` and the `CorrectionReference`, a credit note receipt.
- **Screens** (`features/returns`): find the sale, select lines and quantities, reason, review, approval, refund method, document, receipt; keyboard-first.
- **Events and checks**: `RETURN_CREATED` audit event, cumulative check at sync flagged (outside this change, listed).

No lookup of sales made on another terminal (no change provides it, see findings), no return without a receipt, no store credit or exchange, no annulment of a credit note, no customer data beyond what an invoice already holds.

## Capabilities

### New Capabilities

- `return-lookup-and-eligibility`: finding the sale, returnable quantities, window, retired product, limits.
- `credit-note-pricing`: pricing from stamps, remainder rule, totals.
- `return-refund-and-document`: the return sale, refunds, document, upload, audit.
- `return-screens`: the terminal feature and the credit note receipt.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. The pricing code uses the vendored engine with a synthetic snapshot built from the stamps; no catalogue read is needed for the amounts.
- A return is stored as a sale record of kind `RETURN` and uploads as a `SALE` item; downstream consumers branch on `kind`: this is part of the E5 `SALE`-kind contract (amendment A-12), consumed by P12 (validator), P13 and P20.

## Open questions and findings (defaults in `design.md`)

OQ-P11-1 sales of other terminals; OQ-P11-2 the return window; OQ-P11-3 reason codes (resolved by amendment A-15: the standard constant); OQ-P11-4 refund on a card terminal through the same port; OQ-P11-5 net and tax remainder under document-level rounding.
Findings resolved by S-1 amendments (A-12, A-14, A-15) and the notes that remain: see `design.md` section "Resolved by S-1 amendments and remaining notes".
