# Design: POS Master Terminal Feed (K4, K7)

## Context

Sources: Document 3 3.4 (K4 detail, K7), ADR-003 offline-first, ADR-006 contract form, section 8.5,
section 9.3 (contract tests); Document 4 B13 (what is downloaded, mechanics), B3.12 (`change_feed`),
B5 (I15, I16), B9 and A4.3 (decimals); Document 2 contract rules C1 to C10 (functional architecture
section on contracts, C4, C6, C10); roadmap 5.1 row 1.7 and Phase 1 criteria 1, 2, 5.

## Decisions

### D1. Sequence assignment
A per-tenant counter row is incremented with `UPDATE ... RETURNING` inside the publishing
transaction. The row lock is held until commit, so `seq` order equals commit order and a rolled back
transaction leaves no gap. The cost is that publishing transactions of one tenant serialize on that
row. Illustrative size (B13.3) does not need more. Document 3 K4 says gaps are impossible by
construction while B3.12 says gap-free is not required, only strictly increasing. This design satisfies
both. Changing the allocation to a database sequence would break the no-gap property (OQ-F7).
`seq` is written to `change_feed.seq` and to `row_version` of the changed row (B13.2).

### D2. Feed table
`change_feed` per B3.12: PK (`tenant_id`, `seq`), `entity_type`, `entity_id`, `operation`
(`UPSERT`, `RETIRE`), `scope_store_id` nullable, `committed_at`. Added column `commit_id` (UUID per
publishing transaction), needed so a page never splits rows that must be applied together (a
presentation and its barcode). This is an addition to B3.12 (OQ-F8). Indexes I15 and I16.
Append-only for the application role. Retention purge uses a separate role (D8).

### D3. Terminal-visible allowlist (C6)
The visible entity set is exactly the "Yes" rows of B13.1: product, variant, presentation, unit of
measure, barcode, barcode scale pattern, barcode prefix rule, product category, product tax
assignment, tax category, tax rate, country profile, price list, price list assignment, price entry,
price override, customer segment, variant store setting, attribute definition (only `pos_visible`),
store ref. Everything else is not visible, in particular `cost_record`, `cost_event`, `supplier_ref`,
`variant_supplier`, `audit_log`, `external_ref` and `change_feed` itself. The allowlist is a
code constant with a serializer per entity; a type absent from it cannot be published or served. The
serializers are schema-closed (no extra properties), so a new internal column does not leak.

### D4. Snapshot
`GET /v1/tenants/{implied}/stores/{storeId}/snapshot` returns pages. The first request opens a
snapshot read in one repeatable-read transaction per page set and records the greatest `seq` at
that moment as the label. Subsequent pages carry a continuation token bound to the label and the
store. Content: entities of the allowlist in the scope of the store: rows sellable in the store via
`variant_store_setting` and `can_sell`, retired rows needed for returns within the retention period,
price lists that apply to the store, terminal, tenant and segments in use, price entries and
overrides in force now or starting within the price horizon (B13.1, B13.2). Parent rows come before
children inside the snapshot ordering, and each page body is the unit a client applies in one local
transaction. A client then asks for the delta after the label.

