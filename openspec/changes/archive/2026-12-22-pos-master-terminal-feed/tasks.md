# Tasks: POS Master Terminal Feed (increment 1.7)

Target repo: `../CC_SUIT_MAESTRA` (agent `cc-maestra-agent`). Paths are relative to that repo.
Requirements: `specs/*/spec.md`. Rationale: `design.md`. Strict TDD: failing test, implement, refactor.
One task per sitting. English only. Liquibase for every schema change. Tenant-isolation test for every new table.
Only increments 1.0 to 1.6 are prerequisites. Increments 1.8 and 1.9 are not specified here.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_MAESTRA`, create `feature/pos-master-terminal-feed-backend` from `main` (in the Software Factory, use its `factory/<job-id>` branch)
- [x] 0.2 Verify the branch and a clean working tree
- [x] 0.3 Confirm merged: tenant partition and RLS helper (1.0, 1.1), entities and `row_version` (1.2), barcodes (1.3), price entities (1.4), terminal-visibility registry flags (1.5, 1.6). Note module paths
- [x] 0.4 Start Docker PostgreSQL and confirm Liquibase runs on the current changelog

## 1. Database: feed, counter and sync status (Liquibase)

- [x] 1.1 Write failing migration tests: `change_feed` has the B3.12 columns plus `commit_id`, PK (`tenant_id`, `seq`), indexes I15 and I16; the per-tenant counter table exists; `terminal_sync_status` exists with PK (`tenant_id`, `store_id`, `terminal_id`); `oldest_retained_seq` is stored per tenant
- [x] 1.2 Add the Liquibase changelog for `change_feed` and the counter (forced RLS, rollback)
- [x] 1.3 Add the Liquibase changelog for `terminal_sync_status` and `oldest_retained_seq` (forced RLS, rollback)
- [x] 1.4 Write failing tests that the application role cannot UPDATE or DELETE `change_feed` and that a separate retention role can DELETE. Add the privilege changelog
- [x] 1.5 Write and pass tenant-isolation tests for the three new tables on the real pool configuration (cross-tenant read empty, no tenant setting gives zero rows)

## 2. Sequence assignment and publisher (`change-feed`)

- [x] 2.1 Write failing tests: three commits at greatest seq 120 give 121, 122, 123 and `row_version` equal to `seq`; two tenants have independent counters (A at 120, B's first is 1)
- [x] 2.2 Implement `nextSeq(tx, tenantId)` as `UPDATE ... RETURNING` on the counter row
- [x] 2.3 Write failing tests: rollback leaves no gap (a later commit gets 124); two concurrent transactions of one tenant get distinct seq in commit order (use two connections)
- [x] 2.4 Write failing tests for the feed publisher port `publish(tx, {entityType, entityId, operation, scopeStoreId})`: entry written in the same transaction; store-scoped assignment carries `scope_store_id`; tenant-wide change carries none; presentation plus barcode share one `commit_id` with consecutive seq. Implement
- [x] 2.5 Write failing tests for tombstones: retiring a presentation appends `RETIRE`, keeps the row with status retired; a retired barcode stays. Implement the `RETIRE` path
- [x] 2.6 Write failing tests for the allowlist (C6): publishing `cost_event`, `cost_record`, `supplier_ref`, `variant_supplier`, `audit_log` or `external_ref` is rejected and writes nothing; a non-`pos_visible` attribute writes no entry. Implement the allowlist constant from B13.1
- [x] 2.7 Write the conformance test: every entity flagged terminal-visible in the registry has a feed serializer and the reverse. Implement the serializer registry skeleton
- [x] 2.8 Write failing retention tests (90 day period as a parameter, `oldest_retained_seq` updated, no catalogue row deleted, entries above the lowest heartbeat cursor kept). Implement the retention job
- [x] 2.9 Refactor: remove duplication between publisher and retention in the transaction helper

## 3. Contract schema K4 and K7 (`feed-contract`)

- [x] 3.1 Write failing tests that load `contracts/k4/feed.v1.schema.json` and validate fixtures: valid snapshot page, valid delta page, tombstone, error response, hash and cursor fields
- [x] 3.2 Write the schema (closed, `additionalProperties: false`, decimals as strings with a pattern, no JSON number for amounts or quantities) and the fixtures. Include K7 data: tax category, tax rate, product tax assignment, country profile current and next, price-resolution parameters
- [x] 3.3 Write failing test: unknown property fails validation; a schema change without a fixture change fails (hash of schema stored with the fixtures)
- [x] 3.4 Write failing test scanning all fixtures and generated responses for JSON numbers with a fractional part. Implement the scanner as a shared test helper
- [x] 3.5 Write the entity serializers for the allowlist, one at a time, test first, using the example values: presentation base quantity "0.250", price "1590" (CLP), "42.90" (MXN). Each serializer output must validate against the schema

## 4. Wiring the publisher into earlier services (only if already merged, else handoff)

- [x] 4.1 For each of 1.2, 1.3 and 1.4, list the write operations of terminal-visible entities and write a failing test per operation that it publishes exactly one entry (presentation plus barcode creation shares a `commit_id`)
- [x] 4.2 Call the publisher from those operations (small adapters, no behaviour change). Write the test that cost, supplier and audit writes publish nothing
- [x] 4.3 If a service is not yet merged, add its operations to the Handoff section below and skip

## 5. Snapshot (`terminal-snapshot`)

- [x] 5.1 Write failing tests for the snapshot service on a seeded tenant: label equals the greatest seq (120); content scoped to the store (S-B list, tenant default list, not S-A list); `variant_store_setting` exclusion; `pos_visible` attributes; retired presentation sold in the store included; replaced price versions excluded
- [x] 5.2 Write failing tests for the price horizon: a version 3 days ahead is included and one 30 days ahead is excluded at a 7 day horizon (horizon passed as a parameter, value from 1.4, OQ-F12)
- [x] 5.3 Implement the snapshot query in one repeatable-read read transaction, ordered parents before children
- [x] 5.4 Write failing tests for paging and the content hash: same page twice gives the same hash; one changed field changes it; presentation and its two barcodes in one page; continuation token bound to tenant, store and label; foreign token rejected
- [x] 5.5 Implement canonical JSON (sorted keys, no whitespace) and SHA-256 hash, paging with dependent grouping, continuation token (signed, opaque)
- [x] 5.6 Write the test for a change committed during the download (seq 121 appears in the delta after 120 and not as an unlabelled change in the snapshot). Make it pass
- [x] 5.7 Write the handler test and implement `GET /v1/stores/{storeId}/snapshot`: tenant and store from the token, path store mismatch gives 403
- [x] 5.8 Write a failing test with two tenants holding the same product code "MANT-001": only the caller's product is returned. Fix as needed

## 6. Delta (`terminal-delta`)

- [x] 6.1 Write failing tests: cursor 120 returns 121 to 123 in order with `nextCursor` 123; cursor at head returns an empty page with a hash; scope filter hides a S-A entry from S-B and still advances the cursor
- [x] 6.2 Implement the delta query by index I16 with the current entity serialization and `row_version`
- [x] 6.3 Write failing tests for paging (450 entries, page 200, three pages, no gap, no repeat) and for page boundaries at `commit_id` (presentation and barcode at seq 140 and 141, page size 1, one page). Implement
- [x] 6.4 Write failing tests for tombstones in the delta (`RETIRE` with status retired at seq 130) and for no cost entry (cost event recorded, head still 123, delta has no cost record). Implement
- [x] 6.5 Write failing tests for reset: oldest retained 50 with cursor 30 gives mode `SNAPSHOT` reason `CURSOR_TOO_OLD`; cursor 49 gives a delta from 50; cursor 500 with head 120 gives reason `CURSOR_AHEAD`. Implement
- [x] 6.6 Write the cross-tenant cursor test (cursor of A with a token of B rejected). Implement the opaque cursor with tenant binding
- [x] 6.7 Write the handler test and implement `GET /v1/stores/{storeId}/changes?cursor=`
- [x] 6.8 Write failing tests for the latest-seq query (round 5): entries up to 123 with 122 scoped to S-A gives 123 for S-B with its `committedAt` and no other property, scope respected (130 scoped to S-A, 128 for S-B), empty feed gives 0 and null, an uncommitted entry is invisible, the query does not wait for a publisher holding the counter row, another tenant's store is refused. Implement it by index I16 with no entity table read
- [x] 6.9 Write failing tests that a hint built from the response (tenant, store, `latestSeq` 128, sent time) validates against the K9 hint example of `pos-fleet-status-contract` and has no data field, and that adding any property to the response fails the response-shape test. Make them pass
- [x] 6.10 Write failing tests for the commit-time query: price entry version 121 gives its `committed_at`, equal to the stored row, unknown or purged `seq` gives 404 `SEQ_NOT_FOUND`, another tenant's `seq` gives 404, a rolled-back `seq` gets the time of the later commit. Implement `GET /feed/v1/tenants/{tenantId}/commit-time?seq=` and the store-scoped head routes with service-key and store-token authentication

## 7. Version negotiation (`feed-contract`)

- [x] 7.1 Write failing tests with a test-only version 2 fixture: client maximum 1 gets version 1; version 2 is never served to it; version 1 still served inside the window; after the window, 426 `UPGRADE_REQUIRED` with the served range; missing header rejected
- [x] 7.2 Implement the version negotiation middleware with the served-versions configuration and the window parameter (value pending OQ-F3)
- [x] 7.3 Add `schemaVersion` to every response and validate in the schema tests

## 8. Mock terminal client and consumer-driven tests (`feed-contract`, `terminal-delta`)

- [x] 8.1 Write failing tests for the mock client apply rule: rows at versions 6, 7, 8 against held 7 (6 and 7 ignored, 8 applied); the same page twice leaves the state unchanged; pages 2, 1, 3 end in the same state as 1, 2, 3
- [x] 8.2 Implement the mock terminal client in `tests/support/mock-terminal-client` (in-memory local store, one transaction per page, rollback on a bad record)
- [x] 8.3 Write failing tests for hash handling: a corrupted page is rejected, state and cursor unchanged, the page is retried; after the retry bound the client stops with an error and state is unchanged. Implement
- [x] 8.4 Write the full-cycle test: empty client, snapshot, three master changes, delta; final rows and `row_version` equal the master for the store. Add the one-transaction test (a bad barcode record rolls back its presentation)
- [x] 8.5 Write consumer expectation files in `contracts/k4/consumer/` (fields a terminal needs, apply rule inputs) and the provider verification test that runs every file against live responses
- [x] 8.6 Write failing tests: removing a required field from a serializer fails verification naming the expectation; adding a property fails the closed schema. Make the suite detect both
- [x] 8.7 Add the provider verification to the CI pipeline definition of the repo and document how the POS repo imports the fixtures (handoff)

## 9. C6 contract test

- [x] 9.1 Seed a fixture tenant with cost events, a preferred supplier with last purchase price 7,200 and audit entries; write the failing scan test over every snapshot and delta page: entity types within the allowlist, no property named like cost, supplier, purchase or audit, no seeded sensitive value
- [x] 9.2 Make it pass. Add the negative test: a serializer returning a `cost` property makes the scan fail (use a test-only serializer)
- [x] 9.3 Add the mock client assertion: after a full cycle its store holds no cost, supplier or audit record

## 10. Heartbeat (`terminal-heartbeat`)

- [x] 10.1 Write failing handler tests for `POST /v1/stores/{storeId}/terminals/{terminalId}/heartbeat`: first report stored (T-03, S-B, cursor 123, version 1); later report replaces; a lower cursor keeps the stored higher one; a cursor above the head is rejected; extra properties rejected; wrong store gives 403
- [x] 10.2 Implement the upsert and validation
- [x] 10.3 Write failing test for the operator query listing terminals on a version inside the window (2 terminals on version 1). Implement `GET /v1/terminal-sync-status?schemaVersion=`
- [x] 10.4 Write the test that the retention job keeps entries above the lowest reported cursor (40). Wire retention to `terminal_sync_status`
- [x] 10.5 Make the mock client report cursor and version through the heartbeat in the full-cycle test

## 11. Review and Update Existing Unit Tests (MANDATORY)

- [x] 11.1 Review tests of 1.2 to 1.6 for assumptions broken by publishing in the same transaction, `row_version` equal to `seq`, and the allowlist. Update them
- [x] 11.2 Map every requirement and scenario of the five specs to at least one test (traceability table in the report)

## 12. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 12.1 Capture the pre-test baseline (row counts of the three new tables, counter values, changelog count)
- [x] 12.2 Run targeted feed and contract tests, then the full suite required by the repo, including the cross-tenant isolation tests on the real pool configuration
- [x] 12.3 Verify post-test state and restore it (tests use throwaway tenants dropped at the end; the retention role clears test feed entries)
- [x] 12.4 Create report `openspec/changes/pos-master-terminal-feed/reports/YYYY-MM-DD-step-12-unit-test-and-db-verification.md`
- [x] 12.5 Mark complete only after tests pass and the report exists

## 13. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 13.1 Start the service locally against the Docker database with a seeded throwaway tenant
- [x] 13.2 GET the snapshot for a store, check label, pages, hash and absence of cost fields; follow the continuation token
- [x] 13.3 Make changes through the master API, GET the delta from the label, verify order, tombstone and scope
- [x] 13.4 POST heartbeats and GET the operator query
- [x] 13.5 Error cases: 401, store mismatch 403, header missing 400, old version 426, cursor too old (reset), cursor of another tenant
- [x] 13.6 Corrupt a hash by hand against the mock client and confirm rejection
- [x] 13.7 Record every command and response in `reports/`, drop the throwaway tenant, verify state equals the baseline

## 14. E2E Testing with Playwright MCP

- [x] 14.1 N/A: no UI in this change. The terminal client is a test mock. The real terminal consumer belongs to Phase 2 in `CC_SUIT_POS`

## 15. Update Technical Documentation (MANDATORY)

- [x] 15.1 Update the API description for snapshot, changes and heartbeat routes
- [x] 15.2 Document K4 and K7 in the repo (`contracts/k4/README.md`): allowlist, apply rule, hash, versions, window, reset rules, open questions
- [x] 15.3 Update the data model documentation with the new tables and `commit_id`
- [x] 15.4 If Document 4 B3.12 changes (`commit_id`) or Document 3 K4 changes (hash algorithm), raise a spec update in CC_SUIT_SPECS before coding (AGENTS.md section 7)

## Handoff

- `cc-suit-pos` (Phase 2): import `contracts/k4/` fixtures and the mock client behaviour into its consumer pipeline. No change is made there by this job.
- Any of increments 1.2 to 1.4 not merged at the time of section 4: list its write operations here and add the publisher call in its own change.
- Increments 1.8 and 1.9: not specified (1.8 is not in the MVP, decision D-R8). See the "Out of scope for Phase 1 but planned" section of `proposal.md`.
- Round 5 (2026-12-03): `pos-tenant-admin-fleet-dashboard` calls the latest-seq and commit-time queries through its `MasterFeedHead` port (fake until this change is merged) and needs `committedAt` in the latest-seq response. The hint gateway of Phase 2 builds hints from the latest-seq response. OQ-F15 and OQ-F16 need a decision before Phase 2.
