# Step 13 Report - Unit Tests and Database Verification

- Date: 2026-12-03
- Change: pos-tenant-admin-fleet-dashboard
- Agent: cc-tenant-admin-agent (factory job 014-pos-tenant-admin-fleet-dashboard, continued after interrupted runs)
- Repository: `CC_SUIT_TENANT_ADMIN`, worktree `.factory-worktrees/014-pos-tenant-admin-fleet-dashboard/CC_SUIT_TENANT_ADMIN`, branch `factory/014-pos-tenant-admin-fleet-dashboard`
- Environment: Node 22.22.3, PostgreSQL 16 in Docker (Compose project `job014-tadmin`, ports 55434 and 56434), `jest --maxWorkers=2` for unit and `--runInBand` for db

## Commands Executed

- `npm run test:isolation` (task 11.1, before the baseline): 7 suites, 63 tests passed, five fleet tables registered in `tests/isolation/tenant-admin-registry.ts`
- `npx jest --selectProjects unit --maxWorkers=2` (13.2)
- `npm run test:db` (13.2), first run
- `npx jest --selectProjects db --runInBand <the three failing suites>` after the fixes below
- Final run of the whole verification, same order as `npm run verify`: `check-node-major`, `typecheck`, `lint`, `check:secrets`, `check:changelog`, `bash scripts/check-shared-drift.sh <CC_SUIT_ADMIN> <CC_SUIT_MAESTRA>`, unit (`--maxWorkers=2`), `npm run test:db`, `npm run test:isolation`

## Findings of the first full database run and their fixes

The first `npm run test:db` ended with 3 suites and 3 tests failing (plus 4 tests of a fourth suite that could not start). All were fallout of the fleet routes and settings, none was a product defect.

| Failure | Cause | Fix |
|---|---|---|
| `src/app/runtime.db.test.ts`, 4 tests | `createApiRuntime` now needs `DEVICE_CREDENTIAL_DEV_KEY`; the test environment did not set it | The test env sets `DEVICE_CREDENTIAL_DEV_KEY` and `MASTER_FEED_FILE` |
| `src/stores/store-routes.db.test.ts` and `src/terminals/terminal-routes.db.test.ts`, "registers no DELETE route and no PUT route at all" | `PUT /v1/fleet/settings` (task 2.4, `fleet-status-api` spec) is the one PUT route | The tests state the exact allowed list: only `PUT /v1/fleet/settings` |
| `test-support/security/pin-scan.db.test.ts`, "finds nothing for a PIN that was never written" | The never-written PIN `0000000000` matched the fixed test message ids (`...-0000000000e1`) in `fleet_node_state.last_message_id` | The PIN is `7315980264`, with a comment |

The routes list of the stores and terminals suites and the PIN scan are the tests of task 12.2 that this change touches.

## Unit Test Results

- Targeted (13.2): unit 87 suites, 1118 tests passed, 0 failed, 0 skipped. Database: first run 65 of 68 suites passed (3 failing, above); after the fixes and one new suite (`src/fleet/propagation-routes.db.test.ts`, 4 tests) 69 suites passed.
- Full required suite (13.3), final run: unit 87 suites, 1118 tests passed; database 69 suites, 785 tests passed; isolation 7 suites, 63 tests passed; typecheck, lint, secret scan, changelog check and shared drift check green (drift checked against `../CC_SUIT_ADMIN` and `../CC_SUIT_MAESTRA` by absolute path, because a worktree has no sibling directories: "identical" for both, exit 0).
- Runtime: unit 48 s, database 263 s, isolation 50 s, whole sequence 506 s.
- Failed 0, skipped 0.
- Flaky tests: none seen in the final run. The commit hook ran the unit suite on every commit: all passed.

## Database State Verification

- Pre-test baseline (13.1), taken from the migrated local database before the database run: 21 `databasechangelog` rows, 1 `databasechangeloglock` row, 0 rows in each of the 17 other tables (`enrolment_attempt`, the five `fleet_*` tables, `processed_event`, `rejected_event`, `source_lockout`, `store`, `store_audit`, `store_event`, `tenant_ref`, `terminal`, `terminal_audit`, `terminal_event`, `terminal_pin_lookup`); roles `tadmin_app`, `tadmin_enrol`, `tadmin_migrator`, `tadmin_relay`; one database `cc_tenant_admin`.
- Post-test validation (13.4), after the final run and again after the curl run and `db:reset`: the same output, `diff` empty. The database tests clean up after themselves, so no restore was needed after them; `db:reset` was run once after the curl step (see the report of step 14).
- State restored: Yes.

## Scenario mapping (task 12.3)

Every scenario of the four implemented capabilities has at least one test. `src` paths are in `CC_SUIT_TENANT_ADMIN`. Names are abbreviated.

### fleet-ingestion

