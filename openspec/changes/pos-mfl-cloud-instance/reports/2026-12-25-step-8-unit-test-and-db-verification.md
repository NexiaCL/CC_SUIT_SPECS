# Step 8: unit tests and database verification (MFL run 7, lane l11)

Date: 2026-12-25. Worktree `.factory-worktrees/mfl7/l11/CC_SUIT_MFL`, branch `mfl7/l11` (base `30800bc` = `mfl6/l6c`). Docker only through `scripts/with-docker-slot.sh`, project `COMPOSE_PROJECT_NAME=mfl7-l11`, PostgreSQL 55447, PgBouncer 56447 (the brief overrides the 55436 and `027-cc-suit-mfl` of `tasks.md`).

## 8.1 Baseline

Before the lane: `mfl_fiscal`, `mfl_local`, `mfl_cloud`, `mfl_outbox` with 0 user tables (after `up`, before any migration). Roles `mfl_cloud_app`, `mfl_fiscal_app`, `mfl_fiscal_job`, `mfl_local_app`, `mfl_migrator`, `mfl_outbox_app`. `mfl_cloud_relay` does not exist (see "Open").
After `db-migrate.sh cloud-instance` (run twice, second "Previously run: 8"): `mfl_cloud` 8 changesets, 12 tables in `public` (the six canonical tables, `tenant_state`, `k1_event_seen`, `custody_item`, `rate_window` and the two Liquibase tables). This is the baseline of 8.4.

## 8.2 Targeted tests

| Command | Result |
|---|---|
| `npx jest -c services/cloud-instance/jest.config.cjs` (unit, no database) | 7 suites, 25 tests passed |
| `bash scripts/with-docker-slot.sh npx jest -c services/cloud-instance/jest.db.config.cjs --runInBand` (final) | 11 suites passed, 1 skipped (run B, by its flag), 130 tests passed, 1 skipped. The conformance suite has 65 tests: 1 declaration check, 63 cases, 1 skip-list check |
| `CONTENTION_CHILE=1 ... contention-chile` (run B) | see "Counter contention" |
| `npm run test:unit --workspaces --if-present -- --maxWorkers=2` | all workspaces green: cloud-kit 116, country-cl 91, fiscal-config 476 (1 skipped), mfl-core 150, signing-cl 94, cloud-instance (see the final run), local-instance 287, outbox 30 |

Conformance: 57 cases pass, 6 skipped with a reason (FP-S25 to FP-S28 and FP-C04: `registry-check`, M10; FP-X05: `deterministic`). The target is named `mfl-cloud-m07` because the frozen suite requires `registry-check` of a target named `mfl-cloud` (spec bug, see `design.md` Build notes).

## 8.3 Verification steps (run singly; the plain chain stops at the known `shared-files` red)

`BRIDGE_DIR=/Users/adrianlogane/Desarrollo/06-ComercialCastro/DTE-SII-BRIDGE`.

| Step | Exit |
|---|---|
| node-major, typecheck (root and every workspace), lint, service-changelogs, openapi, shared-drift (warning, no sibling), key-guard, bridge-parity, ownership, i18n, core-drift, vendor-drift | 0 |
| secrets | first run red on two lines of this lane (a password literal in `.env.example`, `../../` in a `package.json` script); fixed; green on the second run |
| unit-tests (root, with `MFL_DB_PORT`, `MFL_PGBOUNCER_PORT` and `COMPOSE_PROJECT_NAME` unset) | first run 3 red: `shared-files` (known), a skipped test of this lane without `UNSKIP-IN` (fixed) and `with-docker-slot` "gives up with 75" (the two slots were held by my own database run). Final run: 1,123 passed, 1 skipped, 1 failed = `shared-files` only. With the lane's ports exported the "compose.yaml ports" test also goes red: run the unit step with those variables unset |
| root `npm run test:db` (`db fiscal-config-db local-instance-db`, `--runInBand`) | 41 suites, 386 tests passed (the cloud project is not in this list: root `jest.config.cjs` is not owned, request below) |

## 8.4 Post-test state

`mfl_cloud`: the same 12 tables and the same roles; every table empty (an `afterAll` of the cloud project empties them, because the suites reset before each test and not after the last). Checked with a row count of 0 after the run.

## Counter contention (5.3)

Reference machine, 50 execution environments of one connection each, one tenant, 1 to 100,000. The test plug-in; all labelled placeholders (OQ-16: 1,500 ms p95).

