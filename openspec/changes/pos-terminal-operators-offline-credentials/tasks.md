# Tasks: POS terminal operators and offline credentials (P06)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L9, wave 3, after lanes L1 and L7 are merged (the operator migration needs the identity folder of P04). Reports go to `openspec/changes/pos-terminal-operators-offline-credentials/reports/` of the specs workspace.
No Docker. Tests of `pos-core` and `store-sqlite` use Jest (`--maxWorkers=2`), the terminal uses Vitest through `ng test`. Tests that run `git` drop every `GIT_*` variable. No real network: HTTP goes to injected stubs. No real PIN, verifier or token is written in any file or report; the PINs of the P05 vectors (`483920`, `0000`) are test data.
SQLite tables: Liquibase does not apply; the migration runner and the `operator` conformance block of E4 are the equivalent.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the branch of lane L9 that the factory worktree provides; outside the factory create `feature/pos-terminal-operators-offline-credentials` from the wave 3 base. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change
- [ ] 0.3 Check the inputs exist: P01 (`evaluatePermission`, `recordUploadedEvent`, `Approval`), P04 (`DeviceAuth`, `createLanFetch`, `recoverLanAuth`, `FetchLike`, lease), P05 (`services/sync/contracts/operator-verifier/vectors.json`), `packages/pos-core/src/checkout/context.ts` (P01), P02 adapter, and in E4 `OperatorSnapshot.roleDefinitions` with `OperatorRepository.getRoleDefinitions` and the pre-created `src/adapter/repositories.ts`. If the context file is missing, stop and report
- [ ] 0.4 Check that `@noble/hashes` is installed in `apps/terminal` and `packages/pos-core` (E3 installs it, amendment A-22 b); if it is missing, stop and report, do not edit the lockfile

## 1. Verifier and lockout (pure, specs/operator-pin-verification)

- [ ] 1.1 Write failing tests for `parseVerifier` (valid default string, the 4 invalid strings of the P05 file, 6 more invalid strings); implement; make pass
- [ ] 1.2 Add `tests/support/node-scrypt.ts` and write failing tests for `verifyPin` with the two vectors (true) and two wrong PINs (false), the vectors file read from `services/sync/contracts/operator-verifier/vectors.json`, and the constant-time static check; implement `pin.ts`; make pass
- [ ] 1.3 Write failing tests for PIN input rules (3 digits, 9 digits, letters, empty refused before hashing, `derive` not called); implement; make pass
- [ ] 1.4 Write failing tests for the lockout schedule (11 failures: 0,0,0,0,30,60,120,240,480,900,900), the locked attempt not hashed, success clears, 86,400 s forgetting, clock moved back, separate `#sup` counter; implement `lockout.ts` over `OperatorRepository`; make pass
- [ ] 1.5 Write the labelled test `operator-pin-time` (prints elapsed ms, fails above 2,000 ms); run it on the Node adapter and record the value in the report

## 2. Snapshot sync (specs/operator-snapshot-sync)

- [ ] 2.1 Write failing tests for the request (cloud bearer, LAN headers, `If-None-Match` only when younger than half the life, unconditional after, branch server not retried to the cloud); implement `sync.ts` request part with a stub; make pass
- [ ] 2.2 Write failing tests for validation (valid 3 operators, invalid verifier, duplicate id, role without definition counted, older version refused unless expired, 5,001 operators) and for the failure mapping table; implement `snapshot.ts`; make pass
- [ ] 2.3 Write failing tests for the one transaction (a fault at write 1 and at write 2 of `replaceSnapshot` keeps the old directory and the old role definitions, attempt counters kept, `roleDefinitions` passed to `replaceSnapshot`, no replica write); implement the store step; make pass
- [ ] 2.4 Write failing tests for `snapshotState` boundaries (21,601, 21,600, 1, 0 s) and clock skew; implement; make pass
- [ ] 2.5 Write failing tests for `policyTableFrom` and `loadPolicyTable` (missing limit is zero, no definitions gives the default table and the notice, unknown limit name counted, the table follows a second sync without restart, the snapshot-synced table is the one `OperatorContext.policy()` returns); implement; make pass
- [ ] 2.6 Write the poll coalescing test (one request at a time, 300 s cadence with a fake timer); implement; make pass

## 3. SQLite repository (specs/operator-sqlite-repository)

- [ ] 3.1 Write `identity/650-operator.sql` (with `operator_role`) and `651-operator-attempt.sql` and the failing schema, range and constraint tests
- [ ] 3.2 Run the `operator` conformance block (including its role-definition scenarios) against SQLite; implement `operator.sqlite.ts` in place of the E4 stub (nine methods, `operator_role` table); make pass
- [ ] 3.3 Write failing tests for atomic replace, swap of the whole set, verifier kept as received, restart, and the role definitions (write, read after reopen, swap, empty on a fresh store, no `REPLICA_` record written); make pass
- [ ] 3.4 Write the test that `git diff` of `src/adapter/repositories.ts` is empty (E4 pre-created it, amendment A-10; this change replaced its own stub in place and edits no wiring)

## 4. Approvals (specs/supervisor-approvals)

