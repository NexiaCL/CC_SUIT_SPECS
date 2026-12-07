# Capability: tender-sqlite-repository

`packages/store-sqlite/src/repositories/tender.sqlite.ts` and `src/migrations/till/320-tender.sql`. Design D7.

## ADDED Requirements

### Requirement: Table and rules
Migration 320 SHALL create the `STRICT` table `tender` of design D7 with an append-only pair of triggers, a method pattern check, a 3-letter currency check and a reference length check, and an index by sale.

#### Scenario: Schema
- **WHEN** the runner applies the till folder after P09's files 300 and 301
- **THEN** `schema.till` SHALL be 320 and the table, index and triggers SHALL exist

#### Scenario: Range
- **WHEN** `npm run check:store-migrations` runs
- **THEN** it SHALL exit 0 with 320 inside the till range and no clash with 300 and 301

#### Scenario: Append only
- **WHEN** a raw connection updates or deletes a tender
- **THEN** it SHALL fail with `TENDER_APPEND_ONLY`

#### Scenario: Constraints
- **WHEN** a raw connection inserts a method `cash`, a 2-letter currency or a 65-character reference
- **THEN** each insert SHALL fail

### Requirement: The `tender` conformance block passes
`tender.sqlite.ts` SHALL replace the E4 stub in place (no edit to `src/adapter/repositories.ts`, pre-created by E4), implement `record` and `listBySale`, run `containsCardData` on the reference text before the insert and throw `CARD_DATA_REJECTED`, and the `tender` block of `runStoreConformance` SHALL pass against SQLite.

#### Scenario: Conformance
- **WHEN** the block runs
- **THEN** every test SHALL pass with 0 skipped

#### Scenario: Card-like reference
- **WHEN** `record` receives the reference `ref 4111 1111 1111 1111 ok`
- **THEN** it SHALL throw `CARD_DATA_REJECTED` and the table SHALL stay unchanged

#### Scenario: Order
- **WHEN** 3 tenders are recorded for one sale with equal timestamps
- **THEN** `listBySale` SHALL return them in record order

#### Scenario: Negative amounts for refunds
- **WHEN** a tender with amount `"-500"` is recorded (P11 refunds)
- **THEN** it SHALL be accepted and listed
