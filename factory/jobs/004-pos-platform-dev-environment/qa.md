VERDICT: CHANGES

Job 004-pos-platform-dev-environment. All executable evidence is green. The verdict is CHANGES only because `tasks.md` still has unticked tasks and three scenarios have only manual evidence (see "Fixes required").

Environment: Node 22.22.3 (`PATH=/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin`), Docker 27, `COMPOSE_PROJECT_NAME` `qa004m`, `qa004t`, `qa004mut`. All QA containers and volumes were removed with `docker compose down -v`. Only job 005's `qa005-admin-*` containers remain, which are not mine.
Worktrees: `.factory-worktrees/004-pos-platform-dev-environment/{CC_SUIT_MAESTRA,CC_SUIT_TENANT_ADMIN}`. ADMIN was cloned into `/tmp/qa004/admin` from the primary checkout (read only).

## Criteria (scenario to test)

M = CC_SUIT_MAESTRA, T = CC_SUIT_TENANT_ADMIN, A = CC_SUIT_ADMIN. Every test file listed exists under the same path in all three repos unless noted. Every test below ran green in M and T through `npm run verify`. A ran only its non-database steps (see "ADMIN").

### local-database-and-migrations
| # | Scenario | Verdict | Evidence |
|---|---|---|---|
| 1 | Database becomes healthy | PASS (manual timing) | `npm run db:up` took 12.4 s real time in M, `--wait` returned healthy, exit 0. No automated test: the timing is a manual measure. |
| 2 | Both repositories at once | PASS for M+T, ADMIN not run | M and T `db:up` in parallel, exit 0 each. `pg_isready` accepted 55433, 55434, 56433, 56434. 55432 accepted connections, but it belongs to job 005's ADMIN container, not my run. Ports asserted by `tests/scaffold/scripts.test.ts` "compose.yaml maps PostgreSQL to 55433 and PgBouncer to 56433". |
| 3 | Optional pooler profile | PASS | `tests/db/pooler.db.test.ts` "listens on 5643x in pool_mode=transaction with default_pool_size=4" and "forwards an application role connection". |
| 4 | Role attributes in ADMIN | PASS (recorded) | `tests/db/roles.db.test.ts` in A; recorded in `reports/2026-12-02-step-11-unit-test-and-db-verification.md` (test:db 69 passed). Not re-run (port 55432 taken by job 005). |
| 5 | Role attributes in MAESTRA | PASS | `tests/db/roles.db.test.ts` "uses the maestra role names", `it.each(APPLICATION_AND_MIGRATOR_ROLES)`. |
| 6 | Role attributes in TENANT_ADMIN | PASS | same file in T. |
| 7 | Application role cannot create objects | PASS | `roles.db.test.ts` "rejects CREATE TABLE by maestra_app with SQLSTATE 42501", "lets only ..._migrator own the schema public". |
| 8 | Gapless numbering | PASS | `tests/shared/check-changelog.test.ts` "exits 1 naming the missing number 0002 ...". |
| 9 | Duplicate number | PASS | same file "two files start with 0002-". |
| 10 | Id must match the file | PASS | same file "changeset id does not match it". |
| 11 | Rollback is mandatory | PASS | same file "no rollback", "--rollback empty with a reason". |
| 12 | Destructive change needs the contract label | PASS | same file "DROP COLUMN without the contract label", "DROP TABLE ... no expand comment". |
| 13 | Compliant changelog | PASS | same file "compliant baseline is the only file"; `check-changelog: ok` in `verify`. |
| 14 | Second run applies nothing | PASS | `tests/db/migrations.db.test.ts` "applies 0 changesets on the second run". |
| 15 | Application role refused | PASS | same file "fails with a permission error as maestra_app and leaves the schema unchanged". |
| 16 | Seeds are not loaded by default | PASS | same file "does not apply test-seed changesets with the default contexts". |
| 17 | Reset empties data | PASS | same file "db:reset removes a fixture table holding 3 rows and re-applies the full changelog". |
| 18 | Template output passes the harness | PASS | `tests/isolation/*-harness.isolation.test.ts` "template instantiated for probe_item passes the coverage audit and every probe"; `__tests__/template.test.ts`. |
| 19 | Template without FORCE fails the harness | PASS | same file "template variant without FORCE fails the coverage audit naming the table". Mutation check below. |

