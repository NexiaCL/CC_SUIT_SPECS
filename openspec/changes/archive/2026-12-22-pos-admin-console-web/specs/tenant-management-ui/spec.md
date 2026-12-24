# Capability: tenant-management-ui

Tenant list and detail, create tenant, country profile selection. Routes of `pos-admin-tenant-lifecycle`.

## ADDED Requirements

### Requirement: Tenant list
The tenants page SHALL list tenants with status and SHALL page with the API cursor.

#### Scenario: List
- **WHEN** the API returns tenants `acme-demo` active, `beta-shop` pending and `gamma` suspended
- **THEN** a table with a caption SHALL list alias, display name, a status word, country with profile version (`CL v1`, or "pending" when null), plan code and creation time, `GET /platform/tenants` SHALL have been called once, and the status SHALL not rely on colour alone

#### Scenario: Loading
- **WHEN** the request is pending
- **THEN** a loading indicator SHALL replace the table body

#### Scenario: Status filter
- **WHEN** the user filters by `pending`
- **THEN** the request SHALL carry `status=pending` and only pending tenants SHALL be listed

#### Scenario: Paging
- **WHEN** the response has `next_cursor` `7b0d...`
- **THEN** Load more SHALL be shown, disabled while loading, and SHALL request that cursor and append without duplicate rows

#### Scenario: Error with retry
- **WHEN** the list fails with 500
- **THEN** a visible error with Retry SHALL be shown

#### Scenario: Empty
- **WHEN** no tenant exists
- **THEN** an explanation SHALL be shown, with Create tenant for a sales user

### Requirement: Tenant detail
The detail page SHALL show the tenant, its entitlements and its open change requests.

#### Scenario: Active tenant
- **WHEN** the user opens `acme-demo`
- **THEN** `GET /platform/tenants/{id}` SHALL be called, and the page SHALL show alias, display name, status, country and pinned profile version, plan, first administrator email, entitlements version, created, activated and suspended times and the entitlements `max_stores` 4, `max_terminals` 24, `module.product_master` yes, `module.pos` yes

#### Scenario: Unknown tenant
- **WHEN** the API answers 404 `TENANT_NOT_FOUND`
- **THEN** the page SHALL say the tenant was not found and link to the list

#### Scenario: Open requests
- **WHEN** the tenant has an open `activate` request
- **THEN** the page SHALL show the request with its action, who requested it and when

### Requirement: Create tenant
Sales staff SHALL create a tenant with alias, display name, country, plan code and first administrator email.

#### Scenario: Valid create
- **WHEN** the user enters alias `acme-demo`, display name `Acme Demo`, country `CL`, plan `standard-example` and email `owner@acme-demo.example`
- **THEN** the app SHALL send `POST /platform/tenants` with exactly those five members, show the new tenant as `pending` with an open `activate` request, and tell the user that a second staff member must approve

#### Scenario: Country from published profiles
- **WHEN** the form opens
- **THEN** it SHALL call `GET /platform/country-profiles` and offer one option per country code with its highest published version, show a loading state while waiting, and when no profile is published show an explanation and disable Create

#### Scenario: Profile list fails
- **WHEN** `GET /platform/country-profiles` fails
- **THEN** a visible error with Retry SHALL replace the country select and Create SHALL be disabled

#### Scenario: Client validation
- **WHEN** the alias is `Acme Demo` (upper case and a space), the plan code has a space, or the email has no `@`
- **THEN** the form SHALL show the field errors and send no request

#### Scenario: Alias taken
- **WHEN** the API answers 409 `ALIAS_TAKEN`
- **THEN** the alias field SHALL show the error and the form SHALL keep its values

#### Scenario: Unknown plan or profile
- **WHEN** the API answers 422 `UNKNOWN_PLAN`, `UNKNOWN_COUNTRY_PROFILE` or `PROFILE_NOT_PUBLISHED`
- **THEN** the form SHALL show the matching localised error on the plan or country field

#### Scenario: Never sent
- **WHEN** the create request is built
- **THEN** it SHALL NOT contain `id`, `status`, `country_profile_version`, `tenant_id` or `created_by`

#### Scenario: Double click
- **WHEN** the user double clicks Create tenant
- **THEN** exactly one request SHALL be sent and the button SHALL be disabled while it runs

#### Scenario: Only sales
- **WHEN** the user has no `tenant.create` permission in the displayed matrix
- **THEN** Create tenant SHALL be hidden

### Requirement: Country profile shown
The tenant detail SHALL show the country profile the tenant is pinned to.

#### Scenario: Pending tenant
- **WHEN** a tenant is `pending` and `country_profile_version` is null
- **THEN** the page SHALL show the country and the text that the profile version is pinned at activation

#### Scenario: Active tenant
- **WHEN** the tenant is active with `country_profile_version` 1
- **THEN** the page SHALL show `CL v1`

#### Scenario: Country cannot change
- **WHEN** the detail page is shown
- **THEN** it SHALL offer no way to change the country (the API answers 405 for `PUT /platform/tenants/{id}`)
