# Step 5 Report - Test Review, Scenario Map and Mutation Check

- Date: 2026-12-23
- Change: pos-sync-sale-events-k5 (P13)
- Agent: cc-pos-agent (lane c13 of parallel run 3; worktree `.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12`, base `adac914`, continuing after the commits of P12)

## 5.1 Existing tests

Run in the step 6 report (workspace unit runs of `services/sync`, `packages/sync-store-pg`, `packages/cloud-kit`, the root unit project with the skeleton tests `workspaces`, `scripts`, `stubs`, `paths`, `ownership`). No stub test needed an update and no frozen contract test was touched. Tests added or changed by this closing session:

| File | Change |
|---|---|
| `services/sync/src/events/p01-unknown-code.test.ts` (new, task 1.4) | the body the real P01 builder `recordUnknownCodeScan` queues (with symbology, without, with `null`) has every path of `auditUnknownCode` with its type, and the mapper turns it into a `PENDING` `pos.unknown-code.scanned` event with `symbology` null when the scan has none |
| `services/sync/src/events/outbox-store.contract.ts` (new, task 4.6) | one contract of the `OutboxStore` port, 5 behaviours (own tenant, order and batch; UNMAPPABLE never fetched; mark and failed attempt; tenants with pending in order and limited; retention of 30 days and the limit) |
| `in-memory-outbox-store.test.ts` and `pg-outbox-store.contract.db.test.ts` (new) | run the contract against the in-memory store and against PostgreSQL (the four overlapping tests of `pg-outbox-store.db.test.ts` were removed; its pass test stays). The PostgreSQL harness restarts the identity at 9 so that the ids straddle 9 and 10 (task 4.8) |
| `mapper.test.ts` | `copies quantityBase and lineTotal as the strings received, with no arithmetic` (`1590.50`, `0.250`) |
| `outbox-writer.db.test.ts` | the unknown-code event through the real receiver (identity from the item, valid against the K5 schema through the fake consumer); the writer run twice over the same items |
| `relay.test.ts` | `logs the age of the oldest pending row also when the publisher fails for its tenant` (red first, then the fix `a65ce79`) |
| `k5-chaos.db.test.ts`, `outbox-writer.db.test.ts`, `layer-proof.db.test.ts`, `timing.db.test.ts` | `afterAll` empties the sync tables (`emptySyncTables()` in `packages/sync-store-pg/conformance/pg-sync-factory.ts`) so the database equals its baseline after the last suite |

## 5.2 Scenario map

Test files are in `services/sync/src/events/` unless a path is given.

