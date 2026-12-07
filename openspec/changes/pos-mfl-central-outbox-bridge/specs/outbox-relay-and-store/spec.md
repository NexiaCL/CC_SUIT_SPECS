# Capability: outbox-relay-and-store

`services/outbox/src/{relay,store,metrics}/`, changelog `core/`. Operation `relayDocuments` of `outbox.v1.yaml`. Detail in `design.md` D1, D3, D6. The submission deadline for documents signed offline is UNCONFIRMED; only a metric and a configurable alert exist.

## ADDED Requirements

### Requirement: Intake is idempotent, never overwrites, and acknowledges per item
`relayDocuments` SHALL accept 1 to 100 items and at most 4,194,304 bytes, SHALL return `acks` in order with outcomes `stored`, `duplicate` or `rejected` (`NUMBER_CONFLICT`, `INVALID_ITEM`, `SCOPE_VIOLATION`), and SHALL be idempotent on legal entity, type, series and number with an equal `documentHash`. A second document for the same number with another hash SHALL be `rejected` and SHALL never overwrite the stored one.

#### Scenario: Store and repeat
- **WHEN** a batch of 50 valid items is relayed twice
- **THEN** the first answer SHALL have 50 `stored` and the second 50 `duplicate` with the same `documentId`s, and 50 rows SHALL exist

#### Scenario: Number conflict
- **WHEN** an item has the number of a stored document and another `documentHash`
- **THEN** the ack SHALL be `rejected` with `NUMBER_CONFLICT`, the stored row SHALL be unchanged, an audit event SHALL be written and one `AlertRaised` event with `data.alertType` `duplicate_number_rejected` SHALL be queued for `applyLedgerEvents` through the alert sink

#### Scenario: Item refusals
- **WHEN** the hash does not match the bytes, `signedBase64` has 36,001 characters, or the terminal id belongs to another store
- **THEN** the acks SHALL be `INVALID_ITEM`, `INVALID_ITEM` and `SCOPE_VIOLATION` and nothing for those items SHALL be stored while valid items of the same batch are stored

#### Scenario: Limits
- **WHEN** 101 items, or a 4,194,305-byte body, are sent
- **THEN** the answers SHALL be 422 `VALIDATION_FAILED` and 413 `PAYLOAD_TOO_LARGE`

#### Scenario: Maximum batch
- **WHEN** 100 items of 27,000 decoded bytes each are relayed
- **THEN** the request body SHALL be below 4,194,304 bytes and all 100 SHALL be stored

#### Scenario: Settings in the answer (A-19)
- **WHEN** a batch is relayed for a tenant with no `outbox_settings` row, then `putOutboxSettings` sets `failClosedOnInDoubt` true and `holdWindowSeconds` 600, and another batch is relayed
- **THEN** the first 200 answer SHALL carry `settings` `{ failClosedOnInDoubt: false, holdWindowSeconds: null, version: 1 }`, the second SHALL carry `{ true, 600, 2 }`, and a batch whose items are all `duplicate` or `rejected` SHALL still carry `settings`

#### Scenario: Ledger events for stored documents (A-17)
- **WHEN** a new document is stored and later becomes `sent` and `accepted`
- **THEN** the event queue SHALL hold one `NumberAssigned` and two `SubmissionChanged` events (`status` `submitted`, then `accepted`) with distinct, stable `eventId` values, inserted in the same transaction as the state change, and a repeated batch SHALL add none

#### Scenario: Credentials
- **WHEN** a user token, a terminal token, a branch-server token, an `instanceCredential` of audience `mfl-outbox` with scope `outbox.relay` and an `instanceCredential` of audience `mfl-fiscal-config` are used
- **THEN** only the third and the fourth SHALL be accepted, the last SHALL answer 401 `UNAUTHENTICATED` (S-1 amendment A-23), and an `instanceCredential` of audience `mfl-outbox` with scope `outbox.status.read` SHALL answer 403 `SCOPE_VIOLATION`

#### Scenario: Suspended tenant
- **WHEN** the tenant is suspended
- **THEN** the answer SHALL be 403 `TENANT_SUSPENDED` and nothing SHALL be stored

### Requirement: Hold stage
A stored document SHALL be `held` with `hold_until` equal to `received_at` plus the tenant `holdWindowSeconds` or the plug-in default (3,600 s), or `queued` when the window is 0. Release SHALL require every release guard to pass.

#### Scenario: Default window
- **WHEN** a document is stored with no tenant setting
- **THEN** `status` SHALL be `held` and `holdUntil` SHALL be `received_at` + 3,600 s

#### Scenario: Zero window
- **WHEN** the tenant sets `holdWindowSeconds` 0
- **THEN** new documents SHALL be `queued` at once

#### Scenario: Promotion
- **WHEN** the clock reaches `hold_until` and the only guard passes
- **THEN** the dispatcher tick SHALL move the row to `queued`, and an added failing guard SHALL keep it `held`

### Requirement: Summary, statuses and metrics
`getOutboxSummary` SHALL give counts of the 8 statuses, `oldestUnsentAgeSeconds` and the open in-doubt count. `getSubmissionStatuses` SHALL return the E7 item per key, `not_found` for a key of another tenant or store.

#### Scenario: Oldest unsent
- **WHEN** the oldest `queued`, `held` or `retrying` document was issued 7,200 seconds ago and a `sent` one 9,000 seconds ago
- **THEN** `oldestUnsentAgeSeconds` SHALL be 7,200

#### Scenario: Counts add up
- **WHEN** 100 documents are spread over the 8 statuses
- **THEN** the counts SHALL sum to 100

#### Scenario: Status batch
- **WHEN** `getSubmissionStatuses` receives 101 keys, then 3 keys of which one belongs to another tenant
- **THEN** the first SHALL be 422 and the second SHALL answer two items and one `not_found` with null fields and `attempts` 0

### Requirement: Tables and isolation
All tables SHALL follow the tenant-table template with forced RLS, be registered in the isolation harness and use `mfl_outbox_app`. The audit chain SHALL be hash-chained and append-only.

#### Scenario: Harness
- **WHEN** the isolation suite runs on `mfl_outbox`
- **THEN** every table SHALL pass and the audit SHALL find no unregistered table

#### Scenario: Constraints without the service
- **WHEN** raw SQL inserts two documents with one number, or two with one correlation id
- **THEN** both SHALL fail with SQLSTATE 23505
