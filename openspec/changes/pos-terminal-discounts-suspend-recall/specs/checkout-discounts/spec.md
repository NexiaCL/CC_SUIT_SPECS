# Capability: checkout-discounts

`features/checkout` (files `discount-*`). The manual discount flow on top of P01. Design D1. Vitest through `ng test`.

## ADDED Requirements

### Requirement: Discount within the cashier's limit
`F4` on a selected line SHALL open a dialog (type, value, reason code), SHALL ask `evaluatePermission` for `sale.discount.apply` with the percent or the amount, and on `ALLOW` SHALL call `applyManualDiscount` with no approval.

#### Scenario: 5 percent on two packs
- **WHEN** the cashier applies 5 percent to a butter line with quantity 2 (unit price 1,990)
- **THEN** the unit price SHALL be `1890.5000`, the exact line amount `3781.0000`, and the rounded amounts gross `3781`, net `3177`, tax `604`

#### Scenario: Keyboard path
- **WHEN** a test presses `F4`, types `5`, presses Tab, selects `DAMAGED`, and presses Enter with no pointer events
- **THEN** the discount SHALL be applied once

#### Scenario: Marker
- **WHEN** the discount is applied
- **THEN** the line SHALL show the tag `checkout.line.discount` with `5 %`, and a line priced by a master override SHALL show `checkout.line.promotion` instead

#### Scenario: Change and remove
- **WHEN** `F4` is pressed on a discounted line
- **THEN** the dialog SHALL offer change and remove, and remove SHALL restore the unit price `1990.0000`

### Requirement: Discount above the limit needs an approval
On `REQUIRES_APPROVAL` the flow SHALL call `ApprovalRequester.request` with `context: 'DISCOUNT'`, SHALL record the returned approval with `recordApproval` and pass it to `applyManualDiscount`, and SHALL change nothing when the requester returns null (the default requester always does).

#### Scenario: 10 percent on three packs
- **WHEN** a cashier (limit 5) applies 10 percent to a butter line with quantity 3 and the fake requester returns a supervisor approval
- **THEN** the line SHALL have gross `5373`, net `4515`, tax `858`, `manualDiscount.approvalId` SHALL equal the approval's id and `SaleBody.approvals` SHALL hold it

#### Scenario: No approval available
- **WHEN** no `ApprovalRequester` is provided
- **THEN** `checkout.error.approvalRequired` SHALL show, the line SHALL be unchanged and no approval SHALL be recorded

#### Scenario: Denied
- **WHEN** the policy gives `DENY` (unknown role)
- **THEN** `checkout.error.notAllowed` SHALL show and nothing SHALL change

#### Scenario: Requester cancelled
- **WHEN** the supervisor closes the approval dialog
- **THEN** the discount dialog SHALL stay open with the entered values

### Requirement: P01 errors are shown, nothing changes
`DISCOUNT_VALUE_INVALID`, `DISCOUNT_WORSE_THAN_PRICE` and `APPROVAL_REQUIRED` SHALL be shown with their texts and the sale SHALL not change.

#### Scenario: Out of range
- **WHEN** the value is `0`, `101` percent, or an amount equal to the unit price
- **THEN** the dialog SHALL show the `DISCOUNT_VALUE_INVALID` text and keep focus on the value field

#### Scenario: Worse than the promotion
- **WHEN** the line carries a 30 percent master override and 10 percent is requested
- **THEN** the `DISCOUNT_WORSE_THAN_PRICE` text SHALL show and the line SHALL keep the promotion

### Requirement: Discounts only in the cart
The command SHALL be enabled only while the sale is `DRAFT` and a line is selected; in `TENDERING` with no tender it SHALL offer to return to the cart; with a tender captured it SHALL be disabled with the reason.

#### Scenario: Tender captured
- **WHEN** the sale has a captured tender
- **THEN** the `F4` button SHALL be disabled and its title SHALL give the reason text

#### Scenario: Double Enter
- **WHEN** Enter is pressed twice in the dialog
- **THEN** one discount SHALL be applied

### Requirement: Reason codes and strings
The reason list SHALL be `DAMAGED`, `NEAR_EXPIRY`, `PRICE_MATCH`, `MANAGER_DECISION`, `OTHER` (placeholders), every `checkout.discount.*` string SHALL exist in both catalogues and `check:i18n` SHALL pass.

#### Scenario: Stored
- **WHEN** a discount with reason `PRICE_MATCH` is applied and the sale is completed in the 200-sale helper
- **THEN** the upload body line SHALL carry `manualDiscount.reasonCode` `PRICE_MATCH`
