# master-tax-assignment Specification

## Purpose
TBD - created by archiving change pos-master-catalog-core. Update Purpose after archive.
## Requirements
### Requirement: Platform reference tables for the country profile
The master SHALL hold read-only platform tables `country_profile`, `tax_category` and `tax_rate` with the shapes of Document 4 B3.1, readable by tenant roles and writable only by the owner role and the country profile loader (`master-country-profile-loader`). The tax rate SHALL live only in `tax_rate`, with effective dates.

#### Scenario: Tenant roles cannot write
- **WHEN** `maestra_app` updates `tax_rate`
- **THEN** the database SHALL deny it

#### Scenario: Content comes only from loaded files
- **WHEN** Liquibase runs on an empty database in any context
- **THEN** `country_profile`, `tax_category` and `tax_rate` SHALL be empty until the loader loads a file

#### Scenario: Test fixtures after loading
- **WHEN** the loader loads the test fixtures `CL-v1.json` and `MX-v1.json`
- **THEN** `CL` (`STANDARD` taxable, rate 0.190000; `EXEMPT` exempt) and `MX` (`STANDARD` taxable, rate 0.160000) SHALL exist, each row carrying its `source_note`
- **AND** the Chile rate, currency and rounding SHALL be tagged UNCONFIRMED [U] (no source in `docs/pos-platform/sources.md`)
- **AND** the Mexico general rate SHALL be tagged as supported by S-MEX-05, all other Mexico values UNCONFIRMED

### Requirement: Product tax assignment by country
A product SHALL have no tax rate of its own. It SHALL have tax assignments (country code, tax category code, `valid_from`, optional `valid_to`) referring to the platform `tax_category` of that country. There SHALL be at most one active category per product and country at any instant (no stacking, OQ-D4-6 default).

#### Scenario: Assign a category
- **WHEN** a client assigns CL `STANDARD` valid from 2026-11-01 to product BUT
- **THEN** the assignment SHALL be stored and `GET /v1/products/{id}/tax?country=CL&at=2026-12-01T00:00:00Z` SHALL return category `STANDARD`, kind `TAXABLE` and rate "0.190000" (UNCONFIRMED fixture value)

#### Scenario: Category must exist for the country
- **WHEN** a client assigns MX `EXEMPT` (not defined for MX in the fixture)
- **THEN** it SHALL be rejected with 422 `TAX_CATEGORY_NOT_FOUND` (V11)

#### Scenario: Unknown country
- **WHEN** a client assigns country `ZZ`
- **THEN** it SHALL be rejected with 422 `COUNTRY_NOT_FOUND`

#### Scenario: Newer assignment closes the open one
- **WHEN** BUT has CL `STANDARD` from 2026-11-01 with no end and a client adds CL `EXEMPT` from 2027-01-01
- **THEN** the first SHALL end at 2027-01-01 and the query at 2026-12-31T23:59:59Z SHALL return `STANDARD` and at 2027-01-01T00:00:00Z SHALL return `EXEMPT` (rate none for an exempt category, shown as null)

#### Scenario: Overlap rejected
- **WHEN** a new assignment for CL starts before the start of the existing open assignment
- **THEN** it SHALL be rejected with 422 `TAX_PERIOD_OVERLAP`

#### Scenario: Two countries for one product
- **WHEN** BUT also gets MX `STANDARD`
- **THEN** both assignments SHALL be active and each query SHALL return its own country's rate (MX "0.160000")

#### Scenario: Query with no assignment
- **WHEN** the query asks for a country or instant with no assignment
- **THEN** the response SHALL be 404 `TAX_ASSIGNMENT_NOT_FOUND`

#### Scenario: Rate change over time
- **WHEN** `tax_rate` has two rows for CL `STANDARD`, 0.190000 from 2020-01-01 and 0.200000 from 2030-01-01 (test data only)
- **THEN** the query at 2031-06-01 SHALL return "0.200000" and at 2029-06-01 "0.190000"

### Requirement: Rate is not computed on amounts here
This capability SHALL NOT compute tax on any amount, apply rounding or choose inclusive or exclusive mode. Those belong to the price engine (increment 1.4).

#### Scenario: No tax calculation endpoint
- **WHEN** the API route list is inspected
- **THEN** there SHALL be no endpoint that accepts an amount and returns tax

### Requirement: Tax assignment isolation
`product_tax_assignment` SHALL be tenant-scoped under forced RLS.

#### Scenario: Cross-tenant read
- **WHEN** T-B queries `/v1/products/{id}/tax` for a T-A product
- **THEN** the response SHALL be 404 `NOT_FOUND`

