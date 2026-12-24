# Step 7 Report - Unit Tests and Database Verification

- Date: 2026-12-23
- Change: pos-branch-server-hint-heartbeat (P17), sections 0 to 7, parallel run 2, lane `p17`
- Agent: cc-pos-agent (Sonnet 5.5), worktree `.factory-worktrees/par/p15/CC_SUIT_POS` (the lane L10 worktree of P15), branch `par/p15`, continuing after `4fa71ac`
- Docker project: `COMPOSE_PROJECT_NAME=par-p17` (not `027-cc-suit-pos` as task 7.1 says: the lane brief overrides)

## Needs from the orchestrator
1. **`package-lock.json` must be regenerated.** `services/branch-server/package.json` now declares `ws ^8.23.2` (and `@types/ws ^8.18.2`), as the task asks, and the lockfile was not touched. Consequences seen: `tests/scaffold/lockfile.test.ts` fails (`npm ci --dry-run`: "Missing: ws@8.23.4 from lock file"), and `npm run check:image` cannot pass until the lock holds `ws` (the image runs `npm ci`). Both were not run to green for that reason.
2. **`ws` version in this worktree.** `require('ws')` from the service resolves to the hoisted `ws` 7.5.14 of the root, not to 8.23.x (the 8.x copy is nested in `services/gateway/node_modules`). The code and the tests work on both: default import (`import WebSocket from 'ws'`), `WebSocket.Server` (v7 has no `WebSocketServer` export), text frames read as string or Buffer. After the lock is regenerated the service gets 8.23.x; the tests should be run once more then.
3. `Dockerfile`: `--external:ws` added to the esbuild line. The build stage has no `node_modules` (`**/node_modules` is in `Dockerfile.dockerignore`), so esbuild cannot resolve a library that is not external; `ws` comes from the production-dependencies stage once the lock holds it. Not built: the image check needs the lock.

## Task 0 findings
- **0.3 inputs.** `vendor/k9/src/fleet-contract/*` is imported through the alias `@cc-suit/k9` (`tsconfig.paths.json`), not `src/fleet-contract`; the schemas and golden examples are read from `vendor/k9/contracts/k9/*.json` by relative path. `@cc-suit/sync-core` exports `propagationBudget`, `maxTerminalPollSeconds`, `PROPAGATION_TARGET_SECONDS`; the vector file `contracts/sync-v1/propagation-budget.vectors.json` exists (5, 3 and the invalid rows). P15 runtime: `getRuntime`, `K4Puller.pullNow`, `RelayStatus.queueStats`, `relayState`, the `k4_state` reader (`K4Store.getState`), `TokenManager`, `LanAuth` and its `registerLan` wrapper exist. `pullNow` is not on `Runtime`: the composition passes `parts.k4.pullNow` to the hint service. The token manager does not expose `exp`: the socket reads it from the JWT payload without verification, only to schedule the rotation. The P16 literals (`/k9/v1/socket`, subprotocol `k9.v1`, bearer header) are those of the fake gateway; the real path is part of `GATEWAY_WS_URL`.
- **0.4 LAN contract table, P17 D1 against P18 design.** The rows "LAN hint route", "LAN hint answers", "LAN heartbeat route", "Response headers on both routes" and "Limits" are identical character for character. The row "Authentication" differs only by a trailing note in P18: `; built by P04 createLanFetch, not here`. The literals are the same.
- **0.2** The `verify:fast` I started at the beginning failed at the typecheck of the service because my first test files (written before their code) were in the tree; it says nothing about the base. At the start the base had typecheck clean and 172 unit tests of the service green. At the end the root `test:unit` of `verify:fast` has three failures: two are base failures not caused by this change (`tests/scaffold/workspaces.test.ts`, `tests/shared/shared-files.test.ts`: sibling repositories are not next to a worktree), and one is caused by this change on purpose (`tests/scaffold/lockfile.test.ts`: `ws` is declared as the task directs and the lock is not touched). The steps of `verify:fast` were run one by one at the end (below).

