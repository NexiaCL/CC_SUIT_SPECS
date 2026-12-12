# Tasks: POS sync sale events K5 (P13)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L5 (order P12, P05, P13, P16), wave 2, after P12 is merged into the lane branch (the `onAccepted` hook of `createPgSyncReceiver`).
Reports go to `openspec/changes/pos-sync-sale-events-k5/reports/` of the specs workspace.
Docker: POS container, database `pos_sync`, through `scripts/with-docker-slot.sh`; Jest `--maxWorkers=2`, database tests `--runInBand`. Tests that run `git` drop every `GIT_*` variable. No dependency is added.
Run `node scripts/check-lane-ownership.mjs L5 --base <wave base>` before the last commit.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L5 that the factory worktree provides; outside the factory create `feature/pos-sync-sale-events-k5` from the P12 branch. Do not create a second branch Build note 2026-12-12: branch `factory/027-L5`.
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm green
- [x] 0.3 Confirm `createPgSyncReceiver` accepts `onAccepted(tx, items)` and that `services/sync/src/core/compose.ts` is the composition point; record the names Build note: `PgReceiverDeps.onAccepted?: (tx: TenantQueryable, items: readonly AcceptedItem[]) => Promise<void>` in `packages/sync-store-pg/src/receiver/ports.ts`; `AcceptedItem` is `{tenantId, storeId, batchId, item: UploadItem, receivedAt}`; composition point is `services/sync/src/core/compose.ts` (`createPgSyncReceiver({pool, clock, newId})`).

## 1. Contract files (`contracts/k5/`)

- [x] 1.1 Write failing tests for the four schemas (envelope and the three event types: the 3 valid examples pass, the 6 invalid examples fail naming the member, decimals as strings, bounds 0 and 501 lines, 11 tenders, key string bounds 80 pass and 79 fail, the return needs `originalSale`) and for the privacy scan Build note: `services/sync/src/events/contract.test.ts` (examples, bounds, key string 79/80/81, privacy scan over schemas and examples; the mapper-output part of the privacy scan comes with 3.1).
- [x] 1.2 Write the schemas and examples (the return schema and `README.md` document the A-28 sign convention in the `description` of `lineTotal`, `total` and `tenders[].amount`; the golden return example uses `410.00`, `410.00`, `-410.00`; a test reads those descriptions); make 1.1 pass; write `README.md` (events, ids, ordering statement "at-least-once, no ordering promise", idempotency on `eventId` and `keyString`) Build note: the four schemas, examples and README are generated files in `contracts/k5/`; the return schema carries the A-28 descriptions.
- [x] 1.3 Write failing tests for `eventIdOf` (vectors 1, 2 and 3, tenant change) and implement it in `services/sync/src/events/event-id.ts` with `node:crypto` Build note: `services/sync/src/events/event-id.ts`, vectors 1 to 3 pass.
- [ ] 1.4 Write `sale-body-expectation.json` (root `kind`, the three `RETURN`-only reference paths, `payload.symbology` optional) and the failing test that compares the mapper's read paths with it (red until 3.2); add a test that builds a sale body and a return body and an unknown-code body with the P01 builders exported by `@cc-suit/pos-core` (`buildSaleUploadBody`, `recordUnknownCodeScan`; if a name differs record it and use the P01 conformance fixtures) and checks every required path of this file, so P01 and this change agree on one file Build note 2026-12-12: PARTIAL. Real `sale-body-expectation.json` (with `required`) and its loader `body-expectation.ts` are done and the P01 `upload-body.test.ts` passes against it; the mapper-agreement test is now in `mapper.test.ts`; the check with the real P01 unknown-code builder is not written (P01 `upload-body.test.ts` covers the sale and return bodies).
- [x] 1.5 Write the two consumer expectation files and the verifier test, including the `exact: true` failure case Build note: `consumer/*.expect.json` list every member of the schema (so `exact: true` is meaningful); verifier in `contract-verifier.ts`.
- [x] 1.6 Write `schema-hashes.json` with the generator step and the drift test (one-character change fails) Build note: `node services/sync/scripts/k5-hashes.mjs` rewrites `schema-hashes.json`.
- [x] 1.7 Arithmetic test of the golden sale example with the vendored decimal library (2000.00) Build note: sums with `Decimal` of `@cc-suit/pos-domain`.

## 2. Outbox table (failing DB test, changeset, harness registration)

