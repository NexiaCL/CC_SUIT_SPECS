# Tasks — Stack and pipeline of the ADMIN backend

Requirements: `specs/admin-platform-data-tier/spec.md`, `specs/admin-deploy-flow/spec.md`; rationale: `design.md`. Repository
`../CC_SUIT_ADMIN` (agent `cc-admin-agent`), folder `backend/`, Node 22. TDD: failing test, implementation, refactor. One step at
a time. Every group ends with `npm run typecheck`, `npm run lint` and `npm run test:unit` green. No AWS call is made.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Work on `feature/tenant-provisioning-automation` of `CC_SUIT_ADMIN` (the open branch); do not create a second one — branch `feature/tenant-provisioning-automation` is the current one
- [x] 0.2 Verify unit and database suites are green before any change (1035 unit, 622 database on 2026-12-11) — 1035 unit tests green before the change

## 1. Contract tests first (red)

- [x] 1.1 `src/deploy/templates.ts` helper that loads a CloudFormation YAML (intrinsic tags kept as nodes) — test `src/deploy/templates.test.ts` — `src/deploy/templates.ts` (plain YAML, long-form intrinsics, so no custom tags are needed)
- [x] 1.2 Failing `src/deploy/stack-template.test.ts` over every `cloudformation/template-*.yml`: PostgreSQL private and encrypted, snapshot policies, managed master password, no CIDR ingress, no default on a password-like parameter, no literal token, pipeline stages Source, Executor, Bootstrap, Layers, Functions in order, bootstrap project in the VPC — `src/deploy/stack-template.test.ts`, 13 cases per template, red first
- [x] 1.3 Failing `src/deploy/ssm-names.test.ts`: every SSM name of templates, params files, `src` and docs is under `/ccsuite/<stage>/admin/` or the existing `/ccsuite/<env>/{tenants,db-instances,platform}/`; none starts with `/cc-suit`; every `${ssm:}` of `params.dev.yml` and `params.qa.yml` has an owner — `src/deploy/ssm-names.test.ts`; owners = SSM resources of the templates plus `BOOTSTRAP_SECRETS`
- [x] 1.4 Failing `src/handlers/vpc-config.test.ts`: every function with `DB_HOST` declares `vpc` — `src/handlers/vpc-config.test.ts`, red first (api, k1Relay)

## 2. Names and the executor stack

- [x] 2.1 Homologate SSM names to `/ccsuite/<stage>/admin/<name>` in `params.dev.yml`, `params.qa.yml`, `src/handlers/serverless-config.test.ts`, `CLAUDE.md` and `docs`; make the name checks of 1.3 pass — `params.dev.yml`, `params.qa.yml` and `serverless-config.test.ts` now read `/ccsuite/<stage>/admin/<name>`; the CloudFormation stack names `cc-suit-admin-*` are not SSM and stay
- [x] 2.2 `deploy/provisioning-executor.yml` publishes its outputs and network inputs as SSM parameters (D3); `executor-policy.test.ts` stays green — six `AWS::SSM::Parameter` resources in `deploy/provisioning-executor.yml`; `executor-policy.test.ts` green

## 3. The stack template of QA

- [x] 3.1 Rewrite `cloudformation/template-qa.yml` (D1, D2, D4, D5): parameters, instance, security group, subnet group, SSM parameters, roles, CodeBuild projects, pipeline, outputs; make 1.2 pass — `cloudformation/template-qa.yml` rewritten: RDS PostgreSQL 16, two security groups, SSM parameters (`db-host`, `db-port`, `db-name`, `db-master-secret-arn`, security groups, subnets), four roles, three builds, one pipeline Source/Executor/Bootstrap/Layers/Functions; no literal credential
- [x] 3.2 Buildspecs in `backend/codebuild/` (`buildspec.bootstrap.yml`, `buildspec.layers.yml`, `buildspec.functions.yml`) referenced by the template; test that each referenced file exists — `backend/codebuild/buildspec.yaml` (functions) and `buildspec.layer.yaml` (layers), both supplied by the owner and adapted (PostgreSQL, no MySQL Liquibase, `/ccsuite` names), plus `buildspec.bootstrap.yaml`; `check-secrets.sh` ignores `- cd ../` lines of buildspecs
- [x] 3.3 (cfn-lint 1.46 in a throwaway virtualenv; first run: W3691 engine version `16` is not valid for new instances, fixed with a `VersionPostgres` parameter and a test; W3037 `tagresource` of the executor template at line 452 is older than this change and is reported, not edited) `cfn-lint` on the three templates when installed; otherwise record it as not run — `cfn-lint` 1.46 clean on `template-qa.yml` after the fix; the executor template keeps its older W3037 warning (`apigateway:TagResource` is not an action name), not edited here; test for the engine version added with the fix

