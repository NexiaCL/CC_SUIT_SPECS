# Step 11 Report - Unit Tests and Database Verification

- Date: 2026-12-02
- Change: pos-platform-dev-environment
- Agent: cc-admin-agent (factory job 004-pos-platform-dev-environment, part A)
- Scope of this report: **CC_SUIT_ADMIN only**. The sections for `CC_SUIT_MAESTRA` and
  `CC_SUIT_TENANT_ADMIN` are added by part B (group 10). Group 11 is therefore not ticked yet.
- Worktree: `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/004-pos-platform-dev-environment/CC_SUIT_ADMIN`,
  branch `factory/004-pos-platform-dev-environment` (base `main` at `4f53e7d`)
- Environment: macOS, Docker 27 / Compose v2, Node 22.22.3, `COMPOSE_PROJECT_NAME=004-pos-platform-dev-environment`

## Commands Executed

- `npm run db:up` (PostgreSQL 16.16 on 55432, PgBouncer 1.26.1 on 56432, healthchecks awaited)
- `npm run db:migrate`
- `npm run test:isolation` (targeted)
- `npm run verify` (full)
- `npm run db:down`, then `npm run test:unit` and `npm run test:db` with the database stopped
- `PATH=<node 18.16.0> npm run verify` (wrong Node major)
- `sh .githooks/pre-push` with the database stopped
- `POC2_RECORD=1 npm run test:isolation` (first recorded PoC-2 result)
- Clean clone check (task 14.1): `git clone`, `npm ci`, `npm run db:up`, `npm run db:migrate`, `npm run verify`, `npm run db:down`
- `docker compose --profile pooler --profile migrate down -v`

## Results Summary

### Targeted tests (`npm run test:isolation`, CC_SUIT_ADMIN)

| Suite | Result |
|---|---|
| `tests/isolation/admin-harness.isolation.test.ts` | PASS |
| `tests/isolation/poc-2.isolation.test.ts` | PASS |
| `test-support/tenant-isolation/__tests__/audits.isolation.test.ts` | PASS |
| `test-support/tenant-isolation/__tests__/probes.isolation.test.ts` | PASS |
| `test-support/tenant-isolation/__tests__/seeding.isolation.test.ts` | PASS |

Totals: 5 suites, **52 passed, 0 failed, 0 skipped**, runtime 35.1 s.

### Full suite (`npm run verify`, CC_SUIT_ADMIN)

| Step | Result |
|---|---|
| Node major check | ok (22.22.3) |
| typecheck, lint | 0 diagnostics, 0 problems |
| check:secrets | `check-secrets: ok` |
| check:changelog | `check-changelog: ok` |
| check-shared-drift | own manifest ok; `../CC_SUIT_MAESTRA` and `../CC_SUIT_TENANT_ADMIN` not found next to the worktree: warning, exit 0 (expected until part B) |
| test:unit | 20 suites, **166 passed**, 0 failed, 0 skipped |
| test:db | 9 suites, **69 passed**, 0 failed, 0 skipped |

Runtime: 1 min 58 s (final run after the zod upgrade: 4 min 34 s, same totals; the machine was
running parallel factory jobs). Clean clone run: 2 min 3 s, same totals.

Flaky behaviour: none in the final runs. One earlier failure mode was found and fixed: running
the `db` project with parallel Jest workers gives `tuple concurrently updated` on concurrent
`GRANT ... ON DATABASE` of the harness sandbox roles. The npm scripts always pass `--runInBand`,
and `docs/dev-environment.md` states it.

### Database-down and wrong-Node checks

| Check | Result |
|---|---|
| `npm run test:unit` with the database stopped | 166 passed |
| `npm run test:db` with the database stopped | exit 1: `The local database is not reachable on localhost:55432 (ECONNREFUSED). Start it with: npm run db:up` |
| `sh .githooks/pre-push` with the database stopped | exit 1 with the same message |
| `npm run verify` under Node 18.16.0 | exit 1 before any other step: `Node.js major 22 is required (found 18). Run "nvm use" in the repository root and retry.` |

## Database Verification

Indicators, read with `psql` as the bootstrap superuser inside the `db` container (the agent-executed
manual verification for the database, see task 12.1):

