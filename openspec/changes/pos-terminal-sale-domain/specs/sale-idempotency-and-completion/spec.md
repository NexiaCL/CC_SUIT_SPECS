# Capability: sale-idempotency-and-completion

`packages/pos-core/src/idempotency` and the completion function of `sale`. The key of a sale, the signing key, the atomic completion, the sequence recovery. Design D7. Duplicate-sale layers L1 to L3 of `02-technical-architecture.md` section 6.10.

## ADDED Requirements

### Requirement: The sale key string follows the upload contract
`saleKeyString({terminalId, sequence, uuid})` SHALL return `"SALE:" + terminalId + ":" + sequence + ":" + uuid` with the sequence in decimal without padding, and SHALL be equal to the key string of the vectors in `contracts/sync-v1/vectors/keys.json` of change `pos-sync-upload-contract` for every vector of kind `SALE`.

#### Scenario: Sequence 1
- **WHEN** the terminal id and the UUID are lowercase UUID v4 texts (36 characters each) and the sequence is 1
- **THEN** the string SHALL have 80 characters

#### Scenario: Sequence 42
- **WHEN** the sequence is 42
- **THEN** the string SHALL have 81 characters and equal `SALE:10000000-0000-4000-8000-000000000001:42:00000000-0000-4000-8000-000000000042` for those ids

#### Scenario: Vectors agree
- **WHEN** the test reads `keys.json` of the upload contract
- **THEN** every `SALE` vector SHALL match the function output

#### Scenario: Bad parts
- **WHEN** the sequence is 0, negative, fractional, above 9007199254740991, or an id is not a lowercase v4 UUID
- **THEN** the function SHALL throw `KEY_PART_INVALID`

### Requirement: The signing key is derived by a pure function
`signingKeyOf(parts)` SHALL return `"SIGN:" + terminalId + ":" + sequence + ":" + uuid`. It SHALL match `^[A-Za-z0-9._:-]{16,128}$`, be deterministic, and differ from `saleKeyString` of the same parts.

#### Scenario: Same sale, same key
- **WHEN** the function is called twice with the parts of one sale
- **THEN** both results SHALL be equal

#### Scenario: Different sales, different keys
- **WHEN** 10,000 parts are generated with 50 terminals and sequences 1 to 200 and fresh UUIDs
- **THEN** all 10,000 signing keys SHALL be distinct, and no signing key SHALL equal any sale key string

#### Scenario: Length
- **WHEN** the sequence has 1 digit and when it has 16 digits
- **THEN** the lengths SHALL be 80 and 95, inside the port limit of 128

#### Scenario: Return has its own key
- **WHEN** a return sale and its original sale are given
- **THEN** their signing keys SHALL differ, because each has its own sequence and UUID

### Requirement: Completion is one transaction of three writes
`completeSale(store, deps, input)` SHALL, inside one `store.transaction`, complete the sale record, append an event log entry of type `sale.completed` with `chained` true, and enqueue an upload entry of kind `SALE` whose `idempotencyKey` is `saleKeyString` and whose body is the completed `SaleBody` plus `saleId`, `terminalId` and `sequence`. The sale SHALL be in state `AWAITING_DOCUMENT` with a document state `ANSWERED` and a `MATCH` result of `verifyDocumentAgainstSale`, otherwise it SHALL throw `COMPLETION_PRECONDITION_FAILED`.

#### Scenario: Happy path
- **WHEN** a sale in `AWAITING_DOCUMENT` with an answered matching document is completed against the in-memory store
- **THEN** the sale SHALL be `COMPLETED`, the event log SHALL gain 1 chained entry that `verifyChain` accepts, and the queue SHALL hold 1 `PENDING` entry of level 0 with the sale key string

#### Scenario: Fault at each write
- **WHEN** the in-memory store is told to fail at write number 1, then 2, then 3 of the transaction (`FaultPlan.failOnWriteNumber`)
- **THEN** each run SHALL end with the sale still `AWAITING_DOCUMENT`, 0 new event log entries and 0 queue entries, and a second run without a fault SHALL complete once

