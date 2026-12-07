# Tasks: MFL cloud instance (M07)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time. Every table has three parts: failing database test, Liquibase changeset (copy or template), harness registration.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane L11, wave 3. Owned paths: see `proposal.md`.
Reports go to `openspec/changes/pos-mfl-cloud-instance/reports/` of the specs workspace.
Test and fixture paths written without a prefix (for example `tests/...`) are relative to the package or service of the task, inside the owned paths; the root `tests/**` and `scripts/**` belong to lane 0B except where the owned paths say otherwise.
Docker rules: slot script for every Docker or database command; `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`; ports from the environment (database 55436, cloud instance 3402) on `127.0.0.1`; database `mfl_cloud`; Jest `--maxWorkers=2`, database and contention tests `--runInBand` (at most 50 connections); tests that run `git` drop every `GIT_*` variable; no lockfile commit from the lane (new dependencies: `@aws-sdk/client-kms` exact pin at build, report it).
Serverless 3.40.0 lessons: per-stage params only for the selected stage, no `${ssm:}` in the main file, `exposedResponseHeaders`, `package.patterns` `dist/src/**`, SQS option `functionResponseType` (none here).
Key hygiene: test keys, certificates, CAFs are generated at run time; nothing secret is committed or pasted. No test calls AWS.
Frozen inputs read only: E7, E7b (D5: the cloud instance receives no delivery), E6, M03, M04, M05, M06 changes by name. `src/extensions/**` and `openapi/**` are not edited.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the factory worktree branch (`factory/027-L11`) or create `feature/pos-mfl-cloud-instance` from the wave base
- [ ] 0.2 Verify `git branch --show-current` and a clean `git status`
- [ ] 0.3 Confirm wave 2 is merged (`PgSigningStore`, `assertSchemaEqualsCanonical`, M04 `cloud-kit/src/envelope`, M03 `cloud-kit/src/k1`)
- [ ] 0.4 Check ports 3402 and 55436 are free; start the database through the slot script; record the baseline (databases, roles, 0 user tables in `mfl_cloud`)

## 1. Database

- [ ] 1.1 Write failing tests: `mfl_cloud` schema equals the canonical files; the changelog files are byte copies (hash comparison with `packages/mfl-core/src/pg/schema/`); the K1 tables equal the M03 changesets
- [ ] 1.2 Copy the files with `cp -p` into `services/cloud-instance/db/changelog/{core,audit}/` with the numbers of `design.md` D3; run `db:migrate` twice; make pass
- [ ] 1.3 Write failing tests for `custody_item` and `rate_window` (columns, pk, forced RLS, grants) and for the roles `mfl_cloud_app` and `mfl_cloud_relay`; write changesets `core/0012`, `core/0013`; register all tables in the harness; the relay role as platform-scoped SELECT on `tenant_state`; make the isolation suite pass with `--runInBand`

## 2. Envelope-KMS custody

- [ ] 2.1 Write failing tests with `FakeKeyWrap`: round trip and signing with the Chile plug-in, moved blob, encryption context passed by the AWS adapter (client mocked at the port), at-rest and log scans, tenant without material, export-member scan
- [ ] 2.2 Implement `EnvelopeKmsCustody` over M04 `EnvelopeCipher`, `KeyWrapService` and the `AwsKmsKeyWrap` adapter (SDK client injected, never constructed in tests); make pass
- [ ] 2.3 Write failing tests for memory rules (10 unwraps with cache 0; 1 then 2 with cache 300 and a fake clock; zeroed buffer; no plaintext cache); implement; make pass
- [ ] 2.4 Write failing tests for `importItems` with blobs produced by the M04 `EnvelopeCipher` (zero KMS `Decrypt` calls at import, signing works, refusals: other tenant AAD, other purpose, altered wrapped key, fingerprint mismatch at first use; JWE delivery refused; revocation and rotation items)
- [ ] 2.5 Implement `importItems`, the `EnvelopeItem` type shared with the provisioning port and the refusal of `install`; make pass

## 3. Handlers and adapters

