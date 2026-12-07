# Tasks — POS Platform Shared Development Environment

Requirements live in `specs/*/spec.md`; rationale in `design.md`. TDD throughout: failing test, then
implementation, then refactor. One small step at a time. Owner: agent G1 (no other change edits this
one). Target repositories: `../CC_SUIT_ADMIN` first (reference copy), then `../CC_SUIT_MAESTRA`, then `../CC_SUIT_TENANT_ADMIN`.
Domain agents: `cc-admin-agent`, `cc-maestra-agent`, `cc-tenant-admin-agent`.

Group map for other changes: `pos-admin-tenant-lifecycle` needs groups 1 to 8 done in
`CC_SUIT_ADMIN`; product master changes need tasks 10.1 to 10.5; `pos-tenant-admin-store-registry` needs groups 1 to 8
and tasks 10.6 to 10.11.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_ADMIN` create `feature/pos-platform-dev-environment-backend` from `main` (the repo has no commits: make the first commit on `main` contain only `README.md`, then branch). When the work runs through the Software Factory, use the branch the factory creates and do not create a second one.
- [x] 0.2 Verify the branch and the clean status (`git status`, `git branch --show-current`)
- [x] 0.3 Record the pinned versions chosen for OQ-E2 (Node 22 minor, PostgreSQL 16 minor image tag, Liquibase image tag, PgBouncer image tag) in `docs/dev-environment.md`

## 1. Project skeleton and strictness (ADMIN)

- [x] 1.1 Write failing scaffold tests: `tests/scaffold/strictness.test.ts` (TS7006 on implicit any, error on unchecked index access), `tests/scaffold/scripts.test.ts` (all script names of design D3 exist)
- [x] 1.2 Add `package.json` (engines Node 22, scripts), `.nvmrc`, `tsconfig.base.json` and `tsconfig.json` with the flags of design D2, `jest.config.base.cjs` with projects `unit` and `db`; make 1.1 pass
- [x] 1.3 Add ESLint flat config, Prettier config, `.gitignore` (`.env`, `node_modules`, `dist`, `coverage`, reports of local runs except committed ones), `.env.example` with dev-only placeholders
- [x] 1.4 Write the failing test for the Node-major guard (`scripts/check-node-major.mjs`: exit 1 and message naming 22 under major 18), implement, wire into `verify`
- [x] 1.5 Write failing lint fixtures: direct `pg` import under `src/handlers/` is rejected; implement the restricted-import rule with an override for `src/db/` and `test-support/`
- [x] 1.6 Refactor: remove duplication between the base and repo configs; run `typecheck`, `lint`, `test:unit`

## 2. Typed config loader (ADMIN)

- [x] 2.1 Write failing unit tests for `loadConfig`: valid env, default `DB_POOL_MAX` 10, missing `DB_HOST`, invalid pool size `0` and `abc`, secret not echoed
- [x] 2.2 Implement `src/config/` with the schema and the frozen result; make tests pass
- [x] 2.3 Add `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `DB_POOL_MAX`, `DB_POOL_IDLE_MS`, `DB_POOL_CONNECT_TIMEOUT_MS` to `.env.example` and to the config schema together (test asserts both lists are equal)

## 3. Commit convention and hooks (ADMIN)

- [x] 3.1 Write failing tests for `scripts/check-commit-msg.mjs`: the valid, invalid, 101-character and git-generated cases of the spec
- [x] 3.2 Implement the checker; make tests pass
- [x] 3.3 Add `.githooks/commit-msg`, `pre-commit`, `pre-push` and the `prepare` script; write a test that creates a temporary git repository, installs the hooks, stages a failing unit test and expects the commit to be refused
- [x] 3.4 Run `npm run prepare` and verify `git config core.hooksPath` prints `.githooks`

## 4. Secret scan (ADMIN)

- [x] 4.1 Write failing tests for `scripts/check-secrets.sh` against fixtures built at test time (never stored in git): AWS key shape, PEM header, parent-relative config path, clean tree
- [x] 4.2 Implement the script (print file and line, never the matched value); make tests pass
- [x] 4.3 Wire `check:secrets` into `verify` and `pre-commit`

## 5. CLAUDE.md and onboarding docs (ADMIN)

- [x] 5.1 Write the failing test that reads `CLAUDE.md` and asserts the eight headings, the relative link to `../CC_SUIT_SPECS` and the three key rules
- [x] 5.2 Write `CLAUDE.md` for `CC_SUIT_ADMIN` (purpose from Doc 3 section 3.2: tenant record, lifecycle, entitlements, issuer, country profiles, platform audit, K1/K2/K6; not held: legal entity, stores, catalogue, sales)
- [x] 5.3 Write `docs/dev-environment.md` (clone to green run in commands, ports, roles, how to run the isolation harness and the PoC-2 local run)
- [x] 5.4 Write `docs/onboarding-new-unit.md` for `CC_SUIT_POS` (shared files, roles to define, commands, differences: Ionic, SQLite on terminal; and, since round 5, the K9 files the POS imports in Phase 2: `contracts/k9/` and `test-support/k9/` of `CC_SUIT_TENANT_ADMIN`, provided by `pos-fleet-status-contract`; no files created in that repo by this change)