#### Scenario: Completing twice
- **WHEN** `completeSale` is called again for a completed sale
- **THEN** it SHALL throw `SALE_ALREADY_COMPLETED` and the queue and the event log SHALL not change

#### Scenario: Document not matching
- **WHEN** the document state is `REQUESTED`, or the comparison result is `MISMATCH`
- **THEN** it SHALL throw `COMPLETION_PRECONDITION_FAILED` and write nothing

#### Scenario: Queue body is the upload projection
- **WHEN** the queue entry body is read after completion
- **THEN** it SHALL equal `buildSaleUploadBody` of the completed sale, its canonical JSON SHALL be at most 262,144 bytes, and it SHALL contain no `PriceQuote` object

### Requirement: The upload body has the paths the K5 mapper reads
`buildSaleUploadBody` SHALL return a closed object whose root members and JSON types are those listed in design D7 (including the root member `kind`, `SALE` or `RETURN`, required by `pos-sync-upload-contract` amendment A-12), with `lines` holding active lines only, `lineNo` the sale's own number, `quantityBase` the line's base quantity, `total` the gross total, and `tenders` read from `TenderRepository.listBySale` of the same transaction.

#### Scenario: Paths and types
- **WHEN** the upload body of the two-line sale with a cash tender of 10,000 is built
- **THEN** `completedAt` SHALL be an ISO timestamp string, `currency` a string, `lines` an array of 2 with `lineNo` 1 and 2, `quantityBase` `"0.750000"` and `"1.500000"`, `lineTotal` `"5970"` and `"3735"`, `total` `"9705"`, and `tenders` an array of 1 with `method` `CASH` and `amount` `"10000"`

#### Scenario: Voided line is not in `lines`
- **WHEN** line 1 of 3 was voided
- **THEN** `lines` SHALL hold 2 items numbered 2 and 3 and `voids` SHALL hold 1 item numbered 1

#### Scenario: Root member kind
- **WHEN** the upload body of a sale (`kind` `SALE`) and of a return (`kind` `RETURN`) is built and each is checked with `saleKindValidator` of the E5 conformance fixtures
- **THEN** both SHALL be accepted, the return body SHALL carry its `reference` (`originalSaleKey` with `terminalId`, `sequence`, `uuid`), positive line amounts (`lines[].lineTotal`), a positive `total` and negative tender amounts (`tenders[].amount`), and a body whose `kind` is `REFUND` SHALL make `buildSaleUploadBody` throw `UPLOAD_BODY_KIND_INVALID` and the validator answer `BODY_KIND_INVALID`

#### Scenario: Every path of the frozen expectation file is present for a sale
- **WHEN** the test reads `contracts/k5/sale-body-expectation.json` (frozen input, owned by P13) and builds the upload body of a sale
- **THEN** every path of the file that does not have `appliesTo` `["RETURN"]` SHALL be present with the listed JSON type, including the root `kind` `"SALE"`, and `reference` SHALL be `null`

#### Scenario: Every path of the frozen expectation file is present for a return
- **WHEN** the same test builds the upload body of a return (`kind` `RETURN`)
- **THEN** every path of the file SHALL be present with the listed type, including `kind` `"RETURN"` and `reference.originalSaleKey.terminalId` (string), `reference.originalSaleKey.sequence` (integer) and `reference.originalSaleKey.uuid` (string)

#### Scenario: The expectation file is missing
- **WHEN** `contracts/k5/sale-body-expectation.json` cannot be read
- **THEN** the test SHALL fail (it is never skipped) and no copy of the path list SHALL exist in this change's code

#### Scenario: Sign convention of a return
- **WHEN** the upload body of a return is built from a return sale whose lines and tenders were given by P11
- **THEN** every `lines[].lineTotal` and `total` SHALL be positive and every `tenders[].amount` SHALL be negative, and `buildSaleUploadBody` SHALL change no sign

#### Scenario: Stamps survive the projection
- **WHEN** a line of the upload body is read
- **THEN** `priceListId`, `entryRowId`, `entryVersionNo`, `taxCategoryCode`, `taxRate` and `masterVersion` SHALL be present (criterion 3 on the server side)

