# POS terminal tender and receipts (P10): tender record, document request, receipt content, reprint from the journal

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P10 of `architecture.md`. Roadmap increment 2.6 (payments minimal and receipts). Acceptance criterion 4 (the displayed total equals the document total, a mismatch blocks the document), the user's round 3 rule "no instance reachable means the sale is blocked", risks R-2 (in-doubt, terminal half, same instance), R-10, Q12 (no card data stored).

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.6 (first acceptance test: tender recording with no card data stored, receipt content test).
- **Wave**: 2. Lane L8 (after P09).
- **Depends on**: P01 (sale state machine, totals check, completion, keys, context contracts, `FiscalGateway` default), P09 (till movements, `assertTillOpen`), P01 also for `formatDecimal` (S-1 amendment A-14), E7 (the vendored fiscal port and the test signer), E4 (tender repository, journal repository, device ports).
- **Depended on by**: P11 (credit notes reuse the request flow and the receipt renderer), P24 and P25 (they provide the real `FiscalGateway` that this change consumes), P19, P23 (criteria 1 and 4).
- **Frozen inputs** (consumed, never edited):
  - `openspec/changes/pos-mfl-fiscal-port` (E7): operations `sign` and `consult`, `DocumentDraft`, `SignResponse`, `SignedDocumentView` and `representation` (`printLines`, `barcode`, `verificationText`), `nonFiscal`, error codes and `retryHint` (design D7.2), `assertFiscalGrade`, the test signer (design D9, items 4 and 8), `KEY_REUSED_DIFFERENT_PAYLOAD`.
  - `openspec/changes/pos-terminal-store-contract` (E4): `TenderRepository` (`record`, `listBySale`, `CARD_DATA_REJECTED`), `FiscalJournalRepository` (`appendRequest`, `recordResponse`, `get`, `findBySale`, `listUnanswered`, `markInDoubt` (used by P24, not here), entry state `REQUESTED` | `IN_DOUBT` | `ANSWERED` per S-1 amendment A-6, `KEY_REUSED_DIFFERENT_PAYLOAD`, `RESPONSE_ALREADY_RECORDED`), `PrinterPort`, `DrawerPort`, `PaymentTerminalPort` (`confirmExternalPayment`, `ExternalPaymentResult`), `containsCardData`, tokens `PRINTER_PORT`, `DRAWER_PORT`, `PAYMENT_TERMINAL_PORT`, `CLOCK_PORT`.
  - `openspec/changes/pos-sync-upload-contract` (E5): kind `SALE` (the tenders are in the upload body, through P01) and `AUDIT_EVENT` (reprint events).
  - `vendor/pos-domain`: `applyCashRounding`, `Decimal`.
  - Same-repo changes of earlier waves and lanes: `pos-terminal-sale-domain` (P01), `pos-terminal-till` (P09: `appendSaleMovement`, `assertTillOpen`), and `formatDecimal(amount, minorDigits, locale)` imported from `@cc-suit/pos-core` (owned by P01, `packages/pos-core/src/checkout/format.ts`, amendment A-14; P09 no longer owns it), `pos-terminal-local-store-sqlite` (P02).
- **Owned paths** (lane L8, `parallel-plan.md` section 6): `packages/pos-core/src/{payments,receipt}/**`, `apps/terminal/src/app/features/{tender,receipt}/**`, `packages/store-sqlite/src/repositories/tender.sqlite.ts` (replaces the E4 stub in place; `src/adapter/repositories.ts` is pre-created by E4 and never edited, amendment A-10), `packages/store-sqlite/src/migrations/till/**` (this change uses 320 to 339), the i18n keys `tender` and `receipt`.

## Why

Paying is the moment the sale becomes real: cash is taken, a card is approved on another machine, a legal document is requested, a receipt is printed. Each step can fail alone, and the order decides what is lost: the tender must be recorded before the document is asked for, the request must be written to the journal before it is sent, the response must be written before anything is printed, and a reprint must never sign again. This change builds that order, with the rule of this platform that a sale with no signing instance reachable is blocked rather than issued without a document.

## What Changes

- **Tender capture** (`pos-core/src/payments`): cash with change and optional cash rounding, an external card terminal as a recorded confirmation (reference text only, card-data guard), split tenders, one transaction per tender (record, till movement, sale state), pre-flight readiness check before the first tender.
- **Document request flow**: freeze the draft, journal first, `FiscalGateway.sign`, compare totals with the echo (`MATCH` completes, `MISMATCH` blocks), `consult` after an unknown outcome, completion through P01, production guard `assertFiscalGrade`.
- **Receipt rendering** (`pos-core/src/receipt`): a pure function from the sale, tenders and document to an ESC/POS byte stream (48 and 32 columns, CP858, native QR and PDF417), non-fiscal marking, copy marking.
- **Reprint from the journal**, offline, never signing, with an audit event.
- **Screens**: `checkout/pay` (tender entry by keyboard, manual external-card confirmation as the `PaymentTerminalPort` adapter, document status, retry), `receipt` (print, reprint, new sale), strings `tender.*` and `receipt.*`.
- **SQLite** `tender.sqlite.ts` and migration `till/320-tender.sql`, conformance block `tender`.
- **200 sales with tender and receipt** through the real flow, with the test signer and the fake printer.

No returns or credit notes (P11), no real printer or card terminal (P22 and Q7), no multi-instance failover or bounded wait (P24 and P25), no annulment of a mismatching document (a supervisor path outside Phase 2).

## Capabilities

### New Capabilities

- `tender-capture`: methods, change, rounding, split, card guard, till movements, readiness pre-flight.
- `document-request-flow`: journal-first request, totals comparison, error classes, consult, completion.
- `receipt-rendering`: content, ESC/POS bytes, columns, code page, barcode, marks.
- `receipt-reprint-and-screens`: reprint, the two screens, the manual card adapter, strings.
- `tender-sqlite-repository`: table, constraints, conformance.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. `pos-core/src/{payments,receipt}` are pure (ports and injected gateway). The test signer is imported only by tests.
- The terminal bundle keeps no test-signer module: the default `FiscalGateway` is the unavailable one of P01, so an app with no P24 provider cannot issue (the sale is blocked).

## Open questions and findings (defaults in `design.md`)

OQ-P10-1 tender methods; OQ-P10-2 cash rounding; OQ-P10-3 invoice at checkout; OQ-P10-4 the barcode image format; OQ-P10-5 the sale stuck after a mismatch or a definite refusal; OQ-P10-6 receipt width and code page; OQ-P10-7 where the change of a cash tender is stored.
Findings resolved by S-1 amendments (A-6, A-10, A-14) and the notes that remain: see `design.md` section "Resolved by S-1 amendments and remaining notes".
