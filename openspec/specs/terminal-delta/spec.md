# terminal-delta Specification

## Purpose
TBD - created by archiving change pos-master-terminal-feed. Update Purpose after archive.
## Requirements
### Requirement: Delta since a cursor
The master SHALL serve all feed entries of the caller's tenant with `seq` greater than the cursor
where `scope_store_id` is empty or equals the caller's store, in `seq` order, each with the current
serialization of the entity and its `row_version`. The response SHALL carry `nextCursor`, `hasMore`
and a content hash.

#### Scenario: Delta after the snapshot
- **WHEN** a client holds a snapshot labelled 120 and entries 121, 122 and 123 are committed
- **THEN** a delta with cursor 120 SHALL return those three entries in order and `nextCursor` 123

#### Scenario: Cursor at head
- **WHEN** the cursor equals the greatest `seq`
- **THEN** the response SHALL be empty, `nextCursor` SHALL equal the cursor, and it SHALL carry a hash

#### Scenario: Scope filter
- **WHEN** entry 122 is scoped to store S-A and the caller is store S-B
- **THEN** entry 122 SHALL NOT be returned and the cursor SHALL still advance past it

#### Scenario: Paging of a delta
- **WHEN** 450 entries follow the cursor and the page size is 200
- **THEN** three pages SHALL be returned in order with no gap and no repeat

#### Scenario: Cursor of another tenant
- **WHEN** a cursor issued to tenant A is used with a token of tenant B
- **THEN** the master SHALL reject it

### Requirement: Tombstones in the delta
A retired row SHALL appear in the delta with operation `RETIRE` and its row content with status
retired, and SHALL stay resolvable by the terminal.

#### Scenario: Presentation retired
- **WHEN** a presentation is retired at seq 130
- **THEN** a delta from 129 SHALL contain it with operation `RETIRE` and status retired

### Requirement: Apply rule makes replay and reordering harmless
The contract SHALL define the apply rule: a terminal applies a record only if the incoming
`row_version` is greater than the one it holds. The mock terminal client in the test suite SHALL
implement the rule and the contract tests SHALL use it.

#### Scenario: Batch applied twice
- **WHEN** the mock client applies the same delta page twice
- **THEN** its final state SHALL equal the state after the first application

#### Scenario: Equal or lower row version is ignored
- **WHEN** the client holds a presentation at `row_version` 7 and receives versions 6, 7 and 8 in turn
- **THEN** versions 6 and 7 SHALL leave it unchanged and version 8 SHALL replace it

#### Scenario: Out-of-order delivery
- **WHEN** the mock client receives pages 2, 1, 3 of a delta instead of 1, 2, 3
- **THEN** its final state SHALL equal the state reached with the in-order delivery

#### Scenario: Snapshot then delta equals the master
- **WHEN** a client with an empty store applies a snapshot labelled 120 and then the delta after 120
- **THEN** the final row versions of every record SHALL equal those of the master for that store

### Requirement: Rejected page on hash mismatch
The client SHALL verify the content hash of each page. The mock client SHALL reject a page whose hash
does not match, SHALL NOT change its state or cursor for it, and SHALL retry the page up to a bound.

#### Scenario: Corrupted page
- **WHEN** a page body is altered in transit so its hash does not match
- **THEN** the mock client SHALL discard it, keep its cursor and state, and request the page again

#### Scenario: Retry bound
- **WHEN** a page fails verification on every retry up to the bound
- **THEN** the mock client SHALL stop with an error, and its state and cursor SHALL be unchanged

### Requirement: Cursor too old gives a snapshot
The master SHALL answer with a full snapshot response (mode `SNAPSHOT` with a reason) instead of a
delta if the cursor is lower than `oldest_retained_seq - 1` or higher than the greatest `seq` of the tenant.

#### Scenario: Cursor older than the oldest retained entry
- **WHEN** the oldest retained `seq` is 50 and a client sends cursor 30
- **THEN** the response SHALL be a snapshot labelled with the greatest `seq`, with reason `CURSOR_TOO_OLD`

#### Scenario: Cursor just before the oldest retained entry
- **WHEN** the oldest retained `seq` is 50 and the cursor is 49
- **THEN** the response SHALL be a delta starting at 50

#### Scenario: Cursor beyond the head
- **WHEN** the greatest `seq` is 120 and a client sends cursor 500
- **THEN** the response SHALL be a snapshot with reason `CURSOR_AHEAD`

### Requirement: Dependent rows in one batch
A delta page SHALL end only at a `commit_id` boundary so that rows committed together are applied together.

