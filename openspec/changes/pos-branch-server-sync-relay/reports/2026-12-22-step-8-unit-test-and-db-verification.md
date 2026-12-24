# Step 8 Report - Unit Tests and Database Verification

- Date: 2026-12-22
- Change: pos-branch-server-sync-relay (P15), sections 0 to 8, parallel run 2, lane `p15`
- Agent: cc-pos-agent (Sonnet 5.5), worktree `.factory-worktrees/par/p15/CC_SUIT_POS`, branch `par/p15`, base `6c923bb`

## Decision needed from the orchestrator
The image is built with `npx --yes esbuild@0.28.1` inside Docker (the version of `package-lock.json`, but fetched from the registry at build time, without the lockfile integrity check). The lane may not touch `package.json` or the lockfile, and the root `check:image` accepts no bundle with the libraries inside (it scans for key strings), so the libraries stay external and come from the production install. Accept it, or add `esbuild` as a development dependency of the service and use it through `npm ci`.

## Commands Executed
- `COMPOSE_PROJECT_NAME=par-p15 npm run db:up` (slot script), `bash scripts/db-migrate.sh branch-server` through the slot script (15 changesets applied)
- `npx jest --selectProjects unit` in `services/branch-server`, `npm run test:unit --workspace @cc-suit/branch-server`
- `bash ../../scripts/with-docker-slot.sh npx jest --selectProjects db --runInBand` in `services/branch-server`
- `npx jest tests/scaffold tests/scripts tests/ownership tests/services tests/lint tests/docs tests/vendor tests/shared tests/docker --selectProjects unit` at the root (E3 skeleton tests)
- `npm run check:image` (base and after the change), `npm run test:db` (root, after `npm run db:migrate` of the three services)
- the steps of `verify:fast` one by one: `typecheck`, `lint`, `check:secrets`, `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:i18n`, `check:shared-drift` (sibling paths absolute), `node scripts/check-lane-ownership.mjs L10 --base 6c923bb`
- `npm run db:destroy`

