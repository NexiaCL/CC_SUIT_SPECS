# Capability: return-refund-and-document

`packages/pos-core/src/returns` (`refund.ts`, `reference.ts`) over P10's flow. Design D2, D5, D7. Acceptance criterion 6 (credit note linked to the original sale).

## ADDED Requirements

### Requirement: A return is its own sale record linked to the original
`startReturn` SHALL create a `SaleRecord` with a new sequence and UUID whose body has `kind` `RETURN`, the active `tillId` and a `ReturnReference` naming the original sale key and document, the returned lines and the reason.

#### Scenario: Linked credit note request
- **WHEN** a return of 1 butter pack is built and requested through the test signer
- **THEN** the stored return body SHALL have `reference.originalSaleKey` equal to the original's key parts, the document request SHALL be a `credit_note` whose `reference` has `originalKind`, `originalSeries`, `originalNumber`, `originalIssuedAt` of the original document and the reason code, and the sale key of the return SHALL differ from the original's

#### Scenario: Own keys
- **WHEN** the signing keys of the original and the return are computed
- **THEN** they SHALL differ and the return's upload key SHALL use its own sequence

#### Scenario: Original without a document
- **WHEN** the original body has no answered document
- **THEN** the return SHALL be refused with `ORIGINAL_HAS_NO_DOCUMENT`

### Requirement: Refund tenders and the till
Refund tenders SHALL be recorded with negative amounts, the sum of the refund tenders SHALL equal the credit gross before the document is requested, a cash refund SHALL write a `REFUND_CASH` movement and open the drawer, and a cash refund above the expected cash of the till SHALL be refused with `REFUND_EXCEEDS_DRAWER`.

#### Scenario: Cash refund
- **WHEN** 1,990 is refunded in cash with an expected cash of 175,000
- **THEN** a tender `CASH` with amount `"-1990"` and a movement `REFUND_CASH` of `"-1990"` SHALL exist in one transaction, and the expected cash SHALL become 173,010

#### Scenario: Drawer too small
- **WHEN** the expected cash is 1,000 and 1,990 is refunded in cash
- **THEN** it SHALL be refused with `REFUND_EXCEEDS_DRAWER` and nothing SHALL be recorded

#### Scenario: Card refund
- **WHEN** the original sale was paid 1,990 by card and the cashier refunds 1,990 on the card terminal (manual confirmation, negative amount)
- **THEN** a tender `CARD_EXTERNAL` of `"-1990"` and a movement `REFUND_CARD_EXTERNAL` SHALL exist

#### Scenario: Card refund above the card payment
- **WHEN** the original sale was paid in cash and a card refund is requested
- **THEN** it SHALL be refused with `CARD_REFUND_EXCEEDS_CARD_PAYMENT`

#### Scenario: Incomplete refund
- **WHEN** the refund tenders sum to less than the credit gross
- **THEN** `requestDocument` SHALL fail with `TENDER_INCOMPLETE`

#### Scenario: Declined on the card terminal
- **WHEN** the card terminal declines the refund
- **THEN** nothing SHALL be recorded and the cashier SHALL be offered cash

### Requirement: Document, completion, upload and audit
The return SHALL be completed through `requestDocument` with kind `credit_note`, SHALL upload as a `SALE` item whose body has the root member `kind` equal to `RETURN` (an accepted value of the E5 `SALE` contract, amendment A-12), positive lines and total, negative tenders (the sign convention of S-1 amendment A-28: reports and K5 branch on `kind` and never infer the sign) and the reference, and SHALL write the audit event `RETURN_CREATED`.

#### Scenario: Sign convention of the body
- **WHEN** the return body is built for a return of 2 units with credit gross 3,980 refunded 3,980 in cash
- **THEN** every line amount (`lines[].lineTotal`) and quantity SHALL be positive, `total` SHALL be `"3980"` (positive, the credit note) and every `tenders[].amount` SHALL be negative (`"-3980"`), and no field of the body SHALL be negated to mark the return: the root `kind` `RETURN` is the only marker (S-1 amendment A-28)

#### Scenario: Fixtures follow the convention
- **WHEN** the fixtures of this change (return bodies, the golden upload body shared with P12, P13 and P20) are loaded
- **THEN** each `RETURN` fixture SHALL satisfy the convention above and a fixture with a negative `total` or a positive tender amount SHALL be rejected by the fixture test as malformed

#### Scenario: Upload body
- **WHEN** the return completes
- **THEN** the queue SHALL hold 1 `SALE` entry whose body `kind` is `RETURN`, `total` `"1990"`, `tenders[0].amount` `"-1990"` and `reference.originalSaleKey` set

#### Scenario: Audit event
- **WHEN** the return completes
- **THEN** an `AUDIT_EVENT` `RETURN_CREATED` SHALL be queued with the return sale id, the original key, the approval id, the reason and the amount

#### Scenario: Audit event missing after a stop
- **WHEN** the return completes but the write of the `RETURN_CREATED` event fails, and `completeReturn` is called again
- **THEN** the sale SHALL stay `COMPLETED`, the second call SHALL answer `COMPLETED` and write the event once (deterministic event id), and the terminal SHALL show `AUDIT_PENDING` with a retry in between

#### Scenario: Totals mismatch blocks the credit note
- **WHEN** the gateway stub echoes a total one unit off
- **THEN** the outcome SHALL be `BLOCKED_MISMATCH` and the return SHALL not complete

#### Scenario: No instance
- **WHEN** the gateway is unavailable
- **THEN** the refund tenders captured so far stay recorded, the sale stays `AWAITING_DOCUMENT`, and a pre-flight before the first refund SHALL refuse with `NO_SIGNING_SERVICE` so no cash leaves the drawer without a document

#### Scenario: Cumulative over three returns
- **WHEN** the three single-pack returns of the butter line complete
- **THEN** the sum of the credit totals SHALL be 5,970 and a fourth return of the line SHALL be refused with `QUANTITY_EXCEEDS_RETURNABLE`

#### Scenario: Reference reason
- **WHEN** the reason is `DEFECTIVE` with no text
- **THEN** the reference `reasonCode` SHALL be `DEFECTIVE` and `reasonText` SHALL be the fixed text of that reason in the terminal's language, at most 200 characters

#### Scenario: Two hundred returns
- **WHEN** 200 generated returns run on the in-memory store and on SQLite
- **THEN** all SHALL complete with `MATCH`, the till movements SHALL equal the refund tenders, and no cumulative refund SHALL exceed an original
