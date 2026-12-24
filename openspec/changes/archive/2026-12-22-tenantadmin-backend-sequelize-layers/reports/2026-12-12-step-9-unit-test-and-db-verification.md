# Step 9 Report - Unit Tests and Database Verification

- Date: 2026-12-12
- Change: tenantadmin-backend-sequelize-layers
- Agent: cc-tenant-admin-agent

## Commands Executed (Node v22.22.3, from `CC_SUIT_TENANT_ADMIN/backend`)
- `bash scripts/compose.sh --profile pooler up -d --pull never --wait`, `npm run db:migrate`
- targeted: `npx jest --selectProjects db --runInBand --testPathPattern "tests/layers|append-events|record-audit|record-terminal"`, then `enrolment/(exchange|orphan|caps|limits)`, `app/runtime|server-raw`, `k1|fleet-helpers|propagation.db|history.db`
- required suite: `npm run verify` = node major, typecheck, lint, check:secrets, check:changelog, check:frontend-isolation, check-shared-drift, `test:unit`, `test:db`
- `npm run test:isolation` is a subset of `test:db` and ran inside it (PoC-2 and store-registry concurrency suites).

## Results
- Targeted tests: all green after the fixes listed below.
- `npm run verify`: exit 0. Unit 116 suites passed, 1 skipped; 1523 tests passed, 5 skipped (the customer-template contract suite runs only when `.serverless/` exists and ran in the earlier targeted run). DB 80 suites, 878 tests passed. Baseline was unit 1462 (+7 skipped) and DB 838.
- Failures met on the way (all fixed, none hidden): first full DB run 470 failed with one cause (Sequelize validates NOT NULL before an insert; the models needed `defaultValue`); timing-oracle and orphan-credential tests failed because the SQL spy read no SQL (fixed, see design findings); `runtime.db.test` failed because the handler now closes the runtime it is given; `port-literals` scanned the new `dist-dev`/`dist-release`; `check-secrets` flagged `provision-database.sh` (same defect exists in MAESTRA); one flaky unit run of `http-master-feed.test.ts` passed on rerun and in the final runs.
- Frontend: `npm run verify` exit 0 (lint, 245 Vitest tests, i18n, core drift own manifest, build, build check). Playwright: first run 25 passed and 2 failed (one was the restart spec that still launched `dist/scripts/dev-server.js`, the other `errors.spec` Retry, transient); after fixing the path the full run was **27 passed** against the real harness on the Sequelize backend.

## Database State Verification
- Pre-test baseline (step 0): every table 0 rows except `databasechangelog` 24 and `databasechangeloglock` 1.
- Post-test (after `verify`, which also ran the Playwright teardown earlier): identical, `diff` of the two counts is empty.
- State restored: Yes (tests clean their own rows; Playwright `db:reset` ran in its teardown and the changelog was re-applied with `db:migrate`).

## Outcome
- Step 9 status: PASS. Blocking issues: none for this step.
