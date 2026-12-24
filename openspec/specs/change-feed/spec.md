# change-feed Specification

## Purpose
TBD - created by archiving change pos-master-terminal-feed. Update Purpose after archive.
## Requirements
### Requirement: Per-tenant monotonic sequence
Each committed change to a terminal-visible entity SHALL append one `change_feed` entry whose `seq`
is the next value of a per-tenant counter, assigned inside the publishing transaction. `seq` SHALL be
strictly increasing per tenant in commit order and SHALL equal the `row_version` of the changed row.
Two tenants SHALL have independent counters.

#### Scenario: Consecutive changes get increasing seq
- **WHEN** tenant T, whose greatest `seq` is 120, commits three changes to three presentations
- **THEN** the feed SHALL hold entries with `seq` 121, 122 and 123, and each changed row SHALL have `row_version` equal to its `seq`

#### Scenario: Rolled back transaction leaves no gap
- **WHEN** a transaction that published `seq` 124 rolls back and another transaction then commits
- **THEN** the new entry SHALL have `seq` 124 and no entry SHALL have been recorded for the rolled back one

#### Scenario: Concurrent publishers in one tenant
- **WHEN** two transactions of tenant T publish at the same time
- **THEN** their `seq` values SHALL be distinct and their order SHALL equal their commit order

#### Scenario: Counters are independent per tenant
- **WHEN** tenant A is at `seq` 120 and tenant B commits its first change
- **THEN** the entry of B SHALL have `seq` 1 and the counter of A SHALL be unchanged

### Requirement: Feed entry content
An entry SHALL carry `tenant_id`, `seq`, `entity_type`, `entity_id`, `operation` (`UPSERT` or
`RETIRE`), `scope_store_id` (nullable), `commit_id` and `committed_at`. An entry SHALL be written in
the same transaction as the change it describes.

#### Scenario: Entry written with the change
- **WHEN** a presentation is created
- **THEN** one entry with entity type presentation and operation `UPSERT` SHALL exist if and only if the creation committed

#### Scenario: Store-scoped change
- **WHEN** a price list assignment for store S-B is created
- **THEN** its entry SHALL carry `scope_store_id` S-B

#### Scenario: Tenant-wide change
- **WHEN** a product name changes
- **THEN** its entry SHALL carry no `scope_store_id`

#### Scenario: One transaction one commit id
- **WHEN** one transaction creates a presentation and its barcode
- **THEN** both entries SHALL share one `commit_id` and have consecutive `seq`

### Requirement: Tombstones
A retired row SHALL be published with operation `RETIRE`. The row SHALL stay in its table and SHALL
stay resolvable. No catalogue row SHALL be physically removed by the master.

#### Scenario: Retire a presentation
- **WHEN** a presentation is retired
- **THEN** an entry with operation `RETIRE` SHALL be appended and the presentation row SHALL remain with status retired

#### Scenario: Retired barcode stays resolvable
- **WHEN** a barcode is retired
- **THEN** its row SHALL remain, appear as a tombstone in the feed, and still be returned in snapshots within the retention period

### Requirement: Append-only feed with controlled retention
The application role SHALL NOT update or delete `change_feed` entries. A retention job using a
dedicated role SHALL delete entries older than the retention period, SHALL record `oldest_retained_seq`
per tenant, and SHALL NOT delete an entry newer than the oldest cursor reported by a heartbeat of that tenant.

#### Scenario: Application cannot edit the feed
- **WHEN** the application role updates or deletes a `change_feed` row
- **THEN** the database SHALL reject it

#### Scenario: Retention removes only old entries
- **WHEN** the retention job runs with a period of 90 days
- **THEN** entries older than 90 days SHALL be deleted, `oldest_retained_seq` SHALL equal the lowest remaining `seq`, and no catalogue row SHALL be deleted

#### Scenario: Retention respects a lagging terminal
- **WHEN** a terminal of tenant T reported cursor 40 in a heartbeat and entries 41 to 60 are older than the period
- **THEN** the job SHALL NOT delete entries above 40

### Requirement: Only terminal-visible entities are published (C6)
The master SHALL publish only entity types of the terminal-visible allowlist (products, variants,
presentations, units of measure, barcodes, scale patterns, prefix rules, categories, tax assignment,
tax categories, tax rates, country profile, price lists, price list assignments, price entries, price
overrides, customer segments, variant store settings, `pos_visible` attributes, store ref). Publishing
any other entity type SHALL fail.

#### Scenario: Cost entity cannot be published
- **WHEN** code asks the publisher to publish entity type `cost_event`, `cost_record`, `supplier_ref`, `variant_supplier`, `audit_log` or `external_ref`
- **THEN** the publisher SHALL reject it and write no entry

#### Scenario: Non-visible attribute
- **WHEN** an attribute definition with `pos_visible` false changes
- **THEN** no feed entry SHALL be written

#### Scenario: Conformance with the registry
- **WHEN** an entity is flagged terminal-visible in the registry but has no feed serializer, or the reverse
- **THEN** the conformance test SHALL fail

### Requirement: Tenant isolation of the feed
`change_feed`, the counter and `terminal_sync_status` SHALL carry `tenant_id` first in every key and SHALL have forced row-level security.

#### Scenario: Cross-tenant read
- **WHEN** a session of tenant A reads `change_feed`
- **THEN** it SHALL see no entry of tenant B

#### Scenario: No tenant setting
- **WHEN** a query runs with no tenant setting
- **THEN** it SHALL return zero rows

