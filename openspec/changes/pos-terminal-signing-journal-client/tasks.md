# Tasks: POS terminal signing journal client (P24)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L15, wave 4 (first change of the lane). Reports go to `openspec/changes/pos-terminal-signing-journal-client/reports/` of the specs workspace.
No Docker. `packages/fiscal-client` and `store-sqlite` tests use Jest (`--maxWorkers=2`, the kill and heap tests with `--runInBand`), the terminal uses Vitest through `ng test`. Tests that run `git` drop every `GIT_*` variable. No real network: the instance is the vendored test signer's HTTP handler behind an in-memory `fetch`; time is a fake clock. Key markers are strings in tests only; no real certificate, CAF or key is created or written anywhere.
SQLite tables: Liquibase does not apply; the migration runner and the `fiscal-journal` conformance block of E4 are the equivalent.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the branch of lane L15 that the factory worktree provides; outside the factory create `feature/pos-terminal-signing-journal-client` from the wave 4 base. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change
- [ ] 0.3 Confirm the inputs: `vendor/fiscal-port` with `terminal-api/terminal-api.v1.json`, the test signer and `createHttpFiscalPort`; P01 `FiscalGateway` and `deterministicEventId`; P10 `requestDocument`, `FISCAL_POLICY`; P04 `createLanFetch`; P02 runner; E4 stub `fiscal-journal.sqlite.ts`, the pre-created `src/adapter/repositories.ts` and the journal API of amendment A-6 (`markInDoubt`, state `IN_DOUBT`). If the terminal API file is missing, stop and report (E7b release not copied)

## 1. Client core (specs/fiscal-client-core)

- [ ] 1.1 Build `tests/support/instance-harness.ts`: the test signer handler behind an in-memory `fetch` with a fake clock, a `stop()` and `slow(ms)` control, and counters of requests and numbers consumed
- [ ] 1.2 Write failing tests for `sign` (normal, 5,000 ms timeout gives `REQUEST_TIMEOUT`, dropped connection gives `TRANSPORT_ERROR`, no retry after retryable errors, `requestId` added and the caller's fields unchanged); implement `client.ts`; make pass
- [ ] 1.3 Write failing tests for `consult` (second attempt finds `signed`, three failures with the maximum elapsed fake time, definite error stops, `not_found`, read only with the number counter unchanged, `RATE_LIMITED` wait capped at 3,000 ms); implement `consult.ts`; make pass
- [ ] 1.4 Write failing tests for `WORST_CASE_UNKNOWN_MS` (16,000 and 7,000) and the version window (426 with `["2"]`, later success clears it, minor difference tolerated); implement; make pass
- [ ] 1.5 Write failing static tests (import graph, structural `FiscalGateway` type test, no `N2`, no secrets in events and logs, and no `packages/fiscal-client/src/config.ts` and no second configuration object: targets come only from `TerminalConfig.fiscal` of P04, amendment A-27); make pass

## 2. Probe and readiness (specs/fiscal-readiness-and-level)

- [ ] 2.1 Write failing tests for `probe` and `readiness` (every row of the D4 table, the 30,000 ms boundary, status call for blockers, 429 keeps state); implement `probe.ts`, `readiness.ts`; make pass
- [ ] 2.2 Write failing tests for the cadence and on-demand probe (fake timer: first probe at once then every 10 s, none when screens are closed, pay screen opening with a stale probe probes first and waits at most 2,000 ms) in the provider, and the provider test that a local target's fetch is created with `recoverOn401: false` and a null `TerminalConfig.fiscal` member gives no target; implement the timer owner in `supervisor.providers.ts`; make pass
- [ ] 2.3 Write failing tests for the blocked-sale behaviour with P10 (instance stopped before the first tender, stopped after it, no `SALE` queue entry, suspend works, no `N2` anywhere); make pass
- [ ] 2.4 Write failing Vitest tests for the status slot (three states with icon and text, announcement, isolation) and implement it; make pass

## 3. SQLite journal (specs/fiscal-journal-sqlite)

- [ ] 3.1 Write `fiscal/700-fiscal-journal.sql` and failing tests (schema, range, append only, response once, state and response agree, the in-doubt mark columns and checks)
- [ ] 3.2 Run the `fiscal-journal` conformance block; implement `fiscal-journal.sqlite.ts`; make pass; add tests for same key same and different body, `markInDoubt` rules including first reason wins (a second call with another reason is a no-op that keeps the first `inDoubtAt` and `inDoubtReason`), unanswered order with both states, `recordResponse` from `IN_DOUBT`, the 60 KB response
- [ ] 3.3 Write the 50-run kill test between `appendRequest` and `recordResponse` (same method as P02: child, markers, seeded delays, at least 10 runs killed inside a transaction) and make it pass
- [ ] 3.4 Verify that `src/adapter/repositories.ts` is unchanged by this change (git diff empty, amendment A-10; only `fiscal-journal.sqlite.ts` is replaced) and that the lane check passes with no orchestrator line to apply

## 4. Recovery and reconcile (specs/journal-recovery-and-reconcile)

- [ ] 4.1 Write failing tests for `recoverJournal` (crash after commit gives `signed` and one number and no `sign` call, `not_found` completes through `complete`, young `REQUESTED` entry skipped, expired wait marked `IN_DOUBT` with `markInDoubt` and reason `WAIT_EXPIRED` surviving a reopen, an `IN_DOUBT` entry never skipped for age, unreachable leaves the entry with one event, hash differs, `known_elsewhere`, cadence and the cap of 20); implement `recovery.ts`; make pass
- [ ] 4.2 Write failing tests for the events (10 passes give 1 `SIGN_IN_DOUBT` and 1 queue entry, `SIGN_RESOLVED` content, no document body in any payload); implement with `deterministicEventId`; make pass
- [ ] 4.3 Write failing tests for `reconcileWindow` (all match, `signed_on_instance`, `missing_on_instance`, mismatch event with the journal unchanged, `instanceOnly`, 1,200 rows in pages of 500, 500 and 200 with `complete` false, false, true); implement `reconcile.ts`; make pass
- [ ] 4.4 Write failing Vitest tests for the signing page (list, Enter runs one pass with an announcement, denied for a cashier, empty text, loading, error with retry); implement; add the `supervisor.signing.*` strings (only the key `supervisor`); run `npm run check:i18n`; make pass

## 5. No key on the terminal (specs/no-key-on-terminal)

- [ ] 5.1 Write failing tests for the dependency graph (7 banned names unreachable from the two roots, manifest of the package, `check:no-key-deps` exit 0); make pass
- [ ] 5.2 Write the 100-signing scan tests (store file and WAL, logs, events, journal, response bodies) with the 8 markers and a key canary; add the negative test with a planted marker; make pass
- [ ] 5.3 Write the heap snapshot test (`v8.writeHeapSnapshot`, `--runInBand`), with the allow-list that names the signer module, and a negative case; make pass; record the snapshot size and the time in the report
- [ ] 5.4 Write failing tests for the bundle (no test-signer module, no `testing/` module), the policy default `{ requireFiscalGrade: true }`, `NON_FISCAL_REFUSED` under it, and the host allow-list (hosts taken from `TerminalConfig.fiscal` with a null member giving no target) and the bridge-name static check; make pass; run `npm run terminal:build` and `check:terminal-build`

## 6. Mutation spot checks

- [ ] 6.1 By hand: retry `sign` after a timeout, let `consult` write, drop the 30 s freshness bound, record a response in `recoverJournal`, remove a banned name from the list; the suite fails each time; restore

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 7.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test)
- [ ] 7.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [ ] 7.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore

