# Step 8 Report - Unit Tests and Database Verification

- Date: 2026-12-23
- Change: pos-sync-ingest-service
- Agent: cc-pos-agent (lane c12 of parallel run 3; worktree `.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12`, base `adac914`)

## Commands Executed

- `COMPOSE_PROJECT_NAME=par-c12 npm run db:up` and `npm run db:migrate` (both through `scripts/with-docker-slot.sh`): containers `par-c12-db-1` (port 55435) and `par-c12-pgbouncer-1` (56435); 3 Liquibase masters, 15 change sets run, 0 previously run. `docker compose ls` showed the project `par-c12`; the volume `027-cc-suit-pos_db-data` of another run was left alone.
- Per workspace, from its folder: `npx jest --selectProjects unit --maxWorkers=2` and `npx jest --selectProjects db --runInBand` (`packages/cloud-kit`, `packages/sync-store-pg`, `services/sync`); the conformance file again with `--verbose` for the block counts.
- `npx jest --selectProjects unit --maxWorkers=2` at the root, then `npm run test:unit --workspaces --if-present -- --maxWorkers=2` (the second half of the `test:unit` script, which the chain never reaches while the root half is red).
- `npm run verify` step by step (script outside the repository, one log per step, `../logs/verify/`), same order as the scripts of `package.json`: `check-node-major`, `typecheck`, `lint`, `check:secrets`, `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:shared-drift`, `check:ownership`, `check:i18n`, `test:unit`, `terminal:test`, `terminal:build`, `check:terminal-build`, `check:image`, `test:db` (`bash scripts/with-docker-slot.sh npx jest --selectProjects db --runInBand --testPathIgnorePatterns /node_modules/ reporting/src/sales/load.db`: the reporting load test 4.5 of P20 is excluded on purpose, it is known red and a user decision).
- `bash scripts/check-shared-drift.sh <abs MAESTRA> <abs ADMIN> <abs TENANT_ADMIN>` (the plain step skips the siblings in a worktree: "not found, skipped" is not a pass).
- `npm run db:destroy`.

## Unit Test Results

Targeted (this change):

| Workspace | unit | db (`--runInBand`) |
|---|---|---|
| `packages/cloud-kit` | 12 suites, 71 passed, 1 skipped (provenance hash check: runs only with `VENDOR_SIBLINGS_DIR`; it passes with it set, 3 of 3) | 1 suite, 2 passed |
| `packages/sync-store-pg` | 7 suites, 58 passed | 7 suites, 121 passed, 0 skipped (89 of them the conformance suite) |
| `services/sync` | 29 suites, 326 passed | 6 suites, 42 passed |

Conformance suite `runSyncConformance('pg-cloud', ..., {role: 'CLOUD'})` by block: wire 20, matrix 23, ack 7, hwm 8, gaps 12, isolation 4, alert 4, durability 2, skew 4, chaos 5 = 89 passed, 0 skipped.

Full / required suite (`npm run verify`, step by step):

| Step | Result |
|---|---|
| `check-node-major`, `typecheck` (59 s), `lint` (79 s), `check:secrets` (59 s), `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:ownership` (133 tests), `check:i18n` | exit 0 |
| `check:shared-drift` (plain) | exit 0 only because the three siblings were skipped; with absolute paths it reports `eslint.config.mjs` and `scripts/check-secrets.sh` differing from all three siblings: the known red of the base (user decision) |
| `test:unit`, root half (131 s) | exit 1: 53 suites passed, 2 failed (`tests/scaffold/workspaces.test.ts`, `tests/shared/shared-files.test.ts`: the known red); 638 passed, 2 failed, 3 skipped, 643 total |
| `test:unit`, workspace half (not reached by the chain) | cloud-kit 70 passed and 1 failed, then fixed (below) and 71 passed; device-ports 113; fiscal-client 289; pos-core 914; replica-client 139; store-ports 236; sync-core 1,066; sync-store-pg 58; branch-server 359; gateway 90; reporting 151; sync 326, all passed; `store-sqlite`: 1 failed in `test:crash` (`migrate-kill`, the known red of the base) |
| `terminal:test` | exit 0: 53 files, 508 tests passed |
| `terminal:build`, `check:terminal-build`, `check:image` | exit 0 (image check: port 3303, user 10001, no source, no `.env`, no vendor, no signing package, no secret pattern) |
| `test:db` (root, 58 s) | exit 0: 9 suites, 52 tests passed (the reporting load test excluded) |

- Runtime: about 11 minutes for the whole chain, plus the targeted runs.
- Notes: the cloud-kit failure of the workspace half was real and mine: the new README quoted the private-key strings that `no-key-material.test.ts` scans for; the README was reworded (commit `docs(cloud-kit): keep the README free of the private-key strings ...`) and the suite is 71 passed. `verify:fast` (task 12.2) is therefore not green: the root `test:unit` step and the `store-sqlite` crash test are the known red of the base.

## Database State Verification

- Pre-test baseline (database server `par-c12`, after `db:migrate`; listing script outside the repository, exact `count(*)` of every user table of `pos_sync`):
  - databases: `pos_branch`, `pos_gateway`, `pos_sync`, `postgres`
  - roles: `pos_branch_app`, `pos_gateway_app`, `pos_migrator`, `pos_sync_app`, `postgres`
  - user tables of `pos_sync`: 17; `databasechangelog` 15 rows, `databasechangeloglock` 1 row; `k5_outbox`, `pos_device_revocation`, `pos_directory_audit`, `pos_directory_state`, `pos_operator`, `pos_operator_revocation`, `pos_operator_store`, `pos_role`, `sync_alert`, `sync_gap`, `sync_item`, `sync_terminal`: 0 rows each
- Post-test validation:
  - after the curl run of step 9 (with a restore after each group of writes) and after the whole `verify` chain: the listing equals the baseline.
  - after the targeted database runs: `sync_item` 1 and `sync_terminal` 1 (not equal). Found one suite at a time (table counts after each suite alone): `services/sync/src/events/k5-chaos.db.test.ts` leaves 200 items and 1 terminal, `events/outbox-writer.db.test.ts` 1 item and 1 terminal, and in `packages/sync-store-pg` `receiver/layer-proof.db.test.ts` leaves 55 items, 1 terminal and 1 alert and `receiver/timing.db.test.ts` 100 items and 1 terminal. They rely on the next suite emptying the tables at its start (every suite does), so it is harmless between suites but leaves data after the last one.
- State restored: Yes
- Restoration actions: `TRUNCATE sync_terminal, sync_item, sync_gap, sync_alert, k5_outbox` as `postgres` (`sync_item` refuses row removal by trigger, so the tests and this step use `TRUNCATE`); the listing then equals the baseline. The four suites were not changed (they belong to P13 and to the earlier build of this change; an `afterAll` that empties the tables would remove the leftover and is a candidate for a follow-up).
- Teardown (8.5): `npm run db:destroy` (exit 0): containers `par-c12-db-1` and `par-c12-pgbouncer-1`, volume `par-c12_db-data` and network `par-c12_default` removed; `docker ps -a`, `docker volume ls` and `docker network ls` list nothing of `par-c12`; `lsof` shows nothing on 55435, 56435, 3300 or 3190.

## Outcome

- Step 8 status: PASS for this change (every test of the three workspaces passes in both projects; the only red items are the known red of the base).
- Blocking issues: none. Task 12.2 (`verify:fast` green) stays open for the known red named above.
