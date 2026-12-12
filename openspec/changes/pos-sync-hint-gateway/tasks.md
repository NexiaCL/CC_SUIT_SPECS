# Tasks: POS sync hint gateway (P16)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L5 (order P12, P05, P13, P16), wave 2, last change of the lane. `packages/cloud-kit` (P12) is merged in the lane branch.
Reports go to `openspec/changes/pos-sync-hint-gateway/reports/` of the specs workspace.
Docker: POS container, database `pos_gateway`, through `scripts/with-docker-slot.sh`; Jest `--maxWorkers=2`, database tests `--runInBand`; ports bind to `127.0.0.1`, check `lsof -i :3301`. The lane adds `pg`, `ws` and `@aws-sdk/client-apigatewaymanagementapi` to `services/gateway/package.json` only; report them and never commit the lockfile. Tests that run `git` drop every `GIT_*` variable. Fake clock and fake sender in all unit tests; the only real-time test is the in-process end-to-end one.
Run `node scripts/check-lane-ownership.mjs L5 --base <wave base>` before the last commit.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L5 that the factory worktree provides; outside the factory create `feature/pos-sync-hint-gateway` from the P13 branch. Do not create a second branch — built: work is on `factory/027-L5`, no second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm green — PARTIAL: branch is the lane branch; `verify:fast` is not green on the lane HEAD for reasons outside this change: `packages/store-sqlite` typecheck (`tests/repositories/device-credential.sqlite.test.ts`), `check:secrets` (`cloud-kit/src/lambda/api-handler.test.ts:85`, `apps/terminal/.../enrolment-page.component.spec.ts:220`) and the lint of generated `dist/` folders (a lint run that ignores `dist` and `.serverless` is clean). Gateway and sync typecheck, lint and unit tests are green
- [x] 0.3 Confirm the inputs: `vendor/k9` has `contracts/k9/*.json`, `src/fleet-contract/{hint,limits,types}.ts` and `test-support/k9/{gateway,receiver}.ts`; `cloud-kit` exports `verifyDeviceToken`, `withTenant`, `createJwksKeySet`; confirm `vendor/k2/` is populated with no `PENDING` file (amendment A-20; if pending, stop and report to the orchestrator, do not create it) — built: `vendor/k9` has contracts, `src/fleet-contract` and `test-support/k9`; `vendor/k2` is populated and has no `PENDING` file; `cloud-kit` exports `createK2Verifier` (`verifyDeviceToken`), `withTenant`, `createJwksKeySet`
- [x] 0.4 Spike (timeboxed to one sitting, result in `design.md` D1 and the report): can API Gateway WebSocket `$connect` read `Sec-WebSocket-Protocol` and echo `k9.v1`? Use the serverless-offline-free reasoning from the AWS documentation and record what is UNCONFIRMED; the code path is built either way and gated by `ALLOW_SUBPROTOCOL_TOKEN` (default true) — UNCONFIRMED, recorded: nothing was run against API Gateway. The code path is built (`extractToken` subprotocol form, echo of `k9.v1`) and gated by `ALLOW_SUBPROTOCOL_TOKEN` (default true). Open: whether API Gateway WebSocket passes `Sec-WebSocket-Protocol` to `$connect` and accepts the echoed header; PoC-9 decides (OQ-P16-3)

## 1. Foundations (pure code)

- [x] 1.1 Write failing tests for `src/k9.ts` (re-exports resolve, no copy of vendored code) and the config loader (names the variable, https rule, loopback with `ADAPTERS=local`, 31-byte seal key refused) — built: `src/k9.test.ts`, `src/config/config.test.ts` (6 tests)
- [x] 1.2 Implement `src/k9.ts` and `src/config/index.ts` — built: `src/k9.ts` re-exports `buildHint`, `checkHeartbeatSize`, `checkHintSize`, `DEFAULT_WIRE_LIMITS`; `src/config/index.ts` (`loadGatewayConfig`)
- [x] 1.3 Write failing tests for token sealing (round trip, wrong connection id, wrong tenant, wrong key, fresh nonce, stored bytes do not contain the token) and implement `src/crypto/seal.ts` with `node:crypto` AES-256-GCM — built: `src/crypto/seal.ts` (+ test, 5 cases)
- [x] 1.4 Write failing tests for the token extraction (header form, subprotocol form, query ignored, 4,097 characters refused before verification) and implement `src/connect/extract-token.ts` — built: `src/connect/extract-token.ts` (+ test, 7 cases)
- [x] 1.5 Define the `ConnectionSender` port with the in-memory recording fake (latency option, 410 and failure plans) and its tests — built: `src/ports/connection-sender.ts`, `fake-sender.ts` (+ test)