## Unit Test Results
- Targeted, service unit project: 172 passed, 0 failed, 0 skipped (19 suites).
- Targeted, service database project (`--runInBand`): 168 passed, 0 failed, 0 skipped (9 suites): the sync-v1 suite in role BRANCH (114) and the L4 layer proof `runLayerProof('L4', 'BRANCH', factory)` (1, own file `pg-branch.layer-proof.db.test.ts`), the 13 ingest, recall and outage scenarios, the 4 relay scenarios over PostgreSQL, the 12 K4 and config scenarios, the 7 whole-application scenarios, the 5 store tests, the 12 tenancy, constraint and migration tests.
- Root E3 skeleton tests: 564 passed, 2 failed, 3 skipped (42 suites). The 2 failures are `tests/scaffold/workspaces.test.ts` and `tests/shared/shared-files.test.ts`, which look for the sibling repositories above the checkout; they fail the same way at the base (`verify:fast` at `6c923bb`: 2 failed suites, 638 passed) because the lane lives in `.factory-worktrees`.
- Root `npm run test:db`: 50 passed, 2 failed (9 suites). Failures: (1) `tests/db/changelog-roles.db.test.ts` expects 12 changesets for the sync service and finds 15: `services/sync` is untouched by this lane, so it is not caused by it (not re-run at the base); (2) `tests/db/migrate.db.test.ts` "branch-server probe changeset ... applies exactly 1 changeset" now finds 16: the 15 changesets of this change are the cause. That file is root `tests/**`, outside lane L10: **the orchestrator must update the expected count (1 to 16)**. The tenant isolation harness tests and the leaky canary pass (`test-support/tenant-isolation/__tests__`, `tests/isolation`).
- `npm run check:image`: ok at the base and after the change (the Dockerfile now bundles with esbuild, see the handoff).
- Not run: `npm run verify` as one command (it stops at the root `test:unit` because of the two environmental failures above), `terminal:build`, `check:terminal-build`, `terminal:test` (the terminal is not touched by this lane and is in the user's design rework). `check:shared-drift` fails against the three siblings for `eslint.config.mjs` and `scripts/check-secrets.sh`, files this lane did not touch (the sibling checkouts differ). Every other step above exits 0.
- Runtime: service unit 14 s, service database project 95 s for the BRANCH suite and about 30 s for the rest.
- Notes: tasks 8.3 and 8.7 stay open because of the items above.

## Database State Verification
- The state script ran `docker exec par-p15-db-1 psql -U postgres -d pos_branch -At` with: `SELECT count(*) FROM pg_tables WHERE schemaname='public'`; `SELECT count(*) FROM databasechangelog`; `SELECT string_agg(rolname, ',' ORDER BY rolname) FROM pg_roles WHERE rolname LIKE 'pos_%'`; and `SELECT count(*) FROM <table>` for every public table except the two Liquibase ones. Same output before and after.
- Pre-test baseline (`pos_branch` after `db:migrate`, before any test): 17 user tables (15 own + `databasechangelog` + `databasechangeloglock`), 15 changesets, roles `pos_branch_app,pos_gateway_app,pos_migrator,pos_sync_app,postgres`, 0 rows in each of the 15 tables.
- Post-test validation (after the whole service database project, after the root `test:db`, and before destroy): identical output of the same script (`diff` empty).
- State restored: Yes. Every database test empties the 15 tables in its own `afterAll` / `dispose`.
- Side effect: the root `npm run db:migrate` also migrated `pos_sync` and `pos_gateway` of the lane's own project before the root `test:db`; the project was destroyed afterwards.
- Cleanup: the project was started a second time to run the L4 proof and a final database project run (168 passed, state equal again), then removed with `db:destroy` and `COMPOSE_PROJECT_NAME=par-p15`; `docker ps -a`, `docker volume ls` and `docker images` list nothing of the project or of the `check-image` image. The slot directory is released.

## Mutation spot check (7.3)
| Rule (design D3, D7) | Mutation | Result |
|---|---|---|
| `htu` is the request target as received | `targetOf` returns `request.path` | `binds the exact body bytes and the raw request target` fails; restored |
| The jti is recorded only after the signature verified | `replay.claim` moved before `verifyProofSignature` | `does not record the jti of a proof whose signature failed` fails (the test was added for this); restored |
| The relay row is written in the ingest transaction | `onAccepted` removed from the receiver composition | 4 of 13 ingest tests fail (relay row, ALREADY_KNOWN level 2, cloud rejection, outage); restored |

## Scenario to test map (7.2)
Files: A = `src/lan/auth.test.ts`, P = `src/lan/proof.test.ts`, L = `src/extensions/lan.test.ts`, S = `src/start.test.ts`, C = `src/config.relay.test.ts`, DB = `tests/db/*`, I = `tests/conformance/branch-ingest.db.test.ts`, F = `tests/conformance/pg-branch.conformance.db.test.ts`, R = `tests/conformance/branch-relay.db.test.ts`, W = `src/extensions/relay/worker.test.ts`, T = `src/identity/identity.test.ts`, K = `src/extensions/feed/feed.test.ts`, KD = `tests/feed-config.db.test.ts`, APP = `tests/app.db.test.ts`, G = `src/clock-check.test.ts`.

| Capability: scenario | Test |
|---|---|
| lan-security: pin of a known certificate | `src/tls/pin.test.ts` "equals the openssl pipeline and has 43 characters" |
| right pin connects, other pin refuses | S "answers a client that checks the right pin", "is refused by a client that checks another pin" |
| plain mode serves only health | S "serves only /healthz in auto mode" |
| required mode without files / off refused in production | S "refuses required mode ...", "refuses mode off in production" |
| no client certificate option / server file unchanged | S "has no client certificate option ...", "keeps server.ts and http/neutral.ts byte identical" |
| valid terminal request | L "registers the key, then the same terminal passes", APP "registers the key and then accepts an upload" |
| uniform failures (12) | A "names a different reason for each of the 12 cases", L "logs KEY_UNKNOWN before registration ..." |
| proof binding / stale and future / replay / bounded replay | A "refuses a proof of another path ...", "accepts a proof 59 s off ...", "does not record the jti ...", "refuses the 50,001st distinct proof as THROTTLED" |
| wrong proof type / proof key is not the token's / branch token | P "refuses the exchange proof", A "refuses a proof signed by a second key", "refuses a branch_server token" |
| token grace boundary, zero grace, out-of-range | A "token grace" block, C `LAN_TOKEN_GRACE_SECONDS` rows |
| key registration (first, before, old member, mismatch, private member, idempotent) | L "device key registration" block |
| revocation (listed generation, lifted, within one poll, key loss) | A "revocation list", `src/db/stores.db.test.ts` "applies a revocation entry ...", APP "refuses the device after the revocation list names it", KD "deletes the registered key of a node the refresh revokes" |
| log hygiene scan | A "logs no token, proof or key text", APP "writes no token, proof or credential into the log" |
| origin allow-list (4) | L "origin allow-list" block, C `LAN_CORS_ORIGINS` rows |
| database: layout, range violation, clean run | DB `layout.test.ts` |
| database: cross-tenant read, application role limits, 15 of 15 | DB `tables.isolation.test.ts` |
| database: duplicate relay row, private key refused, two live claims | DB `tables.isolation.test.ts` |
| database: parity, drift, missing sibling | DB `shared-ddl-parity.test.ts` |
| database: idempotent migrate, rollback of 0210 | DB `migrate.db.test.ts` |
| wrong tenant in a token (0 connections) | A "refuses a branch_server token and a foreign tenant before any query" |
| ingest: suite in role BRANCH, chaos 200 sales x 20 seeds | F (114 tests, `chaos` block included) |
| ingest: layer L4 proof | `tests/conformance/pg-branch.layer-proof.db.test.ts` |
| body kind rejected / return accepted and relayed | I "A-12 at the branch" block |
| commit failure / replay after cloud ack / cloud rejection / unknown key | F `durability` block, I "level 1 and the cloud acknowledgement" block |
| caller scope (other terminal, wrong store) | I "caller scope" |
| high-water mark (cloud ahead, slow, rollback, cache) | I "high-water mark with the cloud mark" |
| recall: suite, 20 rounds, lease expiry | F `recall` block, I "recall claim under contention" |
| one hour of outage | I "one hour of cloud outage" |
| relay: byte equality, return like a sale, order, limits (250, 40, 60 KB) | W "request builder", "sends the items of each terminal ...", "sends 250 pending ...", "follows the item limit ..." |
| relay outcomes (partial, 503 twice, Retry-After, 401, 426, 413, 403, restart) | W outcome tests, R "puts IN_FLIGHT rows back at start" |
| confirmations (reach the cloud, cloud down) | W "relays the confirmations ...", R "delivers a gap confirmation once after a cloud outage" |
| identity (proof shape, renewal 480 s, stale proof, revoked, file mode, no secret in logs) | T whole file |
| feed: stored equals master's, bad hash, three bad, hasMore, kill, reset, 426 | K "K4 puller" block, KD "leaves neither the page nor the position when the commit fails" |
| serving (hit, miss, master down, 426, mock client, store mismatch) | K "K4 serving" block, APP "serves the K4 pages ..." (store mismatch 403) |
| retention (4 pages) | KD "deletes the old pages and keeps the newest of each kind" |
| operator snapshot (conditional, cloud down, none yet) | KD "stores the 200 body ...", "keeps the last stored snapshot ...", APP "serves the operator snapshot ..." (503 when none) |
| revocation pull (incremental, paging) | KD "pulls the revocations incrementally ...", "follows hasMore: 200 entries then 50 ..." |
| clock drift | G "warns with the offset when the Date header is 7 s ahead and stays silent at 4 s" |

Scenarios not exercised as written: the 2,200 ms bound of "Miss with the master down" is covered by the 2,000 ms timeout of the HTTP client (`src/clock-check.test.ts` "aborts a call that does not answer within the timeout") and by the service test that checks the 2,000 ms argument, not by one 2 s wall-clock run; the heavy 20-seed chaos run takes the time stated above.

## Outcome
- Step 8 status: PARTIAL. 8.1, 8.2, 8.4, 8.5 and 8.6 done. 8.3 (full `npm run verify`) and 8.7 are open: the full run cannot be green because of two environmental failures (sibling lookup), the shared-drift difference of siblings, one failure of an untouched sync test, and the root test `tests/db/migrate.db.test.ts` that this change legitimately outdates.
- Blocking issues: none for the code; the orchestrator owns the root test count (1 to 16).
