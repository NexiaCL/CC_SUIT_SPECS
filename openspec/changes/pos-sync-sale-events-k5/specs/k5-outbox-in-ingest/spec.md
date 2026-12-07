# Capability: k5-outbox-in-ingest

The mapper and the outbox row written inside the ingest transaction of P12, through its `onAccepted` hook. Design D3 to D5.

## ADDED Requirements

### Requirement: Outbox table with tenant isolation
`services/sync/db/changelog/events/0300-k5-outbox.sql` SHALL create `k5_outbox` (design D5) from the tenant-table template with forced RLS, a rollback and registration in the isolation harness. A trigger SHALL refuse any UPDATE that changes a column other than `published_at` and `publish_attempts`, and any DELETE of a row that is unpublished or was published less than 30 days ago.

#### Scenario: Isolation
- **WHEN** the harness inserts an outbox row for `TEN_A` and reads as `TEN_B`
- **THEN** 0 rows SHALL be returned and the harness SHALL report `k5_outbox` isolated

#### Scenario: Payload is immutable
- **WHEN** the application role updates `payload` of an unpublished row
- **THEN** the statement SHALL fail

#### Scenario: Retention delete
- **WHEN** a row published 31 days ago and a row published 29 days ago are deleted
- **THEN** the first SHALL be deleted and the second SHALL be refused

#### Scenario: Changelog hygiene
- **WHEN** `npm run check:service-changelogs` runs
- **THEN** it SHALL pass with `0300` inside the range 0300 to 0399 of folder `events`

### Requirement: One event per newly accepted item, in the same transaction
The hook SHALL map each newly stored `SALE` item (to `pos.sale.completed` when its body `kind` is `SALE` and to `pos.return.completed` when it is `RETURN`) and each newly stored `AUDIT_EVENT` item of type `UNKNOWN_CODE_SCANNED`, and SHALL insert `k5_outbox` rows with `ON CONFLICT (tenant_id, event_id) DO NOTHING` through the transaction handle given by P12. It SHALL map nothing for `ALREADY_KNOWN` items, rejected items, `TILL_EVENT` and `SIGNING_JOURNAL`.

#### Scenario: Atomic with the item
- **WHEN** a batch of 3 sales is uploaded and the `k5_outbox` insert of the second fails (fault injected)
- **THEN** the request SHALL answer 503, `sync_item` SHALL hold 0 rows of that batch and `k5_outbox` 0 rows, and a retry SHALL leave 3 items and 3 outbox rows

#### Scenario: Replay creates no second event
- **WHEN** the same batch is uploaded twice
- **THEN** `k5_outbox` SHALL hold 3 rows after both uploads

#### Scenario: Items that produce nothing
- **WHEN** one `TILL_EVENT`, one `SIGNING_JOURNAL` and one rejected `SALE` (`UUID_MISMATCH`) are uploaded
- **THEN** `k5_outbox` SHALL hold 0 rows

#### Scenario: Return event
- **WHEN** a `SALE`-kind item with body `kind` `RETURN`, a `reference.originalSaleKey`, positive lines and a negative tender is stored, and in the same batch one with `kind` `SALE`
- **THEN** one row with `event_type` `pos.return.completed` and one with `pos.sale.completed` SHALL exist, each payload SHALL validate against its schema, and the return payload `originalSale` SHALL equal the body's `reference.originalSaleKey`

#### Scenario: Signs are copied unchanged
- **WHEN** a `RETURN` body has `lines[0].lineTotal` `"410.00"`, `total` `"410.00"` and `tenders[0].amount` `"-410.00"`
- **THEN** the stored payload SHALL hold `"410.00"`, `"410.00"` and `"-410.00"` byte for byte: the mapper SHALL NOT negate, take the absolute value or normalise any amount, and a body whose signs differ from the convention SHALL be copied as it is (the sign convention is checked by the fixtures of P11 and P01, not by the mapper)

#### Scenario: Return uses its own event id
- **WHEN** a sale and a return with different sequences are stored
- **THEN** the two `event_id` values SHALL differ and each SHALL equal `eventIdOf` for its event type and key string

#### Scenario: Unknown-code event
- **WHEN** an `AUDIT_EVENT` body `{"type":"UNKNOWN_CODE_SCANNED","at":"2030-01-01T10:00:00.000Z","payload":{"normalizedCode":"7801234567890","symbology":"EAN13"}}` is stored
- **THEN** one row with `event_type` `pos.unknown-code.scanned` SHALL exist whose payload validates against its schema, with `storeId` and `terminalId` from the item and not from the body

### Requirement: Unmappable items are accepted
A `SALE` whose body lacks or mistypes a path of the expectation file SHALL still be accepted by the ingest. The hook SHALL insert a row with status `UNMAPPABLE`, `payload` null and `unmappable_reason` `MISSING:<path>` or `TYPE:<path>`, and SHALL log one line with the key string and the reason (no body).

#### Scenario: Missing total
- **WHEN** a sale body has no `total`
- **THEN** the answer for the item SHALL be `ACCEPTED`, and one row with status `UNMAPPABLE` and reason `MISSING:total` SHALL exist

#### Scenario: Missing or other kind
- **WHEN** a `SALE`-kind body reaches the hook with no `kind`, or with `kind` `REFUND` (a body that bypassed the validator)
- **THEN** the item SHALL stay stored, and one row with status `UNMAPPABLE` and reason `MISSING:kind` or `TYPE:kind` SHALL exist and no event type SHALL be guessed

#### Scenario: Return without original reference
- **WHEN** a body of `kind` `RETURN` has no `reference.originalSaleKey`
- **THEN** the row SHALL be `UNMAPPABLE` with reason `MISSING:reference.originalSaleKey.terminalId`

#### Scenario: Wrong type
- **WHEN** `lines[0].quantityBase` is the number 2
- **THEN** the item SHALL be `ACCEPTED` and the row `UNMAPPABLE` with reason `TYPE:lines[].quantityBase`

#### Scenario: Unmappable rows are never published
- **WHEN** the relay runs with one `UNMAPPABLE` and one `PENDING` row
- **THEN** only the `PENDING` row SHALL be published

### Requirement: Mapper output follows the body, not the caller
The mapper SHALL copy `quantityBase` and `lineTotal` as the strings received and SHALL NOT compute or round any amount. It SHALL take `storeId`, `terminalId`, `saleId`, `sequence` and `keyString` from the stored item.

#### Scenario: No arithmetic
- **WHEN** a body has `lineTotal` `"1590.50"` and `quantityBase` `"0.250"`
- **THEN** the event SHALL carry exactly those strings

#### Scenario: Identity from the item
- **WHEN** a body carries a `storeId` of another store
- **THEN** the event SHALL carry the store of the item row