### repo-scaffold
| # | Scenario | Verdict | Evidence |
|---|---|---|---|
| 20 | Fresh scaffold type-checks | PASS | `npm run typecheck` exit 0 in M, T and A clone. |
| 21 | Implicit any is rejected | PASS | `tests/scaffold/strictness.test.ts` "rejects an implicit any parameter with TS7006". |
| 22 | Unchecked index access is rejected | PASS | same file "rejects unchecked index access". |
| 23 | Wrong Node major stops verification | PASS | `tests/shared/check-node-major.test.ts`. Run for real under Node 18.16.0: `npm run verify` in M, T and A clone prints `Node.js major 22 is required (found 18). Run "nvm use" ...` and stops before typecheck. |
| 24 | Scripts exist | PASS | `tests/scaffold/scripts.test.ts` `it.each(REQUIRED_SCRIPT_NAMES)`. |
| 25 | Unit tests need no database | PASS | First `verify` run with the database down: `test:unit` 20 suites, 173 passed (M). Network was not disabled (the unit tests do not use it). |
| 26 | Database tests fail, not skip, when the database is down | PASS | `tests/scaffold/db-guard.test.ts`. Real run with the database down: `Jest: Got error running globalSetup ... The local database is not reachable on localhost:55433 (ECONNREFUSED). Start it with: npm run db:up`, exit 1. |
| 27 | Lint rejects a direct driver import | PASS | `tests/shared/lint-boundaries.test.ts` "rejects a direct pg import under src/handlers", "allows the pg import under src/db". |
| 28 | Lint rejects a session-level tenant setting | PASS | same file "rejects a session-level set_config ...", "rejects a SET statement"; `session-setting-guard.test.ts`. |
| 29 | Valid messages accepted | PASS | `tests/shared/check-commit-msg.test.ts` "accepts a valid header followed by a body". |
| 30 | Invalid message rejected | PASS | same file "rejects Added stuff and prints the accepted format". |
| 31 | Header too long | PASS | same file 101 chars rejected, 100 accepted. |
| 32 | Git-generated messages pass | PASS | same file `Merge branch ...`, `Revert "..."`. |
| 33 | Failing unit test blocks the commit | PASS | `tests/shared/hooks.test.ts` "refuses a commit that stages a failing unit test and names the failing test". Runs in a temp fixture repo. |
| 34 | Hooks are installed by prepare | PASS | `hooks.test.ts` "npm run prepare sets core.hooksPath to .githooks", "ships executable hook files". |
| 35 | Push is blocked when the database is down | PASS (composition) | No end-to-end test existed. I added `tests/scaffold/pre-push-database-down.test.ts` in M and T (commits below): the pre-push hook is `exec npm run --silent verify`, `verify` includes `test:db`, and `db-guard.test.ts` proves `test:db` fails with the `db:up` message. Real run: `verify` with the database down exits 1 at `test:db`. Mutation (removing `test:db` from `verify`) makes the new test fail. |
| 36 | Valid environment | PASS | `src/config/load-config.test.ts` "returns the typed values with db.poolMax 10", "loads the values of .env.example". |
| 37 | Missing required variable | PASS | same file "throws an error naming DB_HOST when it is missing". |
| 38 | Invalid pool size | PASS | same file `it.each(['0','abc'])`. |
| 39 | Secret value never in the error | PASS | same file "never includes a secret value in the error message". |
| 40 | Clean tree passes | PASS | `tests/shared/check-secrets.test.ts` "exits 0 on a clean tree"; `check-secrets: ok` in M, T, A. |
| 41 | AWS access key shape detected | PASS | same file "detects the AWS access key shape, prints file and line but not the value". |
| 42 | Private key header detected | PASS | same file "detects a private key header". |
| 43 | Parent-relative path in configuration | PASS | same file "detects a parent-relative path in a configuration file". |
| 44 | Required sections present | PASS | `tests/scaffold/claude-md.test.ts` `it.each(REQUIRED_HEADINGS)`. |
| 45 | Key rules stated | PASS | same file "never connect as the owner role", "schema changes only through Liquibase", "tenant value from the token". |
| 46 | Identical copies | PASS | `tests/shared/check-shared-drift.test.ts` "exits 0 for identical copies". Real run: see "Drift check". |
| 47 | Identical copies in the tenant administration repository | PASS | Real run of T against A and M: identical (see below). |
| 48 | Modified copy | PASS | `check-shared-drift.test.ts` "exits 1 and lists the file when one shared file differs". |
| 49 | Sibling absent | PASS | same file "exits 0 with a warning when the sibling path does not exist". Real run in the A clone: three warnings, exit 0. |
| 50 | Note content | PASS | `claude-md.test.ts` "states the roles, the commands and the differences of the POS unit" (docs/onboarding-new-unit.md). |
| 51 | No files created in the POS repository | PASS (manual) | `ls CC_SUIT_POS` shows only `README.md`; `git status` clean; one commit (`514eefb chore: initial repository scaffold`). Cross-repo state, so not an in-repo test. |
| 52 | Backend scaffold present (TENANT_ADMIN) | PASS | `npm run verify` exit 0 in T (unit 172 passed, db 66 passed). `CLAUDE.md` line 9: "This unit owns the store registry and publishes the K3 store events". |
| 53 | No Angular project | PASS | `tests/scaffold/no-angular.test.ts` in T; `angular.json` absent. |

