# M05 step 9: unit tests and database state (2026-12-25, lane l6, run 4)

Worktree `.factory-worktrees/mfl4/l6/CC_SUIT_MFL`, branch `mfl4/l6`. Docker only through `scripts/with-docker-slot.sh`, project `COMPOSE_PROJECT_NAME=mfl4-l6`, PostgreSQL 55444, PgBouncer 56444 (the brief of run 4 replaces the `027-cc-suit-mfl` project and port 55436 of tasks.md).

## Pre-state (9.1)

Both ports free (`lsof`). `scripts/compose.sh --profile pooler up -d --wait`. Baseline (a fresh volume, not queried before the migration): databases `mfl_cloud, mfl_fiscal, mfl_local, mfl_outbox`; roles `mfl_cloud_app, mfl_fiscal_app, mfl_fiscal_job, mfl_local_app, mfl_migrator, mfl_outbox_app`; user tables of `mfl_local`: none expected on a fresh volume. After `db-migrate.sh local-instance`: `audit_entry, instance_flags, instance_lease, outbox_row, signed_document, signing_key_record` plus the two Liquibase tables (4 changesets run). A second `db-migrate.sh local-instance`: `Run: 0, Previously run: 4`.

## Commands and results (9.2, 9.3)

| Step | Command | Result |
|---|---|---|
| unit, mfl-core | `npm run test:unit -w @cc-suit/mfl-core` (via the workspace run) | 17 suites, 150 passed |
| unit, local-instance | same, `@cc-suit/local-instance` | 8 suites, 61 passed (the swap test, 36 tests, takes about 60 s: seeded keys) |
| unit, other workspaces | `npm run test:unit --workspaces --if-present` | cloud-kit 116, country-cl 91, fiscal-port 476 (1 skipped, as before), numbering 94, signing-cl 125, test-signer 287, cloud-instance 13, fiscal-config 211, outbox 8, all passed; exit 0 |
| unit, root | `npm run test:unit` first part | 77 suites: 75 passed, 2 failed before the fix below; after it 1124 tests, 1122 passed, 1 skipped, 1 failed = `tests/scaffold/shared-files.test.ts` (known red, needs siblings) |
| database | `bash scripts/with-docker-slot.sh npx jest -c services/local-instance/jest.db.config.cjs --runInBand` | 9 suites, 118 tests passed, 80 s (final full run, before the self-contained skipped-case check of `11eead3`; that suite alone: 66 of 66) |
| verify steps one by one | node-major, typecheck, lint, secrets, service-changelogs, openapi, shared-drift (warning only: sibling not found), key-guard, bridge-parity (`18 identical, 1 adapted`), ownership, i18n, core-drift, vendor-drift | all exit 0 |
| web tests (step 15 of `verify:fast`) | `npm run web:test` | exit 0; Vitest 25 files, 204 tests passed |

The second root failure of the first unit run was `skipped-tests.test.ts`: my two latency tests used `describe.skip` without an `UNSKIP-IN` marker. They now run a 20-sign smoke run unless `MEASURE=1` (commit `37e212a`), so nothing is skipped by this change. The plain `verify` chain stops at the known `shared-files` red, so the steps were run singly. The Docker steps `web-build`, `image-check` and `db-tests` of the full chain are not part of this change (no web code, no image: M06); the database tests of the root `test:db` project (fiscal-config) belong to lane l4 and were not re-run here.

Flaky tests seen: none in two full runs of the database project (plus single-suite re-runs; the conformance suite was re-run once more after making one check self-contained: 66 of 66). One real failure in the first full run (the database value reader refused a boolean, `90244a9`).

## Post-state (9.4) and cleanup (9.5)

Same databases, roles and tables as the baseline plus the six `mfl_local` tables created by M05. The tests leave rows behind (260 documents after the last run) because the owner truncates only before each test, not after; the isolation harness left no probe table (`iso_probe%` and `canonical_check` count: 0).

The database was started a second time to re-run the conformance suite after `11eead3`, then destroyed again. `npm run db:destroy` (project `mfl4-l6`): container, volume `mfl4-l6_db-data` and network removed. `docker ps -a`, `docker volume ls` and `docker network ls` list no `mfl4` resource.