| Indicator | Before tests | After `test:isolation` | After `verify` |
|---|---|---|---|
| Docker volumes | `004-pos-platform-dev-environment_db-data` | same | same |
| `databasechangelog` rows | 1 (`0001-baseline`) | 1 (`0001-baseline`) | 1 |
| Tables in `public` | `databasechangelog`, `databasechangeloglock` | same | same |
| Throwaway roles `iso_*` | 0 | 0 | 0 |
| Throwaway schemas `iso_*` | 0 | 0 | 0 |

`diff` of the before and after snapshots: identical for both runs.

## Cleanup Actions

- The harness removes its seeded rows (counts per tenant verified 0) and drops its throwaway
  schemas and roles.
- The append-only fixture `probe_event` is never deleted; the isolation suite teardown runs
  `db:reset`, and the `db` project global teardown runs `db:reset` whenever `test-seed` fixtures
  were applied. This is why the post-test state equals the baseline.
- Restoration needed once: 11 `iso_*` roles were left by an aborted parallel run during
  development (a sandbox that failed halfway). They were dropped with `DROP OWNED BY` / `DROP ROLE`,
  and `createSandbox` now drops what it created when its setup fails (commit `aab63f5`).
- End state: `docker compose --profile pooler --profile migrate down -v` executed; 0 containers and
  0 volumes for the project name `004-pos-platform-dev-environment`.

## Step 12 — Manual endpoint testing with curl

N/A: this change creates no HTTP endpoint. The `psql` checks above are the agent-executed manual
verification for the database.

## Step 13 — E2E testing with Playwright

N/A: this change has no user interface.

## Spec scenario to test mapping (task 9.2), CC_SUIT_ADMIN

Paths are relative to the `CC_SUIT_ADMIN` repository.

### repo-scaffold

| Scenario | Test or check |
|---|---|
| Fresh scaffold type-checks | `npm run typecheck` in `verify` and in the clean clone run |
| Implicit any is rejected | `tests/scaffold/strictness.test.ts` |
| Unchecked index access is rejected | `tests/scaffold/strictness.test.ts` |
| Wrong Node major stops verification | `tests/shared/check-node-major.test.ts`; manual run under Node 18.16.0 |
| Scripts exist | `tests/scaffold/scripts.test.ts` |
| Unit tests need no database | manual `npm run test:unit` with the database stopped (166 passed) |
| Database tests fail, not skip, when the database is down | `tests/scaffold/db-guard.test.ts`; manual `npm run test:db` |
| Lint rejects a direct driver import | `tests/shared/lint-boundaries.test.ts` |
| Lint rejects a session-level tenant setting | `tests/shared/lint-boundaries.test.ts`, `tests/shared/session-setting-guard.test.ts`, `src/db/tenant-transaction.test.ts` |
| Valid messages accepted / Invalid message rejected / Header too long / Git-generated messages pass | `tests/shared/check-commit-msg.test.ts` |
| Failing unit test blocks the commit | `tests/shared/hooks.test.ts` |
| Hooks are installed by prepare | `tests/shared/hooks.test.ts`; clean clone: `git config core.hooksPath` printed `.githooks` after `npm ci` |
| Push is blocked when the database is down | `tests/shared/hooks.test.ts` (pre-push runs verify and blocks); manual `sh .githooks/pre-push` |
| Valid environment / Missing required variable / Invalid pool size / Secret value never in the error | `src/config/load-config.test.ts` |
| Clean tree passes / AWS access key / Private key header / Parent-relative path | `tests/shared/check-secrets.test.ts`; `npm run check:secrets` on the repository |
| CLAUDE.md required sections / key rules | `tests/scaffold/claude-md.test.ts` |
| Identical copies (MAESTRA, TENANT_ADMIN) | part B; logic covered by `tests/shared/check-shared-drift.test.ts` |
| Modified copy / Sibling absent | `tests/shared/check-shared-drift.test.ts` |
| Onboarding note content | `tests/scaffold/claude-md.test.ts` (describe `docs/onboarding-new-unit.md`) |
| No files created in the POS repository | checked: `CC_SUIT_POS` holds only `.gitignore`, `README.md` (and `.DS_Store`), clean status |
| Backend scaffold present / No Angular project (TENANT_ADMIN) | part B |

### local-database-and-migrations

