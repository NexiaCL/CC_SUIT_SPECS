# Capability: till-domain

`packages/pos-core/src/till`. Open, movements, expected cash, variance, limits, approvals, the frozen close. Design D2 to D5. Acceptance criterion 5. Tests run against `createInMemoryStore` and the Node SQLite store.

## ADDED Requirements

### Requirement: Open a till with a float
`openTill` SHALL require the permission `till.open`, a float at the currency's minor digits between 0 and 99,999,999, and SHALL in one transaction open the till and write the event `TILL_OPENED` as a `TILL_EVENT` upload. A second open till on the terminal SHALL be refused with `TILL_ALREADY_OPEN`, also after a restart.

#### Scenario: Open
- **WHEN** a cashier opens a till with float `"50000"`
- **THEN** the store SHALL hold an `OPEN` till with that float, the event log SHALL gain `TILL_OPENED`, the queue SHALL hold 1 `TILL_EVENT` entry with key `TILL_EVENT:<terminalId>:<seq>:<eventId>`, and `TillContext.activeTill()` SHALL return the till

#### Scenario: Second till
- **WHEN** `openTill` is called while a till is open, and again after the store is reopened
- **THEN** both SHALL throw `TILL_ALREADY_OPEN` and no event SHALL be written

#### Scenario: Bad floats
- **WHEN** the float is `"-1"`, `"100000000"`, `"50000.5"` (CLP has 0 minor digits) or `"abc"`
- **THEN** each SHALL be refused with `AMOUNT_INVALID` and nothing SHALL be written

#### Scenario: Fault between till and event
- **WHEN** the store fails at write 2 of the transaction
- **THEN** no till and no event SHALL exist

### Requirement: Cash in and out
`recordCashMovement` SHALL require an open till, a positive amount at the minor digits, a reason code, the permission `till.cash.move` within the limit `maxCashMovement` or an approval, SHALL store `CASH_OUT` with a minus sign, and SHALL write the movement and the event `TILL_CASH_MOVEMENT` in one transaction. A `CASH_OUT` that would make the expected cash negative SHALL be refused with `CASH_OUT_EXCEEDS_DRAWER`.

#### Scenario: Cash in
- **WHEN** a cashier records `CASH_IN` 10,000 with reason `CHANGE_FLOAT`
- **THEN** a movement with amount `"10000"` SHALL exist and the event SHALL carry the same amount and reason

#### Scenario: Cash out sign
- **WHEN** `CASH_OUT` 5,000 with reason `EXPENSE` is recorded
- **THEN** the stored amount SHALL be `"-5000"`

#### Scenario: Above the cashier limit
- **WHEN** a cashier records `CASH_OUT` 60,000 (limit 50,000) and the approval requester returns null
- **THEN** it SHALL be refused with `APPROVAL_REQUIRED`; with a supervisor approval it SHALL be recorded and the event SHALL carry the `approvalId`

#### Scenario: Drawer would go negative
- **WHEN** the expected cash is 3,000 and `CASH_OUT` 4,000 is requested
- **THEN** it SHALL be refused with `CASH_OUT_EXCEEDS_DRAWER`

#### Scenario: Closed till
- **WHEN** the till is closed and a movement is recorded
- **THEN** the store SHALL answer `TILL_CLOSED`

#### Scenario: Reason required
- **WHEN** the reason code is missing or not in `CHANGE_FLOAT`, `SAFE_DROP`, `EXPENSE`, `OTHER`
- **THEN** it SHALL be refused with `REASON_INVALID`

### Requirement: Expected cash
Expected cash SHALL be the float plus the sum of the amounts of the movements of kinds `CASH_IN`, `CASH_OUT`, `SALE_CASH` and `REFUND_CASH`, computed with exact decimals, and the sums by kind SHALL include every movement.

#### Scenario: The worked example
- **WHEN** the float is 50,000, three `SALE_CASH` movements are 50,000, 40,000 and 30,000, `CASH_IN` is 10,000 and `CASH_OUT` is -5,000, and one `SALE_CARD_EXTERNAL` movement is 20,000
- **THEN** expected cash SHALL be `"175000"` and `totalsByKind` SHALL list `SALE_CASH` `"120000"`, `SALE_CARD_EXTERNAL` `"20000"`, `CASH_IN` `"10000"`, `CASH_OUT` `"-5000"`

#### Scenario: No floating point
- **WHEN** the static check scans `packages/pos-core/src/till`
- **THEN** it SHALL find no `parseFloat`, `toFixed` or arithmetic operator on an amount variable

#### Scenario: Sign function guards
- **WHEN** `appendSaleMovement` is given a negative amount and `appendRefundMovement` a positive one
- **THEN** both SHALL throw `MOVEMENT_SIGN`

