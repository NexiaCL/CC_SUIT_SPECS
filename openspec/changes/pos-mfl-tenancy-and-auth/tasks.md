# Tasks: MFL tenancy and auth (M03)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane L4, wave 1 (first of M03, M04). Owned paths: see `proposal.md`.
Reports go to `openspec/changes/pos-mfl-tenancy-and-auth/reports/` of the specs workspace.
Test and fixture paths written without a prefix (for example `tests/...`) are relative to the package or service of the task, inside the owned paths; the root `tests/**` and `scripts/**` belong to lane 0B except where the owned paths say otherwise.
Docker rules: every Docker or database command goes through `scripts/with-docker-slot.sh`; project name `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`; ports from the environment with defaults (database 55436, PgBouncer 56436, fiscal-config 3400), bound to `127.0.0.1`; database `mfl_fiscal` and role `mfl_fiscal_app` only. Jest `--maxWorkers=2`, database tests `--runInBand`. Tests that run `git` drop every `GIT_*` variable. No lockfile commit from the lane.
Serverless 3.40.0 lessons: per-stage params files, no `${ssm:}` in the main file, SQS option `functionResponseType` (none here), CORS `exposedResponseHeaders`, `package.patterns` `dist/src/**`.
Key hygiene: the service signing key and every test key are generated at run time; nothing secret is committed.
Frozen inputs read only: E1, E7b, E6 changes by name; siblings; `vendor/k1`, `vendor/k2` (E6 mechanism, orchestrator copy at the end of wave 0).

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the factory worktree branch (`factory/027-L4`) or create `feature/pos-mfl-tenancy-and-auth` from the wave base
- [x] 0.2 Verify `git branch --show-current` and a clean `git status`
- [x] 0.3 Confirm the E6 mechanism and the orchestrator copy commit (S-1 amendment A-20, end of wave 0 after E1 merges) are on the branch: `vendor/k1/` and `vendor/k2/` are populated (no `PENDING` marker), `VENDOR_MANIFEST.sha256` lists them and a green `bash scripts/check-vendor-drift.sh`. If a folder is still `PENDING`, stop and report to the orchestrator (do not create, copy or edit `vendor/**` or the drift script in this lane)
- [x] 0.4 Confirm TENANT_ADMIN is on `main` after E2 (`git -C ../CC_SUIT_TENANT_ADMIN log --oneline -1`), record the commit for `PROVENANCE.json`
- [x] 0.5 Check ports 55436, 56436 and 3400 are free (`nc -z 127.0.0.1 <port>` fails); start the database through the slot script and record the baseline (databases, roles, 0 user tables in `mfl_fiscal`)

## 1. cloud-kit plumbing (copy, then adapt)

- [x] 1.1 Write failing test `packages/cloud-kit/tests/provenance.test.ts`: every non-test file has the header and a `PROVENANCE.json` entry; the sibling-moved case warns without failing
- [x] 1.2 Copy the files of `proposal.md` (http 7, db 4, auth 3, config 2) with `cp -p` from `../CC_SUIT_TENANT_ADMIN/src/...`; add the header line; write `PROVENANCE.json` with a throwaway script (not committed); make 1.1 pass
- [x] 1.3 Write failing tests for the error envelope (unexpected throw, correlation id, `no-store`, body caps 1,048,576 and the 4,194,304 override); adapt `router.ts` and `types.ts`; make pass
- [x] 1.4 Write failing tests for `withTenant` (invalid id rejected before any query, parameterised `set_config`, concurrent tenants database test); adapt `tenant-transaction.ts`; make pass
- [x] 1.5 Write failing tests for `toLambdaHandler` (API Gateway v2 event in, v2 result out, base64 body, header case); write `lambda/` ; make pass
- [x] 1.6 Refactor: remove TENANT_ADMIN names (terminal, store) from comments and types; run `typecheck`, `lint`

## 2. Token verification

