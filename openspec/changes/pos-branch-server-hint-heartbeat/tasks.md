# Tasks: POS branch server hint and heartbeat (P17)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L10 (order P15, P17), wave 3, after P15 is merged into the lane branch. Owned paths: `services/branch-server/**`; `src/server.ts` stays as E3.
Reports go to `openspec/changes/pos-branch-server-hint-heartbeat/reports/` of the specs workspace.
Docker: the POS container, database `pos_branch`, through `scripts/with-docker-slot.sh` only for the tests that touch `k4_state`; most tests use fakes and a fake gateway on an ephemeral loopback port. Jest `--maxWorkers=2`, database tests `--runInBand`. The lane adds `ws` to `services/branch-server/package.json` only; report it and never commit the lockfile. Tests that run `git` drop every `GIT_*` variable. Real timers only in the 4 tests marked `(real time)`.
Run `node scripts/check-lane-ownership.mjs L10 --base <wave base>` before the last commit.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L10 that the factory worktree provides (P15 is merged there); outside the factory create `feature/pos-branch-server-hint-heartbeat` from the P15 branch. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm green (NOT TICKED: the one-command form stops at three root failures, `workspaces`, `shared-files` (siblings) and `lockfile` (`ws` declared, lock not regenerated); each step of `verify:fast` was run one by one, see `reports/2026-12-23-step-7-unit-test-and-db-verification.md`) (run 3 lane c15: still not green, the root test:unit has the two known red suites `workspaces` and `shared-files`; the lockfile red is gone; see reports/2026-12-23-step-7-broader-suite.md)
- [x] 0.3 Confirm the inputs: `vendor/k9` schemas and `src/fleet-contract/{hint,limits,version}.ts`, the P15 runtime (`getRuntime`, `pullNow`, `queueStats`, `relayState`, `k4_state` reader, token manager, LAN auth wrapper), and the P16 design D1 literals (path, subprotocol), and that `@cc-suit/sync-core` exports `propagationBudget`, `maxTerminalPollSeconds`, `PROPAGATION_TARGET_SECONDS` and the vector file exists (amendment A-13, built in wave 0 by lane 0A); record any name that differs
- [x] 0.4 Compare the LAN contract table of design D1 with the same table in `pos-terminal-hint-heartbeat-client` (P18) and record the result in the report (they must be identical; the table is copied verbatim and the P23 parity test is the guard, finding F-2)

## 1. Configuration and the budget rule (pure code first)

- [x] 1.1 Write the failing test that imports `propagationBudget`, `maxTerminalPollSeconds` and `PROPAGATION_TARGET_SECONDS` from `@cc-suit/sync-core` and runs every row of `contracts/sync-v1/propagation-budget.vectors.json` (5, 3 and the invalid rows), and the scan test that no own budget function or `budget.ts` exists; implement only the mapping `budgetInputFromConfig(config)` in `src/extensions/propagation/` (no arithmetic); make 1.1 pass
- [x] 1.2 Write failing tests for the config additions of D6 (ranges, wss rule, loopback ws with `ADAPTERS=local`, errors name the variable only, `PACKAGE_VERSION` pattern) and implement them in `src/config.ts`
- [x] 1.3 Write failing tests for the startup check (defaults log `poll_budget total=17 slack=3`, `K4_POLL_SECONDS` 9 exits with shortfall 1) and wire it into `main.ts`
- [x] 1.4 Write failing tests for `PropagationRecorder` (line format for hint and poll, ring of 200, no ids or tokens in lines) and implement it with an injectable monotonic clock

## 2. Cloud socket

- [x] 2.1 Build the test fixture: a fake gateway on an ephemeral loopback port with controls (accept, refuse, send frame, close, stay silent)
- [x] 2.2 Write failing tests for the handshake (subprotocol, bearer, no query), `ws:` refusal outside local, the grep test for `rejectUnauthorized`; implement `src/extensions/cloud-socket/socket.ts`
- [x] 2.3 Write failing tests for reconnect ceilings (8 attempts), reset after 31 s, no reset after 5 s; implement the backoff with an injectable random
- [x] 2.4 Write failing tests for rotation (make before break at 540 s, new connection fails for 10 s, gateway closes at expiry); implement it
- [x] 2.5 Write failing tests for frame handling and liveness (36 s silence, ping without pong, 4,097-byte frame closes with 1009, rejected frame logs the code only); implement them
- [x] 2.6 Write failing tests for "no inbound" (one server handle, no `createServer` or `listen` in the module, one `EXPOSE`) and for "work continues with the socket down" (60 s outage on the fake clock)
- [x] 2.7 Refactor: one backoff helper shared with the relay worker of P15 if the signatures allow it, otherwise a documented copy

