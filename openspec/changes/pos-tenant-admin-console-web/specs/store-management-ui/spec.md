# Capability: store-management-ui

Stores of the signed-in tenant: list, create, rename and close, over the routes of `pos-tenant-admin-store-registry`.

## ADDED Requirements

### Requirement: Store list
The stores page SHALL list the tenant's stores ordered by code with status, and SHALL page with the API cursor.

#### Scenario: List with four stores
- **WHEN** the tenant has stores `S01` Centro, `S02` Norte, `S03` Sur and `S04` Oriente, all active, and the user opens `/stores`
- **THEN** a table with a caption SHALL list the four rows in code order with code, name, a status word "Active" (localised) and the version, and `GET /v1/stores` SHALL have been called once with the Bearer token

#### Scenario: Loading
- **WHEN** the list request is pending
- **THEN** a loading indicator SHALL replace the table body

#### Scenario: Empty tenant
- **WHEN** the tenant has no store
- **THEN** the page SHALL explain that no store exists yet and offer Create store to an administrator, and a read-only user SHALL see the explanation without the button

#### Scenario: Status filter
- **WHEN** the user chooses "Closed" in the status filter
- **THEN** the request SHALL carry `status=closed` and only closed stores SHALL be listed, and the closed rows SHALL show the closed date

#### Scenario: Paging
- **WHEN** the response has 100 items and `next_cursor` `S100`
- **THEN** a "Load more" button SHALL be visible, SHALL be disabled while loading, and SHALL request `cursor=S100` and append the next items without duplicating rows

#### Scenario: Error with retry
- **WHEN** the list fails with 500
- **THEN** the page SHALL show an error with Retry, and Retry SHALL repeat the request

#### Scenario: Another tenant's data
- **WHEN** the list is rendered
- **THEN** it SHALL show only what the API returned, and a `tenant_id` query parameter SHALL never be added by the app

### Requirement: Create a store
An administrator SHALL create a store with a code and a name, with the rules of the API shown before the request.

#### Scenario: Valid create
- **WHEN** the administrator enters code `s05` and name `Quinta` and submits
- **THEN** the app SHALL send `POST /v1/stores` with body `{ "code": "s05", "name": "Quinta" }` and no other member, show "Store created", and show the new store with code `S05`

#### Scenario: Client validation
- **WHEN** the code is `S 05!` (not letters, digits or hyphens), longer than 20 characters, or the name is empty, longer than 100, or looks like an email address
- **THEN** the form SHALL show the field error and send no request

#### Scenario: Plan limit
- **WHEN** the API answers 409 `STORE_LIMIT_REACHED` with the message "The store limit of the plan (4) is reached"
- **THEN** the form SHALL show the localised sentence with the number 4, keep the values and SHALL not retry

#### Scenario: Code conflict
- **WHEN** the API answers 409 `STORE_CODE_CONFLICT`
- **THEN** the code field SHALL show the error "code already used, closed stores included"

#### Scenario: Suspended tenant
- **WHEN** the API answers 403 `TENANT_SUSPENDED`
- **THEN** the page SHALL show that the account is suspended and that changes are not possible

#### Scenario: Unknown field never sent
- **WHEN** the create request is built
- **THEN** its body SHALL contain only `code` and `name` (never `store_id`, `tenant_id`, `country_code`, `status`, `version`)

### Requirement: Rename a store
An administrator SHALL change the code or the name of an active store with the version the user saw.

#### Scenario: Rename
- **WHEN** store `S01` at version 1 is renamed to `Centro Norte`
- **THEN** the app SHALL send `PATCH /v1/stores/{id}` with `{ "name": "Centro Norte", "expected_version": 1 }`, show the row with version 2, and show "Store updated"

#### Scenario: Nothing changed
- **WHEN** the user saves without changing a field
- **THEN** the Save button SHALL stay disabled and no request SHALL be sent

#### Scenario: Stale version
- **WHEN** the API answers 409 `VERSION_CONFLICT`
- **THEN** the dialog SHALL offer Reload, SHALL keep the user's text, and SHALL not overwrite

#### Scenario: Closed store
- **WHEN** a store is closed
- **THEN** Rename SHALL not be offered, and a 409 `STORE_CLOSED` from a stale page SHALL show the localised message and refresh the row

### Requirement: Close a store
An administrator SHALL close an active store after a confirmation that states the consequence.

#### Scenario: Close with confirmation
- **WHEN** the administrator confirms closing `S02`
- **THEN** the app SHALL send `POST /v1/stores/{id}/close` with `{ "expected_version": <seen> }`, disable the confirm button while it runs, and show the store as closed with its closed date

#### Scenario: Closing a store that has terminals
- **WHEN** the store has 6 terminals
- **THEN** the dialog SHALL say that its terminals can no longer enrol and show the count, and the app SHALL not close terminals itself

#### Scenario: Already closed
- **WHEN** the API answers 409 `STORE_CLOSED`
- **THEN** the page SHALL show the localised message and reload the row

### Requirement: Store detail
The store page SHALL show one store with its data and the terminals underneath.

#### Scenario: Open a store
- **WHEN** the user opens a store from the list
- **THEN** `GET /v1/stores/{id}` SHALL be called, the page SHALL show code, name, status, country, created and updated times and version, and the terminals section SHALL load separately with its own loading state

#### Scenario: Unknown store
- **WHEN** the API answers 404 `STORE_NOT_FOUND`
- **THEN** the page SHALL show "store not found" with a link to the list, and SHALL not distinguish another tenant's store from an unknown one
