# master-units-of-measure Specification

## Purpose
TBD - created by archiving change pos-master-catalog-core. Update Purpose after archive.
## Requirements
### Requirement: Units carry dimension, factor and quantity scale
Each tenant unit SHALL have a code unique in the tenant, a name, a dimension (`COUNT`, `MASS`, `VOLUME`, `LENGTH`, `AREA`, `OTHER`), a `factor_to_reference` greater than 0 with at most 9 fractional digits, an `is_reference` flag and a `quantity_scale` from 0 to 6. The reference unit of a dimension has factor 1. There SHALL be no table of arbitrary unit pairs.

#### Scenario: Template values for the Chile example
- **WHEN** the template is applied to tenant T-CL-001
- **THEN** it SHALL hold `g` (MASS, factor 1, reference, scale 0), `kg` (MASS, factor 1000, scale 3), `ml` (VOLUME, factor 1, reference, scale 0), `l` (VOLUME, factor 1000, scale 3) and `unit` (COUNT, factor 1, reference, scale 0)

#### Scenario: Exactly one reference per dimension
- **WHEN** a second reference unit is created in dimension MASS of the same tenant
- **THEN** the request SHALL be rejected with 422 `REFERENCE_UNIT_EXISTS`, and the database partial unique index SHALL also reject a direct insert

#### Scenario: Unit in an existing dimension must not be a reference
- **WHEN** a tenant creates `dozen` (COUNT, factor 12, scale 0, not reference)
- **THEN** it SHALL be created
- **AND WHEN** the tenant creates a COUNT unit with factor 12 marked as reference
- **THEN** it SHALL be rejected with `REFERENCE_UNIT_EXISTS`

#### Scenario: First unit of a new dimension must be the reference
- **WHEN** a tenant creates `m` (LENGTH, factor 1, reference, scale 2) as its first LENGTH unit
- **THEN** it SHALL be created
- **AND WHEN** the first LENGTH unit has factor 100 and is not a reference
- **THEN** it SHALL be rejected with `REFERENCE_UNIT_REQUIRED`

#### Scenario: Invalid factor or scale
- **WHEN** a unit has factor 0, a negative factor, 10 fractional digits, or `quantity_scale` 7
- **THEN** it SHALL be rejected with 422 `INVALID_UNIT`

#### Scenario: Duplicate code
- **WHEN** a second unit with code `kg` is created in the same tenant
- **THEN** the request SHALL be rejected with 409 `CODE_CONFLICT`
- **AND** the same code in another tenant SHALL be accepted

### Requirement: Platform template seeds every tenant
A platform table `unit_of_measure_template` SHALL hold the template. When a tenant partition is created, the master SHALL copy the template into the tenant idempotently, as a partition-created hook, and SHALL expose a function to re-run the seeding for existing tenants.

#### Scenario: Hook seeds on activation
- **WHEN** a `tenant-activated` event is consumed for T-A
- **THEN** T-A SHALL have exactly 5 units from the template in the same transaction as the partition

#### Scenario: Re-running the seeding changes nothing
- **WHEN** the seeding function runs twice for T-A
- **THEN** T-A SHALL still have 5 units and no `row_version` SHALL change

#### Scenario: Tenant edits to its units survive re-seeding
- **WHEN** T-A has renamed `unit` to "Piece" and the seeding runs again
- **THEN** the name SHALL remain "Piece"

#### Scenario: Tenants cannot change the template
- **WHEN** `maestra_app` updates `unit_of_measure_template`
- **THEN** the database SHALL deny it

### Requirement: Unit immutability (V5)
`factor_to_reference`, `dimension`, `quantity_scale` and `code` of a unit SHALL never change. Only `name` may be edited. A mistake is corrected by retiring the unit and creating a new one with a new code.

#### Scenario: Edit of the factor rejected
- **WHEN** a client updates the factor of `kg` from 1000 to 100
- **THEN** the request SHALL be rejected with 422 `IMMUTABLE_FIELD` naming the field, and a direct SQL update SHALL be rejected by the database trigger

#### Scenario: Rename allowed
- **WHEN** a client updates the name of `kg` to "Kilogram"
- **THEN** it SHALL succeed and `row_version` SHALL increase

### Requirement: Retiring units
A unit SHALL be retired, never deleted. A unit that is the base unit of an active product, or the reference unit of a dimension with other active units, SHALL NOT be retired.

#### Scenario: Unit in use
- **WHEN** a client retires `kg` while an active product has base unit `kg`
- **THEN** it SHALL be rejected with 422 `UNIT_IN_USE`

#### Scenario: Reference with siblings
- **WHEN** a client retires `g` while `kg` is active
- **THEN** it SHALL be rejected with 422 `REFERENCE_UNIT_IN_USE`

#### Scenario: Unused tenant unit retired
- **WHEN** a client retires the unused unit `dozen`
- **THEN** its status SHALL be `RETIRED`, the row SHALL remain readable by id and a new unit cannot reuse the code `dozen`

### Requirement: Unit isolation
`unit_of_measure` SHALL be tenant-scoped under forced RLS.

#### Scenario: Cross-tenant read
- **WHEN** T-B lists units or reads a T-A unit id
- **THEN** T-B SHALL see only its own units and the T-A id SHALL return 404

