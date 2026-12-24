# Step 11 Report, CC_SUIT_MAESTRA - Unit Tests and Database Verification

- Date: 2026-12-02
- Change: pos-platform-dev-environment
- Agent: cc-maestra-agent (factory job 004-pos-platform-dev-environment, part B, MAESTRA)
- Scope: **CC_SUIT_MAESTRA only**. Companion of `2026-12-02-step-11-unit-test-and-db-verification.md` (ADMIN).
  The TENANT_ADMIN section is written by the other part B builder.
- Worktree: `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/004-pos-platform-dev-environment/CC_SUIT_MAESTRA`,
  branch `factory/004-pos-platform-dev-environment` (base `main` at `b85cbc6`)
- Commits: `b7084e3` (shared files), `0a4ece9` (package, database, roles), `508ced5` (docs, tests, PoC-2 result, lock file)
- Environment: macOS, Docker 27 / Compose v2, Node 22.22.3, `COMPOSE_PROJECT_NAME=004-pos-platform-dev-environment-maestra`
  (suffix added because the TENANT_ADMIN builder runs in parallel under `004-pos-platform-dev-environment-tadmin`)

## Commands Executed

- Copy of the ADMIN shared files; `bash scripts/check-shared-drift.sh /Users/adrianlogane/Desarrollo/06-ComercialCastro/CC_SUIT_ADMIN` (exit 0, `identical`)
- Red run before the per-repo files: `npx jest --selectProjects unit tests/scaffold` gave 8 failed, 165 passed
- `npm run db:up`, `npm run db:migrate` (`Run: 1`)
- `POC2_RECORD=1 npm run test:isolation` (targeted, recorded PoC-2 result)
- `npm run verify` (full)
- `psql` checks of all three databases at once (task 10.5)
- Clean clone (task 14.1): `git clone`, `npm ci`, `npm run db:down`, `npm run test:db` (database down), `npm run db:up`, `npm run db:migrate`, `npm run verify`, `npm run db:down`
- `docker compose --profile pooler --profile migrate down -v`

## Results Summary

### Per-repo tests (task 10.3), first red then green

Failing before the per-repo files: `tests/scaffold/scripts.test.ts` (ports 55433/56433, `.env.example`, roles
`maestra_migrator` and `maestra_app` only, package name and changelog author) and
`tests/scaffold/claude-md.test.ts` (product master purpose, B16.2 must-not-do list, base-unit and K4 rules): 8 failed.
Green after `package.json`, `.env.example`, `compose.yaml`, `docker/initdb/*`, `CLAUDE.md`. The `db` tests
`tests/db/roles.db.test.ts` (role names, port 55433, attributes, 42501) and `tests/db/pooler.db.test.ts` (56433) are the database side.

### Targeted tests (`npm run test:isolation`)

| Suite | Result |
|---|---|
| `tests/isolation/maestra-harness.isolation.test.ts` | PASS |
| `tests/isolation/poc-2.isolation.test.ts` | PASS |
| `test-support/tenant-isolation/__tests__/audits.isolation.test.ts` | PASS |
| `test-support/tenant-isolation/__tests__/probes.isolation.test.ts` | PASS |
| `test-support/tenant-isolation/__tests__/seeding.isolation.test.ts` | PASS |

Totals: 5 suites, **51 passed, 0 failed, 0 skipped**, 34.5 s. (ADMIN has 52: its extra test is the platform-scoped
role, which MAESTRA does not have.)

### Full suite (`npm run verify`)

| Step | Result |
|---|---|
| Node major check, typecheck, lint | ok, 0 diagnostics |
| check:secrets, check:changelog | ok |
| check-shared-drift | `identical to ../CC_SUIT_ADMIN`, `identical to ../CC_SUIT_TENANT_ADMIN` |
| test:unit | 20 suites, **173 passed**, 0 failed, 0 skipped |
| test:db | 9 suites, **67 passed**, 0 failed, 0 skipped |

Runtime: about 3 min 10 s (unit 38 s, db 126 s, with three database stacks running). Clean clone run: 2 min 16 s,
same totals (drift check printed the "sibling not found" warning, exit 0, because the clone sits alone in `/tmp`).
Flaky tests: none. One interrupted run: the first `verify` call hit the 120 s limit of my shell tool and was
re-run in the background; the second run passed. The `db` project is always `--runInBand`.

### Database-down check (clean clone)

`npm run test:db` with the database stopped: `The local database is not reachable on localhost:55433 (ECONNREFUSED). Start it with: npm run db:up`.

