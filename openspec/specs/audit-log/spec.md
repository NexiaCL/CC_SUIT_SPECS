# audit-log Specification

## Purpose
TBD - created by archiving change pos-master-audit. Update Purpose after archive.
## Requirements
### Requirement: Append-only audit store
The master SHALL keep an `audit_log` table that accepts inserts and reads only. The database SHALL
reject UPDATE, DELETE and TRUNCATE of audit rows for every role the application uses and for the
table owner through a trigger. The API SHALL expose no route that edits or removes an entry.

#### Scenario: Edit of an audit entry fails
- **WHEN** a statement updates any column of an existing `audit_log` row
- **THEN** the database SHALL reject it with an error and the row SHALL be unchanged

#### Scenario: Delete of an audit entry fails
- **WHEN** a statement deletes an existing `audit_log` row
- **THEN** the database SHALL reject it with an error and the row SHALL remain

#### Scenario: Application role has no write privileges beyond insert
- **WHEN** the privileges of the application role on `audit_log` are inspected
- **THEN** it SHALL hold INSERT and SELECT only

#### Scenario: No edit or delete route
- **WHEN** the API description is inspected
- **THEN** it SHALL contain no PUT, PATCH or DELETE route for audit entries

### Requirement: Entry content
Each entry SHALL carry `tenant_id`, `id`, `occurred_at` (server time), `actor_type`, `actor_id`,
`action`, `entity_type`, `entity_id`, `before_state`, `after_state`, `reason`, `correlation_id` and
`source`. `actor_type` SHALL be one of USER, SERVICE, ADAPTER, SYSTEM. `source` SHALL be one of UI, API,
ADAPTER, IMPORT, SYSTEM. Decimals in `before_state` and `after_state` SHALL be strings.

#### Scenario: Price change writes one entry
- **WHEN** user U of tenant T changes the price of presentation P from 1,590 to 1,690 through the UI with reason "supplier increase"
- **THEN** exactly one entry SHALL exist with actor U, tenant T, action `price.version.add`, before price "1590", after price "1690", reason "supplier increase", source UI and a non-empty correlation id

#### Scenario: Server time is used
- **WHEN** a client sends an `occurred_at` value in the request
- **THEN** the entry SHALL carry the database time and SHALL ignore the client value

#### Scenario: Invalid actor type
- **WHEN** an entry is submitted with `actor_type` "ROBOT"
- **THEN** the port SHALL reject it and nothing SHALL be written

#### Scenario: Decimal values travel as strings
- **WHEN** a cost change of 5,353.846154 is audited
- **THEN** the stored after state SHALL hold the string "5353.846154" and SHALL NOT hold a binary floating point number

### Requirement: Written in the same transaction as the change
The audit port SHALL write the entry in the transaction of the audited change, so an entry exists if
and only if the change committed.

#### Scenario: Rolled back change leaves no entry
- **WHEN** a price change is audited and the surrounding transaction then rolls back
- **THEN** no audit entry for it SHALL exist

#### Scenario: Audit failure blocks the change
- **WHEN** the audit insert fails during a price change
- **THEN** the price change SHALL NOT be committed

### Requirement: Reason rules (B14)
The port SHALL require a non-empty `reason` for these actions: price version, price override, cost
events of type MANUAL, IMPORT and CORRECTION, barcode reassignment or reuse, retire and replace of a
presentation, and any lock change. For other actions the reason SHALL be optional.

#### Scenario: Missing reason on a price override
- **WHEN** a `price.override.add` entry is submitted with no reason
- **THEN** the port SHALL reject it and the audited change SHALL NOT be committed

#### Scenario: Missing reason on a barcode reassignment
- **WHEN** a `barcode.reassign` entry is submitted with an empty reason
- **THEN** the port SHALL reject it

#### Scenario: Reason optional for a product name change
- **WHEN** a `catalogue.product.update` entry is submitted with no reason
- **THEN** the port SHALL accept it

### Requirement: Coverage of change categories
The audit catalogue SHALL define action codes for catalogue, price, cost, barcode and configuration
changes. A conformance test SHALL fail when an operation registered as audited has no catalogue entry.

#### Scenario: Cost change by import records its source
- **WHEN** a cost change is made by an import with batch reference "B-001"
- **THEN** the entry SHALL have action `cost.event.IMPORT`, actor type ADAPTER, source IMPORT and `correlation_id` "B-001"

#### Scenario: Barcode retire is audited
- **WHEN** a barcode is retired with reason "label reprint"
- **THEN** one entry with action `barcode.retire` SHALL exist

#### Scenario: Configuration change is audited
- **WHEN** a tenant setting changes from `STORE` to `TENANT`
- **THEN** one entry with before `STORE` and after `TENANT` SHALL exist

#### Scenario: Unregistered audited operation
- **WHEN** an operation is registered as audited with an action code absent from the catalogue
- **THEN** the conformance test SHALL fail

### Requirement: Adapter and system writes
An import or adapter SHALL write entries with actor type ADAPTER and the batch reference. Jobs inside
the master SHALL write entries with actor type SYSTEM.

#### Scenario: System job entry
- **WHEN** a scheduled job retires an expired price override
- **THEN** the entry SHALL have actor type SYSTEM and source SYSTEM

### Requirement: Audit data stays off terminals (C6)
`audit_log` SHALL be flagged not terminal-visible. No audit row SHALL appear in a terminal snapshot or delta, and an audit write SHALL NOT append to the change feed.

#### Scenario: Registry flag
- **WHEN** the terminal-visibility registry is read
- **THEN** `audit_log` SHALL be flagged not terminal-visible

#### Scenario: Audit write adds no feed entry
- **WHEN** an audit entry is written
- **THEN** the change feed of the tenant SHALL contain no entry of entity type `audit_log`

### Requirement: Tenant isolation of the audit store
`audit_log` SHALL carry `tenant_id` as the first column of its key and indexes and SHALL have forced
row-level security.

#### Scenario: Cross-tenant read through the database
- **WHEN** a session of tenant A selects from `audit_log`
- **THEN** it SHALL see no row of tenant B

#### Scenario: No tenant setting
- **WHEN** a query runs on the pool with no tenant setting
- **THEN** it SHALL return zero rows

#### Scenario: Cannot write for another tenant
- **WHEN** a session of tenant A inserts an entry with the tenant id of B
- **THEN** the row-level policy SHALL reject it

