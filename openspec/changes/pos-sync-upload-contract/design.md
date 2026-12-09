# Design: POS sync upload contract (E5)

Sources: `docs/pos-platform/02-technical-architecture.md` sections 6.3 (key and acceptance rule), 6.5 (upstream sync), 6.6 (recall claim row), 6.8 (crash recovery), 6.10 (layers L1 to L8), 8.1 (LAN authentication); `factory/jobs/027-phase2-pos-and-signing/architecture.md` D-1, D-5 (topology), R-3, R-4, R-9; `parallel-plan.md` sections 3.1, 3.3 (row 2), 6; the three frozen inputs named in `proposal.md`. Tax and SII statements: none are made in this change.

## Context

Section 6.5 fixes the shape of the upload (sequence order, bounded batches, answers per record, durable before ack, two ack levels, relay of keys and bodies unchanged, quarantine with a reason, retry with jitter). Section 6.3 fixes the key and the acceptance rule. `architecture.md` D-5 fixes the topology: terminal to branch server (ack level 1), branch server to cloud (ack level 2), same contract at both hops, and a store without a branch server uploads straight to the cloud.
E4 fixes the terminal side storage names (`UploadQueueRepository`, `ackLevel` 0, 1, 2) and leaves the wire names to this change (OQ-E4-5).

## Goals / Non-goals

Goals: one wire contract, answers a client can act on without reading server code, an acceptance matrix with fixed numbers, a suite every ingest runs, the recall claim, and a map of the eight duplicate layers to the tests that prove them.
Non-goals: the queue client (P14, lane L9 owns `src/client`; the jittered delay function is part of this contract, A-25), the cloud ingest and its SQL (P12), the branch relay (P15), the K5 sale event (P13, `contracts/k5/`), the status display, the token verifier (E1, `cloud-kit`), and the signing link of a sale (L6, MFL).

## D1. Version scheme and headers

`apiVersion` is the string `"1"` (a major only). Additive changes inside a major are optional response fields; clients ignore unknown response members. Requests are closed (`additionalProperties: false`), so a request field added later is a new major. Every request carries `X-Sync-Api-Version: 1`; every response carries `X-Sync-Max-Api-Version: 1` (the highest major the node speaks). The body of every request and response repeats `apiVersion`; a mismatch between header and body is `INVALID_REQUEST`.
A request whose major is not supported answers 426 `UNSUPPORTED_API_VERSION` with `supportedMajorVersions: [1]`. This is the pattern of the K4 feed (`X-Feed-Max-Schema-Version`, 426) and the "negotiate" row of risk R-4. The client treats 426 as a hold, not a rejection: it keeps queueing, keeps selling, shows "update required" and does not quarantine anything.

## D2. Routes (all under `/sync/v1`, JSON, UTF-8)

| # | Operation id | Method and path | Receivers | Purpose |
|---|---|---|---|---|
| 1 | `uploadBatch` | `POST /sync/v1/uploads` | branch, cloud | Batch upload with answers per key |
| 2 | `queryUploadStatus` | `POST /sync/v1/uploads/status` | branch, cloud | Level reached by each key (needed by D6) |
| 3 | `getHighWaterMark` | `GET /sync/v1/terminals/{terminalId}/high-water-mark?localLastSequence=<n>` | branch, cloud | Mark, open gaps, counter rollback check |
| 4 | `confirmGaps` | `POST /sync/v1/terminals/{terminalId}/gap-confirmations` | branch, cloud | Terminal says what each missing number was |
| 5 | `publishSuspendedSale` | `PUT /sync/v1/suspended-sales/{saleId}` | branch | Make a suspended sale visible to the store |
| 6 | `listSuspendedSales` | `GET /sync/v1/suspended-sales` | branch | Suspended sales of the caller's store |
| 7 | `claimSuspendedSale` | `POST /sync/v1/suspended-sales/{saleId}/claims` | branch | First claim wins |
| 8 | `releaseClaim` | `POST /sync/v1/suspended-sales/{saleId}/claims/{claimId}/release` | branch | Give the sale back |
| 9 | `completeClaim` | `POST /sync/v1/suspended-sales/{saleId}/claims/{claimId}/complete` | branch | The claimant finished the recall |

Routes 5 to 9 answer 404 `NOT_SUPPORTED` at a cloud receiver (the claim lives on the branch server, section 6.6). `contracts/sync-v1/routes.json` lists these 9 rows and is the only list; the in-memory server, the conformance suite and the later HTTP adapters read it.
Authentication is outside the contract (the transport adapter produces a `CallerContext`, D3). Every route needs a caller.

## D3. Caller context (authentication-neutral)

```ts
interface CallerContext {
  tenantId: Uuid;              // never read from a body
  storeId: Uuid;
  nodeType: 'terminal' | 'branch_server';
  nodeId: Uuid;                // terminal id, or the branch server provisioning id
}
```