- [x] 3.4 Failing tests first: the template declares certificate, custom domain and record as above (`src/deploy/stack-template.test.ts`); `serverless.yml` declares the mapping only when the stage has a domain (`src/handlers/api-domain-config.test.ts`); `api-domain-name` has an owner (`ssm-names.test.ts`) — `stack-template.test.ts` (4 new cases per template) and `src/handlers/api-domain-config.test.ts` (5), 9 red first
- [x] 3.5 Add `SubDominioApi`, `Dominio`, `ZonaHospedadaId`, the three resources, the SSM parameter `api-domain-name` and the output `ApiUrl` to `template-qa.yml`; add the mapping to `serverless.yml` and the parameter to `params.dev.yml` and `params.qa.yml` — `template-qa.yml`: parameters `Dominio`, `SubDominioApi` (default `admin-api-qa`, to confirm), `ZonaHospedadaId` (required), `ApiCertificate`, `ApiDomainName`, `ApiRecord`, SSM `api-domain-name`, output `ApiUrl`; `serverless.yml` `resources` with `ApiDomainMapping` under condition `HasApiDomain`; `params.default.yml` has `apiDomainName: ''`; `serverless print --stage local` shows the mapping off
- [x] 3.6 Check that the permissions of the roles cover the new resources (functions build: API Gateway; the person who creates the stack: ACM and Route 53) and note it in `deploy.md` — roles checked by name prefix; who creates the stack and what is not verified without AWS are in `docs/deploy.md`

## 4. Bootstrap and functions in the VPC

- [x] 4.1 Failing unit test (`src/deploy/bootstrap.test.ts`) of the bootstrap the bootstrap computes (roles, missing secrets, order) with injected SSM, Secrets Manager and database doubles — `src/deploy/bootstrap.test.ts`, 8 cases over ports (red first: module missing); `runBootstrap` in `src/deploy/bootstrap.ts`
- [x] 4.2 `scripts/bootstrap-environment.ts` and the shared role SQL (D6); idempotence test; run it twice against the Compose database and record the result — `scripts/bootstrap-environment.ts` (`npm run deploy:bootstrap`), `src/db/bootstrap-database.ts` (role SQL and database setup; `pg` stays in `src/db`), `src/db/bootstrap-database.db.test.ts` (4 cases on PostgreSQL; written together with the code, not seen red). Ran twice against a throwaway `postgres:16.16-alpine` with Liquibase 4.29.2: run 1 created 5 secrets, 3 roles, owner and 22 changesets (24 public tables); run 2 kept every secret byte for byte and applied nothing; `admin_app_tenant` logs in with the stored password. Added `db-migrator-password` to the bootstrap secrets. The local Liquibase CLI is 5.x, which refuses `LIQUIBASE_COMMAND_PASSWORD` without a licence, so the check used the pinned image through a wrapper. Not run: TLS to RDS and the master secret path (no AWS)
- [x] 4.3 Add `vpc` to `api` and `k1Relay`; make 1.4 pass; `params.local.yml` supplies empty lists so `--stage local` stays free of AWS — `api` and `k1Relay` carry `vpc` (same parameters as the worker); `params.local.yml` already supplies both lists

## 5. Docs

- [x] 5.1 Update `CC_SUIT_ADMIN/CLAUDE.md`, `docs/deploy.md` (create the stack once, then pipeline runs) and `docs/pos-platform/02-technical-architecture.md` — `CLAUDE.md` (SSM names, stage template and deploy order), `docs/deploy.md` (new) and the row of the admin API in `02-technical-architecture.md`
- [x] 5.2 Report the credentials of the old template (rotate the GitHub token and the database password) in the verification report — last section of `docs/deploy.md`: GitHub token and database password of the old template remain in the git history and must be rotated by their owners

- [x] 5.3 Push gate (found on the first push): failing tests in `tests/shared/check-shared-drift.test.ts` for the accepted list (listed difference, unlisted difference, pattern); `scripts/shared-drift-accepted.txt` with the three recorded deviations of D10; `check-shared-drift.sh` reads it; `npm run verify` passes the drift step — `npm run verify` exit 0 on Node 22 (typecheck, lint, secrets, changelog, drift with accepted deviations, 1076 unit, 626 database tests)

- [x] 5.4 Push gate, second failure (Sourcetree puts its git 2.31 before the system git 2.23 on the PATH): `tests/shared/hooks.test.ts` passes with that PATH. The helper stops using `git -c`, whose `GIT_CONFIG_PARAMETERS` the older git of the hooks cannot parse, and gives the author and committer by environment — reproduced first: 5 red with `PATH=<Sourcetree git_local/bin>:$PATH`; 8 green with that PATH and with the normal one

## 6. Review and Update Existing Unit Tests (MANDATORY)

- [x] 6.1 Run `test:unit`, `test:db`, `test:isolation` and fix any test the new files touched — unit 1075 of 1077, db 626, isolation 65; the two unit failures are guards that detect the uncommitted edit of `.githooks/pre-push` (see the step 7 report)

## 7. Step N+1: Run Unit Tests and Verify Database State (MANDATORY)

- [x] 7.1 Run unit and database suites; compare table row counts before and after; write `reports/<date>-step-7-unit-test-and-db-verification.md` — `reports/2026-12-12-step-7-unit-test-and-db-verification.md`; row counts of 24 tables identical

## 8. Step N+2: Manual Endpoint Testing with curl (MANDATORY)

- [x] 8.1 Start `npm run dev`, exercise the API again (no route changed) and write the report; state that nothing ran in AWS — `reports/2026-12-12-step-8-curl-endpoint-testing.md`; 30 calls as expected

## 9. Step N+3: E2E Testing (MANDATORY if applicable)

- [x] 9.1 Run the Playwright suite of `frontend/` and write the report — `reports/2026-12-12-step-9-e2e-browser-verification.md`; 22 of 22

## 10. Switch off the slow git gates for now (requested 2026-12-12)

- [x] 10.1 Failing tests in `tests/shared/hooks.test.ts` (switch present: failing commit and failing push go through with a notice; switch absent: enforced; `commit-msg` enforced either way); the fixture does not copy the real `DISABLED` — 4 new cases in `tests/shared/hooks.test.ts`, red first (4 failed); 14 green in `unit` with the normal PATH and 12 of the hooks file with Sourcetree's git first
- [x] 10.2 Restore `.githooks/pre-push`, add the switch to `pre-commit` and `pre-push`, create `.githooks/DISABLED` with the reason and how to enable; note it in `CLAUDE.md` and `docs/deploy.md` — `.githooks/pre-push` restored (it was commented out), switch in both hooks, `.githooks/DISABLED` created; `sh .githooks/pre-push` and `pre-commit` print the notice and exit 0

## 11. Buildspec working directory (found in the first Bootstrap run, 2026-12-12)

- [x] 11.1 Failing test in `backend/src/deploy/stack-template.test.ts`: no buildspec enters `$DIRECTORIO` with a relative `cd` in the `build` phase (must use `$CODEBUILD_SRC_DIR/$DIRECTORIO`)
- [x] 11.2 Fix `buildspec.bootstrap.yaml`, `buildspec.layer.yaml`, `buildspec.yaml`; run the unit suite and cfn-lint is untouched

## 12. Diagnosable bootstrap failure (second Bootstrap run, 2026-12-12: `bootstrap: failed (Error)` hid the cause)

- [x] 12.1 Failing tests in `backend/src/deploy/failure.test.ts` for `describeFailure(error, secrets)`: kind, `code`, message, Liquibase `stderr` tail, redaction of every secret
- [x] 12.2 Implement `src/deploy/failure.ts`; `scripts/bootstrap-environment.ts` prints it and feeds it the secret values it reads or generates; unit suite, lint, typecheck, check:secrets green

## 13. Network check before the login (third Bootstrap run, 2026-12-12: `Error: timeout expired` of the driver, 5 s, cause not visible)

- [x] 13.1 Failing tests in `backend/src/deploy/probe.test.ts` for `probeTcp(host, port, timeoutMs)` (open local port, closed port, host that does not resolve)
- [x] 13.2 Implement `src/deploy/probe.ts`; `scripts/bootstrap-environment.ts` logs its result before `connectInstanceAdmin`; unit suite, lint, typecheck, check:secrets green

## 14. Public instance in QA without a NAT (decided 2026-12-12, design D13)

- [x] 14.1 Failing tests in `backend/src/deploy/stack-template.test.ts` (parameters `BDPublica` and `CidrAccesoBD`; `PubliclyAccessible` and the CIDR rule only under the condition; `VpcConfig` of the bootstrap only under it) and in `backend/src/handlers/vpc-config.test.ts` (`params.qa.yml` gives empty lists)
- [x] 14.2 `template-qa.yml`: parameters, condition, conditional `PubliclyAccessible`, CIDR ingress and `VpcConfig`; cfn-lint clean
- [x] 14.3 `params.qa.yml`: `provisioningSecurityGroupIds: []`, `provisioningSubnetIds: []` with the reason; read in the Serverless 3 source (`compile/functions.js`) that empty lists give an empty `VpcConfig`; a real `sls package` for qa needs SSM, so it was not run
- [x] 14.4 `CLAUDE.md` and `docs/deploy.md`: QA public, production private, how to switch; unit suite, lint, typecheck, check:secrets green

## 15. Bootstrap against roles that already exist (fourth Bootstrap run, 2026-12-12: `42501 permission denied to alter role`)

- [x] 15.1 Failing tests: `backend/src/db/bootstrap-database.test.ts` (fake administrator: second run emits no forbidden keyword; drifted role stops naming the attribute) and `backend/src/deploy/failure.test.ts` (`detail` and `hint` printed, secrets hidden)
- [x] 15.2 `ensureRole` reads `pg_roles` and alters only login and password; `describeFailure` adds `detail` and `hint`; unit suite, lint, typecheck, check:secrets green; the real-database test of the roles runs when the local database is up

## 16. CORS origin of the QA console (given by the owner, 2026-12-12)

- [x] 16.1 Failing test in `backend/src/handlers/serverless-config.test.ts`: `params.qa.yml` allows exactly `https://cc-admin-qa.nexia.cl`; the other stages stay as they are
- [x] 16.2 `params.qa.yml` sets it; unit suite, lint, typecheck green

