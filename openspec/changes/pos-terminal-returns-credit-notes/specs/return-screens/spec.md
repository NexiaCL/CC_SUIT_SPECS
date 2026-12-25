# Capability: return-screens

`apps/terminal/src/app/features/returns` and the credit note receipt. Design D8, D9. Vitest through `ng test`.

## ADDED Requirements

### Requirement: Reason list is the standard constant
The reason step SHALL list exactly the codes of `STANDARD_CREDIT_NOTE_REASON_CODES` imported from `@cc-suit/fiscal-port` (`DEFECTIVE`, `WRONG_ITEM`, `CHANGED_MIND`, `PRICE_ERROR`, `OTHER`), SHALL keep no list of its own, and SHALL format amounts with `formatDecimal` imported from `@cc-suit/pos-core`.

#### Scenario: Reasons come from the constant
- **WHEN** the reason step opens
- **THEN** it SHALL show one entry per code of the imported constant in its order, each with its translated label, and a test that adds a code to the constant SHALL see it listed

#### Scenario: Every offered code is accepted by the test plug-in
- **WHEN** each of the five codes is sent in a `credit_note` request to the `ZZ` test plug-in through the test signer
- **THEN** none SHALL answer `VALIDATION_ERROR` at `/document/reference/reasonCode`

### Requirement: Keyboard-first flow
The route `returns` SHALL offer find, select, review, refund and document steps; the find field SHALL have focus on load, accept `series-number` or a sale number, search on Enter and list the recent sales with the arrows; the select step SHALL list lines with sold, returned and returnable quantities and select with Space or Enter, `F8` selecting all returnable lines.

#### Scenario: Keyboard only
- **WHEN** a test types `TEST-17`, Enter, Space on line 1, Enter, chooses the reason with the arrows, Enter on review, Enter on the cash refund
- **THEN** the return SHALL complete once and the receipt route SHALL show

#### Scenario: Not found
- **WHEN** the number is not on this terminal
- **THEN** `returns.notOnThisTerminal` SHALL show with the advice and the field SHALL keep focus

#### Scenario: Returnable shown
- **WHEN** a line was partly returned
- **THEN** the grid SHALL show sold 3, returned 1 and returnable 2 for it

#### Scenario: Nothing returnable
- **WHEN** a line has returnable 0
- **THEN** Space on it SHALL do nothing and its row SHALL carry an explanatory text

### Requirement: Review and approval
The review step SHALL show the credit lines, the totals and, when required, the supervisor approval request; the next step SHALL stay disabled until the approval is present; a retired-product notice SHALL show for flagged lines.

#### Scenario: Approval needed
- **WHEN** a cashier reaches review
- **THEN** the confirm control SHALL be disabled until the requester returns an approval

#### Scenario: Approver cancelled
- **WHEN** the supervisor dialog is closed
- **THEN** the review step SHALL stay with the values and the text `returns.error.approvalRequired`

#### Scenario: Retired notice
- **WHEN** a selected line is flagged
- **THEN** the notice SHALL name it (its description) and the approval request SHALL say that `return.retired-product` is needed

### Requirement: Refund and receipt
The refund step SHALL offer cash and card within the limits of the spec above, SHALL show the amount left, SHALL report refusals visibly, and the credit note SHALL print through P10 with the reference block and the refund tender labels.

#### Scenario: Credit note receipt
- **WHEN** the return completes
- **THEN** the printer fake SHALL receive a receipt whose text holds the credit note kind label, the original document label `TEST-17` and the refund line, and whose bytes equal the golden file at 48 columns

#### Scenario: Reprint
- **WHEN** `R` is pressed on the receipt route
- **THEN** a copy SHALL print from the journal with no call to the gateway

#### Scenario: Drawer error
- **WHEN** the cash refund exceeds the drawer
- **THEN** `returns.error.drawer` SHALL show and the card option SHALL be offered when allowed

### Requirement: States and strings
The screens SHALL show loading states, visible errors with retry where retry makes sense, disabled buttons while a request runs, and a double Enter SHALL run once; every `returns.*` string SHALL exist in both catalogues, `check:i18n` SHALL pass and the only keys that change SHALL be `returns`, `nav.returns` (the menu entry of run 7), `receipt.label.original`, `receipt.label.reason`, `receipt.label.refund.*` (the words of a credit note receipt) and `tender.card.refundTitle`, `tender.card.refundAmount` (the card dialog when the amount is a refund).

#### Scenario: Double Enter
- **WHEN** Enter is pressed twice on the refund confirmation
- **THEN** one refund tender SHALL be recorded

#### Scenario: Check
- **WHEN** `check:i18n` and the lane check for L8 run
- **THEN** both SHALL pass

#### Scenario: Focus
- **WHEN** a dialog closes
- **THEN** focus SHALL return to the control that opened it