| Scenario | Test or check |
|---|---|
| Database becomes healthy | `npm run db:up` (`--wait` on the `pg_isready` healthcheck); `tests/db/roles.db.test.ts` (reachable on 55432, server 16.x) |
| Both repositories at once (55432, 55433, 55434) | part B (tasks 10.5, 10.11) |
| Optional pooler profile | `tests/db/pooler.db.test.ts` (`SHOW CONFIG`: transaction, 4; listening on 56432) |
| Role attributes in ADMIN | `tests/db/roles.db.test.ts` |
| Role attributes in MAESTRA / TENANT_ADMIN | part B |
| Application role cannot create objects | `tests/db/roles.db.test.ts` (42501) |
| Gapless numbering / Duplicate number / Id must match the file / Rollback is mandatory / Destructive change needs the contract label / Compliant changelog | `tests/shared/check-changelog.test.ts` |
| Second run applies nothing / Application role refused / Seeds are not loaded by default | `tests/db/migrations.db.test.ts` |
| Reset empties data | `tests/db/migrations.db.test.ts` |
| Template output passes the harness / Template without FORCE fails the harness | `tests/isolation/admin-harness.isolation.test.ts` (instantiates `db/templates/tenant-table.sql`), `test-support/tenant-isolation/__tests__/template.test.ts` |

### tenant-isolation-harness

| Scenario | Test |
|---|---|
| A new table gets every probe | `__tests__/registration.test.ts`, `__tests__/probes.isolation.test.ts`, `tests/isolation/admin-harness.isolation.test.ts` |
| Tenant catalogue keyed by id | `__tests__/registration.test.ts`, `__tests__/probes.isolation.test.ts` (`pr_tenant`); ADMIN fixture `probe_tenant` |
| Platform-scoped role sees all seeded rows | `__tests__/audits.isolation.test.ts`, `tests/isolation/admin-harness.isolation.test.ts` |
| Platform scope cannot hide a missing policy | `__tests__/audits.isolation.test.ts` |
| Tenant-scoped default | `__tests__/registration.test.ts` |
| Compliant roles / Bypass role / Owner / Inherited privilege | `__tests__/audits.isolation.test.ts`; ADMIN roles and migrator-as-app in `tests/isolation/admin-harness.isolation.test.ts` |
| Forced RLS missing / Policy missing for a role / Unclassified table / Allowlisted platform table / Liquibase tables ignored | `__tests__/audits.isolation.test.ts`; migrated schema in `tests/isolation/admin-harness.isolation.test.ts` |
| Each tenant sees its own rows / Forced policy binds the owner / Cleanup | `__tests__/seeding.isolation.test.ts`, `tests/isolation/admin-harness.isolation.test.ts` |
| Append-only seeded and probed / Reset after the run / Non-append-only cleanup verified | `__tests__/seeding.isolation.test.ts`; ADMIN fixture `probe_event` with reset teardown |
| Read by filter / by primary key / Update and delete / Insert for the other tenant / Move a row | `__tests__/probes.isolation.test.ts` |
| No value / Empty value / Unknown tenant / Malformed value | `__tests__/probes.isolation.test.ts` |
| Value does not survive the transaction | `src/db/tenant-transaction.db.test.ts` |
| No leak in the direct run / No leak through PgBouncer / Reuse actually happened / Run is skipped silently never | `tests/isolation/poc-2.isolation.test.ts`; `__tests__/concurrent-run.test.ts`, `__tests__/pooler-and-report.test.ts` |
| Missed reset detected / Canary expects the failure / Bypass canary | `tests/isolation/poc-2.isolation.test.ts`, `__tests__/concurrent-run.test.ts`, `__tests__/probes.isolation.test.ts` |
| Result file content / Managed proxy is not claimed / Unverified pooler statements stay tagged | `__tests__/pooler-and-report.test.ts`, `tests/isolation/poc-2-report.test.ts`, `reports/poc-2-local-2026-12-02.json` |

## Test review (task 9.1)

- Every test name states its input and expected result; the shared fixtures are built inside each
  test file (`beforeAll`), so no test file depends on another file or on the run order.
- Unit tests use no database. Two unit tests open loopback sockets only (`pooler-and-report.test.ts`
  listens on `127.0.0.1:0`; `db-guard.test.ts` connects to closed port 9). No external network.
- Wall clock: `concurrent-run.test.ts` uses a 1 ms timer to interleave fake requests (assertions do
  not depend on timing); the PoC-2 test uses the date only for the result file name.
