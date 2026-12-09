# Capability: checkout-lines-and-stamps

`packages/pos-core/src/checkout`. Add, edit, void and discount lines; the stamps of acceptance criterion 3. Design D4, D5.

## ADDED Requirements

### Requirement: A line stamps what criterion 3 asks
Every line SHALL store `presentationId`, `enteredQuantity` (quantity in the sold unit), `baseQuantity` and `baseUnitCode`, and the whole `PriceQuote` of the vendored library, which carries the price list id, the price version (`entryRowId`, `entryKey`, `entryVersionNo`), the tax category code and rate, and the master version. Amounts and quantities SHALL be decimal strings.

#### Scenario: Butter, 3 packs of 250 g
- **WHEN** a presentation with `quantityKind` `FIXED`, `baseQuantity` `"0.250000"` of a product whose base unit is kg is added with quantity `"3"`
- **THEN** the line SHALL have `enteredQuantity` `"3"`, `baseQuantity` `"0.750000"`, `baseUnitCode` `kg`, and a `quote` whose `quantity` is `"3"`

#### Scenario: Butter priced
- **WHEN** the unit price of the pack is `1990.0000`, the tax mode is inclusive and the rate is `0.190000` (fixture values), rounding at line
- **THEN** the line amount SHALL be `5970.0000` and `quote.rounded` SHALL be gross `5970`, net `5017`, tax `953`

#### Scenario: Stamps present
- **WHEN** the line of the previous scenario is read
- **THEN** `quote.priceListId`, `quote.entryRowId`, `quote.entryVersionNo`, `quote.taxCategoryCode` and `quote.masterVersion` SHALL be non-empty and `quote.masterVersion` SHALL equal the cache's `masterVersion()`

#### Scenario: Weighted item
- **WHEN** a `VARIABLE` presentation with base quantity `"1"` kg, minimum increment `"0.005"` and unit price `2490.0000` is added with quantity `"1.500"`
- **THEN** `baseQuantity` SHALL be `"1.500000"`, the line amount `3735.0000`, and `quote.rounded` gross `3735`, net `3139`, tax `596`

#### Scenario: Scale-embedded code
- **WHEN** a scanned code is resolved by the vendored `resolveBarcode` as a scale code carrying the quantity `"0.640"`
- **THEN** the line SHALL use that quantity with `source` `SCALE` and the caller SHALL not be asked for a quantity

### Requirement: Quantity rules come from the library
`addLineFromResolution` and `changeQuantity` SHALL reject a quantity that `toBaseQuantity` rejects, with a `SaleDomainError` whose code is the library code, and SHALL leave the sale unchanged.

#### Scenario: Fixed presentation with a fraction
- **WHEN** the butter presentation is edited to quantity `"2.5"`
- **THEN** it SHALL throw `FIXED_QUANTITY_NOT_WHOLE`

#### Scenario: Variable presentation off the increment
- **WHEN** a weighted presentation with increment `"0.005"` is added with quantity `"1.502"`
- **THEN** it SHALL throw `NOT_MULTIPLE_OF_INCREMENT`

#### Scenario: Zero and negative
- **WHEN** quantity `"0"` and `"-1"` are given
- **THEN** both SHALL throw `QUANTITY_NOT_POSITIVE`

#### Scenario: Seven decimals
- **WHEN** quantity `"1.0000001"` is given
- **THEN** it SHALL be refused and no line SHALL be added

### Requirement: Void keeps the line
`voidLine` SHALL set `status` `VOIDED` with `voidedAt` and `voidReason`, SHALL keep the line in `lines` with its number, SHALL exclude it from `totals`, and SHALL refuse a second void of the same line with `LINE_VOIDED`. Line numbers SHALL never be reassigned.

#### Scenario: Totals after a void
- **WHEN** a sale has the butter line (gross 5,970) and the weighted line (gross 3,735) and the butter line is voided
- **THEN** `totals` SHALL be gross `3735`, net `3139`, tax `596` and `lines.length` SHALL be 2

#### Scenario: Last line voided
- **WHEN** the only active line is voided
- **THEN** `totals` SHALL be null and the transition `DRAFT` to `TENDERING` SHALL be refused

