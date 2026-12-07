# Capability: sync-ingest-acceptance-matrix

The ingest acceptance matrix of `docs/pos-platform/02-technical-architecture.md` section 6.3 as six rows, with the evaluation order, the alerts and the scoping rules of `design.md` D9. Every `[matrix]`, `[alert]`, `[isolation]` and `[durability]` scenario is a conformance scenario run against the in-memory server in both roles in this change, against the branch ingest in P15 (L4) and the cloud ingest in P12 (L5). Fixtures are those of `specs/sync-wire-contract`.

The six rows. Section 6.3 holds a table of five cases; the sixth row is the counter rule of the paragraph after the table (OQ-E5-1).

| Row | Case (6.3) | Server action | Answer | Alert (severity) |
|---|---|---|---|---|
| 1 | The key is new | Accept, store | `ACCEPTED` | none |
| 2 | Same terminal id and sequence, same UUID | Do nothing else | `ALREADY_KNOWN` | none |
| 3 | Same terminal id and sequence, different UUID | Reject | `REJECTED` `UUID_MISMATCH` | `UUID_MISMATCH` (HIGH) |
| 4 | Same UUID, different terminal id or sequence | Reject | `REJECTED` `UUID_REUSED_DIFFERENT_KEY` | `UUID_REUSED_DIFFERENT_KEY` (MEDIUM) |
| 5 | A sequence number is missing between two accepted ones | Accept, record the gap, ask the terminal | `ACCEPTED_WITH_GAP` | none |
| 6 | The terminal counter is below the server mark | Tell the terminal the mark, terminal raises its counter | mark answer | `COUNTER_ROLLBACK` (MEDIUM) |

## ADDED Requirements

### Requirement: Row 1, a new key is accepted and stored once
A first-time key (kind, terminal id, sequence, UUID) of a caller in scope SHALL be stored durably, SHALL be answered `ACCEPTED` at the receiver's ack level, SHALL move the mark when it is a `SALE`, and SHALL raise no alert.

#### Scenario: [matrix] New key is accepted
- **WHEN** `asTerminal(T1)` uploads `SALE` (`T1`, 1, `U1`) with the default body
- **THEN** the answer SHALL be `ACCEPTED`, `storedCount('SALE')` SHALL be 1, the mark SHALL be 1, and the alert list SHALL be empty

#### Scenario: [matrix] Every kind has the same rows
- **WHEN** one item of each kind (`SALE` (`T1`, 1, `U1`), `TILL_EVENT` (`T1`, 1, `U2`), `SIGNING_JOURNAL` (`T1`, 2, `U3`), `AUDIT_EVENT` (`T1`, 3, `U4`)) is uploaded in one batch
- **THEN** the 4 answers SHALL be `ACCEPTED` (the same sequence 1 under two kinds is two keys) and `storedCount` per kind SHALL be 1, 1, 1, 1

### Requirement: Row 2, a replay is already known and changes nothing
An item whose kind, terminal id, sequence and UUID are all known and whose `bodySha256` equals the stored one SHALL be answered `ALREADY_KNOWN` with the highest level the receiver holds and SHALL change no stored data, no mark, no gap and no alert. A known key with a different `bodySha256` SHALL be answered `REJECTED` `KEY_REUSED_DIFFERENT_PAYLOAD` with the alert of that name (severity `HIGH`), and the stored item SHALL stay unchanged (OQ-E5-5).

#### Scenario: [matrix] Replayed key is already known
- **WHEN** `SALE` (`T1`, 1, `U1`) is uploaded twice
- **THEN** the answers SHALL be `ACCEPTED` then `ALREADY_KNOWN`, `storedCount('SALE')` SHALL be 1, the alert list SHALL be empty, and the stored write counter SHALL not increase on the second call

#### Scenario: [matrix] Replayed batch of fifty
- **WHEN** a batch of 50 `SALE` items (`T1`, sequences 1 to 50) is uploaded 3 times with 3 different batch ids
- **THEN** the answers SHALL be 50 `ACCEPTED`, then 50 `ALREADY_KNOWN`, then 50 `ALREADY_KNOWN`, and `storedCount('SALE')` SHALL be 50

#### Scenario: [matrix] Same key with another body
- **WHEN** `SALE` (`T1`, 1, `U1`) with body `{"total":"1000.00"}` is stored and the same key arrives with body `{"total":"2000.00"}` and a matching `bodySha256`
- **THEN** the answer SHALL be `REJECTED` with `KEY_REUSED_DIFFERENT_PAYLOAD`, one alert `KEY_REUSED_DIFFERENT_PAYLOAD` with severity `HIGH` SHALL exist, and the stored body SHALL still be `{"total":"1000.00"}`

