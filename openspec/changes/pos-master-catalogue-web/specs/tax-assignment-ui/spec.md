# Capability: tax-assignment-ui

Tax assignment of a product per country, and the effective tax at an instant. Rules of the master, as read from
`src/catalogue/tax.ts`: a newer assignment closes the open one; an assignment that starts at or before an existing
active one of the same country is refused (`TAX_PERIOD_OVERLAP`); the category default is used only at product creation.

## ADDED Requirements

### Requirement: Assign a tax category
A manager SHALL assign a tax category to an existing product for a country with a start instant.

#### Scenario: Country options from the tenant's stores
- **WHEN** the form opens
- **THEN** the country select SHALL be filled with the distinct `country_code` values of `GET /v1/stores` (for example `CL`), show a loading state while waiting, and when the tenant has no store show an explanation and accept a typed two-letter upper-case code

#### Scenario: Valid assignment
- **WHEN** the manager chooses country `CL`, types tax category `IVA` and start date `2026-01-01`
- **THEN** the app SHALL send `POST /v1/products/{id}/tax-assignments` with `{ "countryCode": "CL", "taxCategoryCode": "IVA", "validFrom": "2026-01-01T00:00:00.000Z" }` (an ISO date-time built from the date) and show the new assignment in the list

#### Scenario: Start omitted
- **WHEN** the start date is left empty
- **THEN** the form SHALL say that the assignment starts now, and the body SHALL omit `validFrom`

#### Scenario: Category is required after creation
- **WHEN** the tax category field is empty on an existing product
- **THEN** the form SHALL show the field error and send no request (the category default applies only at product creation, and the server answers `TAX_CATEGORY_REQUIRED`)

#### Scenario: Category default at product creation
- **WHEN** the guided product creation includes a tax step with country `CL`, no tax category, and the chosen category has default `IVA`
- **THEN** the step SHALL say that `IVA` will be used and the product body SHALL hold `taxAssignments: [{ "countryCode": "CL" }]`

#### Scenario: Unknown category or country
- **WHEN** the API answers 422 `TAX_CATEGORY_NOT_FOUND` or `COUNTRY_NOT_FOUND`
- **THEN** the localised message SHALL be shown on the matching field and the values kept

#### Scenario: Overlap
- **WHEN** the API answers 422 `TAX_PERIOD_OVERLAP` because the product already has an active assignment for `CL` starting on `2026-03-01` and the new one starts on `2026-02-01`
- **THEN** the form SHALL show the localised message that the start must be later than the latest assignment of the country

#### Scenario: Retired product
- **WHEN** the API answers 422 `PRODUCT_RETIRED`
- **THEN** the localised message SHALL be shown and the form SHALL be hidden after reload

#### Scenario: Date validation
- **WHEN** the start date is not a real calendar date such as `2026-02-30`, or the country is not two upper-case letters
- **THEN** the form SHALL show the field error and send no request

#### Scenario: Busy button
- **WHEN** the request is in flight
- **THEN** Assign SHALL be disabled and busy and a double click SHALL send one request

### Requirement: List assignments and effective tax
The product's tax page SHALL list assignments and show the effective tax at a chosen instant.

#### Scenario: List
- **WHEN** the product has assignments for `CL`
- **THEN** `GET /v1/products/{id}/tax-assignments` SHALL be called and the page SHALL list country, category, valid from and valid to (open ones marked "current"), with a loading state and an error with Retry

#### Scenario: Effective tax
- **WHEN** the user chooses country `CL` and the date `2026-06-01`
- **THEN** the app SHALL call `GET /v1/products/{id}/tax?country=CL&at=2026-06-01T00:00:00.000Z` and show the category code, the kind (`TAXABLE`, `ZERO_RATE`, `EXEMPT` or `SPECIFIC`) and the rate

#### Scenario: Rate shown without floating point
- **WHEN** the API returns `rate` `0.190000`
- **THEN** the page SHALL show `19%` produced by string manipulation, and `rate` null SHALL show a dash with the kind

#### Scenario: Succession of assignments
- **WHEN** a product has `IVA` from `2026-01-01` and `EXENTO` from `2026-09-01` (the second closed the first)
- **THEN** the effective tax at `2026-08-31` SHALL show `IVA` and at `2026-09-01` SHALL show `EXENTO`, as the API answers, and the list SHALL show the first with its end date

#### Scenario: No tax at the instant
- **WHEN** the API answers 404 `TAX_ASSIGNMENT_NOT_FOUND` (an instant before the first assignment, or a country with none)
- **THEN** the page SHALL say that no tax category applies at that instant

#### Scenario: Role
- **WHEN** the user cannot write
- **THEN** the Assign form SHALL be hidden and the list and the effective tax SHALL be visible