- [ ] 3.1 Write failing tests for the handler (golden terminal token, four refusals, unknown operation, 413, health with 121st call, cross-tenant consult) using API Gateway v2 events; implement `src/handlers/api.ts` with `toLambdaHandler`, device verifier, `requireActiveTenant`, `withTenant`, per-request engine
- [ ] 3.2 Wire the cloud K1 consumer (cloud-kit `k1/` plus the PostgreSQL store of this service and a dev entry point `npm run k1:consume`); failing test: replay twice gives one state
- [ ] 3.3 Write failing tests for the database limiter (5 of 8 concurrent, boundary behaviour, cleanup) and the per-tenant flags; implement
- [ ] 3.4 Write failing tests for the restore guard with `HighWaterRecorder` (point-in-time rollback, recorder down); implement with the in-memory fake; document the gated real adapter in the README
- [ ] 3.5 Write failing tests for `CloudProvisioner` with the in-memory `CloudProvisioningSource` (install bundle items and lease, ack with fingerprints and `asOf`, revocation item, repeat ack, revoked instance stops, low balance publishes `leaseNeeded` once); implement
- [ ] 3.5a Write failing contract tests for the real adapter contract of A-16 (scenario "Bundle example through the real adapter": the four E7b examples through a fake HTTP server, audience `mfl-fiscal-config` credential, `EnvelopeItem` to custody mapping both directions, `Lease` to `LeaseGrant`); implement the mapping functions in `services/cloud-instance/src/provisioning/` (M07 owned path; the HTTP client over them is M12's, in `src/extensions/provisioning/`); list in the report the lease-request gap
- [ ] 3.6 Write failing tests for the `relay` function with a fake outbox (three tenants 120, 0, 30; batches; no mixing; `instanceCredential` header of audience `mfl-outbox`; `settings()` per tenant with the newest `version`, A-19); implement with the `HttpSubmitter` logic (copy the M06 rules with a header naming M06; a service never imports another service, E6 D10)

## 4. Serverless packaging

- [ ] 4.1 Write failing test: `serverless package --stage local` succeeds with no credentials; listing has no test, `.env` or key file; `params/dev.yml` with `${ssm:}` is not loaded for `local`
- [ ] 4.2 Write `serverless.yml`, `params/local.yml`, `params/dev.yml` (placeholders only) and the dev server on 3402; make pass

## 5. Counter contention

- [ ] 5.1 Write the harness (`tests/contention/harness.ts`): N environments of one connection each, bounded concurrency, termination helper using a second connection; failing test for run A first
- [ ] 5.2 Write runs A to F and the overlapping-lease test; make them pass one at a time; any duplicate or gap is a defect in the adapter or the store, never a test to loosen
- [ ] 5.3 Record requests per second and p50 and p95 of runs A and B in the report (labelled placeholder targets 1,500 ms p95 cloud, `architecture.md` OQ-16)

## 6. Conformance and refactor

- [ ] 6.1 Write the `mfl-cloud` target (Lambda handler in process, real database, fake KMS, test tenant with a registered terminal token); run until 57 cases pass and 6 are skipped with reasons
- [ ] 6.2 Write the failing sweep for FP-X01 to FP-X07 through the handler; make pass
- [ ] 6.3 Refactor; run `typecheck`, `lint`, `check:secrets`, `check:no-key-deps`, `scripts/check-lane-ownership.mjs L11`

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 7.1 List the tests that exist after the groups above and map each to a scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones
- [ ] 7.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name or on a `GIT_*` variable (tests that run `git` drop every `GIT_*` variable from the child environment)
- [ ] 7.3 Mutation spot check: break the behaviour named in the first scenario of each spec (one line each) and confirm the matching test fails; restore

## 8. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 8.1 Prepare: start the MFL database container through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`, ports from the environment, bound to `127.0.0.1`); capture the baseline (databases, roles, user tables per owned database)
- [ ] 8.2 Run the targeted tests of this change first (`npm test -w <workspace> -- --maxWorkers=2`, database tests with `--runInBand`) and record passed, failed and skipped
- [ ] 8.3 Run `npm run verify` of `../CC_SUIT_MFL` (Jest `--maxWorkers=2`, Docker steps through the slot script) and record totals, runtime and flaky tests
- [ ] 8.4 Verify the post-test state equals the baseline (same databases, roles and tables; the isolation harness drops its probe tables); restore and document any difference
- [ ] 8.5 Tear down with `npm run db:destroy`; confirm `docker ps -a` and `docker volume ls` list no `027-cc-suit-mfl` resource
- [ ] 8.6 Write the report `openspec/changes/pos-mfl-cloud-instance/reports/YYYY-MM-DD-step-8-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup)
- [ ] 8.7 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: the dev server of `services/cloud-instance` on `127.0.0.1:3402` (serverless-offline is not used; the dev server wraps the same Lambda handler). Tokens are generated at run time by the test issuer and never pasted into the report.

- [ ] 9.1 Start the database and the dev server through the slot script; replay the golden `tenant-activated` event; import seeded envelope items and a lease 1 to 10,800 through the fake provisioning source command `npm run dev:seed` (the bundle shape of A-16)
- [ ] 9.2 `curl -i http://127.0.0.1:3402/instance/v1/health` returns 200 with `kind` `cloud`; `curl -i http://127.0.0.1:3402/fiscal/v1/sign` with no token returns 401 in the port envelope
- [ ] 9.3 `curl -i -X POST http://127.0.0.1:3402/fiscal/v1/sign` with a terminal token and a receipt body returns 200 `signed` with a number; the same key again returns `replayed`; `consult` returns `signed`; `folio-status` shows `used` 1
- [ ] 9.4 A token of another tenant calls `consult` for that key: `not_found`; a token of a suspended tenant: 403 `TENANT_SUSPENDED`
- [ ] 9.5 `curl` 20 parallel signs with `xargs -P 20` and confirm 20 distinct consecutive numbers in the answers
- [ ] 9.6 Restore the database to the baseline, stop the server, `db:destroy`; record commands and statuses with no token or key text

## 10. E2E Testing with Playwright MCP

- [ ] 10.1 Record N/A: no user interface in this change

## 11. Update Technical Documentation (MANDATORY)

- [ ] 11.1 Update `services/cloud-instance/README.md` (handler, params, custody, restore guard and its gated adapter, contention results, the two credentials and their audiences, the lease-request gap) with commands copy-pasted from a green run
- [ ] 11.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [ ] 11.3 Run `openspec validate pos-mfl-cloud-instance --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit
