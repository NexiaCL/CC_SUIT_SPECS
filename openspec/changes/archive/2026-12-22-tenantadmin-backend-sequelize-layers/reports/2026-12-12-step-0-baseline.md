# Step 0 Report - Baseline before the restructure

- Date: 2026-12-12
- Change: tenantadmin-backend-sequelize-layers
- Agent: cc-tenant-admin-agent
- Repository: `CC_SUIT_TENANT_ADMIN`, branch `feature/tenant-provisioning-automation` (HEAD `421087e`)

## Git state found
- Modified: `web/package-lock.json` (package name `cc-suit-tenant-admin-console` and an `engines` block; the lock lagged `package.json`, harmless).
- Untracked: `web/cloudformation/template.qa.yml` (S3 + private bucket + CloudFront OAC + optional CodePipeline/CodeBuild for the console) and `web/codebuild/buildspec.qa.yml` (`npm ci`, build, `aws s3 sync dist/web/browser`, CloudFront invalidation). They are the release pipeline of the console. Kept: the folder moves with `git mv web frontend`, the template parameter `RutaWeb` defaults to `web` and is changed to `frontend`.
- Stale folders on disk, all ignored by git (`git check-ignore`): `.serverless`, `dist`, `.local`, `web/playwright-report`, `web/test-results`, `web/dist`.

## Commands executed (Node v22.22.3)
- `bash scripts/compose.sh --profile pooler up -d --pull never --wait` and `npm run db:migrate` (24 changesets)
- `npm run typecheck`, `npm run lint`, `npm run test:unit`, `npm run test:db`, `npx serverless package --stage local`

## Results
- typecheck: exit 0. lint: exit 0.
- unit: 113 suites passed, 1 skipped; 1462 tests passed, 7 skipped.
- db: 75 suites, 838 tests passed.
- `serverless package --stage local`: "Service packaged (19s)", one deprecation notice from the framework.

## Row counts before (public schema, default contexts; probe tables exist only while the DB tests run)
`databasechangelog=24`, `databasechangeloglock=1`, every other table (18) `= 0`:
enrolment_attempt, enrolment_cap_counter, fleet_liveness_transition, fleet_node_state, fleet_propagation_sample, fleet_setting,
fleet_store_head, processed_event, rejected_event, source_lockout, store, store_audit, store_event, tenant_ref, terminal,
terminal_audit, terminal_event, terminal_pin_lookup.

## Outcome
- Step 0 status: PASS. Blocking issues: none.