| Scenario | Test file | Test name |
|---|---|---|
| Valid and invalid examples | `contract.test.ts` | `the %s example passes its schema`; `%s fails and names the member` |
| Hash drift | `contract.test.ts` | `a one-character change in a temporary copy fails naming the schema`; `match the files`; `lists the four schemas` |
| Decimals are strings | `contract.test.ts` | `a decimal as a JSON number fails` |
| Vector 1, 2, 3, different tenant | `event-id.test.ts` | `vector 1: a sale`; `vector 2: an unknown code`; `vector 3: a return`; `changes with the tenant` |
| Key string bounds | `contract.test.ts` | `key string bounds: 80 and 81 characters pass, 79 fails naming keyString` |
| Bounds (0, 501 lines, 11 tenders) | `contract.test.ts`, `mapper.test.ts` | `refuses 0 and 501 lines and 11 tenders`; `refuses a sale with 0 lines, 501 lines or 11 tenders as TYPE of that array` |
| Golden example arithmetic | `contract.test.ts` | `the golden sale sums to 2000.00 and the golden return to its total` |
| Return golden example, Original sale reference | `contract.test.ts` | `passes the return schema, fails the sale schema (extra originalSale) and needs originalSale` |
| Sign convention documented | `contract.test.ts` | `documents the sign convention in the return schema and README, and not in the sale schema` |
| Privacy scan | `contract.test.ts`, `mapper.test.ts` | `%s names no forbidden member`; `does not copy referenceText or any other member of the body` |
| Consumer files verified | `contract.test.ts` | `%s for %s: the golden example satisfies it and it is exact` |
| Added member breaks an exact consumer | `contract.test.ts` | `a member added to the sale data breaks the exact consumer`; `reports a missing member and a wrong type` |
| Optional symbology matches the producer | `p01-unknown-code.test.ts`, `body-expectation.test.ts` | both tests of the first file; `types payload.symbology as an optional string and the other audit paths as required` |
| Mapper and file agree | `mapper.test.ts` | `reads exactly the paths of the file over the fixtures`; `refuses a path that is not in the file` |
| Isolation (harness) | `operators/tables.isolation.test.ts` (registers `K5_OUTBOX`), `outbox.db.test.ts` | harness audit; `has forced row-level security`; `shows a tenant only its own rows and nothing without a tenant` |
| Payload is immutable | `outbox.db.test.ts` | `refuses to change the payload but accepts published_at and publish_attempts` |
| Retention delete | `outbox.db.test.ts` | `deletes only rows published more than 30 days ago (31 days yes, 29 days and unpublished no)` |
| Changelog hygiene | `npm run check:service-changelogs` | `check-service-changelogs: ok (sync, gateway, branch-server)` (step 6 report) |
| Atomic with the item | `outbox-writer.db.test.ts` | `writes one outbox row per accepted sale, atomically with the item` (fault on the second insert, 503, 0 items, the retry gives 3) |
| Replay creates no second event | `outbox-writer.db.test.ts` | `creates no second event when the same batch is uploaded twice or the writer runs twice`; `inserts a row once even when the writer runs twice for the same items (ON CONFLICT DO NOTHING)` |
| Items that produce nothing | `outbox-writer.db.test.ts`, `mapper.test.ts` | `produces nothing for a TILL_EVENT and a rejected sale`; `ignores TILL_EVENT, SIGNING_JOURNAL and other audit types` |
| Return event, Return uses its own event id | `outbox-writer.db.test.ts` | `gives one sale event and one return event for a mixed batch, with their own event ids` |
| Signs are copied unchanged | `mapper.test.ts` | `maps a complete return to the golden return event, signs unchanged`; `copies amounts with other signs as they are (no abs, no negate)` |
| Unknown-code event | `outbox-writer.db.test.ts`, `mapper.test.ts` | `stores the unknown-code event with the store and terminal of the item and a valid payload`; `maps an unknown code to the golden event ...` |
| Missing total | `outbox-writer.db.test.ts` | `accepts an unmappable sale, stores UNMAPPABLE with the reason and logs the key string and reason only` |
| Missing or other kind, Return without original reference, Wrong type | `mapper.test.ts` | `reports MISSING and TYPE with the path of the expectation file`; `treats a return without its reference as unmappable` |
| Unmappable rows are never published | `outbox-store.contract.ts` (run by both stores) | `never fetches an UNMAPPABLE row and does not list a tenant that only has such rows` |
| No arithmetic | `mapper.test.ts` | `copies quantityBase and lineTotal as the strings received, with no arithmetic` |
| Identity from the item | `mapper.test.ts` | `takes identity from the item row and never from the body` |
| Ordered publication, Stop at the first failure, Failed mark repeats | `relay.test.ts` | `publishes in outbox order and marks every row after the call`; `stops at the first failure, counts the attempt on that row only and rethrows`; `publishes the same event again with the same id when the mark failed` |
| Function leaks nothing else | `outbox.db.test.ts` | `returns the tenant ids with pending rows and nothing else, limited` |
| Tenants are processed separately | `relay.test.ts` | `processes tenants separately: a failing tenant is reported and the other still publishes` |
| Pass limits | `relay.test.ts`, `pg-outbox-store.db.test.ts` | `processes at most 20 tenants per pass and the rest in the next pass`; `runs a pass: 25 tenants give 20 then 5 ...` |
| Backlog age is logged | `relay.test.ts` | `logs counts and the age of the oldest pending row, never a payload` |
| Backlog age is logged when the publisher fails (new scenario) | `relay.test.ts` | `logs the age of the oldest pending row also when the publisher fails for its tenant` |
| Idempotent consumption, Invalid envelope refused | `fake-consumer.test.ts` | `is idempotent: 10 events with 3 delivered twice ...`; `refuses an envelope with an extra member and names it` |
| Chaos over 200 sales | `k5-chaos.db.test.ts` | `delivers exactly 200 distinct sale events to the consumer`; `with every 10th item a return it delivers 180 sale events and 20 return events` |
| Retention pass | `relay.test.ts`, `outbox-store.contract.ts` | `deletes at most 1,000 expired rows per tenant per pass`; the retention test of the contract (limit 5 of 7, then 2, then 0) |

Every scenario has a test. One scenario had a test that did not fully prove it before this session ("Replay creates no second event", see M4).

## 5.3 Mutation spot check

The rules of the Risks table of `design.md` with the highest risk (an event with data it should not carry, an item stored without its event or twice, a body that does not match D7) plus the publish order of D6. Each mutation was applied to the source, the tests ran, and the file was restored from git (`git status` clean after each).

| # | Mutation | Test run | Result |
|---|---|---|---|
| M1 | `relay.ts`: mark the row before the publisher is called | unit project of `services/sync` | 3 failed (the ordered, stop-at-first-failure and failed-mark tests) |
| M2 | `mapper.ts`: remove the minus sign of every tender amount | unit project of `services/sync` | 1 failed (`copies amounts with other signs as they are`) |
| M3 | `pg-outbox-store.ts`: drop `status = 'PENDING'` from the fetch | database, `pg-outbox-store.contract` | 1 failed (`never fetches an UNMAPPABLE row ...`); before this session no test caught it |
| M4 | `outbox-writer.ts`: remove `ON CONFLICT (tenant_id, event_id) DO NOTHING` | database, `outbox-writer.db` | 6 of 6 PASSED: the mutation survived. A replayed upload answers `ALREADY_KNOWN` and never reaches the hook, so no test ran the writer twice |

M5 (found afterwards, see the step 6 report): the unqualified `ORDER BY outbox_id` of `fetchPending` sorted by the text of the id; no test of the first session could see it (ids below 10 or read in one batch). With the identity restarted at 9 in the harness the contract failed 2 of 5 (red) and passed after `ORDER BY k5_outbox.outbox_id` (`6ce2823`, difference B-4, task 4.8).

M4 got a test (`inserts a row once even when the writer runs twice for the same items`); with it, the same mutation fails 1 of 7 tests and the restored code passes 7 of 7. This is difference B-2 of `design.md`.
