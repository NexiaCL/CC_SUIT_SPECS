# master-catalogue Specification

## Purpose
TBD - created by archiving change pos-master-catalog-core. Update Purpose after archive.
## Requirements
### Requirement: Product with immutable base unit and default variant
A product SHALL have a code unique in the tenant, a name, an optional description and category, `is_stocked`, a base unit chosen from the tenant's active units, and attributes. Creating a product SHALL create, in the same transaction, its default variant and at least one active presentation with `base_quantity` exactly 1 (V1). Every variant inherits the product's base unit.

#### Scenario: Butter product created
- **WHEN** a client creates product BUT "Butter" with base unit `kg`, default variant BUT-S and presentation BUT-S-KG with base quantity 1.000000
- **THEN** the product, one default variant and one presentation SHALL exist, all `ACTIVE`, with `row_version` values from the tenant counter

#### Scenario: Product without a base-quantity-1 presentation
- **WHEN** a client creates a product whose only presentation has base quantity 0.250000
- **THEN** it SHALL be rejected with 422 `NO_BASE_PRESENTATION` (V1) and nothing SHALL be stored

#### Scenario: Product without a default variant
- **WHEN** a create request has no default variant
- **THEN** it SHALL be rejected with 422 `NO_DEFAULT_VARIANT` (V1)

#### Scenario: Base unit must be active and of the tenant
- **WHEN** the base unit id belongs to another tenant, is unknown or is retired
- **THEN** it SHALL be rejected with 422 `BASE_UNIT_NOT_FOUND` (another tenant's id is indistinguishable from unknown)

#### Scenario: Base unit cannot be edited
- **WHEN** a client updates `base_uom_id` of an existing product
- **THEN** it SHALL be rejected with 422 `IMMUTABLE_FIELD` (V5), and a direct SQL update SHALL be rejected by the trigger

#### Scenario: Duplicate product code
- **WHEN** a second product with code BUT is created in the same tenant
- **THEN** it SHALL be rejected with 409 `CODE_CONFLICT`
- **AND** another tenant SHALL be able to create BUT

#### Scenario: Atomic failure
- **WHEN** the presentation insert fails during product creation
- **THEN** no product and no variant row SHALL remain

### Requirement: Variants
Exactly one default variant SHALL exist per product. Additional variants SHALL be allowed only through variation-axis attribute definitions, with a normalised `variation_key` unique per product, and each SHALL be created with an active presentation of base quantity 1.

#### Scenario: Second default variant
- **WHEN** a client creates a second variant with `is_default` true
- **THEN** it SHALL be rejected with 422 `MULTIPLE_DEFAULT_VARIANTS`, and the database partial unique index SHALL reject a direct insert

#### Scenario: Variant by axis
- **WHEN** a product has the axis "size" and a client creates variant TOM-L with size "Large" and a base-quantity-1 presentation
- **THEN** the variant SHALL be created with `variation_key` `size=large`

#### Scenario: Duplicate variation
- **WHEN** another variant with size " LARGE " is created
- **THEN** it SHALL be rejected with 409 `VARIATION_CONFLICT`

#### Scenario: Variant without axes defined
- **WHEN** a client creates a second variant for a product with no variation axis definitions
- **THEN** it SHALL be rejected with 422 `NO_VARIATION_AXES`

#### Scenario: Missing axis value
- **WHEN** a variant omits a value for a defined variation axis
- **THEN** it SHALL be rejected with 422 `VARIATION_AXIS_VALUE_MISSING`

### Requirement: Categories
Categories SHALL form a tree per tenant, with a code unique per tenant, a parent, an optional `default_tax_category_code`, a maximum depth of 5 and no cycles. When a product-creation request lists a tax assignment with a country but no tax category code, the category's `default_tax_category_code` SHALL be used as that code, at creation only. It SHALL never be applied at sale and a later change of the category default SHALL NOT alter existing assignments.

#### Scenario: Create tree
- **WHEN** a client creates DAIRY and then BUTTER under DAIRY
- **THEN** BUTTER SHALL have parent DAIRY

#### Scenario: Cycle rejected
- **WHEN** DAIRY is updated to have BUTTER as its parent
- **THEN** it SHALL be rejected with 422 `CATEGORY_CYCLE`

#### Scenario: Depth limit
- **WHEN** a sixth nested level is created
- **THEN** it SHALL be rejected with 422 `CATEGORY_TOO_DEEP`

#### Scenario: Default tax category copied once
- **WHEN** a product is created in category DAIRY (default tax category `STANDARD`) with the tax assignment `{ countryCode: CL }` and no category code
- **THEN** a tax assignment CL `STANDARD` SHALL be created for the product
- **AND WHEN** the category default later changes to `EXEMPT`
- **THEN** the product assignment SHALL NOT change

#### Scenario: No default and no code
- **WHEN** a tax assignment omits the category code and the product category has no default
- **THEN** the request SHALL be rejected with 422 `TAX_CATEGORY_REQUIRED`

#### Scenario: Retire a category in use
- **WHEN** a client retires a category with active products or active children
- **THEN** it SHALL be rejected with 422 `CATEGORY_IN_USE`

### Requirement: Retire is a tombstone
Retiring a product SHALL set `RETIRED` and `retired_at` on the product, its variants and its presentations in one transaction. Rows SHALL never be physically removed by the application, and a retired entity SHALL stay readable by id.

#### Scenario: Retire product
- **WHEN** a client retires product BUT
- **THEN** BUT, BUT-S and every presentation SHALL be `RETIRED`, all SHALL still be returned by `GET` by id, and the default list SHALL exclude them

#### Scenario: Application role cannot delete
- **WHEN** `maestra_app` runs `DELETE` on `product`, `variant`, `presentation`, `unit_of_measure`, `product_category`, `product_tax_assignment` or `attribute_definition`
- **THEN** the database SHALL deny it

#### Scenario: Retire already retired
- **WHEN** a client retires an already retired product
- **THEN** it SHALL succeed idempotently with no new `row_version`

### Requirement: Catalogue isolation
`product_category`, `product` and `variant` SHALL be tenant-scoped under forced RLS and composite foreign keys SHALL include `tenant_id`.

#### Scenario: Cross-tenant read of a product
- **WHEN** a T-B user reads the id of a T-A product
- **THEN** the response SHALL be 404 `NOT_FOUND`

#### Scenario: Cross-tenant reference rejected by the database
- **WHEN** a direct insert creates a variant in T-B pointing to a T-A product
- **THEN** the composite foreign key SHALL reject it

#### Scenario: Cross-tenant list
- **WHEN** both tenants have products and T-B lists products
- **THEN** only T-B products SHALL be returned

