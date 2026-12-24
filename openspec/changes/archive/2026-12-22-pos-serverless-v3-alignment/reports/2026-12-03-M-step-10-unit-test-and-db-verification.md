# Step 10 Report - Unit Tests and Database Verification, CC_SUIT_MAESTRA

- Date: 2026-12-03
- Change: pos-serverless-v3-alignment (group M, tasks M0 to M10, M13, M14)
- Agent: cc-maestra-agent (factory job 022-serverless-v3-maestra), resumed after an interruption (network loss, Docker crash)
- Worktree: `.factory-worktrees/022-serverless-v3-maestra/CC_SUIT_MAESTRA`, branch `factory/022-serverless-v3-maestra`. Earlier commits: `efffeae` (auth), `b36512c` (handlers), `727d55b` (serverless config); this run adds the commit named in the final answer.

## Environment

`COMPOSE_PROJECT_NAME=job022-maestra MAESTRA_DB_PORT=55433 MAESTRA_PGBOUNCER_PORT=56433` (ports checked free), `npm run db:up`, `npm run db:migrate` (58 rows affected, 35 changesets). Jest: unit `--maxWorkers=2`, db `--runInBand`. Published ports after the L-5 fix: `127.0.0.1:55433->5432`, `127.0.0.1:56433->6432` (`docker ps`).

## Baseline (M10.1)

37 tables, `databasechangelog` 35, roles `maestra_app, maestra_consumer, maestra_loader, maestra_migrator, maestra_retention`; every table has 0 rows except `barcode_prefix_rule` 18, `unit_of_measure_template` 5, `databasechangelog` 35, `databasechangeloglock` 1.

## Security fixes added to the OpenSpec change first (AGENTS.md section 7)

`specs/maestra-auth-hardening/spec.md` got two requirements (loopback port binding; dev adapters unreachable outside `local`) and `tasks.md` got M14.6 and M14.7, before any code. Tests were written first: `src/config/local-stage.test.ts` failed with "Cannot find module './local-stage'", then passed (17 tests) after `src/config/local-stage.ts`, the guard in `scripts/dev-server.ts` and the `127.0.0.1:` prefix in `compose.yaml`. M14.1 to M14.5 (https-only JWKS, timeout and 64 KiB cap, `iss`/`typ`/`nbf`, `%zz` gives 400, dev code out of the zip) were already committed in `efffeae`, `b36512c` and `727d55b`; this run re-ran them (all green below).

## Results

- `npm run typecheck`, `npm run lint` (after adding `dist-dev/**` and `.serverless/**` to the ESLint ignores: generated output of the build was being linted, 42 errors), `check:secrets`, `check:changelog`, `check:vectors`, `check-shared-drift.sh`: green.
- Full unit: **107 suites passed, 1427 tests passed, 14 skipped**, 36-42 s. The 14 skips are the sibling-contract checks ("sibling file ... byte-identical"), which cannot run because a worktree has no sibling repos. Baseline of the interrupted run is not recorded; the earlier unit total before this run's 17 new tests was 1410.
- Full database: **65 suites, 767 tests passed**, 686 s, `--runInBand`.
- Targeted: `jest --selectProjects unit --testPathPattern 'package-content|serverless-config'`: 2 suites, 72 tests (zip present, not skipped).
- Flaky tests: none seen.
- Post-test state: equal to the baseline after the full db run. After the curl checks `audit_log` held 18 rows (append-only by design, not removed by deleting the tenant), so `npm run db:reset` restored the baseline; the diff against the baseline is empty.
- `openspec validate pos-serverless-v3-alignment --strict`: `Change 'pos-serverless-v3-alignment' is valid`.

## Group complete

M10.6: tests pass and this report exists.
