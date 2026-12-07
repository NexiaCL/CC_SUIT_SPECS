# Tasks: POS terminal hint and heartbeat client (P18)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L9 (order P14, P18, P06), wave 3, after P14 is merged into the lane branch. Owned paths: `packages/sync-core/src/hint/**`, `apps/terminal/src/app/features/fleet-heartbeat/**`, i18n keys `fleet.*`. `packages/sync-core/src/client/**` is P14's.
Reports go to `openspec/changes/pos-terminal-hint-heartbeat-client/reports/` of the specs workspace.
No Docker is needed: the core is pure TypeScript with fake ports, the Angular feature runs with the Angular test builder (Vitest ~4.0.18), the `sync-core` tests with Jest `--maxWorkers=2`. Tests that run `git` drop every `GIT_*` variable. The lane adds no dependency; `@cc-suit/pos-core` (P04 identity), `@cc-suit/device-ports` (types only) and `@cc-suit/sync-core` (the shared budget) are already workspace packages. The browser profile of `sync-core` (`tsconfig.browser.json`: `lib ES2022`, `types []`) must compile `src/hint`.
Run `node scripts/check-lane-ownership.mjs L9 --base <wave base>` before the last commit.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the branch of lane L9 that the factory worktree provides; outside the factory create `feature/pos-terminal-hint-heartbeat-client` from the P14 branch. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm green
- [ ] 0.3 Confirm the inputs: `vendor/k9` (schemas, examples, `src/fleet-contract`), `@cc-suit/device-ports` `ClockPort` and `SecureRandomPort`, the `STATUS_SLOT` token and `features/fleet-heartbeat/fleet-heartbeat.providers.ts` stub, the P03 and P14 public names for the ports of design D1 (P14 is merged before this change in lane L9 and its spec is written in parallel: depend on its names only through the ports `QueueStatus` and `FeedPuller` of D1, record any difference and adapt the ports, never import unfrozen internals), the P04 exports `createLanFetch` and the `DeviceAuth` type from `@cc-suit/pos-core` identity (amendment A-2), `propagationBudget`, `maxTerminalPollSeconds`, `PROPAGATION_TARGET_SECONDS` from `@cc-suit/sync-core` and the file `contracts/sync-v1/propagation-budget.vectors.json` (amendment A-13), `ReplicaCursorState.appliedSeq` (A-3) and `EventLogRepository.append`
- [ ] 0.4 Compare the LAN contract table of design D1 of P17 with design D1a here; they are copied verbatim and must say the same; record the result (the P23 parity test is the guard, accepted risk)

## 1. Timing and validators (pure code)

- [ ] 1.1 Write the failing test that imports `propagationBudget`, `maxTerminalPollSeconds` and `PROPAGATION_TARGET_SECONDS` from `@cc-suit/sync-core` and runs every row of `contracts/sync-v1/propagation-budget.vectors.json` (5, 3 and the invalid rows), and the scan test that no `timing.ts` or own budget function exists in `src/hint`; implement only `budgetInputFromConfig(config, mode)` in `src/hint/` (no arithmetic)
- [ ] 1.2 Write failing tests for `parseHint`, `parseAck`, `parseRejected` (vendored examples accepted, 60 generated invalid variants agree with Ajv run in test code only); implement `src/hint/validators.ts` with no Ajv import
- [ ] 1.3 Add the lint rule or test that `src/hint` imports no `ajv`, no `node:*`, and uses no `eval` or `new Function`; add the bundle grep test for the terminal build output
- [ ] 1.4 Define `src/hint/ports.ts` (D1) with in-memory fakes for every port (fake clock with timers, fake HTTP with scripted answers, fake socket) and their tests
- [ ] 1.5 Write failing tests for `connectionDelayMs` over the imported `fullJitterDelayMs` of `@cc-suit/sync-core` (LAN ceilings 1,000 to 30,000; socket ceilings 1,000 to 60,000; reset rules) and the static test that `src/hint` defines no jitter function or backoff constant (amendment A-25); implement `src/hint/backoff.ts` as the clamp only, with an injectable random

## 2. Hint reaction