#### Scenario: [matrix] Key order does not make a different body
- **WHEN** the stored body is `{"a":1,"b":2}` and the replay carries `{"b":2,"a":1}` with the hash of the canonical form
- **THEN** the answer SHALL be `ALREADY_KNOWN`

#### Scenario: [matrix] Concurrent uploads of the same keys
- **WHEN** two uploads of the same 50 keys are started without waiting for each other
- **THEN** the answers over both calls SHALL total 50 `ACCEPTED` and 50 `ALREADY_KNOWN`, and `storedCount('SALE')` SHALL be 50

### Requirement: Row 3, same terminal and sequence with another UUID is rejected and alerted
When the kind, terminal id and sequence are known with a different UUID, the receiver SHALL answer `REJECTED` `UUID_MISMATCH`, SHALL store nothing, SHALL leave the mark and the stored item unchanged, and SHALL raise the alert `UUID_MISMATCH` with severity `HIGH`. If the new UUID is also known under another key, row 3 SHALL still be the answer and the alert details SHALL contain `alsoUuidReused` 1.

#### Scenario: [matrix] UUID mismatch is rejected
- **WHEN** `SALE` (`T1`, 1, `U1`) is stored and `SALE` (`T1`, 1, `U9`) is uploaded
- **THEN** the answer SHALL be `REJECTED` with `UUID_MISMATCH` and `ackLevel` `NOT_ACKNOWLEDGED`, `storedCount('SALE')` SHALL be 1, the stored UUID SHALL be `U1`, and one alert `UUID_MISMATCH` with severity `HIGH`, terminal `T1` and key string `SALE:<T1>:1:<U9>` SHALL exist

#### Scenario: [matrix] Restored terminal replays old numbers with new UUIDs
- **WHEN** `T1` has accepted sequences 1 to 10 and a restored terminal uploads sequences 8, 9, 10 with new UUIDs `U18`, `U19`, `U20`
- **THEN** the 3 answers SHALL be `REJECTED` with `UUID_MISMATCH` and 3 alerts SHALL exist, one per key

#### Scenario: [matrix] Both rows apply, row 3 wins
- **WHEN** `SALE` (`T1`, 1, `U1`) and `SALE` (`T1`, 2, `U2`) are stored and `SALE` (`T1`, 1, `U2`) arrives
- **THEN** the answer SHALL be `REJECTED` with `UUID_MISMATCH` and the alert details SHALL contain `alsoUuidReused` 1

#### Scenario: [alert] Same condition replayed raises one alert
- **WHEN** the item of the first scenario of this requirement is uploaded 50 times
- **THEN** 50 answers SHALL be `REJECTED` and exactly 1 alert SHALL exist

### Requirement: Row 4, the same UUID under another key is rejected and alerted
When a UUID is known in the tenant under another terminal id, sequence or kind, the receiver SHALL answer `REJECTED` `UUID_REUSED_DIFFERENT_KEY`, SHALL store nothing, and SHALL raise the alert `UUID_REUSED_DIFFERENT_KEY` with severity `MEDIUM`.

#### Scenario: [matrix] UUID reused with another sequence
- **WHEN** `SALE` (`T1`, 1, `U1`) is stored and `SALE` (`T1`, 2, `U1`) is uploaded
- **THEN** the answer SHALL be `REJECTED` with `UUID_REUSED_DIFFERENT_KEY`, `storedCount('SALE')` SHALL be 1, the mark SHALL be 1, and one alert with severity `MEDIUM` SHALL exist

#### Scenario: [matrix] UUID reused with another terminal
- **WHEN** `SALE` (`T1`, 1, `U1`) is stored and `asBranch(BR1)` uploads `SALE` (`T2`, 1, `U1`)
- **THEN** the answer SHALL be `REJECTED` with `UUID_REUSED_DIFFERENT_KEY`

#### Scenario: [matrix] UUID reused across kinds
- **WHEN** `SALE` (`T1`, 1, `U1`) is stored and `AUDIT_EVENT` (`T1`, 1, `U1`) is uploaded
- **THEN** the answer SHALL be `REJECTED` with `UUID_REUSED_DIFFERENT_KEY`