| Run | Result |
|---|---|
| A: 2,000 distinct keys, 50 concurrent | exactly the numbers 1 to 2,000, 2,000 documents, 2,000 outbox rows, 2,000 key records; three runs: 79, 62 and 72 requests per second, p50 475 to 559 ms, p95 1,786 to 2,418 ms. **Both p95 are above the 1,500 ms placeholder**: the cost is the row lock of the single lease under 50 concurrent writers |
| C: 200 keys five times | 200 documents, numbers 1 to 200, 800 replays |
| D: 3 tenants of 500 | each 1 to 500, 500 documents each, no cross-tenant row |
| E: 300 requests against a lease of 100 | exactly 100 signed (1 to 100), 200 `LEASE_EXHAUSTED` |
| F: 20 functions killed after the number is taken (the connection is terminated right after the `UPDATE instance_lease`) | the 20 killed requests answer `INTERNAL_ERROR`; 180 documents committed, no number of a killed request left behind; the same 20 keys sent again complete; numbers 1 to 200, no gap, no duplicate |
| overlap | a second lease overlapping the active one is refused by the store and the database keeps one active lease |
| B: 2,000 Chile signs (seeded 1,024-bit keys, envelope custody, `CONTENTION_CHILE=1`) | passed: exactly the numbers 1 to 2,000, 2,000 documents and 2,000 outbox rows; 1,009 s in one process, 2.0 requests per second, p50 17.8 s, p95 69.3 s. This is the latency of 50 requests queued behind one CPU-bound process (about 0.5 s of CPU per sign), not the latency of a Lambda container; capacity needs the worker-pool decision of OQ-16. A first attempt failed because the harness could put two requests in one environment at once (a pool of one connection waits for a transaction that waits for the row lock); the harness now keeps one request per environment, as Lambda does |

## 7.1 Scenario to test map

| Spec | Scenario | Test |
|---|---|---|
| cloud-instance-api | Golden terminal token | `src/handlers/api-handler.db.test.ts` (golden `vendor/k2` token, `terminal-valid` and `branch-server-valid`) |
| cloud-instance-api | Refusals (user token, expired, suspended, no state row) | same file: golden `expired`, `bad-signature`, `wrong-audience` and a user token give one 401; `TENANT_SUSPENDED` and `TENANT_NOT_ACTIVE` give 403 |
| cloud-instance-api | Unknown operation and body limit | same file (404, 405, 413) |
| cloud-instance-api | Health | same file (kind cloud, 121st call 429, another source unaffected) |
| cloud-instance-api | Another tenant's data | same file (consult of tenant A key with tenant B token: `not_found`) |
| cloud-instance-api | Serverless packaging, params loading | `tests/services/serverless-package.test.ts` and `tests/services/serverless.test.ts` (root, lane 0B) |
| cloud-instance-api | Canonical parity, harness | `src/db/schema.db.test.ts`, `src/db/isolation.isolation.test.ts` |
| cloud-instance-api | Restore guard (point-in-time, recorder down) | `src/restore/restore-guard.db.test.ts` |
| cloud-instance-api | Rate limits (5 of 8, boundary, cleanup), flags | `src/runtime/rate-windows.db.test.ts`, `api-handler.db.test.ts` |
| cloud-instance-api | Provisioner, contract through a fake HTTP server | `src/provisioning/cloud-provisioner.db.test.ts`, `mapping.test.ts` |
| cloud-instance-api | Relay (120, 0, 30; settings per tenant) | `src/relay/cloud-relay.db.test.ts` |
| cloud-instance-api | K1 replay | `src/k1/consume.db.test.ts` |
| cloud-instance-api | Conformance, other scope | `tests/conformance/conformance.db.test.ts` |
| cloud-envelope-custody | Round trip, moved blob, at rest and logs, tenant without material | `src/custody/envelope-kms-custody.db.test.ts`, `key-wrap.test.ts` (adapter context) |
| cloud-envelope-custody | No cache, data key cache, zeroing, no exporting member | same file (10 signs: 20 calls; 2 and 4 with the cache; zeroed buffers; member scan) |
| cloud-envelope-custody | Import and sign, refusals, JWE refused, revocation and rotation | same file and `cloud-provisioner.db.test.ts` (audit entry of a revocation) |
| cloud-counter-contention | runs A to F, overlapping leases | `tests/contention/*.db.test.ts` |

## 7.2 Order, ports, branch, `GIT_*`

Every database suite resets the tables in `beforeEach` and none relies on a previous test; database settings come from `test-support/local-database.ts` (environment ports), no test names a branch, and no test runs `git`.

## 7.3 Mutation spot check

One line each, the matching test fails, the line is restored (`git status` clean after each):
1. suspended tenants pass (`status === 'never'`): `api-handler.db.test.ts` 1 of 12 fails;
2. wrong AAD purpose for the certificate: the import-and-sign test fails;
3. racy counter variant of the store in `buildCloudEngine`: run A fails;
4. restore comparison `<` to `>`: `restore-guard.db.test.ts` fails;
5. rate window `count + 1` to `count`: 2 of 3 tests of `rate-windows.db.test.ts` fail.

## 8.5 Teardown

`npm run db:destroy` under `COMPOSE_PROJECT_NAME=mfl7-l11`: container, volume and network removed; `docker ps -a`, `docker volume ls`, `docker network ls` and `docker images` list no `mfl7-l11` resource; ports 55447, 56447, 3401 and 3402 free. Run-time key material and tokens (scratchpad) removed.

## Open (for the handoff)

`mfl_cloud_relay` cannot be created by a changeset (the migrator has no `CREATEROLE`; `docker/initdb/01-roles.sql` is outside the lane): task 1.3 is not ticked for that role. The relay function exists and runs over an injected tenant lister; the production lister needs the role.
