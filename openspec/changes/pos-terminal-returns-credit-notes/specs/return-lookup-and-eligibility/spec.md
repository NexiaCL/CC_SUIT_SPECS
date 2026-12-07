# Capability: return-lookup-and-eligibility

`packages/pos-core/src/returns` (`lookup.ts`, `eligibility.ts`). Design D3. Acceptance criterion 6. Tests use `createInMemoryStore` with completed sales produced by the P10 flow and the test signer.

## ADDED Requirements

### Requirement: Find the original sale on this terminal
`findSale` SHALL find a completed non-return sale by document series and number, by sale number or from the recent list, SHALL scan at most 2,000 sales for a document number, and SHALL answer `NOT_ON_THIS_TERMINAL` when none matches.

#### Scenario: By document
- **WHEN** the receipt `TEST-17` of a sale made today is typed
- **THEN** that sale SHALL be returned with its lines, document and tenders

#### Scenario: By sale number
- **WHEN** sale number 42 of this terminal is typed
- **THEN** `findByKey(terminalId, 42)` SHALL be used and the sale returned, and a return record (kind `RETURN`) SHALL not be offered as an original

#### Scenario: Recent list
- **WHEN** 60 sales exist
- **THEN** the list SHALL hold the last 50 completed non-return sales, newest first

#### Scenario: Other terminal
- **WHEN** the number matches no local sale
- **THEN** the answer SHALL be `NOT_ON_THIS_TERMINAL` and no network call SHALL be made

#### Scenario: Deep lookback
- **WHEN** the document number belongs to a sale 2,001 sales back
- **THEN** it SHALL not be found and the answer SHALL be `NOT_ON_THIS_TERMINAL`

### Requirement: Returnable quantity per line
For each active line of the original sale the returnable quantity SHALL be the sold quantity minus the sum of the quantities of completed returns that reference the sale, and SHALL be computed from completed returns found after the original's sequence.

#### Scenario: Nothing returned yet
- **WHEN** the original has the butter line of 3 packs
- **THEN** the returnable quantity SHALL be `"3"`

#### Scenario: After a partial return
- **WHEN** a completed return of 1 pack references the sale
- **THEN** the returnable quantity SHALL be `"2"`

#### Scenario: Fully returned
- **WHEN** 3 packs were returned in total
- **THEN** the line SHALL be shown with returnable `"0"` and SHALL not be selectable

#### Scenario: Voided lines
- **WHEN** the original had a voided line
- **THEN** it SHALL not be offered

#### Scenario: Weighted line
- **WHEN** 1.500 kg was sold and 0.500 kg returned
- **THEN** the returnable quantity SHALL be `"1.000"` and a request for `"1.002"` with an increment of 0.005 SHALL be refused with `NOT_MULTIPLE_OF_INCREMENT`

#### Scenario: More than returnable
- **WHEN** 3 packs are requested with 2 returnable
- **THEN** the selection SHALL be refused with `QUANTITY_EXCEEDS_RETURNABLE`

#### Scenario: Return of a return
- **WHEN** a `RETURN` sale is chosen as the original
- **THEN** it SHALL be refused with `RETURN_OF_RETURN`

### Requirement: Return window
A return SHALL be refused with `RETURN_WINDOW_EXCEEDED` when the original document's instance time (or the sale time when there is no document) is more than 90 days before now, with 90 days exactly allowed.

#### Scenario: Boundaries
- **WHEN** the age is 90 days (7,776,000 s), and 90 days and 1 ms
- **THEN** the results SHALL be allowed and `RETURN_WINDOW_EXCEEDED`

#### Scenario: Instance time wins
- **WHEN** the document's `issuedAt` is 91 days ago and the sale's `completedAt` 89 days ago
- **THEN** the return SHALL be refused

### Requirement: Retired product
A line whose presentation is retired or unknown in the replica SHALL be returnable from its stamps within the window, SHALL be flagged `retiredProduct`, and SHALL need `return.retired-product` of the operator or the approver.

#### Scenario: Retired butter
- **WHEN** the replica retires the butter presentation and 1 pack is returned within the window with a supervisor approval
- **THEN** the return SHALL be accepted, the line SHALL carry `retiredProduct: true` and the credit amounts SHALL equal those of an active product

#### Scenario: No permission
- **WHEN** the approver lacks `return.retired-product`
- **THEN** the return SHALL be refused with `RETIRED_PRODUCT_APPROVAL_REQUIRED` or `APPROVER_LIMIT`

#### Scenario: Unknown presentation
- **WHEN** the presentation is missing from the replica
- **THEN** the same rule SHALL apply

### Requirement: Permission, limit and approval
A return SHALL be evaluated with `evaluatePermission` for `return.create` and the credit gross; `REQUIRES_APPROVAL` SHALL call the `ApprovalRequester` with context `RETURN`; a null answer SHALL refuse the return with `APPROVAL_REQUIRED`.

#### Scenario: Cashier with the placeholder policy
- **WHEN** a cashier starts a return of gross 1,990
- **THEN** an approval SHALL be required, and with a supervisor approval it SHALL proceed

#### Scenario: Supervisor limit
- **WHEN** a supervisor returns gross 100,000 and then 100,001
- **THEN** the decisions SHALL be `ALLOW` and `REQUIRES_APPROVAL`

#### Scenario: No requester
- **WHEN** no `ApprovalRequester` is provided
- **THEN** the return SHALL be refused with `APPROVAL_REQUIRED`
