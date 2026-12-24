# domain-unit-conversion Specification

## Purpose
TBD - created by archiving change pos-master-catalog-core. Update Purpose after archive.
## Requirements
### Requirement: Pure library without IO or floating point
The package `@cc-suit/pos-domain` SHALL have no dependency on a database, network, clock, file system or device, SHALL compile with ES2020 and no Node or DOM types, and SHALL NOT accept or return a JavaScript `number` for any quantity, factor or amount.

#### Scenario: No restricted imports
- **WHEN** the lint check runs over `packages/domain`
- **THEN** it SHALL fail on any import of a Node built-in, database client, AWS SDK or DOM global

#### Scenario: Compiles without environment types
- **WHEN** the package is compiled with `lib: ["ES2020"]` and `types: []`
- **THEN** compilation SHALL succeed

#### Scenario: Numbers are refused
- **WHEN** `Decimal.parse` is called with the JavaScript number `0.25`
- **THEN** it SHALL be rejected by the type system and, at run time, throw `NOT_A_DECIMAL`

### Requirement: Exact decimal parsing and arithmetic
`Decimal` SHALL parse plain decimal strings (digits, optional single point, optional leading minus where allowed) and SHALL support comparison, addition, multiplication, exact division and multiple-of checks with no loss of precision.

#### Scenario: Valid and invalid text
- **WHEN** parsing "0.250000", "10", "-3.5" (where negatives are allowed), "1e3", "1,5", " 2", "" and "0.1.2"
- **THEN** the first three SHALL parse and the rest SHALL fail with `NOT_A_DECIMAL`

#### Scenario: Exact product
- **WHEN** 3 is multiplied by 0.250000
- **THEN** the result SHALL equal 0.750000 exactly

#### Scenario: No binary floating point artefacts
- **WHEN** 0.1 is added to 0.2
- **THEN** the result SHALL equal 0.3 exactly

#### Scenario: Range
- **WHEN** a quantity with more than 12 integer digits is parsed as a quantity
- **THEN** it SHALL fail with `OUT_OF_RANGE`

### Requirement: Conversion inside a dimension
`convertQuantity(quantity, fromUnit, toUnit)` SHALL convert only between units of the same dimension using `quantity * from.factor / to.factor` computed exactly. It SHALL reject a result that is not exactly representable at scale 6 and a result whose scale exceeds the target unit's `quantityScale`.

#### Scenario: Table-driven conversions
- **WHEN** converting the inputs below
- **THEN** the results SHALL be as listed

| Quantity | From | To | Result |
|---|---|---|---|
| 1500 | g (factor 1) | kg (factor 1000, scale 3) | 1.500000 |
| 250 | g | kg | 0.250000 |
| 1 | g | kg | 0.001000 |
| 1 | kg | g (scale 0) | 1000.000000 |
| 2 | dozen (COUNT, factor 12) | unit (factor 1) | 24.000000 |
| 6 | unit | trio (COUNT, factor 3, scale 0) | 2.000000 |

#### Scenario: Different dimensions
- **WHEN** converting 1 kg to unit
- **THEN** the result SHALL be an error `DIMENSION_MISMATCH`

#### Scenario: Not representable
- **WHEN** converting 1 unit to trio
- **THEN** the result SHALL be an error `NOT_REPRESENTABLE`

#### Scenario: Target scale exceeded
- **WHEN** converting 1 g to a MASS unit with factor 1000 and `quantityScale` 0 (the exact result 0.001 has 3 digits)
- **THEN** the result SHALL be an error `QUANTITY_SCALE_EXCEEDED`

### Requirement: Base quantity derivation
`toBaseQuantity(presentation, baseUnit, enteredQuantity)` SHALL return `enteredQuantity * baseQuantity` for presentations of either kind, and SHALL reject an entered quantity that violates the presentation kind.

#### Scenario: Mandatory table-driven cases
- **WHEN** deriving the base quantity for each row
- **THEN** the result SHALL be as listed

| Case | Base unit | `base_quantity` | Entered | Result |
|---|---|---|---|---|
| Butter, purchase block 10 kg | kg | 10.000000 | 1 | 10.000000 |
| Butter, per kg | kg | 1.000000 | 25 | 25.000000 |
| Butter 250 g | kg | 0.250000 | 3 | 0.750000 |
| Butter 250 g, 12 portions | kg | 0.250000 | 12 | 3.000000 |
| Butter pack of 6 portions of 250 g | kg | 1.500000 | 2 | 3.000000 |
| Box of 12 | unit | 12.000000 | 2 | 24.000000 |
| Pack of 6 | unit | 6.000000 | 3 | 18.000000 |
| Single | unit | 1.000000 | 1 | 1.000000 |