## 3. Hint to the LAN

- [x] 3.1 Write failing tests for hint validation (golden accepted, foreign store, extra member, not newer, oversize) and implement `src/extensions/hint/hint-service.ts`
- [x] 3.2 Write failing tests for single-flight pulls (burst of 3 hints gives at most 2 pulls) and the retry rule (3 retries at 1,000 ms, then `hint_seq_not_reached`); implement them over `pullNow()`
- [x] 3.3 Write failing tests for the long-poll route (immediate answer, wait then release within 50 ms, 204 at the timeout, 6 waiters released, waiter below and above the new sequence, capacity 100 and 429, abort frees the slot, bad parameters, unauthenticated is not a waiter) and implement `src/extensions/hint/lan-hint-route.ts` with the LAN auth wrapper of P15
- [x] 3.4 Write failing tests for release rules (not on receipt of a cloud hint, after commit, poll-driven rise releases, hint size) and implement `release(seq)` subscribed to `k4_state` changes
- [x] 3.5 Test headers: `Cache-Control: no-store` and `X-Branch-Cloud-Link` on every answer
- [x] 3.6 Refactor: one hint builder through the vendored `buildHint`

## 4. Heartbeats

- [x] 4.1 Write failing tests for the own heartbeat (content validates, before the first page, schedule 0, 10, 12, 20 s, change inside the second, invalid frame not sent, HTTP fallback without queueing, offset from the ack) and implement `src/extensions/heartbeat/own.ts`
- [x] 4.2 Write failing tests for the LAN heartbeat route (golden accepted, the five rejections with schema-valid bodies, duplicate message id, branch token refused, headers) and implement `src/extensions/heartbeat/lan-route.ts` with `negotiateSchemaVersion` and the vendored schema
- [x] 4.3 Write failing tests for the clock basis (estimated example `...10.400Z` to `...10.000Z`, unknown, 61 s old) and for the cloud link header (29 s and 31 s) and implement them
- [x] 4.4 Write failing tests for the relay (latest per node, unsent only, expired token dropped, outage 40 s then only the latest, 150 entries split 100 and 50, per-entry rejection logged by code, no token in logs, restart clears) and implement `src/extensions/heartbeat/relay.ts`
- [x] 4.5 Refactor: one K9 frame validator module (Ajv instances built once)

## 5. Acceptance in process

- [x] 5.1 (real time) Write the hint-path test: fake gateway, fake master (50 ms), one waiting LAN client, 30 runs; assert 1,000 ms each and record p50, p95 and max
- [x] 5.2 (real time) Write the poll-fallback test (socket down, 5 runs, at most 6,000 ms) and the gateway restart test
- [x] 5.3 Wire everything in `src/extensions/index.ts` and `src/runtime.ts`, and run the whole service against the fakes for 60 simulated seconds as a smoke test (socket, heartbeats, hint, relay) with no unhandled rejection
- [x] 5.4 Run the P15 suites again (LAN security, conformance in role BRANCH) to prove this change did not weaken them

## 6. Review and Update Existing Unit Tests (MANDATORY)

- [x] 6.1 Run the unit tests of every workspace this change touches and of the E3 skeleton tests (`workspaces`, `scripts`, `stubs`, `paths`, `ownership`); update only the stub tests that this change legitimately outdates (a stub that became real), never a frozen contract test
- [x] 6.2 Map every scenario of `specs/*/spec.md` of this change to a test (table in the report: scenario, test file, test name); add the missing tests before the code is considered done
- [x] 6.3 Mutation spot check by hand for the three rules with the highest risk named in `design.md` (change the rule, see a test fail, restore)