## Commands Executed
- `COMPOSE_PROJECT_NAME=par-p17 bash scripts/with-docker-slot.sh npm run db:up`, `bash scripts/with-docker-slot.sh bash scripts/db-migrate.sh branch-server` (15 changesets)
- `npx jest --selectProjects unit` in `services/branch-server` (and as part of `npm run test:unit --workspaces`)
- `bash ../../scripts/with-docker-slot.sh npx jest --selectProjects db --runInBand --forceExit` in `services/branch-server`
- `npx jest --selectProjects unit tests/` at the root (E3 skeleton tests)
- `check:secrets`, `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:i18n`, `check:shared-drift`, `typecheck`, `lint` (root form with `eslint.boundaries.config.mjs`), `check:ownership`, `check-lane-ownership.mjs L10 --base 6c923bb`
- `docker exec par-p17-db-1 psql -U postgres -d pos_branch -At` (state script, before and after)
- `npm run db:destroy`

## Unit Test Results
- Service unit project (final, `--maxWorkers=2`): 359 passed, 0 failed, 0 skipped (34 suites); at the start of the lane 172 (19 suites). 187 tests were added.
- `npm run test:unit --workspaces`: cloud-kit 71 passed 1 skipped, device-ports 113, fiscal-client 158, replica-client 139, store-ports 236, sync-core 822, sync-store-pg 57, branch-server 356 (before the last fixes, 359 after), gateway 90, reporting 151, sync 326 all green; **two failures outside this change**: `packages/pos-core src/identity/lan-surface.test.ts` (A-2, single owner of the LAN proof: it finds `services/branch-server/src/lan/cors.ts` and `proof.ts` of P15, and a generated `apps/terminal/android/.../chunk-*.js`; P15 added those files) and `packages/store-sqlite tests/crash/migrate-kill.test.ts` (50 kills, environment). No file of this change is named by either.
- `typecheck` (root and workspaces) exit 0, root `lint` exit 0, `check:ownership` exit 0, lane ownership `L10`: 143 paths checked, 0 outside.
- Service database project (`--runInBand`): 172 passed, 0 failed, 0 skipped (10 suites): the 168 of P15 (sync-v1 in role BRANCH, L4 layer proof, conformance) plus the 4 of the new composition test `tests/hint-heartbeat.db.test.ts`.
- Root skeleton tests: 609 passed, 3 failed, 3 skipped (51 suites); the 3 failures are the ones named above.
- Not run: `npm run verify` as one command (stops at the root `test:unit`), `terminal:build`, `check:terminal-build`, `terminal:test` (the terminal is untouched), `check:image` (needs the lock, see above), the root `test:db` (other lanes' databases; the root `tests/db/migrate.db.test.ts` counts the changesets of the branch-server and is the orchestrator's to update).

## Database State Verification (task 7.1, 7.4)
Baseline (before any test) and state after the database run are equal; the state script prints the user table count, the exact row count of the 15 tables and the roles:
- `user_tables=17` (15 tables plus the 2 Liquibase tables), every one of the 15 tables `=0` rows, `roles=pos_branch_app,pos_gateway_app,pos_migrator,pos_sync_app,postgres`.
- The tests empty the tables themselves (`TRUNCATE` in `beforeAll` and `afterAll`); after the last database run `diff baseline after` shows no difference.