Cloud adapters build it from the K2 device access token (E1: `tenant_id`, `store_id`, `node_type`, and `sub` equal to the terminal scope id for a terminal). Branch server adapters build it from the same K2 device access token plus the device-key proof `X-Device-Proof` that the terminal sends on the LAN (E1 D13, S-1 review decision: TLS is server-only with the server certificate pinned at enrolment, there is no LAN client certificate), so `nodeId` is always the token `sub`. The contract only requires the four fields. A terminal caller may upload and query only its own terminal id. A branch server caller may upload and query for any terminal of its own store. Everything is scoped by `tenantId`: the same terminal id in two tenants is two different terminals.

## D4. Keys, kinds, items

Terminal id: lowercase UUID v4 string (assumption OQ-E5-12: the registry id is the K9 `nodeId`, `format: uuid`). Sequence: integer, 1 to 9007199254740991. UUID: lowercase v4.

```
KeyParts   { terminalId: Uuid, sequence: integer >= 1, uuid: Uuid }
keyString  = kind + ":" + terminalId + ":" + sequence + ":" + uuid        // for example SALE:10000000-0000-4000-8000-000000000001:42:00000000-0000-4000-8000-000000000042 (81 characters; at most 106, the schema allows 128)
```

`keyString` is exactly the `idempotencyKey` stored in `UploadEntry` (E4), and the `SALE` key string is the sale key that the signing request key is derived from (L3; the derivation format is E7's). The kind is part of the string because E4 keeps one unique `idempotencyKey` across kinds and two kinds may share a sequence number.

Kinds (4): `SALE`, `TILL_EVENT`, `SIGNING_JOURNAL`, `AUDIT_EVENT` (section 6.5 rule 1). The key parts mean:

| Kind | `sequence` | `uuid` | Gap detection |
|---|---|---|---|
| `SALE` | `SaleRecord.sequence` (E4, per terminal, allocated with the sale) | `SaleRecord.saleId` | Yes (row 5) |
| `TILL_EVENT`, `SIGNING_JOURNAL`, `AUDIT_EVENT` | `EventLogEntry.seq` of the entry that records the event (E4 event log, one sequence for the terminal) | `EventLogEntry.eventId` | No: the event log sequence is shared by all kinds, so a hole in one kind is normal |

(OQ-E5-4: E4 gives till movements and fiscal journal entries no per-terminal sequence of their own, so the producer lanes write an event log entry for each and use its `seq` and `eventId`. Rows 1 to 4 and 6 apply to every kind; row 5 only to `SALE`.)

Item and request:

```
UploadItem {
  kind: 'SALE' | 'TILL_EVENT' | 'SIGNING_JOURNAL' | 'AUDIT_EVENT'
  key: { terminalId, sequence, uuid }
  createdAt: IsoTimestamp (UTC, milliseconds, Z)     // creation time at the terminal, informational
  bodySha256: string (64 lowercase hex)               // sha256 of the UTF-8 bytes of canonicalJson(body)
  body: JsonValue (object)                             // opaque to the matrix; immutable
}
UploadRequest { apiVersion: "1", batchId: Uuid, storeId: Uuid, items: UploadItem[1..100] }
```

`batchId` is a correlation id for logs and the alert record. It is not an idempotency key: replaying a batch with a new `batchId` and the same keys is safe and gives `ALREADY_KNOWN`. `storeId` must equal the caller's store (else 403 `STORE_MISMATCH`). The branch relay copies `key`, `createdAt`, `bodySha256` and `body` byte for byte (canonical JSON equality) and creates a new `batchId` only.
**D4a. Returns on the `SALE` kind (amendment A-12).** The upload kinds stay four. The body of a `SALE` item has the root member `kind`, `SALE` or `RETURN`; a return is a sale-aggregate document and takes the next terminal sequence, with the same key string and the same gap rules (row 5). `SALE_BODY_KINDS` in `src/contract` holds the two values. The ingest body validator (P12; `saleKindValidator` in the conformance fixtures) rejects any other value, a missing member or a non-string with `BODY_KIND_INVALID`, a rejection code of the existing rejected-with-code answer, so no schema or route changes. The default validator of the in-memory server still accepts every body. Consumers branch on `kind`: P01, P11, P12 (validator), P13 (`pos.sale.completed` and `pos.return.completed`), P20 (revenue).
`bodySha256` lets any hop detect a body changed in transit (`BODY_HASH_MISMATCH`) and lets the server tell a replay from a different body under the same key (D7, OQ-E5-5). `canonicalJson` is the function of `@cc-suit/store-ports` (E4, equal to the K4 function).

## D5. Answers

```
UploadResponse {
  apiVersion: "1", batchId, receiver: 'BRANCH' | 'CLOUD', receivedAt: IsoTimestamp, answers: Answer[]    // same length and order as items
}
Answer {
  kind, key,
  status: 'ACCEPTED' | 'ALREADY_KNOWN' | 'ACCEPTED_WITH_GAP' | 'REJECTED',
  ackLevel: 'NOT_ACKNOWLEDGED' | 'BRANCH_ACKNOWLEDGED' | 'CLOUD_ACKNOWLEDGED',   // the level this receiver knows for the key
  code?: RejectCode              // present only with REJECTED
  gap?: { missingCount: integer, ranges: { from: integer, to: integer }[1..20] }    // present only with ACCEPTED_WITH_GAP
  message?: string (max 200)     // human text, never a body, never a value of the item
}
```

HTTP status of a processed batch is 200 even when every answer is `REJECTED`. Per-key answers decide the client action:

| Answer | Client action | Queue call (E4 names) |
|---|---|---|
| `ACCEPTED` | Acknowledged at the answer's level | `markAcknowledged(entryId, level, at)` |
| `ALREADY_KNOWN` | Same as accepted. The level may be higher than the one the client expected (a replay after a lost answer) | `markAcknowledged(entryId, level, at)` |
| `ACCEPTED_WITH_GAP` | Same as accepted, and the client must answer the gap (D8) | `markAcknowledged`, then `confirmGaps` |
| `REJECTED` (any code) | Permanent. Move to the quarantine list and continue with the next entry | `quarantine(entryId, "<hop>:<code>", at)` |

Reject codes (9): `UUID_MISMATCH` (row 3), `UUID_REUSED_DIFFERENT_KEY` (row 4), `KEY_REUSED_DIFFERENT_PAYLOAD`, `BODY_HASH_MISMATCH`, `VALIDATION_FAILED` (a pluggable body validator of the receiver, for example the K5 or sale schema check of P12; the contract itself does not validate bodies), `BODY_KIND_INVALID` (A-12: the same validator, for a `SALE` item whose body root member `kind` is not `SALE` or `RETURN`; D4a), `TERMINAL_NOT_IN_SCOPE`, `TERMINAL_STORE_MISMATCH`, `ITEM_TOO_LARGE`.
`ackLevel` of a `REJECTED` answer is `NOT_ACKNOWLEDGED`.

## D6. Ack levels, wire names, status query

| E4 integer (`UploadEntry.ackLevel`) | Wire name | Meaning (doc 3 6.5 rule 4) | Who answers it |
|---|---|---|---|
| 0 | `NOT_ACKNOWLEDGED` | Not safe anywhere | none |
| 1 | `BRANCH_ACKNOWLEDGED` | Durable on the branch server, in its queue to the cloud | A receiver with role `BRANCH` after its write committed |
| 2 | `CLOUD_ACKNOWLEDGED` | Durable in the system of record | A receiver with role `CLOUD` after its write committed. A branch also reports it for a key the cloud has answered |

`ackLevelToWire(0|1|2)` and `ackLevelFromWire(name)` are the only mapping (in `src/contract`). A cloud receiver answers level 2 directly, so a terminal in a store without a branch server goes 0 to 2. The level only rises (E4 `ACK_LEVEL_DECREASE`): a client ignores an answer whose level is below the stored one.
The doc says the cloud-ack state reaches the terminal "on the next heartbeat". The K9 heartbeat acknowledgement (`CC_SUIT_TENANT_ADMIN/contracts/k9/heartbeat-ack.v1.schema.json`) has the members `type`, `schemaVersion`, `messageId`, `receivedAt` only and is owned by another unit, so per-key levels cannot ride on it. This contract therefore adds the **status query** (route 2): the terminal sends up to 500 keys it holds at level 1 and gets the level per key. Reading is by full key; a key with the same terminal id and sequence but another UUID is `UNKNOWN`, never a mismatch (the query makes no alert).

```
StatusRequest  { apiVersion: "1", keys: { kind, terminalId, sequence, uuid }[1..500] }
StatusAnswer   { kind, key, state: 'UNKNOWN' | 'KNOWN' | 'REJECTED', ackLevel, rejectedBy?: 'BRANCH' | 'CLOUD', code?: RejectCode }
```

`REJECTED` with `rejectedBy: 'CLOUD'` is how a branch tells a terminal that the cloud refused a key the branch had acknowledged at level 1.
**Queue semantics used by this contract** (now written in E4, `UploadQueueRepository`, S-1 review): `claimBatch` never returns an entry at level 1; an entry acknowledged at level 1 rests as `PENDING` until level 2 and is not uploaded again; the terminal reads such entries with `list('PENDING', {ackLevel: 1})` and polls the status query on their `scheduleRetry` time, default interval 30 seconds; a status answer `REJECTED` moves it to quarantine with reason `CLOUD:<code>`.

## D7. Quarantine reasons

`UploadEntry.quarantineReason` is a string with the exact form `<origin>:<CODE>`:

```
origin = BRANCH | CLOUD | LOCAL
CODE   = a reject code, 9 (origin BRANCH or CLOUD)  |  ITEM_TOO_LARGE | BODY_INVALID (origin LOCAL)
regex  = ^(BRANCH|CLOUD):(UUID_MISMATCH|UUID_REUSED_DIFFERENT_KEY|KEY_REUSED_DIFFERENT_PAYLOAD|BODY_HASH_MISMATCH|VALIDATION_FAILED|BODY_KIND_INVALID|TERMINAL_NOT_IN_SCOPE|TERMINAL_STORE_MISMATCH|ITEM_TOO_LARGE)$|^LOCAL:(ITEM_TOO_LARGE|BODY_INVALID)$
```

`BRANCH` or `CLOUD` is the receiver role that answered. `LOCAL:ITEM_TOO_LARGE` is a client check before sending (the body is over 262,144 bytes) and `LOCAL:BODY_INVALID` is a body the client cannot canonicalise. There is no quarantine for a transient fault: the head of the queue retries, a record is never dropped silently (6.5 rule 2). The regex admits 20 strings: 9 codes for each of the 2 receiver origins, and 2 local values. The regex is the authority.

## D8. High-water mark, counter recovery, gaps

`getHighWaterMark` answers:

```
HighWaterMarkResponse {
  apiVersion: "1", terminalId, receiver: 'BRANCH' | 'CLOUD',
  highWaterMark: integer >= 0         // highest accepted SALE sequence of this terminal at this receiver, 0 when none
  acceptedSales: integer >= 0         // number of accepted SALE keys of this terminal
  openGapCount: integer >= 0
  openGaps: { from: integer, to: integer }[0..20]   // numbers in state OPEN, ascending, compressed to ranges
  asOf: IsoTimestamp
}
```

Counter recovery rule (6.3, last paragraph) as a protocol: at each connection the terminal calls route 3 with `localLastSequence` (its `SaleRepository.getSequenceState(terminalId).lastSequence`). If `localLastSequence < highWaterMark` the server raises the alert `COUNTER_ROLLBACK` (severity MEDIUM, details `localLastSequence`, `highWaterMark`) and the terminal calls `raiseSequenceFloor(terminalId, highWaterMark)` and writes the event log record in the same transaction (E4 D3). If both a branch server and the cloud are reachable the terminal uses the larger of the two marks (a rebuilt branch database may be behind the cloud). A branch server may answer with `max(own mark, last cloud mark it holds)` but is not required to.
The mark is monotonic per (tenant, terminal) and never falls. Rejected keys do not move it.

Gap rule (row 5). A `SALE` with sequence `s` for a terminal whose mark is `m`, accepted for the first time:
- `s = m + 1`: `ACCEPTED`, mark `s`.
- `s > m + 1`: `ACCEPTED_WITH_GAP`, mark `s`, the numbers `m+1 .. s-1` become gaps in state `OPEN` (stored as ranges, so a jump of 1,000,000 stores one range). The answer lists up to 20 ranges (the first 20 of all OPEN ranges of the terminal) and the total `missingCount`.
- `s <= m` and `s` is an OPEN or `PENDING` gap number: `ACCEPTED`, the gap number is `FILLED` (no gap member in the answer).
- `s <= m` and `s` is neither accepted nor an open gap number (it was closed by a confirmation, D8 table): `ACCEPTED` and the alert `GAP_CONTRADICTION` (MEDIUM): the terminal said the number was not a sale and then sent a sale.

Gap confirmation (route 4): `{apiVersion, confirmations: {sequence, resolution}[1..100]}`; answers `{sequence, outcome}` with outcome `RECORDED`, `NOT_A_GAP` (the number is accepted or above the mark) or `ALREADY_RESOLVED`.

| `resolution` | Meaning at the terminal (E4 `SaleRepository` states) | Gap state after |
|---|---|---|
| `CANCELLED` | `findByKey(terminalId, s)` returns status `CANCELLED` | `CLOSED` |
| `NOT_COMPLETED` | The row is `DRAFT` or `SUSPENDED`, still local | `PENDING` (stays a gap, not asked again until it changes) |
| `QUEUED` | Completed and in the upload queue (state `PENDING`, `IN_FLIGHT`) | `PENDING` |
| `QUARANTINED` | Completed, the queue entry is quarantined | `CLOSED` |
| `LOST` | No row at all (a restored or damaged terminal, risk R-9) | `LOST` and the alert `LOST_SEQUENCE` (MEDIUM, details `sequence`) |

Only `OPEN` numbers are listed in `openGaps`, so the terminal confirms each number once. The gap list is operational data for the supervisor view and the alert feed; it blocks nothing: later sales are accepted (6.3: "accept what arrived").

## D9. Acceptance matrix (the six rows)

Evaluation of one `UploadItem` of tenant `A` and the caller's checks, in this order. Steps 1 to 3 are precondition checks; steps 4 to 9 are the matrix.

1. Body size over 262,144 bytes (canonical JSON, UTF-8): `REJECTED ITEM_TOO_LARGE`, no alert.
2. `sha256(canonicalJson(body)) != bodySha256`: `REJECTED BODY_HASH_MISMATCH`, no alert.
3. Scope: terminal caller and `key.terminalId != nodeId`: `REJECTED TERMINAL_NOT_IN_SCOPE`. A terminal first seen in this tenant is bound to the batch `storeId`; later items of that terminal from another store: `REJECTED TERMINAL_STORE_MISMATCH` with the alert `TERMINAL_STORE_MISMATCH` (HIGH) (OQ-E5-6).
4. **Row 2** exact key known (kind, terminal id, sequence, UUID): equal `bodySha256` gives `ALREADY_KNOWN` and nothing else changes (no alert, no new write); different `bodySha256` gives `REJECTED KEY_REUSED_DIFFERENT_PAYLOAD` and the alert of that name (HIGH) (OQ-E5-5, an addition to the 6.3 table that the table's wording "do nothing else" does not cover).
5. **Row 3** same kind, terminal id and sequence known with another UUID: `REJECTED UUID_MISMATCH`, alert `UUID_MISMATCH` (HIGH, "cloned, restored or tampered terminal"). If the item's UUID is also known under another key, row 3 still wins and the alert details carry `alsoUuidReused: 1`.
6. **Row 4** UUID known (any kind) for this tenant with another terminal id or sequence: `REJECTED UUID_REUSED_DIFFERENT_KEY`, alert `UUID_REUSED_DIFFERENT_KEY` (MEDIUM, "software defect or tampering").
7. Pluggable body validator (default accepts): failure gives `REJECTED VALIDATION_FAILED`, no alert. For a `SALE` item the sale body validator also checks the body root member `kind` (D4a) and a failure gives `REJECTED BODY_KIND_INVALID`, no alert.
8. **Row 1 and row 5** new key: store it (durably, D10), and answer `ACCEPTED` or, for `SALE` above `mark + 1`, `ACCEPTED_WITH_GAP` (D8).
9. **Row 6** is the route 3 rule (D8): `localLastSequence < highWaterMark` raises `COUNTER_ROLLBACK`.

Alerts are deduplicated by (tenant, alert code, key string, or terminal id for row 6 and `LOST_SEQUENCE` with the number): the same condition replayed 50 times raises one alert. The alert has `alertId`, `tenantId`, `storeId`, `terminalId`, `severity` (`HIGH`, `MEDIUM`), `code`, `keyString` (or null), `details` (strings and numbers only, at most 128 characters, never a body), `raisedAt`. Alerts go to an `AlertSink` port (`raise(alert): Promise<void>`); where the cloud sink delivers them is P12's.
Rows are evaluated independently per (tenant, kind, terminal).

## D10. Durability, ordering, batches

- A receiver answers `ACCEPTED`, `ACCEPTED_WITH_GAP` or `ALREADY_KNOWN` only after the write is committed (6.5 rule 4). If the commit fails the whole request answers 503 `UNAVAILABLE` and nothing from that batch remains visible (all or nothing per request for the commit; the answers per key still describe each item when the commit succeeds). A batch is evaluated in item order; two items with the same key in one batch give `ACCEPTED` then `ALREADY_KNOWN`.
- Clients send items in ascending `sequence` per terminal. The server does not require it (a retry may arrive out of order, the gap rules cover it).
- Limits: 100 items, 1,048,576 bytes of request body (413 `BATCH_TOO_LARGE` when over), 262,144 bytes per item body, 500 keys per status query, 100 confirmations per request, 20 ranges per answer. A receiver may accept more but never less; it advertises its limits in `X-Sync-Max-Batch-Items` and `X-Sync-Max-Batch-Bytes` on the upload response so the client can use the smaller of the two it knows. These numbers are defaults (OQ-E5-3): 1 MiB is one sixth of the 6 MB limit of a synchronous Lambda response and request, and 100 items keeps one transaction short.
- Retry classes of a whole request (client rule, `RETRY_CLASS` constant):

| Outcome | Class | Client action |
|---|---|---|
| Network failure, timeout, 502, 503, 504, 429 | `TRANSIENT` | Stop the head of the queue, back off, retry the same keys. Honour `Retry-After` if larger than the computed delay |
| 401 | `REFRESH` | Get a new token (the cloud) or, on the LAN, check the clock and rebuild the proof, retry once at once, then back off |
| 426 | `HOLD` | Keep queueing, show "update required", retry on the normal schedule |
| 400, 403, 404, 413 | `DEFECT` | Do not retry the same request; 413 means split the batch by half; others raise a local error entry. Never quarantine items for a whole-request failure |
| 200 | processed | Per-key table of D5 |

- Backoff constants and `fullJitterDelayMs(attempt, random)` (S-1 amendment A-25; the client that calls it is P14): base 1,000 ms, factor 2, cap 300,000 ms, full jitter (delay = random integer from 0 to `min(300000, 1000 * 2^(attempt-1))`), reset to attempt 1 after any 200. Ceilings by attempt: 1: 1,000; 2: 2,000; 3: 4,000; 4: 8,000; 5: 16,000; 6: 32,000; 7: 64,000; 8: 128,000; 9: 256,000; 10 and later: 300,000.

## D11. Errors (whole request)

`ErrorBody { apiVersion: "1", code, message (max 200), retryAfterSeconds?: integer, supportedMajorVersions?: integer[] }` with 10 codes: `INVALID_REQUEST` (400), `UNAUTHENTICATED` (401), `FORBIDDEN` (403), `STORE_MISMATCH` (403), `NOT_FOUND` (404), `BATCH_TOO_LARGE` (413), `UNSUPPORTED_API_VERSION` (426), `THROTTLED` (429), `UNAVAILABLE` (503), `NOT_SUPPORTED` (404, routes 5 to 9 at a cloud receiver). Messages never echo request values.

## D12. Recall claim

Store-wide recall exists because a suspended sale is local to the terminal that suspended it (section 6.5 rule 1) and 6.6 allows another terminal to recall it when the branch server is reachable. Protocol (routes 5 to 9, branch only):

- `publishSuspendedSale`: the suspending terminal PUTs `{apiVersion, saleId, terminalId, sequence, suspendedAt, version, summary}` where `summary` is an object of at most 4,096 bytes (cashier-visible: lines count, total, label) and `version` is an integer that increases at each suspend. Same `saleId` with a lower or equal `version` answers 200 and changes nothing. Only the owning terminal (`terminalId` equals the caller's node id) may publish. The published copy is a recall index, not a sale: it never enters the exactly-once matrix and has no ack level.
- `claimSuspendedSale`: body `{apiVersion, claimId (Uuid chosen by the caller), terminalId}`. First claim on a sale with no live claim answers 200 `{outcome: 'GRANTED', claim}`. The same `claimId` again answers 200 `{outcome: 'ALREADY_HELD_BY_YOU'}`. A claim by another terminal while a live claim exists answers **409** with `{outcome: 'DENIED', holderTerminalId, claimedAt, leaseExpiresAt}`: first claim wins and the second terminal is told who holds it. A claim on an unknown sale is 404 `NOT_FOUND`.
- A claim is a lease: `leaseSeconds` 900 (OQ-E5-7), returned as `leaseExpiresAt`. After expiry the next claim is granted and the old claim state becomes `EXPIRED`. Renewal is a new claim with the same `claimId` before expiry (`ALREADY_HELD_BY_YOU`, lease extended from now).
- `releaseClaim` (holder only): state `RELEASED`, the sale is claimable again. `completeClaim` (holder only): state `COMPLETED`, the published sale is removed from the list. Another caller gets 403 `FORBIDDEN`.
- `listSuspendedSales` returns the store's published sales that are not `COMPLETED`, each with `saleId`, `terminalId`, `suspendedAt`, `version`, `summary` and `claim` (`null`, or `{holderTerminalId, claimedAt, leaseExpiresAt}`), at most 200, ordered by `suspendedAt` then `saleId`.
- Offline rule (6.6): a terminal that cannot reach the branch server recalls only sales it suspended itself and takes no claim. This is client behaviour (P08, P14, P15), recorded here so the conformance suite can state it as a documented limitation: the contract cannot prevent two completions of one basket when the original terminal resumes offline while another terminal holds the claim. The claimant's new sale is a new sale with a new key; the recalled sale's own key is retired by the original terminal (cancelled, its number stays and is confirmed as `CANCELLED` in the gap protocol). The residual double-completion risk is listed in the risks table.

## D13. In-memory server and conformance suite (summary, details in the capability)

`packages/sync-core/conformance/` (outside `src/`, never bundled): `createInMemorySyncServer({role, now, limits, alertSink, bodyValidator})` implementing the nine operations; `runSyncConformance(name, factory, options)`; `CONFORMANCE_TEST_IDS`; a chaos transport; a test-only reference driver over `createInMemoryStore` of E4 (the real `UploadQueueRepository`); 8 mutants. The server holds its state in memory per tenant and supports `restart()` over the same state to stand in for a process restart.

## D14. Duplicate protection layers

`contracts/sync-v1/duplicate-layers.json` lists the 8 layers of section 6.10 with the owner change and the proof. L4 and L5 are proved here. The others are proved by their owners and the registry holds the id of the test that will prove them, checked by name at P23 time (not here, because those changes do not exist yet). See capability `sync-duplicate-protection-layers`.

## D15. Package layout

```
contracts/sync-v1/
  README.md                       routes, kinds, answer table, error table, version rules
  routes.json                     the 9 operations of D2
  schemas/*.schema.json           JSON Schema draft-07, closed (see capability sync-wire-contract for the list)
  examples/*.json                 one valid example per schema and 12 invalid ones
  vectors/keys.json               key string, sha256 and ack level mapping vectors
  propagation-budget.vectors.json  A-13: vector table of propagationBudget and maxTerminalPollSeconds (owned by lane 0A, run by P17 and P18)
  duplicate-layers.json           L1 to L8 registry
  MANIFEST.json                   sha256 of every file above
packages/sync-core/
  src/contract/                   browser-safe constants and types: kinds, key helpers, enums, ackLevel mapping, limits, RETRY_CLASS, retry constants, quarantine reason parser, propagation-budget.ts (A-13)
  conformance/                    in-memory server, suite, chaos transport, reference driver, mutants/ (outside src)
scripts/check-sync-contract.mjs   schemas compile, examples valid or invalid as named, manifest matches, routes and error tables agree with the schemas
```

## D16. Propagation budget function (amendment A-13)

`packages/sync-core/src/contract/propagation-budget.ts` exports `propagationBudget(input)`, `maxTerminalPollSeconds(input)` and `PROPAGATION_TARGET_SECONDS` (20); `contracts/sync-v1/propagation-budget.vectors.json` holds the vectors. Lane 0A owns both. The rule is doc 3 section 6.12: `branchPoll + branchPullApply + terminalPoll + terminalPullApply + margin <= target`, with the two branch terms 0 for a store without a server. The formula and the five vectors are those of P17 D5 (the server owns the K9 poll interval) and P18 D3, written here once:

| Case | branchPoll | branchPullApply | terminalPoll | terminalPullApply | margin | total | result |
|---|---|---|---|---|---|---|---|
| defaults | 5 | 2 | 5 | 2 | 3 | 17 | ok, slack 3 |
| doc budget shares as measured values | 5 | 6 | 5 | 6 | 3 | 25 | not ok, shortfall 5 |
| doc example, 1 s pull and apply | 7 | 1 | 8 | 1 | 3 | 20 | ok, slack 0 |
| one second over | 7 | 1 | 9 | 1 | 3 | 21 | not ok, shortfall 1 |
| store without a server | 0 | 0 | 5 | 2 | 3 | 10 | ok, slack 10 |

`maxTerminalPollSeconds` vectors (P18 D3): LAN defaults 8, direct defaults 15, doc shares 0. Invalid terms (negative, fractional, non-number, missing) throw `RangeError` naming the term. P17 and P18 import the function and run the same vector file; neither re-implements it (their own `checkPollBudget` and `timing.ts` copies are removed from those changes by their owner).

## S-1 amendment log (S-3 pass, 2026-12-04; additive, contract version stays 1.x)

| Amendment | Where in this change |
|---|---|
| A-12 returns on `SALE` | D4a, D5 (9 reject codes), D7 (20 quarantine strings), D9 step 7; `sync-wire-contract` (SALE body kind requirement, 7 scenarios), `sync-ack-and-high-water-mark` (20 strings), `sync-ingest-acceptance-matrix` (order and 1 scenario) |
| A-13 propagation budget | D15 layout, D16; `sync-wire-contract` (budget requirement, 5 scenarios) |

## Build order

`parallel-plan.md` listed E3, E5, E4 and `architecture.md` lists E5 as depending on E3 only; the plan now says E3, E4, E5. This change never imports E4 code at runtime. It names the E4 queue methods and records, and one test (task 2.5) checks the names by importing the types of `@cc-suit/store-ports`, and the reference driver (task 11) uses `createInMemoryStore`. Both need E4 built. Order for lane 0A, decided by the S-1 review: E3, E4, E5 (same as OQ-E4-7, closed). E4 is merged into the lane branch before this change starts, so no task waits.

## Needed but not in a frozen input

1. **Per-key acknowledgement transport.** The doc sends the cloud ack "on the next heartbeat". The K9 heartbeat acknowledgement cannot carry it (checked members above). Resolution inside this contract: the status query (route 2). No K9 change is needed; if the K9 owner later adds it, route 2 stays valid.
2. **Terminal registry at ingest.** No frozen input gives the ingest an authoritative terminal to store mapping (K3 is not consumed in Phase 2, `architecture.md` shared contracts). Default: bind at first accepted item (D9 step 3). P12 may add a registry check as a stricter `bodyValidator`-like port by a spec update.
3. **Event log keys for non-sale kinds.** E4 till movements (`movementId`, no sequence) and fiscal journal entries (`idempotencyKey`, no sequence) lack a per-terminal monotonic number. D4 uses event log `seq` and `eventId`. The producing lanes (P09, P24) must write the event log entry. E4 does not need a change; P09 and P24 must be told (finding for the orchestrator).
4. **Fiscal request key derivation (L3).** E7 owns the format. This change only guarantees that the `SALE` key string is stable and unique. If E7 needs a different input, the derivation changes in E7, not here.
5. **LAN authentication (resolved).** E1 D13 fixes the model: K2 access token plus `X-Device-Proof`, server-only TLS with a pinned server certificate, no client certificate. This change needs only the `CallerContext` four fields, which the LAN verifier builds from the token claims (`tenant_id`, `store_id`, `node_type`, `sub`).
6. **Alert destination.** Neither K9 nor K3 carries sync alerts. `AlertSink` is a port; P12 decides storage and display (the supervisor view of risk R-3). No frozen input is blocked.
7. **E4 upload queue semantics for level 1 (resolved).** E4 now states: `claimBatch` excludes level-1 entries, `quarantine` works at any level and keeps the level, `list` takes an `ackLevel` filter, `counts()` has `awaitingCloud`. This change adds no further request to E4.
8. **Subpath aliases.** `@cc-suit/sync-core/conformance` (and `/contract`, if consumers want them apart from the root barrel) are not in the E3 alias list (13 aliases, one per workspace). `tsconfig.paths.json` is orchestrator-owned. Default: the barrel of `sync-core` re-exports `./contract`; consumers import the suite through a second alias `@cc-suit/sync-core/conformance`, which E3 now includes in its alias list (S-1 review, resolved; OQ-E5-13).

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-E5-1 | The plan and `architecture.md` R-3 say "six-row acceptance table of doc 3 section 6.3". The table in 6.3 has five rows. | Five rows plus the high-water-mark counter rule of the same section as row 6 (D9). Accepted by the S-1 review: the paragraph after the table of section 6.3 states the rule, so the six rows are consistent with the document; `parallel-plan.md` wording corrected | Add or drop a row: one matrix entry, one conformance block, one mutant |
| OQ-E5-2 | Wire names of the ack levels | `NOT_ACKNOWLEDGED`, `BRANCH_ACKNOWLEDGED`, `CLOUD_ACKNOWLEDGED` | Change the mapping table and 3 schemas |
| OQ-E5-3 | Batch limits | 100 items, 1,048,576 bytes, 262,144 per item | Constants in `src/contract/limits.ts` and `routes.json`; no code change elsewhere |
| OQ-E5-4 | Keys of the non-sale kinds | Event log `seq` and `eventId` | A per-kind sequence in E4; the key table of D4 changes |
| OQ-E5-5 | Same full key, different body | Reject `KEY_REUSED_DIFFERENT_PAYLOAD`, alert HIGH | Answer `ALREADY_KNOWN` as the table says literally; one row of the matrix |
| OQ-E5-6 | Terminal to store binding at ingest | First accepted batch binds | Registry lookup replaces step 3 |
| OQ-E5-7 | Recall claim lease | 900 seconds | One constant |
| OQ-E5-8 | Severities | Row 3, payload reuse, store mismatch HIGH; row 4, rollback, lost sequence, gap contradiction MEDIUM | Constants in the alert table |
| OQ-E5-9 | Cloud ack to the terminal without the heartbeat | Status query (route 2), accepted by the S-1 review in place of per-key acks in K9. Doc 2 section 6.5 sequence diagram still says "on the next heartbeat": a doc update item, not a contract change | Heartbeat carrying a level, if the K9 owner agrees |
| OQ-E5-10 | Gap confirmation as a route | Route 4 | The doc says "ask the terminal to confirm"; the form is open |
| OQ-E5-11 | Version scheme | Single integer major | Add a minor with a negotiated header |
| OQ-E5-12 | Terminal id format | Lowercase UUID v4 | Relax the schema pattern to the registry format |
| OQ-E5-13 | Subpath aliases | `@cc-suit/sync-core/conformance` is in the E3 alias list (closed) | None |

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Three lanes read the contract differently (R-3) | Double or lost sale | One suite, answers with fixed numbers, mutants prove the suite detects errors |
| A mutant is too weak to prove anything | False confidence | Each mutant has a manifest of the ids it must fail; the self-test checks the listed ids, not "at least one" only |
| The in-memory server is more forgiving than PostgreSQL (unique keys, locks) | P12 passes the suite and fails in production | The suite has no in-memory-only assumption; P12 runs it on `sync-store-pg`; chaos scenarios include concurrent batches of the same keys (two parallel uploads of the same 50 keys give 50 `ACCEPTED` and 50 `ALREADY_KNOWN` in total) |
| Version skew (R-4) | A lane cannot sell or sign | 426 plus `X-Sync-Max-Api-Version`, the hold rule, skew scenarios in the suite |
| Recall double completion when the original terminal resumes offline | One basket sold twice | Documented limit (D12), supervisor review through the claim state `COMPLETED` versus the original sale's upload; no claim is taken offline by design |
| Gap list grows without bound after a restore | Large rows, slow answers | Ranges, 20 per answer, `LOST` closes numbers in bulk |
| Alert flood from a looping terminal | Noise hides a real alert | Deduplication by (tenant, code, key) |

## Lane gate findings (lane 0A, 2026-12-09)

Report: `factory/jobs/027-phase2-pos-and-signing/reports/lane-0A-gate.md`.

- Conformance on the in-memory server: 203 tests in the two roles (`in-memory-cloud`, `in-memory-branch`), 8 of 8 mutants caught, chaos over 20 seeds, kill-at-every-await sweep, `@cc-suit/sync-core` 473 tests in 36 suites. Hand mutations (row 3 answering `ALREADY_KNOWN`, gap rule `>` to `>=`, level 2 from the branch, tenant dropped from the state) each failed the suite and were restored.
- `spec-ids.test.ts` and `layer-registry.test.ts` pass with `SPEC_ROOT` set to the specifications workspace root (`.../CC_SUIT_SPECS`). With `SPEC_ROOT` pointing at `openspec/changes` they fail with ENOENT (the layer test also reads `docs/pos-platform/02-technical-architecture.md` from that root). The brief's wording of the variable was wrong, the tests are right.
- The scenario "No IO" was checked by running the unit project with none of this project's containers running; the network itself was not disabled.
- `CLAUDE.md` got the sync contract paragraph (task 17.1).