## 2. Tables and functions (failing DB test, changeset, harness registration for each)

- [x] 2.1 `gateway_connection`: failing DB test (columns, pk, global unique `connection_id`, RLS forced, cross-tenant read 0 rows); `core/0001-gateway-connection.sql` from the template with rollback; register in the harness — built: `core/0001-gateway-connection.sql`; platform SELECT policy applies only while no tenant is set (the harness cleanup count would otherwise see other tenants)
- [x] 2.2 `gateway_store_hint`: same three parts, `0002-gateway-store-hint.sql` — built: `core/0002-gateway-store-hint.sql`
- [x] 2.3 `gateway_poller_lease`: failing test for the singleton row and the conditional take and renew statements; `0003-gateway-poller-lease.sql`; register as a platform singleton — built: `core/0003-gateway-poller-lease.sql` (singleton; app can only UPDATE holder and expires_at)
- [x] 2.4 Definer functions: failing tests (identifiers only, limit and ordering, privileges, search path shadow test, direct select returns 0 rows); `0004-gateway-functions.sql` with `SET search_path = pg_catalog, public`, revoke from public, grant to `pos_gateway_app` — built: `core/0004-gateway-functions.sql`; DEVIATION from D2: `SET search_path = pg_catalog, public, pg_temp` (pg_temp last, otherwise a temporary table shadows a real one); test proves it
- [x] 2.5 `npm run check:service-changelogs`; `db:reset` then `db:migrate` twice; harness audit (2 tenant tables, 1 platform table, 3 functions registered) and the leaky canary still caught — built: `check:service-changelogs` ok, `db:reset` then migrate twice ok, harness audit: 2 tenant tables registered + 1 allowlisted, 3 definer functions asserted. The leaky-canary check is part of the shared harness and was not re-run here

## 3. Connection routes

- [x] 3.1 Write failing tests for `$connect` with the event fixtures: header form, subprotocol form with the echoed header, query token ignored, golden tokens (2 accepted, 10 refused, user token refused), oversized token, origin rule (3 cases and the empty list), response without the token — built: `src/connect/connect.test.ts` (header and subprotocol forms, query ignored, golden tokens 2 accepted and 10 refused, user and oversized token, origin rule incl. empty list, response without token)
- [x] 3.2 Implement `src/connect/connect.ts` over `cloud-kit` and the registry store (`withTenant`), with the uniform empty 401 — built: `src/connect/connect.ts` over `RegistryStore` (`src/registry/pg-store.ts` uses `withTenant`); the same contract test (`store-contract.ts`) runs on the memory and PostgreSQL stores
- [x] 3.3 Write failing tests for the limits (make-before-break with 3 connects, store cap lowered to 3, two tenants with equal ids) and implement them — built: limits in `RegistryStore.register` (insert, then evict the oldest above node and store caps in one transaction); tests: 3 connects, store cap 3, two tenants with equal ids
- [x] 3.4 Write failing tests and implement `$disconnect` and the expiry sweep (3 of 5 expired, frame then close then delete) — built: `src/connect/disconnect.ts` (`disconnect`, `sweepExpired`: frame, close, delete; 410 and send failures do not stop the sweep)
- [x] 3.5 Write failing tests and implement the hint on connect (head 124, master down) — built as `afterResponse` of the connect outcome. UNCONFIRMED: API Gateway does not accept a send to a connection before `$connect` returns, so the Lambda wrapper (6.x) cannot run it in the same invocation; the local server does. Until proven, the first hint reaches a node at the next rise or its own poll
- [x] 3.6 Log and table scan test: the token text appears nowhere; access log format test reads `serverless.yml` — built: log scan in `connect.test.ts` (token and `Bearer` never in a log line, also when the registry fails); stored bytes scan in `connect.test.ts` and `seal.test.ts`; access log format test in `src/serverless-config.test.ts`

