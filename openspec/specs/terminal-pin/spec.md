# terminal-pin Specification

## Purpose
TBD - created by archiving change pos-tenant-admin-terminal-registry. Update Purpose after archive.
## Requirements
### Requirement: Lookup table isolation does not depend on callers
`terminal_pin_lookup` SHALL have forced row-level security. The application role SHALL reach only rows of the tenant of
its transaction, and the enrolment role SHALL only read.

#### Scenario: Tenant cannot delete another tenant's lookup row
- **WHEN** a session of tenant `T-A` runs `DELETE FROM terminal_pin_lookup WHERE terminal_id = <terminal of T-B>`
- **THEN** zero rows SHALL be deleted and the row of `T-B` SHALL remain

#### Scenario: Tenant cannot plant a row for another tenant
- **WHEN** a session of tenant `T-A` inserts a lookup row with `target_tenant_id` of `T-B`
- **THEN** the insert SHALL fail with a row-level security error

#### Scenario: Enrolment role reads all rows and writes none
- **WHEN** `tadmin_enrol` selects by `pin_hash` without a tenant value and then tries to insert or delete
- **THEN** the select SHALL return the row and the writes SHALL be refused

