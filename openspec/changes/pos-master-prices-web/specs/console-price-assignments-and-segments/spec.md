## ADDED Requirements

### Requirement: Assignments connect a list to a scope
The Assignments tab SHALL list `GET /v1/price-list-assignments` with filters by scope type, scope and list, with list, scope, priority, lock, validity and status, and SHALL create one with `POST /v1/price-list-assignments` from the list, the scope type (tenant, store, terminal or customer segment), the scope, priority, lock and validity.

#### Scenario: Assign to a store
- **WHEN** the user assigns a list to a store with priority 10
- **THEN** the assignment is listed with the store code and the priority

#### Scenario: Scope that does not exist
- **WHEN** the API answers 404 for the scope
- **THEN** the form shows that the scope was not found

#### Scenario: Tenant scope needs no scope id
- **WHEN** the scope type is tenant
- **THEN** the scope field is hidden

### Requirement: An assignment is retired with a reason
The console SHALL retire an assignment with `POST /v1/price-list-assignments/{id}/retire` and a required reason.

#### Scenario: Retire
- **WHEN** the user confirms with a reason
- **THEN** the assignment shows as retired with its reason

### Requirement: Customer segments are listed, created and retired
The Segments tab SHALL list `GET /v1/customer-segments` (status, text, cursor), create one with `POST /v1/customer-segments` (code and name) and retire one with `POST /v1/customer-segments/{id}/retire` and `If-Match`.

#### Scenario: Create
- **WHEN** the user creates the segment `MAYORISTA`
- **THEN** it is listed and can be chosen as the scope of an assignment or an override

#### Scenario: Duplicate code
- **WHEN** the API answers 409
- **THEN** the code field says the code exists