#### Scenario: Fixed presentation needs a whole count
- **WHEN** the entered quantity is 1.5 for a `FIXED` presentation
- **THEN** the result SHALL be an error `FIXED_QUANTITY_NOT_WHOLE`

#### Scenario: Variable presentation respects the increment
- **WHEN** a `VARIABLE` presentation of kg with `baseQuantity` 1.000000 and `minIncrement` 0.005 receives entered quantity 1.250
- **THEN** the result SHALL be 1.250000
- **AND WHEN** the entered quantity is 1.2504
- **THEN** the result SHALL be an error `NOT_MULTIPLE_OF_INCREMENT`

#### Scenario: Zero or negative
- **WHEN** the entered quantity is 0 or negative
- **THEN** the result SHALL be an error `QUANTITY_NOT_POSITIVE`

### Requirement: Invariant checks V2, V3, V4
The library SHALL expose `checkBaseQuantity`, `checkLabel` and `checkMinIncrement` returning either success or an error with a code and, for V2, the hint `CHOOSE_FINER_BASE_UNIT`.

#### Scenario: V2 table
- **WHEN** checking the base quantities below against the base unit

| Base unit (scale) | `base_quantity` | Result |
|---|---|---|
| kg (3) | 0.250000 | ok |
| kg (3) | 10.000000 | ok |
| kg (3) | 0.2505 | `NOT_MULTIPLE_OF_RESOLUTION` with hint `CHOOSE_FINER_BASE_UNIT` |
| kg (3) | 0.2500001 | `EXCEEDS_STORAGE_SCALE` |
| unit (0) | 12 | ok |
| unit (0) | 0.5 | `NOT_MULTIPLE_OF_RESOLUTION` |
| kg (3) | 0 | `QUANTITY_NOT_POSITIVE` |
| g (0) | 333 | ok (a third of a kg is expressed in grams) |

#### Scenario: V3 label check
- **WHEN** label 250 g is checked against `base_quantity` 0.250000 kg
- **THEN** it SHALL succeed because 250 x 1 equals 0.25 x 1000
- **AND WHEN** label 300 g is checked against 0.250000 kg
- **THEN** it SHALL fail with `LABEL_MISMATCH`
- **AND WHEN** label "6 pieces" (COUNT) is checked against a kg product
- **THEN** it SHALL succeed as a free label

#### Scenario: V4 minimum increment
- **WHEN** `minIncrement` 0.005 is checked for kg (scale 3) with `baseQuantity` 1.000000
- **THEN** it SHALL succeed
- **AND WHEN** `minIncrement` is 0.0005
- **THEN** it SHALL fail with `MIN_INCREMENT_NOT_MULTIPLE_OF_RESOLUTION`

### Requirement: Catalogue invariant check V1
`checkCatalogueInvariants` SHALL fail for a product without exactly one default variant and for a variant without an active presentation whose `baseQuantity` equals exactly 1.

#### Scenario: Cases
- **WHEN** checking a product with no default variant
- **THEN** it SHALL fail with `NO_DEFAULT_VARIANT`
- **AND WHEN** checking a product with two default variants
- **THEN** it SHALL fail with `MULTIPLE_DEFAULT_VARIANTS`
- **AND WHEN** a variant has only presentations of base quantity 0.250000 and 12
- **THEN** it SHALL fail with `NO_BASE_PRESENTATION`
- **AND WHEN** the only base-quantity-1 presentation is retired
- **THEN** it SHALL fail with `NO_BASE_PRESENTATION`

### Requirement: Conformance vectors
The package SHALL contain `conformance/unit-conversion.v1.json` with machine-readable vectors (id, operation, input as strings, expected result or error code) and a runner that executes all of them. The vectors SHALL include every row of the tables in this specification.

#### Scenario: All vectors pass
- **WHEN** the runner executes the vector file
- **THEN** every vector SHALL produce its expected value or error code

#### Scenario: Mandatory cases are present
- **WHEN** the vector file is inspected
- **THEN** it SHALL contain vectors for butter 250 g (entered 3, result 0.750000), box of 12 (entered 2, result 24.000000), pack of 6 (entered 3, result 18.000000) and the V2 rejection for 0.2505 on kg

#### Scenario: Altering an expected value is breaking
- **WHEN** a vector's expected value is edited
- **THEN** a check SHALL require a major version bump of the package (the vector file carries the library version it was frozen at)

#### Scenario: Same result in another runtime
- **WHEN** the vector file is executed in a second environment (a browser-like test runner without Node globals)
- **THEN** the results SHALL be identical to the Node run

