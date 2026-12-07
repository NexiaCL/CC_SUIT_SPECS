# Capability: products-variants-presentations-ui

Products, variants and presentations, with the base quantity preview computed by the pure domain library
`@cc-suit/pos-domain` (`CC_SUIT_MAESTRA/packages/domain`).

## ADDED Requirements

### Requirement: Product list
The products page SHALL list products with search, status filter and paging.

#### Scenario: List
- **WHEN** the tenant has products `LECHE-1L` Leche entera 1 L and `ARROZ-1K` Arroz grado 1 1 kg
- **THEN** a table with a caption SHALL list code, name, category, base unit code and status word in code order, and `GET /v1/products` SHALL have been called once

#### Scenario: Search and filter
- **WHEN** the user types `arroz`, then chooses Retired
- **THEN** the request SHALL carry `q=arroz` and `status=RETIRED` as in `catalogue-navigation`

#### Scenario: Loading, error, empty
- **WHEN** the request is pending, fails or returns nothing
- **THEN** a loading indicator, an error with Retry, or an explanation with Create product (managers) SHALL be shown

### Requirement: Guided product creation
A manager SHALL create a product with its default variant and base presentation in one guided flow, and the
flow SHALL check the catalogue invariants with the domain library before sending.

#### Scenario: Valid product
- **WHEN** the manager enters product `LECHE-1L`, name `Leche entera 1 L`, base unit `UN`, a default variant `DEF` and base presentation `UNIDAD` FIXED with base quantity `1`
- **THEN** the review step SHALL show V1 satisfied (`checkCatalogueInvariants` ok), Create SHALL be enabled, and the app SHALL send one `POST /v1/products` whose body holds `code`, `name`, `baseUnitId`, `variants: [{ code: 'DEF', name, isDefault: true, presentations: [{ code: 'UNIDAD', quantityKind: 'FIXED', baseQuantity: '1', ... }] }]` with the base quantity as a string

#### Scenario: Base presentation quantity is fixed to 1
- **WHEN** the base presentation step is shown
- **THEN** the base quantity SHALL be `1` and read-only, with the preview "1 UN"

#### Scenario: No default variant
- **WHEN** the default variant is removed in the stepper
- **THEN** the review SHALL show `NO_DEFAULT_VARIANT` as a localised message and Create SHALL be disabled

#### Scenario: Two default variants
- **WHEN** two variants are marked default
- **THEN** the review SHALL show `MULTIPLE_DEFAULT_VARIANTS` and Create SHALL be disabled

#### Scenario: Immutable fields said before creating
- **WHEN** the product step is shown
- **THEN** it SHALL say that the code and the base unit cannot change after creation, and the variant step SHALL say the same for the code and the axis values

#### Scenario: Server rejection on the right step
- **WHEN** the API answers 409 `CODE_CONFLICT` for the product code, or 422 with a rule code for a presentation
- **THEN** the stepper SHALL return to the step that owns the field and show the localised error there, keeping every value

#### Scenario: Decimal strings only
- **WHEN** any request body is built
- **THEN** every quantity, factor and increment SHALL be a JSON string, and a test SHALL fail if one is a number

#### Scenario: Double click
- **WHEN** the manager double clicks Create product
- **THEN** exactly one request SHALL be sent and the button SHALL be disabled and busy

### Requirement: Product detail, edit and retire
The product page SHALL show the product with its variants and presentations, and managers SHALL edit and retire.

#### Scenario: Detail
- **WHEN** the user opens `LECHE-1L`
- **THEN** `GET /v1/products/{id}` SHALL be called once (the master returns the product with its variants and their presentations, so no second read of the variants is needed), and the page SHALL show product data, the variants and under each its presentations with kind, base quantity, label, flags and status

#### Scenario: Edit
- **WHEN** the manager changes the name at rowVersion 3
- **THEN** the app SHALL send `PATCH /v1/products/{id}` with `{ "name": "..." }` and `If-Match: 3`, and show rowVersion 4

#### Scenario: Immutable fields are read-only
- **WHEN** the edit dialog opens
- **THEN** code and base unit SHALL be read-only text, and a 422 `IMMUTABLE_FIELD` SHALL be mapped to a message

#### Scenario: Retire
- **WHEN** the manager confirms retiring the product
- **THEN** the dialog SHALL have said that the row stays and nothing is deleted, and the app SHALL send `POST /v1/products/{id}/retire` with `If-Match`

#### Scenario: Stale version
- **WHEN** the API answers 409 `VERSION_CONFLICT`
- **THEN** the dialog SHALL offer Reload and keep the user's text

#### Scenario: No delete
- **WHEN** any page of the console is inspected
- **THEN** it SHALL offer no delete control and send no `DELETE` request

### Requirement: Variants
A manager SHALL add variants to a product, each with its base presentation.

