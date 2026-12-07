# Capability: terminal-registry

Example data: tenants `T-A` and `T-B`, store `S01` of `T-A` (active), `max_terminals` 24 (an example from
the reference sizing, not a requirement), terminal codes `C01` to `C06`.

## ADDED Requirements

### Requirement: Create a terminal in a store
The unit SHALL let a user with role `tenant_admin` create a terminal in an active store of the token's
tenant with `code` and `name`, SHALL generate the terminal id, SHALL set state `pending_enrolment` and
`version` 1, and SHALL answer 201.

#### Scenario: Create a terminal
- **WHEN** a `tenant_admin` of `T-A` posts `{"code":"C01","name":"Lane 1"}` to the terminals of store `S01`
- **THEN** the response SHALL be 201 with a generated `terminal_id`, `store_id` of `S01`, `status` `pending_enrolment` and `version` 1, and exactly one `terminal` row of `T-A` SHALL exist

#### Scenario: Identity fields cannot be supplied
- **WHEN** the body also contains `terminal_id`, `tenant_id`, `store_id`, `status` or `version`
- **THEN** the response SHALL be 422 `UNKNOWN_FIELD` and no terminal SHALL be created

#### Scenario: Code format
- **WHEN** the code is `c 01`, empty, or 21 characters long
- **THEN** the response SHALL be 422 `VALIDATION_FAILED` for each

#### Scenario: Name rules
- **WHEN** the name is empty after trimming, or 101 characters long
- **THEN** the response SHALL be 422 `VALIDATION_FAILED`

#### Scenario: Code unique per store, case-insensitive
- **WHEN** store `S01` has terminal `C01` and the request posts `c01` to the same store
- **THEN** the response SHALL be 409 `TERMINAL_CODE_CONFLICT`

#### Scenario: Same code in another store or tenant
- **WHEN** store `S02` of `T-A` and store `S01` of `T-B` each create `C01`
- **THEN** both SHALL answer 201

#### Scenario: Store of another tenant
- **WHEN** `T-A` posts to the id of a store of `T-B`
- **THEN** the response SHALL be 404 identical to an unknown store id

#### Scenario: Closed store
- **WHEN** the store is `closed`
- **THEN** the response SHALL be 409 `STORE_CLOSED` and no terminal SHALL be created

### Requirement: Immutable identity and store binding
The unit SHALL never change `tenant_id`, `terminal_id` or `store_id` of a terminal, in the service and in the database.

#### Scenario: Database trigger
- **WHEN** an update statement changes `store_id` of a terminal
- **THEN** the database SHALL refuse it

#### Scenario: No move between stores
- **WHEN** a change request contains `store_id`
- **THEN** the response SHALL be 422 `UNKNOWN_FIELD`

#### Scenario: Identifier is never reused
- **WHEN** a terminal is retired and another is created with the same code
- **THEN** the response SHALL be 409 `TERMINAL_CODE_CONFLICT` and the retired id SHALL still exist

### Requirement: Terminal states
A terminal SHALL be in one of `pending_enrolment`, `enrolled` and `retired`, with `retired` terminal, and
`version` SHALL increase by 1 for every accepted change of code, name or status.

#### Scenario: Enrolment changes the state
- **WHEN** a terminal at version 1 is enrolled
- **THEN** its `status` SHALL be `enrolled` and its `version` 2

#### Scenario: Rename
- **WHEN** a `tenant_admin` renames `C01` to `Lane 1 (front)` with `expected_version` 1
- **THEN** the response SHALL be 200 with version 2

#### Scenario: Stale version
- **WHEN** the rename is repeated with `expected_version` 1
- **THEN** the response SHALL be 409 `VERSION_CONFLICT`

#### Scenario: No-op change
- **WHEN** the name is set to its current value
- **THEN** the response SHALL be 200, the version SHALL not change and no event SHALL be written

#### Scenario: Retire
- **WHEN** a terminal is retired
- **THEN** its status SHALL be `retired`, `retired_at` SHALL be set, it SHALL remain readable, its code SHALL stay reserved, and a second retire SHALL answer 409

#### Scenario: Retired terminal cannot change
- **WHEN** a rename is sent for a retired terminal
- **THEN** the response SHALL be 409 `TERMINAL_RETIRED`

### Requirement: Terminal limit from the entitlements
The unit SHALL refuse to create a terminal when the number of non-retired terminals of the tenant equals
`max_terminals` from the K1 snapshot, SHALL serialise the check per tenant, and SHALL never block reads or
a terminal that is already enrolled.

#### Scenario: Limit reached
- **WHEN** `T-A` has `max_terminals` 24 and 24 non-retired terminals and posts another
- **THEN** the response SHALL be 409 `TERMINAL_LIMIT_REACHED`, no terminal and no event SHALL be written

#### Scenario: Retirement frees a place
- **WHEN** one of the 24 is retired and a new terminal is posted
- **THEN** the response SHALL be 201

#### Scenario: Raised limit
- **WHEN** a K1 event raises `max_terminals` to 30
- **THEN** a creation SHALL be accepted until 30

#### Scenario: Limit lowered below the count
- **WHEN** `max_terminals` is lowered to 20 with 24 terminals
- **THEN** no terminal SHALL be changed or retired, creation SHALL be refused, and reads SHALL still answer 200

#### Scenario: Limit per tenant
- **WHEN** `T-A` is at its limit
- **THEN** `T-B` SHALL still be able to create terminals within its own limit

#### Scenario: Concurrent creations
- **WHEN** `T-A` has 22 terminals with a limit of 24 and 5 creations run in parallel
- **THEN** exactly 2 SHALL answer 201 and 3 SHALL answer 409 `TERMINAL_LIMIT_REACHED`, and 24 non-retired terminals SHALL exist

#### Scenario: Limit not yet known
- **WHEN** the snapshot of the tenant has no `max_terminals`
- **THEN** the response SHALL be 409 `TENANT_NOT_PROVISIONED` and no terminal SHALL be created

#### Scenario: Suspended tenant
- **WHEN** the tenant is `suspended`
- **THEN** create, change, reissue and retire SHALL answer 403 `TENANT_SUSPENDED` and reads SHALL answer 200

#### Scenario: K1 consumer carries the limit
- **WHEN** a `tenant-entitlements-changed` event carries `max_terminals` 30
- **THEN** `tenant_ref.max_terminals` SHALL be 30, and a duplicate or stale event SHALL leave it unchanged

### Requirement: Read API
The unit SHALL offer `GET /v1/stores/{storeId}/terminals` and `GET /v1/terminals/{terminalId}` to tenant
users, never returning a PIN, a hash or a credential.

#### Scenario: List a store's terminals
- **WHEN** store `S01` has terminals `C01` to `C03` and a user of `T-A` lists them
- **THEN** the response SHALL be 200 with the three terminals ordered by code, each with status, version, `has_valid_pin` and `pin_expires_at`

#### Scenario: Filter by status
- **WHEN** the list is filtered with `status=enrolled`
- **THEN** only enrolled terminals SHALL be returned

#### Scenario: Another tenant's terminal
- **WHEN** a user of `T-A` reads a terminal id of `T-B`
- **THEN** the response SHALL be 404 identical to an unknown id

#### Scenario: No secret in any read
- **WHEN** any read response is scanned
- **THEN** it SHALL contain no PIN, no hash, no public key and no credential

#### Scenario: Service read of full state
- **WHEN** a service caller reads `GET /k3/tenants/{T-A}/terminals`
- **THEN** it SHALL receive all terminals of `T-A` in every state with the last event sequence, and a wrong service key SHALL answer 401
