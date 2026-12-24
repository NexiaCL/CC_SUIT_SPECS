# Step 10 Report - Unit Tests and Database Verification (Part A, CC_SUIT_ADMIN)

- Date: 2026-12-03
- Change: pos-serverless-v3-alignment (tasks A0 to A10)
- Agent: cc-admin-agent (factory job 018-serverless-v3-admin), branch `factory/018-serverless-v3-admin`

## Setup (A0)

- Branch: the worktree branch `factory/018-serverless-v3-admin` is used (no second branch). `git status` clean at the start.
- Environment: Node v22.22.3, `COMPOSE_PROJECT_NAME=job018-admin`, default ports 55432 and 56432 (checked free with `lsof`), `GIT_*` variables unset, AWS variables unset.
- Baseline before any change (`npm run verify` steps run one by one with `--maxWorkers=2` for unit and `--runInBand` for db, because Docker has 6 GB and two other jobs run): typecheck, lint, check:secrets, check:changelog and shared drift green; unit 39 suites, 414 tests; db 37 suites, 427 tests.
- Route table: `ALL_ROUTES` has 23 routes (the list of design D12 in `src/http/server.db.test.ts`). Handlers before the change: none (no Lambda entry point). Files confirmed: `src/app/routes.ts`, `src/http/server.ts`, `scripts/relay-once.ts`, `src/events/relay.ts`, `src/events/relay-command.ts`, `src/app/compose.ts` (`createRuntime`).

## Commands Executed

```
$ node scripts/check-node-major.mjs
exit: 0
$ npm run typecheck

> cc-suit-admin@0.1.0 typecheck
> tsc --noEmit -p tsconfig.json

exit: 0
$ npm run lint

> cc-suit-admin@0.1.0 lint
> eslint .

exit: 0
$ npm run check:secrets

> cc-suit-admin@0.1.0 check:secrets
> bash scripts/check-secrets.sh

check-secrets: ok
exit: 0
$ npm run check:changelog

> cc-suit-admin@0.1.0 check:changelog
> node scripts/check-changelog.mjs

check-changelog: ok
exit: 0
$ bash scripts/check-shared-drift.sh
check-shared-drift: warning: sibling ../CC_SUIT_MAESTRA not found, skipped
check-shared-drift: warning: sibling ../CC_SUIT_TENANT_ADMIN not found, skipped
exit: 0
$ npm run check:package

> cc-suit-admin@0.1.0 build
> tsc -p tsconfig.build.json

check-handlers-built: api -> dist/src/handlers/api.handler ok
check-handlers-built: k1Relay -> dist/src/handlers/relay.handler ok
exit: 0
$ npx jest --selectProjects unit --maxWorkers=2 --runInBand=false
PASS unit test-support/tenant-isolation/__tests__/pooler-and-report.test.ts
PASS unit test-support/audit-scan.test.ts

Test Suites: 50 passed, 50 total
Tests:       548 passed, 548 total
Snapshots:   0 total
Time:        28.365 s, estimated 62 s
Ran all test suites.
$ npx jest --selectProjects unit --maxWorkers=2 src/handlers
PASS unit src/handlers/api.test.ts
PASS unit src/handlers/serverless-config.test.ts
PASS unit src/handlers/relay.test.ts
PASS unit src/handlers/runtime.test.ts
PASS unit src/handlers/http-api-events.test.ts
PASS unit src/handlers/http-api-adapter.test.ts
PASS unit src/handlers/once.test.ts
Test Suites: 7 passed, 7 total
Tests:       97 passed, 97 total
```

```
$ npx jest --selectProjects db --runInBand
Test Suites: 38 passed, 38 total
Tests:       430 passed, 430 total
Time:        363.675 s

real	6m13.294s
user	0m36.530s
sys	0m9.542s
```

Also run during the work (targeted): `npx jest --selectProjects unit --runTestsByPath src/handlers/serverless-config.test.ts` and the other new test files, `npx jest --selectProjects db --runInBand --runTestsByPath src/http/server.db.test.ts src/app/compose.db.test.ts src/app/role-wiring.db.test.ts src/handlers/relay.db.test.ts` (all passed), and `bash scripts/check-shared-drift.sh <primary MAESTRA> <primary TENANT_ADMIN>` (identical to both; the worktree has no siblings, so the default run only prints warnings).

## Unit Test Results

- Targeted tests (`src/handlers`): 7 suites, 97 tests passed, 0 failed, 0 skipped.
- Full unit project: 50 suites, 548 tests passed, 0 failed, 0 skipped (baseline 39 suites, 414 tests; +11 suites, +134 tests). The `tests/scaffold/package-contents.test.ts` suite ran against the real zip: 4 passed.
- Full db project: 38 suites, 430 tests passed, 0 failed, 0 skipped (baseline 37 suites, 427 tests; +1 suite `src/handlers/relay.db.test.ts`, +3 tests). Runtime 363 s with `--runInBand`.
- Unchanged expectations: `src/http/server.db.test.ts` (only the construction `createHttpServer(createApiHandler(...))` changed, A9.2), `src/app/compose.db.test.ts`, `src/app/role-wiring.db.test.ts`, `src/app/role-wiring.test.ts` pass.
- Flaky tests: none seen. No retries.
- Notes: the TDD order was strict for the config, body, adapter, api handler, harness and parity tests (failing run seen first). For `runtime.ts`, `once.ts`, `relay.ts`, `check-handlers-built.mjs` and `package-contents` the test file and the implementation were written in the same step, and the failing run was seen only for the missing module. `check:package`, `check:secrets` and lint caught two defects on the way (a connection-string-shaped literal in a test, and a missing `node_modules` in the first zip).

## Database State Verification

- Pre-test baseline (superuser `psql`, all `public` tables): every functional table 0 rows (`tenant`, `identity_user`, `platform_user`, `outbox_event`, `platform_audit`, `signing_key`, `refresh_token`, `invitation`, `change_request`, `support_access_grant`, `tenant_entitlement`); reference data `country_profile` 1, `plan` 1, `plan_entitlement` 4, `entitlement_definition` 4; `databasechangelog` 17; `databasechangeloglock` 1; roles `admin_app_platform,admin_app_tenant,admin_migrator`.
- Post-test validation: identical to the baseline (`diff` of the full listing is empty), after the db project and after the curl run (with `npm run db:reset` after the curl run).
- State restored: Yes
- Restoration actions: `npm run db:reset` after the manual curl run (step 11). The db project cleans up its own rows.

Baseline listing:

```
rows:public.change_request=0
rows:public.country_profile=1
rows:public.databasechangelog=17
rows:public.databasechangeloglock=1
rows:public.entitlement_definition=4
rows:public.identity_user=0
rows:public.invitation=0
rows:public.outbox_event=0
rows:public.plan=1
rows:public.plan_entitlement=4
rows:public.platform_audit=0
rows:public.platform_user=0
rows:public.platform_user_role=0
rows:public.refresh_token=0
rows:public.signing_key=0
rows:public.support_access_grant=0
rows:public.tenant=0
rows:public.tenant_entitlement=0
roles:admin_app_platform,admin_app_tenant,admin_migrator
```

Post-test listing: identical.

## Outcome

- Step 10 status: PASS
- Blocking issues: none
