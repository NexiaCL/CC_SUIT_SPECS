# Capability: attribute-definitions-ui

Attribute definitions and the attribute values editor.

## ADDED Requirements

### Requirement: Attribute definitions
A manager SHALL define the attributes of products, variants and presentations.

#### Scenario: List
- **WHEN** the tenant has definitions `marca` (PRODUCT, TEXT, optional) and `sabor` (VARIANT, OPTION, mandatory, variation axis)
- **THEN** the page SHALL list code, name, level, data type, requirement, axis flag, POS visible flag and display order, and `GET /v1/attribute-definitions` SHALL be called once, with loading, error with Retry and empty states

#### Scenario: Create an option attribute
- **WHEN** the manager creates `sabor`, name `Sabor`, applies to `VARIANT`, type `OPTION`, options `light` and `normal`, requirement `MANDATORY`, variation axis on
- **THEN** the body SHALL hold exactly `code`, `name`, `appliesTo`, `dataType`, `options`, `requirement` and `isVariationAxis`, and the list SHALL show it

#### Scenario: Options only for option type
- **WHEN** the data type is not `OPTION`
- **THEN** the options field SHALL be hidden, and for `OPTION` at least one option SHALL be required in the UI

#### Scenario: Number with a unit
- **WHEN** the data type is `NUMBER`
- **THEN** a unit select SHALL be offered from the loaded units, and the chosen unit's scale SHALL be explained as the allowed number of decimals

#### Scenario: Edit
- **WHEN** the manager changes the name, options, requirement, POS visibility or order at rowVersion 2
- **THEN** the app SHALL send `PATCH /v1/attribute-definitions/{id}` with `If-Match: 2`, and code, level, data type, unit and axis flag SHALL be read-only

#### Scenario: Retire
- **WHEN** the manager confirms retiring a definition
- **THEN** the dialog SHALL say the definition stays as a tombstone, and the app SHALL send `POST /v1/attribute-definitions/{id}/retire` with `If-Match`

#### Scenario: Conflicts
- **WHEN** the API answers 409 `CODE_CONFLICT` or `VERSION_CONFLICT`
- **THEN** the matching localised message SHALL be shown and the values kept

### Requirement: Attribute values editor
Product, variant and presentation forms SHALL show one field per active definition of their level and SHALL
send the values in `attributes`.

#### Scenario: Fields by type
- **WHEN** the variant form loads the active definitions with `appliesTo` `VARIANT`
- **THEN** a TEXT SHALL be a text input limited to 500 characters, a BOOLEAN a labelled checkbox, a DATE a date input in `YYYY-MM-DD`, an OPTION a select of its options and a NUMBER a text input holding a decimal string, ordered by display order

#### Scenario: Mandatory
- **WHEN** a mandatory definition has no value
- **THEN** the form SHALL show the field error and send no request, and the server's `ATTRIBUTE_REQUIRED` for a key SHALL appear on that field

#### Scenario: Number as string
- **WHEN** the user enters `2.5` in a NUMBER field with a unit of scale 3
- **THEN** the body SHALL hold `"2.5"` as a string, and `2.5555` SHALL show `QUANTITY_SCALE_EXCEEDED` before sending

#### Scenario: Server errors on the field
- **WHEN** the API answers an attribute violation `ATTRIBUTE_UNKNOWN` or `ATTRIBUTE_TYPE_MISMATCH` with a key
- **THEN** the message SHALL be shown on the field of that key

#### Scenario: Variation axis is immutable
- **WHEN** a saved variant is edited
- **THEN** the axis attribute values SHALL be read-only

#### Scenario: No definitions
- **WHEN** a level has no active definition
- **THEN** the attributes section SHALL not be shown, and the body SHALL omit `attributes`