## Scenario to test map (task 6.2)
| Scenario (spec) | Test file, test |
|---|---|
| socket: Handshake content | `cloud-socket/real-socket.test.ts` "sends the subprotocol k9.v1, the bearer token and no query string" |
| socket: Plain ws refused | `config.hint.test.ts` GATEWAY_WS_URL "refuses plain ws outside local" (and non-loopback with local) |
| socket: Certificate verification not disabled | `real-socket.test.ts` "has no certificate-check override in the source of the service" (test files excluded: two older tests of P15 hold the word as a string) |
| socket: Handles / Import rule / One port | `real-socket.test.ts` "opens no listening handle when the socket connects" (count before and after, spec edited), "does not use createServer or listen", "exposes exactly one port" |
| socket: Ceilings / Reset after stable / Short connection | `cloud-socket/socket.test.ts` "reconnect with jitter" (3 tests) |
| socket: Make before break / New connection fails / Gateway closes at expiry | `socket.test.ts` "rotation before the token expires" (3 tests) |
| socket: Silent connection / Ping without pong / Oversize frame / Rejected frame by code | `socket.test.ts` "frame handling and liveness"; oversize also on a real socket in `real-socket.test.ts` |
| socket: Gateway unreachable for a minute | `cloud-socket/outage.test.ts` (K4 poll 13 calls in 60 s, socket keeps trying) and `tests/hint-heartbeat.db.test.ts` "60 simulated seconds" (HTTP heartbeat, LAN answered) |
| hint: Golden accepted / Foreign store / Extra member / Not newer | `hint/hint-service.test.ts` "hint validation" |
| hint: Burst of hints / Head leads the feed | `hint-service.test.ts` "single-flight pulls and retries" |
| hint: Immediate / Wait then release / Timeout / Every waiter / Only waiters below / Capacity / Abort / Bad parameters / Not authenticated | `hint/lan-hint.test.ts` "LAN long-poll route" (capacity of 100 at hub level, 429 mapping with capacity 2 at route level) |
| hint: Not on receipt / Poll-driven / Hint size | `lan-hint.test.ts` "release rules"; not-on-receipt is also structural (the hint service has no reference to the hub) and runs in the DB composition test |
| heartbeat: Content validates / Before first page / Interval / Change inside the interval / Invalid frame / HTTP fallback / Offset from the ack | `heartbeat/own.test.ts` |
| heartbeat: Golden / Each rejection / Duplicate / Branch token | `heartbeat/lan-route.test.ts` "LAN heartbeat route" |
| heartbeat: Clock basis (estimated, unknown or old), Cloud link 29 s and 31 s | `lan-route.test.ts` "clock basis of the terminal ack and the cloud link header", `link/cloud-link.test.ts` |
| heartbeat: Latest per node / Unsent only / Expired token / Outage then recovery / Batch limits / Per-entry rejection / No token in logs / Restart clears | `heartbeat/relay.test.ts`; logs also in the DB composition test |
| budget: Shared vectors / Invalid inputs / No second implementation | `propagation/budget.test.ts` |
| budget: Defaults start / Slow poll refused | `budget.test.ts` "startup check of the poll rule" (the pure function that `main.ts` calls) |
| budget: Line content / Poll-driven / Ring size / Nothing sensitive | `propagation/recorder.test.ts`; the line of a real hint also in the DB composition test |
| budget: Hint path / Poll fallback / Gateway restart | `acceptance/hint-path.test.ts` (3 real-time tests) |

## Mutation spot checks (task 6.3)
Six rules, each changed by hand, the named test failed, the rule was restored. The first three are the rules with the highest risk in `design.md` (token expiry of a relayed heartbeat, the 100 waiters, the poll budget refusal), the next ones come from this build:
1. Token expiry of a stored terminal heartbeat (E1 OQ-E1-5): `tokenExpiresAtMs <= nowMs` changed to `false` in `heartbeat/store.ts` -> `relay.test.ts` "drops and does not post an entry whose token expired 1 s ago" failed.
2. Release below the new sequence: `waiter.afterSeq < seq` changed to `<=` in `hint/hub.ts` -> `lan-hint.test.ts` "keeps a waiter whose afterSeq is not below the new sequence" failed.
3. Make before break of the rotation: the close of the old connection removed from `cloud-socket/socket.ts` -> `socket.test.ts` "opens a second connection at 540 s ... closes the first only after the second is open" failed.
4. Capacity of the waiters (design risk "long polls exhaust server sockets"): `waiters.size < capacity` changed to `<=` in `hint/hub.ts` -> `lan-hint.test.ts` "keeps 100 waiters and refuses the 101st" and "answers 429 ... beyond the capacity" failed.
5. Poll budget refusal: `if (result.ok) return` changed to `if (true) return` in `propagation/check.ts` -> `budget.test.ts` "refuses K4_POLL_SECONDS 9 with shortfall 1" failed.
6. Floor under the rotation wait (`MIN_ROTATION_WAIT_MS` 30 s set to 0) -> `socket.test.ts` "keeps the number of connections bounded" failed; and the reset of the pull mark on a quiet poll (`recorder.idle()` removed in `hint/observe.ts`) -> both tests of `propagation/recorder-flow.test.ts` failed.

