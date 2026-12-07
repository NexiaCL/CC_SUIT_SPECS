# Capability: receipt-reprint-and-screens

`packages/pos-core/src/receipt/reprint.ts`, `features/tender`, `features/receipt`. Printing, reprint from the journal, the pay and receipt screens, the manual card adapter, strings. Design D5, D6.

## ADDED Requirements

### Requirement: A print failure never changes the sale
`printReceipt` SHALL return a result for `PAPER_OUT`, `COVER_OPEN`, `DEVICE_OFFLINE` and `TIMEOUT`, SHALL leave the sale `COMPLETED`, and SHALL allow the same job to be sent again.

#### Scenario: Paper out
- **WHEN** `FakePrinter.failNext('PAPER_OUT')` and the receipt is printed
- **THEN** the result SHALL name `PAPER_OUT`, the sale SHALL stay `COMPLETED`, and a retry SHALL print the same bytes

#### Scenario: Job ids
- **WHEN** an original and a copy are printed
- **THEN** the job ids SHALL be `receipt:<saleId>:original` and `receipt:<saleId>:copy:<timestamp>`

### Requirement: Reprint from the journal never signs
`reprintReceipt` SHALL require `receipt.reprint`, a `COMPLETED` sale and a journalled response with a `document`, SHALL write an `AUDIT_EVENT` of type `RECEIPT_REPRINTED` before printing, SHALL print a copy, and SHALL not call `sign` or `consult`.

#### Scenario: Offline after a restart
- **WHEN** the store is reopened with no connection and `reprintReceipt` runs
- **THEN** the printer SHALL receive a copy whose document number equals the original's and the gateway SHALL have 0 calls

#### Scenario: Audit first
- **WHEN** the audit write fails
- **THEN** the reprint SHALL be refused with `AUDIT_WRITE_FAILED` and nothing SHALL print

#### Scenario: Permission
- **WHEN** the operator's roles lack `receipt.reprint`
- **THEN** it SHALL be refused with the approval path or `DENY`, and nothing SHALL print

#### Scenario: No document
- **WHEN** the journal has no response for the sale
- **THEN** it SHALL fail with `RECEIPT_NO_DOCUMENT`

#### Scenario: Not completed
- **WHEN** the sale is `AWAITING_DOCUMENT`
- **THEN** it SHALL fail with `SALE_NOT_COMPLETED`

### Requirement: The pay screen
The route `checkout/pay` SHALL show the total, the remaining amount, the tenders and the change; SHALL take the method with `Alt+C`, `Alt+T` or buttons; SHALL fill the amount with the remaining amount; SHALL confirm with Enter and show the change before the next Enter; SHALL ask the document type when the remaining amount is zero; and SHALL show the states of design D6.

#### Scenario: Keyboard-only cash sale
- **WHEN** a test presses `Alt+C`, types `10000`, Enter, Enter (change shown), Enter (receipt type)
- **THEN** the sale SHALL complete once and the receipt route SHALL show

#### Scenario: No signing service
- **WHEN** the gateway is unavailable before the first tender
- **THEN** the banner `NO_SIGNING_SERVICE` SHALL show with the reason, the tender fields SHALL be disabled, and a button SHALL return to the cart

#### Scenario: Retry loop
- **WHEN** the outcome is `RETRYABLE`
- **THEN** the page SHALL show the code text, retry automatically every 5 s up to 12 times (fake timer) and offer a manual retry button, disabled while a request runs

#### Scenario: Persistent errors
- **WHEN** the outcome is `BLOCKED_MISMATCH`, `DEFINITE_REFUSAL` or `NON_FISCAL_REFUSED`
- **THEN** a persistent error with the code, the sale number and "call a supervisor" SHALL show, with `role="alert"`, and no print SHALL happen

#### Scenario: Double Enter
- **WHEN** Enter is pressed twice on the confirm step
- **THEN** one tender SHALL be captured

#### Scenario: Invoice
- **WHEN** `F2` is pressed at the document step and a tax identifier and name are entered
- **THEN** the draft SHALL be an `invoice` with that receiver and the identifier SHALL not be validated beyond its length

### Requirement: Manual external card adapter
`manual-payment-terminal.adapter.ts` SHALL implement `PaymentTerminalPort` by showing a dialog; Enter SHALL return approved with the typed reference, Escape SHALL return declined with reason `CANCELLED`; the reference field SHALL refuse 13 or more consecutive digits with a message, limit 20 characters of letters and digits, and `containsCardData` SHALL still guard the result.

#### Scenario: Approve
- **WHEN** the cashier types `AUTH4821` and presses Enter
- **THEN** the port SHALL return `{approved: true, referenceText: 'AUTH4821'}`

#### Scenario: Decline
- **WHEN** Escape is pressed
- **THEN** the port SHALL return `{approved: false, reason: 'CANCELLED'}`

#### Scenario: Card number typed
- **WHEN** the cashier types `4111111111111111`
- **THEN** the field SHALL show the refusal message and Enter SHALL not approve until the text is changed

#### Scenario: Provider override
- **WHEN** the root injector resolves `PAYMENT_TERMINAL_PORT` with `tender.providers.ts`
- **THEN** it SHALL be the manual adapter and not the fake

### Requirement: The receipt screen
After `COMPLETED` the `receipt` route SHALL print the original, show the sale number, the change in large type and the document number and series, offer `Enter` for a new sale and `R` for a reprint, and SHALL show a print-failure banner with retry.

#### Scenario: Completed sale
- **WHEN** a cash sale of 9,705 with 10,000 tendered completes
- **THEN** the screen SHALL show change `295`, the document series and number, and the printer fake SHALL hold 1 job

#### Scenario: Reprint key
- **WHEN** `R` is pressed
- **THEN** a copy job SHALL print and an `AUDIT_EVENT` SHALL be queued

#### Scenario: New sale
- **WHEN** Enter is pressed
- **THEN** the router SHALL navigate to `checkout` with an empty cart and the scan field focused

### Requirement: Strings and accessibility
Every `tender.*` and `receipt.*` string SHALL exist in both catalogues, `check:i18n` SHALL pass, only those two top-level keys SHALL change, live regions SHALL announce the change and the document result, and colour SHALL never be the only signal.

#### Scenario: Check
- **WHEN** `check:i18n` and the lane check for L8 run
- **THEN** both SHALL pass

#### Scenario: Announcement
- **WHEN** a tender is captured
- **THEN** the polite region SHALL read the amount, the method and the remaining amount