- [x] 2.1 Write failing tests for the user verifier with the golden tokens of `vendor/k2/` (golden token, seven single-fault variants, device token on a user route)
- [x] 2.2 Write the user verifier (adapt `verify-tenant-token.ts`); make pass
- [x] 2.3 Write failing tests for the device verifier (golden terminal and branch-server tokens, node type not accepted, path identity, role and node type disagree, `generation` 0, missing `cnf.jkt`)
- [x] 2.4 Write the device verifier; make pass
- [x] 2.5 Write failing tests for the JWKS client with a local fake server (https-only rule, 3,000 ms timeout, 65,537-byte answer, 100 unknown-`kid` requests give at most one refetch, stale-while-error 1,200 s, rotation window); fake clock
- [x] 2.6 Write the JWKS client (adapt `jwks-key-set` pattern of `../CC_SUIT_MAESTRA/src/auth/jwks-key-set.ts` after E2: https only, timeout, size cap); make pass
- [x] 2.7 Write failing role matrix test (39 cells: 17 allowed, 22 `FORBIDDEN`) and the no-role case; write `permissions.ts` and `requirePermission`; make pass
- [x] 2.8 Write failing log-scan test: no token, no `Authorization` header and no JWKS body in any log line of the verifiers; make pass

## 3. Database: roles, tables, harness

- [x] 3.1 Write failing database test `services/fiscal-config/src/db/schema.db.test.ts`: tables `tenant_state` and `k1_event_seen` exist with the columns of `design.md` D4, `relrowsecurity` and `relforcerowsecurity` true, policies for both roles
- [x] 3.2 Write changesets `core/0001-tenant-state.sql` and `core/0002-k1-event-seen.sql` from the tenant-table template (author from `package.json`), grants of `design.md` D6; update `ranges.json` check; run `db:migrate` twice through the slot script and confirm the second run applies nothing
- [x] 3.3 Write the harness registration `services/fiscal-config/test-support/isolation.registry.ts` (row factories, role `mfl_fiscal_app`); failing audit test first (unregistered table fails, leaky runner fails); make the isolation suite pass with `--runInBand`
- [x] 3.4 Write failing test: `mfl_fiscal_app` cannot `DELETE FROM tenant_state` or `UPDATE` `k1_event_seen`

## 4. K1 consumer

- [x] 4.1 Write failing unit tests for `decideTenantEvent` (duplicate, stale, unknown tenant, each of the four events) from the golden events of `vendor/k1/`
- [x] 4.2 Copy and adapt `parse-k1-envelope.ts` and `decide-tenant-event.ts` into `packages/cloud-kit/src/k1/` (header and `PROVENANCE.json` entry); make 4.1 pass
- [x] 4.3 Write failing database tests for `handleK1Batch` (activation creates the row, replay twice with the replay kit, out of order, unknown tenant rejected and logged without payload, hook runs once and its failure rolls back)
- [x] 4.4 Write `handle-k1-batch.ts` over the `TenantStateStore` port in `packages/cloud-kit/src/k1/`, the PostgreSQL store, `hooks.ts` (empty `onTenantActivated`), the JSONL source adapter and the `K1CatchUpSource` port with a fake in `services/fiscal-config/src/k1/`; make 4.3 pass
- [x] 4.5 Write failing tests for `requireActiveTenant` (no row, suspended, reinstated) and wire it into the router middleware; make pass; `GET /health` stays open

## 5. Service credentials

- [x] 5.1 Write failing tests for `mintInstanceCredential` and `verifyInstanceCredential` (A-23: mint and verify for the three rows of design D5, lifetime 2,592,000 for each audience, unknown scope, scope of the other audience, two audiences in one credential rejected, audience mismatch both ways `UNAUTHENTICATED`, kind mismatch `SCOPE_VIOLATION`, six cross-use combinations, missing scope, expired, wrong key, private member in the JWKS, log scan)
- [x] 5.2 Write `service-credential/` in cloud-kit and `credentials/` in fiscal-config, the key port with an in-memory fake, and the CLI `credential:mint --audience`; make pass
- [x] 5.3 Check that the CLI prints the credential once and writes no file (test with a temporary working directory)

