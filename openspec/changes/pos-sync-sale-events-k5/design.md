# Design: POS sync sale events K5 (P13)

Sources: `docs/pos-platform/01-functional-architecture.md` C5, C7, C8; `docs/pos-platform/02-technical-architecture.md` section 3.4 (K5 row), 6.5; `architecture.md` D-1, Shared contracts (K5 compatible, verify by a fake consumer in POS); frozen inputs of `proposal.md`. No tax or SII statement is made.

## Context

K5 is "events, at-least-once, consumers idempotent on the sale idempotency key". POS produces three event types: sale events (C7), return events (S-1 amendment A-12: a return is a `SALE`-kind upload whose body root `kind` is `RETURN`) and unknown-code events (C8). The master does not consume them yet, so this change proves the contract with a fake consumer and keeps the producer side complete: schema, outbox, relay.

## Goals / Non-goals

Goals: a closed contract with golden examples and consumer expectations; atomic outbox write inside the ingest transaction; deterministic event ids so a replayed upload or a re-published event is recognisable; a relay that never loses an event and may repeat one.
Non-goals: a real broker adapter, a consumer in the master, fiscal credit-note events (the fiscal document is the Signing Module's), stock logic, any change to E5 or P12 code outside the hook wiring.

## D1. Envelope (same shape as the K3 envelope of TENANT_ADMIN)

```
K5Envelope { eventId: uuid, eventType: 'pos.sale.completed' | 'pos.return.completed' | 'pos.unknown-code.scanned', tenantId: uuid,
             occurredAt: IsoTimestamp (UTC, ms, Z), version: 1, schemaVersion: 1, data: object }
```
`version` is the content version of the event instance and `schemaVersion` the schema generation, both 1. Closed (`additionalProperties: false`). `occurredAt` is the terminal's completion time for a sale or a return (`data.completedAt`) and the scan time for an unknown code.

## D2. Event ids (OQ-P13-1)

`eventId` is a UUID version 5 over the namespace `0b5e8b8e-52b1-4c7e-9b6e-4b5f0c6d2a11` and the name `<tenantId>:<eventType>:<keyString>`, where `keyString` is the E5 key string of the source item. The same source item always yields the same id, so a replayed batch or a re-mapped item cannot create a second event (`UNIQUE (tenant_id, event_id)` plus `ON CONFLICT DO NOTHING`), and consumers deduplicate on `eventId` (and on `data.keyString`, the sale idempotency key of the K5 row of doc 3). Vectors (recomputed with Node 22 `crypto` SHA-1 for this design):

| tenantId | eventType | keyString | eventId |
|---|---|---|---|
| `5b1f3c2e-8a44-4d7b-b2d1-000000000001` | `pos.sale.completed` | `SALE:10000000-0000-4000-8000-000000000001:42:00000000-0000-4000-8000-000000000042` | `e44f2396-10f1-5068-9ab8-c4715e91453d` |
| `5b1f3c2e-8a44-4d7b-b2d1-000000000001` | `pos.unknown-code.scanned` | `AUDIT_EVENT:10000000-0000-4000-8000-000000000001:7:00000000-0000-4000-8000-000000000007` | `5bdea468-0468-550b-9ecd-f0aceab06161` |

## D3. Event data

`pos.sale.completed` `data` (closed):

| Member | Type | Source in the sale body (finding F-1) |
|---|---|---|
| `storeId`, `terminalId` | uuid | the item row (`sync_item.store_id`, key `terminalId`), never the body |
| `saleId` | uuid | key `uuid` |
| `sequence` | integer >= 1 | key `sequence` |
| `keyString` | string 80 to 106 chars, prefix `SALE:` | `keyString` of the item. The shortest `SALE` key has a 1-digit sequence: `SALE:` 5 + terminal id 36 + `:` 1 + sequence 1 + `:` 1 + uuid 36 = 80 characters (the E5 example with a 2-digit sequence has 81); 106 is the E5 upper bound for every kind |
| `completedAt` | IsoTimestamp | body `completedAt` |
| `currency` | `^[A-Z]{3}$` | body `currency` |
| `lines` | 1 to 500 items `{lineNo (int >= 1), variantId (uuid), presentationId (uuid), quantityBase (DecimalString, base-unit quantity, C5), lineTotal (DecimalString)}` | body `lines[]` of the lines that count (voided lines are not in the sale body) |
| `total` | DecimalString | body `total` |
| `tenders` | 0 to 10 items `{method (^[A-Z][A-Z0-9_]{1,31}$), amount (DecimalString)}` | body `tenders[]`; `referenceText` is never copied (it is free text and the card-data rule of E4 cannot vouch for it) |

`pos.return.completed` `data` (closed): the same members as `pos.sale.completed` with the same sources, plus `originalSale` `{terminalId (uuid), sequence (integer >= 1), saleId (uuid)}` from the body `reference.originalSaleKey` (`terminalId`, `sequence`, `uuid`; P11 D1). The values keep the signs of the return body (P11): `lines[].quantityBase` and `lineTotal` and `total` are positive (the returned quantity and the credit amount), `tenders[].amount` are negative (refunds). The mapper does not change a sign (S-1 amendment A-28, sign convention of a return: positive lines and total, negative tender amounts; the fixtures of this change, the golden return example and the P11 body fixtures all follow it). The schema of `pos.return.completed` documents it in the `description` of `lineTotal`, `total` and `tenders[].amount` and in `README.md`, and constrains nothing. `keyString` has the same 80 to 106 character rule.

`pos.unknown-code.scanned` `data` (closed): `storeId`, `terminalId` (from the item row and key), `scannedAt` (body `at`), `normalizedCode` (string 1 to 64, body `payload.normalizedCode`), `symbology` (string 1 to 32 or null; the body member `payload.symbology` is a string or **absent**, as P01 `recordUnknownCodeScan` omits it when the scan has none; an absent member becomes `null` in the event, and a body that carries an explicit `null` is tolerated the same way), `keyString` (string 87 to 106 chars, prefix `AUDIT_EVENT:`: 12 + 36 + 1 + 1 + 1 + 36 = 87 with a 1-digit sequence).
The mapper reads only the paths in `contracts/k5/sale-body-expectation.json` (D7). A missing or mistyped path makes the item `UNMAPPABLE` with the reason `MISSING:<path>` or `TYPE:<path>`; it never throws.
Sizes: a sale of 500 lines is about 500 x 230 bytes = 115 KB, below the 262,144-byte item limit of E5 and the 6 MB Lambda limit; the `payload` column is `jsonb`.

## D4. Which items produce events (OQ-P13-2)

`SALE`-kind items give an event chosen by the body root member `kind` (amendment A-12, the same key string and gap rules for both): `kind` `SALE` gives `pos.sale.completed` and `kind` `RETURN` gives `pos.return.completed`. A `kind` that is missing or is another value (the ingest validator of P12 already rejects those with `BODY_KIND_INVALID`, so this only guards a body that bypassed it) makes the item `UNMAPPABLE` with `MISSING:kind` or `TYPE:kind`. Only `AUDIT_EVENT` items whose body `type` is `UNKNOWN_CODE_SCANNED` give `pos.unknown-code.scanned`. `TILL_EVENT` and `SIGNING_JOURNAL` give nothing in Phase 2. Only items newly stored by the request (not `ALREADY_KNOWN`) are mapped (the P12 hook contract), and a rejected item is never mapped.

## D5. Outbox table (changelog folder `events/`, file `0300-k5-outbox.sql`, tenant template, forced RLS, harness registration)

`k5_outbox(tenant_id, outbox_id bigint generated always as identity, event_id uuid, event_type text, version int, schema_version int, payload jsonb null, occurred_at timestamptz, status text ('PENDING','UNMAPPABLE'), unmappable_reason text null, source_key text, created_at, published_at timestamptz null, publish_attempts int default 0)`; pk `(tenant_id, outbox_id)`; unique `(tenant_id, event_id)`; partial index on `(outbox_id) WHERE published_at IS NULL AND status = 'PENDING'`. A trigger refuses any update other than `published_at` and `publish_attempts`. Rows with status `UNMAPPABLE` are never published and are listed by a read function for operations (no route). `outbox_id` is ascending but not gapless (identity values are consumed by rolled-back transactions), and consumers must not assume gaplessness; order is a courtesy, not a promise (K5 is at-least-once without ordering).

## D6. Relay

`publishPending({store, publisher, clock}, batchSize)` fetches up to `batchSize` (default 100) `PENDING` rows with `published_at IS NULL`, for one tenant, ordered by `outbox_id`, publishes each through `EventPublisher.publish(envelope)` in order, and marks `published_at` only after the publisher returned. The first failure stops the run, increments `publish_attempts` of that row and rethrows; later rows are not attempted, so one tenant's event does not overtake another of its own. A failed mark makes the next run publish the same event again with the same `eventId` and content. Cross-tenant reads need a platform-scoped read (finding F-3): a `SECURITY DEFINER` function `k5_tenants_with_pending(limit)` owned by the migrator and executable by the application role returns tenant ids with pending rows; the relay then calls `withTenant` per tenant. The function reads one column and returns no event content. A Lambda `k5Relay` runs on `rate(1 minute)` and loops over at most 20 tenants per invocation; `npm run k5:relay` runs one pass locally. Retention (OQ-P13-4): published rows older than 30 days are deleted by the same pass (`DELETE ... WHERE published_at < now() - interval '30 days'`); the same trigger refuses a DELETE of any row that is unpublished or published less than 30 days ago.

## D7. Sale body expectation (the reverse contract)

`contracts/k5/sale-body-expectation.json` lists the body paths the mapper reads with their JSON types: the root `kind` (string, `SALE` or `RETURN`, required; amendment A-12), `completedAt` (string, ISO), `currency` (string), `lines` (array) with `lineNo` (integer), `variantId`, `presentationId` (strings), `quantityBase`, `lineTotal` (strings), `total` (string), `tenders` (array) with `method`, `amount` (strings); for `kind` `RETURN` only (`appliesTo: ["RETURN"]`) `reference.originalSaleKey.terminalId` (string), `reference.originalSaleKey.sequence` (integer) and `reference.originalSaleKey.uuid` (string); and for the audit item `type` (string), `at` (string), `payload.normalizedCode` (string), `payload.symbology` (string, **optional**: absent when the scan has no symbology; P01 omits the member and does not write null, so the file types it as optional string and the mapper tolerates a null). This file is the single source: the mapper of this change loads its paths from it, and the tests of P01 (`buildSaleUploadBody`, `recordUnknownCodeScan`) read the same file from the repository path `contracts/k5/sale-body-expectation.json` instead of keeping a copy (P01 treats it as optional until this change is merged, then required). A body that satisfies it is mapped; P01 and P11 produce such bodies, or the mapping table of this file changes by a spec update. P20 reads the same paths for its reports.

## D8. Findings: needed but not in a frozen input

| # | Finding | Resolution |
|---|---|---|
| F-1 | E5 treats the sale body as opaque except the root `kind` (A-12) and P01 owns its shape, but K5 and P20 need `lines`, `total` and `tenders`. | D7 expectation file. The orchestrator must make P01 and P13 agree before wave 2 merges; until then the mapper tests use fixtures built from the expectation file and the real sale body is checked at P23. |
| F-2 | No change names the producer of `UNKNOWN_CODE_SCANNED` (`docs/pos-platform/03-phase1-product-master-data-model.md`, barcode resolution step 10: "an unknown-code event is sent when a connection exists (C8)"). | D4 default: an event log entry of type `UNKNOWN_CODE_SCANNED` uploaded as `AUDIT_EVENT`. P07 (checkout) must write it; recorded for the orchestrator. |
| F-3 | Reading pending rows across tenants conflicts with forced RLS and only `pos_sync_app` exists. | The `SECURITY DEFINER` function of D6, registered in the isolation harness as the platform-scoped read. |
| F-4 | AWS adapters are ports with local fakes (job rule), so no real publisher exists. | `EventPublisher` port, in-memory fake, local CLI. The SNS or SQS adapter is a later change. |

## Open questions (defaults used)

| Id | Question | Default taken |
|---|---|---|
| OQ-P13-1 | Event id | UUID v5 over tenant, event type and key string (D2) |
| OQ-P13-2 | Which kinds produce events | `SALE`, and `AUDIT_EVENT` of type `UNKNOWN_CODE_SCANNED` |
| OQ-P13-3 | Unknown-code event name | `pos.unknown-code.scanned`; producer type `UNKNOWN_CODE_SCANNED` |
| OQ-P13-4 | Retention of published rows | 30 days |
| OQ-P13-5 | Returns as events | Resolved by S-1 amendment A-12: `kind` `RETURN` gives `pos.return.completed` (own schema, same members plus `originalSale`). Fiscal credit-note documents are not events here |

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Sale or return body from P01 or P11 does not match D7 | Every sale becomes `UNMAPPABLE`, no events | Expectation file, fixtures, P23 check, `UNMAPPABLE` count in the report and a metric line |
| Hook failure after item insert | Whole request fails, terminal retries | Atomic by design; retry is safe (deterministic ids) |
| Large tenant floods the relay | Backlog | Batch 100, 20 tenants per pass, schedule every minute; backlog age is logged |
| Event shows data it should not | Privacy | Closed schema, `referenceText` excluded, privacy scan over schemas, examples and mapper output |

## Differences found by the build (closing session of 2026-12-23)

Found while closing the change (sections 4.6, 5 to 10); none touches a frozen contract (`contracts/k5` schemas, `contracts/sync-v1`, `vendor/k2`). The artifacts were edited first.

| # | Difference | Resolution |
|---|---|---|
| B-1 | D6 says each pass logs the age of the oldest pending row, but a pass whose publisher failed logged `null`: the age was taken from the batch result and the failure threw it away. The deployed function has no broker adapter (F-4), so this was the normal case of QA | the age is reported as soon as the rows are read; scenario and task 4.7 added |
| B-2 | The mutation spot check (5.3) found a rule no test pinned: `ON CONFLICT (tenant_id, event_id) DO NOTHING` of the outbox insert (a replay upload sends `ALREADY_KNOWN` items, so the hook never sees the same item twice) | a test runs the writer twice over the same items |
| B-3 | The leftover rows of four suites (see the step 6 report) | `emptySyncTables()` in `packages/sync-store-pg/conformance/pg-sync-factory.ts`, called in `afterAll` |
| B-4 | `fetchPending` selected `outbox_id::text` and ordered by `ORDER BY outbox_id`; PostgreSQL resolves a bare name that is both an output column and an input column to the output column, so the rows were sorted as text (`10` before `9`, `100` before `99`). The relay therefore published out of `outbox_id` order, and took the wrong rows when more than `batchSize` were pending, whenever ids crossed a power of ten. It showed once in about 40 database runs (the identity is never reset by a truncate) and was not found by the chaos test, whose ids are read in one batch | test with the identity restarted at 9 (red), then `ORDER BY k5_outbox.outbox_id`. D6 and the scenario "Ordered publication" were already right |
