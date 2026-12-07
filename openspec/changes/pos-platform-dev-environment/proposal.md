# POS Platform — Shared Development Environment

## Why

The POS platform (Documents 1 to 5 in `docs/pos-platform/`) is built as four new, separate
repositories that start empty: `CC_SUIT_ADMIN` (platform administration unit), `CC_SUIT_MAESTRA`
(product master), `CC_SUIT_POS` and `CC_SUIT_TENANT_ADMIN`. Every one of them needs the same
foundations before the first feature test can be written: a strict TypeScript project with a test
runner, a local PostgreSQL, Liquibase for every schema change, a way to prove tenant isolation, a
secrets convention and commit discipline.

If each repository invents these, the isolation guarantee of ADR-001 (shared pool, row-level security
forced, application role without bypass) will be tested differently in each unit, and PoC-2
(connection pooling with row-level policies) will have no single, repeatable harness. This change
defines the foundations once, owned by one agent (G1), so that the increment changes
(`pos-admin-tenant-lifecycle` and the product master increments 1.1 onwards) can start at "write the
first failing test".

No cloud account is needed. Everything runs on a developer workstation with Docker.

## What Changes

- **Repository scaffold** for `CC_SUIT_ADMIN`, `CC_SUIT_MAESTRA` and `CC_SUIT_TENANT_ADMIN` (in that
  order, see design D1; decision round 4 of `answers.md` puts the store registry in
  `CC_SUIT_TENANT_ADMIN`, so it is scaffolded in Phase 1): backend project with Node.js 22, TypeScript `strict`, Jest, ESLint and Prettier, npm scripts with fixed names, one
  `CLAUDE.md` per repository, `.gitignore`, `.env.example`.
- **Local database**: Docker Compose with PostgreSQL, an optional PgBouncer in transaction mode
  (profile `pooler`) for the pooling checks, a role bootstrap that creates the migrator role, the
  application roles without `BYPASSRLS` and a read-only role for the harness.
- **Liquibase project layout and changelog convention**: one root changelog, formatted-SQL
  changesets, numbering, mandatory rollback, a mandatory tenant-table pattern (tenant column, enabled
  and forced RLS, policy, grants), a script that runs Liquibase against the local database.
- **Reusable tenant isolation harness** (test-support module): two tenants, forced-RLS and
  role-privilege audits, cross-tenant read and write probes, a missing-tenant-value probe, a
  concurrent pool run, and a deliberately leaky canary that proves the harness can fail.
- **How PoC-2 is exercised**: the local part of PoC-2 (real `pg` pool, PgBouncer in transaction mode,
  concurrency) runs in this harness; the part that needs the managed proxy in AWS is recorded as not
  yet proven.
- **Config and secrets convention**: typed environment loader, `.env.example` only, no secret in
  code, logs or git, a secret-pattern scan script, references to a secret store for AWS (design only).
- **Git hooks and scripts**: tracked hooks directory (`.githooks`), conventional-commits check,
  pre-commit and pre-push test gates, `scripts/verify.sh` that CI will call later.
- **Note for `CC_SUIT_POS`**: a written onboarding note that lists what is reused unchanged and what
  differs (Ionic, SQLite on the terminal). `CC_SUIT_POS` is not scaffolded by this change. The Angular
  console of `CC_SUIT_TENANT_ADMIN` is not scaffolded here either: only its backend part is (open
  question OQ-E9).

No application code of any unit is written here. The only code this change produces is tooling and
test-support code.

## Capabilities

### New Capabilities

- `repo-scaffold`: project skeleton, scripts, lint and type rules, commit conventions, hooks,
  config and secrets convention, `CLAUDE.md`.
- `local-database-and-migrations`: Docker Compose PostgreSQL, role bootstrap, Liquibase layout and
  changelog convention, tenant-table pattern.
- `tenant-isolation-harness`: reusable isolation test support and the PoC-2 local exercise.

### Modified Capabilities

None.

## Impact

- **Target repositories**: `../CC_SUIT_ADMIN` (domain agent `cc-admin-agent`) and
  `../CC_SUIT_MAESTRA` (domain agent `cc-maestra-agent`) and `../CC_SUIT_TENANT_ADMIN` (domain agent
  `cc-tenant-admin-agent`). Branch `main`, own git, no commits yet. `../CC_SUIT_POS` receives only the
  onboarding note, later.
- **Owner**: agent G1. Other changes depend on this one and must not edit it.
- **Depends on**: ADR-001, ADR-002 (stack), ADR-006 as accepted in Document 3; the AWS decision
  (A-C1) only for the design note on secrets, not for any task.
- **Depended on by**: `pos-admin-tenant-lifecycle` (needs task groups 1 to 8 for `CC_SUIT_ADMIN`) and every
  product master change (needs task group 10, tasks 10.1 to 10.5, for `CC_SUIT_MAESTRA`) and
  `pos-tenant-admin-store-registry` (needs groups 1 to 8 and tasks 10.6 to 10.11 for
  `CC_SUIT_TENANT_ADMIN`).
- **No effect** on `16-CC_SUITE_SERVICES`, `03-frontEnd` or the bridge. The four legacy changes are
  archived and the platform is built from zero (see design.md).
