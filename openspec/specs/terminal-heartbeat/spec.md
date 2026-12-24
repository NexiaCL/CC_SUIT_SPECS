# terminal-heartbeat Specification

## Purpose
TBD - created by archiving change pos-master-terminal-feed. Update Purpose after archive.
## Requirements
### Requirement: Report the version in use
A terminal, or its relay, SHALL be able to report its applied cursor and the schema version it uses.
The master SHALL store the latest report per terminal in `terminal_sync_status` with `tenant_id`,
`store_id`, `terminal_id`, `cursor`, `schema_version` and `reported_at`.

#### Scenario: First heartbeat
- **WHEN** terminal T-03 of store S-B reports cursor 123 and schema version 1
- **THEN** one `terminal_sync_status` row SHALL exist for it with those values

#### Scenario: Later heartbeat replaces the earlier
- **WHEN** the same terminal reports cursor 130
- **THEN** its row SHALL hold cursor 130 and there SHALL still be one row for the terminal

#### Scenario: Cursor never goes backwards
- **WHEN** a heartbeat reports a cursor lower than the stored one
- **THEN** the master SHALL keep the higher stored cursor, record `reported_at`, and answer with the stored cursor

#### Scenario: Cursor above the head
- **WHEN** a heartbeat reports a cursor above the greatest `seq` of the tenant
- **THEN** the master SHALL reject it with a validation error

### Requirement: Heartbeat is scoped by token
The tenant and store SHALL come from the token. A heartbeat for a store other than the token store SHALL be rejected.

#### Scenario: Wrong store
- **WHEN** a token for store S-A reports for terminal of store S-B
- **THEN** the master SHALL respond with an authorization error and store nothing

#### Scenario: Cross-tenant isolation
- **WHEN** tenant A queries `terminal_sync_status`
- **THEN** it SHALL see no row of tenant B

### Requirement: Heartbeat feeds the compatibility and retention rules
The stored schema versions SHALL be available to the operator query that lists terminals still on a
version about to leave the window, and the stored cursors SHALL feed the retention rule of the change feed.

#### Scenario: Terminals on the old version
- **WHEN** the operator query is run while version 1 is inside its window and 2 terminals report version 1
- **THEN** it SHALL list those 2 terminals with store, version and last report time

#### Scenario: Lagging cursor protects entries
- **WHEN** one terminal reported cursor 40
- **THEN** the retention job SHALL NOT delete entries with `seq` above 40

### Requirement: Heartbeat carries no sale or cost data
The heartbeat body SHALL contain only identifiers, cursor, schema version and time.

#### Scenario: Extra properties rejected
- **WHEN** a heartbeat body contains any other property
- **THEN** the master SHALL reject it