### Requirement: Events that travel up share one key rule
`recordUploadedEvent` SHALL, in one transaction, append an event log entry and enqueue an upload entry of the given kind whose `idempotencyKey` is `<kind>:<terminalId>:<seq>:<eventId>` with `seq` and `eventId` of that entry and whose body is `{type, at, payload}`. `recordUnknownCodeScan` SHALL use kind `AUDIT_EVENT`, type `UNKNOWN_CODE_SCANNED` and payload `{normalizedCode, symbology}`, omitting the member `symbology` (not null) when the scan has none (P13 D7 types it "string or absent").

#### Scenario: Unknown code
- **WHEN** `recordUnknownCodeScan` runs with `normalizedCode` `7800000000011` and `symbology` `EAN13` with no connection
- **THEN** the event log SHALL gain 1 entry, the queue SHALL hold 1 `PENDING` entry with key `AUDIT_EVENT:<terminalId>:<seq>:<eventId>` and body `type` `UNKNOWN_CODE_SCANNED`

#### Scenario: No symbology
- **WHEN** `recordUnknownCodeScan` runs with `normalizedCode` `7800000000011` and no symbology
- **THEN** the queued body `payload` SHALL equal `{"normalizedCode":"7800000000011"}` with no `symbology` member

#### Scenario: Fault at either write
- **WHEN** the store fails at write 1 and at write 2
- **THEN** neither the event nor the queue entry SHALL exist

#### Scenario: Inside a caller's transaction
- **WHEN** `recordUploadedEventIn(tx, ...)` runs inside a transaction that also writes another record and the transaction then throws
- **THEN** neither the other record, nor the event, nor the queue entry SHALL exist, and calling `recordUploadedEvent` inside an open transaction SHALL throw `NESTED_TRANSACTION`

#### Scenario: Three kinds
- **WHEN** the function runs for `TILL_EVENT`, `SIGNING_JOURNAL` and `AUDIT_EVENT`
- **THEN** each key SHALL start with its kind and the three sequences SHALL be consecutive in the one event log

#### Scenario: Deterministic event id
- **WHEN** `recordUploadedEvent` is called twice with the same `eventId` from `deterministicEventId('SIGNING_JOURNAL', 'SIGN_IN_DOUBT:<key>', sha256)` and equal type and payload
- **THEN** the event log and the queue SHALL each hold 1 entry, and the id SHALL match the lowercase UUID v4 pattern

#### Scenario: Same id, other payload
- **WHEN** the second call has another payload
- **THEN** it SHALL throw `KEY_REUSED_DIFFERENT_PAYLOAD`

#### Scenario: Limits
- **WHEN** `normalizedCode` has 65 characters or `symbology` 33
- **THEN** the function SHALL throw `EVENT_PAYLOAD_INVALID` and write nothing

### Requirement: 200 completions produce 200 queue entries
Completing 200 distinct sales SHALL produce exactly 200 queue entries with 200 distinct idempotency keys and a gapless event log sequence for the 200 `sale.completed` entries.

#### Scenario: Two hundred sales
- **WHEN** a test creates, fills, tenders and completes 200 sales in sequence against the in-memory store
- **THEN** `counts().pending` SHALL be 200, the set of keys SHALL have 200 members, and `verifyChain()` SHALL return `ok` with `checked` at least 200

### Requirement: Sequence recovery
`recoverSequenceFloor(store, deps, terminalId, highWaterMark)` SHALL, in one transaction, raise the sequence floor with `raiseSequenceFloor` and append an event log entry `sale.sequence.recovered` with `{from, to}` only when the floor rose. A mark at or below the current last sequence SHALL change nothing and write nothing.

#### Scenario: Restored terminal
- **WHEN** the local last sequence is 40 and the high-water mark is 57
- **THEN** the next draft SHALL have sequence 58 and the event log SHALL hold one `sale.sequence.recovered` entry with `from` 40 and `to` 57

#### Scenario: Mark below the counter
- **WHEN** the local last sequence is 40 and the mark is 31
- **THEN** the next draft SHALL have sequence 41 and no event SHALL be written

#### Scenario: Fault during recovery
- **WHEN** the event log append fails
- **THEN** the floor SHALL not have been raised