#### Scenario: Numbers are stable
- **WHEN** line 1 is voided and a new line is added
- **THEN** the new line SHALL be number 3

### Requirement: Cart size
A sale SHALL have at most `MAX_LINES` active lines (172, lowered from the placeholder 200 by the size test of the sale-state-machine capability). Adding more SHALL throw `CART_FULL`.

#### Scenario: Line 173
- **WHEN** 172 active lines exist and another is added
- **THEN** it SHALL throw `CART_FULL`

### Requirement: Manual discount goes through the price engine
`applyManualDiscount` SHALL add, for that line only, a synthetic `OverrideVersion` as in design D5 and SHALL re-run `resolvePrice`. It SHALL refuse with `DISCOUNT_VALUE_INVALID` a percent not above 0 or above 100, and an amount not above 0 or not below the unit price; with `DISCOUNT_WORSE_THAN_PRICE` a result whose unit price is not below the current one; with `APPROVAL_REQUIRED` a discount for which `evaluatePermission` returns `REQUIRES_APPROVAL` when no matching `Approval` is passed.

#### Scenario: Ten percent on butter
- **WHEN** a 10 percent discount is applied to the butter line (approved)
- **THEN** the unit price SHALL be `1791.0000`, the exact line amount `5373.0000`, `quote.rounded` gross `5373`, net `4515`, tax `858`, and `quote.override.id` SHALL be `manual:<lineId>`

#### Scenario: Discount worse than a promotion
- **WHEN** the line carries a master override of 30 percent and a manual discount of 10 percent is requested
- **THEN** it SHALL throw `DISCOUNT_WORSE_THAN_PRICE` and the line SHALL keep the master override

#### Scenario: Discount survives a quantity edit
- **WHEN** the discounted butter line is edited to quantity `"4"`
- **THEN** the unit price SHALL still be `1791.0000` and the line amount `7164.0000`

#### Scenario: Removal restores the price
- **WHEN** `removeManualDiscount` is called
- **THEN** the unit price SHALL be `1990.0000` again

### Requirement: A replica change re-stamps the whole sale
When the cache's `masterVersion()` differs from the version stamped on the lines, the next edit SHALL re-price every active line with the new snapshot and update `masterVersion` of the body and of every line together.

#### Scenario: Price changed during a sale
- **WHEN** the replica applies a new price entry for the butter presentation while a sale holds the butter line and a quantity edit follows on another line
- **THEN** after the edit both lines SHALL carry the new `masterVersion` and the butter line SHALL show the new `entryVersionNo`

### Requirement: The recall summary
`buildSuspendSummary(body, label)` SHALL return the closed object of design D4b with `items` set for at most 40 active lines and null otherwise, and SHALL stay within 4,096 bytes of canonical JSON.

#### Scenario: Two lines
- **WHEN** the two-line sale is summarised with the label `Maria`
- **THEN** `lineCount` SHALL be 2, `total` `"9705"`, `items` SHALL hold the 2 presentation ids and quantities `"3"` and `"1.500"`, and the object SHALL have no price, tender or operator member

#### Scenario: 41 lines
- **WHEN** a sale has 41 active lines
- **THEN** `items` SHALL be null and `lineCount` SHALL be 41

#### Scenario: Size
- **WHEN** a sale has 40 lines with 10-character quantities
- **THEN** the canonical JSON SHALL be at most 4,096 bytes

#### Scenario: Label cleaned
- **WHEN** the label is 60 characters with a control character
- **THEN** the summary label SHALL have at most 40 characters and no control character

### Requirement: Publication mark
`markSuspendPublished(body, version)` SHALL set `suspend.publishedVersion` only when `version` equals `suspend.count`, otherwise throw `SUSPEND_VERSION_STALE`.

#### Scenario: Current version
- **WHEN** the count is 2 and the mark is 2
- **THEN** `publishedVersion` SHALL be 2

#### Scenario: Stale
- **WHEN** the count is 3 and the mark is 2
- **THEN** it SHALL throw `SUSPEND_VERSION_STALE`