#### Scenario: [matrix] A rejected key leaves no trace in the UUID index
- **WHEN** `SALE` (`T1`, 1, `U1`) is rejected for `BODY_HASH_MISMATCH` and then uploaded correctly
- **THEN** the second answer SHALL be `ACCEPTED`

### Requirement: Row 5, a missing sequence is accepted with a gap
A first-time `SALE` above `mark + 1` SHALL be accepted, SHALL be answered `ACCEPTED_WITH_GAP`, and SHALL record the missing numbers as gaps as specified in `specs/sync-ack-and-high-water-mark`. The receiver SHALL NOT reject, hold or reorder later sales because of a gap.

#### Scenario: [matrix] Sequence jump is accepted with a gap
- **WHEN** `T1` has accepted sequences 1, 2, 3 and `SALE` (`T1`, 7, `U7`) is uploaded
- **THEN** the answer SHALL be `ACCEPTED_WITH_GAP` with `gap` `{missingCount: 3, ranges: [{from: 4, to: 6}]}`, `storedCount('SALE')` SHALL be 4, and no alert SHALL exist

#### Scenario: [matrix] Later sales after a gap are accepted
- **WHEN** after the previous scenario sequences 8 and 9 are uploaded
- **THEN** both answers SHALL be `ACCEPTED` and `openGaps` SHALL still be `[{from: 4, to: 6}]`

### Requirement: Row 6, a counter below the mark raises the rollback alert
The row is specified in `specs/sync-ack-and-high-water-mark` (requirement Counter recovery after a restore). The matrix suite SHALL include it so the six rows are checked as one table.

#### Scenario: [matrix] Counter below the mark
- **WHEN** `T1` has mark 7 and asks with `localLastSequence` 4
- **THEN** the answer SHALL carry `highWaterMark` 7 and one alert `COUNTER_ROLLBACK` with severity `MEDIUM` SHALL exist

#### Scenario: Matrix table is complete
- **WHEN** the test reads `ACCEPTANCE_MATRIX` of `packages/sync-core/conformance/matrix.ts`
- **THEN** it SHALL hold exactly 6 rows with the ids 1 to 6, each row SHALL name the test ids that prove it, and every one of those ids SHALL be in `CONFORMANCE_TEST_IDS`

### Requirement: Evaluation order and precondition checks
A receiver SHALL evaluate each item in this order: item size (`ITEM_TOO_LARGE`), body hash (`BODY_HASH_MISMATCH`), caller scope and store binding (`TERMINAL_NOT_IN_SCOPE`, `TERMINAL_STORE_MISMATCH`), row 2, row 3, row 4, the body validator (`VALIDATION_FAILED`, and `BODY_KIND_INVALID` for a `SALE` item whose body `kind` is not `SALE` or `RETURN`), then rows 1 and 5. The first check that fails decides the answer.

#### Scenario: [matrix] Size before hash
- **WHEN** an item of 262,145 bytes also has a wrong `bodySha256`
- **THEN** the answer SHALL be `ITEM_TOO_LARGE`

#### Scenario: [matrix] Hash before row 3
- **WHEN** `SALE` (`T1`, 1, `U9`) arrives with a wrong hash while (`T1`, 1, `U1`) is stored
- **THEN** the answer SHALL be `BODY_HASH_MISMATCH` and no alert SHALL exist

#### Scenario: [matrix] Row 2 before the validator
- **WHEN** an item already stored is replayed to a server whose validator now refuses every body
- **THEN** the answer SHALL be `ALREADY_KNOWN`

#### Scenario: [matrix] Body kind failure stores nothing
- **WHEN** the server is built with `saleKindValidator`, a new `SALE` item with body `{"kind":"REFUND"}` is rejected with `BODY_KIND_INVALID`, and the same key is uploaded again with body `{"kind":"RETURN"}`
- **THEN** the first answer SHALL be `REJECTED` with `BODY_KIND_INVALID` and the second `ACCEPTED`

#### Scenario: [matrix] Validator failure stores nothing
- **WHEN** a new key fails the body validator and is then uploaded again after the validator accepts
- **THEN** the first answer SHALL be `REJECTED` with `VALIDATION_FAILED` and the second `ACCEPTED`

### Requirement: Terminal to store binding
The first accepted item of a terminal in a tenant SHALL bind the terminal to the batch `storeId`. A later item of the same terminal under another store SHALL be answered `REJECTED` `TERMINAL_STORE_MISMATCH` with the alert of that name (severity `HIGH`) (OQ-E5-6).

