# Step 5 Report - Unit Tests and Database Verification

- Date: 2026-12-11
- Change: admin-backend-sequelize-layers
- Agent: Claude (Sonnet 5.5), Node 22.22.3

## Commands Executed
- `npm run typecheck`, `npm run lint`, `npm run check:secrets`, `npm run check:changelog` (all ok)
- `npx jest --selectProjects unit`
- `npx jest --selectProjects db --runInBand`
- `npm run test:isolation`
- `npm run verify` as a whole (see Exceptions)

## Results
| Suite | Suites | Tests | Failed |
| --- | --- | --- | --- |
| unit | 90 | 1035 | 0 |
| db | 57 | 622 | 0 |
| isolation (subset of db) | 6 | 65 | 0 |

The database suites run the stores of every group through the Sequelize models; the row-level security harness
(`tests/isolation`) is green, so tenant isolation did not change.

## Database pre/post comparison (database `cc_admin`, schema `public`)
| Table | Before | After |
| --- | --- | --- |
| change_request | 0 | 0 |
| country_profile | 1 | 1 |
| databasechangelog | 22 | 22 |
| databasechangeloglock | 1 | 1 |
| entitlement_definition | 4 | 4 |
| fleet_migration_result | 0 | 0 |
| fleet_migration_run | 0 | 0 |
| identity_user | 0 | 0 |
| invitation | 0 | 0 |
| outbox_event | 0 | 0 |
| plan | 1 | 1 |
| plan_entitlement | 4 | 4 |
| platform_audit | 0 | 0 |
| platform_user | 0 | 0 |
| platform_user_role | 0 | 0 |
| provisioning_run | 0 | 0 |
| provisioning_step | 0 | 0 |
| refresh_token | 0 | 0 |
| signin_throttle | 0 | 0 |
| signing_key | 0 | 0 |
| support_access_grant | 0 | 0 |
| tenant | 0 | 0 |
| tenant_database | 0 | 0 |
| tenant_entitlement | 0 | 0 |

No row changed: the suites create their data in throwaway tenants and clean up. No restoration was needed.

## Exceptions
- `npm run verify` stops at `check-shared-drift.sh`: this unit differs from `CC_SUIT_MAESTRA` and
  `CC_SUIT_TENANT_ADMIN` in `scripts/check-secrets.sh`, `eslint.config.mjs`, `jest.config.cjs` and the git hooks
  (now at the repository root). The deviation is the one accepted in design D7 until those units follow. Every
  other gate of `verify` was run by hand and passed.
- `scripts/check-secrets.sh` now lets the layers and `--prefix ../frontend` use parent paths: both stay inside this
  repository.
- Node 18 (the shell default) fails 2 unit tests (`check-node-major`, one `server.test` case); Node 22 passes all.