### tenant-isolation-harness
| # | Scenario | Verdict | Evidence |
|---|---|---|---|
| 54 | A new table gets every probe | PASS | `__tests__/registration.test.ts` "plans every tenant probe once per (table, role) pair"; `probes.isolation.test.ts` "executes each probe once per (table, role) pair". |
| 55 | Tenant catalogue keyed by id | PASS | `registration.test.ts` and `probes.isolation.test.ts` "treats the row whose id equals the context tenant as the only visible row". |
| 56 | Platform-scoped role sees all seeded rows | PASS | `audits.isolation.test.ts` "passes the platform probe with an explicit platform policy: 8 rows". |
| 57 | Platform scope cannot hide a missing policy | PASS | same file "platform scope cannot hide a missing policy". |
| 58 | Tenant-scoped default | PASS | `registration.test.ts` "defaults the tenant column to tenant_id, the primary key to id and the scope to tenant". |
| 59 | Compliant roles | PASS | `audits.isolation.test.ts` "passes for a compliant application role". |
| 60 | Bypass role detected | PASS | same file "fails naming the role and the attribute BYPASSRLS". |
| 61 | Owner detected | PASS | same file "migrator registered as an application role owns a registered table"; harness test "role audit fails when the migrator is registered". |
| 62 | Inherited privilege detected | PASS | same file "fails naming both roles when an application role inherits from a bypass role". |
| 63 | Forced RLS missing | PASS | same file "fails naming the table and relforcerowsecurity = false". Mutation below. |
| 64 | Policy missing for a role | PASS | same file "policies exist for role X only". |
| 65 | Unclassified table | PASS | same file "UNCLASSIFIED_TABLE". |
| 66 | Allowlisted platform table | PASS | same file "passes for an allowlisted platform table with a written reason". |
| 67 | Liquibase bookkeeping tables ignored | PASS | same file "excludes databasechangelog and databasechangeloglock". |
| 68 | Each tenant sees its own rows only | PASS | `seeding.isolation.test.ts` "seeds A with 3 rows and B with 5 rows ... each tenant sees its own rows only". |
| 69 | Forced policy binds the owner too | PASS | harness test "application role sees 3 rows ... the owner sees 0 without a value". |
| 70 | Cleanup | PASS | `seeding.isolation.test.ts`; mutation shows `CLEANUP_FAILED` when a table keeps rows. |
| 71 | Append-only table seeded and probed | PASS | `seeding.isolation.test.ts` "never issues DELETE or TRUNCATE on it"; `registration.test.ts` "skips update and delete probes on an append-only table". |
| 72 | Reset after the run | PASS | `seeding.isolation.test.ts` "runs the database reset at suite end when an append-only table is registered". |
| 73 | Non-append-only cleanup still verified | PASS | same file "does not reset when no append-only table is registered"; cleanup check in 70. |
| 74 | Read of the other tenant by filter | PASS | `probes.isolation.test.ts` "passes every probe on compliant tables" (all planned probes run once per pair; item 54). |
| 75 | Read of the other tenant by primary key | PASS | same. |
| 76 | Update and delete of the other tenant | PASS | same. |
| 77 | Insert for the other tenant | PASS | same. |
| 78 | Move a row to the other tenant | PASS | same. |
| 79 | No value set | PASS | same, plus `tenant-transaction.db.test.ts`. |
| 80 | Empty value | PASS | same. |
| 81 | Unknown tenant | PASS | same. |
| 82 | Malformed value | PASS | same; `tenant-transaction.test.ts` "rejects a non-UUID tenant id" (`it.each` of 4 malformed values). |
| 83 | Value does not survive the transaction | PASS | `src/db/tenant-transaction.db.test.ts` "value does not survive the transaction", "a rolled-back transaction leaves no value". |
| 84 | No leak in the direct run | PASS | `tests/isolation/poc-2.isolation.test.ts` "direct to PostgreSQL: 200 requests (100 per tenant) over 20 workers and pool max 10, zero foreign rows". |
| 85 | No leak through PgBouncer | PASS | same file "through PgBouncer ... zero foreign rows". |
| 86 | Reuse actually happened | PASS | same test: at most 4 backend pids, one pid serves both tenants; `pooler-and-report.test.ts` "fails the PgBouncer run with more than 4 backend pids or no pid serving both tenants". |
| 87 | Run is skipped silently never | PASS | `poc-2.isolation.test.ts` "fails with start the pooler profile when the pooler is not running"; `pooler-and-report.test.ts` `assertPoolerReachable`. |
| 88 | Missed reset detected | PASS | `poc-2.isolation.test.ts` "canary: the leaky runner on a pool of 1 leaks tenant A ... CROSS_TENANT_LEAK". |
| 89 | Canary expects the failure | PASS | `concurrent-run.test.ts` "reports leakDetected false when the runner does not leak, so the canary test fails"; control "same two requests through withTenant ... detect no leak". |
| 90 | Bypass canary | PASS | `probes.isolation.test.ts` "bypass canary: a BYPASSRLS role makes the cross-tenant read probe fail (8 rows under tenant A)"; `poc-2.isolation.test.ts` same name. |
| 91 | Result file content | PASS | `tests/isolation/poc-2-report.test.ts` "every committed result file states managed_proxy NOT TESTED and the required settings"; JSON in M, T, A shows `pool.max` 10, `pool_mode` transaction, `default_pool_size` 4, 200 requests (100 per tenant), `foreign_rows` 0, distinct pids, `canary.leak_detected` true. |
| 92 | Managed proxy is not claimed | PASS | `reports/poc-2-local-template.md` line 6 is exactly `Managed proxy: NOT TESTED` in M, T, A, and in the specs workspace `reports/2026-12-02-poc-2-local-summary.md` line 8. JSON `"managed_proxy": "NOT TESTED"`, verdict `PASS (local part only; managed proxy NOT TESTED)`. Test "does not claim that PoC-2 passed for ADR-001". |
| 93 | Unverified pooler statements stay tagged | PASS | `poc-2-report.test.ts` "tags every unmeasured pooler or proxy statement UNCONFIRMED". |

