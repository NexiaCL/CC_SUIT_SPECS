# Capability: store-registry

Example data: tenants `T-A` and `T-B`, country `CL`, plan limit `max_stores` 4 (an example, not a requirement).

## ADDED Requirements

### Requirement: Self-service store creation
The unit SHALL let a user with role `tenant_admin` create a store of the token's tenant with `code` and
`name`, SHALL generate the store id, SHALL set the country from the tenant snapshot, state `active` and
`version` 1, and SHALL answer 201.

#### Scenario: Create a store
- **WHEN** a `tenant_admin` of `T-A` posts `{"code":"S01","name":"Centro"}`
- **THEN** the response SHALL be 201 with a generated `store_id`, `country_code` `CL`, `status` `active` and `version` 1, and exactly one `store` row of `T-A` SHALL exist

#### Scenario: Identity fields cannot be supplied
- **WHEN** the body also contains `store_id`, `tenant_id`, `country_code`, `status` or `version`
- **THEN** the response SHALL be 422 `UNKNOWN_FIELD` and no store SHALL be created

#### Scenario: Code format
- **WHEN** the code is `s 01`, empty, or 21 characters long
- **THEN** the response SHALL be 422 `VALIDATION_FAILED` for each and no store SHALL be created

#### Scenario: Code is case-insensitive and unique per tenant
- **WHEN** `T-A` has store `S01` and posts code `s01`
- **THEN** the response SHALL be 409 `STORE_CODE_CONFLICT`

#### Scenario: Same code in two tenants
- **WHEN** `T-A` and `T-B` each create code `S01`
- **THEN** both SHALL answer 201 and each tenant SHALL see one store

#### Scenario: Name rules
- **WHEN** the name is empty after trimming, or 101 characters long
- **THEN** the response SHALL be 422 `VALIDATION_FAILED`

### Requirement: Immutable store identity and country binding
The unit SHALL never change `tenant_id`, `store_id` or `country_code` of a store, in the service and in
the database.

#### Scenario: Database trigger
- **WHEN** a test updates `store_id`, `tenant_id` or `country_code` of an existing row directly in SQL
- **THEN** the database SHALL reject each update

#### Scenario: API cannot change them
- **WHEN** a change request contains `country_code` `MX` or `store_id`
- **THEN** the response SHALL be 422 `UNKNOWN_FIELD` and the store SHALL be unchanged

#### Scenario: Country follows the tenant
- **WHEN** the tenant snapshot has `country_code` `CL`
- **THEN** every store created SHALL have `country_code` `CL`

### Requirement: Change a store
The unit SHALL let a `tenant_admin` change `code` and `name` of an `active` store with
`expected_version`, SHALL raise `version` by exactly 1 per accepted change, and SHALL treat an identical
change as a no-op.

#### Scenario: Rename
- **WHEN** `T-A` changes store `S01` (version 1) to name `Centro Norte` with `expected_version` 1
- **THEN** the response SHALL be 200 with `version` 2 and name `Centro Norte`

#### Scenario: Stale version
- **WHEN** the same request is sent again with `expected_version` 1
- **THEN** the response SHALL be 409 `VERSION_CONFLICT` and the version SHALL stay 2

#### Scenario: Code change to a used code
- **WHEN** `T-A` has `S01` and `S02` and changes `S02` to code `S01`
- **THEN** the response SHALL be 409 `STORE_CODE_CONFLICT`

#### Scenario: No-op change
- **WHEN** the request repeats the current name and code with the current `expected_version`
- **THEN** the response SHALL be 200 with an unchanged `version`, no audit record and no event

### Requirement: Close a store
The unit SHALL let a `tenant_admin` close an `active` store, SHALL make `closed` terminal, SHALL keep the
store readable, and SHALL never delete a store.

#### Scenario: Close
- **WHEN** `T-A` closes `S01` at version 2
- **THEN** the response SHALL be 200 with `status` `closed`, `version` 3 and `closed_at` set, and `GET /v1/stores/{id}` SHALL still return it

#### Scenario: Closed store cannot change or reopen
- **WHEN** `T-A` changes or closes the closed store `S01`
- **THEN** the response SHALL be 409 `STORE_CLOSED` and the version SHALL stay 3

#### Scenario: Closed code is not reused
- **WHEN** `T-A` has the closed store `S01` and creates a new store with code `S01`
- **THEN** the response SHALL be 409 `STORE_CODE_CONFLICT`

#### Scenario: No delete route
- **WHEN** a client sends `DELETE /v1/stores/{id}`
- **THEN** the response SHALL be 404 or 405 and the row SHALL remain

#### Scenario: Unknown store
- **WHEN** the store id does not exist in the tenant
- **THEN** the response SHALL be 404 `STORE_NOT_FOUND`