### D5. Delta
`GET /v1/.../changes?cursor=<seq>` returns feed entries of the tenant with `seq` greater than the
cursor where `scope_store_id` is null or equals the store, in `seq` order, each with the current
serialization of the entity (state at publish time is not stored; the feed points at the entity and
the delta returns its latest state and `row_version`, which is safe because the apply rule is "only if
incoming `row_version` is greater"). Pages end only on a `commit_id` boundary. A group larger than the
maximum page size is returned whole up to a hard limit (OQ-F9). Response carries `nextCursor` and
`hasMore`. A retired row is returned with `operation` `RETIRE` and the row content with status retired.

### D6. Apply rule and the mock terminal client
The mock terminal client in the test suite implements the apply rule of B13.2: apply a record only
if incoming `row_version` is greater than the held one, one local transaction per page, reject a page
whose hash does not match and retry with a bound, ask for a snapshot when the server says so. It is
test code, not a production client. It is the reference executable form of the contract. The POS
repo reuses it as a fixture in Phase 2.

### D7. Content hash
Each snapshot page and delta page carries a hash of the canonical page body (UTF-8 JSON, keys sorted,
no insignificant whitespace). Algorithm assumed SHA-256, hex encoded, field `contentHash`. K4 states
that a hash exists but not the algorithm (OQ-F1).

### D8. Retention and reset
The feed keeps entries for a retention period (illustrative default 90 days from B13.2, configurable
per environment) and never purges an entry that is newer than the oldest cursor any heartbeat has
reported (OQ-F10: proposal, to avoid forcing resets, needs confirmation). A retention job deletes old
entries using a dedicated database role and records `oldest_retained_seq` per tenant. A cursor lower
than `oldest_retained_seq - 1` gets a snapshot. A cursor higher than the current head also gets a
snapshot with reason `CURSOR_AHEAD` (for example after a restore of the master). Rows of the
catalogue are never physically removed (C4).

### D9. Versioning (C10)
Request header `X-Feed-Max-Schema-Version` states the highest version the client understands. The
master serves the highest version it still serves that is not above the client's maximum. Served
versions are the current one and, during the compatibility window, the previous one. Phase 1 ships
version 1 only; the mechanism is tested with a test-only version 2 fixture. A client whose maximum is
below the lowest served version receives `426 UPGRADE_REQUIRED` with the served range. The window
length is not set by the documents (Document 3: "a defined window"): OQ-F3. A breaking change adds
a new version while the old one stays for the window.

### D10. Decimals
Decimal values travel as strings, or as integers of the minor scale where the schema says so. The
JSON Schema types decimal fields as strings with a pattern and has no `number` type for amounts or
quantities. A contract test scans fixtures for JSON numbers with a fractional part.

### D11. Heartbeat
`POST /v1/stores/{storeId}/terminals/{terminalId}/heartbeat` with `cursor`, `schemaVersion`,
`reportedAt`. Stored in `terminal_sync_status` (tenant_id, store_id, terminal_id, cursor,
schema_version, reported_at, PK on the first three), upsert. This lets the master see which version
is in use and supports the compatibility window and D8. Assumption that the master, not the POS
unit, receives it (OQ-F5).

### D12. Authentication and scope
The terminal or its relay presents a token with tenant and store claims (K2). The tenant and store
come from the token and must match the path store. Device identity is separate (Document 3) and the
credential type is not decided here (OQ-F6). The cursor is opaque, encodes the tenant, and is rejected
when used with another tenant's token (B2.1 rule 8).

### D13. K7 data
K7 content travels in the same feed: tax categories, tax rates, product tax assignment, the country
profile (current and next version: currency, rounding, rounding point) and the price-resolution
parameters held as data (price horizon, precedence flags, locks as defined by 1.4). The entity shapes are
owned by 1.2 and 1.4; this change only fixes them in the contract.

### D14. Consumer-driven contract tests
The contract is `contracts/k4/feed.v1.schema.json` plus example fixtures under `contracts/k4/fixtures/`.
Consumer expectations are files describing what a terminal needs (fields, types, apply rule inputs),
kept under `contracts/k4/consumer/`. The provider pipeline verifies every consumer expectation against
real responses and the consumer pipeline (in the POS repo, Phase 2) verifies the same fixtures. Tool choice
(Pact or plain schema and fixtures) is OQ-F2. Default: plain JSON Schema and fixtures, no new service.

### D15. Latest-seq and commit-time queries (round 5)
`GET /feed/v1/tenants/{tenantId}/stores/{storeId}/head` (service key) and `GET /v1/stores/{storeId}/feed/head`
(a token with that store) return `{ latestSeq, committedAt }`: the greatest `seq` in `change_feed` with
`scope_store_id` empty or equal to the store, and its `committed_at`. It reads committed rows only, by
index I16, touches no entity table, does not take the counter row lock and so never waits for a publishing
transaction. An empty feed gives `latestSeq` 0 and `committedAt` null. `GET /feed/v1/tenants/{tenantId}/commit-time?seq=`
(service key) returns `{ seq, committedAt }` for a `seq` still retained, and 404 `SEQ_NOT_FOUND` for
one that never existed or was purged. For a price version `seq` equals its `row_version` (D1), so the
price version's commit time is queryable by its `row_version`. The response of these queries has exactly
those fields, so it can be turned into a hint (K9: tenant, store, `latestSeq`, sent-at) without carrying
data. Authentication of service calls follows OQ-F6 (service key for local use).

### D16. Build decisions taken while implementing (job 016, recorded for the report)
- **Counter**: the per-tenant counter of D1 is the existing `tenant_change_counter` that already gives every row its
  `row_version` (changeset 0002). No second counter table is created. `seq` equals the `row_version` of the changed row, and a
  cost or supplier row that takes a version leaves a gap in `seq` (strictly increasing, not gap-free, as B3.12 allows).
- **Publication**: the services of 1.2 to 1.4 publish through an `AFTER INSERT OR UPDATE` trigger on each allowlisted table
  (changeset 0035-feed-publish-triggers), in the transaction of the change, instead of a call added to every service. The
  explicit port `PgFeedPublisher.publish` exists and refuses a type outside the allowlist. The trigger cannot be forgotten by a
  new write path and covers the event consumer too. A second row that carries an already used `row_version` is not published.
- **Cursor and tokens**: the cursor and the snapshot page token are opaque, signed (HMAC-SHA-256 with `FEED_TOKEN_KEY`) and
  encode the tenant. A snapshot page carries `cursor`, the cursor at its label.
- **Not in the master yet**: `variant_store_setting` has no table, so every sellable presentation goes to every store. The
  platform data of K7 (country profile, tax categories and rates) has no tenant `seq`, so it travels in the snapshot only.
- **Snapshot consistency (deviation from D4 and task 5.3)**: each snapshot page is read in its own transaction, because a
  paged HTTP download cannot keep one database snapshot open between requests. Consistency comes from the label: tenant rows
  whose `row_version` is above the label are left out of every page and arrive through the delta after the label, so
  snapshot plus delta equals one consistent state (scenario "Change during the download"). The page token carries the label,
  the open instant (same price window on every page) and the page number.
- **Snapshot grouping**: a snapshot page carries each presentation followed by its barcodes; the page may exceed the page
  size by those barcodes.
- **Service calls**: `X-Service-Key` header (`FEED_SERVICE_KEY`) for the two service routes (OQ-F6, local use). Store tokens
  carry the claim `store_id` and the working role `terminal` or `branch-relay` (permission `feed.pull`).

## Risks / Trade-offs

| Risk | Mitigation |
|---|---|
| Per-tenant serialization on the counter | Acceptable at illustrative scale. Measured in the exit check (1.9) |
| Leak of cost or supplier data through a new field | Closed schemas, allowlist, deny-list scan test, C6 fixture with real cost rows |
| Delta returns current state, not the state at the commit | Apply rule uses `row_version`; documented. A later change before the client reads is simply newer |
| Dependent rows split by paging | `commit_id` page boundaries, test with presentation plus barcode |
| Purge forces mass resets | Heartbeat-aware retention proposal (OQ-F10) |
| Contract drift between repos | Fixtures shared, provider verifies consumer expectations in CI |

## Relation to legacy changes

The legacy changes `tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation` and `pos-punto-de-venta` are archived (decision round 4 of `answers.md`, 2026-12-03, under `openspec/changes/archive/2026-12-03-*`) and the platform is built from zero. This change does not edit them and shares no table, API or code with the old suite.  The new contract K4 is served by the new master.

## Open questions

| Id | Question | Working assumption |
|---|---|---|
| OQ-F1 | Hash algorithm and canonical form | SHA-256 over canonical JSON |
| OQ-F2 | Contract test tool | JSON Schema plus fixtures, no Pact |
| OQ-F3 | Length of the compatibility window (C10) | Configurable, no default invented. Test uses a parameter |
| OQ-F4 | Exact response shape when a snapshot replaces a delta | `mode: "SNAPSHOT"` with the first page, fixed by the contract test |
| OQ-F5 | Does the master or the POS unit receive the heartbeat | Master |
| OQ-F6 | Device credential for feed calls | A token with tenant and store claims |
| OQ-F7 | Counter row versus database sequence | Counter row |
| OQ-F8 | Add `commit_id` to `change_feed` | Yes |
| OQ-F9 | Maximum size of an indivisible commit group | Hard limit configurable, default not invented |
| OQ-F10 | Do not purge entries newer than the oldest reported cursor | Yes as a proposal |
| OQ-F12 | Price horizon value (B13.2) | Setting of the country or tenant, value defined by 1.4 |
| OQ-F13 | Retired-row retention period for returns | Same value as the feed retention until decided |
| OQ-F14 | Sync is pulled from a branch server relay or directly from the cloud | Contract is identical, only the caller differs |
| OQ-F15 | Round 5: how the hint gateway learns that the master committed (post-commit notice, or polling the cheap query at a short interval). The polling interval counts in the 20 second budget (step 1 of `02-technical-architecture.md` section 6.12) | Polling the cheap query. A post-commit notice is a later improvement |
| OQ-F16 | Round 5: the heartbeat of D11 (terminal to master) and the K9 heartbeat (node to the customer console unit) both carry the cursor and schema version. Does a terminal send two, or does the gateway forward the cursor to the master | Both exist on paper, nothing is removed here. Needs a decision before Phase 2 |
