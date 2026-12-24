# Capability: barcode-scale-patterns

A scale label is not an identifier. It is a reading rule plus an item code (B8.5). Patterns are tenant data, optionally per store. Worked values come from B8.5 and B11 of `docs/pos-platform/03-phase1-product-master-data-model.md` (Chile profile example, illustrative, rounding half up with 0 minor digits is UNCONFIRMED [U]).

Fixture used below: tenant `T-CL-001`, presentation `CHE-D-KG` (VARIABLE, base unit kg with quantity scale 3, `base_quantity` 1.000000, `min_increment` 0.005), `SCALE_ITEM` barcode `00123` with no store scope, unit price 5,990 per kg supplied by a price stub. Pattern `TEN-20-W`: `EAN_13`, total length 13, prefix `20`, item code start 3 length 5, value start 8 length 5, `WEIGHT`, decimals 0, unit `g`, priority 10. Pattern `TEN-21-P`: `EAN_13`, total length 13, prefix `21`, item code start 3 length 5, value start 8 length 5, `PRICE`, decimals 0, tolerance 5, priority 20.

## ADDED Requirements

### Requirement: Manage scale patterns
The master SHALL let an authorised user create, update, list and retire scale patterns with the attributes of B3.6 (`name`, optional `scope_store_id`, `applies_to_symbology`, `total_length`, `prefix`, item code and value positions, `value_kind`, `value_decimals`, `value_uom_id`, `value_check_digit`, `price_mismatch_tolerance`, `priority`, validity). Positions are 1-based. The last position of the code is the GTIN check digit, so item code and value ranges SHALL end at `total_length - 1` or before.

#### Scenario: Create the weight pattern
- **WHEN** a user posts pattern `TEN-20-W` with the values of the fixture
- **THEN** the master SHALL answer 201 and store it with status ACTIVE

#### Scenario: Create the price pattern
- **WHEN** a user posts pattern `TEN-21-P` with the values of the fixture and `value_uom_id` empty
- **THEN** the master SHALL answer 201

#### Scenario: Length must match the symbology
- **WHEN** a pattern has `applies_to_symbology` `EAN_13` and `total_length` 12
- **THEN** the master SHALL answer 422 `PATTERN_LENGTH_MISMATCH` (`UPC_A` requires 12, `EAN_13` requires 13)

#### Scenario: Ranges must fit and not overlap
- **WHEN** the item code range (start 3, length 5) and the value range (start 6, length 5) overlap, or the value range ends at position 13
- **THEN** the master SHALL answer 422 `PATTERN_RANGE_INVALID` naming the offending range

#### Scenario: Weight needs a mass unit, price needs none
- **WHEN** a `WEIGHT` pattern has no `value_uom_id`, or a unit whose dimension is not mass, or a `PRICE` pattern has one
- **THEN** the master SHALL answer 422 `PATTERN_UNIT_INVALID`

#### Scenario: Decimals range
- **WHEN** `value_decimals` is 7 or -1
- **THEN** the master SHALL answer 422

#### Scenario: Name is unique per tenant
- **WHEN** a second pattern named `TEN-20-W` is created in the same tenant
- **THEN** the master SHALL answer 409 `PATTERN_NAME_TAKEN`, and the same name in another tenant SHALL be accepted

#### Scenario: Unsupported variants are rejected until the open questions close
- **WHEN** a pattern has `value_check_digit` `INCLUDED` or `value_kind` `QUANTITY`
- **THEN** the master SHALL answer 422 `PATTERN_VARIANT_UNSUPPORTED` (OQ-D4-19, OQ-B2)

#### Scenario: Store scope must exist in the replica
- **WHEN** a pattern has a `scope_store_id` that is not in `store_ref` of the tenant
- **THEN** the master SHALL answer 422 `STORE_NOT_FOUND`

#### Scenario: Retire a pattern
- **WHEN** a user retires `TEN-20-W` with a reason
- **THEN** the row SHALL stay with status RETIRED and the pattern SHALL NOT be used for resolution

