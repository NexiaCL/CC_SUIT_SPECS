# Tasks: MFL instance core (M05)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time. Every table has three parts: failing database test, Liquibase changeset from the template, harness registration.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane L6, wave 2 (first of M05, M06). Owned paths: see `proposal.md`.
Reports go to `openspec/changes/pos-mfl-instance-core/reports/` of the specs workspace.
Test and fixture paths written without a prefix (for example `tests/...`) are relative to the package or service of the task, inside the owned paths; the root `tests/**` and `scripts/**` belong to lane 0B except where the owned paths say otherwise.
Docker rules: slot script for every Docker or database command; `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`; ports from the environment (database 55436) on `127.0.0.1`; database `mfl_local` only; Jest `--maxWorkers=2`, database tests `--runInBand`; tests that run `git` drop every `GIT_*` variable; no lockfile commit from the lane. Child-process tests use no fixed port.
Key hygiene: test material comes from the seeded helpers of M01 at run time; split markers in source; logs and errors never carry a key, CAF, passphrase or receiver text.
Frozen inputs read only: E7 (`vendor`-free: `@cc-suit/fiscal-port` workspace alias), E6, M02, M04 changes by name. `packages/mfl-core/src/ports/**` is frozen (lane 0B): a mismatch is a spec update, not an edit.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the factory worktree branch (`factory/027-L6`) or create `feature/pos-mfl-instance-core` from the wave base (worktree branch `mfl4/l6`, run 4)
- [x] 0.2 Verify `git branch --show-current` and a clean `git status`
- [x] 0.3 Confirm wave 1 is merged: `packages/numbering`, `packages/country-cl`, `packages/signing-cl`, `@cc-suit/fiscal-port` v1.0.0 resolve; `npm run check:bridge-parity` green
- [x] 0.4 Check port 55436 is free; start the database through the slot script; record the baseline (databases, roles, 0 user tables in `mfl_local`) (run 4: project `mfl4-l6`, port 55444; baseline: 4 databases, 6 roles, 0 user tables before `db:migrate`)

## 1. Schema and the PostgreSQL store

- [x] 1.1 Write failing database test: the six tables of `design.md` D3 with the constraints (CHECKs, unique indexes, EXCLUDE, partial unique), forced RLS, grants (no UPDATE or DELETE on `audit_entry`)
- [x] 1.2 Write the canonical files `src/pg/schema/0001-core.sql` and `0100-audit.sql` and the changelog masters of `services/local-instance/db/changelog/` that include them; run `db:migrate` twice; make 1.1 pass
- [x] 1.3 Register the tables in the isolation harness (`services/local-instance/test-support/isolation.registry.ts`); failing audit test first; make the suite pass
- [x] 1.4 Run the E6 `runSigningStoreConformance` against a new `PgSigningStore` skeleton (all 16 cases fail), then implement `transaction`, `consult`, `folio`, `installLease`, `pendingOutbox`, `markRelayed`, `auditChain`, `takeNextNumber` (single `UPDATE ... RETURNING`), `saveSigned`, `enqueueOutbox`, `appendAudit` until all 16 pass
- [x] 1.5 Write the five mutant variants and the test that each fails a case
- [x] 1.6 Write failing tests for the atomic counter (500 concurrent takes on 100 numbers, expiry boundary, rollback restores) and for `installLease` rules; make pass
- [x] 1.7 Write `PgInstanceAdmin` (`setRevoked`, `setRestorePending`, `setTrustedTime`, `applySubmissionResult`) with failing tests; make pass
- [x] 1.8 Write the failing `assertSchemaEqualsCanonical` test and helper (exported for M07); make pass

## 2. Limits, time and audit modules

- [x] 2.1 Write failing tests for limits (amount with exact decimals, rate window at seconds 0, 10, 20 and 61 with a fake clock, per terminal, kind); implement `limits/`
- [x] 2.2 Write failing tests for the time rule and anchor (the four scenarios); implement
- [x] 2.3 Write failing tests for the audit chain (200 signatures, tamper detection, bounded refusal audit, 1,000 refusals give one entry, append-only grants); implement `audit/` with the hash of E6 D3

## 3. Engine, step by step

- [x] 3.1 Write failing tests for steps 1 to 5 (validation, apiVersion, revoked, scope, kind, amount, rate, builder violations, totals check codes with `check`, `declared`, `computed`, payload hash equals the E7 helper); implement `createFiscalEngine` up to step 5 with the in-memory fakes
- [x] 3.2 Write failing tests for steps 6 to 8 (replay, reuse, registry four paths, no capability, restore guard, offline policy codes with the right `details.reason`); implement
- [x] 3.3 Write failing tests for steps 9 to 11 (custody errors map to `CERTIFICATE_ERROR` and `CAF_ERROR`, transaction contents, failed signer, failed verify, response shape validates against the E7 schema); implement
- [x] 3.4 Write failing tests for `consult`, `folioStatus`, `reconcile`, `submissionStatus` (the read scenarios, nothing written); implement
- [x] 3.5 Refactor: error mapping in one table keyed by the 32 codes with status and `retryHint` read from `catalogue/errors.v1.json`; a test fails when the engine can emit a code that is not in the catalogue (the codes are typed by the catalogue; status and hint come from `errorFor`; a source scan test checks every literal)

## 4. Conformance

