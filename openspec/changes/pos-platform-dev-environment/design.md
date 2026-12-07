# Design — POS Platform Shared Development Environment

## Context

Documents 3 and 4 and roadmap Phase 0b/Phase 1 fix these constraints:

- Cloud databases are PostgreSQL with forced row-level security (ADR-001, accepted). The tenant value
  is set **per transaction**, never per session, by **one data-access module**. The application
  never connects as table owner or superuser. Migrations run as a different role (Doc 3 section 4.4,
  gaps 2 to 4).
- Each unit has its own database (Q2). A cross-unit leak by shared storage is excluded by design.
- Liquibase is used for every schema change. Local environment is Docker. AWS is the cloud target
  but no account exists yet (`answers.md`).
- PoC-2 (roadmap 0b): "In a test of concurrent requests from two tenants through the real pool and
  the chosen proxy, zero cross-tenant rows are returned in the full run, and a missed reset makes
  the test fail on purpose. A forced-policy test shows the application role cannot bypass the
  policy." The Phase 1 acceptance criterion 4 requires the isolation tests to pass "on the real pool
  configuration chosen in PoC-2".
- Team skills: Node.js serverless TypeScript, Angular, Ionic, MySQL or PostgreSQL (Q4).
- The four target repositories exist with only a `README.md` and no commits.

This change is tooling and conventions. It writes no domain code.

## Goals / Non-Goals

**Goals**

- One command sequence from an empty clone to a green test run on a clean workstation.
- One isolation harness that every unit with tenant tables runs unchanged, so "isolation tests in the
  pipeline from increment 1.0" (roadmap risk RK7) means the same thing everywhere.
- A harness that is able to fail (PoC-2 acceptance criterion 4 of Phase 0b).

**Non-Goals**

- No CI pipeline, no cloud resources, no IaC, no deployment (Doc 3 section 9.2 is a later change).
- No scaffold for `CC_SUIT_POS` (a note only, task 5.4). `CC_SUIT_TENANT_ADMIN` is scaffolded for its
  backend only; its Angular console is not (OQ-E9, now the change `pos-tenant-admin-console-web`).
- No ORM, no HTTP framework choice, no serverless configuration. Those belong to the unit changes
  (open question OQ-E8).
- No claim that PoC-2 passes for AWS. Only the local part is exercised (D7).

## Decisions

### D1. Build the scaffold in CC_SUIT_ADMIN first, then replicate to CC_SUIT_MAESTRA and CC_SUIT_TENANT_ADMIN

`pos-admin-tenant-lifecycle` (increment 1.0) is the first consumer and comes first in the roadmap;
the product master starts at 1.1. `CC_SUIT_ADMIN` is therefore the reference copy. Decision D-R1
(`answers.md`, round 4) makes `CC_SUIT_TENANT_ADMIN` the owner of the store registry, which the master
consumes from increment 1.1 on, so it is replicated in Phase 1 as well, after `CC_SUIT_MAESTRA`.

Sharing options:

| Option | Pros | Cons | Verdict |
|---|---|---|---|
| A. Copy the shared files into each repo, with a drift check | No registry needed (no cloud now). Each repo is self-contained. | Copies can drift. | **Chosen** |
| B. Private package (`@cc-suite/pos-test-support`) | One source. | Needs a registry and a publish pipeline that do not exist. | Later, when AWS CodeArtifact or similar exists |
| C. Git submodule | One source, no registry. | Submodule friction for every contributor and for the factory worktrees. | Rejected |

Drift check: each repo holds a `test-support/SHARED_MANIFEST.sha256` listing the shared files and
their hashes. `scripts/check-shared-drift.sh <path-to-other-repo>` compares the two manifests. The
shared set is: `test-support/tenant-isolation/**`, `scripts/check-commit-msg.mjs`,
`scripts/check-secrets.sh`, `scripts/check-changelog.mjs`, `.githooks/*`, `tsconfig.base.json`,
`eslint.config.mjs`, `jest.config.base.cjs`. Everything else is per repo.

### D2. TypeScript, Node and test tooling

- Node.js 22 (`engines`, `.nvmrc`). The developer machine's default Node is v18.16 today, so the
  `verify` script fails fast with a clear message on a wrong major version.
- `tsconfig` strict plus `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`,
  `noImplicitOverride`, `noFallthroughCasesInSwitch`. "All code must be fully typed" (AGENTS.md).
- Jest with `ts-jest`. Two Jest projects: `unit` (no database, no network) and `db` (needs the local
  PostgreSQL). `test:isolation` is the `db` project filtered to `test-support` and `*.isolation.test.ts`.
