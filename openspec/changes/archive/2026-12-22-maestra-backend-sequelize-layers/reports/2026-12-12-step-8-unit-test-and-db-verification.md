# Verification after the restructure (task 8.1)

Date: 2026-12-12. Repository `CC_SUIT_MAESTRA`, branch `feature/tenant-provisioning-automation`, Node 22.22.3.

| Check | Baseline (step 0) | After |
|---|---|---|
| `npm run verify` (typecheck, lint, secrets, changelog, vectors, shared drift, unit, db) | not run as a whole | exit 0 |
| Unit tests | 1529 passed, 114 suites | 1593 passed, 118 suites |
| Database tests | 782 passed, 67 suites | 824 passed, 69 suites |
| `serverless package --stage local` | packaged | packaged, with Docker stopped |
| Row counts of the 37 tables | see step 0 | identical (diff empty) |

The new tests cover: layout (20), layers (8), `ServiceModel` and roles, transactions and row counts (6), unit helpers (2),
models against the migrated schema (36), ESLint driver boundary (10), layer configuration, stack configuration (12),
package content (28), bootstrap of the database (9), compose project name from `backend/` (2).

Notes
- One database suite (`changelog-parameters`, real Liquibase) timed out once on a connection in the middle of a 12 minute
  run and passed on its own and in the final `verify`.
- The shared-drift gate reports accepted deviations only (`eslint.config.mjs`, `scripts/check-secrets.sh`, `.githooks/*`).
- The frontend needed `@types/node` as its own devDependency: it used to resolve it from the repository root.