## 6. Service shell and Serverless

- [x] 6.1 Write failing test for the dev server on 3400 (`GET /health` 200, unknown route 404 envelope, unauthenticated protected stub route 401)
- [x] 6.2 Write `src/dev-server.ts`, `src/handlers/api.ts` and `serverless.yml` with `params/local.yml`; make pass (orchestrator fix: `api` function `ANY /{proxy+}` wired, esbuild bundle in `scripts/build-service.mjs`; `tests/services/serverless.test.ts` 35 passed)
- [x] 6.3 Write failing test: `serverless package --stage local` succeeds with no credentials and the package listing contains no test file, `.env` or key file; run it; make pass (`tests/services/serverless-package.test.ts` covers fiscal-config, cloud-instance, outbox, plus the bundle check: no `require` of `@cc-suit/*` or `pg` in `api.js`)
- [x] 6.4 Refactor; run `typecheck`, `lint`, `check:secrets`, `check:no-key-deps`, `scripts/check-lane-ownership.mjs L4`

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [x] 7.1 List the tests that exist after the groups above and map each to a scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones
- [x] 7.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name or on a `GIT_*` variable (tests that run `git` drop every `GIT_*` variable from the child environment)
- [x] 7.3 Mutation spot check: break the behaviour named in the first scenario of each spec (one line each) and confirm the matching test fails; restore

## 8. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 8.1 Prepare: start the MFL database container through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`, ports from the environment, bound to `127.0.0.1`); capture the baseline (databases, roles, user tables per owned database)
- [x] 8.2 Run the targeted tests of this change first (`npm test -w <workspace> -- --maxWorkers=2`, database tests with `--runInBand`) and record passed, failed and skipped
- [x] 8.3 Run `npm run verify` of `../CC_SUIT_MFL` (Jest `--maxWorkers=2`, Docker steps through the slot script) and record totals, runtime and flaky tests
- [x] 8.4 Verify the post-test state equals the baseline (same databases, roles and tables; the isolation harness drops its probe tables); restore and document any difference
- [x] 8.5 Tear down with `npm run db:destroy`; confirm `docker ps -a` and `docker volume ls` list no `027-cc-suit-mfl` resource
- [x] 8.6 Write the report `openspec/changes/pos-mfl-tenancy-and-auth/reports/YYYY-MM-DD-step-8-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup)
- [x] 8.7 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: `GET /health` and the dev-server protected stub of `services/fiscal-config` (port 3400). Business routes come with M04.

- [x] 9.1 Start the dev server on `127.0.0.1:3400` against the `mfl_fiscal` database through the slot script
- [x] 9.2 `curl -i http://127.0.0.1:3400/health` returns 200 `{"status":"ok"}` with `Cache-Control: no-store`
- [x] 9.3 `curl -i http://127.0.0.1:3400/v1/ping` (a stub protected route used by the tests) returns 401 with the error envelope and an `X-Correlation-Id` header; with a golden user token of a suspended test tenant returns 403 `TENANT_SUSPENDED`, with an active tenant returns 200 (tokens are generated by the test helper at run time, never pasted into the report)
- [x] 9.4 `curl -i -H "X-Correlation-Id: abc-1" http://127.0.0.1:3400/nope` returns 404 with the envelope and the echoed id; a 1,048,577-byte POST returns 413
- [x] 9.5 Restore the database state (the stub tenant rows are removed by the harness reset) and record commands and statuses, with no token text, in the report

## 10. E2E Testing with Playwright MCP

- [x] 10.1 Record N/A: no user interface in this change. Console Playwright runs belong to M13 and wave 6 (P23)

## 11. Update Technical Documentation (MANDATORY)

- [x] 11.1 Update the two READMEs `packages/cloud-kit/README.md` and `services/fiscal-config/README.md` (provenance, JWKS limits, credential mint runbook, key rotation; `docs/**` belongs to lane 0B) with commands copy-pasted from a green run
- [x] 11.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [x] 11.3 Run `openspec validate pos-mfl-tenancy-and-auth --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit
