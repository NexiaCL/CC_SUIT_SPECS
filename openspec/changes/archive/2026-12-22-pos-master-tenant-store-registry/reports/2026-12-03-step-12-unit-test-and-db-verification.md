# Step 12 Report - Unit Tests and Database Verification

- Date: 2026-12-03
- Change: pos-master-tenant-store-registry
- Agent: cc-maestra-agent (factory job 007, branch `factory/007-pos-master-tenant-store-registry`)
- Environment: Node 22.22.3, PostgreSQL 16.16 (Docker, compose project `job007-maestra`, host port 55433), Liquibase 4.29.2 (Docker)

## Commands Executed
- `npm ci` (Node 22)
- `COMPOSE_PROJECT_NAME=job007-maestra npm run db:up`, `npm run db:migrate`, `npm run db:reset`
- Targeted unit: `npx jest --selectProjects unit --testPathPattern "src/(tenants|events|stores|http|handlers|auth|config)|tests/contracts"`
- Targeted database: `npx jest --selectProjects db --runInBand --testPathPattern "src/(tenants|events|stores|http|db)|tests/db/(tenant|event|store)"`
- Full: `CC_SUIT_ADMIN_CONTRACTS=<CC_SUIT_ADMIN>/contracts npm test` (unit, then database project)
- Gate before the report: `CC_SUIT_ADMIN_CONTRACTS=... npm run verify` (node major, typecheck, lint, secret scan, changelog check, shared drift, unit, database): exit 0
- Rollback check: `docker compose --profile migrate run --rm -T liquibase rollback-count 3`, then `liquibase update --contexts=schema,reference-data`

## Unit Test Results
- Targeted unit: 218 passed, 0 failed, 4 skipped (the four K1 provider-example tests skip when `CC_SUIT_ADMIN_CONTRACTS` is not set, with a message on stderr; they run in the full run), 15 suites, 6.7 s
- Targeted database: 90 passed, 0 failed, 12 suites, 80 s
- Full unit project: 388 passed, 0 failed, 0 skipped, 35 suites
- Full database project: 160 passed, 0 failed, 0 skipped, 21 suites (includes the isolation harness over `probe_*`, `tenant_ref`, `tenant_change_counter`, `store_ref`, `processed_event` and the PoC-2 local run)
- Runtime of `npm test`: 2 min 33 s
- Measured throughput of `nextRowVersion` (task 2.7, for increment 1.9): 20 concurrent transactions of one tenant in 109.9 to 116.5 ms (172 to 182 values per second), 20 distinct values every run
- Notes: no flaky test seen in three full runs. `check-shared-drift` printed warnings only, because the sibling clones are not next to the worktree; the own manifest check passed (no shared file was changed).

## Database State Verification
- Pre-test baseline (after the previous suite's own reset):
  - rows in `tenant_ref`, `tenant_change_counter`, `store_ref`, `processed_event`, `rejected_event`: 0, 0, 0, 0, 0
  - roles: `maestra_app`, `maestra_consumer`, `maestra_migrator`, all `rolsuper=false`, `rolbypassrls=false`
  - `databasechangelog` rows: 4 (`0001-baseline`, `0002-tenant-ref`, `0003-event-tables`, `0004-store-ref`)
  - tables: databasechangelog, databasechangeloglock, processed_event, rejected_event, store_ref, tenant_change_counter, tenant_ref
- Post-test validation: identical to the baseline (`diff` of the two metric dumps is empty)
- Liquibase rollback of the three schema changelogs (`rollback-count 3`): succeeded, tables reduced to `databasechangelog`, `databasechangeloglock`, `databasechangelog` rows 1. Re-apply (`update`): "Run: 3", state equal to the baseline again. Re-apply on an empty database is also covered by `tests/db/migrations.db.test.ts` (reset, apply, second run applies 0).
- State restored: Yes (tests clean up by tenant id; the isolation suite resets the database at its end)
- Restoration actions: none needed beyond the suites' own cleanup

## Outcome
- Step 12 status: PASS
- Blocking issues: none
- Not covered here (deferred, see tasks 10.3 and 10.4): contract tests against the real K3 publisher of `CC_SUIT_TENANT_ADMIN`
