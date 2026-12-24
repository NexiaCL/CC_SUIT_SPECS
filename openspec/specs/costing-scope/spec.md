# costing-scope Specification

## Purpose
TBD - created by archiving change pos-master-costs. Update Purpose after archive.
## Requirements
### Requirement: Costing scope is a tenant setting (OQ-D4-5, CR-11)
Each tenant SHALL have a costing scope of `STORE` or `TENANT`. The default SHALL be `STORE`. The
scope SHALL decide the key of `cost_record` and `cost_event`: for `STORE` the `cost_scope_id` is a
`store_ref` of the tenant, for `TENANT` it is the tenant id.

#### Scenario: Default scope
- **WHEN** a tenant has not set a costing scope
- **THEN** the effective scope SHALL be `STORE`

#### Scenario: Store scope keeps one record per store
- **WHEN** the scope is `STORE` and manual costs are recorded for variant V in stores S-A and S-B
- **THEN** two `cost_record` rows SHALL exist for V, one per store

#### Scenario: Tenant scope keeps one record per tenant
- **WHEN** the scope is `TENANT` and manual costs are recorded for variant V
- **THEN** one `cost_record` SHALL exist for V with `cost_scope_id` equal to the tenant id

#### Scenario: Event scope must match the setting
- **WHEN** the tenant scope is `STORE` and a cost event names scope type `TENANT`
- **THEN** the master SHALL reject it with a validation error

### Requirement: Changing the scope after costs exist needs a migration (CR-11)
The master SHALL allow a change of the costing scope only while the tenant has no `cost_record`. After
that it SHALL reject the change and state that a migration of the cost records is required. The
migration tool is not part of Phase 1 (assumption, open question OQ-C1).

#### Scenario: Change before any cost exists
- **WHEN** a tenant with no cost records changes the scope from `STORE` to `TENANT`
- **THEN** the master SHALL accept it and SHALL write an audit entry with before `STORE` and after `TENANT`

#### Scenario: Change after costs exist
- **WHEN** a tenant with at least one cost record changes the scope
- **THEN** the master SHALL reject it with an error naming the migration requirement and the setting SHALL be unchanged

#### Scenario: Setting is tenant-isolated
- **WHEN** tenant A changes its scope
- **THEN** the scope of tenant B SHALL be unchanged and tenant A SHALL NOT be able to read the setting of B