- [x] 2.1 Write failing DB tests for `k5_outbox` (columns, unique `(tenant_id, event_id)`, partial index used by the relay query, RLS forced, cross-tenant read 0 rows, immutable payload trigger, retention delete rule 31 versus 29 days) Build note 2026-12-12: `services/sync/src/events/outbox.db.test.ts` (8 tests). The relay index is `(tenant_id, outbox_id)` partial, a superset of the `(outbox_id)` of D5, so the per-tenant query uses it.
- [x] 2.2 Add `services/sync/db/changelog/events/0300-k5-outbox.sql` from the template with the trigger and rollback; register the table in the isolation harness Build note: `0300-k5-outbox.sql`; the harness registration `K5_OUTBOX` is `appendOnly` because the 30-day delete guard also blocks the harness cleanup; the table is truncated by the reset statement.
- [x] 2.3 Write failing tests for `k5_tenants_with_pending(limit)` (3 uuids and nothing else, direct select without tenant returns 0 rows) and add it to the same changeset or `0301-k5-pending-function.sql` Build note: `0301-k5-pending-function.sql`. The function is `SECURITY DEFINER` owned by `pos_migrator`, which has an explicit SELECT policy `k5_outbox_platform_pos_migrator` (the platform-scoped read of the template) because the migrator has no BYPASSRLS.
- [ ] 2.4 `npm run check:service-changelogs`; `db:reset` then `db:migrate` twice; harness audit green Build note: PARTIAL. `check:service-changelogs` ok, one `db:migrate` ran the two new changesets, the isolation harness audit and probes pass; `db:reset` and the second `db:migrate` run are pending.

## 3. Mapper and hook

- [x] 3.1 Write failing tests for the mapper over fixtures: complete sale, complete return (kind branch, signs unchanged per amendment A-28: positive `lineTotal` and `total` and negative tender amounts copied byte for byte, no abs or negate, a body with other signs copied as it is, `originalSale`), missing or `REFUND` kind, return without reference, absent `symbology` becomes null, missing `total`, wrong `quantityBase` type, voided lines absent, `referenceText` not copied, strings copied unchanged, identity from the item, unknown-code body, other types ignored Build note 2026-12-12: `mapper.test.ts` (golden sale, return and unknown-code events reproduced exactly; signs copied; kind and path failures; arrays out of bounds are `TYPE:lines` or `TYPE:tenders`; `referenceText` never copied). Voided lines never reach the body, so no test is needed for them.
- [x] 3.2 Implement `src/events/mapper.ts` reading paths only through the expectation file loader; make 3.1 and 1.4 pass Build note: `src/events/mapper.ts` reads through `PathReader`, which refuses a path that is not in the file; the agreement test (1.4) records the paths read and equals the file.
- [x] 3.3 Write failing DB tests for the hook through the real receiver of P12: atomic with the item (fault on the second insert), replay creates no second row, a sale and a return in one batch give one event of each type, TILL and SIGNING items and rejected sales produce nothing, `UNMAPPABLE` rows are accepted with reason Build note: `outbox-writer.db.test.ts` through `createPgSyncFactory` of P12 (5 tests). The SIGNING_JOURNAL item of the generic fixture is rejected by P12, so that case is covered by the mapper unit test.
- [x] 3.4 Implement `src/events/outbox-writer.ts` (`onAccepted`) with `ON CONFLICT DO NOTHING` and wire it in `src/core/compose.ts`; make 3.3 pass Build note: `src/events/outbox-writer.ts`, wired as `onAccepted` in `compose.ts`.
- [x] 3.5 Log test: the unmappable log line has the key string and reason and no body text Build note: covered in `outbox-writer.db.test.ts` (log has the key string and reason, not the body).
- [x] 3.6 Refactor: one helper for path reading and type checks Build note: one `PathReader` for path reading and type checks.

## 4. Relay and fake consumer

