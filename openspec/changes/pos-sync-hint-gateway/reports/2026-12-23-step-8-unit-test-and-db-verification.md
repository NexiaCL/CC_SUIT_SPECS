# Step 8 Report - Unit Tests and Database Verification

- Date: 2026-12-23
- Change: pos-sync-hint-gateway (P16)
- Agent: cc-pos-agent (lane c13 of parallel run 3; worktree `.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12`, base `adac914`, HEAD `6ce2823`)

P13 and P16 were closed in one session with one database and one `npm run verify` chain. The commands, the chain's step table and the baseline listing are in `pos-sync-sale-events-k5/reports/2026-12-23-step-6-unit-test-and-db-verification.md`; this report gives the figures of this change.

## Commands Executed

- `COMPOSE_PROJECT_NAME=par-c13 npm run db:up` and `npm run db:migrate` (through `scripts/with-docker-slot.sh`), `npm run db:reset` and two more `db:migrate` runs: gateway master 4 change sets run, then `Run: 0, Previously run: 4` twice.
- From `services/gateway`: `npx tsc --noEmit -p tsconfig.json`, `npx jest --selectProjects unit --maxWorkers=2`, `bash ../../scripts/with-docker-slot.sh npx jest --selectProjects db --runInBand`.
- `npm run verify` step by step (see the P13 step 6 report): `typecheck` and `lint` cover this service; `npm run test:unit --workspaces` ran the gateway tests; `check:service-changelogs` printed `ok (sync, gateway, branch-server)`.
- `npm run build` in `services/gateway` and `npx serverless package --stage local` with no AWS profile or credential in the environment (`env -u AWS_PROFILE ... AWS_SHARED_CREDENTIALS_FILE=/dev/null`), see the step 9 report.
- `npm run db:destroy`.

## Unit Test Results

| Run | Result |
|---|---|
| `services/gateway` unit | 18 suites, 91 passed, 0 failed, 0 skipped (90 before this session; the added test is the store filter of `openConnections`, which runs for the memory store and for PostgreSQL) |
| `services/gateway` database (`--runInBand`) | 5 suites, 31 passed, 0 failed, 0 skipped (`registry.db`, `pg-store.db`, `tables.isolation`, `lease.db`, `state.db`) |
| `tsc --noEmit` and `eslint` (boundaries config) over the service | no output |
| root unit project, skeleton tests | 53 of 55 suites passed; the two failures are the known red of the base (`tests/scaffold/workspaces.test.ts`, `tests/shared/shared-files.test.ts`); 638 passed, 2 failed, 3 skipped |
| `npm run verify` chain | as in the P13 step 6 report: every step exit 0 except the root `test:unit` (known red), the workspace half (`store-sqlite` `migrate-kill`, known red, and a load-dependent timing test of `pos-core`) and the absolute-path `check:shared-drift` (known red) |

The note of task 0.2 in this change's `tasks.md` named other reds (`store-sqlite` typecheck, `check:secrets` on two files, lint of generated `dist/` folders). They were re-checked in this chain instead of copied: `typecheck`, `lint` and `check:secrets` exit 0 now. The remaining reds are the ones of the brief.

## Database State Verification

- Baseline (after `db:reset`): `pos_gateway` has 5 tables, `databasechangelog` 4 rows, `databasechangeloglock` 1, `gateway_connection` 0, `gateway_store_hint` 0, `gateway_poller_lease` 1 (the seed row `hint-poller` of the changeset `0003`; it survives `db:reset`). Roles and databases as in the P13 report.
- After the targeted database runs, after the `verify` chain and after each real run (gateway tests leave nothing; the real run wrote `gateway_connection` and `gateway_store_hint`, emptied with `TRUNCATE gateway_connection, gateway_store_hint` as `postgres` after each group): the listing equals the baseline (`diff` empty).
- State restored: Yes.
- Teardown (8.5): `npm run db:destroy` exit 0; containers, volume and network of `par-c13` removed, nothing of the project in `docker ps -a`, `docker volume ls` or `docker network ls`; ports 3301, 3190, 3311, 3312 and 55435 free.

## Outcome

- Step 8 status: PASS for this change.
- Task 8.3 (`npm run verify`): ran and recorded; not green for the known red of the base and one load-dependent timing test of `pos-core` (`search.test.ts`, 50 ms threshold, 88 to 153 ms at load average 28, not touched by this lane).