- ESLint (flat config, `typescript-eslint` strict) and Prettier. Rules that matter for this
  platform: no floating promises, no `any`, and a custom restricted-import rule that forbids importing
  `pg` outside `src/db/` (so every query goes through the data-access module).
- Package manager: npm (lock file committed).

### D3. Fixed script names (the contract with CI, hooks and agents)

`typecheck`, `lint`, `test:unit`, `test:db`, `test:isolation`, `test`, `db:up`, `db:down`,
`db:migrate`, `db:reset`, `check:changelog`, `check:secrets`, `verify`, `prepare`.
`verify` = check Node major, `typecheck`, `lint`, `check:secrets`, `check:changelog`, `test:unit`,
then `test:db` (which requires the database to be up, and fails, not skips, when it is not).

### D4. Local PostgreSQL

- Docker Compose, one file per repo (`compose.yaml`), image `postgres` major version 16
  (assumption, OQ-E2; the AWS engine version is not chosen). Healthcheck with `pg_isready`.
- Ports (host): ADMIN database 55432, MAESTRA database 55433, TENANT_ADMIN database 55434, so all
  three can run at once. PgBouncer
  (profile `pooler`) on 56432 and 56433.
- Database names `cc_admin`, `cc_maestra` and `cc_tenant_admin`. Local dev passwords are fixed dev-only values in
  `.env.example`; they never leave the machine.
- A bootstrap SQL (`docker/initdb/01-roles.sql`) runs once on the first start of the data volume.

### D5. Roles (the application never connects as owner)

| Repository | Migrator (owner, LOGIN) | Application roles (LOGIN, NOSUPERUSER, NOBYPASSRLS, not owner) |
|---|---|---|
| CC_SUIT_ADMIN | `admin_migrator` | `admin_app_platform` (vendor staff and issuer paths, sees all tenants by design), `admin_app_tenant` (tenant-scoped reads, RLS by tenant) |
| CC_SUIT_MAESTRA | `maestra_migrator` | `maestra_app` |
| CC_SUIT_TENANT_ADMIN | `tadmin_migrator` | `tadmin_app` (tenant-scoped API and the outbox relay; working names) |

Why two application roles in ADMIN: the tenant catalogue is read by vendor staff across all tenants
by design, but a tenant-facing read must be fenced by RLS. Using two roles with separate policies
(`TO admin_app_tenant`) keeps the "platform" path from becoming a flag that a bug can set. The
detailed use is in `pos-admin-tenant-lifecycle` D3; this change only provisions the roles.

Rules: the migrator owns all objects and also has RLS forced on it (`FORCE ROW LEVEL SECURITY`
applies to owners). `REVOKE CREATE ON SCHEMA public FROM PUBLIC`. Application roles receive explicit
per-table grants in the same changeset that creates the table. Support access roles (K6) are added
by the admin unit later.

### D6. Data-access module (first version, shipped with the scaffold)

`src/db/` holds the only code allowed to import `pg`:

- `createPool(config)`: pool settings come from config (D8).
- `withTenant(pool, tenantId, fn)`: `BEGIN`, `SELECT set_config('app.tenant_id', $1, true)`, run
  `fn(client)`, `COMMIT` or `ROLLBACK`, release. The third argument `true` makes the setting
  transaction-local. Session-level `SET` is forbidden (lint rule and a unit test).
- `withoutTenant` does not exist. Code that has no tenant (for example a vendor-staff query) uses an
  explicit function of a platform-scope module of that unit, not this one.
- Policy convention: `tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid`.
  With no value set, the expression is NULL and no row matches (zero rows, no error).

The tenant value comes from the verified token, never from the request body (Doc 3 section 8.2). The
data-access module takes a tenant id as a typed `TenantId` (a branded UUID string) so a raw string
does not compile.

### D7. How PoC-2 is exercised (local part)

PoC-2 asks whether the tenant value stays safe with the chosen proxy and serverless concurrency.
The proxy is not chosen (OQ-15 AWS is assumed, not confirmed). Two layers:

1. **Local, in this change**: `pg.Pool` direct, and PgBouncer in `pool_mode=transaction` with
   `default_pool_size=4` and 10 client connections, so that server connections are certainly
   reused across tenants. The harness asserts that reuse happened (distinct backend pids fewer than
   requests, at least one backend pid serving both tenants), so the run cannot pass by accident.
2. **In staging, later (needs AWS, not in this change)**: the same harness against the real managed
   proxy and Lambda concurrency. Until then the PoC-2 report carries the line
   `Managed proxy: NOT TESTED`, and ADR-001 must not cite PoC-2 as passed (roadmap Phase 0b
   acceptance criterion 2).

