# Step 8 Report - Unit Tests and Database Verification

- Date: 2026-12-13
- Change: tenantadmin-release-pipeline
- Agent: Claude (main session)

## Commands Executed (Node 22.22.3)
- `CC_SUIT_TENANT_ADMIN/backend`: `npm run typecheck`, `npm run lint`, `npm run test:unit`, `COMPOSE_PROJECT_NAME=tadmin-feature-tenant-provisioning-automation npm run test:db`
- `CC_SUIT_ADMIN/backend`: `npm run typecheck`, `npm run lint`, `npm run test:unit`, `npm run test:db`
- Targeted first, per group: `deploy/release/*`, `deploy/release-pipeline/*`, `provisioning/release-layout`, `provisioning/steps/stack-steps`, `provisioning/executor-policy`

## Results
| Repository | typecheck | lint | unit | database |
|---|---|---|---|---|
| CC_SUIT_TENANT_ADMIN | exit 0 | exit 0 | 124 suites passed, **1 failed**; 1620 tests passed, **2 failed**, 5 skipped (baseline: 1521 passed, 2 failed) | 80 suites, 878 passed (baseline: the same) |
| CC_SUIT_ADMIN | exit 0 | exit 0 | 105 suites, 1229 passed (baseline: 1224) | 60 suites, 632 passed |

- New tests: TENANT_ADMIN +99 passing (publication, layers, template, web publication, buildspecs, pipeline templates; the contract suite now runs); ADMIN +5.
- The 2 failures are the ones of the baseline (`tests/shared/hooks.test.ts`, `.githooks/DISABLED`). No new failure, no flaky test seen.
- ADMIN database baseline: a first run (632 passed) started before the edits of group 6 finished, so it is not a clean baseline; the run above is the definitive one, taken after the last code change. The code of group 6 does not touch SQL or the database adapters.

## Database State Verification
- CC_SUIT_TENANT_ADMIN (`cc_tenant_admin`, 20 base tables): before and after, all empty except `databasechangelog` = 24 and `databasechangeloglock` = 1.
- CC_SUIT_ADMIN (`cc_admin`, 24 base tables): before the final run and after it, identical: `country_profile` 1, `databasechangelog` 22, `databasechangeloglock` 1, `entitlement_definition` 4, `plan` 1, `plan_entitlement` 4 (seed rows); every other table 0.
- No mutation remained; nothing to restore.

## Notes
- The failed Compose attempt of group 0 (a container and a network of the branch name) was cleaned up then; this group reused the running project for TENANT_ADMIN.
