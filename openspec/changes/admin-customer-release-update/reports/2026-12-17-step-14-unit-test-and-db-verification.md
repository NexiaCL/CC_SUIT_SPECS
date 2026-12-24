# Step 14: unit tests and database verification

## Baseline (14.1)

Local database `cc_admin` before the work and after each reset: `release_update=0 release_update_step=0 provisioning_run=0
provisioning_step=0 platform_audit=0 tenant=0`. There was no seeded tenant run.

## Commands and results

| Command (Node 22) | Result |
| --- | --- |
| `npm run test:unit` in `CC_SUIT_ADMIN/backend` | 117 suites, 1437 tests, all passed |
| `npm run verify` in `backend` (first run) | typecheck, lint, secrets, changelog and drift checks ok; unit suite ok; database suite 63 of 65 suites: **4 tests failed** in 2 suites (15 minutes) |
| fix, then `npm run test:db` | 65 suites, 748 tests, all passed (747 s) |
| `npm run verify` in `frontend` | lint ok; 42 files, 368 tests; `check-i18n` ok (291 keys); build ok; `check-build` 100.1 kB gzip of 500 kB; **`check-core-drift` fails** on `src/app/core/.DS_Store` (see below) |
| `npm run test:scripts` in `frontend` | 63 tests, all passed (seed and teardown included) |
| `npm run build` and `serverless package --stage local` | build ok; package exits 1 with "The security token included in the request is invalid" (see below) |
| `tests/scaffold/package-contents.test.ts` | 4 tests passed on the fresh zip |

## What the full verify found that the per-file runs did not

1. The tenant isolation harness did not know the new tables: `release_update` was an unregistered tenant table and
   `release_update_step` unclassified. Fixed in `tests/isolation/admin-registry.ts` (registered `release_update` with `succeeded`
   rows, because the partial unique index allows one open update; allowlisted `release_update_step` as platform-scoped). The harness
   then showed the changeset lacked the policy of `admin_migrator` that `provisioning_run` has, added to `0023-release-update.sql`
   (the changeset had not been released, so it was edited in place and the local database reset).
2. `src/http/server.db.test.ts` pinned the route table of the dev server: six routes added.

## Expectations changed on purpose (13.1)

| File | Change | Why |
| --- | --- | --- |
| `src/handlers/serverless-config.test.ts` | routes 25 to 31; `PROVISIONING_RELEASE_BUCKET` in the environment of `api` | six routes, the API reads the release bucket |
| `src/handlers/aws-roles.test.ts` | `api` may use S3 and the read-only statements are pinned; no `Put` or `Delete` on S3 or SSM | design D5 |
| `src/auth/permissions.test.ts`, `frontend/src/app/auth/permissions.spec.ts` | 13 to 14 permissions | `tenant.release.update` |
| `src/config/load-aws-config.test.ts`, `src/app/compose-aws*.test.ts` | the release bucket in the environment | the API reads it |
| `.env.example` and `.env.qa` | `RELEASES_PATH`, `RELEASE_PINS_FILE_PATH` | local adapters |
| `test-support/database/reset-data.ts`, `tests/layers/models-follow-changelog.db.test.ts` | the two tables | new tables |
| `frontend/src/app/tenants/tenant-detail.page.spec.ts` | an active tenant now answers two more requests (release and updates) | the versions panel |
| `src/http/server.db.test.ts`, `tests/isolation/admin-registry.ts` | routes and tables | see above |

The specs of the provisioning panel and the run engine suites were not edited and stay green after the extraction of the shared
step list and of `step-engine.ts`.

## Things that are not from this change

- `frontend/src/app/core/.DS_Store` (macOS, untracked, ignored by git, dated 9 Dec) makes `check-core-drift` fail, so
  `npm run verify` of the console exits 1. Everything else in that script passes. The file was not deleted.
- `npx serverless package --stage local` exits 1 with an invalid-token error on this machine, also with the `serverless.yml` of the
  last commit and with dummy credentials. The zip is written and its contents test passes.

## Database comparison and cleanup (14.4)

After the runs the database was reset (`npm run db:reset`) and the counts of the baseline were read again: all zero. `backend/.local`,
`frontend/test-results` and `frontend/playwright-report` were removed. Audit rows are append-only; the reset drops the whole
local database, nothing was deleted through the application roles.
