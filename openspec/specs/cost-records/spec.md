# cost-records Specification

## Purpose
TBD - created by archiving change pos-master-costs. Update Purpose after archive.
## Requirements
### Requirement: Cost record per variant and costing scope
The master SHALL hold one `cost_record` per tenant, variant and costing scope (`cost_scope_type`,
`cost_scope_id`), carrying `currency_code`, `last_cost_per_base`, `last_cost_at`,
`average_cost_per_base`, `average_cost_at` and `cost_method`. The record SHALL hold no quantity on
hand. `cost_method` SHALL default to `WEIGHTED_AVERAGE`, and only `WEIGHTED_AVERAGE` and `LAST` SHALL
be accepted in Phase 1.

#### Scenario: Cost record created by a manual event
- **WHEN** a user with the cost write permission records a `MANUAL` event for variant V in scope store S-B with unit cost 5,600.000000 and reason "opening cost"
- **THEN** one `cost_record` for (V, STORE, S-B) SHALL exist with `last_cost_per_base` 5,600.000000 and `cost_method` `WEIGHTED_AVERAGE`
- **AND** the record SHALL contain no quantity-on-hand column

#### Scenario: Unsupported cost method
- **WHEN** a cost record is saved with `cost_method` `FIFO` or `STANDARD`
- **THEN** the master SHALL reject the request with a validation error stating that the method is not available in Phase 1

#### Scenario: Scope id must be a store of the tenant
- **WHEN** a cost event names scope type `STORE` and a store id that does not exist in the tenant's `store_ref`
- **THEN** the master SHALL reject it and SHALL write no cost row

### Requirement: Cost events are append-only
The master SHALL store every cost change as a `cost_event` row with `event_type`, `quantity_base`,
`unit_cost_per_base`, `on_hand_before_base`, `average_before`, `average_after`, `last_after`,
`occurred_at`, `created_by` and `row_version`. Phase 1 SHALL write only `MANUAL`, `IMPORT` and
`CORRECTION` events. The store SHALL reject UPDATE and DELETE of a `cost_event`.

#### Scenario: Update of a cost event is rejected
- **WHEN** a statement updates any column of an existing `cost_event` row
- **THEN** the database SHALL reject it with an error and the row SHALL be unchanged

#### Scenario: Delete of a cost event is rejected
- **WHEN** a statement deletes an existing `cost_event` row
- **THEN** the database SHALL reject it with an error and the row SHALL remain

#### Scenario: RECEIPT is reserved
- **WHEN** a client submits an event with `event_type` `RECEIPT` through the Phase 1 API
- **THEN** the master SHALL reject it with an error stating that `RECEIPT` is reserved for the inventory module

### Requirement: Manual and import events need a permission and a reason (CR-7)
`MANUAL`, `IMPORT` and `CORRECTION` events SHALL set values directly. The master SHALL require the
cost write permission and a non-empty reason, and SHALL write one audit entry for each accepted
event, carrying actor, tenant, before and after state, reason, source and correlation id.

#### Scenario: Manual cost without permission
- **WHEN** a user without the cost write permission records a `MANUAL` event
- **THEN** the master SHALL reject it with an authorization error and SHALL write no `cost_event` and no audit entry

#### Scenario: Manual cost without reason
- **WHEN** a user with the permission records a `MANUAL` event with an empty reason
- **THEN** the master SHALL reject it with a validation error naming the reason field

#### Scenario: Every manual change writes an audit entry
- **WHEN** an accepted `MANUAL` event changes the last cost of variant V from 5,200.000000 to 5,600.000000
- **THEN** exactly one audit entry SHALL be written with action `cost.event.MANUAL`, before state 5,200.000000, after state 5,600.000000, the actor, the tenant, the reason and the correlation id

#### Scenario: Import event records its source
- **WHEN** an `IMPORT` event is accepted from a service actor with batch reference "B-001"
- **THEN** the audit entry SHALL carry source `IMPORT` and actor type `ADAPTER` and the `document_ref` of the event SHALL be "B-001"

### Requirement: Corrections replace an earlier effect with a new row (CR-7)
A `CORRECTION` event SHALL reference the earlier event it replaces and SHALL create a new
`cost_event` row. The earlier row SHALL NOT be edited.

#### Scenario: Correct a wrong manual cost
- **WHEN** a `CORRECTION` event referencing a `MANUAL` event of 56,000.000000 supplies the right value 5,600.000000 with a reason
- **THEN** a new `cost_event` row SHALL exist, the original row SHALL be byte-identical to before, and `cost_record.last_cost_per_base` SHALL be 5,600.000000

#### Scenario: Correction of an event of another tenant
- **WHEN** a user of tenant A submits a `CORRECTION` referencing an event id that belongs to tenant B
- **THEN** the master SHALL respond as if the event does not exist

### Requirement: Cost values are not negative (V12)
Cost values SHALL be 0 or more. A negative cost SHALL be rejected on every write path.

#### Scenario: Negative cost rejected
- **WHEN** a `MANUAL` event carries `unit_cost_per_base` -1.000000
- **THEN** the master SHALL reject it with a validation error and SHALL write no row

#### Scenario: Zero cost accepted
- **WHEN** a `MANUAL` event carries `unit_cost_per_base` 0.000000 with a reason
- **THEN** the master SHALL accept it

### Requirement: Sale prices and costs are independent (CR-8)
A change to a sale price SHALL NOT change any cost value, and a change to a cost SHALL NOT change any sale price.

#### Scenario: Price change leaves cost unchanged
- **WHEN** a price entry of a presentation changes
- **THEN** no `cost_record` or `cost_event` row SHALL be written or changed

### Requirement: Cost data never reaches terminals (C6, CR-10)
`cost_record` and `cost_event` SHALL be flagged not terminal-visible. A cost write SHALL NOT append an entry to the terminal change feed. No terminal snapshot or delta SHALL contain a cost row.

#### Scenario: Cost write adds no feed entry
- **WHEN** a cost event is accepted for tenant T
- **THEN** the per-tenant change feed of T SHALL contain no new entry for entity types `cost_record` or `cost_event`

#### Scenario: Registry flags cost entities
- **WHEN** the terminal-visibility registry is read
- **THEN** `cost_record`, `cost_event`, `supplier_ref` and `variant_supplier` SHALL be flagged not terminal-visible

### Requirement: Tenant isolation of cost data
Every cost table SHALL carry `tenant_id` as the first column of its key, SHALL have forced row-level security on the tenant, and SHALL use composite foreign keys that include `tenant_id`.

#### Scenario: Cross-tenant read
- **WHEN** a user of tenant A reads the cost records of a variant id that belongs to tenant B
- **THEN** the master SHALL return no row and SHALL NOT reveal that the variant exists

#### Scenario: Cross-tenant reference
- **WHEN** an insert into `cost_event` names a variant of another tenant
- **THEN** the composite foreign key SHALL reject it

#### Scenario: Missing tenant context
- **WHEN** a query runs on the pool with no tenant setting
- **THEN** it SHALL return zero rows from every cost table

