# Tasks: POS sync ingest service (P12)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L5 (order P12, P05, P13, P16), wave 2, first change of the lane. Wave 0 is merged (E3, E4, E5, vendor copy), and E1 and E2 are merged in the siblings (copy source for `cloud-kit`).
Reports go to `openspec/changes/pos-sync-ingest-service/reports/` of the specs workspace.
Docker: the POS container (`COMPOSE_PROJECT_NAME=027-cc-suit-pos`), database `pos_sync`, through `scripts/with-docker-slot.sh`; Jest `--maxWorkers=2`, database tests `--runInBand`; ports bind to `127.0.0.1`; check `lsof -i :3300` and `:55435` before starting. Tests that run `git` drop every `GIT_*` variable. This lane adds dependencies (`pg`, and `zod` if the loader uses it) to its own workspaces only and never commits the lockfile (the orchestrator regenerates it); report the additions.
Run `node scripts/check-lane-ownership.mjs L5 --base <wave base>` before the last commit.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the branch of lane L5 that the factory worktree provides; outside the factory create `feature/pos-sync-ingest-service` from the wave base. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm green before any change
- [ ] 0.3 Confirm the inputs exist: `contracts/sync-v1/MANIFEST.json`, `packages/sync-core/conformance/index.ts` exporting `runSyncConformance`, `packages/store-ports` exporting `canonicalJson`, the stubs `packages/cloud-kit`, `packages/sync-store-pg`, `services/sync`. Confirm `vendor/k2/` is populated and has no `PENDING` file (amendment A-20; if it is pending, stop and report to the orchestrator, do not create it) and that `jose` is listed in `services/sync/package.json` (A-22 d, informational)
- [ ] 0.4 Confirm the sibling checkouts are at a commit after E1 and E2 (`git -C ../CC_SUIT_TENANT_ADMIN log --oneline | grep -i k2`); record the commits for `PROVENANCE.md`

## 1. cloud-kit: HTTP, tenancy, config (copy, then test)

- [ ] 1.1 Write failing tests for the neutral types and `createRouter` (known route, params, unknown route 404 without stack, 405 not used), `ApiError` mapping, and the import boundary lint of `src/http`
- [ ] 1.2 Copy `router`, `types`, `body`, `cors`, `correlation-id` from TENANT_ADMIN into `packages/cloud-kit/src/http` with the header comment `Copied from CC_SUIT_TENANT_ADMIN/<path> at <commit>`; adapt only imports; make 1.1 pass
- [ ] 1.3 Write failing DB and unit tests for `withTenant` (transaction local value, invalid id, rollback and release) and copy `tenant-transaction`, `tenant-id`, `pool` into `src/db`
- [ ] 1.4 Write failing tests for the config loader (names the variable, never the value, frozen result) and implement `src/config`
- [ ] 1.5 Write failing tests for `createApiHandler` (memoised runtime, 500 without cause and retry, no body or authorization in logs) and copy the wrapper into `src/lambda`
- [ ] 1.6 Write `PROVENANCE.md` and its test (every copied file has an entry, a hash and a commit)

## 2. cloud-kit: K2 verifier

- [ ] 2.1 Write failing tests for `verifyUserToken` over the 12 golden tokens (all refused), a valid user token, `alg none` and `HS256` confusion; read the golden tokens and the JWKS from `vendor/k2/` (amendment A-20; `signTestToken` only for claims the fixtures do not hold; golden tests are never `todo`)
- [ ] 2.2 Write failing tests for `verifyDeviceToken` (entries 1 and 2 accepted, 3 to 12 refused with reasons, role and node type disagree, store scope disagrees, terminal scope and `sub` disagree)
- [ ] 2.3 Copy `verify-tenant-token.ts` (with the E1 `verifyDeviceToken`) into `src/auth`, split into user and device modes, add the `CallerContext` mapping; make 2.1 and 2.2 pass
- [ ] 2.4 Write failing tests for the JWKS key set (https only, loopback with `ADAPTERS=local`, 3,000 ms timeout with a fake clock, 65,537-byte refusal, refetch limit of 1 per 30 s, last good set kept, 2,016-bit key ignored) and implement it
- [ ] 2.5 Add `test-support/signTestToken` and `createTestKeySet` (keys generated at run time, never committed) and a test that no `.pem`, `PRIVATE KEY` or `"d":` string exists in the package
- [ ] 2.6 Write failing tests for `expGraceSeconds` (default 0, 86,400 accepted, above 604,800 refused), the 60 s `nbf` skew (59 s accepted, 61 s refused) and the `KeySetStore` port (restart with the network down); implement them
- [ ] 2.7 Refactor: one place for base64url and JWK helpers