## Database Verification (agent-executed manual check, task 12.1)

| Indicator | Baseline (after first `db:migrate`) | After `test:isolation` | After `verify` |
|---|---|---|---|
| Docker volume | `004-pos-platform-dev-environment-maestra_db-data` | same | same |
| `databasechangelog` rows | 1 | 1 | 1 |
| Tables in `public` | `databasechangelog`, `databasechangeloglock` | same | same |
| Roles `iso_*` / schemas `iso_*` | 0 / 0 | 0 / 0 | 0 / 0 |

`diff` of the snapshots: identical both times. No `db:reset` restoration was needed. The append-only fixture
`probe_event` is cleaned by the `db:reset` in the suite and global teardown (same mechanism as ADMIN).

### Three databases at once (task 10.5)

`docker ps` showed `job005-admin-db-1` on 55432, `004-...-maestra-db-1` on 55433 and `004-...-tadmin-db-1` on 55434,
with their poolers on 56432, 56433 and 56434. A login as each application role returned
`55432 -> cc_admin as admin_app_tenant, 16.16`, `55433 -> cc_maestra as maestra_app, 16.16`,
`55434 -> cc_tenant_admin as tadmin_app, 16.16`. The ADMIN and TENANT_ADMIN stacks belonged to other jobs and were
only read; they were not stopped.

### PoC-2 local run (task 10.4)

Recorded in `reports/poc-2-local-2026-12-02.json` (committed in `508ced5`): unit `CC_SUIT_MAESTRA`, table
`probe_item`, PostgreSQL 16.16, PgBouncer 1.26.1 transaction mode `default_pool_size` 4, 200 requests
(100 per tenant) over 20 workers and pool max 10, zero foreign rows in the direct and the PgBouncer run, both
canaries detected, `Managed proxy: NOT TESTED`.

## Cleanup Actions

- `docker compose --profile pooler --profile migrate down -v` executed for the MAESTRA project: 0 containers and 0 volumes left
  (`docker ps -a` and `docker volume ls` show nothing with `maestra`). The temporary clone in `/tmp` was deleted.

## Step 12 / 13

N/A: no HTTP endpoint and no user interface (see the ADMIN report).

## Spec scenario to test mapping, MAESTRA parts

| Scenario | Test or check |
|---|---|
| Identical copies (MAESTRA) | `bash scripts/check-shared-drift.sh <ADMIN>` exit 0; `verify` step; `tests/shared/check-shared-drift.test.ts` |
| Backend scaffold present (MAESTRA) | `tests/scaffold/scripts.test.ts` (scripts, package name, author, ports, env); `tests/scaffold/claude-md.test.ts` |
| Role attributes in MAESTRA | `tests/db/roles.db.test.ts` (`maestra_migrator`, `maestra_app`: LOGIN, no super, no bypass; 42501 on CREATE TABLE) |
| Both repositories at once (55432, 55433) | manual `psql` check above |
| Optional pooler profile (MAESTRA) | `tests/db/pooler.db.test.ts` (56433) |
| All shared-logic scenarios | same shared tests as ADMIN, run in this repo (`tests/shared/**`, harness self-tests) |

## Deviations and assumptions

1. Compose project name `004-pos-platform-dev-environment-maestra` instead of the bare job id, so it does not collide with the parallel TENANT_ADMIN builder.
2. `package-lock.json` is ignored by the user's global gitignore (`~/.gitignore_global`); it was added with `git add -f`, as in ADMIN.
3. `appRoles` in `test-support/local-database.ts` has only `tenant` (`maestra_app`); there is no platform-scoped role in MAESTRA (design D5). The fixture tables `probe_item`, `probe_tenant`, `probe_event` have no platform policy or grant.
4. `db/templates/tenant-table.sql`, `docs/onboarding-new-unit.md` (the POS note) are copied unchanged from ADMIN.
5. Group 11 and 14 items of tasks.md are shared by three repos and are not ticked by this builder (TENANT_ADMIN part pending). 10.6 to 10.11 belong to the other builder.
6. The existing `tests/shared` and `tests/support` copies keep the `GIT_*` environment stripping (`tests/support/isolated-env.ts`); `tests/shared/hooks.test.ts` passed inside the real pre-commit hook without touching the primary checkout (`core.bare` still `false`, primary `status` clean).

## Incident

While stopping a stuck `npm run verify` I ran `pkill -f jest`, which may also have terminated Jest processes of the parallel jobs (ADMIN job005 and TENANT_ADMIN). I did not touch their containers. If a parallel run failed with a killed Jest process around that time, re-run it.
