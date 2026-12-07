# Capability: replica-apply-rule

`packages/replica-client`. The K4 apply rule, hash check, cursors, reset, 426, store binding and the HTTP transport. Design D1 to D5.

## ADDED Requirements

### Requirement: A page is applied in one local transaction
`syncOnce` SHALL apply each page (the records and the cursor state, whose `appliedSeq` is the applied sequence, amendment A-3) in one `store.transaction`, SHALL apply a record only when its `rowVersion` is higher than the held one, and SHALL leave the replica and the cursor unchanged when any write of the page fails.

#### Scenario: Newer applies, equal and older do not
- **WHEN** three rows are held at version 5 and a delta page carries one entry for each of them with versions 4, 5 and 6
- **THEN** `records` SHALL be 1 and `stale` SHALL be 2 in the result

#### Scenario: Kill at every write
- **WHEN** a delta page of 500 entries is applied against `createInMemoryStore` with `FaultPlan.failOnWriteNumber(n)` for every n from 1 to 501
- **THEN** in all 501 runs the replica and the cursor state SHALL equal their state before the page, and a rerun without a fault SHALL apply all 500 entries and move the cursor to `nextCursor`

#### Scenario: Retry after a failed apply
- **WHEN** the page of the previous scenario is applied again after a fault
- **THEN** the replica SHALL hold 500 records and no record SHALL be duplicated

#### Scenario: Cursor moves only with its page
- **WHEN** a transport serves two delta pages and the second page's transaction fails
- **THEN** the stored cursor SHALL be the `nextCursor` of the first page

### Requirement: The hash of every page is verified
The client SHALL recompute the content hash of each page with `sha256Hex(canonicalJson(page without contentHash))`, SHALL discard a page that does not match and request it again up to 3 times (4 requests), and SHALL stop with outcome `HASH_FAILED` and no state change when the bound is reached.

#### Scenario: One bad page then a good one
- **WHEN** the transport answers a delta page with a wrong hash once and then the correct page
- **THEN** the outcome SHALL be `APPLIED`, `rejectedPages` SHALL list 1 hash, and the transport SHALL have received 2 requests for that cursor

#### Scenario: Four bad pages
- **WHEN** the transport always answers a wrong hash
- **THEN** the outcome SHALL be `HASH_FAILED`, the transport SHALL have received 4 requests, and the replica and the cursor state (including `appliedSeq`) SHALL be unchanged

#### Scenario: The fixtures verify
- **WHEN** each page of `vendor/k4/contracts/k4/fixtures/` that has a `contentHash` is checked with the client's function
- **THEN** every hash SHALL match the fixture

### Requirement: Snapshot, resume and delta
With no cursor the client SHALL pull a snapshot page by page keeping `mode: SNAPSHOT` and the `nextPageToken` in the cursor state; after a kill it SHALL resume from the stored token; on the last page it SHALL switch to `mode: DELTA` with the page's cursor and set `appliedSeq` to the snapshot label; it SHALL keep no reserved replica record; later runs SHALL pull deltas from the cursor.

#### Scenario: Three-page snapshot
- **WHEN** a snapshot of 3 pages of 500 records with label 120 is pulled
- **THEN** the replica SHALL hold 1,500 records, the cursor state SHALL be `DELTA` with the snapshot cursor, and `appliedSeq` SHALL be 120

#### Scenario: Killed after page 2
- **WHEN** the store is closed after page 2 is committed, reopened and `syncOnce` runs
- **THEN** the transport SHALL receive a request with the page 2 `nextPageToken` and not a request without a token, and the final replica SHALL hold 1,500 records

#### Scenario: Selling data before the snapshot ends
- **WHEN** the first snapshot is at page 2 of 3
- **THEN** the cursor state SHALL have `mode` `SNAPSHOT` and `appliedSeq` 0, so the freshness level SHALL be `NEVER_SYNCED`, and the replica SHALL hold no record whose `entityType` starts with `REPLICA_`

#### Scenario: Delta with tombstones
- **WHEN** a delta page of 40 entries (30 `UPSERT`, 10 `RETIRE`) is applied
- **THEN** the 10 retired rows SHALL be stored with `retired` true and `findBarcodes` SHALL not return a retired barcode

#### Scenario: Empty delta confirms freshness
- **WHEN** a verified delta page has no entries and `hasMore` false
- **THEN** the outcome SHALL be `UP_TO_DATE`, the cursor state's `appliedAt` SHALL be the injected clock's time, and the replica SHALL be unchanged

### Requirement: Reset on an old or advanced cursor
A snapshot reply (`mode: SNAPSHOT`, `reason` `CURSOR_TOO_OLD` or `CURSOR_AHEAD`) SHALL be verified (outer and inner hash) and applied as a snapshot over the held rows. The replica SHALL never be cleared by the client.

#### Scenario: Too old
- **WHEN** the master answers the delta request with a snapshot reply for a replica of 1,500 records
- **THEN** the outcome SHALL be `RESET_APPLIED`, the record count SHALL never fall below 1,500 during the run (checked after each page), and `appliedSeq` SHALL equal the new label

#### Scenario: Cursor ahead
- **WHEN** the reply reason is `CURSOR_AHEAD` and the new label (90) is below the held `appliedSeq` (123)
- **THEN** `appliedSeq` of the cursor state SHALL become 90 (the state is overwritten, no record version is involved) and `masterVersion` SHALL read `"90"`

#### Scenario: Inner page hash wrong
- **WHEN** the inner snapshot page of a reply has a wrong hash
- **THEN** it SHALL be retried by the same bound and, failing that, the outcome SHALL be `HASH_FAILED` with no state change

