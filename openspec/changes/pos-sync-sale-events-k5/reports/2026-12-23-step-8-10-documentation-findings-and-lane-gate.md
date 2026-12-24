# Steps 8 to 10 Report - No UI, Documentation, Findings and Lane Gate

- Date: 2026-12-23
- Change: pos-sync-sale-events-k5 (P13)
- Agent: cc-pos-agent (lane c13 of parallel run 3; worktree `.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12`, base `adac914`, HEAD `6ce2823`)

## 8.1 Playwright: N/A

This change has no UI or screen: the relay is a scheduled function and a CLI, the contract is JSON files. Playwright runs in wave 6 only.

## 9.1 Documentation

Commit `b87c32b` (`docs(sync): document the K5 outbox, relay, retention and the body expectation`): a section "K5 sale events (P13)" in `services/sync/README.md` (mapper and hook, ids, outbox, relay, no broker yet, local run, tests) and the sections "Outbox, relay and retention" and "Who must satisfy `sale-body-expectation.json`" in `contracts/k5/README.md`. The sync README line "K5 relay: its schedule rule is DISABLED in the customer stack" was already there.

## 9.2 What was checked and the answers to F-1 and F-2

- **Vectors**: the three event-id vectors of the spec and the change of one digit of the tenant (`event-id.test.ts`, 4 tests), and the golden examples (`contract.test.ts`).
- **200 sales**: `k5-chaos.db.test.ts` through the chaos transport (seed 7, drops of request and response, duplicates, reorder) into the PostgreSQL receiver, relay with a publisher failing every 7th call: the fake consumer holds exactly 200 distinct `pos.sale.completed` events; with every 10th item a return: 180 sale and 20 return events. Both pass in the 45 tests of the `services/sync` database run.
- **`UNMAPPABLE` rows seen with the P01 fixtures**: P01 is merged in the lane branch. The body of the real P01 unknown-code builder (`recordUnknownCodeScan`, three scans) maps to a `PENDING` event: 0 `UNMAPPABLE` of 3 (`p01-unknown-code.test.ts`). For sale and return bodies, `packages/pos-core/src/sale/upload-body.test.ts` checks the bodies of `buildSaleUploadBody` against the same file (every required path and its type, `RETURN` paths for a return), and passes in the `pos-core` unit run (913 of 914; the failing test is the load-dependent timing test named in the step 6 report). The P01 sale fixtures are test-support files of `pos-core` and are not exported, so the body of `buildSaleUploadBody` was not run through the mapper itself: it is the same file on both sides. The real body through the mapper stays for the P23 check.
- **F-1** (agreement between P01 and P13 on the body shape): answered by the file. P01 reads `contracts/k5/sale-body-expectation.json` from its repository path (`K5_EXPECTATION_FILE` overrides it); the mapper reads only through the file (`PathReader` refuses any other path) and a test pins that the mapper reads exactly the file's set. Handed to P01: a change of a body path needs the same edit in the file; both sides' tests fail otherwise.
- **F-2** (producer of `UNKNOWN_CODE_SCANNED`): the producer exists now: `recordUnknownCodeScan` of `pos-core` (`idempotency/events.ts`) is called by `apps/terminal/src/app/features/checkout/checkout.service.ts` (P07). Its body omits `symbology` when the scan has none, which the expectation file types as optional and the event carries as `null`. Handed to P07: nothing open.

## 9.3 Differences with `design.md`

Four, recorded in `design.md` ("Differences found by the build", B-1 to B-4) after the spec and tasks were edited first (`CLAUDE.md` section 7):

| # | Difference | Artifact edited |
|---|---|---|
| B-1 | A pass whose publisher failed logged `oldestPendingSeconds` null | new scenario "Backlog age is logged when the publisher fails" in `specs/k5-relay-and-fake-consumer/spec.md`, task 4.7, fix `a65ce79` |
| B-2 | `ON CONFLICT DO NOTHING` of the outbox insert was pinned by no test | test only (step 5 report, M4) |
| B-3 | four suites left rows behind | `emptySyncTables()` and `afterAll` calls (step 6 report) |
| B-4 | `fetchPending` sorted the rows by the text of `outbox_id` (a bare `ORDER BY outbox_id` over a select list holding `outbox_id::text`) | task 4.8: test with the identity restarted at 9 (red), then `ORDER BY k5_outbox.outbox_id`, `6ce2823` (step 6 report) |

None touches a frozen contract: `contracts/k5` schemas, `schema-hashes.json`, `contracts/sync-v1` and `vendor/k2` were not edited (the only file of `contracts/k5` changed is `README.md`). Task 9.3 ends with a confirmation by the orchestrator that the artifact edits touch no frozen contract; the builder cannot give it, so the task stays unticked, as 11.4 did in P12.

Runtime note for the release: `a65ce79` (`relay.ts`) and `6ce2823` (`pg-outbox-store.ts`) change code of `services/sync` that is deployed to QA. Both must ship with the next release of the `pos-sync` unit (`6ce2823` fixes a real ordering defect of the relay); nothing else of this session changes runtime code (the rest is tests, docs and a conformance helper).

## 9.4 Inputs needed but not in a frozen input (D8)

| # | Input | What was done |
|---|---|---|
| F-1 | shape of the sale body for K5 | the expectation file; see 9.2 |
| F-2 | producer of `UNKNOWN_CODE_SCANNED` | `recordUnknownCodeScan` and the checkout service; see 9.2 |
| F-3 | cross-tenant discovery under forced RLS | `k5_tenants_with_pending(limit)` (`SECURITY DEFINER`, tenant ids only), registered in the isolation harness |
| F-4 | a real publisher (SNS or SQS) | none exists: `EventPublisher` port, the in-memory fake consumer, `log-only` for the local CLI; the deployed `k5Relay` fails safe with `NO_BROKER_ADAPTER` and leaves events pending (shown by the real run, step 7 report). The adapter is a later change |

## 10.1 Lane gate: ownership

`node scripts/check-lane-ownership.mjs L5 --base adac914` printed `27 paths checked, 0 outside` (exit 0). No `vendor/**`, no lockfile, no secret, certificate, key or token file in the diff.

## 10.2 `verify:fast`

Not green, for the reasons of the step 6 report (known red of the base: root `workspaces` and `shared-files` tests, `store-sqlite` `migrate-kill`; plus the load-dependent `pos-core` timing test). Stays unticked.