## 8. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 8.1 Prepare: record the list of files in the temporary store directory used by the tests (expected: empty) and the baseline of `schema_migrations` of a fresh store (expected: 0 rows)
- [ ] 8.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/fiscal-client`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.3 Run targeted tests: `npm run test:conformance --workspace @cc-suit/store-sqlite`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.4 Run targeted tests: `npm run terminal:test`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.5 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime
- [ ] 8.6 Verify the post-test state equals the baseline (no leftover store file, no leftover child process, no change under `vendor/**`); restore if not
- [ ] 8.7 Create `openspec/changes/pos-terminal-signing-journal-client/reports/YYYY-MM-DD-step-8-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 7.2
- [ ] 8.8 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 9.1 If the MFL local instance dev container is running (port 3401), run `curl -i http://127.0.0.1:3401/instance/v1/health` and record 200 and the body fields (no identifier expected); then stop it and record that the client reports no signing service. Otherwise record N/A with that reason. No token is pasted in the report

## 10. E2E Testing with Playwright MCP (written here, run in P23)

- [ ] 10.1 List in the report the Playwright scenarios this change needs (one line per screen scenario, by name from `specs/*/spec.md`); write the spec files under `apps/terminal/e2e/` only if that folder is inside the lane's owned paths, otherwise leave them to P23. No lane runs Playwright before wave 6 (`parallel-plan.md` section 1)
- [ ] 10.2 Record in the report that the specs are written but not run, and that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment)

## 11. Update Technical Documentation (MANDATORY)

- [ ] 11.1 Write `packages/fiscal-client/README.md` content in `packages/fiscal-client/docs/fiscal-client.md` (inside the owned path; the package README belongs to lane 0A): timeouts and the 16 s worst case, readiness table, recovery, reconcile, the R-5 scans
- [ ] 11.2 Write `apps/terminal/src/app/features/supervisor/README.md` (shared with P19): the provider, the slot, the signing page, the use of `TerminalConfig.fiscal` of P04 (this change adds no configuration member and no reader)
- [ ] 11.3 List in the report the Playwright scenarios of design D9 for P23 and findings 1 to 5 of the design
- [ ] 11.4 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report

## 12. Lane gate

- [ ] 12.1 `node scripts/check-lane-ownership.mjs L15 --base <wave base>` exits 0; paste its output in the report
- [ ] 12.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Resolved by S-1 amendments and remaining notes" list of `design.md`, updated with what the build found)