| Scenario | Test |
|---|---|
| Valid heartbeat | `src/fleet/ingest-routes.db.test.ts` "answers 202 with an acknowledgement..." |
| Batch with one invalid heartbeat | `ingest-routes.db.test.ts` "returns three ordered results for a batch of 3 with one invalid..." |
| Batch above the limit | `ingest-routes.db.test.ts` "rejects 101 entries with 413 TOO_LARGE..." and "accepts a batch of 100 entries" |
| Rejections follow the contract | `ingest-routes.db.test.ts` 401, 403, 413, 422, 426, 429 tests; `src/fleet/k9-conformance.db.test.ts` (reference receiver suite on the real handler) |
| Transport-neutral ingestion | `k9-conformance.db.test.ts` "accepts every heartbeat of 60 simulated seconds over HTTP and over socket frames..." |
| Body names another tenant | `ingest-routes.db.test.ts` "answers 403 CREDENTIAL_MISMATCH when the body names another tenant..." and `src/fleet/ingest.db.test.ts` "refuses a body that names another tenant..." |
| Relay cannot speak for a terminal | `ingest-routes.db.test.ts` "rejects an entry whose credential is the relay own credential...", "...whose terminal belongs to another store..." |
| Terminal must be enrolled | `ingest.db.test.ts` "refuses a terminal that is pending enrolment, retired, unknown..." and `ingest-routes.db.test.ts` "answers 403 and stores nothing for a terminal that is retired or not enrolled" |
| Branch server learned from its first heartbeat | `ingest.db.test.ts` "learns a branch server from its first heartbeat..." |
| Cross-tenant isolation | `ingest.db.test.ts` "writes under the tenant of the claims only..."; `tests/db/fleet-node-state.db.test.ts` and the isolation harness registration |
| Replace | `ingest.db.test.ts` "replaces the state of a node: cursor 123 then 124..." |
| Duplicate message id | `ingest.db.test.ts` "acknowledges a duplicate message id with the first receive time..." |
| Reordered delivery | `ingest.db.test.ts` "keeps the last received message when an older one arrives after a newer one" |
| Master down | `ingest.db.test.ts` "accepts heartbeats and never calls the master port, even when it is told to fail" |
| Log scan | `ingest-routes.db.test.ts` "keeps every credential and body out of the captured logs..." and the curl run (server log has no credential, no `Bearer`, no body) |
| One row per node | `ingest.db.test.ts` "holds one row per node after 1,000 heartbeats" |

### fleet-propagation-measurement

| Scenario | Test |
|---|---|
| Cursor advances | `src/fleet/propagation-sample.db.test.ts` "writes a pending sample when the cursor goes from 123 to 124..." |
| Cursor unchanged | `propagation-sample.db.test.ts` "writes nothing for the first heartbeat of a node, an unchanged cursor..." |
| Duplicate delivery | `propagation-sample.db.test.ts` "writes one sample for a duplicate delivery..." |
| Measured lag | `src/fleet/propagation-classify.test.ts` "measures a lag of 7,000 ms..." and `src/fleet/propagation.db.test.ts` same name |
| Lazy resolution | `propagation.db.test.ts` "resolves the pending samples in the call...", "resolves at most the per-call limit...", `src/fleet/cleanup.db.test.ts` "fleet:resolve resolves the pending samples..." |
| Master unavailable | `propagation.db.test.ts` "keeps the samples pending and says so when the master port fails..." |
| Unresolved after retention | `propagation.db.test.ts` "makes a pending sample unavailable once it is older than the history retention" |
| Offline in the window | `propagation-classify.test.ts` and `propagation.db.test.ts` "excludes a node offline in the window..." |
| Online throughout | `propagation-classify.test.ts` and `propagation.db.test.ts` "measures a node that sent at 1000, 1010 and 1020..." |
| Clock offset unusable | `propagation-classify.test.ts` "excludes a null clock offset...", "excludes an offset of 1,500 ms...", "excludes a negative lag..." |
| Not enrolled at commit | `propagation-classify.test.ts` and `propagation.db.test.ts` "excludes a terminal that was enrolled after the commit time" |
| Report over measured samples | `propagation.db.test.ts` "reports 10 measured, 9 within 20 seconds..." |
| Exclusions listed | `propagation.db.test.ts` "lists the exclusions beside the measured figures..." |
| Empty window | `propagation.db.test.ts` "answers an empty window with zero counts and null statistics" and `src/fleet/propagation-routes.db.test.ts` (route level) |
| Per-tenant authorization | `propagation.db.test.ts` "answers 404 as the store would for a store of another tenant..." and `propagation-routes.db.test.ts` "answers the same 404..." (new in this run: the route had no route-level test) |
| Target is not enforced here | `propagation.db.test.ts` "records a 25 second lag as measured..." and `src/fleet/fleet-end-to-end.db.test.ts` "measures an entry applied after 7 s and one applied after 25 s..." |

### fleet-read-model

