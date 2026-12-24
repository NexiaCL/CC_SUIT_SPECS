# Capability: sales-reports

Route 1: daily sales by store and tender. Design D1 to D3. Tests insert sales through the real PostgreSQL receiver of P12 with bodies built from the sale-body expectation of P13, then call the handler.

## ADDED Requirements

### Requirement: Parameters and ranges
The route SHALL require `from` and `to` (dates `YYYY-MM-DD`, inclusive, `from` not after `to`, at most 92 days apart), SHALL accept `storeId` (uuid), `currency` (`^[A-Z]{3}$`) and `timeZone` (an IANA name from `Intl.supportedValuesOf('timeZone')`, default `America/Santiago`), and SHALL refuse anything else with 422 `VALIDATION_FAILED` or 422 `RANGE_TOO_LARGE` without echoing the value.

#### Scenario: Range of 92 and 93 days
- **WHEN** the range is 2030-01-01 to 2030-04-02 (92 days inclusive) and then to 2030-04-03 (93 days)
- **THEN** the first SHALL be accepted and the second SHALL be 422 `RANGE_TOO_LARGE`

#### Scenario: Bad inputs
- **WHEN** `from` is `2030-13-01`, `to` is before `from`, `timeZone` is `Mars/Base`, `storeId` is `x'; drop`
- **THEN** each SHALL be answered 422 `VALIDATION_FAILED` with no echo of the value

#### Scenario: Missing dates
- **WHEN** `to` is absent
- **THEN** the answer SHALL be 422 `VALIDATION_FAILED`

### Requirement: Totals equal the stored sales
For the same scope (tenant, dates, zone, store, currency) `totals[].salesTotal` SHALL equal the sum of `total` of the stored mappable items whose body `kind` is `SALE`, `salesCount` SHALL equal their count, and each `rows[]` entry SHALL equal the same sums for its day and store. The test SHALL compare with a brute-force sum over `sync_item` (filtered by the body `kind`) and with the sum computed by the generator.

#### Scenario: Acceptance of increment 2.8
- **WHEN** 200 sales with generated totals (integers and 2-decimal values) are uploaded for 3 stores over 5 days and the report runs for the full range
- **THEN** every total and count SHALL equal both oracles, and `unmappableSales` SHALL be 0

#### Scenario: Exact decimals
- **WHEN** two sales have totals `1590.50` and `409.50`
- **THEN** the day's `salesTotal` SHALL be the string `2000.00` and the test SHALL fail if any value passes through a floating point number

#### Scenario: Large and small amounts
- **WHEN** totals `0.01` repeated 1,000 times and `9999999999.99` once are summed
- **THEN** the results SHALL be `10.00` and `9999999999.99` respectively with no rounding error

#### Scenario: Other tenant's sales are invisible
- **WHEN** tenant B uploaded sales on the same dates and tenant A runs the report
- **THEN** none of B's amounts SHALL appear, and a tenant B transaction SHALL read 0 rows of tenant A from each of the three views (views are not registered in the table harness: it seeds and write-probes tables only)

### Requirement: Business day follows `completedAt` in the zone
A sale SHALL belong to the date of its `completedAt` in the requested zone. A half-open interval `[from 00:00, to + 1 day 00:00)` in that zone SHALL be used.

#### Scenario: Midnight in Santiago
- **WHEN** a sale completed at `2030-07-02T03:30:00.000Z` is reported with `timeZone` `America/Santiago` (UTC-4 in July) and then with `UTC`
- **THEN** it SHALL fall on 2030-07-01 in the first report and on 2030-07-02 in the second

#### Scenario: Boundary instants
- **WHEN** sales complete at 23:59:59.999 and 00:00:00.000 of consecutive local days
- **THEN** they SHALL fall on the two different days

#### Scenario: Daylight saving day
- **WHEN** the zone is `America/Santiago` across a change of offset (a 23-hour or 25-hour local day)
- **THEN** each sale SHALL fall on exactly one day and the sum of all days SHALL equal the total

### Requirement: Returns reduce revenue (S-1 amendment A-12)
The report SHALL branch on the body root `kind` of each `SALE`-kind item. Items of kind `RETURN` SHALL be counted in `returnsCount` and summed in `returnsTotal` (the magnitude of `total`, whatever its sign), SHALL NOT be added to `salesCount` or `salesTotal`, and SHALL reduce revenue: `netTotal = salesTotal - returnsTotal`, in every row and in `totals[]`. A `RETURN` tender SHALL count as `-abs(amount)` in `tenderTotal`. A day with only returns SHALL show `salesTotal` `0.00`, the returns columns and a negative `netTotal`.