#### Scenario: Add a variant
- **WHEN** the manager adds variant `LIGHT` with axis attribute `sabor` = `light` and a base presentation `UNIDAD` base `1`
- **THEN** the app SHALL send `POST /v1/products/{id}/variants` with that variant and its presentation, and the new variant SHALL appear

#### Scenario: Variant without a base presentation
- **WHEN** the variant has no presentation of base quantity exactly 1
- **THEN** the dialog SHALL show `NO_BASE_PRESENTATION` and disable Add

#### Scenario: Edit a variant
- **WHEN** the manager renames a variant
- **THEN** the app SHALL send `PATCH /v1/variants/{id}` with `If-Match`, with code and axis values read-only

#### Scenario: Default variant cannot be unset by the UI
- **WHEN** the variant is the default one
- **THEN** the UI SHALL offer no control to unset it, since the product keeps exactly one default

### Requirement: Presentations with base quantity preview
A manager SHALL add and edit presentations with the library's checks shown before the request, and a preview of
the base quantity for an entered quantity.

#### Scenario: Fixed pack
- **WHEN** the manager adds presentation `PACK6` FIXED with base quantity `6` to a product whose base unit is `UN` (scale 0) and previews entered quantity `3`
- **THEN** the preview SHALL show `3 x 6 = 18.000000 UN`

#### Scenario: Fixed needs a whole count
- **WHEN** entered quantity `2.5` is previewed for `PACK6`
- **THEN** the preview SHALL show the message for `FIXED_QUANTITY_NOT_WHOLE` and no result

#### Scenario: Label matches base quantity
- **WHEN** the base unit is `KG` (MASS, factor 1000, scale 3) and presentation `BOLSA500` has base quantity `0.500` and label `500` `G`
- **THEN** the V3 check SHALL pass, and with label `400` `G` it SHALL show `LABEL_MISMATCH` and disable Save

#### Scenario: Resolution of the base unit
- **WHEN** the base unit is `KG` (scale 3) and the base quantity is `0.0005`
- **THEN** the form SHALL show `NOT_MULTIPLE_OF_RESOLUTION` with the hint to choose a finer base unit (`CHOOSE_FINER_BASE_UNIT`), and `0.0000005` SHALL show `EXCEEDS_STORAGE_SCALE`

#### Scenario: Variable quantity
- **WHEN** a `VARIABLE` presentation with base quantity `1` and minimum increment `0.050` previews entered `1.250`
- **THEN** the preview SHALL show `1.250 x 1 = 1.250000 KG`, and entered `1.253` SHALL show `NOT_MULTIPLE_OF_INCREMENT`

#### Scenario: Variable needs an increment
- **WHEN** kind `VARIABLE` is chosen and the increment is empty
- **THEN** the form SHALL show `MIN_INCREMENT_REQUIRED` and disable Save

#### Scenario: Increment on the resolution
- **WHEN** the increment times the base quantity is not a whole multiple of the base unit resolution
- **THEN** the form SHALL show `MIN_INCREMENT_NOT_MULTIPLE_OF_RESOLUTION`

#### Scenario: Library results equal the shared vectors
- **WHEN** the Vitest run executes the conformance vectors of `packages/domain/conformance/unit-conversion.v1.json` through `runVectors` imported by the app alias
- **THEN** every vector SHALL pass, so the browser build of the library gives the master's results

#### Scenario: Server comparison for a saved presentation
- **WHEN** a saved presentation is previewed with entered quantity `3`
- **THEN** the app SHALL call `GET /v1/presentations/{id}/base-quantity?quantity=3`, show the server value, and when it differs from the library result show a visible warning with both values

#### Scenario: Server comparison fails
- **WHEN** that call fails
- **THEN** the library result SHALL still be shown with a notice that the server check failed, and Retry SHALL be offered

#### Scenario: No floating point
- **WHEN** the sources under `web/src/app` are scanned
- **THEN** no `parseFloat`, `Number(` or unary `+` SHALL be applied to a value named `*quantity*`, `*factor*` or `*increment*`

#### Scenario: Library imported by alias
- **WHEN** the sources are scanned for imports of the domain library
- **THEN** every import SHALL use `@cc-suit/pos-domain` and none a relative path into `packages`

#### Scenario: Immutable presentation fields
- **WHEN** a saved presentation is edited
- **THEN** code, kind, base quantity, label and minimum increment SHALL be read-only, and the flags (`canSell`, `canBuy`, `canCount`, `isDefaultSale`), name and attributes SHALL be editable with `If-Match`

#### Scenario: Retire a presentation
- **WHEN** the manager retires the last base presentation of a variant
- **THEN** the API's 422 `LAST_BASE_PRESENTATION` SHALL be shown with its meaning and the row SHALL stay active

#### Scenario: Role
- **WHEN** the user cannot write
- **THEN** no create, edit or retire control SHALL be visible and the preview SHALL still work on saved presentations