- [x] 4.1 Write `packages/mfl-core/src/engine/testing/conformance-control.ts` and the target `mfl-core-engine` (in-memory store first, then PostgreSQL); run `registerConformance` and fix until 59 cases pass and 4 are skipped with reasons (the conformance run uses the PostgreSQL store only: the E6 in-memory store cannot expire or exhaust a lease, design D7.7)
- [x] 4.2 Write the failing test that counts the cases by capability and compares with the E7 table (33, 8, 1, 3, 3, 1, 5, 5, 3, 1) so a changed suite is noticed
- [x] 4.3 Write the failing sweep test for FP-X01 and FP-X02 against the PostgreSQL target (schemas, catalogue statuses, no markers, no receiver text in errors)

## 5. Durability (R-1 c, acceptance criterion 2)

- [x] 5.1 Write the child process `packages/mfl-core/src/pg/kill-tests/child.ts` and the parent test: 100 kills with seeds 1 to 100, delay 0 to 200 ms, restart, invariants of the spec; use `--runInBand`; record the number of documents created across the 100 runs
- [x] 5.2 Write the fault-injection test (six points, resend of the same key) using the store faults and a wrapper for "after commit, before response"
- [x] 5.3 Make both pass; if a kill leaves a mismatch, that is a defect to fix in the adapter, never a test to loosen

## 6. Swap test with the Chile plug-in

- [x] 6.1 Write `services/local-instance/tests/engine-swap/` with a seeded test custody (`createKeyHandle` over seeded material, allowed there because `local-instance` may import `signing-cl`), the Chile plug-in and a fake issuer directory
- [x] 6.2 Write the failing tests: conformance subset passes, a signed receipt verifies with the three checks, no key text in output, environment `test` refused
- [x] 6.3 Make pass; record which conformance cases depend on test-signer bytes and are excluded, with the reason

## 7. Boundaries and refactor

- [x] 7.1 Write failing tests: `packages/mfl-core` imports no `signing-cl` or `country-cl`; `pg` is imported only in `src/pg/**`; the engine has no `process.env` read
- [x] 7.2 Refactor; run `typecheck`, `lint`, `check:secrets`, `check:no-key-deps`, `scripts/check-lane-ownership.mjs L6`
- [x] 7.3 Measure and record (not assert): sign latency p50 and p95 and throughput of one instance and kind over 2,000 sequential and 2,000 requests at concurrency 8 with the test plug-in and with the Chile plug-in; label the numbers "reference machine, placeholder targets 500 ms local" (`architecture.md` OQ-16) (numbers in the build report)

## 8. Review and Update Existing Unit Tests (MANDATORY)

- [x] 8.1 List the tests that exist after the groups above and map each to a scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones
- [x] 8.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name or on a `GIT_*` variable (tests that run `git` drop every `GIT_*` variable from the child environment)
- [x] 8.3 Mutation spot check: break the behaviour named in the first scenario of each spec (one line each) and confirm the matching test fails; restore

## 9. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 9.1 Prepare: start the MFL database container through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`, ports from the environment, bound to `127.0.0.1`); capture the baseline (databases, roles, user tables per owned database) (project `mfl4-l6`, ports 55444 and 56444)
- [x] 9.2 Run the targeted tests of this change first (`npm test -w <workspace> -- --maxWorkers=2`, database tests with `--runInBand`) and record passed, failed and skipped
- [x] 9.3 Run `npm run verify` of `../CC_SUIT_MFL` (Jest `--maxWorkers=2`, Docker steps through the slot script) and record totals, runtime and flaky tests (the 15 steps of `verify:fast` run singly, including `web:test`; the database project runs separately; the plain chain stops at the known `shared-files` red; see the step 9 report)
- [x] 9.4 Verify the post-test state equals the baseline (same databases, roles and tables; the isolation harness drops its probe tables); restore and document any difference
- [x] 9.5 Tear down with `npm run db:destroy`; confirm `docker ps -a` and `docker volume ls` list no `027-cc-suit-mfl` resource (project `mfl4-l6`; no resource left)
- [x] 9.6 Write the report `openspec/changes/pos-mfl-instance-core/reports/YYYY-MM-DD-step-9-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup)
- [x] 9.7 Mark this step complete only after the tests pass and the report exists

## 10. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: the engine has no HTTP server in this change (M06 builds it). The curl step is N/A here and is run by M06 against the same engine.

- [x] 10.1 Record N/A with this reason in the report
- [x] 10.2 Instead run the committed kill test once by hand with a fixed seed (`SEED=7 npm run test:kill -w @cc-suit/mfl-core`) and record the invariant line it prints; confirm the database state returns to the baseline after `db:destroy` (`SEED=7` through the jest command; there is no `test:kill` script, see the report)

## 11. E2E Testing with Playwright MCP

- [x] 11.1 Record N/A: no user interface in this change

## 12. Update Technical Documentation (MANDATORY)

- [x] 12.1 Update `packages/mfl-core/src/engine/README.md` (engine options, flow order, schema, kill test; the package README belongs to lane 0B), `services/local-instance/README.md` (database and swap test sections only; the image sections are M06) with commands copy-pasted from a green run
- [x] 12.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [x] 12.3 Run `openspec validate pos-mfl-instance-core --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit (`openspec validate pos-mfl-instance-core --strict`: valid; ownership `check-lane-ownership L6`: 47 paths, 1 outside, `packages/mfl-core/src/index.test.ts`, reported in the build report)