#### Scenario: Presentation and barcode in one page
- **WHEN** a presentation and its barcode were created in one transaction at seq 140 and 141 and the page size is 1
- **THEN** both entries SHALL be returned in the same page

#### Scenario: Mock client applies the page in one transaction
- **WHEN** the mock client applies the page and the barcode record fails validation
- **THEN** the presentation of that page SHALL NOT be applied either

### Requirement: Decimals as strings
Decimal values in a delta SHALL be strings (or integers of the minor scale where the schema says so) and SHALL NOT be JSON numbers with a fractional part.

#### Scenario: Presentation base quantity
- **WHEN** a presentation with base quantity 0.250 is served
- **THEN** the value SHALL be the string "0.250"

#### Scenario: Price amount
- **WHEN** a price of 1,590 CLP or 42.90 MXN is served
- **THEN** it SHALL be a string or a minor-scale integer as the schema defines, never a binary floating point number

### Requirement: No cost data in a delta (C6)
No delta page SHALL contain cost, supplier or audit data.

#### Scenario: Cost change produces no delta entry
- **WHEN** a manual cost event is recorded at a time when the greatest `seq` is 123
- **THEN** the greatest `seq` SHALL still be 123 and a delta from 122 SHALL contain no cost record

### Requirement: Cheap latest-seq query for change hints
The master SHALL answer, per store, the greatest `seq` visible to that store and its commit time, reading
committed rows only and returning no entity data, so that a change hint can be built from it.

#### Scenario: Latest seq for a store
- **WHEN** the feed holds entries up to 123, entry 122 is scoped to store S-A, entry 123 has no scope, and the caller asks for store S-B
- **THEN** the response SHALL be `latestSeq` 123 with the `committedAt` of entry 123, and nothing else

#### Scenario: Scope respected
- **WHEN** the greatest entry 130 is scoped to store S-A and the caller asks for store S-B whose greatest visible entry is 128
- **THEN** the response SHALL be `latestSeq` 128

#### Scenario: Hint carries only the new seq
- **WHEN** a hint is built from the response of the query for store S-B, tenant `T-A`, `latestSeq` 128
- **THEN** the hint SHALL contain exactly the tenant, the store, the `latestSeq` 128 and the sent time, and SHALL NOT contain any entity, price, row or entry content

#### Scenario: Response has no data fields
- **WHEN** the response body of the query is inspected
- **THEN** its only properties SHALL be `latestSeq` and `committedAt`, and a test SHALL fail if any other property is added

#### Scenario: Uncommitted change is not visible
- **WHEN** a publishing transaction has written entry 124 and not committed
- **THEN** the query SHALL answer 123, and after the commit it SHALL answer 124

#### Scenario: Does not wait for publishers
- **WHEN** a publishing transaction holds the tenant counter row
- **THEN** the query SHALL answer without waiting for it

#### Scenario: Empty feed
- **WHEN** the tenant has no feed entry
- **THEN** the response SHALL be `latestSeq` 0 and `committedAt` null

#### Scenario: Store of another tenant
- **WHEN** a token of tenant A asks for a store of tenant B, or a store token asks for another store
- **THEN** the master SHALL respond with an authorization error and reveal nothing

#### Scenario: Cheap
- **WHEN** the query plan is inspected on a feed of 100,000 entries
- **THEN** it SHALL use an index lookup on the tenant, scope and `seq`, and SHALL read no entity table

### Requirement: Commit time of a feed entry is queryable
The master SHALL answer the commit time of a given `seq` of a tenant, which for a price version equals the
commit time of the entry whose `seq` is the `row_version` of that price version, so that the start point
of the 20 second propagation measurement is available at the master.

#### Scenario: Commit time of a price version
- **WHEN** price entry version 121 was committed at 2026-12-03T10:00:00Z and a service caller asks the commit time of `seq` 121
- **THEN** the response SHALL be `seq` 121 and `committedAt` 2026-12-03T10:00:00Z

#### Scenario: Equals the stored commit time
- **WHEN** the response is compared with the `committed_at` of the `change_feed` row
- **THEN** they SHALL be equal

#### Scenario: Unknown or purged seq
- **WHEN** the `seq` was never assigned, or is older than the oldest retained entry
- **THEN** the response SHALL be 404 `SEQ_NOT_FOUND`

#### Scenario: Tenant scoping
- **WHEN** a service caller asks for tenant `T-A` and a `seq` that exists only in tenant `T-B`
- **THEN** the response SHALL be 404 `SEQ_NOT_FOUND`

#### Scenario: Rolled-back change has no commit time
- **WHEN** a publishing transaction is rolled back after taking `seq` 124
- **THEN** a later commit gets `seq` 124 and the query SHALL answer the time of that later commit

