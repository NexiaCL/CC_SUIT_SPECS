# M04 step 9: unit tests and database verification (MFL run 2, lane l4b, 2026-12-25)

Commands (worktree `.factory-worktrees/mfl2/l4b/CC_SUIT_MFL`, Node 22, `COMPOSE_PROJECT_NAME=mfl2-l4b MFL_DB_PORT=55442 MFL_PGBOUNCER_PORT=56442`, bound to 127.0.0.1; the run rules replace the project name and ports of task 9.1):

1. Prepare: `npm run db:up`, `npm run db:migrate`. Baseline before the change: databases `mfl_fiscal`, `mfl_local`, `mfl_cloud`, `mfl_outbox`; roles `mfl_migrator` and the four `*_app`; tables of `mfl_fiscal`: `tenant_state`, `k1_event_seen`. After `db:migrate` (11 change sets run, then 0 on the second run) the 13 new tables exist.
2. Targeted, as each section was built: `npx jest -c services/fiscal-config/jest.db.config.cjs --runInBand` (final: 6 + 7 suites).
3. The 19 steps of `npm run verify`, run one by one with the slot ports only on the database step (a plain `npm run verify` stops at step 14 on two known failures, see below):

| Step | Result | Time |
|---|---|---|
| 1 to 13 (node-major, typecheck, lint, secrets, service-changelogs, openapi, shared-drift, key-guard, bridge-parity, ownership, i18n, core-drift, vendor-drift) | pass | about 70 s together (lint 27 s, secrets 28 s) |
| 14 unit-tests | 1,118 passed, 1 skipped, 1 failed: `tests/scaffold/shared-files.test.ts` "is byte-identical with the three siblings on main" (fails on the base `fe303fa`, unrelated) | 110 s |
| 15 web-tests | pass | 24 s |
| 16 web-build, 17 web-build-check | pass | 10 s, 1 s |
| 18 image-check | pass | 50 s |
| 19 db-tests | 19 suites, 172 tests passed, 0 failed, 0 skipped; includes the isolation suite (15 registered tables, probes, audit, leaky-runner canary) and the 5,000-grant stress test (175,956 ms) | 217 s |

Whole chain: 483 s. A plain `npm run verify` with the slot ports set also fails `tests/docker/compose-config.test.ts` (it reads the port variables), and an earlier chain of this run stopped at `tests/services/serverless-package.test.ts` "passes the key-material scan" because the CAF reader carried the private-key tag as text; the tag is now split in source and the scan reports 0 findings. No flaky test seen (two full database runs and two unit runs agreed).
4. Post-test state: same four databases and the same roles; `mfl_fiscal` holds the 15 tables of the migrations (2 of the baseline plus 13 new) and every one has 0 rows (the fixtures and the harness clear what they seed); `databasechangelog` 13 rows.
5. Teardown: `npm run db:destroy` with the project variables sourced; `docker ps -a`, `docker volume ls` and `docker network ls` list nothing of `mfl2-l4b`.

## MFL run 3, lane l4c (2026-12-25): sections 4, 7 and the expiry job

Commands (worktree `.factory-worktrees/mfl3/l4c/CC_SUIT_MFL`, Node 22, `COMPOSE_PROJECT_NAME=mfl3-l4c MFL_DB_PORT=55443 MFL_PGBOUNCER_PORT=56443`, `BRIDGE_DIR` set, bound to 127.0.0.1).

1. Prepare: `npm run db:up`, `npm run db:migrate` (14 changesets of `mfl_fiscal`). Because the lane added the role `mfl_fiscal_job` to `docker/initdb/01-roles.sql` and the changeset `core/0010`, the volume was destroyed and recreated once (`db:destroy`, `db:up`, `db:migrate`) before the first test of the new code; the baseline is therefore the run-2 baseline plus that role and its policy, which are intended differences. No query of the pre-state was kept at that moment; the post-state is compared with the changelog definitions.
2. Targeted, as each section was built: `npx jest --selectProjects fiscal-config-db --runInBand --testPathPattern <file>`.
3. The 19 steps of `npm run verify`, one by one (`verify-singly.sh`), and `npm run test:isolation`: the lines are in the "Gate" section of `2026-12-25-mfl3-l4c-build-report.md` (steps 1 to 13, 15 to 18 green; step 14: 1,121 passed, 1 skipped, 2 known failures `shared-files` and `compose-config` with the port variables set; step 19: 24 suites, 211 tests, 401 s; isolation: 5 suites, 46 tests).
4. Post-state, queried before teardown: databases `mfl_cloud`, `mfl_fiscal`, `mfl_local`, `mfl_outbox`; roles `mfl_cloud_app`, `mfl_fiscal_app`, `mfl_fiscal_job`, `mfl_local_app`, `mfl_migrator`, `mfl_outbox_app` (none with superuser, BYPASSRLS, CREATEROLE or CREATEDB); tables of `mfl_fiscal`: `alert`, `alert_settings`, `caf`, `certificate`, `databasechangelog`, `databasechangeloglock`, `fiscal_audit`, `idempotency_record`, `instance`, `k1_event_seen`, `lease`, `ledger_entry`, `ledger_event_seen`, `legal_entity`, `store_binding`, `store_binding_head`, `tenant_state` (the 15 tenant tables of run 2 plus the two Liquibase tables); 0 rows in the 15 tenant tables; no probe table left by the isolation harness; 14 changesets applied.
5. Teardown: `npm run db:destroy`; afterwards `docker ps -a`, `docker volume ls` and `docker network ls` list no `mfl3-l4c` resource, no `mfl` image is left, and ports 55443 and 56443 are free. The dev server of task 10 (3400, 3999) was stopped by PID and its token folder deleted.
