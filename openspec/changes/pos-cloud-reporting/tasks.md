# Tasks: POS cloud reporting (P20)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L17, wave 5. P12 and P13 (lane L5) and P05 are merged; the MFL outbox contract (E7b) is in `../CC_SUIT_MFL`.
Reports go to `openspec/changes/pos-cloud-reporting/reports/` of the specs workspace.
Docker: POS container, database `pos_sync`, through `scripts/with-docker-slot.sh`; Jest `--maxWorkers=2`, database tests `--runInBand`; ports bind to `127.0.0.1`, check `lsof -i :3302`. The synthetic load test needs about 372,000 rows: run it alone and drop the rows afterwards. The lane adds Ajv to `services/reporting/package.json` only if it is not already hoisted; report it and never commit the lockfile. Tests that run `git` drop every `GIT_*` variable.
Run `node scripts/check-lane-ownership.mjs L17 --base <wave base>` before the last commit.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the branch of lane L17 that the factory worktree provides; outside the factory create `feature/pos-cloud-reporting` from the wave base. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm green
- [ ] 0.3 Confirm the inputs: `contracts/k5/sale-body-expectation.json`, the P12 tables, `pos_directory_audit`, `../CC_SUIT_MFL/services/outbox/openapi/outbox.v1.yaml` (record the path and the examples used for the fake outbox), and the real sale body of P01 if merged (compare with the expectation and record the result for finding F-3)

## 1. Views (failing DB test, changeset, harness registration for each)

- [ ] 1.1 `v_sale_fact`: failing DB test with the 7 bodies of the spec (6 malformed or odd, one without `kind`; guarded casts, `doc_kind`, `mappable`, no exception), cross-tenant 0 rows, grants; `reporting/0400-v-sale-fact.sql` with `security_invoker = true` and rollback
- [ ] 1.2 `v_sale_tender_fact`: failing DB test (two tenders, malformed amount excluded, `tenders` not an array, element not an object); `0401-v-sale-tender-fact.sql`
- [ ] 1.3 `v_sync_lag_day`: failing DB test (percentiles 30, 88, 100 for the 5-item example); `0402-v-sync-lag-day.sql`
- [ ] 1.4 Test that the paths in the SQL equal `sale-body-expectation.json`; register the three views in the isolation harness; `npm run check:service-changelogs`; migrate twice

## 2. Report queries (pure SQL builders and handlers)

- [ ] 2.1 Write failing tests for the parameter parser (dates, 92 and 93 days, time zone allow-list, store uuid, currency, bad input without echo) and implement `services/reporting/src/params.ts`
- [ ] 2.2 Write failing DB tests for the daily sales query (acceptance with 200 sales and two oracles, exact decimals, large and small amounts, tenant isolation) and implement `src/sales/daily.ts`
- [ ] 2.2a Write failing DB tests for returns (A-12): sale and return on one day, return with a negative total, only returns, 3 sales and 2 returns against the oracle filtered by `kind`, a body `kind` `REFUND` inserted by the migrator counted as unmappable; implement the `kind` branch (`returnsCount`, `returnsTotal`, `netTotal`, `tenderMinusNet`)
- [ ] 2.3 Write failing DB tests for the business day rules (Santiago midnight example, boundary instants, daylight saving days, sum of days equals total) and make the zone conversion pass
- [ ] 2.4 Write failing tests for tenders (two tenders, cash change 410.00, no tender), unmappable counting (comma total, missing currency, bad tender amount, `tenders` a string), currency separation, result cap 5,000 (lowered) and the empty range; implement them
- [ ] 2.5 Write failing DB tests for the sync summary (marks and gaps 7 / 4 / 1 / 3, gap filled, lag percentiles, scope, offline 4 hours with 120 sales, no bodies) and implement `src/sync/summary.ts`
- [ ] 2.6 Write failing DB tests for the alert feed (filters, 120 alerts paged 50, 50, 20, unknown code, no secrets, cross-tenant) and the directory audit (rows after P05 changes, range required, isolation); implement `src/sync/alerts.ts` and `src/audit/directory.ts`
- [ ] 2.7 Refactor: one cursor encoder and one range helper

## 3. Fiscal reports