Statements about pooler behaviour (for example that transaction-local settings are safe through a
transaction-mode pooler, or that a managed proxy pins connections on session-level settings) are
analyst knowledge, tagged UNCONFIRMED until the harness measures them. No source in
`docs/pos-platform/sources.md` supports them.

The test can fail: a leaky runner (session-level setting, no reset) with a pool of one connection
must produce a detected leak; the canary test passes only when the harness reports it.

### D8. Config and secrets convention

- Configuration is read once at start by `loadConfig(env)` in `src/config/`, validated by a schema
  (zod is assumed) and returned as a frozen typed object. Missing or invalid values throw an error
  that names the variable and never prints its value.
- `.env` is gitignored. `.env.example` is committed and holds only dev-only placeholders.
- No secret in code, logs, test fixtures or git history. `scripts/check-secrets.sh` scans the tracked
  tree for known patterns (AWS access key id shape, PEM private key headers, `password=` literals
  outside the allowlist) and runs in `verify` and in the pre-push hook.
- In AWS (design only, not built): the configuration holds a reference to a secret (an identifier),
  and an adapter resolves it at cold start. Long-lived secrets in environment files are not allowed
  (Doc 3 section 8.1, services between units).
- Credential files exist today in the parent folder of the repositories. The repositories never read
  parent-relative paths, and the secret scan fails on a `../` path in configuration.

### D9. Liquibase layout and changelog convention

```
db/
  changelog/
    db.changelog-root.yaml        # includeAll of changes/ in alphabetical order
    changes/
      0001-baseline.sql
      0002-<slug>.sql
  templates/
    tenant-table.sql              # the mandatory tenant-table pattern
  liquibase.properties.example
```

Rules (enforced by `check:changelog`):

1. File name `NNNN-slug.sql`: four digits, gapless, unique, lower-kebab slug.
2. Formatted SQL. Header `--liquibase formatted sql`. Changeset id equals the file prefix and slug
   (`--changeset admin:0002-tenant-table`). One changeset per file for table creation. Author is
   the unit name, not a person.
3. Every changeset has a `--rollback` (or `--rollback empty` with a comment saying why it is not
   reversible). Destructive statements (`DROP TABLE`, `DROP COLUMN`) require the label `contract`
   and a comment naming the earlier expand changeset (expand then contract, Doc 3 section 9.3).
4. Contexts: `schema` (always), `reference-data` (catalogue seeds such as country profiles),
   `test-seed` (only for tests, never loaded by the default `db:migrate`).
5. A tenant table is created from `db/templates/tenant-table.sql`: a tenant column, `ENABLE` and
   `FORCE ROW LEVEL SECURITY`, a policy for each application role and one for the migrator role with `USING` and `WITH CHECK` (FORCE binds the owner, so seeding and backfills must also set the tenant value),
   and explicit grants. The live check of the harness (not a text check) is the guard; the template
   is how authors avoid the failure.
6. Migrations run as the migrator role only. Running them as an application role fails.
7. Liquibase runs from the Docker image through a Compose service (`profile: migrate`) so no local
   install is needed, and the image tag is pinned (OQ-E2). A local install exists on the
   workstation but is not relied on.

### D10. Hooks and commits

- Tracked hooks in `.githooks/`; `npm run prepare` sets `git config core.hooksPath .githooks`
  (no extra dependency; OQ-E3 asks whether to use husky instead).
- `commit-msg`: Conventional Commits. Types `feat fix docs test refactor chore build ci perf revert`,
  optional scope, optional `!`, header at most 100 characters, imperative lower-case subject.
  Merge and revert commits generated by git pass.
- `pre-commit`: `typecheck`, `lint`, `check:secrets`, `test:unit` (small repos, fast enough).
- `pre-push`: `verify`.
- Hooks can be bypassed by `--no-verify`; CI will repeat `verify` later (no CI in this change).

### D11. CLAUDE.md per repository

Each repo gets a `CLAUDE.md` with: purpose and unit boundaries (what this repo owns and must not
own, from Doc 3 section 3.2); pointer to `../CC_SUIT_SPECS` (`docs/pos-platform/`, `openspec/changes/`);
OpenSpec is the source of truth and post-apply changes update artifacts first; English only; TDD in
baby steps; commands (script names of D3); database rules (never connect as owner, tenant from the
token, `withTenant`, Liquibase only, no manual DDL); security rules (no secrets, no cross-tenant
cache keys, error messages never echo another row); commit rules; the unit's "must not do" list
(for MAESTRA: Part B section 16.2; for TENANT_ADMIN: stores are owned here, users, roles and terminal
enrolment are not built in Phase 1). Whether `AGENTS.md` should be a symlink to it is OQ-E4.

