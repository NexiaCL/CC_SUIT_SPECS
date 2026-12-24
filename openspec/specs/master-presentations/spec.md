# master-presentations Specification

## Purpose
TBD - created by archiving change pos-master-catalog-core. Update Purpose after archive.
## Requirements
### Requirement: Presentation states how many base units it contains
A presentation SHALL belong to one variant and have a code unique in the tenant, a name, a `quantity_kind` (`FIXED` or `VARIABLE`), a `base_quantity` greater than 0 with at most 6 fractional digits, optional label unit and quantity, `min_increment` (required for `VARIABLE`), the flags `can_sell`, `can_buy`, `can_count`, `is_default_sale`, and attributes. It is a conversion, never a separate stock.

#### Scenario: Butter case accepted
- **WHEN** a product has base unit kg (scale 3) and the client adds the purchase presentation "block 10 kg" with `base_quantity` 10.000000 and the sale presentation "250 g" with `base_quantity` 0.250000, label 250 g
- **THEN** both SHALL be accepted
- **AND** `GET /v1/presentations/{id}/base-quantity?quantity=3` for the 250 g presentation SHALL return base quantity "0.750000" with base unit `kg`

#### Scenario: Box of 12
- **WHEN** a product with base unit `unit` has the presentation "box of 12" with `base_quantity` 12.000000
- **THEN** it SHALL be accepted
- **AND** the conversion query with quantity 2 SHALL return "24.000000"

#### Scenario: Pack of 6
- **WHEN** a product with base unit `unit` has the presentation "pack of 6" with `base_quantity` 6.000000
- **THEN** it SHALL be accepted
- **AND** the conversion query with quantity 3 SHALL return "18.000000"

#### Scenario: Pack of 6 portions of 250 g
- **WHEN** the butter product has the presentation "pack of 6 x 250 g" with `base_quantity` 1.500000
- **THEN** it SHALL be accepted and quantity 2 SHALL give "3.000000"

#### Scenario: Several presentations, one stock unit
- **WHEN** one variant has presentations of base quantity 1, 6 and 12
- **THEN** all SHALL share the variant's base unit and there SHALL be no per-presentation unit field

#### Scenario: Same base quantity twice is allowed
- **WHEN** a variant has two presentations with `base_quantity` 0.250000 and different codes
- **THEN** both SHALL be accepted (no unique constraint on base quantity)

### Requirement: Base quantity must be representable (V2)
`base_quantity` SHALL be a whole multiple of the resolution of the product's base unit (10 to the power minus `quantity_scale`) and fit scale 6. A violation SHALL be rejected with the hint to choose a finer base unit.

#### Scenario: 0.2505 on kilograms
- **WHEN** a presentation with `base_quantity` 0.2505 is added to a product whose base unit is kg (scale 3)
- **THEN** it SHALL be rejected with 422 `NOT_MULTIPLE_OF_RESOLUTION` and `details.hint` `CHOOSE_FINER_BASE_UNIT`, and nothing SHALL be stored

#### Scenario: Fraction on a count unit
- **WHEN** `base_quantity` 0.5 is added to a product with base unit `unit` (scale 0)
- **THEN** it SHALL be rejected with `NOT_MULTIPLE_OF_RESOLUTION`

#### Scenario: Finer base unit accepted
- **WHEN** a product has base unit `g` (scale 0) and a presentation of `base_quantity` 333
- **THEN** it SHALL be accepted

#### Scenario: Too many digits
- **WHEN** `base_quantity` is "0.2500001"
- **THEN** it SHALL be rejected with `EXCEEDS_STORAGE_SCALE`

### Requirement: Immutability of conversion facts (V5)
`base_quantity`, the label unit and label quantity, `quantity_kind` and `min_increment` of a presentation SHALL NOT change after creation. A mistake is corrected by retiring the presentation and creating a new one.

#### Scenario: Edit of base quantity rejected
- **WHEN** a client updates `base_quantity` of "250 g" from 0.250000 to 0.300000
- **THEN** it SHALL be rejected with 422 `IMMUTABLE_FIELD`, and a direct SQL update SHALL be rejected by the database trigger

#### Scenario: Correction by replacement
- **WHEN** the client retires the wrong presentation and creates a new one with another code and the right `base_quantity`
- **THEN** the old row SHALL stay readable with its old `base_quantity` and the new row SHALL be active

