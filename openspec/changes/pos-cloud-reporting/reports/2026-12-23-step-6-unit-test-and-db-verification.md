# Step 6 Report - Unit Tests and Database Verification (P20, lane L17)

- Date: 2026-12-23
- Change: pos-cloud-reporting, tasks 6.1 to 6.7
- Agent: cc-pos-agent (Sonnet 5.5), worktree `.factory-worktrees/par/c20/CC_SUIT_POS`, branch `par/c20`, base `824b20e`

## Commands Executed

All with `COMPOSE_PROJECT_NAME=par-c20` (the parallel run gives each lane its own project; `tasks.md` 6.1 names `027-cc-suit-pos`, whose volume already exists and belongs to no running lane, so it was not touched), Node 22, Docker steps through `scripts/with-docker-slot.sh`:

- `npm run db:up` (31.6 s) and `npm run db:migrate` (15 changesets, "Update has been successful")
- `npx jest --selectProjects unit --maxWorkers=2` in `services/reporting`, `services/sync`, `packages/cloud-kit`
- `npx jest tests/scaffold tests/scripts tests/ownership tests/services tests/shared tests/vendor --selectProjects unit --maxWorkers=2`
- `npx jest --selectProjects db --runInBand --testPathIgnorePatterns load.db` in `services/reporting`
- `npx jest src/sales/load.db.test.ts --selectProjects db --runInBand` in `services/reporting` (twice, see below)
- `npm run typecheck`, `npm run lint`, `npm run check:secrets`, `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:shared-drift`, `check:ownership`, `check:i18n`
- `npx jest --selectProjects unit --maxWorkers=2` at the root, `npm run test:unit --workspaces --if-present -- --maxWorkers=2`, and `bash scripts/with-docker-slot.sh npx jest --selectProjects db --runInBand --testPathIgnorePatterns load.db` at the root
- `npm run db:destroy`

## Unit Test Results

- Targeted (reporting): unit 14 suites, 158 of 158 passed, 0 skipped (twice, the second time after the README and test-name commit `3e369fd`). Database project without the load test: 9 suites, 82 of 82 passed, 0 skipped.
- Load test (4.5 gate), run alone on a calmer host, twice: 147,325 ms with load 9 to 17 and 352,993 ms with load 24 to 372; both FAILED on the 120,000 ms limit only (exactness checks passed, rows removed afterwards). The c16 run of the same test passed at 91,784 ms. Details and the plan in the step 9 report. This is the open point of 4.5, not a regression of this lane.
- Broader (the parts of `npm run verify`, run apart):

| Part | Result |
|---|---|
| `typecheck`, `lint` | exit 0 |
| `check:secrets`, `check:service-changelogs`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:ownership`, `check:i18n` | exit 0 |
| `check:shared-drift` | exit 0 from the worktree only because the three siblings are not found and are skipped; run with their absolute paths it FAILS: `eslint.config.mjs` differs in all three and `scripts/check-secrets.sh` in ADMIN (the known real drift) |
| root `npx jest --selectProjects unit` | 55 suites: 53 passed, 2 failed; 638 passed, 2 failed, 3 skipped. The failures are the known red: `tests/scaffold/workspaces.test.ts` and `tests/shared/shared-files.test.ts` |
| workspaces `test:unit` (288 s root, 740 s workspaces) | cloud-kit 71 passed 1 skipped; device-ports 113; fiscal-client 289; pos-core 914; replica-client 139; store-ports 236; sync-core 1,066; sync-store-pg 58; branch-server 359; gateway 91; reporting 158; sync 335, all passed; store-sqlite: 8 of 9 passed, 1 failed (`migrate-kill`, "keeps each file whole after 50 kills and finishes the rest on the next migrate", the known red) |
| root `test:db` without the load test | 9 suites, 52 of 52 passed (137.7 s) |
| `terminal:build`, `check:terminal-build`, `check:image`, `terminal:test` | NOT run: this lane writes nothing under `apps/terminal` or the image, the terminal screens wait for the design rework, and the host was overloaded (load average 50 to 370) |

- Runtime: the host was shared with other lanes and a runaway disk-image process; times above are therefore long (`typecheck` 128 s, `lint` 126 s).
- Notes: no flaky behaviour besides the timing test; `packages/cloud-kit` has 1 skipped test that was already there. `pos-core` `search.test.ts` (the timing test named in the brief as flaky) passed.

## Database State Verification

Taken with `psql` as the superuser inside the container `par-c20-db-1`, database `pos_sync`:

- Pre-test baseline (after `db:migrate`): databases `pos_branch,pos_gateway,pos_sync,postgres`; roles `pos_branch_app,pos_gateway_app,pos_migrator,pos_sync_app,postgres`; row counts 0 in `sync_terminal`, `sync_item`, `sync_gap`, `sync_alert`, `pos_directory_audit`; 14 tables in `public`; views `v_sale_fact,v_sale_tender_fact,v_sync_lag_day`; 15 changelog rows.
- Post-test validation: after the first load run (which timed out at 600 s and failed), after the real run (step 7, with its sample rows and the TRUNCATE) and after the second load run, the same script printed output identical to the baseline each time (`diff` empty).
- State restored: Yes. The sample rows of step 7 were removed with `TRUNCATE` as the superuser (the append-only tables refuse `DELETE`); the tests clean up after themselves, including the failed load tests.

## Teardown (6.5)

`npm run db:destroy` removed the container `par-c20-db-1`, the pooler, the volume `par-c20_db-data` and the network. Afterwards `docker ps -a`, `docker volume ls` and `docker network ls` list 0 items of `par-c20`. No process is left listening on 3302, 3312, 3391, 3403, 55435 or 56435.

## Outcome

- Step 6 status: PARTIAL. Done and verified: 6.1, 6.2, 6.4, 6.5, 6.6. 6.3 is not complete: `verify` and `verify:fast` cannot be green at the base (`workspaces`, `shared-files`, `store-sqlite` `migrate-kill` known red; `check:shared-drift` real drift) and the terminal and image steps were not run. 6.7 stays open with 6.3.
- Blocking issues: the 120,000 ms timing gate of 4.5 failed twice in this lane (see the step 9 report for the decision needed); nothing else of this change fails.