### D12. Mandatory OpenSpec steps adapted to a tooling change

| Mandatory step | Applies here? |
|---|---|
| Step 0 feature branch | Yes, in each repo |
| Review and update existing unit tests | Yes (nothing exists at first; the step checks the scaffold tests run in all three repos) |
| Run unit tests and verify database state, with report | Yes. Report in `openspec/changes/pos-platform-dev-environment/reports/` (the path used by the existing bridge change) |
| curl endpoint testing | N/A: no HTTP endpoint exists |
| Playwright E2E | N/A: no UI |
| Update technical documentation | Yes |

## Relation to legacy changes

The legacy changes `tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation`
and `pos-punto-de-venta` are archived (decision round 4 of `answers.md`, 2026-12-03, under
`openspec/changes/archive/2026-12-03-*`) and the platform is built from zero. This change does not
edit them. Their code in the old repositories (`16-CC_SUITE_SERVICES`, MySQL, Sequelize) is untouched.
Naming collision to watch: legacy `cc_maestra` / `ccsuite_maestra` schemas versus the new repository
`CC_SUIT_MAESTRA` (a different database).

## Risks / Trade-offs

| Risk | Consequence | Mitigation |
|---|---|---|
| Copies of shared files drift | Isolation tests differ per unit | Drift check in `verify` of each repo (manifest compare when the sibling path exists) |
| PgBouncer stands in for the managed proxy | A local pass is read as an AWS pass | Report states `Managed proxy: NOT TESTED`; D7 |
| Harness passes vacuously (no reuse of connections) | False confidence | Reuse assertion on backend pids; leaky canary |
| `includeAll` order depends on file names | Changesets applied in a different order | Gapless numbering check, one convention |
| A developer connects as migrator in app code | RLS looks enforced but owner is exempt only without FORCE; still wrong role | Lint rule on `pg` imports, config has no migrator credentials in the app profile, role audit |
| Node v18 default on the workstation | Strange failures | `.nvmrc`, `engines`, fail-fast in `verify` |

## Open questions

- **OQ-E1** Copy with drift check (chosen) or a private package once a registry exists?
- **OQ-E2 (answered in implementation, 2026-12-03: `postgres:16.16-alpine`, `liquibase/liquibase:4.29.2`, `edoburu/pgbouncer:v1.26.1-p0`, Node 22.22.3)** PostgreSQL major version (16 assumed), and the Liquibase and PgBouncer image tags. Pin at
  implementation and record in the report. AWS engine version is not decided.
- **OQ-E3** Plain `.githooks` (chosen) or husky?
- **OQ-E4** `CLAUDE.md` only, or also an `AGENTS.md` symlink as in the specs workspace (AGENTS.md
  section 6)?
- **OQ-E5** Which managed proxy in AWS (RDS Proxy or another) and which connection mode. Blocked by
  OQ-15. PoC-2 cannot be marked passed before this.
- **OQ-E6** CI system. None chosen. `scripts/verify.sh` is the stable entry point until then.
- **OQ-E7 (not answered by this change: no serverless packaging exists yet; revisit when the first Lambda adapter is built)** Do any of the four units use serverless packaging that changes the pool lifecycle
  (a pool per Lambda container)? The pool defaults in D7 are provisional until the first unit change
  sets the deployment shape.
- **OQ-E8** HTTP and validation libraries per unit (not decided here).
- **OQ-E9** Scaffold of the Angular console of `CC_SUIT_TENANT_ADMIN` (the change `pos-tenant-admin-console-web`, with the console
  itself; the other two consoles are `pos-admin-console-web` and `pos-master-catalogue-web`). This change covers only the backend part of that repository.
- **OQ-E10** (round 5, 2026-12-03) `CC_SUIT_TENANT_ADMIN` also hosts the K9 files `contracts/k9/` and
  `test-support/k9/` (node simulator), delivered by `pos-fleet-status-contract`, and the extra database roles
  `tadmin_relay` and `tadmin_enrol`, created by the store and terminal registry changes. None of them is part
  of the shared set of D1 and this change creates none of them. The only effect here is the onboarding note
  for `CC_SUIT_POS` (task 5.4), which lists the K9 files to import. Whether the POS imports them by copy and
  drift check or by a package is OQ-K1 of the contract change.