#### Scenario: Name and flags editable
- **WHEN** a client updates the name and `can_sell` of a presentation with a matching `If-Match`
- **THEN** it SHALL succeed and `row_version` SHALL increase

### Requirement: Base presentation per variant (V1)
Each variant SHALL always have at least one active presentation with `base_quantity` exactly 1. Retiring the last one SHALL be rejected.

#### Scenario: Variant without a base presentation
- **WHEN** a client creates a variant whose presentations are only 0.250000 and 12
- **THEN** it SHALL be rejected with 422 `NO_BASE_PRESENTATION`

#### Scenario: Retire the last base presentation
- **WHEN** a client retires the only active presentation with base quantity 1 of a variant
- **THEN** it SHALL be rejected with 422 `LAST_BASE_PRESENTATION`
- **AND WHEN** another active base-quantity-1 presentation exists
- **THEN** the retire SHALL succeed

### Requirement: Label consistency (V3)
If the label unit has the same dimension as the base unit, `label_quantity * factor(label)` SHALL equal `base_quantity * factor(base)`. Labels in other dimensions are free text.

#### Scenario: Consistent label
- **WHEN** the label is 250 g and `base_quantity` is 0.250000 on kg
- **THEN** it SHALL be accepted (250 x 1 = 250 = 0.25 x 1000)

#### Scenario: Inconsistent label
- **WHEN** the label is 300 g on `base_quantity` 0.250000 kg
- **THEN** it SHALL be rejected with 422 `LABEL_MISMATCH`

#### Scenario: Free label
- **WHEN** the label is "6 pieces" (COUNT) on a kg product
- **THEN** it SHALL be accepted

### Requirement: Variable presentations (V4)
A `VARIABLE` presentation SHALL carry `min_increment` such that `min_increment * base_quantity` is a whole multiple of the base unit resolution.

#### Scenario: Cheese by weight
- **WHEN** a presentation "Cheese per kg" `VARIABLE` with `base_quantity` 1.000000 and `min_increment` 0.005 is added to a kg product
- **THEN** it SHALL be accepted
- **AND** the conversion query with quantity 1.250 SHALL return "1.250000"

#### Scenario: Increment finer than the scale
- **WHEN** `min_increment` is 0.0005
- **THEN** it SHALL be rejected with 422 `MIN_INCREMENT_NOT_MULTIPLE_OF_RESOLUTION`

#### Scenario: Missing increment
- **WHEN** a `VARIABLE` presentation has no `min_increment`
- **THEN** it SHALL be rejected with 422 `MIN_INCREMENT_REQUIRED`

#### Scenario: Quantity off the step
- **WHEN** the conversion query for that presentation uses quantity 1.2504
- **THEN** the response SHALL be 422 `NOT_MULTIPLE_OF_INCREMENT`

### Requirement: Default sale presentation
At most one active presentation per variant SHALL have `is_default_sale`, and it SHALL have `can_sell` true.

#### Scenario: Second default
- **WHEN** a second active presentation of the variant is set as default sale
- **THEN** it SHALL be rejected with 422 `DEFAULT_SALE_EXISTS`

#### Scenario: Default without can_sell
- **WHEN** a presentation with `can_sell` false is set as default sale
- **THEN** it SHALL be rejected with 422 `DEFAULT_SALE_NOT_SELLABLE`

### Requirement: Retired presentations stay resolvable (contract C4)
A retired presentation SHALL remain readable by id with its original `base_quantity`, and the conversion query SHALL keep working for it. It SHALL NOT be reactivated and SHALL be excluded from default lists.

#### Scenario: Return of an old sale
- **WHEN** the "250 g" presentation is retired and a client requests `base-quantity?quantity=3`
- **THEN** the response SHALL be 200 with "0.750000" and the presentation status `RETIRED`

#### Scenario: Reactivation refused
- **WHEN** a client tries to set a retired presentation back to `ACTIVE`
- **THEN** it SHALL be rejected with 422 `RETIRED_IS_FINAL`

### Requirement: Code uniqueness and isolation
Presentation codes SHALL be unique per tenant. `presentation` SHALL be tenant-scoped under forced RLS with composite keys.

#### Scenario: Duplicate code
- **WHEN** a presentation code already used in the tenant is reused
- **THEN** it SHALL be rejected with 409 `CODE_CONFLICT`, and the same code in another tenant SHALL be accepted

#### Scenario: Cross-tenant read
- **WHEN** T-B reads a T-A presentation id or its `base-quantity` URL
- **THEN** the response SHALL be 404