## 3. sync-store-pg: pure parts first

- [ ] 3.1 Write failing tests for `applyToRanges` (accept at m+1, jump, fill inside a range with split, fill at an end, confirm resolutions of the E5 D8 table, merge of equal neighbours) and the property test (1,000 seeded operations against a per-number model, plus the deliberate overlap caught)
- [ ] 3.2 Implement `src/ranges.ts`; make 3.1 pass
- [ ] 3.3 Write failing tests for the alert helpers (dedup key per code, details truncation at 128, no body) and implement `src/alerts.ts` with the `AlertNotifier` port and the structured-log adapter
- [ ] 3.4 Write failing tests for `createBodyValidator` (the 9 scenarios of the `sync-store-pg` requirement "Sale body validator": sale and return accepted, `REFUND`, missing, lower-case and non-string kind rejected with `BODY_KIND_INVALID`, `TILL_EVENT` not checked, identity members, absent members, same answers as `saleKindValidator` of the E5 fixtures over the same bodies) and implement `src/body-validator.ts`; make it the default of `createPgSyncReceiver`

## 4. sync-store-pg: tables (failing DB test, changeset, harness registration for each)

- [ ] 4.1 `sync_terminal`: failing DB test (columns, checks, pk, RLS forced, cross-tenant read 0 rows, insert with another tenant refused); `0001-sync-terminal.sql` from the template with the `-- shared: sync-store-pg` header and rollback; register in the harness
- [ ] 4.2 `sync_item`: same three parts plus the unique `(tenant_id, item_uuid)`, the generated `body` column, grants `SELECT, INSERT` only and the immutability trigger; `0002-sync-item.sql`
- [ ] 4.3 `sync_gap`: same three parts, `0003-sync-gap.sql`
- [ ] 4.4 `sync_alert`: same three parts with the unique `(tenant_id, code, dedup_key)`, `0004-sync-alert.sql`
- [ ] 4.5 `npm run check:service-changelogs`; `db:reset` then `db:migrate` twice; harness audit shows 4 of 4 isolated and the leaky canary still caught
- [ ] 4.6 Shared-header test: the 4 files contain no object other than the allowed ones

## 5. sync-store-pg: the receiver

- [ ] 5.1 Write the factory `conformance/pg-sync-factory.ts` with every hook, forwarding the options of `createInMemorySyncServer` (`bodyValidator` included, so the A-12 scenarios can build the server with `saleKindValidator`), and a first test file that calls `runSyncConformance('pg-cloud', factory, {role: 'CLOUD'})`; it fails (red) because the receiver does not exist
- [ ] 5.2 Implement the binding and key lookup steps (D4 rows 2 to 4) with the advisory lock and `ON CONFLICT`; run the `matrix` block until green
- [ ] 5.3 Implement mark and gaps (`SALE` rule, rows 1 and 5) and `getHighWaterMark`, `confirmGaps`, `queryUploadStatus`; run `hwm`, `gaps`, `ack` blocks until green
- [ ] 5.4 Implement alerts in the transaction, the post-commit notifier and `flushAlerts`; run `alert` block until green
- [ ] 5.4a Run the A-12 scenarios of E5 (`wire` and `matrix` blocks, `BODY_KIND_INVALID`) through the factory with `saleKindValidator`, and the same bodies through `createBodyValidator()`; both must give the same answers
- [ ] 5.5 Implement `onAccepted` hook and its two scenarios (new items only, failure rolls back)
- [ ] 5.6 Run `isolation`, `durability`, `skew` and `chaos` blocks (20 seeds, kill sweep) until green; add the parallel-upload test (two connections, same 50 keys) and the 100-way deadlock test
- [ ] 5.7 Run `runLayerProof('L5', 'CLOUD', factory)`; record the result
- [ ] 5.8 Write failing tests for the extension points (default cloud behaviour, role `BRANCH` answers level 1, reader reports a downstream rejection, recall port is called) and implement `role`, `ackLevelReader` and `recall` in the receiver; document the port types in the package README for P15
- [ ] 5.9 Refactor: remove duplicated SQL text between lookups into one module of statements; re-run the whole suite

## 6. HTTP adapter and service