- [x] 4.1 Write failing tests for `publishPending` with in-memory fakes (ordered publish, stop at the first failure, failed mark repeats the same id) and implement `src/events/relay.ts` Build note 2026-12-12: `relay.ts` (`publishPending`, `runPass`) and `in-memory-outbox-store.ts`; `relay.test.ts`. Design decision: a tenant is visited only while it has pending rows, so the purge of an idle tenant waits for its next event (rows are already published, so only storage is affected).
- [x] 4.2 Write failing DB tests for the PostgreSQL outbox store (per-tenant fetch, mark, attempts, retention 1,000 per pass, 20 tenants per pass) and implement `src/events/pg-outbox-store.ts` Build note: `pg-outbox-store.ts` with `pg-outbox-store.db.test.ts` (5 tests, 25 tenants give 20 then 5).
- [x] 4.3 Write failing tests for the fake consumer (idempotent, duplicates counted, invalid envelope refused) and implement it Build note: `fake-consumer.ts` validates the schemas and the consumer expectations; refused envelopes name the member.
- [x] 4.4 Write the end-to-end test: 200 scripted sales through the chaos transport into the PostgreSQL receiver, relay with a publisher failing every 7th call, fake consumer holds exactly 200 distinct events Build note: `k5-chaos.db.test.ts`, seed 7 with drop request and response, duplicates and reorder, publisher failing every 7th call: 200 distinct sale events, and 180 sale plus 20 return events with every 10th item a return. The scripted bodies are built in the test because the reference driver of sync-core sends `{kind, total, number}` bodies that do not satisfy the expectation file.
- [x] 4.5 Add the `k5Relay` function (`rate(1 minute)`) to `serverless.yml`, the handler `src/handlers/k5-relay.ts`, the `k5:relay` script of the service and tests (limits, backlog age log, no payload in logs); `serverless package` still succeeds without credentials Build note: `k5Relay` (`rate(1 minute)`, timeout 55 s) in `serverless.yml`, handler `handlers/k5-relay.ts`, `npm run k5:relay` (bundles, then one local pass with the `log-only` publisher; checked against the local database: 1 event published, no payload in the output). DECISION to confirm: no broker adapter exists (F-4), so the deployed function has no publisher and every pass reports `NO_BROKER_ADAPTER`, leaving events pending; marking them published without a delivery would lose them. `serverless package --stage local` succeeds and lists the k5 expectation file. The root `tests/services/serverless-package.test.ts` still fails for `sync` because of the TS6059 error of `tsc -p tsconfig.build.json` that exists on the lane HEAD.
- [ ] 4.6 Refactor: remove duplication between the in-memory and PostgreSQL stores Build note: NOT done. The two stores implement the same `OutboxStore` port and share no code to remove; a shared contract test for both is the useful refactor and is left for the lane gate.

## 5. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 5.1 Run the unit tests of every workspace this change touches and of the E3 skeleton tests (`workspaces`, `scripts`, `stubs`, `paths`, `ownership`); update only the stub tests that this change legitimately outdates (a stub that became real), never a frozen contract test
- [ ] 5.2 Map every scenario of `specs/*/spec.md` of this change to a test (table in the report: scenario, test file, test name); add the missing tests before the code is considered done
- [ ] 5.3 Mutation spot check by hand for the three rules with the highest risk named in `design.md` (change the rule, see a test fail, restore)

## 6. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 6.1 Prepare: `npm run db:up` through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-pos`); capture the baseline of the databases this change touches (user table count, row counts of its tables, role list)
- [ ] 6.2 Run targeted tests (`npm run test:unit --workspace <workspace>` with `--maxWorkers=2`, database tests with `--runInBand`); record passed, failed, skipped (0 skipped expected)
- [ ] 6.3 Run the broader suite `npm run verify` (Docker steps through the slot script); record totals and runtime
- [ ] 6.4 Verify the post-test database state equals the baseline (test data is removed by the tests; no leftover rows); restore if not
- [ ] 6.5 `npm run db:destroy`; confirm `docker ps` and `docker volume ls` list nothing of the project
- [ ] 6.6 Create `openspec/changes/pos-sync-sale-events-k5/reports/YYYY-MM-DD-step-6-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [ ] 6.7 Mark this step complete only after the tests pass and the report exists

## 7. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 7.1 Record N/A in the report: this change adds no HTTP route (the relay is a scheduled function and a CLI). Instead run `npm run k5:relay` against the local database after uploading 3 sales through `curl -X POST http://127.0.0.1:3300/sync/v1/uploads` (route of P12) with a test token, and record the counts printed and the outbox rows; restore the database state afterwards

## 8. E2E Testing with Playwright (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 8.1 Record N/A in the report: this change has no UI or screen. Playwright runs in wave 6 only

## 9. Update Technical Documentation (MANDATORY)

- [ ] 9.1 Add the K5 section to `services/sync/README.md` and `contracts/k5/README.md` (events, ids, outbox, relay, retention, the sale body expectation and who must satisfy it)
- [ ] 9.2 In the report record: the vectors checked, the 200-sale result, the count of `UNMAPPABLE` rows seen with the P01 fixtures if P01 is merged, and the answers to findings F-1 and F-2 (to be handed to P01 and P07)
- [ ] 9.3 If the build finds a difference with `design.md` (a route, a number, a name), update the OpenSpec artifacts first (AGENTS.md section 7), name the change in the report and continue only after the orchestrator confirms the edit touches no frozen contract
- [ ] 9.4 In the report list every input this change needed that no frozen contract provides (the list in `design.md` "Needed but not in a frozen input") and what was done about each

## 10. Lane gate

- [ ] 10.1 `node scripts/check-lane-ownership.mjs L5 --base <wave base>` exits 0 (only the owned paths of `proposal.md` were written; no `vendor/**`, no lockfile)
- [ ] 10.2 `npm run verify:fast` green; `git status` shows no secret, certificate, key or token file