#### Scenario: Sale and return on one day
- **WHEN** one day holds a sale of `2000.00` and a return of `410.00` (body `kind` `RETURN`, positive `total`, one tender `-410.00`)
- **THEN** the row SHALL have `salesCount` 1, `salesTotal` `2000.00`, `returnsCount` 1, `returnsTotal` `410.00` and `netTotal` `1590.00`

#### Scenario: Return with a negative total
- **WHEN** a return body carries `total` `-300.00` and a tender `300.00` (the sign convention of the E5 wire example)
- **THEN** `returnsTotal` SHALL be `300.00`, `netTotal` SHALL fall by 300.00 and the tender SHALL count as `-300.00`, the same as for the positive convention

#### Scenario: Only returns
- **WHEN** a day holds one return of `100.00` and no sale
- **THEN** the row SHALL have `salesTotal` `0.00`, `returnsTotal` `100.00` and `netTotal` `-100.00`

#### Scenario: Returns are not hidden in sales
- **WHEN** 3 sales and 2 returns are stored for a store and day
- **THEN** `salesCount` SHALL be 3 and `returnsCount` SHALL be 2, and the brute-force oracle filtered by `kind` SHALL give the same two sums

#### Scenario: Other kind value
- **WHEN** a row of `sync_item` of upload kind `SALE` has the body `kind` `REFUND` (inserted by the migrator, since the receiver refuses it with `BODY_KIND_INVALID`)
- **THEN** it SHALL be excluded from every sum and counted in `unmappableSales`

### Requirement: Tenders and the difference
For each row the report SHALL list the sum of tender amounts by `method`, `tenderTotal`, and `tenderMinusNet` (`tenderTotal - netTotal`). A sale with no tenders SHALL count in `salesTotal` and add 0 to `tenderTotal`.

#### Scenario: Two tenders
- **WHEN** a sale of `2000.00` has tenders `CASH 1000.00` and `CARD 1000.00`
- **THEN** the row SHALL list both methods with those amounts, `tenderTotal` `2000.00` and `tenderMinusNet` `0.00`

#### Scenario: Cash change
- **WHEN** a sale of `1590.00` has the tender `CASH 2000.00`
- **THEN** `tenderMinusNet` SHALL be `410.00`

#### Scenario: No tender
- **WHEN** a sale has no tenders
- **THEN** it SHALL count in `salesTotal` and `tenderTotal` SHALL not include it

### Requirement: Unmappable sales are counted, not hidden
A sale whose `total`, `completedAt`, `currency` or body `kind` is missing or malformed SHALL be excluded from the sums and SHALL be counted in `unmappableSales` for the range of its `received_at` in the same zone.

#### Scenario: Malformed total
- **WHEN** one sale has `total` `12,50` (comma) and one has no `currency`
- **THEN** both SHALL be excluded, `unmappableSales` SHALL be 2 and the query SHALL not fail

#### Scenario: Malformed tender amount
- **WHEN** a tender amount is `abc`
- **THEN** that tender row SHALL be excluded from `tenders` and the sale's `salesTotal` SHALL still count

#### Scenario: Body is not an object
- **WHEN** `tenders` is a string
- **THEN** the sale SHALL count in `salesTotal` with no tender rows and the query SHALL not fail

### Requirement: Currency separation and result cap
Rows SHALL be separated by `currency` and never summed across currencies. A result of more than 5,000 rows SHALL answer 422 `RESULT_TOO_LARGE`.

#### Scenario: Two currencies
- **WHEN** a store has sales in `CLP` and `USD` on one day
- **THEN** the day SHALL have 2 rows and `totals` SHALL have 2 entries

#### Scenario: Cap
- **WHEN** the row cap is lowered to 3 in the unit test and 4 rows would result
- **THEN** the answer SHALL be 422 `RESULT_TOO_LARGE`

### Requirement: Empty range
A range with no sales SHALL answer 200 with `rows` `[]`, `totals` `[]` and `unmappableSales` 0.

#### Scenario: No data
- **WHEN** the tenant has no sales in the range
- **THEN** the answer SHALL be 200 with the empty arrays
