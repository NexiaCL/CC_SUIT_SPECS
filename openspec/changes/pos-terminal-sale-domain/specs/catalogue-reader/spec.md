# Capability: catalogue-reader

`packages/pos-core/src/checkout/catalogue`. A synchronous in-memory view of the replica for the vendored `resolveBarcode` and `resolvePrice`. Design D6.

## ADDED Requirements

### Requirement: Build the view from the replica repository
`createCatalogueCache(replica, options)` SHALL read the entity types of `vendor/k4/contracts/k4/consumer/terminal-sale.expect.json` and `terminal-pricing.expect.json` through `ReplicaRepository.list` in pages of at most 1,000, and SHALL expose `replicaPort()` (the vendored `ReplicaPort`), `pricingSnapshot()`, `profile()`, `masterVersion()` and `refresh()`.

#### Scenario: Fixture page
- **WHEN** the records of `vendor/k4/contracts/k4/fixtures/snapshot-page.json` (1 presentation, 2 price entries, 1 country profile, 1 tax category, 1 tax rate; the two price entries share one `entityId` in the file, so the test gives the second its own id) are put into an in-memory replica and the cache is built
- **THEN** `pricingSnapshot()` SHALL hold 2 entries, 1 profile, 1 tax category and 1 tax rate, and `profile().countryCode` SHALL equal the fixture's

#### Scenario: Barcode lookup
- **WHEN** a scanned code equal to a stored `normalizedCode` is resolved through `resolveBarcode` with `replicaPort()`
- **THEN** the resolution SHALL name the presentation, with no call to the repository after the build

#### Scenario: Retired barcode
- **WHEN** the barcode row is retired in the replica and `refresh()` runs
- **THEN** the resolution SHALL report the retired state of the vendored library and not a presentation

#### Scenario: Unknown code
- **WHEN** a code is not in the replica
- **THEN** the resolution SHALL be `UNKNOWN_CODE`

### Requirement: Refresh swaps whole maps
`refresh()` SHALL build new maps and replace the old ones in one assignment. A lookup during a refresh SHALL see the old set or the new set, never a mixture.

#### Scenario: Concurrent lookup
- **WHEN** a test starts `refresh()` with a replica that changes a price and issues 1,000 lookups while it runs
- **THEN** each lookup SHALL return the old price or the new price and never an error, and after the refresh finishes every lookup SHALL return the new price

### Requirement: Search by name and code
`CatalogueCache.search(query, {limit})` SHALL return up to `limit` (1 to 50, default 20) active, sellable presentations whose product, variant or presentation name or code contains every whitespace-separated token of the query, ignoring case and accents, ranked first the names that start with the query, then the names in which a word starts with the first token, then other matches, and inside each group by name and then by id, and SHALL read only the in-memory index. A query of fewer than 2 characters SHALL return an empty list.

#### Scenario: Accents and case
- **WHEN** the catalogue has `Mantequilla 250 g` and the query is `mantequ 250`
- **THEN** it SHALL be returned

#### Scenario: Ranking
- **WHEN** the query is `pan` and the names are `Pan de molde`, `Sarten antiadherente pan`, `Panqueque`
- **THEN** the order SHALL be `Pan de molde`, `Panqueque`, `Sarten antiadherente pan`

#### Scenario: Retired and unsellable
- **WHEN** a matching presentation is retired or has `canSell` false
- **THEN** it SHALL not be returned

#### Scenario: Short query
- **WHEN** the query is `a`
- **THEN** the result SHALL be empty

#### Scenario: Limit
- **WHEN** 80 presentations match and `limit` is 20, then 51
- **THEN** the first call SHALL return 20 and the second SHALL throw `LIMIT_INVALID`

#### Scenario: Large catalogue
- **WHEN** the generated catalogue of 50,000 presentations is searched with 2-token queries 100 times
- **THEN** every call SHALL end in under 50 ms (placeholder) and no call SHALL read the repository

### Requirement: Resolve a presentation without a barcode
`CatalogueCache.resolvePresentation(presentationId)` SHALL return the resolution value accepted by `addLineFromResolution` for an active, sellable presentation and null otherwise, reading only the in-memory index.

#### Scenario: Known presentation
- **WHEN** the butter presentation id is resolved and a line is added with quantity `"3"`
- **THEN** the line SHALL equal the line added by scanning the butter barcode (same stamps, `source` aside)

#### Scenario: Unknown, retired, unsellable
- **WHEN** the id is unknown, retired or has `canSell` false
- **THEN** the result SHALL be null

### Requirement: Master version
`masterVersion()` SHALL return the decimal text of `ReplicaCursorState.appliedSeq` read through `ReplicaRepository.getCursorState()` (E4, amendment A-3), or `"0"` when `getCursorState()` returns null. It SHALL NOT read any reserved replica record.

#### Scenario: No replica yet
- **WHEN** the replica is empty
- **THEN** `masterVersion()` SHALL be `"0"` and `pricingSnapshot()` SHALL hold no entry, and a price lookup SHALL fail closed: `NO_PROFILE` when the profile is also missing, `NO_PRICE` when the profile exists and no price entry does (the library checks the profile first)

#### Scenario: After an apply
- **WHEN** the store holds a cursor state with `appliedSeq` 123
- **THEN** `masterVersion()` SHALL be `"123"`

#### Scenario: Fresh store
- **WHEN** `getCursorState()` returns null
- **THEN** `masterVersion()` SHALL be `"0"` and no reserved record SHALL be read (the spy on `get` and `list` shows no call with an entity type starting `REPLICA_`)

### Requirement: Size budget
Building the cache from 50,000 presentations, 60,000 barcodes and 100,000 price entries generated by the test SHALL complete in under 5,000 ms on the reference machine and the counts SHALL match. The bound is a placeholder.

#### Scenario: Large catalogue
- **WHEN** the generated catalogue is loaded
- **THEN** the counts SHALL be 50,000, 60,000 and 100,000 and the elapsed time SHALL be under 5,000 ms