## 6. Local database, roles and Liquibase (ADMIN)

- [x] 6.1 Write failing DB tests (project `db`): database reachable on 55432, role attributes of `admin_migrator`, `admin_app_platform`, `admin_app_tenant` (no super, no bypass), application role cannot `CREATE TABLE` (42501)
- [x] 6.2 Write `compose.yaml` (PostgreSQL service with healthcheck, `pooler` profile with PgBouncer, `migrate` profile with Liquibase), `docker/initdb/01-roles.sql`, `docker/pgbouncer/` config; implement `db:up` and `db:down`; make 6.1 pass
- [x] 6.3 Write failing unit tests for `scripts/check-changelog.mjs`: gap, duplicate, id mismatch, missing rollback, `DROP COLUMN` without label, compliant baseline
- [x] 6.4 Implement the checker and the layout (`db/changelog/db.changelog-root.yaml`, `0001-baseline.sql`, `db/templates/tenant-table.sql`, `db/liquibase.properties.example`); wire `check:changelog` into `verify`
- [x] 6.5 Write failing DB tests: `db:migrate` twice applies 0 on the second run, application role is refused, `test-seed` context not applied by default, `db:reset` empties a fixture table
- [x] 6.6 Implement `db:migrate` and `db:reset` (Liquibase through Compose as the migrator); make tests pass
- [x] 6.7 Write the failing test that `test:db` fails with the `npm run db:up` message when the database is down; implement the guard in the db Jest setup

## 7. Data-access module (ADMIN)

- [x] 7.1 Write failing unit tests for `withTenant`: sets the value with `set_config(..., true)` inside `BEGIN`, commits, rolls back on error, releases the client in both cases, rejects a non-UUID `TenantId` at compile time (type test) and at runtime, never issues a session-level setting
- [x] 7.2 Write failing DB tests: value does not survive the transaction on the same connection (spec scenario "Value does not survive the transaction")
- [x] 7.3 Implement `src/db/pool.ts` (`createPool` from config) and `src/db/tenant-transaction.ts`; make 7.1 and 7.2 pass
- [x] 7.4 Write the failing lint/unit guard for a session-level tenant setting; implement; refactor

## 8. Tenant isolation harness and PoC-2 local run (ADMIN)

- [x] 8.1 Write failing harness self-tests for the registration model: probe count N × tables × roles; a `tenantColumn: 'id'` table
- [x] 8.2 Implement `test-support/tenant-isolation/` registration, fixed tenant ids, two-tenant seeding (A 3 rows, B 5 rows through the migrator with the per-transaction value) and cleanup; test counts 3, 5, owner sees 0 without a value, cleanup leaves 0
- [x] 8.2a Write failing tests for `appendOnly` registration (no delete issued, teardown runs `db:reset`, refuses a non-local database name); implement
- [x] 8.3 Write failing role-audit tests with throwaway roles (BYPASSRLS, owner, inherited); implement the role audit
- [x] 8.4 Write failing RLS coverage tests (missing FORCE, missing policy for a role, unclassified table, allowlisted table, Liquibase tables excluded); implement the coverage audit
- [x] 8.5 Write failing cross-tenant probe tests (read by filter, read by primary key, update, delete, insert for B, move a row to B); implement the probes
- [x] 8.6 Write failing tests for no value, empty value, unknown tenant, malformed value (22P02); implement
- [x] 8.7 Instantiate `db/templates/tenant-table.sql` for a fixture table `probe_item` in a test-only changeset (context `test-seed`), register it, and make the whole harness pass; add the variant without FORCE and assert the coverage audit fails
- [x] 8.8 Write the failing concurrent-run test (200 requests, 100 per tenant, 20 workers, pool max 10) direct to PostgreSQL; implement the runner and `assertNoLeak` (error code `CROSS_TENANT_LEAK`)
- [x] 8.9 Write the failing PgBouncer run test (transaction mode, `default_pool_size` 4): zero foreign rows, at most 4 distinct backend pids, at least one pid serving both tenants, failure with "start the pooler profile" when the pooler is down; make it pass
- [x] 8.10 Write the canary tests: leaky runner on a pool of 1 detected as `CROSS_TENANT_LEAK`; canary passes only when the leak is detected; BYPASSRLS role makes the read probe fail
- [x] 8.11 Implement the result writer `reports/poc-2-local-<date>.json` and the report template `reports/poc-2-local-template.md` with the line `Managed proxy: NOT TESTED`; run the full local PoC-2 and commit the first result
- [x] 8.12 Add `test:isolation` script; refactor for duplication; run `verify`
- [x] 8.13 Write `SHARED_MANIFEST.sha256` generation and `scripts/check-shared-drift.sh` with the identical, modified and absent-sibling tests; implement