#### Scenario: [matrix] Terminal moved to another store
- **WHEN** `T1` is bound to `STORE_1` and `asBranch(BR2, STORE_2)` uploads an item of `T1` with `storeId` `STORE_2`
- **THEN** the answer SHALL be `REJECTED` with `TERMINAL_STORE_MISMATCH` and one alert with severity `HIGH` SHALL exist

### Requirement: Tenant isolation
All state (keys, UUIDs, marks, gaps, alerts, claims) SHALL be partitioned by the tenant of the caller. The tenant SHALL come from the caller context only. One tenant's keys SHALL never produce an answer, alert or count in another.

#### Scenario: [isolation] Same key in two tenants
- **WHEN** `asTerminal(T1, STORE_1, TEN_A)` and `asTerminal(T1, STORE_1, TEN_B)` each upload `SALE` (`T1`, 1, `U1`)
- **THEN** both answers SHALL be `ACCEPTED`, each tenant's `storedCount` SHALL be 1, and no alert SHALL exist

#### Scenario: [isolation] A UUID collision across tenants is not a collision
- **WHEN** tenant A stores `U1` for `T1` and tenant B uploads `U1` for `T2`
- **THEN** the answer for tenant B SHALL be `ACCEPTED`

#### Scenario: [isolation] Marks and status are per tenant
- **WHEN** tenant A has mark 5 for `T1` and tenant B asks for the mark of `T1` and for the status of tenant A's keys
- **THEN** the mark SHALL be 0 and every status SHALL be `UNKNOWN`

#### Scenario: [isolation] Alerts carry their tenant
- **WHEN** a row 3 case happens in tenant A
- **THEN** the alert list of tenant B SHALL be empty and the alert of tenant A SHALL carry `tenantId` `TEN_A`

### Requirement: Alert record
An alert SHALL have `alertId` (UUID), `tenantId`, `storeId`, `terminalId`, `severity` (`HIGH` or `MEDIUM`), `code` (one of 7: `UUID_MISMATCH`, `UUID_REUSED_DIFFERENT_KEY`, `KEY_REUSED_DIFFERENT_PAYLOAD`, `COUNTER_ROLLBACK`, `LOST_SEQUENCE`, `GAP_CONTRADICTION`, `TERMINAL_STORE_MISMATCH`), `keyString` or null, `details` of strings and numbers (each string at most 128 characters), and `raisedAt`. It SHALL NOT contain a body, a body hash, a credential or a token. Alerts SHALL be delivered through the `AlertSink` port and deduplicated by (tenant, code, key string, or terminal and number for rows without a key).

#### Scenario: [alert] Alert has no secrets
- **WHEN** a row 3 alert is raised for an item whose body contains the text `body-probe-31`
- **THEN** `JSON.stringify(alert)` SHALL NOT contain `body-probe-31` or the item's `bodySha256`

#### Scenario: [alert] Severity table
- **WHEN** the test reads `ALERT_SEVERITY` of `src/contract`
- **THEN** it SHALL map `UUID_MISMATCH`, `KEY_REUSED_DIFFERENT_PAYLOAD`, `TERMINAL_STORE_MISMATCH` to `HIGH` and `UUID_REUSED_DIFFERENT_KEY`, `COUNTER_ROLLBACK`, `LOST_SEQUENCE`, `GAP_CONTRADICTION` to `MEDIUM`

#### Scenario: [alert] Sink failure does not lose the rejection
- **WHEN** the alert sink rejects its promise while a row 3 item is processed
- **THEN** the answer SHALL still be `REJECTED` with `UUID_MISMATCH`, and the alert SHALL be retried through `hooks.flushAlerts()` until it is delivered once

### Requirement: Durability before the acknowledgement
A stored item SHALL survive a receiver restart, and an acknowledgement SHALL be sent only after the commit.

#### Scenario: [durability] Restart keeps keys, marks and gaps
- **WHEN** sequences 1, 2, 3 and 7 are accepted, `restart()` runs, and the mark and the keys 1 and 7 are queried
- **THEN** the mark SHALL be 7, `openGaps` SHALL be `[{from: 4, to: 6}]`, and the status of the keys SHALL be `KNOWN`

#### Scenario: [durability] A failed commit stores no part of the batch
- **WHEN** `failNextCommit()` is set and a batch of 10 items is uploaded
- **THEN** the answer SHALL be 503 `UNAVAILABLE`, the mark SHALL be 0 and `storedCount('SALE')` SHALL be 0