### Requirement: Overlap warning
When a pattern is created or updated, the master SHALL list the active exact barcodes (namespaces `GTIN` and `INTERNAL`) whose length equals `total_length` and that start with the pattern prefix. The pattern SHALL still be saved. The overlaps SHALL also be available through a read endpoint.

#### Scenario: Exact code overlaps the prefix
- **WHEN** `INTERNAL` code `2000123099996` is active and a user creates `TEN-20-W`
- **THEN** the master SHALL answer 201 with a warning list containing `2000123099996` with reason `EXACT_CODE_OVERLAPS_PATTERN_PREFIX`

#### Scenario: No overlap
- **WHEN** no active exact code starts with prefix `21` and has 13 digits and a user creates `TEN-21-P`
- **THEN** the warning list SHALL be empty

### Requirement: Read an embedded weight
The library SHALL provide `readScaleCode(code, pattern, unitFactors)` that splits a code by position, reads the item code, and for `WEIGHT` computes the embedded quantity as the integer value divided by 10 to the power `value_decimals`, taken in `value_uom` and converted to the base unit through the unit factors. The quantity of presentations is the base quantity divided by the presentation `base_quantity`. Exact decimals only.

#### Scenario: Weight label in grams
- **WHEN** `2000123012506` is read with `TEN-20-W`
- **THEN** the item code SHALL be `00123`, the embedded value 1250 g, the base quantity 1.250 kg, and the quantity of presentations 1.250

#### Scenario: Weight label in kilograms with three decimals
- **WHEN** a pattern with unit `kg` and decimals 3 reads `2000123012506`
- **THEN** the embedded value SHALL be 1.250 kg and the quantity of presentations 1.250

#### Scenario: Presentation with a base quantity other than 1
- **WHEN** the same label is read for a variable presentation whose `base_quantity` is 0.5 kg
- **THEN** the quantity of presentations SHALL be 2.5 (1.250 kg divided by 0.5)

#### Scenario: Value finer than the base unit
- **WHEN** a pattern in grams with decimals 0 reads value 01255 for a base unit with quantity scale 2
- **THEN** the quantity SHALL be rounded half up to the base-unit scale and the result SHALL carry the flag `QUANTITY_ROUNDED`

#### Scenario: Prefix or length mismatch
- **WHEN** the code is 12 digits or starts with `22`
- **THEN** `readScaleCode` SHALL report `NO_MATCH` and SHALL NOT throw

### Requirement: Read an embedded price
For `PRICE`, the embedded value is the line total the customer saw. The library SHALL derive the quantity as the embedded price divided by the unit price from the price port, rounded half up to the base-unit scale (A12 of the design for `base_quantity` other than 1). The line total SHALL stay equal to the embedded price. The result SHALL carry the derived quantity, the embedded total, the engine line amount for the derived quantity, the difference, and the flag `PRICE_MISMATCH` when the difference is greater than `price_mismatch_tolerance` (empty tolerance means 0). Policy on a mismatch (accept, block, ask a supervisor) is applied by the caller.

#### Scenario: Price label within tolerance
- **WHEN** `2100123029907` is read with `TEN-21-P` and the price stub returns unit price 5,990 and, for 0.499 kg, line amount 2,989
- **THEN** the item code SHALL be `00123`, the embedded total 2,990, the derived quantity 0.499 (2,990 divided by 5,990 is 0.499165, rounded to 0.499), the engine line amount 2,989, the difference 1, and no `PRICE_MISMATCH` flag (tolerance 5)

#### Scenario: Price label beyond tolerance
- **WHEN** the same label is read with the tolerance set to 0
- **THEN** the result SHALL carry `PRICE_MISMATCH` with difference 1 and the line total SHALL remain 2,990

#### Scenario: Unit price missing
- **WHEN** the price port returns no price for the presentation
- **THEN** the library SHALL return `NO_PRICE` and not a quantity

#### Scenario: Zero unit price
- **WHEN** the unit price is 0
- **THEN** the library SHALL return `NO_PRICE` and SHALL NOT divide by zero
