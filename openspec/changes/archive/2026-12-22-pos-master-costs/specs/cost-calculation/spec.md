# Capability: cost-calculation

Pure functions in the domain library, with no I/O and no network. They are reused later by the
inventory module. Rounding: exact intermediates, one rounding at the end, half up (CR-1, CR-3).

## ADDED Requirements

### Requirement: Receipt cost per base unit (CR-1)
The function SHALL return purchase price per purchase presentation divided by the `base_quantity` of
that presentation, exact, rounded once to 6 digits half up.

#### Scenario: Box of 12 bought at 7,000
- **WHEN** the purchase price is 7,000 and the purchase presentation has base quantity 12
- **THEN** the receipt cost per base unit SHALL be 583.333333
- **AND** 12 times that value SHALL be 6,999.999996, which is 0.000004 below the box price, and no residual amount SHALL be stored

#### Scenario: Tomato box bought at 7,200
- **WHEN** the purchase price is 7,200 and the base quantity is 12
- **THEN** the receipt cost per base unit SHALL be 600.000000

#### Scenario: Butter bought per kilogram
- **WHEN** the purchase price is 5,600 per "kg" presentation of base quantity 1.000
- **THEN** the receipt cost per base unit SHALL be 5,600.000000

#### Scenario: Block of 10 kg
- **WHEN** the purchase price is 54,000 for a "block 10 kg" presentation of base quantity 10
- **THEN** the receipt cost per base unit SHALL be 5,400.000000

#### Scenario: Zero base quantity
- **WHEN** the base quantity is 0
- **THEN** the function SHALL fail with a validation error and SHALL NOT divide

#### Scenario: Negative price
- **WHEN** the purchase price is negative
- **THEN** the function SHALL fail with a validation error (V12)

### Requirement: Last cost (CR-2)
The last cost per scope SHALL be the unit cost per base unit of the latest event that sets a last cost
(in Phase 1 a `MANUAL`, `IMPORT` or `CORRECTION` event, later a `RECEIPT`).

#### Scenario: Last cost of a later event wins
- **WHEN** two events set unit cost 5,200.000000 at 09:00 and 5,600.000000 at 10:00 for the same variant and scope
- **THEN** `last_cost_per_base` SHALL be 5,600.000000 and `last_cost_at` SHALL be 10:00

### Requirement: Weighted average at a receipt (CR-3)
When the method is `WEIGHTED_AVERAGE` the function SHALL return (on hand before times average
before plus receipt quantity times receipt cost) divided by (on hand before plus receipt quantity).
All values are in base units. Intermediates SHALL be exact, the result rounded once to 6 digits half up.
The on-hand quantity SHALL be a parameter supplied by the caller. The master SHALL NOT read or store
stock.

#### Scenario: Butter receipt (Document 4 example E1)
- **WHEN** on hand before is 40.000 kg, average before is 5,200.000000, and a receipt of 25.000 kg at 5,600.000000 arrives
- **THEN** the numerator SHALL be 348,000 and the denominator 65.000
- **AND** the new average SHALL be 5,353.846154 (exact 5,353.846153846...)
- **AND** the last cost SHALL be 5,600.000000

#### Scenario: Tomato receipt
- **WHEN** on hand before is 100 units at average 580.000000 and a receipt of 48 units (4 boxes of 12 at 7,200) at 600.000000 arrives
- **THEN** the numerator SHALL be 86,800 and the denominator 148
- **AND** the new average SHALL be 586.486486 (exact 586.486486486...)

#### Scenario: Mexico butter example
- **WHEN** on hand before is 40.000 kg at 98.000000 and a receipt of 25.000 kg at 105.000000 arrives
- **THEN** the new average SHALL be 100.692308 (exact 100.692307692...)

#### Scenario: One rounding only
- **WHEN** the average is computed from intermediate products that are not whole numbers
- **THEN** no rounding SHALL occur before the final division

### Requirement: Empty or negative stock does not weigh the average (CR-4)
If on hand before is zero or negative, the new average SHALL equal the receipt cost per base unit.

#### Scenario: On hand zero
- **WHEN** on hand before is 0.000 and a receipt of 25.000 kg at 5,600.000000 arrives
- **THEN** the new average SHALL be 5,600.000000

#### Scenario: On hand negative
- **WHEN** on hand before is -3.000 with average before 5,200.000000 and a receipt of 25.000 kg at 5,600.000000 arrives
- **THEN** the new average SHALL be 5,600.000000

### Requirement: Issues and inventory differences do not change cost (CR-5, CR-6)
The cost module SHALL expose no operation that changes the average or the last cost for a sale, shrinkage, transfer out or inventory difference. Such quantities are valued at the average in force.

#### Scenario: Sale of 12 portions
- **WHEN** the average is 5,353.846154 and 12 portions of 250 g are sold
- **THEN** the average and the last cost SHALL still be 5,353.846154 and 5,600.000000

#### Scenario: Count difference
- **WHEN** a count shows -0.250 kg against the book
- **THEN** the average and the last cost SHALL be unchanged

### Requirement: Cost per presentation (CR-9)
The cost per presentation SHALL be the cost per base unit times the `base_quantity` of the
presentation. It SHALL be derived, never stored, and shown rounded to 4 digits half up.

#### Scenario: 250 g butter portion from the average
- **WHEN** the average is 5,353.846154 per kg and the presentation base quantity is 0.250
- **THEN** the cost per presentation SHALL be 1,338.4615 (exact 1,338.46153850)

#### Scenario: 250 g butter portion from the receipt cost (CR-9)
- **WHEN** butter is bought per kg at 5,600.000000 and the presentation base quantity is 0.25
- **THEN** the cost of the 250 g presentation SHALL be the unit cost times 0.25, that is 1,400.0000

#### Scenario: Pack of 6 portions
- **WHEN** the average is 5,353.846154 and the pack base quantity is 1.500
- **THEN** the cost per pack SHALL be 8,030.7692

#### Scenario: Tomato box and pack
- **WHEN** the average is 586.486486 and the presentation base quantities are 12 and 6
- **THEN** the cost per box SHALL be 7,037.8378 and the cost per pack of 6 SHALL be 3,518.9189

### Requirement: Decimal arithmetic only
Cost functions SHALL use a decimal type and SHALL NOT use binary floating point. API values SHALL travel as strings.

#### Scenario: Float contamination
- **WHEN** a numeric JSON number with more than 15 significant digits is submitted as a cost
- **THEN** the master SHALL reject it and require a string