### Requirement: Schema window and 426
The client SHALL send `X-Feed-Max-Schema-Version` equal to the highest version it supports, SHALL answer a 426 `UPGRADE_REQUIRED` with outcome `UPDATE_REQUIRED` and no state change, and SHALL treat a page whose `schemaVersion` is outside its window the same way.

#### Scenario: 426
- **WHEN** the transport answers 426 with `details.servedVersions` `{min: 2, max: 3}`
- **THEN** the outcome SHALL be `UPDATE_REQUIRED`, the replica and the cursor SHALL be unchanged and `status().updateRequired` SHALL be true

#### Scenario: Header sent
- **WHEN** the HTTP transport is built with `maxSchemaVersion` 1 and a request is made
- **THEN** the request SHALL carry `X-Feed-Max-Schema-Version: 1`

#### Scenario: Selling continues
- **WHEN** `UPDATE_REQUIRED` is the last outcome and the age is 10 minutes
- **THEN** `canSell` SHALL be true

### Requirement: Store binding and page validation
A page whose `storeId` differs from the client's SHALL be refused with `STORE_MISMATCH` and nothing SHALL be written. An entry that fails validation SHALL make the page `INVALID_PAGE` with nothing written.

#### Scenario: Another store's page
- **WHEN** the client for `store-1` receives a page with `storeId` `store-2`
- **THEN** the outcome SHALL be `STORE_MISMATCH` and `count()` SHALL be unchanged

#### Scenario: Bad record in the middle
- **WHEN** entry 300 of 500 has `rowVersion` 0
- **THEN** the outcome SHALL be `INVALID_PAGE` and none of the 500 SHALL be stored

#### Scenario: Applied sequence lives in the cursor state
- **WHEN** a delta page with entries of `seq` up to 130 is applied after a snapshot with label 120
- **THEN** `getCursorState().appliedSeq` SHALL be 130, the number of replica records SHALL equal the number of entries applied (no extra record), and `setCursorState` SHALL have been called with `appliedSeq` on every page

### Requirement: Same result as the master's mock client
For scripted histories (a three-page snapshot, deltas with replays, reordered pages, tombstones, a stale page, a reset), the rows held by the client SHALL equal the rows held by the vendored `MockTerminalClient` after every step: same keys, same `rowVersion`, same `data`.

#### Scenario: Differential run
- **WHEN** 25 seeded histories of 12 steps each are run through both clients over the same scripted transport
- **THEN** after every step the two row sets SHALL be equal and the cursors (`appliedSeq` against the mock's `cursor`) SHALL be equal

### Requirement: Outcomes of transport failures
The client SHALL map status 401 and 403 to `AUTH_REQUIRED`, status 0, 408, 425, 429, 500, 502, 503 and 504 to `TRANSIENT` (with `retryAfterSeconds` from `Retry-After` when it is a whole number of seconds), and any other non-200 status to `TRANSPORT_ERROR`, each with no state change.

#### Scenario: Throttled
- **WHEN** the transport answers 429 with `Retry-After: 59`
- **THEN** the outcome SHALL be `TRANSIENT` with `retryAfterSeconds` 59

#### Scenario: Token expired
- **WHEN** the transport answers 401
- **THEN** the outcome SHALL be `AUTH_REQUIRED` and no further request SHALL be made in that run

#### Scenario: Result carries no body
- **WHEN** any `SyncResult` is serialised
- **THEN** it SHALL contain no record `data`, no cursor and no token

### Requirement: Coalesced sync requests
`requestSync()` SHALL run at most one sync at a time and at most one follow-up. `syncOnce()` during a run SHALL reject with `SYNC_IN_PROGRESS`.

#### Scenario: Fifty requests
- **WHEN** `requestSync()` is called 50 times while one run is in progress
- **THEN** the transport SHALL see the requests of exactly 2 runs

### Requirement: HTTP transport rules
`createHttpFeedTransport` SHALL take `fetch` of type `FetchLike` (the alias of `HttpPort['fetch']`, amendment A-8), SHALL send three GET routes with the encoded store id, page token and cursor, SHALL apply the `authorize` headers, SHALL abort after `timeoutMs` and SHALL refuse a body above `maxBodyBytes`.

#### Scenario: Routes
- **WHEN** the three methods are called with a store id, a token `a b` and a cursor `c/d`
- **THEN** the URLs SHALL be `/v1/stores/<id>/snapshot?pageToken=a%20b`, `/v1/stores/<id>/changes?cursor=c%2Fd` and `/v1/stores/<id>/feed/head`

#### Scenario: FetchLike is the port's fetch
- **WHEN** a type test assigns the global `fetch` and the `HttpPort` fake's `fetch` to the transport's `fetch` option, and the option's type to `HttpPort['fetch']`
- **THEN** each assignment SHALL compile and the package SHALL declare no other fetch type

#### Scenario: No LAN proof here
- **WHEN** a static test greps `packages/replica-client` for `X-Device-Proof`, `k2-device-lan-pop+jwt` and `devicePublicKey`
- **THEN** it SHALL find none (the `authorize` hook is satisfied by `DeviceAuth.authorizer` or `createLanFetch` of P04, amendment A-2)

#### Scenario: Timeout
- **WHEN** the injected fetch never resolves and `timeoutMs` is 50
- **THEN** the transport SHALL return status 0 after about 50 ms

#### Scenario: Oversize body
- **WHEN** the response body is 16,777,217 bytes
- **THEN** the transport SHALL return status 0 and the client SHALL report `TRANSIENT`

#### Scenario: Not a store id
- **WHEN** the transport is built with `storeId` `../x`
- **THEN** construction SHALL throw
