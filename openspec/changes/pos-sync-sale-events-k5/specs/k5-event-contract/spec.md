# Capability: k5-event-contract

`contracts/k5/`: the K5 `pos-sale-events` contract (owner `cc-suit-pos`, consumer `cc-suit-maestra`). Design D1 to D3 and D7.

## ADDED Requirements

### Requirement: Closed schemas, examples and hashes
`contracts/k5/` SHALL hold `envelope.v1.schema.json`, `pos-sale-completed.v1.schema.json`, `pos-return-completed.v1.schema.json`, `pos-unknown-code-scanned.v1.schema.json` (JSON Schema draft-07, `additionalProperties: false` at every object level), `examples/` with one valid example per event type (3) and 6 invalid examples, `consumer/*.expect.json`, `sale-body-expectation.json`, `schema-hashes.json` and `README.md`. A schema change without a reviewed update of `schema-hashes.json` SHALL fail a test.

#### Scenario: Valid and invalid examples
- **WHEN** the contract test validates every example against its schema
- **THEN** the 3 valid examples SHALL pass and the 6 invalid examples (extra member, missing `lines`, a number where a decimal string is required, `quantityBase` `"1e3"`, `schemaVersion` 2, `eventType` unknown) SHALL each fail with the member named

#### Scenario: Hash drift
- **WHEN** a test changes one character of a schema in a temporary copy
- **THEN** the drift test SHALL fail naming the schema

#### Scenario: Decimals are strings
- **WHEN** a sale event has `lineTotal` `1590.5` as a JSON number
- **THEN** validation SHALL fail

### Requirement: Event ids are deterministic
`eventIdOf(tenantId, eventType, keyString)` SHALL return the UUID version 5 over namespace `0b5e8b8e-52b1-4c7e-9b6e-4b5f0c6d2a11` and the name `<tenantId>:<eventType>:<keyString>`.

#### Scenario: Vector 1
- **WHEN** it runs for tenant `5b1f3c2e-8a44-4d7b-b2d1-000000000001`, `pos.sale.completed` and `SALE:10000000-0000-4000-8000-000000000001:42:00000000-0000-4000-8000-000000000042`
- **THEN** the result SHALL be `e44f2396-10f1-5068-9ab8-c4715e91453d`, equal on a second call

#### Scenario: Vector 2
- **WHEN** it runs for the same tenant, `pos.unknown-code.scanned` and `AUDIT_EVENT:10000000-0000-4000-8000-000000000001:7:00000000-0000-4000-8000-000000000007`
- **THEN** the result SHALL be `5bdea468-0468-550b-9ecd-f0aceab06161`

#### Scenario: Vector 3, a return
- **WHEN** it runs for the same tenant, `pos.return.completed` and `SALE:10000000-0000-4000-8000-000000000001:43:00000000-0000-4000-8000-000000000043`
- **THEN** the result SHALL be `009b46fd-1f2b-5f08-906d-652864e195a4`

#### Scenario: Different tenant, different id
- **WHEN** the tenant of vector 1 changes in its last digit
- **THEN** the id SHALL differ

### Requirement: Sale event content
A `pos.sale.completed` event SHALL carry `storeId`, `terminalId`, `saleId`, `sequence`, `keyString`, `completedAt`, `currency`, `lines` (1 to 500 items with `lineNo`, `variantId`, `presentationId`, `quantityBase`, `lineTotal`), `total` and `tenders` (0 to 10 items with `method` and `amount`) and nothing else. `quantityBase` is a quantity in the base unit (C5). `keyString` SHALL be a string of 80 to 106 characters that starts with `SALE:`.

#### Scenario: Key string bounds
- **WHEN** the schema validates the key string of a sale with a 1-digit sequence (80 characters), the key string of the golden example with a 2-digit sequence (81 characters) and a key string of 79 characters
- **THEN** the first two SHALL pass and the third SHALL fail naming `keyString`

#### Scenario: Bounds
- **WHEN** a sale has 0 lines, 501 lines, 11 tenders
- **THEN** each SHALL be refused by the schema

#### Scenario: Golden example arithmetic
- **WHEN** the golden example has 2 lines with `lineTotal` `1590.00` and `410.00` and `total` `2000.00`
- **THEN** a test SHALL sum the line totals with the vendored decimal library and get `2000.00`

