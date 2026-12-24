# Step 12: unit tests and database verification (pos-master-terminal-feed)

Repo `CC_SUIT_MAESTRA`, worktree `.factory-worktrees/016-pos-master-terminal-feed/CC_SUIT_MAESTRA`, branch
`factory/016-pos-master-terminal-feed`. Node 22.22.3, PostgreSQL 16.16 and PgBouncer in Docker
(`COMPOSE_PROJECT_NAME=job016-maestra`, `MAESTRA_DB_PORT=55433`, `MAESTRA_PGBOUNCER_PORT=56433`), Liquibase 4.29.2.

## 12.1 Baseline

Fresh volume (`compose down -v` then `db:up` and `db:migrate`): 35 changesets applied (0001 to 0035; the new ones are
0032-feed-change-feed, 0033-feed-sync-state, 0034-feed-retention-role, 0035-feed-publish-triggers).

```
--- baseline before the curl run (after the full test suite)
change_feed|0
terminal_sync_status|0
tenant_feed_state|0
tenant_ref|0
databasechangelog|35
counter_sum|0
country_profile|0
```

## 12.2 Runs

Verify steps run one by one (the brief asks for `jest --maxWorkers=2` for unit and `--runInBand` for db, so
`npm run verify` was replaced by the same sequence with those flags, script `/tmp/job016-verify.sh`):
node major check, `typecheck`, `lint` (including `lint:domain`), `check:secrets`, `check:changelog`, `check:vectors`,
`check-shared-drift.sh`, unit, db. All steps exited 0 (`EXIT 0`).

Unit (`npx jest --selectProjects unit --maxWorkers=2`):

```
Test Suites: 95 passed, 95 total
Tests:       14 skipped, 1209 passed, 1223 total
Time:        50.055 s
```

The 14 skipped tests are the K1 and K3 provider checks, which look for sibling repositories next to the worktree
(not present in `.factory-worktrees/016-.../`). The shared drift check was also run against the primary checkouts:
`identical to CC_SUIT_ADMIN`, `identical to CC_SUIT_TENANT_ADMIN`.

Database (`npx jest --selectProjects db --runInBand`), including the isolation harness on the real pool
configuration (PgBouncer transaction pooling) and the new feed suites:

```
Test Suites: 65 passed, 65 total
Tests:       767 passed, 767 total
Time:        626.332 s
```

Feed and isolation suites in that run:

```
PASS db tests/isolation/maestra-harness.isolation.test.ts (30.772 s)
PASS db src/http/feed/delta.db.test.ts (13.981 s)
PASS db tests/isolation/poc-2.isolation.test.ts (8.194 s)
PASS db src/http/feed/snapshot.db.test.ts (8.118 s)
PASS db tests/isolation/assert-tenant-isolation.isolation.test.ts (8.355 s)
PASS db src/http/feed/contract.db.test.ts
PASS db src/feed/publisher.db.test.ts
PASS db test-support/tenant-isolation/__tests__/audits.isolation.test.ts (5.348 s)
PASS db src/feed/service-wiring.db.test.ts
PASS db test-support/tenant-isolation/__tests__/probes.isolation.test.ts
PASS db test-support/tenant-isolation/__tests__/seeding.isolation.test.ts
```

Targeted feed runs during the work (examples): `npx jest --selectProjects db --runInBand src/http/feed src/feed` gave
48 passed; `npx jest --selectProjects unit --maxWorkers=2 src/feed src/terminal tests/contracts` all passed.
The barcode-retire test added after the full run passed on its own (`src/feed/service-wiring.db.test.ts`, 4 passed).

## 12.3 Post-test state

Tests use throwaway tenants and delete them in `afterAll` (the foreign keys cascade to `change_feed`,
`terminal_sync_status` and `tenant_feed_state`). After the full db run the state equals the baseline above (all
counts 0, 35 changesets). No retention-role cleanup was needed.

## 11.2 Traceability (scenario to test)

