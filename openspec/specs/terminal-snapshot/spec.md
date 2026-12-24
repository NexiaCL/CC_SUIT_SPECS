# terminal-snapshot Specification

## Purpose
TBD - created by archiving change pos-master-terminal-feed. Update Purpose after archive.
## Requirements
### Requirement: Full snapshot per store
The master SHALL serve a full snapshot of the terminal-visible data for one store of the caller's
tenant. The snapshot SHALL be labelled with the greatest `seq` of the tenant at the moment it was
opened. The snapshot SHALL be consistent: every page SHALL come from one read snapshot.

#### Scenario: Empty client receives a labelled snapshot
- **WHEN** an empty client with a valid token for store S-B of tenant T requests a snapshot while the greatest `seq` is 120
- **THEN** the response SHALL be labelled `seq` 120 and SHALL contain the entities of the store

#### Scenario: Change during the download
- **WHEN** seq 121 is committed while the client is fetching page 2 of a snapshot labelled 120
- **THEN** no page SHALL contain data of seq 121 that is not also deliverable by the delta after 120, and the delta after 120 SHALL include entry 121

#### Scenario: Store comes from the token
- **WHEN** the path store differs from the store claim of the token
- **THEN** the master SHALL reject the request with an authorization error

### Requirement: Snapshot content is scoped to the store
The snapshot SHALL contain tenant-wide entities (units of measure, categories, tax data, country
profile current and next version, customer segments, store ref of the store), products, variants and
presentations sellable in the store (via `variant_store_setting` and `can_sell`) plus retired rows needed to resolve returns within the retention period, all active barcodes and recently retired barcodes with scale patterns and prefix rules, only the price lists that apply to the store, its terminals, the tenant and the segments in use, and price entries and overrides in force now or starting within the price horizon.

#### Scenario: Store receives only its price lists
- **WHEN** tenant T has a list assigned to store S-A, a list assigned to store S-B and a tenant default list, and store S-B requests a snapshot
- **THEN** the snapshot SHALL contain the S-B list and the tenant default list and SHALL NOT contain the S-A list

#### Scenario: Future-dated price is included
- **WHEN** a price version starts 3 days from now and the price horizon is 7 days
- **THEN** the snapshot SHALL include that version

#### Scenario: Price beyond the horizon is excluded
- **WHEN** a price version starts 30 days from now and the horizon is 7 days
- **THEN** the snapshot SHALL NOT include it

#### Scenario: Old replaced price versions are excluded
- **WHEN** a price version was replaced by a later one that is already in force
- **THEN** the replaced version SHALL NOT be in the snapshot

#### Scenario: Retired presentation stays for returns
- **WHEN** a presentation retired 10 days ago was sold in the store
- **THEN** the snapshot SHALL include it with status retired

#### Scenario: Item not sold in the store
- **WHEN** a variant has `variant_store_setting` excluding store S-B
- **THEN** the snapshot for S-B SHALL NOT include that variant

#### Scenario: Attribute visibility
- **WHEN** attribute definitions exist with `pos_visible` true and false
- **THEN** only the true ones SHALL be in the snapshot

### Requirement: No cost, supplier or audit data in a snapshot (C6)
No snapshot page SHALL contain a cost record, cost event, supplier reference, variant supplier,
audit entry, external reference or feed entry, nor any attribute that carries cost or purchase price.

#### Scenario: Snapshot of a tenant with costs
- **WHEN** a tenant has cost records, cost events, supplier links with last purchase prices and audit entries, and a snapshot is requested
- **THEN** the set of entity types in the snapshot SHALL be a subset of the allowlist
- **AND** no record in any page SHALL contain a property named like cost, supplier, purchase price or audit
- **AND** the page bodies SHALL validate against the closed K4 schema

#### Scenario: Presentation payload has no purchase data
- **WHEN** a presentation with `can_buy` true and a linked supplier is serialized
- **THEN** its payload SHALL carry only the fields of the K4 presentation schema

### Requirement: Paged snapshot with a content hash
The snapshot SHALL be served in pages. Each page SHALL carry a content hash of its canonical body, a
page number, the label `seq` and a continuation token bound to the tenant, store and label. Parents
SHALL precede children across and within pages.

#### Scenario: Hash present and deterministic
- **WHEN** the same snapshot page is requested twice with no change in between
- **THEN** both responses SHALL carry the same `contentHash`

#### Scenario: Hash changes with content
- **WHEN** one field of one record in a page changes
- **THEN** the `contentHash` of that page SHALL differ

#### Scenario: Continuation token of another store
- **WHEN** a continuation token issued for store S-A is used with a token for store S-B
- **THEN** the master SHALL reject it

#### Scenario: Continuation token of another tenant
- **WHEN** a continuation token of tenant A is used with a token of tenant B
- **THEN** the master SHALL reject it and reveal nothing about tenant A

### Requirement: Presentation and barcode arrive together
A page SHALL contain a presentation and its barcodes so that a client applying the page in one local transaction never holds a barcode without its presentation.

#### Scenario: Dependent rows share a page
- **WHEN** a presentation has 2 barcodes and the page size would otherwise split them
- **THEN** the presentation and both barcodes SHALL be in the same page

### Requirement: Tenant isolation of the snapshot
A snapshot SHALL contain rows of the caller's tenant only.

#### Scenario: Two tenants with the same codes
- **WHEN** tenants A and B both have a product with code "MANT-001" and A requests a snapshot
- **THEN** the snapshot SHALL contain only the product of A

