# master-attributes Specification

## Purpose
TBD - created by archiving change pos-master-catalog-core. Update Purpose after archive.
## Requirements
### Requirement: Attribute definitions
A tenant SHALL be able to define attributes with `code` (unique per tenant and `applies_to`), name, `applies_to` (`PRODUCT`, `VARIANT`, `PRESENTATION`), `data_type` (`TEXT`, `NUMBER`, `BOOLEAN`, `DATE`, `OPTION`), `options` (for `OPTION`), `number_uom_id` (for `NUMBER`), `requirement` (`MANDATORY`, `OPTIONAL`), `is_variation_axis` (only for `VARIANT`), `pos_visible` and `display_order`.

#### Scenario: Define optional and mandatory attributes
- **WHEN** a tenant defines PRODUCT attribute `origin_country` (TEXT, MANDATORY) and `shelf_life_days` (NUMBER, OPTIONAL)
- **THEN** both SHALL be stored `ACTIVE`

#### Scenario: Option list required
- **WHEN** an `OPTION` attribute has no options
- **THEN** it SHALL be rejected with 422 `OPTIONS_REQUIRED`

#### Scenario: Variation axis only on variants
- **WHEN** a PRODUCT attribute is marked `is_variation_axis`
- **THEN** it SHALL be rejected with 422 `AXIS_ONLY_FOR_VARIANT`

#### Scenario: Immutable identity
- **WHEN** a client changes `code`, `applies_to`, `data_type` or `is_variation_axis`
- **THEN** it SHALL be rejected with 422 `IMMUTABLE_FIELD`

#### Scenario: Options may only grow
- **WHEN** an update removes an option that is in the list
- **THEN** it SHALL be rejected with 422 `OPTION_REMOVAL_NOT_ALLOWED`
- **AND WHEN** it adds an option
- **THEN** it SHALL succeed

#### Scenario: Duplicate code
- **WHEN** the same `code` is defined twice for the same `applies_to`
- **THEN** it SHALL be rejected with 409 `CODE_CONFLICT`; the same code for a different `applies_to` SHALL be accepted

### Requirement: Attribute documents are validated on save
When a product, variant or presentation is created or updated, its `attributes` document SHALL be validated against the active definitions for its level.

#### Scenario: Mandatory attribute missing
- **WHEN** a product is saved without `origin_country` while it is mandatory
- **THEN** it SHALL be rejected with 422 `ATTRIBUTE_REQUIRED` naming the key

#### Scenario: Unknown key
- **WHEN** a document contains a key with no active definition
- **THEN** it SHALL be rejected with 422 `ATTRIBUTE_UNKNOWN`

#### Scenario: Type checks
- **WHEN** `shelf_life_days` is given as "abc" or as a JSON number 30
- **THEN** it SHALL be rejected with `ATTRIBUTE_TYPE_MISMATCH` (decimals travel as strings); the string "30" SHALL be accepted

#### Scenario: Number scale follows its unit
- **WHEN** a NUMBER attribute has unit `kg` (scale 3) and the value is "0.1234"
- **THEN** it SHALL be rejected with `QUANTITY_SCALE_EXCEEDED`; "0.123" SHALL be accepted

#### Scenario: Option and date
- **WHEN** an OPTION value is not in `options`, or a DATE value is not an ISO date
- **THEN** it SHALL be rejected with `ATTRIBUTE_TYPE_MISMATCH`

#### Scenario: New mandatory attribute does not invalidate stored rows
- **WHEN** a mandatory attribute is defined after products exist
- **THEN** existing products SHALL remain readable and valid, and SHALL be validated when next saved

### Requirement: Variation axes drive variants
Attributes with `is_variation_axis` SHALL be the only source of variation keys for additional variants.

#### Scenario: Axis value required
- **WHEN** a variant is created for a product with axis "size" and gives no size
- **THEN** it SHALL be rejected with `VARIATION_AXIS_VALUE_MISSING`

### Requirement: Retiring definitions
A definition in use SHALL be retired without deleting it. Retired definitions SHALL stop being accepted for new values, and existing values SHALL be kept.

#### Scenario: Retire
- **WHEN** a definition is retired and a product save includes its key
- **THEN** the save SHALL be rejected with `ATTRIBUTE_UNKNOWN`, while existing stored values SHALL remain readable

### Requirement: Attribute isolation
`attribute_definition` SHALL be tenant-scoped under forced RLS.

#### Scenario: Cross-tenant read
- **WHEN** T-B lists definitions
- **THEN** only T-B definitions SHALL be returned

