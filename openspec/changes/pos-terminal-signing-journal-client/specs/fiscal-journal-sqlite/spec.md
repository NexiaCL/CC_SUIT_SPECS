# Capability: fiscal-journal-sqlite

`packages/store-sqlite/src/repositories/fiscal-journal.sqlite.ts`, `src/migrations/fiscal/700-fiscal-journal.ts` (the migrations of the SQLite store are TypeScript modules `NNN-lower-kebab.ts` that export `{ id, sql }`). Design D7.

## ADDED Requirements

### Requirement: Table and rules
Migration 700 SHALL create the `STRICT` table `fiscal_journal` with the three-value state (`REQUESTED`, `IN_DOUBT`, `ANSWERED`), the columns `in_doubt_at` and `in_doubt_reason`, the state, response and reason checks, the two indexes (the unanswered one covers both unanswered states), a trigger that refuses deletion, a trigger that refuses a change of the request fields, and a trigger that refuses a changed response.

#### Scenario: Schema
- **WHEN** the runner applies the fiscal folder
- **THEN** `schema.fiscal` SHALL be 700 and the table, indexes and 3 triggers SHALL exist

#### Scenario: Range
- **WHEN** `npm run check:store-migrations` runs
- **THEN** it SHALL exit 0 with 700 inside the fiscal range

#### Scenario: Append only
- **WHEN** a raw connection deletes a row, or changes `request_body`
- **THEN** each SHALL fail

#### Scenario: Response once
- **WHEN** a raw connection sets a response and then changes it
- **THEN** the second SHALL fail with `RESPONSE_ALREADY_RECORDED`

#### Scenario: In-doubt mark
- **WHEN** a raw connection inserts state `IN_DOUBT` with no `in_doubt_at`, or sets `in_doubt_reason` of 0 or 65 characters, or changes a stored `in_doubt_at`
- **THEN** each SHALL fail

#### Scenario: State and response agree
- **WHEN** a raw connection inserts state `ANSWERED` with no response
- **THEN** it SHALL fail

### Requirement: The `fiscal-journal` conformance block passes
`fiscal-journal.sqlite.ts` SHALL replace the E4 stub in place (no edit to `src/adapter/repositories.ts`, pre-created by E4) and implement `appendRequest`, `markInDoubt`, `recordResponse` (from `REQUESTED` and `IN_DOUBT`), `get`, `findBySale` and `listUnanswered` (both states), and the `fiscal-journal` block of `runStoreConformance` SHALL pass against SQLite.

#### Scenario: Conformance
- **WHEN** the block runs
- **THEN** every test SHALL pass with 0 skipped

#### Scenario: Same key, same body
- **WHEN** `appendRequest` is called twice with the same key and an equal canonical body
- **THEN** the second SHALL return outcome `EXISTING` and the table SHALL hold 1 row; with another body it SHALL throw `KEY_REUSED_DIFFERENT_PAYLOAD`

#### Scenario: Unanswered order
- **WHEN** 4 requests exist, one `ANSWERED`, one `IN_DOUBT` and two `REQUESTED`
- **THEN** `listUnanswered` SHALL return the 3 others in `requested_at` order, `IN_DOUBT` included

#### Scenario: First reason wins
- **WHEN** `markInDoubt(key, {at: t1, reason: 'WAIT_EXPIRED'})` ran and `markInDoubt(key, {at: t2, reason: 'ELSEWHERE'})` runs next (E4 amendment A-6; P25 also marks with its own reasons)
- **THEN** the second call SHALL be a no-op (no error, no write) and `get(key)` SHALL keep `inDoubtAt` `t1` and `inDoubtReason` `WAIT_EXPIRED`

#### Scenario: markInDoubt rules
- **WHEN** `markInDoubt` runs on a `REQUESTED` key, again with the same arguments, on an `ANSWERED` key, and on an unknown key
- **THEN** the results SHALL be `IN_DOUBT`, a no-op, `RESPONSE_ALREADY_RECORDED` and `ENTRY_NOT_FOUND`

#### Scenario: Survives a kill
- **WHEN** a child process is killed (50 runs) between `appendRequest` and `recordResponse` loops
- **THEN** after reopening every entry SHALL be either absent, `REQUESTED`, `IN_DOUBT` or `ANSWERED` with its response, `integrity_check` SHALL be `ok`, and a recorded response SHALL never be missing after its commit line was printed

#### Scenario: Large response
- **WHEN** a response of 60 KB (a document with a stamp) is stored and read
- **THEN** it SHALL be equal as canonical JSON