| Scenario | Test |
|---|---|
| Online within N / Offline beyond N / Registered terminal never heard | `src/fleet/liveness-state.test.ts` (worked case 45, 51, exact 50), `src/fleet-contract/liveness.test.ts`, `src/fleet/liveness-ingest.db.test.ts` "is offline at 60 ... and online at 70 when read from the stored row", `src/fleet/stores-list-routes.db.test.ts`, `store-detail-routes.db.test.ts` "lists an enrolled terminal that sent nothing as never_seen..." |
| Shared vectors | `liveness-ingest.db.test.ts` "passes every shared K9 vector through ingestion and the stored row" |
| Stored-state derivation equals the reference function | `liveness-ingest.db.test.ts` "property: random heartbeat histories give at every probe time the liveness of the reference function" |
| Recovery needs two | `liveness-state.test.ts` "records offline at the last receive time plus N and online when the run completes: 0, 10, 60, 70" |
| Late heartbeat does not flap | `liveness-state.test.ts` "does not flap on a late heartbeat..." and `liveness-ingest.db.test.ts` "records nothing for a node that never returns and none for a late heartbeat..." |
| Offline and back | `liveness-ingest.db.test.ts` "records offline at 40 and online at 70..." and `src/fleet/history.db.test.ts` "lists two transitions and an open offline period..." |
| Never returns | `liveness-ingest.db.test.ts`, `history.db.test.ts` "shows an open period since 40 and a flap count of 1..." |
| Flap count | `history.db.test.ts` "counts three offline periods in the last hour as a flap count of 3", `store-detail-routes.db.test.ts` "shows the same flap count as flaps_last_hour..." |
| Override | `src/fleet/params.test.ts` "uses an N of 60 override...", `src/fleet/settings-routes.db.test.ts` "PUT with N 60 as tenant_admin answers 200..." |
| Invalid override | `params.test.ts` "rejects N 15 with an interval of 10...", "rejects an M of 0"; `settings-routes.db.test.ts` (422) |
| Role required | `settings-routes.db.test.ts` "answers 403 to a user without the tenant_admin role, 401 without a token..." |
| History retention / Node retention / Other tenants untouched | `src/fleet/cleanup.db.test.ts` (four tests of the same names) |
| Cross-tenant probes | `tests/db/fleet-*.db.test.ts` (five tables) and `tests/isolation/tenant-admin-registry.ts` (harness run: 7 suites, 63 tests) |
| No tenant setting | `tests/db/fleet-*.db.test.ts` "shows no row to a connection without a tenant setting" (and the same name per table) |

### fleet-status-api

| Scenario | Test |
|---|---|
| All healthy is green, One terminal offline is amber, Store dark is red, N2 is red, N1 is amber, Branch server down while terminals reach the cloud, Store with no server, Price behind, Head too young to be late, Old queue and clock drift, Several reasons are all listed, Not enrolled terminals do not count, Nothing expected is grey, Thresholds per tenant | `src/fleet/status-rule.test.ts` (one or more tests of the same name each) |
| The reference fleet, Filter, Closed store, Pagination | `src/fleet/stores-list-routes.db.test.ts` (same names) |
| Head from the cache when the master is down, No head at all | `src/fleet/store-head.db.test.ts` and `stores-list-routes.db.test.ts` ("answers 200 with the cached head, head_stale...", "...the note HEAD_UNKNOWN...") |
| Terminals under the store, Never seen terminal, Another tenant's store, No secret and no sale data | `src/fleet/store-detail-routes.db.test.ts` (same names) |
| History with an open period, Window bound | `store-detail-routes.db.test.ts` and `history.db.test.ts`, `src/fleet/window.test.ts` |
| No token, Staff token, Tenant in the query | `store-detail-routes.db.test.ts` "answers 401 without a token and for a platform staff token on every fleet read route", "ignores a tenant_id in the query...", `stores-list-routes.db.test.ts`, `propagation-routes.db.test.ts` |
| Simulated reference fleet end to end | `src/fleet/fleet-end-to-end.db.test.ts` (4 stores of 6 terminals for 5 simulated minutes, with the scripted fault variant) |

Scenarios without a test: none.

## Task 12.1 and 12.2 review

- Names state input and expected result; the new and changed tests follow the same style.
- Time: all fleet tests use the app's fake clock or the simulator's virtual clock; no test sleeps.
- No hard-coded secrets: `check:secrets` is green; credentials in tests come from the fake authority or the dev signer with a test key.
- Order independence: each db suite provisions its own tenant; the database run passed with `--runInBand` in the default order, and the PIN scan fix removed the one cross-suite dependence found (fixed message ids).
- `TerminalDirectory` and the shared fakes (`test-support/fakes/fleet-fakes.ts`, `terminal-fakes.ts`) are covered by `test-support/fakes/*.test.ts` and pass; the registries' tests needed only the route-list updates above.
- Task 11.4: no module imports `pg` outside `src/db/` (and `test-support/`, which is allowed); the lint boundary rule and `tests/shared/lint-boundaries.test.ts` enforce it. The fleet tests keep their small local helpers (`at`, `secondsAgo`, `seconds`) because their time origins differ; a single shared helper would hide the origin.

## Outcome

- Step 13 status: PASS
- Blocking issues: none
