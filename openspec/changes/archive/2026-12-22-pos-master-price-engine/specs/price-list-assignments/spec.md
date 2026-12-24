# Capability: price-list-assignments

An assignment binds a price list to a scope. Resolution order is defined in `price-resolution`. Data from B9.2: `PL-STD` to the tenant (priority 100), `PL-STOREB` to store B (priority 100), `PL-WHOLESALE` to segment `WHOLESALE` (priority 100). Illustrative.

## ADDED Requirements

### Requirement: Assign a list to a scope
The master SHALL let an authorised user assign a price list to a scope: `TENANT` (scope id equals the tenant id), `STORE`, `TERMINAL` or `CUSTOMER_SEGMENT`, with `priority`, `is_locked`, `valid_from` and optional `valid_to`. The rows are unique on (`tenant_id`, `scope_type`, `scope_id`, `price_list_id`, `valid_from`).

#### Scenario: Tenant assignment
- **WHEN** a user assigns `PL-STD` to scope `TENANT` with priority 100
- **THEN** the master SHALL answer 201

#### Scenario: Store assignment requires a store in the replica
- **WHEN** a user assigns `PL-STOREB` to store B and the store exists in `store_ref` of the tenant
- **THEN** the master SHALL answer 201
- **AND** for a store id that is not in `store_ref`, or belongs to another tenant, the master SHALL answer 422 `STORE_NOT_FOUND`

#### Scenario: Segment assignment requires an active segment
- **WHEN** a user assigns `PL-WHOLESALE` to segment `WHOLESALE`
- **THEN** the master SHALL answer 201, and for an unknown or retired segment 422 `SEGMENT_NOT_FOUND`

#### Scenario: Terminal assignment checks the format only
- **WHEN** a user assigns a list to a terminal id that is a well-formed UUID
- **THEN** the master SHALL accept it (the terminal registry is owned by the POS unit, OQ-P5), and for a malformed id answer 422

#### Scenario: Store of another country
- **WHEN** a list of country `MX` is assigned to a store of country `CL`
- **THEN** the master SHALL answer 422 `COUNTRY_MISMATCH`

#### Scenario: Duplicate assignment
- **WHEN** the same list is assigned to the same scope with the same `valid_from` twice
- **THEN** the second SHALL be rejected with 409 `ASSIGNMENT_EXISTS`

#### Scenario: Retired or unpublished list
- **WHEN** a list is retired
- **THEN** the master SHALL answer 422 `LIST_RETIRED` on a new assignment

### Requirement: Tenant lock
`is_locked` SHALL be accepted only at scope `TENANT`. While a locked tenant assignment is in force, an assignment of a lower scope (terminal, segment, store) SHALL be rejected and recorded as a rejected change through the audit port.

#### Scenario: Lock accepted at tenant scope only
- **WHEN** a user sets `is_locked` true on a store assignment
- **THEN** the master SHALL answer 422 `LOCK_ONLY_AT_TENANT`

#### Scenario: Lower scope under a lock
- **WHEN** `PL-STD` is assigned to the tenant with `is_locked` true and a user assigns `PL-STOREB` to store B
- **THEN** the master SHALL answer 409 `TENANT_LOCK_ACTIVE`, create no row, and call the audit port once with action `price.assignment.rejected`

#### Scenario: Lock placed over existing lower assignments
- **WHEN** a locked tenant assignment is created while store assignments exist
- **THEN** the master SHALL accept it and the existing lower rows SHALL stay stored but be ignored at resolution (see `price-resolution`)

### Requirement: Retire and list assignments
Assignments SHALL be retired, not deleted, and listable by scope and by list.

#### Scenario: Retire an assignment
- **WHEN** a user retires an assignment with a reason
- **THEN** the row SHALL stay with status RETIRED and SHALL no longer take part in resolution

#### Scenario: List by scope
- **WHEN** a user lists the assignments of store B
- **THEN** the master SHALL return the store B rows ordered by priority then `valid_from` descending