- [ ] 2.1 Write failing tests for the LAN long-poll loop (the scenarios of `terminal-hint-reaction`, with a fake `LanFetch` of type `HttpPort['fetch']`, and the scan test that `src/hint` holds no proof, header or key-registration code) and implement `src/hint/lan-hint-loop.ts`
- [ ] 2.2 Write failing tests for the single-flight pull trigger and the burst case; implement `src/hint/pull-trigger.ts`
- [ ] 2.3 Write failing tests for the direct socket loop (subprotocol, hint frame, rotation, silence, three failures and the 300 s stop, ceilings) and implement `src/hint/cloud-socket-loop.ts`
- [ ] 2.4 Write failing tests for stop-with-identity (timers, socket, pending request) and implement the lifecycle in the client

## 3. Heartbeat

- [ ] 3.1 Write failing tests for the builder (golden shape, nothing applied, queue figures 8 and 90 s, invalid frame dropped, privacy scan) and implement `src/hint/heartbeat-builder.ts`
- [ ] 3.2 Write failing tests for the connectivity state table (six states, unknown link, freshness 29 and 31 s) and the outage state (S3 after recovery once, short blip) and implement `src/hint/connectivity-state.ts`
- [ ] 3.2a Write failing tests for the `CONNECTIVITY_CHANGED` entries (one per change, none for the first derivation, local and not chained, append failure does not block the heartbeat, the outage worst state is not an entry) with a fake `EventLog` port; implement the recorder in `src/hint/connectivity-recorder.ts`
- [ ] 3.3 Write failing tests for the schedule (25 s run, one per second, jitter bounds, failed send not queued, interval range) and implement `src/hint/heartbeat-scheduler.ts`
- [ ] 3.4 Write failing tests for the routes and answers (LAN ack, branch down to S2, 426 stop, 429 wait, 401 refresh then 30 s, direct with and without a socket) and implement `src/hint/heartbeat-sender.ts`
- [ ] 3.5 Write failing tests for the clock offset (400 example, branch basis, 121 s expiry, out of range) and implement `src/hint/clock-offset.ts`
- [ ] 3.6 Write failing tests for the poll scheduler and the configuration rejection (defaults, 9 in LAN mode refused, 9 in direct mode accepted, jitter bounds, no concurrent pull, 1,000-run simulation within 7 s) and implement `src/hint/poll-scheduler.ts` and the client constructor check
- [ ] 3.7 Compose `createHintHeartbeatClient(deps)` in `src/hint/index.ts` (the barrel `src/index.ts` already exports `./hint`); integration test of the whole client over fakes for 120 simulated seconds in both modes
- [ ] 3.8 Refactor: one frame size and validation helper used by the builder and the sender

## 4. Angular feature

- [ ] 4.1 Write failing Vitest tests for the providers (start once after the identity, stop on revocation) and implement `fleet-heartbeat.providers.ts`
- [ ] 4.2 Write failing tests for the adapters (fetch adapter timeout by `signal` at 30,000 ms, native adapter shape, socket adapter passes subprotocols and never edits the URL, the `LanFetch` is `createLanFetch({ deviceAuth, baseFetch })` of P04 built from `DEVICE_AUTH`, the `FeedPuller.appliedCursor()` adapter reads `appliedSeq` and gives null for a null state, the `EventLog` adapter appends with `chained: false`) and implement them
- [ ] 4.3 Write failing tests for `connectivity.service.ts` (signal of state, update flag, last contact) and implement it
- [ ] 4.4 Write failing component tests for the chip (six states with icon and text, announcement on change only, badge, last contact text, axe 0 violations and contrast 4.5:1, no click action, not focusable) and implement `connectivity-chip.component.ts` with Tailwind classes
- [ ] 4.5 Add the 10 `fleet.*` keys to `es-CL.json` and `en.json` (sorted) and make `npm run check:i18n` pass; test the missing-key failure on a temporary copy
- [ ] 4.6 Show `fleet.config.error` when the client constructor throws `POLL_BUDGET_EXCEEDED`; component test
- [ ] 4.7 Write the Playwright spec `features/fleet-heartbeat/e2e/fleet-heartbeat.spec.ts` (S0 to S2 to S0 with a fake LAN server, config error for interval 9, no console error, `trace: 'off'`); it runs in wave 6
- [ ] 4.8 Run `npm run terminal:build` and `npm run check:terminal-build`; the bundle has no Ajv

