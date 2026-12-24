# audit-query Specification

## Purpose
TBD - created by archiving change pos-master-audit. Update Purpose after archive.
## Requirements
### Requirement: Tenant-scoped audit query
The master SHALL offer a read-only query of audit entries for the caller's tenant. The tenant SHALL
come from the token only and SHALL NOT be accepted as a parameter. Filters SHALL be `entityType`,
`entityId`, `actorId`, `action`, `from`, `to` and `correlationId`. Results SHALL be ordered by
`occurred_at` then `id` and paged by cursor with a maximum page size of 200.

#### Scenario: Entity history
- **WHEN** a user with the audit read permission queries `entityType` price entry and the id of presentation P
- **THEN** the response SHALL list the entries of that entity in time order

#### Scenario: Cross-tenant query returns nothing (isolation)
- **WHEN** a user of tenant A queries with the entity id of a row that exists only in tenant B
- **THEN** the response SHALL contain no entry and SHALL NOT differ from a query for an id that exists nowhere

#### Scenario: Tenant parameter ignored
- **WHEN** a request carries a `tenantId` query parameter naming tenant B
- **THEN** the master SHALL reject the parameter as unknown and SHALL still scope by the token tenant

#### Scenario: Filter by actor and time
- **WHEN** a user queries `actorId` U and a time range
- **THEN** only entries of U inside the range SHALL be returned

#### Scenario: Filter by correlation id
- **WHEN** a query uses `correlationId` "B-001"
- **THEN** every entry written by that import batch SHALL be returned and no other

#### Scenario: Paging
- **WHEN** 450 entries match and the page size is 200
- **THEN** three pages SHALL be returned in order with no repeated and no missing entry, and the last page SHALL carry no next cursor

#### Scenario: Page size above the limit
- **WHEN** a request asks for page size 500
- **THEN** the master SHALL reject it with a validation error or cap it at 200, and the choice SHALL be documented in the API description

### Requirement: Read permission
Only callers holding the audit read permission SHALL query audit entries.

#### Scenario: Caller without the permission
- **WHEN** a user without the audit read permission calls the query
- **THEN** the master SHALL respond with an authorization error and no entry

#### Scenario: Suspended or missing token
- **WHEN** the token is missing or invalid
- **THEN** the master SHALL respond 401 and no entry

### Requirement: Query is read-only
The query surface SHALL perform no write.

#### Scenario: Query writes nothing
- **WHEN** any query runs
- **THEN** the number of rows in `audit_log` SHALL be unchanged