| Spec | Scenario | Test |
| --- | --- | --- |
| change-feed | Consecutive changes get increasing seq; counters independent per tenant | `src/feed/publisher.db.test.ts` "publishes a row change with seq equal to its row_version..." |
| change-feed | Rolled back transaction leaves no gap; one transaction one commit id | publisher.db "gives rows of one transaction the same commit id and a rolled back one leaves no gap" |
| change-feed | Concurrent publishers in one tenant | publisher.db "serialises two concurrent publishers..." (4 parallel transactions get 1 to 4) |
| change-feed | Entry written with the change; store-scoped; tenant-wide | publisher.db "gives a store scoped barcode the scope...", `src/feed/service-wiring.db.test.ts` |
| change-feed | Retire a presentation; retired barcode stays resolvable | publisher.db "writes a tombstone...", service-wiring.db (presentation and barcode retire through the services) |
| change-feed | Application cannot edit the feed | publisher.db "lets the application role read and insert but never update or delete" |
| change-feed | Retention removes only old entries; respects a lagging terminal (cursor 40) | `src/http/feed/delta.db.test.ts` "purges old entries through the retention role..." |
| change-feed | Cost entity cannot be published; non-visible attribute | publisher.db "refuses a type outside the allowlist..." and "does not publish ... a hidden attribute definition" |
| change-feed | Conformance with the registry | `src/feed/visibility-conformance.test.ts` |
| change-feed | Cross-tenant read; no tenant setting | `tests/isolation/maestra-harness.isolation.test.ts` (CHANGE_FEED, TERMINAL_SYNC_STATUS, TENANT_FEED_STATE registered) |
| terminal-snapshot | Labelled snapshot; parents before children; K7 present | `src/http/feed/snapshot.db.test.ts` first two tests |
| terminal-snapshot | Change during the download | snapshot.db "leaves a change made during the download to the delta after the label" |
| terminal-snapshot | Store from the token (403) | snapshot.db last test |
| terminal-snapshot | Only its price lists; replaced versions; horizon 3 and 30 days | snapshot.db "scopes content...", "excludes replaced price versions and applies the price horizon" |
| terminal-snapshot | Retired presentation for returns; attribute visibility | snapshot.db "keeps non-sellable rows and hidden attributes out, and a retired presentation in" |
| terminal-snapshot | Item not sold in the store (variant_store_setting) | Not testable: the master has no `variant_store_setting` table yet. `can_sell` exclusion is tested |
| terminal-snapshot | C6 on snapshot; presentation payload has no purchase data | `src/http/feed/contract.db.test.ts` C6 block |
| terminal-snapshot | Hash deterministic and content-sensitive; foreign tokens; barcodes with presentation | snapshot.db "pages with a stable hash..." |
| terminal-snapshot | Two tenants with the same code | snapshot.db "returns only the caller product..." |
| terminal-delta | After the snapshot; cursor at head; scope filter; paging 450 | delta.db first four tests |
| terminal-delta | Cursor of another tenant | delta.db "rejects a cursor of another tenant...", `src/feed/tokens.test.ts` |
| terminal-delta | Presentation retired (tombstone) | delta.db "serves a retirement as a tombstone..." |
| terminal-delta | Apply rule, replay, out of order, one transaction | `tests/contracts/mock-terminal-client.test.ts` |
| terminal-delta | Snapshot then delta equals the master | contract.db "runs a full cycle..." |
| terminal-delta | Corrupted page; retry bound | mock-terminal-client.test, contract.db "rejects a page corrupted in transit..." |
| terminal-delta | Cursor too old (50/30), just before (49), ahead (500) | delta.db "answers with a snapshot when the cursor is too old or ahead..." |
| terminal-delta | Presentation and barcode in one page | delta.db "ends a page only at a commit boundary..." |
| terminal-delta | Decimals as strings ("0.250000", "1590.0000", "42.90") | contract.db first test, `tests/contracts/k4-schema.test.ts` |
| terminal-delta | Cost change produces no delta entry | contract.db "moves the head by no cost, supplier or audit write" |
| terminal-delta | Latest seq, scope, no data fields, uncommitted, no wait, empty, other tenant | delta.db "latest seq and commit time" block |
| terminal-delta | Hint carries only the new seq | `src/feed/hint.test.ts` (against the K9 hint schema copied from CC_SUIT_TENANT_ADMIN) |
| terminal-delta | Cheap (index plan) | delta.db "uses an index on tenant, scope and seq..." (300 entries, not 100,000) |
| terminal-delta | Commit time of a price version; equals stored; unknown; other tenant; rolled back | delta.db commit-time tests |
| feed-contract | Schema, unknown property, schema change without fixture, fixture scan | `tests/contracts/k4-schema.test.ts` |
| feed-contract | K7 data; country profile; tax mapping | snapshot.db second test, k4-schema fixture test |
| feed-contract | Version negotiation (1 of 1 and 2, window, 426, header missing) | `src/feed/versions.test.ts` (test-only version 2) |
| feed-contract | Consumer expectations; removing a field; adding a field | contract.db "satisfies every consumer expectation...", "fails the verification...", "fails the closed schema..." |
| feed-contract | Mock client full cycle; no cost data held | contract.db mock client block |
| feed-contract | C6 seeded sensitive data; developer adds a cost field | contract.db C6 block (cost event 5600, supplier link 7200, audit rows present) |
| terminal-heartbeat | First, replace, never backwards, above head, extra properties, wrong store | delta.db "stores, replaces and never moves the cursor back..." |
| terminal-heartbeat | Cross-tenant isolation; terminals on the old version | delta.db "lists terminals on a version for the operator and isolates tenants", isolation harness |
| terminal-heartbeat | Lagging cursor protects entries | delta.db retention test (cursor 40) |

## 11.1 Earlier tests reviewed

Publishing in the same transaction did not break any test of 1.2 to 1.6: the full db suite passed. Changed tests:
`tests/isolation/maestra-registry.ts` (three new tables), `tests/scaffold/scripts.test.ts` (new role `maestra_retention`),
`src/http/openapi.test.ts` and `src/handlers/serverless-config.test.ts` (feed routes and `feed.v1.yaml`).
