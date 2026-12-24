# Step 7 Report (tasks 7.3 and 7.7) - broader suite of the real run

- Date: 2026-12-23
- Change: pos-branch-server-hint-heartbeat (P17), parallel run 3, lane `c15`
- Agent: cc-pos-agent (Sonnet 5.5)

Completes the report `2026-12-23-step-7-unit-test-and-db-verification.md` (7.1, 7.2, 7.4, 7.5, 7.6 were done in run 2). The branch-server unit total here (34 suites, 359 tests) is the number P17 recorded; the database project is 10 suites and 172 tests (P17 recorded 172 too).

## The broader suite, step by step (`npm run verify` and its parts)

Worktree `.factory-worktrees/par/c15/CC_SUIT_POS`, branch `par/c15`, base `adac914` (it holds P15 and P17), Node 22.22.3, Docker project `par-c15` (slot script). `verify` is the chain `verify:fast`, `terminal:build`, `check:terminal-build`, `check:image`, `test:db`; each part was run on its own so that one red step does not hide the rest (log of each step kept in the scratch folder, not in the repository).

| Step | Result | Time |
|---|---|---|
| `check-node-major` | pass | 0 s |
| `npm run typecheck` | pass | 85 s |
| `npm run lint` | pass | 101 s |
| `npm run check:secrets` | pass | 63 s |
| `npm run check:service-changelogs` | pass | 1 s |
| `npm run check:vendor` | pass | 2 s |
| `npm run check:vectors` | pass | 11 s |
| `npm run check:no-key-deps` | pass | 0 s |
| `npm run check:shared-drift` | pass | 1 s |
| `npm run check:ownership` | pass | 8 s |
| `npm run check:i18n` | pass | 0 s |
| `npm run test:unit` (root jest, the first half; the second half is `&&`-chained after it) | **FAIL**: Test Suites 2 failed, 53 passed, 55 total; Tests 2 failed, 3 skipped, 638 passed, 643 total | 168 s |
| workspace unit suites, run separately (`npm run test:unit --workspaces --if-present`, `--maxWorkers=2`) | see below | about 6 min |
| `npm run terminal:test` | pass: Test Files 53 passed, Tests 508 passed | 53 s |
| `npm run terminal:build` | pass | 12 s |
| `npm run check:terminal-build` | pass | 1 s |
| `npm run check:image` (slot script, builds the image with the Dockerfile, runs it, scans it) | pass: `check-image: ok (port 3303, user 10001, no source, no .env, no vendor, no signing package, no secret pattern)`; the build fetched esbuild as the Dockerfile says (the download itself was not changed); the check removed its container and image, and `docker ps -a`, `docker images`, `docker volume ls` and `docker network ls` show nothing of the check or of `par-c15` afterwards | 16 s |
| `npm run test:db` (root, slot script, `--runInBand`) | pass: Test Suites 9 passed, Tests 52 passed | 80 s |
| branch-server database project (`cd services/branch-server && bash ../../scripts/with-docker-slot.sh npx jest --selectProjects db --runInBand --forceExit`) | pass: Test Suites 10 passed, **Tests 172 passed**, 0 skipped | 200 s |

Failures of the root `test:unit`, both known at the base and outside these changes:
- `tests/scaffold/workspaces.test.ts`: `ENOENT` opening `../CC_SUIT_MAESTRA/.nvmrc` (a sibling repository that a worktree does not have at that relative path).
- `tests/shared/shared-files.test.ts`: real drift of `eslint.config.mjs` and `scripts/check-secrets.sh` against the three Phase 1 siblings (an open decision of the user, shared-files design D1).
The lockfile test (`tests/scaffold/lockfile.test.ts`) passes now: `74f9131` locked `ws`. The root `tests/db/migrate.db.test.ts` and `changelog-roles.db.test.ts` pass after `adac914`.

Workspace unit suites (from the same run):

| Workspace | Suites | Tests |
|---|---|---|
| cloud-kit | 12 | 71 passed, 1 skipped |
| device-ports | 10 | 113 passed |
| fiscal-client | 28 | 289 passed |
| pos-core | 61 | 914 passed |
| replica-client | 8 | 139 passed |
| store-ports | 23 | 236 passed |
| store-sqlite, unit project | 42 | 366 passed |
| store-sqlite, `test:crash` project | 3 passed, **1 failed** of 4 | 8 passed, 1 failed (`tests/crash/migrate-kill.test.ts`: two extra index names in the object list of "run 0"; the same failure P17 reported, it fails in this environment and is outside both changes) |
| sync-core | 79 | 1,066 passed |
| sync-store-pg | 7 | 57 passed |
| **branch-server** | **34** | **359 passed** |
| gateway | 18 | 90 passed |
| reporting | 14 | 151 passed |
| sync | 29 | 326 passed |

The `store-sqlite` `test:unit` script chains `test:crash` before its unit project with `&&`, so the unit project was run by hand (`npx jest --selectProjects unit`, 42 suites, 366 tests, 25 s).

After all the runs the database `pos_branch` holds 0 rows in each of the 15 tables (the tests clean up after themselves).

## Outcome of the broader run
Everything this lane owns is green: 359 service unit tests and 172 service database tests, both with 0 skipped. The reds are the two known root tests and the `store-sqlite` crash test, none of them in the files of these changes. Every step of `verify` was run. Because of the two root reds, the lines that literally require a green `verify:fast` (0.2 and the lane gate line 12.2 or 11.2) stay open.