- [ ] 3.1 Build the fake outbox from the E7b examples (list, summary, errors, slow answer) as test support
- [ ] 3.2 Write failing tests for the outbox client (token forwarded to one host only, filters and UTC bounds, 10-page cap and `truncated`, timeout 3,000 ms on a fake clock, 401 and 403 mapping, 5xx mapping, schema validation failure) and implement `src/fiscal/outbox-client.ts` with Ajv
- [ ] 3.3 Write failing tests for the projection (11 members, 4 omitted, environment visible) and the document list route; implement `src/fiscal/documents.ts`
- [ ] 3.4 Write failing tests for the summary and the count reconciliation (delta 0, delta 2, returns counted with credit notes, annulled excluded, pass-through, outbox down gives 200 with `available: false`) and implement `src/fiscal/summary.ts`
- [ ] 3.5 Write the text scan test for tax words (UNCONFIRMED marking) and the README sentence list

## 4. Service, authentication, packaging

- [ ] 4.1 Write failing tests for authentication on all 6 routes (device token 401 with 0 connections, viewer role, wrong role 403, tenant from the token) and implement the router over `cloud-kit`
- [ ] 4.2 Write failing tests for the read-only pool (4 failing writes, reads work) and implement `src/db/readonly-pool.ts` with `default_transaction_read_only=on`
- [ ] 4.3 Write `services/reporting/serverless.yml` (6 `httpApi` GET events, CORS, params per stage, package patterns), the headers test (`Cache-Control: private, no-store`), the wildcard check and `serverless package` without credentials
- [ ] 4.4 Write the local server (loopback, port conflict message, refuses non-local `ADAPTERS`) and the log scan test (no token, no amounts, no probe)
- [ ] 4.5 Write the synthetic load test (372,000 rows by generator through the migrator, 31 days, 4 stores, at most 2,000 ms, totals equal the generator's, plan recorded); drop the rows afterwards
- [ ] 4.6 Refactor: remove duplicated error mapping between handlers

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
- [ ] 6.6 Create `openspec/changes/pos-cloud-reporting/reports/YYYY-MM-DD-step-6-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [ ] 6.7 Mark this step complete only after the tests pass and the report exists

## 7. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [ ] 7.1 Start `services/reporting` from the built output on port 3302 against the local `pos_sync` with the sample sales of the synthetic generator (small size) and the fake outbox (check `lsof -i :3302` first); use tokens made by the test issuer helper, never a real credential, and keep them out of the report
- [ ] 7.2 `curl` every GET route of this change (200 path, 401 without a token, 403 with a token of another store or tenant, 404 where the design says so) and verify status and body shape
- [ ] 7.3 This service has no write route: `curl -X POST` and `-X PUT` against every report route SHALL answer 404 or 405 and change nothing; the only writes are the fixture inserts and deletes of the test cleanup script, after which the row counts equal the baseline
- [ ] 7.4 Check response headers named in the specs (`X-Sync-*`, `Cache-Control`, `Retry-After` where applicable) and that no body or token appears in the service log
- [ ] 7.5 Document every command and response (with tokens replaced by `<token>`) in `reports/YYYY-MM-DD-step-7-curl.md`

## 8. E2E Testing with Playwright (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 8.1 Record N/A in the report: this change has no UI or screen. Playwright runs in wave 6 only

## 9. Update Technical Documentation (MANDATORY)

- [ ] 9.1 Write `services/reporting/README.md` (routes, parameters, business day rule, decimal rules, returns reduce revenue (A-12), unmappable counting, the count reconciliation as an indicator, token forwarding to the outbox, read-only session, variables) with the tax-related sentences marked UNCONFIRMED
- [ ] 9.2 In the report record: the timing and plan of the synthetic load, the result of the comparison with the real P01 sale body (finding F-3), the outbox paths used, and the needs for the orchestrator (read-only role in E3 initdb, storeId filter in E7b)
- [ ] 9.3 If the build finds a difference with `design.md` (a route, a number, a name), update the OpenSpec artifacts first (AGENTS.md section 7), name the change in the report and continue only after the orchestrator confirms the edit touches no frozen contract
- [ ] 9.4 In the report list every input this change needed that no frozen contract provides (the list in `design.md` "Needed but not in a frozen input") and what was done about each

## 10. Lane gate

- [ ] 10.1 `node scripts/check-lane-ownership.mjs L17 --base <wave base>` exits 0 (only the owned paths of `proposal.md` were written; no `vendor/**`, no lockfile)
- [ ] 10.2 `npm run verify:fast` green; `git status` shows no secret, certificate, key or token file