## 9. Review and Update Existing Unit Tests (MANDATORY)

- [x] 9.1 Review every test written in groups 1 to 8: each names input and expected result, none depends on test order, none relies on the wall clock or the network except the labelled `db` tests
- [x] 9.2 Confirm each spec scenario of the three capabilities maps to at least one test (write the mapping in the report of group 10)

## 10. Replicate to CC_SUIT_MAESTRA and CC_SUIT_TENANT_ADMIN

- [x] 10.1 In `../CC_SUIT_MAESTRA` create `feature/pos-platform-dev-environment-backend` (same first-commit rule as 0.1)
- [x] 10.2 Copy the shared files of design D1; run `scripts/check-shared-drift.sh ../CC_SUIT_ADMIN` and expect exit 0
- [x] 10.3 Write the per-repo failing tests (roles `maestra_migrator`, `maestra_app`; port 55433; `CLAUDE.md` headings for the product master unit) and make them pass with the per-repo files: `package.json`, `.env.example`, `compose.yaml`, `docker/initdb/01-roles.sql`, `CLAUDE.md` (purpose from Doc 3 section 3.2, Part B section 16.2 must-not-do list), `docs/dev-environment.md`, `docs/onboarding-new-unit.md`
- [x] 10.4 Run the harness in MAESTRA with a fixture table `probe_item` and the PoC-2 local run; commit its result file
- [x] 10.5 Run the ADMIN and MAESTRA databases at once and confirm ports 55432 and 55433
- [x] 10.6 In `../CC_SUIT_TENANT_ADMIN` create `feature/pos-platform-dev-environment-backend` (same first-commit rule as 0.1)
- [x] 10.7 Copy the shared files of design D1; run `scripts/check-shared-drift.sh ../CC_SUIT_ADMIN` and expect exit 0
- [x] 10.8 Write the per-repo failing tests (roles `tadmin_migrator`, `tadmin_app`; port 55434; database `cc_tenant_admin`; `CLAUDE.md` headings stating that the unit owns the store registry and publishes K3, and that no Angular project is created here) and make them pass with the per-repo files: `package.json`, `.env.example`, `compose.yaml`, `docker/initdb/01-roles.sql`, `CLAUDE.md`, `docs/dev-environment.md`, `docs/onboarding-new-unit.md`
- [x] 10.9 Write the failing test that `CC_SUIT_TENANT_ADMIN` contains no `angular.json`; make it pass
- [x] 10.10 Run the harness in TENANT_ADMIN with a fixture table `probe_item` and the PoC-2 local run; commit its result file
- [x] 10.11 Run all three databases at once and confirm ports 55432, 55433 and 55434

## 11. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 11.1 Capture the pre-test baseline in each of the three repos: Docker volumes present, `databasechangelog` row count, table list of `public`
- [x] 11.2 Run targeted tests (`test:isolation`) in each repo and capture the pass, fail and skip counts
- [x] 11.3 Run the full `npm run verify` in each repo; record totals, runtime and any flaky test
- [x] 11.4 Verify the post-test state equals the baseline (fixture tables and seeded rows removed); restore with `db:reset` if not and document it
- [x] 11.5 Create `openspec/changes/pos-platform-dev-environment/reports/YYYY-MM-DD-step-11-unit-test-and-db-verification.md` (template of `docs/openspec-tasks-mandatory-steps.md`), including the scenario-to-test mapping of 9.2
- [x] 11.6 Mark this group complete only after tests pass and the report exists

## 12. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 12.1 N/A: this change creates no HTTP endpoint. Record the reason in the report of group 11. The `psql` checks of group 11 are the agent-executed manual verification for the database

## 13. E2E Testing with Playwright MCP (MANDATORY if applicable)

- [x] 13.1 N/A: no user interface. Record the reason in the report of group 11

## 14. Update Technical Documentation (MANDATORY)

- [x] 14.1 Confirm `docs/dev-environment.md` in all three repos matches the commands actually run in group 11 (copy-paste check on a clean clone)
- [x] 14.2 Write the PoC-2 local result summary for the roadmap owner: setup, numbers, canary, `Managed proxy: NOT TESTED`, and the list of what staging must still prove (reported to the specs workspace, not edited there by this change)
- [x] 14.3 Update this change's open questions with the answers found in implementation (OQ-E2, OQ-E7)
- [x] 14.4 Run `openspec validate pos-platform-dev-environment` and fix findings
