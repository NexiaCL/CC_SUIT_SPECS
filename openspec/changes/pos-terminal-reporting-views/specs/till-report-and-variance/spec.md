# Capability: till-report-and-variance

`packages/pos-core/src/reporting` (`event-scan.ts`, `till-list.ts`, `till-report.ts`, `variance.ts`, `reconciliation.ts`). Design D2 to D5. Roadmap acceptance test of increment 2.8: totals equal the sum of stored sales for the same scope. Tests use `createInMemoryStore` with tills closed by the P09 functions.

## ADDED Requirements

### Requirement: The till list comes from the event log and the till records
`listTills({sinceIso})` SHALL find the first event at or after `sinceIso` by binary search, read forward in pages of 500 starting one page earlier, collect the `tillId` of `TILL_OPENED` and `TILL_CLOSED` events, and resolve each with `getTill`; an unknown id SHALL be listed as `MISSING_LOCALLY`.

#### Scenario: Three tills in the window
- **WHEN** 3 tills were opened and closed in the last 31 days and 1 earlier
- **THEN** the list SHALL hold 3 rows, newest first

#### Scenario: Till closed inside the window and opened before
- **WHEN** a till opened 40 days ago was closed 2 days ago
- **THEN** it SHALL appear from its `TILL_CLOSED` event

#### Scenario: Open till
- **WHEN** a till is open
- **THEN** its row SHALL have state `OPEN`, `closedAt` null and `variance` null

#### Scenario: Restored database
- **WHEN** an event names a till that the store does not hold
- **THEN** the row SHALL have state `MISSING_LOCALLY` and the numbers of the event

#### Scenario: Scale
- **WHEN** the log holds 100,000 generated events and the window covers the last 2,000
- **THEN** the call SHALL finish in under 2,000 ms (placeholder) and read at most 17 entries for the search plus the window pages

#### Scenario: Clock jump
- **WHEN** a clock jump of 1 hour backwards occurred inside the log
- **THEN** every till of the window SHALL still be listed (the scan starts one page early)

### Requirement: Closed numbers are copied, never recomputed
A closed till's row SHALL take `expectedCash`, `countedCash`, `variance`, `reasonCode`, `approval`, `provisionalAtClose`, `salesCount`, `salesGross`, `totalsByKind` and `movementCount` from its `closeBody`; the derived confirmation SHALL be computed now by `closeConfirmation`.

#### Scenario: Frozen
- **WHEN** a sale is inserted after the close for the same till by a test (bypassing the guards) and the report is built
- **THEN** the row's `salesCount` and `salesGross` SHALL still equal `closeBody` and the integrity check SHALL report the difference

#### Scenario: Confirmation now
- **WHEN** a close was provisional and all its entries are acknowledged at level 2
- **THEN** `provisionalAtClose` SHALL be true and `confirmationNow` SHALL be `CONFIRMED`

### Requirement: Integrity check against the stored sales
For a closed till the report SHALL recompute the count and gross of the completed `SALE` records of the till and show `matches`; a difference SHALL be displayed and SHALL raise the attention item `TILL_INTEGRITY_MISMATCH`. Returns SHALL be counted separately.

#### Scenario: Matches
- **WHEN** a shift of 4 sales of gross 50,000, 40,000, 30,000 and 20,000 is closed
- **THEN** the check SHALL recompute count 4 and gross `"140000"` and `matches` SHALL be true

#### Scenario: Extra sale
- **WHEN** a completed sale of 10,000 is added to the closed till by a test
- **THEN** the check SHALL show 5 and `"150000"` and `matches` false

#### Scenario: Returns
- **WHEN** the shift also has a return of 1,990
- **THEN** `returnsCount` SHALL be 1 and `returnsGross` `"1990"` and the sales figures SHALL be unchanged (`storedSalesCount` 4, `storedSalesGross` `"140000"`), and `matches` SHALL be true because the close of P09 counts every completed record of the till (design D4)

#### Scenario: Open till
- **WHEN** the till is open
- **THEN** its numbers SHALL be computed from its movements and sales and `integrity` SHALL be null

### Requirement: Variance summary
`varianceSummary(rows, period)` SHALL count closes, exact, short, over, sum the short and over amounts and the net with `Decimal`, give the largest absolute variance and the closes that needed an approval, split by closing operator, and exclude open tills.

#### Scenario: Four closes
- **WHEN** the variances are `-500`, `0`, `-1500` (approved) and `1500` (approved)
- **THEN** closes SHALL be 4, exact 1, short 2, over 1, sum short `"-2000"`, sum over `"1500"`, net `"-500"`, largest `"1500"` and approvals 2

#### Scenario: Open till excluded
- **WHEN** one till is open
- **THEN** it SHALL be counted as `open` 1 and excluded from the sums

#### Scenario: Periods
- **WHEN** the period is a day, a week and the lookback
- **THEN** each SHALL include only closes whose `closedAt` is inside it (boundaries inclusive at the start, exclusive at the end)

#### Scenario: By operator
- **WHEN** two operators closed 3 and 1 tills
- **THEN** the table SHALL show their counters separately and their sums SHALL add up to the totals

### Requirement: Till reconciliation
`reconciliation(tillId)` SHALL match the sale keys of the till's completed sales with the queue (level 0, level 1, in flight, quarantined) and return `notInCloud`, `notAtBranch` and `quarantined` counts.

#### Scenario: After a terminal restart with a backlog
- **WHEN** 10 sales of the till are in the queue: 4 at level 0, 3 at level 1, 2 at level 2 and 1 quarantined
- **THEN** `notAtBranch` SHALL be 4 (plus the quarantined one counted separately), `notInCloud` SHALL be 8 and `quarantined` 1

#### Scenario: Nothing waiting
- **WHEN** every entry is at level 2
- **THEN** all three counts SHALL be 0

### Requirement: Read only and exact
No report function SHALL call a write method of any repository, and all amounts SHALL be handled with `Decimal`.

#### Scenario: Write spy
- **WHEN** every report function runs against a store with spies on all write methods
- **THEN** no write method SHALL be called

#### Scenario: Static check
- **WHEN** the scan of `packages/pos-core/src/reporting` runs
- **THEN** it SHALL find no `parseFloat`, `toFixed` or arithmetic operator on an amount variable