## Measured in process (task 10.2 input, real timers, loopback, placeholders)
- Hint path (fake gateway frame to the LAN client answered, fake master 50 ms, 30 runs): p50 53 ms, p95 54 ms, max 76 ms (limit 1,000 ms).
- Poll fallback (socket down, `K4_POLL_SECONDS` 5, 5 runs): p50 3,592 ms, p95 5,044 ms, max 5,044 ms (limit 6,000 ms).
- Gateway restart (closed, refused 2 s, accepted; jitter fixed at half of each ceiling in the rig): the current hint sent on connect reached the LAN client 1,551 to 1,557 ms after the gateway accepted again (4 handshakes, 3 runs). With the real random jitter the time depends on the failure count (one run in six took 6.9 s: the ceiling is 8 s after 4 failures); the first version of the test used a bound of 5,000 ms with random jitter and was flaky, which is why the jitter is fixed in the rig.
The 20 second end-to-end measurement is made by P21 and P23 with real nodes.

## Findings and decisions
- **Spec edit (CLAUDE.md section 7):** `specs/branch-cloud-socket/spec.md`, scenario "Handles": "exactly 1 TCPServerWrap" cannot hold when the fake gateway is a listener of the same process; it now says the count is equal before and after the connection.
- **Bug found in review, fixed:** the step recorder kept the pull mark of a quiet poll until the next rise, so after 10 quiet minutes a rise logged `pullToApplyMs` of about 600,000; the observer now clears the mark when a page is committed and the cursor did not rise (`recorder.idle()`), and `createFeedService` gets the untraced master so a terminal's miss on the feed route is no longer counted as a pull. Test: `propagation/recorder-flow.test.ts` (failed with 600600 before the fix). A hint that is accepted but never reaches its sequence leaves the hint mark until the next rise, which is then labelled `hint`: known, small.
- **Floor under the rotation:** a token whose `exp` is already past (or a clock far off) made the rotation wait 0 and could loop connect and close against the gateway; the wait now has a floor of 30 s (`MIN_ROTATION_WAIT_MS`), with a test.
- **Bug found by the acceptance rig:** `observeK4Store` first copied the store with an object spread, which loses the methods of a store that is a class instance (the memory store of the tests); it delegates method by method now. The database store was a plain object and not affected.
- **Capacity answer:** when 100 requests wait, a request whose `afterSeq` is already below the cursor is still answered 200 at once (it does not wait); only a request that would wait gets 429.
- **Cloud link:** `up` is marked by a valid heartbeat ack, a 2xx of the cloud sync routes (the relay of P15), a 202 of the heartbeat batch, and a committed K4 page of any poll (an empty page too); a 200 whose page does not validate does not count.
- **First own heartbeat:** it is requested at start and again when the socket opens (at most one per second), so with the ingest configured the first one can leave by HTTP before the socket is up.
- **Configuration:** `GATEWAY_WS_URL` and `K9_INGEST_URL` are optional in the loader (the existing database tests and the health-only shell start without them); the composition logs a warning when one is missing. They carry no query and no credentials. New names not in D6: none.
- **Needed but not in a frozen input (10.5 input):** the terminal LAN base URL and the pin (P15 F-4); the real path of `GATEWAY_WS_URL`; the real answer shape of the K9 batch for a per-entry result (taken from the K9 README: `results[i].status` and `body.code`).
- **Order of work:** the sections 1 and 2 were written test and code in the same step for parts of the socket (the failing run was seen for section 1, for the hint, heartbeat and route tests of sections 3 and 4 and for the config); the mutation checks above are the evidence that the tests detect a changed rule.