### Requirement: Return event content
A `pos.return.completed` event SHALL carry the members of `pos.sale.completed` and `originalSale` (`terminalId`, `sequence`, `saleId`) and nothing else, with positive `quantityBase`, `lineTotal` and `total` (the credit note) and negative `tenders[].amount` (the refunds) exactly as in the return body (S-1 amendment A-28). The data model of `pos.return.completed` SHALL document this convention in the `description` of `lineTotal`, `total` and `tenders[].amount` of its schema and in `README.md`, and a consumer SHALL branch on `eventType` and never infer the sign. The schemas use `DecimalString`, which allows a sign, and do not constrain it. The envelope `eventType` enum SHALL hold the three event types. A `pos.sale.completed` event SHALL NOT be produced for a body of kind `RETURN` and a `pos.return.completed` event SHALL NOT be produced for a body of kind `SALE`.

#### Scenario: Return golden example
- **WHEN** the golden return example has 1 line with `lineTotal` `410.00`, `total` `410.00` and one tender of `-410.00`
- **THEN** it SHALL validate against `pos-return-completed.v1.schema.json`, SHALL fail against `pos-sale-completed.v1.schema.json` (extra member `originalSale`), and the sum of its line totals with the vendored decimal library SHALL equal `total`

#### Scenario: Sign convention documented
- **WHEN** `pos-return-completed.v1.schema.json` and `README.md` are read
- **THEN** the `description` of `lineTotal`, `total` and `tenders[].amount` SHALL state "positive" for the first two and "negative, a refund" for the third, and the sale schema SHALL carry no such sentence

#### Scenario: Original sale reference
- **WHEN** a return event has no `originalSale`
- **THEN** validation SHALL fail naming `originalSale`

### Requirement: Privacy
No schema or example SHALL define or contain a card number, a track, an expiry, a CVV, a PIN, a verifier, a token, a customer name, an email, an address or the free text `referenceText`.

#### Scenario: Privacy scan
- **WHEN** the scan runs over the 4 schemas (envelope and 3 event types), all examples and the output of the mapper for the fixtures
- **THEN** it SHALL find 0 members whose name or value matches the forbidden list, and a fixture sale with `referenceText` `CARD-ABC` SHALL produce an event that does not contain that text

### Requirement: Consumer expectations
`consumer/inventory.expect.json` and `consumer/master-unknown-code.expect.json` SHALL list the members a consumer reads (path, type, required) for each event type, and a verifier SHALL check the golden examples and the mapper output against them. A member added to a schema that a consumer file marks `exact: true` SHALL fail both sides.

#### Scenario: Consumer files verified
- **WHEN** the verifier runs over both files and the golden examples
- **THEN** every listed member SHALL exist with the listed type

#### Scenario: Added member breaks an exact consumer
- **WHEN** a temporary schema copy adds an optional member `discount` to the sale data
- **THEN** the verifier SHALL fail for the `exact: true` expectation

### Requirement: Sale body expectation file
`sale-body-expectation.json` SHALL list each body path the mapper reads with its JSON type and whether it is required, for the `SALE` body (`completedAt`, `currency`, `lines[].lineNo`, `lines[].variantId`, `lines[].presentationId`, `lines[].quantityBase`, `lines[].lineTotal`, `total`, `tenders[].method`, `tenders[].amount`), the root member `kind` (string, required, `SALE` or `RETURN`), for `kind` `RETURN` only the paths `reference.originalSaleKey.terminalId`, `.sequence` and `.uuid`, and the `AUDIT_EVENT` body (`type`, `at`, `payload.normalizedCode`, and `payload.symbology` typed as an optional string, absent when none). It SHALL be the only place the mapper takes paths from, and the tests of P01 SHALL read this same file from the repository path instead of a copy.

#### Scenario: Optional symbology matches the producer
- **WHEN** the file is read for `payload.symbology` and a body is built by `recordUnknownCodeScan` of P01 for a scan with no symbology (the member omitted)
- **THEN** the path SHALL be typed optional, the body SHALL satisfy the file and the event SHALL carry `symbology` `null`

#### Scenario: Mapper and file agree
- **WHEN** a test instruments the mapper to record every path it reads over the fixtures
- **THEN** the recorded set SHALL equal the set in the file
