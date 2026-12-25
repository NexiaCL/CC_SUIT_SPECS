# M03 step 8: unit tests and database verification (MFL run 1, lane l4, 2026-12-25)

Worktree `.factory-worktrees/mfl1/l4/CC_SUIT_MFL`, branch `mfl1/l4`, base `a0a1653`. Node 22.22.3. Docker project `mfl1-l4`, ports 55440 (PostgreSQL) and 56440 (PgBouncer), as the run rules say; `tasks.md` still names 55436, 56436 and `027-cc-suit-mfl` (the run rules win). Docker Desktop was not running at the start; it was started once.

## Pre state (tasks 0.5 and 8.1)

Databases `mfl_cloud mfl_fiscal mfl_local mfl_outbox postgres`; roles `mfl_cloud_app mfl_fiscal_app mfl_local_app mfl_migrator mfl_outbox_app` (none BYPASSRLS); 0 user tables in `mfl_fiscal`.

## Commands and results

| Command | Result |
|---|---|
| `npm run db:migrate` (first) | fiscal-config: 2 changesets run (`0001-tenant-state`, `0002-k1-event-seen`) |
| `npm run db:migrate` (second) | fiscal-config: `Run: 0` |
| cloud-kit unit (workspace run) | 14 suites, 116 tests passed (provenance, router, envelope, tenant transaction, lambda, verifiers, JWKS, K1, credentials) |
| `npm run test:unit --workspaces` | all workspaces passed (fiscal-config 90 tests, numbering 94, cloud-kit 116) |
| `jest -c services/fiscal-config/jest.db.config.cjs --runInBand` | 4 suites, 22 tests passed (schema, tenant state store, btree_gist, isolation harness) |
| `npm run test:db` (root db project) | 7 suites, 53 tests passed |
| `npm run verify:fast` | steps 1 to 13 passed (typecheck, lint, secrets, service-changelogs, openapi, shared-drift, key-guard, bridge-parity, ownership, i18n, core-drift, vendor-drift); step 14 failed on 2 tests, see below |
| `npm run web:test` | exit 0 |
| `node scripts/check-ownership.mjs` | `10 lanes checked: schema valid, no same-wave overlap, orchestrator self-run clean` |
| `node scripts/check-lane-ownership.mjs L4 --base a0a1653` | `L4: 73 paths checked, 0 outside` |

Step 14 failures, neither caused by this change: `tests/scaffold/shared-files.test.ts` fails on the unmodified base too (the sibling repositories on `main` differ from the shared manifest; it failed in the baseline run before any edit); `tests/docker/compose-config.test.ts` failed only in the run where `MFL_DB_PORT=55440` was exported (it asserts the default ports). With both excluded the root unit project passed. Task 8.3 (`npm run verify`, 19 steps) was not run to the end: `web-build`, `web-build-check` and `image-check` were not run, so 8.3 and 8.7 stay open.

Flaky tests: none seen. One self-inflicted failure: a root jest run with `--testPathIgnorePatterns` replaced the project ignore of the db files and ran the db suites in the unit project against the running database; it produced one `tuple concurrently updated` in a harness sandbox suite and no lasting state change.

## Post state (task 8.4)

Same databases and roles. `mfl_fiscal` public tables: `databasechangelog`, `databasechangeloglock`, `k1_event_seen`, `tenant_state` (the two new tables), 0 rows in both (the tests empty them with the bootstrap superuser; the append-only table keeps harness rows by design).

## Cleanup (task 8.5)

`npm run db:destroy` with the run variables. `docker ps -a`, `docker volume ls` and `docker network ls` list nothing named `mfl1-l4`.

## Mutation spot check (task 7.3)

Each line was broken in place, the matching test file run, then the file restored (`git status` clean afterwards):

| Mutation | Result |
|---|---|
| `exp <= now` to `exp < now` (token verifier) | 1 failed |
| issuer check removed | 1 failed |
| K1 stale rule `<=` to `<` | 1 failed |
| `tenant-owner` gets `fiscal.config.write` | 1 failed |
| `set_config(..., true)` to `false` (tenant transaction) | 2 failed |
| credential audience check removed | 1 failed |

## Scenario to test map (task 7.1)

| Scenario group (spec) | Test file |
|---|---|
| mfl-cloud-kit: provenance, envelope, caps, withTenant, Lambda | `packages/cloud-kit/tests/provenance.test.ts`, `src/errors/errors.test.ts`, `src/http/router.test.ts`, `src/db/tenant-transaction.test.ts`, `src/lambda/to-lambda-handler.test.ts`, `services/fiscal-config/src/db/tenant-state-store.db.test.ts` (concurrent tenants) |
| mfl-token-verification: golden, single faults, device, JWKS, permissions | `src/auth/golden-tokens.test.ts`, `user-verifier.test.ts`, `jwks-client.test.ts`, `permissions.test.ts` |
| mfl-k1-tenant-state | `src/k1/k1-events.test.ts`, `handle-k1-batch.test.ts`, `services/fiscal-config/src/db/schema.db.test.ts`, `tenant-state-store.db.test.ts`, `isolation.isolation.test.ts` |
| mfl-service-credentials | `packages/cloud-kit/src/service-credential/verify.test.ts`, `services/fiscal-config/src/credentials/credentials.test.ts` |
| shell and dev server | `services/fiscal-config/src/app.test.ts` |

Order independence: no test depends on order; tests use port 0 (ephemeral), port 3400 only in the manual run; no test runs `git`.

## Full `npm run verify` (tasks 8.3 and 8.7), MFL run 2, lane l4b

Run on `mfl2/l4b` (M03 plus the M04 code) with the slot database on 55442 and 56442. The 19 steps, one by one: steps 1 to 13 pass; step 14 unit-tests 1,118 passed, 1 skipped, 1 failed (`tests/scaffold/shared-files.test.ts`, fails on the base `fe303fa` and is not an M03 test); step 15 web-tests pass; steps 16 and 17 web build and its check pass; step 18 image-check passes; step 19 db-tests 19 suites, 172 tests, 0 failed. Total 483 s, no flaky test. `tests/docker/compose-config.test.ts` fails only when the port variables are set (they are set here only for step 19). Details and the pre and post state: `pos-mfl-numbering-and-leases/reports/2026-12-25-step-9-unit-test-and-db-verification.md`. 8.3 and 8.7 are ticked with the one failing base test named.