- One intentional coupling inside `poc-2.isolation.test.ts`: the canary tests set the
  `leak_detected` and `bypass_detected` values written to the result file in `afterAll`. If a
  canary test does not run, the written verdict is `FAIL`; test outcomes do not depend on it.

## Documentation check (task 14.1, CC_SUIT_ADMIN)

The clean clone run used exactly the commands of `docs/dev-environment.md` ("From clone to green"):
`npm ci` (prepare set `core.hooksPath=.githooks`), `npm run db:up`, `npm run db:migrate` (`Run: 1`),
`npm run verify` (166 + 69 passed), `npm run db:down`. MAESTRA and TENANT_ADMIN: part B.

## Open question answers found in implementation (task 14.3, not yet written into design.md)

- **OQ-E2** pinned versions: Node 22.22.3 (`.nvmrc`, engines `>=22 <23`), `postgres:16.16-alpine`,
  `liquibase/liquibase:4.29.2` (PostgreSQL JDBC driver bundled), `edoburu/pgbouncer:v1.26.1-p0`
  (PgBouncer 1.26.1; the Bitnami image tag was not available). The AWS engine version is still open.
- **OQ-E7** (serverless pool lifecycle): not answered by this change. The PoC-2 local run used one
  `pg.Pool` with `max` 10 per process. The defaults stay provisional until a unit change fixes the
  deployment shape.

## Deviations from the artifacts and assumptions (for the orchestrator)

1. `npm run db:up` starts PostgreSQL **and** the `pooler` profile, because `verify` includes the
   PgBouncer run, which must fail (not skip) when PgBouncer is down. The pooler stays a Compose profile.
2. Test fixtures live in `db/changelog/test-seed/NNNN-slug.sql` (own numbering, context `test-seed`
   enforced by `check:changelog`), included after `changes/` by the root changelog. This keeps the
   unit's schema numbering free of fixtures. Default contexts are `schema,reference-data`
   (Liquibase does not accept `!test-seed` as a runtime filter).
3. `tests/` may not import `pg` either (the lint rule allows only `src/db/` and `test-support/`), so
   test connection helpers live in `test-support/database/`.
4. `npm run prepare` does not set `core.hooksPath` inside a linked git worktree, because that
   setting is shared with the primary checkout; it prints a hint (`git -c core.hooksPath=.githooks`
   or `FORCE_HOOKS_INSTALL=1`). In a normal clone it sets `.githooks` (tested). Commits in this
   worktree ran through the hooks with `git -c core.hooksPath=.githooks commit`.
5. The shared self-tests (`test-support/tenant-isolation/__tests__/`) use the bootstrap superuser to
   create throwaway roles and schemas. They rely on a per-repository `test-support/local-database.ts`
   with a fixed shape and on `db/templates/tenant-table.sql`; both are documented in
   `docs/onboarding-new-unit.md` for part B.
6. The coverage audit also requires a policy for the owner (migrator) role, as the template does;
   a `PUBLIC` policy counts as covering every role.
7. The write probes check the table privilege first; a role without the privilege passes with "no
   privilege", and a role with it must be rejected by row-level security (message checked), so a
   schema-level permission error cannot pass as isolation.
8. zod was upgraded from 3.25.76 to 4.6.7 to clear a high-severity `npm audit` advisory
   (`npm audit`: 0 vulnerabilities).

## Incident during development (resolved)

The first version of `tests/shared/hooks.test.ts` ran `git` in throwaway fixture repositories
without clearing the `GIT_DIR` and `GIT_INDEX_FILE` variables that a running git hook exports. When
it ran from inside the real `pre-commit` hook, those `git` calls acted on the real repository:
`core.bare=true` and a temporary `origin` remote were written to the shared config of the
`CC_SUIT_ADMIN` primary checkout, three fixture commits moved `main`, a fixture worktree and branch
`other` were added, and one push went to a temporary local bare repository. Everything was
restored by hand to the recorded prior state: `core.bare=false`, the remote removed, `main` back
to `4f53e7d` (checked in the reflog), the fixture worktree pruned and the branch `other` deleted,
the worktree HEAD back on `factory/004-pos-platform-dev-environment`. The primary checkout status
is clean. The tests now strip every `GIT_*` variable (`tests/support/isolated-env.ts`), and a
regression test proves an inherited `GIT_DIR` is not touched. Nothing was pushed to any real remote.
The orphaned fixture commits are unreferenced objects that a later `git gc` removes.
