# Step 7 Report - Unit Tests and Database Verification

- Date: 2026-12-12
- Change: admin-backend-serverless-deploy
- Agent: Claude (Sonnet 5.5), Node 22.22.3

## Commands Executed
- `npm run typecheck`, `npm run lint`, `npm run check:secrets`, `npm run check:changelog`: clean.
- `npx jest --selectProjects unit`, `npx jest --selectProjects db --runInBand`, `npm run test:isolation` (from `CC_SUIT_ADMIN/backend`).
- `npm run verify` on 2026-12-11 (before the engine-version parameter and the docs): exit 0 with 1076 unit and 626 database tests, and the drift check
  reporting the three recorded deviations as accepted.
- `cfn-lint` 1.46 (throwaway virtualenv) on `cloudformation/template-qa.yml` and `deploy/provisioning-executor.yml`.
- Local checks of the bootstrap on a throwaway `postgres:16.16-alpine` (see task 4.2).

## Unit Test Results
| Project | Suites | Tests |
| --- | --- | --- |
| unit | 93 of 95 pass | 1075 of 1077 pass |
| db | 58 of 58 | 626 of 626 |
| isolation | 6 of 6 | 65 of 65 |

The two unit failures are `tests/scaffold/pre-push-database-down.test.ts` and the case "pre-push runs verify and blocks the push" of
`tests/shared/hooks.test.ts`. They are not regressions of this change: at 09:56 on 2026-12-12 the two lines of
`.githooks/pre-push` (the `cd` into `backend/` and `exec npm run --silent verify`) were commented out in the working tree, uncommitted,
and the tests exist to catch exactly that. Both pass with the original hook (they passed in the `verify` run of 2026-12-11).
The hook was left as found: it is the owner's edit.

New tests of this change: `src/deploy/{stack-template,ssm-names,bootstrap}.test.ts`, `src/handlers/{vpc-config,api-domain-config}.test.ts`,
`src/db/bootstrap-database.db.test.ts`, four cases in `tests/shared/check-shared-drift.test.ts`, and the git identity by environment in
`tests/shared/hooks.test.ts`.

## Database State Verification
The Docker containers of the unit were gone on 2026-12-12 (morning); `npm run db:up` recreated them and `npm run db:reset` rebuilt the
schema (the `public` schema was not owned by `admin_migrator`). Rows of every public table (24 tables) were counted before and after
the three suites and after the curl and Playwright runs: identical each time (country_profile 1, entitlement_definition 4, plan 1,
plan_entitlement 4, databasechangelog 22, databasechangeloglock 1, the rest 0).

## cfn-lint
- `template-qa.yml`: W3691 (engine version `16` cannot create new instances) fixed with the `VersionPostgres` parameter (`16.13`); clean afterwards.
- `provisioning-executor.yml`: W3037 at line 452 (`tagresource` is not an API Gateway action name). Older than this change; not edited.

## Outcome
Passed, with the two hook tests failing because of the uncommitted edit of `.githooks/pre-push`. Nothing ran in AWS.
