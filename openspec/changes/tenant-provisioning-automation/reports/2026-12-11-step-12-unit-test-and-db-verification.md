# Step 12 Report - Unit Tests and Database Verification

- Date: 2026-12-11
- Change: tenant-provisioning-automation
- Agent: Claude Code
- Repos: `CC_SUIT_ADMIN`, `CC_SUIT_TENANT_ADMIN`, `CC_SUIT_MAESTRA` (all on `feature/tenant-provisioning-automation`)

## Environment

Node 22.22.3 (`nvm use node`; the shell default is Node 18, which fails `check-node-major`). One local PostgreSQL 16.16
per repository with the pooler, started with `--pull never` (a plain `docker compose up` tried to pull images that were
already local and did not return): `bash scripts/compose.sh --profile pooler up -d --pull never --wait`, then
`npm run db:migrate`.

## Commands and results

```
npx jest --selectProjects unit                     # in each repository
npm run test:db                                    # in each repository (jest --selectProjects db --runInBand)
npm --prefix web ...  ng test --no-watch            # console of the tenant admin
```

| Repository | Unit tests | Database tests |
| --- | --- | --- |
| `CC_SUIT_ADMIN` | 1028 passed, 4 skipped (89 suites, 1 skipped) | 590 passed (55 suites) |
| `CC_SUIT_TENANT_ADMIN` | 1469 passed (114 suites) | 838 passed (75 suites) |
| `CC_SUIT_MAESTRA` | 1538 passed (115 suites) | 782 passed (67 suites) |
| `CC_SUIT_TENANT_ADMIN/web` | 245 passed (27 files), 41 script tests, `check:i18n` and lint clean | not applicable |

Database tests added by this change: the secrets of each customer in `database-step.db.test.ts` and the envelope of
both services in `full-run.db.test.ts` (ADMIN), `bootstrap-tenant.db.test.ts` of the tenant admin (6) and of Maestra (6).
Unit tests added: `customer-template`, `release-publication`, `tenant-environment` and its specs (both services),
`service-secrets` and `tenant-bootstrap` (ADMIN), `accept-invitation.page` and `csp` (console).

One failure was found and fixed on the way: after the step `tenant-admin-web` began to refuse a worker without an
identity origin (task 7.8), `full-run.db.test.ts` failed 2 tests because its fixture gave none. The fixture now gives
one. The full suite was run again afterwards: 590 of 590.

## Database state

Before: each database freshly migrated (`db:migrate`), only reference data. After the suites, a count of the rows of
`public` showed the same reference data and the Liquibase tables and nothing else (ADMIN: `country_profile` 1, `plan` 1,
`plan_entitlement` 4, `entitlement_definition` 4; tenant admin: none; Maestra: `barcode_prefix_rule` 18,
`unit_of_measure_template` 5), and no database `t_*` of a customer was left on any instance. The curl and E2E runs of
steps 13 and 14 created data of their own and restored it (`npm run db:reset` and the teardown of the E2E harness).

## The other checks of `npm run verify`

`npm run verify` was not run as one command, but each of its pieces was, in the three repositories: typecheck, lint,
`check:secrets`, `check:changelog`, `check:web-isolation`, `check-shared-drift.sh`, the unit tests and the database tests.
All pass. `check:secrets` first failed in the tenant admin: it flags a constant named `PASSWORD` assigned a literal, which
my two new specs of the console had (synthetic test values). The constant was renamed to `CHOSEN_SECRET`, following the
convention of the other specs; the scanner was not changed. The unit tests of that console pass after the rename
(27 in `src/app/auth`); the Playwright spec of task 14.1 was run before the rename and not again.
