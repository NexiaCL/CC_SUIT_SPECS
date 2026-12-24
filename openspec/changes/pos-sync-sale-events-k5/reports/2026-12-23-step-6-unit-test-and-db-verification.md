# Step 6 Report - Unit Tests and Database Verification

- Date: 2026-12-23
- Change: pos-sync-sale-events-k5 (P13)
- Agent: cc-pos-agent (lane c13 of parallel run 3; worktree `.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12`, base `adac914`, HEAD `6ce2823`)

The same session closed P16 (`pos-sync-hint-gateway`); one database and one `npm run verify` chain served both changes, so the step 8 report of P16 cites this one for the chain.

## Commands Executed

- `COMPOSE_PROJECT_NAME=par-c13 npm run db:up` and `npm run db:migrate` (both through `scripts/with-docker-slot.sh`): containers `par-c13-db-1` (55435) and `par-c13-pgbouncer-1` (56435); 3 Liquibase masters, 15 + 4 + 15 change sets run.
- Task 2.4: `npm run check:service-changelogs`, then `npm run db:reset` (which re-applies the masters: 15 change sets run), then `npm run db:migrate` twice: `Run: 0, Previously run: 15` (sync), `4` (gateway), `15` (branch) both times. The isolation harness audit and probes (`operators/tables.isolation.test.ts`, which registers `K5_OUTBOX`, `registry/tables.isolation.test.ts`) pass in the database runs below.
- Per workspace, from its folder: `npx jest --selectProjects unit --maxWorkers=2` and `bash ../../scripts/with-docker-slot.sh npx jest --selectProjects db --runInBand` (`services/sync`, `packages/sync-store-pg`, `packages/cloud-kit`, `services/gateway`).
- `npm run verify` step by step with a throwaway script outside the repository (one log per step, same order as the scripts of `package.json`); the root unit project and the workspace half of `test:unit` run separately because the chain stops at the first red; `check:shared-drift` again with absolute sibling paths (the plain step skips the siblings in a worktree); the database step excludes the reporting load test 4.5 of P20 (`--testPathIgnorePatterns ... reporting/src/sales/load.db`, the brief's instruction).
- `npm run db:destroy` at the end.

## Unit Test Results

| Workspace | unit | db (`--runInBand`) |
|---|---|---|
| `services/sync` | 31 suites, 335 passed (before this session 326 plus the 9 added here) | 7 suites, 45 passed (after the ordering fix: 3 runs of the store files and one of the whole project) |
| `packages/sync-store-pg` | 7 suites, 58 passed | 7 suites, 121 passed |
| `packages/cloud-kit` | 71 passed, 1 skipped (the provenance hash check runs only with `VENDOR_SIBLINGS_DIR`, as in P12) | 1 suite, 2 passed |
| `services/gateway` (P16) | 18 suites, 91 passed | 5 suites, 31 passed |

`npm run verify`, step by step:

| Step | Result |
|---|---|
| `check-node-major`, `typecheck` (155 s), `lint` (117 s), `check:secrets` (50 s), `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:ownership`, `check:i18n` | exit 0 |
| `check:shared-drift` (plain) | exit 0 only because the siblings were skipped; with absolute paths `eslint.config.mjs` and `scripts/check-secrets.sh` differ from MAESTRA, ADMIN and TENANT_ADMIN: the known red of the base (user decision) |
| `test:unit`, root project (171 s) | exit 1: 53 suites passed, 2 failed (`tests/scaffold/workspaces.test.ts`, `tests/shared/shared-files.test.ts`: the known red); 638 passed, 2 failed, 3 skipped, 643 total. The skeleton tests `scripts`, `stubs`, `paths` and `ownership` pass; no stub test needed an update |
| `test:unit`, workspace half (373 s) | all green except two items: `store-sqlite` `test:crash` `migrate-kill` (known red) and `packages/pos-core` `src/checkout/catalogue/search.test.ts` ("100 two-token queries on 50,000 presentations in under 50 ms each": 106 ms in the chain, 153 ms and 88 ms in two reruns alone). The machine load average was 28 (other lanes at work); the file is not touched by this lane (P12 saw 914 of 914 passing). A load-dependent timing test, not a regression; to be rerun on a quiet machine |
| `terminal:test` | exit 0 (52 s) |
| `terminal:build`, `check:terminal-build`, `check:image` | exit 0 |
| `test:db` (root, 74 s) | exit 0: 9 suites, 52 tests passed |

Task 6.3 (`npm run verify`) is therefore not green as a whole, for the known red of the base plus the load-dependent `pos-core` timing test; it stays unticked with that reason. Runtime of the chain: about 15 minutes (the machine was loaded).

## Database State Verification

- Pre-test baseline (taken after `db:reset`, listing script outside the repository: `count(*)` of every user table of the three databases):
  - databases `pos_branch`, `pos_gateway`, `pos_sync`, `postgres`; roles `pos_branch_app`, `pos_gateway_app`, `pos_migrator`, `pos_sync_app`, `postgres`
  - `pos_sync`: 14 user tables; `databasechangelog` 15 rows, `databasechangeloglock` 1; `k5_outbox`, `pos_device_revocation`, `pos_directory_audit`, `pos_directory_state`, `pos_operator`, `pos_operator_revocation`, `pos_operator_store`, `pos_role`, `sync_alert`, `sync_gap`, `sync_item`, `sync_terminal` 0 rows
  - `pos_gateway`: 5 tables; `databasechangelog` 4; `gateway_connection` 0, `gateway_store_hint` 0, `gateway_poller_lease` 1 (the migration seed `hint-poller`, it survives `db:reset`)
  - `pos_branch`: 17 tables, `databasechangelog` 15, every other table 0
- Post-test validation: after the targeted database runs of all four workspaces, after the whole `verify` chain and after the real runs (with a restore after each write group, see the step 7 report) the listing equals the baseline (`diff` empty).
- Leftover rows of P12's suites: the four suites that left rows (`k5-chaos.db`, `outbox-writer.db`, `layer-proof.db`, `timing.db`) now empty the sync tables in `afterAll` through `emptySyncTables()` (`packages/sync-store-pg/conformance/pg-sync-factory.ts`, inside `L5`): the listing equals the baseline after the last suite, which was not the case before (difference B-3 of `design.md`).
- One intermittent failure, now explained and fixed: during one of about 40 runs of the `services/sync` database project, the PostgreSQL case of the shared outbox-store contract (`marks a row published and counts a failed attempt`) saw the two rows in reverse order. Cause (found by the review of the closing session): `fetchPending` selected `outbox_id::text` and ordered by `ORDER BY outbox_id`; a bare name that is both an output column and an input column is resolved by PostgreSQL to the output column, so the sort was on the text of the id (`10` before `9`). Emptying the table never resets the identity, so the failure appeared only when the two seeded rows straddled a power of ten. Confirmed deterministically: with the identity restarted at 9 (`ALTER TABLE k5_outbox ALTER COLUMN outbox_id RESTART WITH 9` in the harness, kept permanently) 2 of 5 contract tests failed; after qualifying the sort (`ORDER BY k5_outbox.outbox_id`, commit `6ce2823`, difference B-4 and task 4.8) the file passed 3 of 3 runs and the whole database project 45 of 45. It was a real defect of the relay (out-of-order publication, wrong rows in a batch above the batch size, a wrong oldest age); the 200-sale chaos test and the real run (ids 65 to 76) could not see it. It ships with `a65ce79`. The other `ORDER BY` of the lane's SQL were checked for the same pattern: none sorts a cast of its own name (`pg-directory.ts` already qualifies `pos_device_revocation.version`).
- State restored: Yes (nothing to restore after the final runs).
- Teardown (6.5): `npm run db:destroy` (exit 0): containers `par-c13-db-1` and `par-c13-pgbouncer-1`, volume `par-c13_db-data` and network `par-c13_default` removed; `docker ps -a`, `docker volume ls` and `docker network ls` list nothing of `par-c13`; `lsof` shows nothing on 55435, 56435, 3300, 3301, 3190, 3311 or 3312; no helper process of this session is left.

## Outcome

- Step 6 status: PASS for this change (every test of `services/sync`, `packages/sync-store-pg` and `packages/cloud-kit` passes in both projects; the red items are the known red of the base plus one load-dependent timing test of `pos-core`).
- Blocking issues: none for this change. Task 6.3 stays open for the reasons above.
