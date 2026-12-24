# store-read-api Specification

## Purpose
TBD - created by archiving change pos-tenant-admin-store-registry. Update Purpose after archive.
## Requirements
### Requirement: List and read stores of the token's tenant
The unit SHALL serve `GET /v1/stores` and `GET /v1/stores/{storeId}` to authenticated users of the
tenant, with cursor pagination ordered by code, an optional `status` filter, and the tenant taken only
from the token.

#### Scenario: List
- **WHEN** `T-A` has stores `S01` (active), `S02` (closed), `S03` (active) and a user lists them
- **THEN** the response SHALL contain 3 stores in code order, each with `store_id`, `code`, `name`, `country_code`, `status`, `version`

#### Scenario: Status filter
- **WHEN** the user lists with `status=active`
- **THEN** the response SHALL contain `S01` and `S03` only

#### Scenario: Pagination
- **WHEN** 120 stores exist and the page size is 100
- **THEN** the first page SHALL have 100 items and a cursor and the second page SHALL have 20

#### Scenario: Other tenant's store
- **WHEN** a user of `T-A` reads a store id that belongs to `T-B`
- **THEN** the response SHALL be 404 `STORE_NOT_FOUND`, identical to an unknown id

#### Scenario: Tenant in query is ignored
- **WHEN** a list request carries `?tenant_id=` of `T-B`
- **THEN** the response SHALL contain only stores of `T-A`

### Requirement: Full state read for consuming units
The unit SHALL serve `GET /k3/tenants/{tenantId}/stores` to authenticated service callers, returning all
stores of the tenant in every state with `last_event_seq`, so that the master and the POS can start or
recover without the event history.

#### Scenario: Full state
- **WHEN** a service caller reads `T-A` with 2 active and 1 closed store and 5 events
- **THEN** the response SHALL contain 3 stores and `last_event_seq` 5

#### Scenario: Unknown tenant
- **WHEN** the tenant id has no snapshot
- **THEN** the response SHALL be 404 `TENANT_NOT_FOUND`

#### Scenario: Wrong credentials
- **WHEN** the service key is missing or wrong
- **THEN** the response SHALL be 401

### Requirement: Response and error format
The unit SHALL answer success with `{ data, message }` and errors with `{ message, code }`, SHALL never
echo another tenant's data in an error, and SHALL carry `X-Correlation-Id` into logs and audit only when the value matches `^[A-Za-z0-9._:-]{1,64}$`;
any other value (empty, longer than 64 characters, or with other characters such as spaces, quotes or line breaks)
SHALL be replaced by a newly generated id, and the received value SHALL NOT reach audit, logs or the response.

#### Scenario: Error body
- **WHEN** a request is refused with `STORE_LIMIT_REACHED`
- **THEN** the body SHALL contain `code` `STORE_LIMIT_REACHED` and a `message`, and SHALL contain no store id of another tenant

#### Scenario: Correlation id
- **WHEN** a request carries `X-Correlation-Id` `c-1` and creates a store
- **THEN** the audit record SHALL carry `c-1`

#### Scenario: Empty correlation id
- **WHEN** a valid write carries an empty `X-Correlation-Id`
- **THEN** the response SHALL be the normal success (not 500), and the audit record and the response header SHALL carry a generated id

#### Scenario: Overlong correlation id
- **WHEN** a request carries an `X-Correlation-Id` of 65 characters
- **THEN** a generated id SHALL be used in the audit record and the response header, and the received value SHALL appear nowhere

#### Scenario: Correlation id with unsafe characters
- **WHEN** a request carries an `X-Correlation-Id` containing a line break, a quote or a space
- **THEN** a generated id SHALL be used in audit, logs and the response header

#### Scenario: Valid correlation id is echoed
- **WHEN** a request carries `X-Correlation-Id` `c-1` or a 64-character id made of allowed characters
- **THEN** that exact value SHALL be used in audit and returned in the response header

