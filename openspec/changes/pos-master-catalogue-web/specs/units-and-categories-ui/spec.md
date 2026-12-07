# Capability: units-and-categories-ui

Units of measure and categories, over the routes of `pos-master-catalog-core`.

## ADDED Requirements

### Requirement: Unit list
The units page SHALL list the tenant's units with dimension, factor, scale and status.

#### Scenario: Reference units
- **WHEN** the tenant has the seeded units `UN` (COUNT, factor 1, scale 0), `G` (MASS, factor 1, scale 0) and `KG` (MASS, factor 1000, scale 3)
- **THEN** a table with a caption SHALL list code, name, dimension, factor to the reference unit, quantity scale, reference flag and status word, and `GET /v1/units` SHALL have been called once

#### Scenario: Loading, error, empty
- **WHEN** the request is pending, fails with 500, or returns no unit
- **THEN** a loading indicator, an error with Retry, or an explanation with Create unit (for a manager) SHALL be shown

#### Scenario: Retired units
- **WHEN** the user chooses status Retired
- **THEN** only retired units SHALL be listed, with their retired time

### Requirement: Create a unit
A catalogue manager SHALL create a unit with code, name, dimension, factor to the reference unit and quantity scale.

#### Scenario: Valid create
- **WHEN** the manager enters code `L`, name `Litro`, dimension `VOLUME`, factor `1000` and scale `3` and the dimension has no reference unit yet or the unit is not marked reference
- **THEN** the app SHALL send `POST /v1/units` with `{ "code": "L", "name": "Litro", "dimension": "VOLUME", "factorToReference": "1000", "quantityScale": 3 }` (the factor as a string, the scale as an integer), show the unit and a success message

#### Scenario: Client validation
- **WHEN** the factor is `0`, `-1`, `1e3`, `1,5` or has more than 9 fractional digits, or the scale is not an integer from 0 to 6
- **THEN** the form SHALL show the field error and send no request

#### Scenario: Immutable warning
- **WHEN** the create form is shown
- **THEN** it SHALL say that code, dimension, factor and scale cannot change after creation

#### Scenario: Code conflict
- **WHEN** the API answers 409 `CODE_CONFLICT`
- **THEN** the code field SHALL show the localised error and the values SHALL stay

#### Scenario: Busy button
- **WHEN** the request is in flight
- **THEN** Create SHALL be disabled and busy and a double click SHALL send one request

### Requirement: Rename and retire a unit
A manager SHALL rename a unit and retire it, with the version the user saw.

#### Scenario: Rename
- **WHEN** unit `L` at rowVersion 1 is renamed `Litros`
- **THEN** the app SHALL send `PATCH /v1/units/{id}` with `{ "name": "Litros" }` and the header `If-Match: 1` and show rowVersion 2

#### Scenario: Immutable fields are read-only
- **WHEN** the edit dialog opens
- **THEN** code, dimension, factor and scale SHALL be shown as read-only text, and a 422 `IMMUTABLE_FIELD` SHALL be mapped to a message if it still arrives

#### Scenario: Retire with confirmation
- **WHEN** the manager confirms retiring unit `L`
- **THEN** the dialog SHALL have said that the unit stays in the catalogue and cannot be chosen for new products, and the app SHALL send `POST /v1/units/{id}/retire` with `If-Match`

#### Scenario: Stale version
- **WHEN** the API answers 409 `VERSION_CONFLICT`
- **THEN** the dialog SHALL offer Reload and keep the user's text

### Requirement: Category tree
The categories page SHALL show categories as a tree and let a manager create, rename, move and retire them.

#### Scenario: Tree
- **WHEN** the API returns `ALIM` (no parent), `LACT` (parent `ALIM`) and `QUES` (parent `LACT`)
- **THEN** the page SHALL show a tree with `ALIM` at the top, `LACT` below it and `QUES` below that, with `role="tree"` semantics, and arrow keys SHALL move between nodes and Enter SHALL open the details

#### Scenario: Create with parent and default tax category
- **WHEN** the manager creates `YOG` named `Yogures` under `LACT` with default tax category `IVA`
- **THEN** the body SHALL be `{ "code": "YOG", "name": "Yogures", "parentId": "<LACT id>", "defaultTaxCategoryCode": "IVA" }`

#### Scenario: Move
- **WHEN** the manager moves `QUES` under `ALIM`
- **THEN** the app SHALL send `PATCH /v1/categories/{id}` with `{ "parentId": "<ALIM id>" }` and `If-Match`, and a server error for a cycle SHALL be shown on the parent field

#### Scenario: Cycle in the data
- **WHEN** the loaded data contains a parent cycle
- **THEN** the tree builder SHALL show an error row naming the codes and SHALL NOT loop

#### Scenario: Retire a category
- **WHEN** the manager confirms retiring a category
- **THEN** the dialog SHALL say it stays as a tombstone and the app SHALL send `POST /v1/categories/{id}/retire` with `If-Match`

#### Scenario: Code is immutable
- **WHEN** the category edit dialog opens
- **THEN** the code SHALL be read-only