Unmapped scenarios with no automated test: #1 (timing), #2 (both at once, ADMIN not run), #51 (POS repo untouched). All three have manual evidence above. Probe scenarios 74-82 are covered by the aggregate "every probe passes" test; the probe names are not individually asserted (see "Fixes required", item 3).

## Tests added
- `CC_SUIT_MAESTRA/tests/scaffold/pre-push-database-down.test.ts`, commit `a2b52de`.
- `CC_SUIT_TENANT_ADMIN/tests/scaffold/pre-push-database-down.test.ts`, commit `0112860`.
- Both prove scenario #35 (hook runs `verify`, `verify` includes `test:db`). Validated as able to fail: deleting `test:db` from the `verify` script in M made 1 test fail; I restored `package.json` (git status clean afterwards). Typecheck, eslint and prettier pass on both files.
- ADMIN (primary checkout) was not changed, so it does not have this test.

## Suite result
Commands, run with Node 22 and `COMPOSE_PROJECT_NAME=qa004m` / `qa004t`:
- M, database down: `npm run verify` stops at `test:db` with the `db:up` message, exit 1 (expected). Before that: typecheck, lint, check:secrets, check:changelog, drift ok, `test:unit` 20 suites 173 passed.
- M, database up (`npm run db:up`, then `npm run verify`): exit 0. `test:unit` 20 suites, 173 passed. `test:db` 9 suites, 67 passed, 77 s.
- T, database up: exit 0. `test:unit` 21 suites, 172 passed. `test:db` 9 suites, 66 passed, 69 s.
- After the added test: unit suite M 175 passed, T 174 passed (one new suite each; 2 tests added each). I re-ran only the unit project after adding the test, and `test:db` is unchanged.
- ADMIN (clean clone `/tmp/qa004/admin`, `npm ci`, 0 vulnerabilities): typecheck ok, lint ok, `check:secrets` ok, `check:changelog` ok, `test:unit` 20 suites, 166 passed.
- ADMIN database tests not run: its `compose.yaml` hardcodes `55432` and `56432`, with no environment override, and job 005's `qa005-admin-db-1` holds those ports. I relied on the recorded report `reports/2026-12-02-step-11-unit-test-and-db-verification.md` (test:db 9 suites, 69 passed, 0 failed, 0 skipped). That is a recorded result, not my own run.
- Post-run state: `git status` clean in M and T apart from the committed test. `reports/local/` run output is gitignored.