### Requirement: Blind close and the variance limit
An operator without `till.close.review` SHALL close blind: the expected cash, the movements total and the variance SHALL not be shown before the count is submitted. The variance SHALL be `counted - expected`; `abs(variance)` SHALL be evaluated against `maxVarianceAmount`; above the limit the close SHALL need a supervisor approval (`till.close.review`) and a reason code, otherwise it SHALL be refused and the till SHALL stay open.

#### Scenario: Within the limit
- **WHEN** the expected cash is 175,000, a cashier counts 174,500 (variance -500, limit 1,000)
- **THEN** the close SHALL succeed with `variance` `"-500"` and no approval

#### Scenario: Above the limit without approval
- **WHEN** the cashier counts 173,500 (variance -1,500) and no approval is available
- **THEN** the close SHALL fail with `VARIANCE_APPROVAL_REQUIRED` and the till SHALL still be `OPEN`

#### Scenario: Above the limit with approval and no reason
- **WHEN** a supervisor approval is given and no reason code
- **THEN** the close SHALL fail with `VARIANCE_REASON_REQUIRED`

#### Scenario: Above the limit with both
- **WHEN** the approval and the reason `CASH_SHORT` are given
- **THEN** the close SHALL succeed and `closeBody.approval` SHALL name the approval and the approver

#### Scenario: Beyond the supervisor
- **WHEN** the variance is -15,000 and the approver is a supervisor (limit 10,000)
- **THEN** the approval SHALL not be granted (`APPROVER_LIMIT` from the broker) and the close SHALL fail; with a manager approval it SHALL succeed

#### Scenario: Over and short are both variances
- **WHEN** the cashier counts 176,500 (variance +1,500)
- **THEN** the same approval rule SHALL apply as for -1,500

#### Scenario: Exact count
- **WHEN** the cashier counts 175,000
- **THEN** the variance SHALL be `"0"` and no reason SHALL be needed

#### Scenario: Blind session never sees the expected cash
- **WHEN** a cashier's close wizard is rendered at each step before the confirm
- **THEN** the strings `175.000` and `175,000` SHALL not appear in the DOM, and after the confirm the summary SHALL show the variance

#### Scenario: Reviewer sees it
- **WHEN** an operator with `till.close.review` closes
- **THEN** the expected cash SHALL show during the count

#### Scenario: Self approval
- **WHEN** the approver is the closing operator
- **THEN** the close SHALL fail with `APPROVAL_SELF`

### Requirement: No close with a sale in progress
The closing transaction SHALL read the `DRAFT` sales and fail with `SALE_IN_PROGRESS` when one has `body.tillId` equal to the till, and SHALL not be blocked by `SUSPENDED` sales.

#### Scenario: Open sale
- **WHEN** a sale in `TENDERING` belongs to the till
- **THEN** the close SHALL fail with `SALE_IN_PROGRESS` naming the sale's sequence

#### Scenario: Suspended sale
- **WHEN** only a suspended sale belongs to the till
- **THEN** the close SHALL succeed

#### Scenario: Race
- **WHEN** a sale is created for the till between the wizard's check and the transaction
- **THEN** the in-transaction re-check SHALL still fail the close

### Requirement: The close is frozen
`closeBody` SHALL hold version 1 with `closedBy`, `countedCash`, `expectedCash`, `variance`, `reasonCode`, `note`, `approval`, `provisional`, `totalsByKind`, `movementCount`, `salesCount`, `salesGross` and `currency`; the event `TILL_CLOSED` SHALL carry the same numbers and `hasNote` instead of the note. A closed till SHALL take no movement and no second close, and a completion for a sale whose till is closed SHALL be refused with `SALE_TILL_CLOSED`.

#### Scenario: Snapshot content
- **WHEN** the example shift is closed with 4 completed sales (cash sales of gross 50,000, 40,000 and 30,000 and one card sale of 20,000)
- **THEN** `salesCount` SHALL be 4, `salesGross` `"140000"`, `movementCount` 6 and `expectedCash` `"175000"`

#### Scenario: Late movement
- **WHEN** a movement is appended after the close
- **THEN** the store SHALL answer `TILL_CLOSED` and `closeBody` SHALL be byte-equal to before

#### Scenario: Second close
- **WHEN** `closeTill` is called again
- **THEN** it SHALL be refused and nothing SHALL change

#### Scenario: Late sale
- **WHEN** a sale with `tillId` of the closed till is completed
- **THEN** `assertTillOpen` SHALL throw `SALE_TILL_CLOSED`

#### Scenario: Note is not uploaded
- **WHEN** the close has a note of 40 characters
- **THEN** the `TILL_CLOSED` payload SHALL contain `hasNote` true and no note text

#### Scenario: Fault at the event
- **WHEN** the store fails at write 2 of the closing transaction
- **THEN** the till SHALL still be `OPEN` and no event SHALL exist
