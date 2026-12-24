# Step 11 Report, CC_SUIT_TENANT_ADMIN part (factory job 004, part B)

- Date: 2026-12-02
- Change: pos-platform-dev-environment
- Agent: cc-tenant-admin-agent
- Scope: `CC_SUIT_TENANT_ADMIN` backend only. The ADMIN section is in
  `2026-12-02-step-11-unit-test-and-db-verification.md`; MAESTRA has its own part B file. The
  Angular console is out of scope (OQ-E9).
- Worktree: `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/004-pos-platform-dev-environment/CC_SUIT_TENANT_ADMIN`, branch `factory/004-pos-platform-dev-environment` (base `main` at `ce32c6f`)
- Environment: macOS, Docker 27 / Compose v2, Node 22.22.3, `COMPOSE_PROJECT_NAME=004-pos-platform-dev-environment-tadmin`

## What was built

Shared files copied byte-for-byte from `CC_SUIT_ADMIN` (design D1) and per-repo files written:
roles `tadmin_migrator` and `tadmin_app` (no platform role: this unit has none), database
`cc_tenant_admin`, PostgreSQL on 55434, PgBouncer profile on 56434, `CLAUDE.md` (owns the store
registry, publishes K3, no Angular project, vendor staff do not create stores, store ids immutable),
`docs/dev-environment.md`, `docs/onboarding-new-unit.md`, fixtures `probe_item`, `probe_tenant`
(tenant column `id`) and `probe_event` (append-only) in `db/changelog/test-seed/`, registry
`tests/isolation/tenant-admin-registry.ts`, `tests/scaffold/no-angular.test.ts`.

## Commands executed and results

| Command | Result |
|---|---|
| `bash scripts/check-shared-drift.sh ../CC_SUIT_ADMIN` (task 10.7) | `identical to ../CC_SUIT_ADMIN`, exit 0 |
| `npx jest --selectProjects unit` before the per-repo files (red) | 3 failed (the three new CLAUDE.md tests), 169 passed |
| `npm run db:up`, `npm run db:migrate` | healthy; `Run: 1` (0001-baseline) |
| `npm run test:isolation` (targeted) | 5 suites, **51 passed, 0 failed, 0 skipped**, 37 s |
| `POC2_RECORD=1 npm run test:isolation` | same 51 passed; wrote `reports/poc-2-local-2026-12-02.json` (unit CC_SUIT_TENANT_ADMIN) |
| `npm run verify` (full) | node major ok, typecheck 0, lint 0, `check-secrets: ok`, `check-changelog: ok`, drift identical to `../CC_SUIT_ADMIN` and `../CC_SUIT_MAESTRA`; unit 21 suites **172 passed**; db 9 suites **66 passed**; 0 failed, 0 skipped; real 3 min 43 s |
| `npm run test:db` with the database stopped | exit 1: `The local database is not reachable on localhost:55434 (ECONNREFUSED). Start it with: npm run db:up` |
| `npm run verify` under Node 18.16.0 | `Node.js major 22 is required (found 18). Run "nvm use" in the repository root and retry.` |
| Clean clone: `git clone`, `npm ci`, `git config core.hooksPath`, `db:up`, `db:migrate`, `verify`, `db:down` (task 14.1) | `.githooks`; `Run: 1`; unit 172 passed, db 66 passed; 3 min 20 s. Sibling repos were not next to the clone, so the drift check only warned |

Flaky tests: none seen. The unit count is 172 (ADMIN has 166): +3 CLAUDE.md tests, +3 no-angular
tests. The db count is 66 (ADMIN 69): the platform role tests are not applicable here.

## TDD notes

- Red phase was run for the unit project only (3 failing CLAUDE.md tests). The database tests
  (roles, ports, pooler, isolation) were written before the per-repo files but their red run was not
  executed separately: the first run happened after the files existed.
- `tests/scaffold/no-angular.test.ts` (task 10.9) passed on its first run because the copied
  scaffold never contained an Angular file. It guards against a later addition.

## Multiple databases (task 10.11)

At the same time: TENANT_ADMIN (this job, 55434, 56434), MAESTRA (other builder, 55433, 56433) and
ADMIN (container `job005-admin-db-1`, not started by this job, 55432, 56432). `pg_isready` on
127.0.0.1 answered `accepting connections` on 55432, 55433 and 55434, and `select current_database()`
returned `cc_admin`, `cc_maestra` and `cc_tenant_admin` respectively.

## Database verification (task 11.1, 11.4)

| Indicator | Before tests | After `test:isolation` | After `verify` |
|---|---|---|---|
| Docker volume | `004-pos-platform-dev-environment-tadmin_db-data` | same | same |
| `databasechangelog` rows | 1 | 1 | 1 |
| Tables in `public` | `databasechangelog`, `databasechangeloglock` | same | same |
| `iso_*` roles / schemas | 0 / 0 | 0 / 0 | 0 / 0 |

Post-test state equals the baseline; no manual restore was needed. End state:
`docker compose --profile pooler --profile migrate down -v` run for both the worktree project and
the clean-clone project; no container or volume of this job remains.

## Step 12 and 13

N/A: no HTTP endpoint and no user interface in this change (the `psql` checks above are the
agent-executed database verification).

## Scenario to test mapping, TENANT_ADMIN items (task 9.2)

| Scenario | Test or check |
|---|---|
| Backend scaffold present (TENANT_ADMIN) | `npm run verify` green; `tests/scaffold/claude-md.test.ts` (store registry and K3 statement) |
| No Angular project | `tests/scaffold/no-angular.test.ts` (no `angular.json` anywhere, no `@angular/*` dependency) |
| Identical copies | `scripts/check-shared-drift.sh ../CC_SUIT_ADMIN` exit 0 and inside `verify` |
| Both repositories at once (55432, 55433, 55434) | section above |
| Role attributes in TENANT_ADMIN | `tests/db/roles.db.test.ts` (both roles LOGIN, no super, no bypass; only `tadmin_migrator` owns `public`; `tadmin_app` refused `CREATE TABLE` with 42501) |
| Optional pooler profile on 56434 | `tests/db/pooler.db.test.ts` |
| Every other scenario of the shared scripts and harness | the shared tests copied unchanged (`tests/shared/**`, `test-support/tenant-isolation/__tests__/**`), as mapped in the ADMIN report |

## Deviations and assumptions

1. `package-lock.json` is ignored by the global gitignore of this workstation; it is force-added
   (`git add -f`), as in ADMIN. Its package name was changed to `cc-suit-tenant-admin`.
2. One application role only (`tadmin_app`), per design D5. The harness registration has a single
   tenant-scoped role per table; no platform policy exists in the fixtures.
3. The fixture set mirrors ADMIN (`probe_item`, `probe_tenant`, `probe_event`) to keep the shared
   self-tests and the append-only path exercised here.
4. `docs/onboarding-new-unit.md` is the ADMIN note unchanged in substance (it is about the POS unit).
5. Commits ran with `git -c core.hooksPath=.githooks commit` (linked worktree, see ADMIN deviation 4);
   the pre-commit hook takes more than 2 minutes with a cold machine, so commits were run in the background.
6. Group 11 and 14 checkboxes are not ticked here because they span the three repositories; the
   orchestrator ticks them after merging the three parts. Task 14.3 (OQ-E2, OQ-E7) has the same
   answers as the ADMIN report; nothing new was found in this repository.
7. Git safety: no `GIT_*` variable leak. `tests/support/isolated-env.ts` and `tests/shared/hooks.test.ts`
   are copied with the fix; after the commits `core.bare` of the primary checkout is `false` and its
   status is clean.