- [ ] 6.1 Write failing handler tests for the order of checks (6 scenarios of `sync-ingest-http-api`) and the response headers; implement `src/http/sync-handlers.ts` over the receiver port
- [ ] 6.2 Write the import-boundary lint test and the test that the handlers run over `createInMemorySyncServer({role:'BRANCH'})`
- [ ] 6.3 Write failing tests for the log line (counts present, probes absent) and the 100-item timing test (placeholder 1,500 ms); implement the logging
- [ ] 6.4 Write `services/sync/serverless.yml` (frameworkVersion 3, `nodejs22.x`, one `api` function, 6 events, CORS with `exposedResponseHeaders`, package patterns `dist/src/**`), the params files per stage with no `${ssm:}` in `local`, and the tests (event list, wildcard refused, package content, `serverless package` without credentials)
- [ ] 6.5 Implement `src/handlers/api.ts` (Lambda entry over `cloud-kit`), `src/core/compose.ts` and `src/local/server.ts` (loopback only, port from `POS_SYNC_PORT`, refuses non-local `ADAPTERS`); tests for the port conflict and the loopback bind
- [ ] 6.6 Refactor: remove duplicated schema-loading code between handlers

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 7.1 Run the unit tests of every workspace this change touches and of the E3 skeleton tests (`workspaces`, `scripts`, `stubs`, `paths`, `ownership`); update only the stub tests that this change legitimately outdates (a stub that became real), never a frozen contract test
- [ ] 7.2 Map every scenario of `specs/*/spec.md` of this change to a test (table in the report: scenario, test file, test name); add the missing tests before the code is considered done
- [ ] 7.3 Mutation spot check by hand for the three rules with the highest risk named in `design.md` (change the rule, see a test fail, restore)

## 8. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 8.1 Prepare: `npm run db:up` through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-pos`); capture the baseline of the databases this change touches (user table count, row counts of its tables, role list)
- [ ] 8.2 Run targeted tests (`npm run test:unit --workspace <workspace>` with `--maxWorkers=2`, database tests with `--runInBand`); record passed, failed, skipped (0 skipped expected)
- [ ] 8.3 Run the broader suite `npm run verify` (Docker steps through the slot script); record totals and runtime
- [ ] 8.4 Verify the post-test database state equals the baseline (test data is removed by the tests; no leftover rows); restore if not
- [ ] 8.5 `npm run db:destroy`; confirm `docker ps` and `docker volume ls` list nothing of the project
- [ ] 8.6 Create `openspec/changes/pos-sync-ingest-service/reports/YYYY-MM-DD-step-8-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [ ] 8.7 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [ ] 9.1 Start the service from the built output on its dev port (check `lsof -i :<port>` first); use tokens made by the test issuer helper, never a real credential, and keep them out of the report
- [ ] 9.2 `curl` every GET route of this change (200 path, 401 without a token, 403 with a token of another store or tenant, 404 where the design says so) and verify status and body shape
- [ ] 9.3 `curl` every POST, PUT, PATCH route (success, 422 or 400 validation, 409 where the design says so); after each write restore the database state (delete the rows through the test cleanup script or the rollback of the fixture) and verify the row counts equal the baseline
- [ ] 9.4 Check response headers named in the specs (`X-Sync-*`, `Cache-Control`, `Retry-After` where applicable) and that no body or token appears in the service log
- [ ] 9.5 Document every command and response (with tokens replaced by `<token>`) in `reports/YYYY-MM-DD-step-9-curl.md`

## 10. E2E Testing with Playwright (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 10.1 Record N/A in the report: this change has no UI or screen. Playwright runs in wave 6 only

## 11. Update Technical Documentation (MANDATORY)

- [ ] 11.1 Write `packages/cloud-kit/README.md` (entries, verifier modes, the copy rule, provenance), `packages/sync-store-pg/README.md` (tables, matrix in SQL terms, hooks, how the branch server reuses the handlers and the DDL) and a section in `services/sync/README.md` (routes, headers, local run, params)
- [ ] 11.2 Add to `CLAUDE.md` of the service (L5 owns `services/sync/**`) the rules: tenant only from the token, no body in logs, receivers must pass `runSyncConformance`
- [ ] 11.3 In the report record: the suite counts per block, the 20 chaos seeds, the timing of the 100-item batch, the dependencies added, and the state of `vendor/k2/` found at build time (A-20)
- [ ] 11.4 If the build finds a difference with `design.md` (a route, a number, a name), update the OpenSpec artifacts first (AGENTS.md section 7), name the change in the report and continue only after the orchestrator confirms the edit touches no frozen contract
- [ ] 11.5 In the report list every input this change needed that no frozen contract provides (the list in `design.md` "Needed but not in a frozen input") and what was done about each

## 12. Lane gate

- [ ] 12.1 `node scripts/check-lane-ownership.mjs L5 --base <wave base>` exits 0 (only the owned paths of `proposal.md` were written; no `vendor/**`, no lockfile)
- [ ] 12.2 `npm run verify:fast` green; `git status` shows no secret, certificate, key or token file