## 5. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 5.1 Run the unit tests of every workspace this change touches and of the E3 skeleton tests (`workspaces`, `scripts`, `stubs`, `paths`, `ownership`); update only the stub tests that this change legitimately outdates (a stub that became real), never a frozen contract test
- [ ] 5.2 Map every scenario of `specs/*/spec.md` of this change to a test (table in the report: scenario, test file, test name); add the missing tests before the code is considered done
- [ ] 5.3 Mutation spot check by hand for the three rules with the highest risk named in `design.md` (change the rule, see a test fail, restore)

## 6. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 6.1 Prepare: no table is created by this change; capture the baseline of the databases it connects to (user table count per database) through `scripts/with-docker-slot.sh` so the post-test check can prove nothing changed
- [ ] 6.2 Run targeted tests (`npm run test:unit --workspace <workspace>` with `--maxWorkers=2`, database tests with `--runInBand`); record passed, failed, skipped (0 skipped expected)
- [ ] 6.3 Run the broader suite `npm run verify` (Docker steps through the slot script); record totals and runtime
- [ ] 6.4 Verify the post-test database state equals the baseline (test data is removed by the tests; no leftover rows); restore if not
- [ ] 6.5 `npm run db:destroy`; confirm `docker ps` and `docker volume ls` list nothing of the project
- [ ] 6.6 Create `openspec/changes/pos-terminal-hint-heartbeat-client/reports/YYYY-MM-DD-step-6-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [ ] 6.7 Mark this step complete only after the tests pass and the report exists

## 7. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 7.1 Record N/A in the report: this change adds no HTTP endpoint. Instead run the client over the fake LAN server and fake ingest of the P17 test fixtures with `curl -i` against the fake servers to confirm the request shapes (`GET /k9/v1/hint?...`, `POST /k9/v1/heartbeats`) and list the headers observed (token values replaced)

## 8. E2E Testing with Playwright (MANDATORY if applicable - AGENT MUST EXECUTE in wave 6)

- [ ] 8.1 Write the Playwright specs named in this change now; they run in wave 6 only (`parallel-plan.md` section 1: no lane runs Playwright). Record the planned run in the report
- [ ] 8.2 Component and unit tests of the lane run with the Angular test builder (Vitest) and cover loading state, visible error with retry and disabled buttons during a request
- [ ] 8.3 Playwright config sets `trace: 'off'` and `screenshot: 'only-on-failure'` with no request bodies, so no credential is stored in an artifact

## 9. Update Technical Documentation (MANDATORY)

- [ ] 9.1 Add `packages/sync-core/src/hint/README.md` (ports, modes, state table, budget rule and defaults, what each port owner must provide) and a short section in the terminal docs for the chip
- [ ] 9.2 In the report list the ports whose owners must provide an implementation (F-4 CORS; F-3 is resolved by A-27 and needs only `branchServerBaseUrl` and `gatewayUrl` in `TerminalConfig`; F-1 and F-2 are resolved by A-2 and A-3 and need nothing from a port owner except the P04 `createLanFetch` and the P03 `appliedCursor()` over `appliedSeq`) and the P17 literals compared in step 0.4
- [ ] 9.3 If the build finds a difference with `design.md` (a route, a number, a name), update the OpenSpec artifacts first (AGENTS.md section 7), name the change in the report and continue only after the orchestrator confirms the edit touches no frozen contract
- [ ] 9.4 In the report list every input this change needed that no frozen contract provides (the list in `design.md` "Needed but not in a frozen input") and what was done about each

## 10. Lane gate

- [ ] 10.1 `node scripts/check-lane-ownership.mjs L9 --base <wave base>` exits 0 (only the owned paths of `proposal.md` were written; no `vendor/**`, no lockfile)
- [ ] 10.2 `npm run verify:fast` green; `git status` shows no secret, certificate, key or token file