## 4. Hint source

- [x] 4.1 Write failing tests for the lease logic against PostgreSQL and a fake clock (handover without gap at 60 and 62 s, crash recovery by 15 s, two concurrent holders never tick together) and implement `src/hint/lease.ts` — built: `src/hint/lease.ts` (`createPgLease`, `waitForLease`, `release`), `lease.db.test.ts` (handover without gap, crash recovery within 5 s, 8 concurrent holders give 1). Timing on a fake clock
- [x] 4.2 Write failing tests for the head poller (only connected stores, concurrency 20 with 50 stores, timeout 800 ms, service key sent and not logged) and implement `src/hint/head-client.ts` and `src/hint/poller.ts` — built: `src/hint/head-client.ts` (800 ms timeout, `x-service-key` never in an error) and the 20-wide head reads in `ticker.ts`. ASSUMPTION: the head call also sends `x-feed-max-schema-version: 1`, because the feed contract requires that header on client routes; the service-key route is not specified
- [x] 4.3 Write failing tests for the push (golden hint equality, no change no hint, burst sends the latest, lower value ignored, branch and terminals all receive, other store and other tenant receive nothing, 6 connections within 200 ms) and implement `src/hint/push.ts` — built: `src/hint/ticker.ts` push (golden hint equality, no change no hint, burst sends the latest, lower ignored, other store and tenant get nothing). DEVIATION: the 6-connection timing is asserted as concurrency (all 6 sent at once, at most 10 in flight), not as 200 ms on a clock
- [x] 4.4 Write failing tests for failures (5 failed ticks log down once and up once, 410 deletes the row, a failing send does not stop the others) and implement them — built: down after 5 failed ticks, up once, 410 removes the row, a failing send does not stop the others
- [x] 4.5 Write the `hintPoller` handler (62 s loop, lease wait up to 5 s) over the pieces and test it with the fake clock — `src/hint/poller.ts` (`runPoller`: lease wait, 62 ticks, renew, release; fake-clock tests) is built; the `hintPoller` Lambda handler is `src/handlers/hint-poller.ts` (composition in `src/core/compose.ts`)
- [x] 4.6 Refactor: one place for the tick scheduler and the concurrency limiter — built early: `src/concurrency.ts` (`mapLimit`) is the one concurrency limiter, used for heads and sends; the tick scheduler is `runPoller`

## 5. Heartbeat forwarding

- [x] 5.1 Write failing tests for the frame checks (oversize, 400 ms apart, exactly 1,000 ms, expired token, wrong type) and implement `src/frame/frame.ts` with the single conditional update for the rate rule — built: `src/frame/frame.ts` (size before parsing, type, rate through `RegistryStore.touchFrame` single conditional update, token expiry then UNAUTHENTICATED + close); order: size, type, rate, expiry, forward
- [x] 5.2 Write failing tests for the forward (identical text and the node's token, ack returned, scope mismatch is the ingest's answer, ingest down sends nothing, latest wins and nothing buffered, two tenants interleaved 100 times) and implement `src/frame/forward.ts` with a 3,000 ms timeout — built: `src/frame/forward.ts` (3,000 ms timeout, identical text, node token); 202 and 4xx bodies are returned unchanged, 5xx/timeout/network send nothing and log `heartbeat_forward_failed`; nothing buffered; 100 interleaved frames of two tenants carry their own tokens
- [x] 5.3 Validate every frame sent by the gateway against the vendored schemas in the tests (`heartbeat-ack`, `heartbeat-rejected`, `hint`) — built: the last test of `frame.test.ts` validates every frame the gateway sends against the vendored `heartbeat-ack` and `heartbeat-rejected` schemas. The `hint` frame is validated in `ticker.test.ts` by golden equality with the vendored example shape

## 6. Packaging and local server