## 7. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 7.1 Prepare: `npm run db:up` through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-pos`); capture the baseline of the databases this change touches (user table count, row counts of its tables, role list)
- [x] 7.2 Run targeted tests (`npm run test:unit --workspace <workspace>` with `--maxWorkers=2`, database tests with `--runInBand`); record passed, failed, skipped (0 skipped expected)
- [x] 7.3 Run the broader suite `npm run verify` (Docker steps through the slot script); record totals and runtime (run 3 lane c15, reports/2026-12-23-step-7-broader-suite.md: every part of `verify` run step by step and recorded, `check:image` included (pass); the two known root reds and the store-sqlite crash test are outside this change)
- [x] 7.4 Verify the post-test database state equals the baseline (test data is removed by the tests; no leftover rows); restore if not
- [x] 7.5 `npm run db:destroy`; confirm `docker ps` and `docker volume ls` list nothing of the project
- [x] 7.6 Create `openspec/changes/pos-branch-server-hint-heartbeat/reports/YYYY-MM-DD-step-7-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [x] 7.7 Mark this step complete only after the tests pass and the report exists (run 3 lane c15: all tests of this change pass, 359 unit and 172 database, 0 skipped; the reports exist)

## 8. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 8.1 Start the branch server on 3303 with a generated test certificate, test identity file, fake gateway, fake master and fake ingest (check `lsof -i :3303` first); use `curl --pinnedpubkey` and a helper that builds the K2 proof for each request; use tokens made by the test issuer helper, never a real credential, and keep them out of the report (run 3 lane c15: reports/2026-12-23-step-8-curl.md)
- [x] 8.2 `curl` every GET route of this change (200 path, 401 without a token, 403 with a token of another store or tenant, 404 where the design says so) and verify status and body shape (run 3 lane c15: reports/2026-12-23-step-8-curl.md; another tenant or store is the uniform 401 per P15 D3, finding 1 of the report, there is no 403 for it)
- [x] 8.3 `curl` every POST, PUT, PATCH route (success, 422 or 400 validation, 409 where the design says so); after each write restore the database state (delete the rows through the test cleanup script or the rollback of the fixture) and verify the row counts equal the baseline (run 3 lane c15: reports/2026-12-23-step-8-curl.md; these routes write no row of their own, the restore is shown in the P15 report)
- [x] 8.4 Check response headers named in the specs (`X-Sync-*`, `Cache-Control`, `Retry-After` where applicable) and that no body or token appears in the service log (run 3 lane c15: reports/2026-12-23-step-8-curl.md)
- [x] 8.5 Document every command and response (with tokens replaced by `<token>`) in `reports/YYYY-MM-DD-step-8-curl.md` (run 3 lane c15: reports/2026-12-23-step-8-curl.md)

## 9. E2E Testing with Playwright (N/A with reason, AGENT MUST DOCUMENT)

- [x] 9.1 Record N/A in the report: this change has no UI or screen. Playwright runs in wave 6 only (N/A with reason in reports/2026-12-23-step-8-curl.md)

## 10. Update Technical Documentation (MANDATORY)

- [x] 10.1 Extend `services/branch-server/README.md` with the hint and heartbeat section (socket, rotation, LAN long poll, heartbeat relay, budget rule and defaults, new variables) and `docs/lan-api.md` with the two LAN routes of design D1 (run 3 lane c15: services/branch-server/README.md and services/branch-server/docs/lan-api.md, inside the lane ownership)
- [x] 10.2 Record in the report the measured p50, p95 and maximum of the in-process runs and state clearly that the 20 second end-to-end measurement is made by P21 and P23 with real nodes (reports/2026-12-23-step-7-unit-test-and-db-verification.md and reports/2026-12-23-step-10-docs-and-gate.md)
- [x] 10.3 List for the orchestrator the cross-lane literals of design D1 (path, query names, headers) so the parity test of P23 can compare them with P18 (last table of services/branch-server/docs/lan-api.md and reports/2026-12-23-step-10-docs-and-gate.md)
- [x] 10.4 If the build finds a difference with `design.md` (a route, a number, a name), update the OpenSpec artifacts first (AGENTS.md section 7), name the change in the report and continue only after the orchestrator confirms the edit touches no frozen contract (OPEN, awaiting orchestrator confirmation: the spec edit of run 2 (scenario "Handles") is the difference on record; no new difference found in run 3) — CONFIRMED 2026-12-23 by the user: the edits touch no frozen contract
- [x] 10.5 In the report list every input this change needed that no frozen contract provides (the list in `design.md` "Needed but not in a frozen input") and what was done about each (reports/2026-12-23-step-10-docs-and-gate.md)

## 11. Lane gate

- [x] 11.1 `node scripts/check-lane-ownership.mjs L10 --base <wave base>` exits 0 (only the owned paths of `proposal.md` were written; no `vendor/**`, no lockfile) (run 3 lane c15: `--base adac914` exit 0, 2 paths, 0 outside)
- [ ] 11.2 `npm run verify:fast` green; `git status` shows no secret, certificate, key or token file (OPEN: verify:fast is not green only because of the two known root suites, reports/2026-12-23-step-7-broader-suite.md; `git status` is clean, no secret, certificate, key or token file)

