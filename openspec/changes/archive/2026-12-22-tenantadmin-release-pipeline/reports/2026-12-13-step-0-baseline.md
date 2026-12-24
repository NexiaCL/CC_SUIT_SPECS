# Step 0 Report - Baseline

- Date: 2026-12-13
- Change: tenantadmin-release-pipeline
- Agent: Claude (main session; no code changed)

## Branch
- `CC_SUIT_TENANT_ADMIN`: created `feature/tenantadmin-release-pipeline` from `develop` (the task said `feature/tenant-provisioning-automation`; the checkout was on `develop`). The 27 uncommitted entries of the working tree (`backend/deploy/`, layers, `frontend/cloudformation/`, tests) travel with the branch.
- `CC_SUIT_ADMIN`: not created yet; it is created when group 6 starts.

## Commands Executed (Node 22.22.3, `backend/`)
- `npm run typecheck` - exit 0
- `npm run lint` - exit 0
- `npm run test:unit`
- `COMPOSE_PROJECT_NAME=tadmin-feature-tenant-provisioning-automation npm run test:db`

## Results
- Unit: 116 suites run (1 skipped), 1528 tests: 1521 passed, 5 skipped, **2 failed**.
- Database: 80 suites, 878 tests, all passed, 291 s.

## Known failures (not caused by this change)
- `tests/shared/hooks.test.ts`: "refuses a commit that stages a failing unit test" and "pre-push runs verify and blocks the push when it fails". `.githooks/DISABLED` (committed in `700988f`, decision of 2026-12-12) switches the pre-commit and pre-push checks off, and these two tests expect them to block. Left as is; the owner decides whether to adapt the tests or restore the hooks.

## Environment notes
- The shell default is Node 18; Node 22.22.3 was put on `PATH` from `~/.nvm/versions/node/v22.22.3/bin` (`nvm` is not sourced in this shell).
- The Compose project name derives from the branch, so the new branch tried to start its own database and hit the port 55434 held by the running one (`tadmin-feature-tenant-provisioning-automation`). The failed attempt left a container and a network of the new name; both were removed. The suite was run with `COMPOSE_PROJECT_NAME=tadmin-feature-tenant-provisioning-automation` to reuse the running database.

## Database State (before any change)
- 20 base tables in `cc_tenant_admin`; all empty except `public.databasechangelog` = 24 and `public.databasechangeloglock` = 1.
- Re-checked after the suite: identical (the suite cleans up after itself).

## Template of the console (task 0.3)
- `frontend/cloudformation/template.qa.yml` is the site stack of the console (S3 + CloudFront + optional CodePipeline) and is also what the web release publishes unchanged as `web/<version>/template.yml`.
- SHA-256 before the change: `27ca1cd804f5c7585e0b903d29a559cfe8ae24643a1cec824310d2bb279a22c4`. The file is staged in git (status `A`), not yet committed.