- [ ] 4.1 Write failing tests for the order of checks in `grant` (each result code in the spec, `APPROVAL_SELF` before hashing, cashier chosen as approver gives a non-revealing result)
- [ ] 4.2 Implement `broker.ts` `grant` up to the approval object; make pass
- [ ] 4.3 Write failing tests for the audit event (offline and online scope, event written first, write failure refuses, refusals recorded locally and not uploaded, no PIN in the entry); implement through `recordUploadedEvent`; make pass
- [ ] 4.4 Write failing tests for `consume` (299 s and 301 s, second use, larger request, other permission, restart loses unused approvals); implement; make pass
- [ ] 4.5 Write failing tests for the expiry bound (expired snapshot, revoked approver after sync, revoked offline until expiry, lease expired with a valid snapshot inside an open sale) with the test names that state which control applies; make pass
- [ ] 4.6 Write the failing test that an offline approval reaches the E5 in-memory server through the queue (reference driver of E5); make pass

## 5. Session and screens (specs/operator-login-and-session)

- [ ] 5.1 Write failing tests for `signIn` rules and the session (valid, expired, never synced, removed operator), `SaleStartGate` truth table and reason codes, revocation during a sale (finish then end), idle lock (299 s, 301 s, scanner event restarts, sale byte-equal, wrong operator on the lock screen, sign-out refused with a tender); implement `session.ts`; make pass
- [ ] 5.2 Write failing Vitest tests for the page (keyboard-only sign-in, accents, 120 operators gives 50 and a count, lock countdown with `aria-live`, snapshot line in both languages, PIN cleared and focused after a failure, submit disabled while hashing, states: loading, empty, expired, error with retry)
- [ ] 5.3 Implement the page, the `operator.*` strings in both catalogues (only the key `operator`) and `scrypt.adapter.ts`; run `npm run check:i18n`; run the vectors through the adapter in Vitest; make pass
- [ ] 5.4 Write failing Vitest tests for the approval dialog (keyboard only, Escape returns null and restores focus, requester not listed, lock and refusal texts, focus trap); implement; make pass
- [ ] 5.5 Write the providers file: `OperatorContext`, `SaleStartGate`, `ApprovalRequester`, the sync trigger; test that the root injector resolves them and that each differs from its fail-closed default; make pass
- [ ] 5.6 Run `npm run terminal:build` and `check:terminal-build`; confirm no cost module and no test-signer module in the bundle, and that the vendored `@noble/hashes` code is the only new bundle addition (record the bundle size delta in the report)

## 6. Mutation spot checks

- [ ] 6.1 By hand: remove the half-life rule (always conditional), compare hashes with `===`, make the lock count login and supervisor failures together, let `consume` ignore the percent, let a revoked id sign in; the suite fails each time; restore

## 7. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 7.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test)
- [ ] 7.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [ ] 7.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore

## 8. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 8.1 Prepare: record the list of files in the temporary store directory used by the tests (expected: empty) and the baseline of `schema_migrations` of a fresh store (expected: 0 rows)
- [ ] 8.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/pos-core`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.3 Run targeted tests: `npm run test:conformance --workspace @cc-suit/store-sqlite`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.4 Run targeted tests: `npm run terminal:test`; record passed, failed, skipped (0 skipped expected)
- [ ] 8.5 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime
- [ ] 8.6 Verify the post-test state equals the baseline (no leftover store file, no leftover child process, no change under `vendor/**`); restore if not
- [ ] 8.7 Create `openspec/changes/pos-terminal-operators-offline-credentials/reports/YYYY-MM-DD-step-8-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 7.2
- [ ] 8.8 Mark this step complete only after the tests pass and the report exists

## 9. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 9.1 Run against the POS sync service dev stack if it is running in a Docker slot (port 3300): `curl -i http://127.0.0.1:3300/pos/v1/stores/<store>/operator-snapshot` with a development device token and record 200, then the same with `If-None-Match` and record 304; if the stack is not running record N/A with that reason. No token or verifier is pasted in the report

## 10. E2E Testing with Playwright MCP (written here, run in P23)

- [ ] 10.1 List in the report the Playwright scenarios this change needs (one line per screen scenario, by name from `specs/*/spec.md`); write the spec files under `apps/terminal/e2e/` only if that folder is inside the lane's owned paths, otherwise leave them to P23. No lane runs Playwright before wave 6 (`parallel-plan.md` section 1)
- [ ] 10.2 Record in the report that the specs are written but not run, and that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment)

## 11. Update Technical Documentation (MANDATORY)

- [ ] 11.1 Write `apps/terminal/src/app/features/operator-login/README.md`: tokens, lockout numbers (placeholders), approval flow, how P07 and P08 use the tokens, the stated limit on offline PIN guessing
- [ ] 11.2 Add a short note in the report for P19 (the `APPROVAL_GRANTED` event shape) and P20 (the `AUDIT_EVENT` body)
- [ ] 11.3 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report

## 12. Lane gate

- [ ] 12.1 `node scripts/check-lane-ownership.mjs L9 --base <wave base>` exits 0; paste its output in the report
- [ ] 12.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Still open" list of `design.md` section "Resolved by S-1 amendments and still open", updated with what the build found)