## Drift check
- Own manifests: `check-shared-drift.sh` validates the own manifest first. It passed in M, T and the A clone.
- `test-support/SHARED_MANIFEST.sha256` has the same md5 (`a3f78f50...`) in M, T, A (primary) and the A worktree.
- M and T each compared against the primary `CC_SUIT_ADMIN` and the A clone: `identical to ...`, exit 0. M's default run also compared against `../CC_SUIT_ADMIN` and `../CC_SUIT_TENANT_ADMIN` (worktree siblings): identical.
- My own attempt to run the A clone against M and T failed to resolve the siblings (relative paths I passed were wrong, so the script only warned). I replaced it with the manifest md5 comparison above; the script does not accept absolute sibling paths for A the way I called it. Not a defect.

## Negative controls (run for real)
- Leaky canary: `poc-2.isolation.test.ts` "canary: the leaky runner on a pool of 1 leaks tenant A ... CROSS_TENANT_LEAK" passed in M and T, so the leak is detected. The control test through `withTenant` detects no leak.
- Bypass canary: `probes.isolation.test.ts` and `poc-2.isolation.test.ts` "bypass canary ..." passed in M and T (BYPASSRLS role sees 8 rows under tenant A and the probe fails).
- Mutation: in a `/tmp` copy of M I deleted `FORCE ROW LEVEL SECURITY` from `db/changelog/test-seed/0001-probe-item.sql` and ran the harness tests against a fresh database. Result: 2 failed, 21 passed, with `RLS_NOT_FORCED: probe_item: relforcerowsecurity = false (FORCE ROW LEVEL SECURITY missing)` and `CLEANUP_FAILED: probe_item still holds 5 rows`. The harness detects the break. The real worktree was not changed.

## Other checks
- PoC-2 report: present in M, T, A as `reports/poc-2-local-2026-12-02.json` and `reports/poc-2-local-template.md`, plus `openspec/changes/pos-platform-dev-environment/reports/2026-12-02-poc-2-local-summary.md`. All contain `Managed proxy: NOT TESTED`.
- Node 18: refusal confirmed in M, T and the A clone (message above).
- Git hooks never touch real repos: `hooks.test.ts` builds temp fixture repos, "never writes into the repository named by an inherited GIT_DIR" and "prepare does not touch the shared git config from a linked worktree" pass. After all runs `git status` of `CC_SUIT_POS` and the primary `CC_SUIT_ADMIN` is clean.
- Secret scan: `check-secrets: ok` in M, T, A. `git grep` for `AKIA[0-9A-Z]{16}` and `BEGIN ... PRIVATE KEY` found no tracked matches. No tracked `.env`, `.pem`, `.pfx`, `.p12`, `.key`.
- Lint: `eslint .` exit 0 in M, T, A.
- `openspec validate pos-platform-dev-environment`: valid.

## Pre-existing failures
None found.

## Behaviour changes to existing tests
None.

## Manual verification needed
- Scenario #2 for ADMIN: after job 005 releases 55432, run `db:up` in all three repos together (with distinct `COMPOSE_PROJECT_NAME`) and `pg_isready -p 55432/55433/55434`.
- Scenario #1: time `npm run db:up` on a clean machine (12.4 s measured with images already pulled; a cold image pull is not measured).
- ADMIN `npm run verify` with the database up: run once the port is free.

## Fixes required
1. `openspec/changes/pos-platform-dev-environment/tasks.md`: tick or finish group 11 (11.1-11.6, report with the scenario-to-test mapping of 9.2; the 3 step-11 reports exist, check they contain the mapping), 13.1 (record N/A), and 14.1-14.3. 14.2 (the PoC-2 summary exists as `reports/2026-12-02-poc-2-local-summary.md`) and 14.3 (OQ-E2, OQ-E7 answers) are not marked done. These are the reason for CHANGES.
2. `CC_SUIT_ADMIN` (primary checkout, already merged): add `tests/scaffold/pre-push-database-down.test.ts` identical to the M/T file, and keep the three copies the same. I did not touch the primary checkout.
3. Optional hardening, `test-support/tenant-isolation/__tests__/probes.isolation.test.ts` (shared file, so change all three repos and regenerate the manifest): assert the probe names of scenarios 74-82 individually (filter, primary key, update/delete, insert, move, no value, empty, unknown, malformed). Today they are only covered by "every planned probe passes", so deleting one probe from the plan would reduce coverage without a named failure. Not blocking.
4. Re-run `npm run verify` in ADMIN with the database up once port 55432 is free, and update the recorded ADMIN result if the count differs from 69 db tests.
