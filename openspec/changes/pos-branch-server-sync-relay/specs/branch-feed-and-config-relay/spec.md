# Capability: branch-feed-and-config-relay

K4 page relay and the relay of the operator snapshot and the device revocation list. Design D9 and D10. The master is a fake built from `vendor/k4` fixtures and `mock-terminal-client`; the cloud config service is a fake with the P05 routes.

## ADDED Requirements

### Requirement: Pages are verified and stored verbatim
The puller SHALL request `GET /v1/stores/{storeId}/changes?cursor=<cursor>` from the master with the branch token and `X-Feed-Max-Schema-Version` set to the highest version of the vendored schema, SHALL verify each page with the vendored `contentHashOf` and the closed schema, and SHALL store the body text unchanged in `k4_page` together with the new `k4_state` in one transaction. A page that fails verification SHALL not be stored.

#### Scenario: Stored body equals the master's
- **WHEN** the fake master returns the fixture delta page
- **THEN** `k4_page.body_text` SHALL equal the received text byte for byte and `content_hash` SHALL equal the page's `contentHash`

#### Scenario: Bad hash is dropped and retried
- **WHEN** the master returns a page with a wrong `contentHash` twice and a good page the third time (1 s apart on the fake clock)
- **THEN** `k4_page` SHALL hold 1 row, the failure counter SHALL be 2 and the cursor SHALL have advanced once

#### Scenario: Three bad pages stop the pull
- **WHEN** the master returns a bad page 3 times in a row
- **THEN** the pull SHALL stop, `k4_state` and `k4_page` SHALL be unchanged and the failure SHALL be counted

#### Scenario: Continue on hasMore
- **WHEN** a page has `hasMore` true
- **THEN** the next page SHALL be requested at once with the `nextCursor` of the previous one, and no poll wait SHALL pass between them

#### Scenario: Kill between page and cursor
- **WHEN** the process is killed after the page insert statement and before commit
- **THEN** after restart neither the page nor the cursor change SHALL exist, and the next pull SHALL fetch the same page

### Requirement: Reset follows the snapshot
A response with `mode: SNAPSHOT` and `reason` `CURSOR_TOO_OLD` or `CURSOR_AHEAD` SHALL make the puller read the snapshot page by page through `pageToken`, store each page, set `snapshot_label`, and continue with deltas from the label cursor.

#### Scenario: Cursor too old
- **WHEN** the master answers the stored cursor with a snapshot reply of 3 pages
- **THEN** 3 `SNAPSHOT` pages SHALL be stored and the next request SHALL use the cursor of the last snapshot page (the label)

#### Scenario: Version too old
- **WHEN** the master answers 426 `UPGRADE_REQUIRED` with `details.servedVersions`
- **THEN** `feed_update_required` SHALL be set and no page SHALL be stored

### Requirement: Serving terminals from the cache
`GET /v1/stores/{storeId}/snapshot`, `/changes` and `/feed/head` SHALL answer with the stored body when `(kind, request_key, schema_version)` matches (header `X-Feed-Relay: hit`); otherwise SHALL proxy once to the master with the branch token and the terminal's `X-Feed-Max-Schema-Version`, verify, store and answer (`X-Feed-Relay: miss`); otherwise SHALL answer 503 `UPSTREAM_UNAVAILABLE` with `Retry-After: 5` when the master does not answer within 2,000 ms. Upstream 4xx answers SHALL be passed through with status and body and not stored. `feed/head` SHALL be answered from `k4_state` when its age is under 10 s.

#### Scenario: Hit
- **WHEN** a terminal asks for the cursor that the branch used to fetch the stored page
- **THEN** the answer body SHALL equal the stored text and the master SHALL receive 0 requests

#### Scenario: Miss with the master up
- **WHEN** the terminal asks for a cursor the branch never fetched
- **THEN** the master SHALL receive 1 request with the branch token (not the terminal's), the page SHALL be stored and the answer SHALL have `X-Feed-Relay: miss`

#### Scenario: Miss with the master down
- **WHEN** the master does not answer within 2,000 ms
- **THEN** the answer SHALL be 503 `UPSTREAM_UNAVAILABLE` with `Retry-After: 5` after at most 2,200 ms

#### Scenario: Pass-through of 426
- **WHEN** the terminal sends `X-Feed-Max-Schema-Version: 0` and the master answers 426
- **THEN** the terminal SHALL receive 426 with the master's body and nothing SHALL be stored

#### Scenario: Terminal mock client against the relay
- **WHEN** the vendored `mock-terminal-client` runs a snapshot then 3 delta pulls against the branch server whose cache was filled by the puller
- **THEN** it SHALL end with the same records as the same client run directly against the fake master

#### Scenario: Store path mismatch
- **WHEN** the path `storeId` is another store
- **THEN** the answer SHALL be 403 `STORE_MISMATCH`

### Requirement: Page retention
Pages older than `K4_PAGE_RETENTION_HOURS` (default 168) SHALL be deleted hourly except the newest page of each kind per store.

#### Scenario: Retention
- **WHEN** `DELTA` pages aged 200 h and 300 h and `SNAPSHOT` pages aged 250 h and 400 h exist (all older than 168 h) and the hourly job runs
- **THEN** the 300 h `DELTA` page and the 400 h `SNAPSHOT` page SHALL be deleted, and the 200 h `DELTA` page and the 250 h `SNAPSHOT` page SHALL remain as the newest of their kind

### Requirement: Operator snapshot relay
`ConfigPuller` SHALL call `GET {CLOUD_SYNC_URL}/pos/v1/stores/{storeId}/operator-snapshot` with `If-None-Match` and the branch token every `CONFIG_POLL_SECONDS` (default 30), store a 200 body verbatim with its `ETag` in `operator_snapshot_cache`, and serve it on the same path on the LAN with the same `ETag`, `Cache-Control: no-store` and 304 for an equal `If-None-Match`. When the cloud is unreachable it SHALL serve the last stored body.

#### Scenario: Conditional pull
- **WHEN** the cloud answers 200 then 304
- **THEN** the cache SHALL hold the first body, `fetched_at` SHALL update on the 304 and the LAN SHALL serve the first body

#### Scenario: Cloud down
- **WHEN** the cloud is unreachable for 1 hour and a terminal asks
- **THEN** the terminal SHALL receive the last stored body with its `ETag`

#### Scenario: No snapshot yet
- **WHEN** nothing was fetched and the terminal asks
- **THEN** the answer SHALL be 503 `UPSTREAM_UNAVAILABLE` with `Retry-After: 5`

### Requirement: Revocation list pull
The same puller SHALL call `.../device-revocations?since=<version>` every `CONFIG_POLL_SECONDS`, follow `hasMore`, upsert rows by `revocation_id`, store the highest version and apply lifted entries.

#### Scenario: Incremental
- **WHEN** the cloud holds versions 1 to 3 and the branch has version 1
- **THEN** the request SHALL use `since=1` and the table SHALL end with entries up to version 3

#### Scenario: Paging
- **WHEN** the cloud answers `hasMore` true with 200 entries then 50
- **THEN** 250 rows SHALL exist after one pull

### Requirement: Local clock check
On each cloud answer the branch server SHALL compare its clock with the `Date` header and SHALL log a warning with the offset when it exceeds 5 seconds.

#### Scenario: Drift warning
- **WHEN** the `Date` header is 7 s ahead
- **THEN** one warning with offset 7 SHALL be logged and 4 s ahead (below the threshold) SHALL log nothing
