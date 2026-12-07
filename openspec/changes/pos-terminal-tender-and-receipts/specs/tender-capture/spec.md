# Capability: tender-capture

`packages/pos-core/src/payments`. Cash, external card, split, change, rounding, card-data guard, till movements, pre-flight. Design D2. Tests against `createInMemoryStore` and the Node SQLite store, with `FakeDrawer`, `FakePaymentTerminal` and the fiscal gateway fakes.

## ADDED Requirements

### Requirement: Cash with change
`captureCash` SHALL, for a `TENDERING` sale with an open till, record a `CASH` tender whose applied amount is the remaining amount when the tendered amount covers the cash due, SHALL store `CASH:T=<tendered>;C=<change>;R=<adjustment>` as the reference text, SHALL write a `SALE_CASH` till movement of `tendered - change` in the same transaction, and SHALL open the drawer after the commit.

#### Scenario: Exact cash
- **WHEN** the total is 9,705 and the tendered amount is 9,705
- **THEN** the tender amount SHALL be `"9705"`, the reference `CASH:T=9705;C=0;R=0`, the movement `SALE_CASH` `"9705"` and the drawer SHALL be opened once

#### Scenario: Change
- **WHEN** the tendered amount is 10,000
- **THEN** the tender amount SHALL be `"9705"`, the change `"295"` and the movement `"9705"`

#### Scenario: Partial cash
- **WHEN** the tendered amount is 5,000 for a total of 9,705
- **THEN** the tender amount SHALL be `"5000"`, the change `"0"`, `remaining` SHALL be `"4705"`, and the sale SHALL stay `TENDERING`

#### Scenario: Cash rounding step
- **WHEN** the profile has a cash step of 10 with method `HALF_UP`, the total is 9,705 and 10,000 is tendered
- **THEN** the cash due SHALL equal `applyCashRounding("9705", profile)` of the library (`"9710"`), the adjustment SHALL be `"5"`, the change `"290"` and the movement `"9710"`

#### Scenario: No step
- **WHEN** the profile has no cash step
- **THEN** the adjustment SHALL be `"0"` in every tender

#### Scenario: Reference text never looks like a card number
- **WHEN** the largest allowed cash reference `CASH:T=99999999;C=99999999;R=-99999999` is passed to `containsCardData`
- **THEN** it SHALL return false and its length SHALL be 38

#### Scenario: Drawer failure
- **WHEN** the drawer fake fails with `DEVICE_OFFLINE`
- **THEN** the tender SHALL stay recorded and a warning SHALL be returned

#### Scenario: Atomicity
- **WHEN** the store fails at write 2 (the movement)
- **THEN** no tender and no movement SHALL exist and the drawer SHALL not be opened

### Requirement: External card as a recorded confirmation
`captureCardExternal` SHALL ask `PaymentTerminalPort.confirmExternalPayment`, SHALL record a `CARD_EXTERNAL` tender and a `SALE_CARD_EXTERNAL` movement only for an approved payment, SHALL refuse an amount above the remaining or below one minor unit, and SHALL store no card data.

#### Scenario: Approved
- **WHEN** the fake terminal approves with reference `AUTH 4821`
- **THEN** the tender SHALL carry that reference and a movement `SALE_CARD_EXTERNAL` of the amount SHALL exist

#### Scenario: Declined
- **WHEN** the fake terminal declines
- **THEN** nothing SHALL be recorded and the result SHALL name the reason

#### Scenario: More than the remaining
- **WHEN** the amount is 10,000 for a remaining of 9,705
- **THEN** it SHALL be refused with `CARD_AMOUNT_EXCEEDS_REMAINING` and the terminal SHALL not be asked

#### Scenario: Card number in the reference
- **WHEN** an approved payment returns the reference `4111 1111 1111 1111`
- **THEN** the port or the repository SHALL answer `CARD_DATA_REJECTED`, the tender SHALL still be recorded with a null reference, the local event `tender.reference.dropped` SHALL exist without the text, and no storage or log SHALL contain `4111`

#### Scenario: Reference longer than 64
- **WHEN** the reference has 65 characters
- **THEN** it SHALL be shortened to 64 for storage or refused by the adapter, and the test SHALL state which

### Requirement: Split tenders and limits
A sale SHALL accept up to 10 tenders; the remaining amount SHALL be exact; capture SHALL be refused outside `TENDERING`, without an open till, or at a wrong number of minor digits.

#### Scenario: Cash then card
- **WHEN** cash 5,000 and then card 4,705 are captured for 9,705
- **THEN** `remaining` SHALL be `"0"`, 2 tenders and 2 movements SHALL exist, and the sale SHALL be ready for the document

#### Scenario: Eleventh tender
- **WHEN** 10 tenders exist and another is captured
- **THEN** it SHALL be refused with `TENDER_LIMIT`

#### Scenario: Wrong state
- **WHEN** the sale is `DRAFT`, `AWAITING_DOCUMENT` or `COMPLETED`
- **THEN** capture SHALL be refused with `SALE_NOT_TENDERING`

#### Scenario: Closed till
- **WHEN** the till is closed
- **THEN** capture SHALL be refused with `SALE_TILL_CLOSED`

#### Scenario: Minor digits
- **WHEN** the amount is `"100.5"` in a 0-digit currency
- **THEN** it SHALL be refused with `AMOUNT_INVALID`

### Requirement: Pre-flight before the first tender
The first capture of a sale SHALL require `FiscalGateway.readiness().ready`; otherwise it SHALL be refused with `NO_SIGNING_SERVICE` and the reason, and nothing SHALL be recorded. A sale with a tender already captured SHALL skip the check.

#### Scenario: No instance
- **WHEN** the gateway is `UNAVAILABLE_FISCAL_GATEWAY`
- **THEN** the first capture SHALL be refused with `NO_SIGNING_SERVICE` reason `NO_INSTANCE` and the store SHALL hold no tender

#### Scenario: Suspend instead
- **WHEN** the capture was refused
- **THEN** the sale SHALL still be `TENDERING` with 0 tenders and `transitionSale` to `SUSPENDED` SHALL be refused by P01 (so the page SHALL send the cashier back to the cart, from where `F6` works)

#### Scenario: After a first tender
- **WHEN** a tender exists and the readiness turns false
- **THEN** a further capture SHALL be allowed

### Requirement: Amounts are exact
All amounts SHALL be decimal strings handled with `Decimal` of the vendored library.

#### Scenario: Static check
- **WHEN** the scan of `packages/pos-core/src/payments` runs
- **THEN** it SHALL find no `parseFloat`, `toFixed`, or arithmetic operator on an amount variable