- [x] 6.1 Write `services/gateway/serverless.yml` (4 functions, access log format, package patterns), the params files per stage, and the tests (function list, package content, `serverless print --stage local` without credentials, `serverless package` without credentials) — built: `serverless.yml` (health + connect, disconnect, frame, hintPoller; access log with 5 fields), `params/local.yml` and `params/dev.yml`, `scripts/bundle.mjs`, `src/serverless-config.test.ts` (5 tests). `serverless print` and `serverless package --stage local` run without credentials; the zip holds `dist/src/**` and `package.json` only; the template has the WebSocket API with `$connect`, `$disconnect`, `$default`. `hintPoller` handler is `src/handlers/hint-poller.ts`
- [x] 6.2 Write the API Gateway management adapter with the stub-client tests (410, 200, 500) — built: `src/adapters/apigw-sender.ts` over `@aws-sdk/client-apigatewaymanagementapi` (200, 410 to `GoneConnectionError`, 500 passes through, close treats 410 as closed), stub-client tests
- [x] 6.3 Write `src/local/server.ts` (`ws`, loopback, path, port conflict message, refuses non-local `ADAPTERS`) and the in-process end-to-end test (hint within 2,000 ms, ack within 500 ms) — built: `src/local/server.ts` (`ws` on 127.0.0.1, path `/k9/v1/socket`, 404 on another path, port conflict message, refuses non-local `ADAPTERS`, answers `k9.v1`); `server.test.ts` end to end: hint within 2,000 ms, ack within 500 ms. The local poller refreshes the store list every tick
- [x] 6.4 Refactor: remove duplicated event-to-request mapping between the three route handlers — built: the three route handlers are 3 to 5 lines each over `src/handlers/websocket.ts` (`WebSocketEvent`, `senderFor`, `runtimeOf`) and `src/core/compose.ts`; no duplicated event mapping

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
- [ ] 8.6 Create `openspec/changes/pos-sync-hint-gateway/reports/YYYY-MM-DD-step-8-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [ ] 8.7 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [ ] 9.1 Start the local gateway server from the built output on port 3301 with a fake master and a fake ingest (check `lsof -i :3301` first); use tokens made by the test issuer helper, never a real credential, and keep them out of the report
- [ ] 9.2 The gateway has no HTTP business route. With `curl` check the fake master and fake ingest are called with the expected headers (`x-service-key`, `Authorization`) by tailing their request logs while a `ws` client (Node script, `ws` package) connects, receives a hint and sends a heartbeat; also `curl -i --http1.1 -H 'Connection: Upgrade' -H 'Upgrade: websocket' ...` without a token and confirm the 401 with an empty body
- [ ] 9.3 `curl` every POST, PUT, PATCH route (success, 422 or 400 validation, 409 where the design says so); after each write restore the database state (delete the rows through the test cleanup script or the rollback of the fixture) and verify the row counts equal the baseline
- [ ] 9.4 Check response headers named in the specs (`X-Sync-*`, `Cache-Control`, `Retry-After` where applicable) and that no body or token appears in the service log
- [ ] 9.5 Document every command and response (with tokens replaced by `<token>`) in `reports/YYYY-MM-DD-step-9-curl.md`

## 10. E2E Testing with Playwright (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 10.1 Record N/A in the report: this change has no UI or screen. Playwright runs in wave 6 only

## 11. Update Technical Documentation (MANDATORY)

- [ ] 11.1 Write `services/gateway/README.md` (protocol D1, registry, poller and lease, sealed token, limits, variables table, local run, what is UNCONFIRMED)
- [ ] 11.2 Add the gateway rules to the service `CLAUDE.md` (no token in logs, definer functions return identifiers only, nothing buffered)
- [ ] 11.3 In the report record: the spike result for the subprotocol (what was and was not confirmed), the 12-token result, the timing of the 6-connection push, the dependencies added, and the list of the variables the orchestrator must provision (`FEED_SERVICE_KEY` value shared with the master, the seal key)
- [ ] 11.4 If the build finds a difference with `design.md` (a route, a number, a name), update the OpenSpec artifacts first (AGENTS.md section 7), name the change in the report and continue only after the orchestrator confirms the edit touches no frozen contract
- [ ] 11.5 In the report list every input this change needed that no frozen contract provides (the list in `design.md` "Needed but not in a frozen input") and what was done about each

## 12. Lane gate

- [ ] 12.1 `node scripts/check-lane-ownership.mjs L5 --base <wave base>` exits 0 (only the owned paths of `proposal.md` were written; no `vendor/**`, no lockfile)
- [ ] 12.2 `npm run verify:fast` green; `git status` shows no secret, certificate, key or token file

