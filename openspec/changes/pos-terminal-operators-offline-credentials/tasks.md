# Tasks: POS terminal operators and offline credentials (P06)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L9, wave 3, after lanes L1 and L7 are merged (the operator migration needs the identity folder of P04). Reports go to `openspec/changes/pos-terminal-operators-offline-credentials/reports/` of the specs workspace.
No Docker. Tests of `pos-core` and `store-sqlite` use Jest (`--maxWorkers=2`), the terminal uses Vitest through `ng test`. Tests that run `git` drop every `GIT_*` variable. No real network: HTTP goes to injected stubs. No real PIN, verifier or token is written in any file or report; the PINs of the P05 vectors (`483920`, `0000`) are test data.
SQLite tables: Liquibase does not apply; the migration runner and the `operator` conformance block of E4 are the equivalent.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L9 that the factory worktree provides; outside the factory create `feature/pos-terminal-operators-offline-credentials` from the wave 3 base. Do not create a second branch (worktree `.factory-worktrees/027-L9/CC_SUIT_POS`, branch `factory/027-L9` from `factory/027-phase2-pos-and-signing` at 9a9f6ad)
- [x] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change (baseline before the change: `pos-core` 756 of 757 pass, the failure is the timing test `src/checkout/catalogue/search.test.ts` already recorded by P10; `store-sqlite` 8 of 9 pass, the failure is `tests/crash/migrate-kill.test.ts`; typecheck clean; neither failure is in a path of this lane)
- [x] 0.3 Check the inputs exist: P01 (`evaluatePermission`, `recordUploadedEvent`, `Approval`), P04 (`DeviceAuth`, `createLanFetch`, `recoverLanAuth`, `FetchLike`, lease), P05 (`services/sync/contracts/operator-verifier/vectors.json`), `packages/pos-core/src/checkout/context.ts` (P01), P02 adapter, and in E4 `OperatorSnapshot.roleDefinitions` with `OperatorRepository.getRoleDefinitions` and the pre-created `src/adapter/repositories.ts`. If the context file is missing, stop and report (all present: `evaluatePermission`, `recordUploadedEvent`, `DeviceAuth`, `createLanFetch`, `recoverLanAuth`, `FetchLike` in `replica-client`, the abstract classes of `checkout/context.ts`, `getRoleDefinitions`, `vectors.json`)
- [x] 0.4 Check that `@noble/hashes` is installed in `apps/terminal` and `packages/pos-core` (E3 installs it, amendment A-22 b); if it is missing, stop and report, do not edit the lockfile (`@noble/hashes` is in the root `node_modules`; not in `apps/terminal/node_modules` because the workspaces hoist it)

## 1. Verifier and lockout (pure, specs/operator-pin-verification)

- [x] 1.1 Write failing tests for `parseVerifier` (valid default string, the 4 invalid strings of the P05 file, 6 more invalid strings); implement; make pass (`packages/pos-core/src/operators/{errors,pin}.ts`, 15 tests; uncommitted: the pre-commit hook runs the unit tests and the two failures of 0.2 would block it)
- [x] 1.2 Add `tests/support/node-scrypt.ts` and write failing tests for `verifyPin` with the two vectors (true) and two wrong PINs (false), the vectors file read from `services/sync/contracts/operator-verifier/vectors.json`, and the constant-time static check; implement `pin.ts`; make pass (`verifyPin`, `ScryptPort`, `constantTimeEqual` in `pin.ts`; `tests/support/node-scrypt.ts`; 20 tests in `pin.test.ts`; the two vectors, the P05 file and the static check pass; the Vitest run with `@noble/hashes` belongs to the adapter task of group 5)
- [x] 1.3 Write failing tests for PIN input rules (3 digits, 9 digits, letters, empty refused before hashing, `derive` not called); implement; make pass (`isPinFormat`, and `verifyPin` returns false before parsing or deriving)
- [x] 1.4 Write failing tests for the lockout schedule (11 failures: 0,0,0,0,30,60,120,240,480,900,900), the locked attempt not hashed, success clears, 86,400 s forgetting, clock moved back, separate `#sup` counter; implement `lockout.ts` over `OperatorRepository`; make pass (`lockout.ts`: `lockSeconds`, `supervisorAttemptKey`, `attemptPin`; the store adds 1 per failure, so the 86,400 s forgetting is done by `clearAttempts` before recording; a malformed PIN and an invalid verifier get the standard refusal and are NOT counted, an assumption to confirm)
- [x] 1.5 Write the labelled test `operator-pin-time` (prints elapsed ms, fails above 2,000 ms); run it on the Node adapter and record the value in the report (`operator-pin-time` prints 136 ms on the Node adapter on this laptop, bound 2,000 ms; the reference terminal value is still Q8)

## 2. Snapshot sync (specs/operator-snapshot-sync)

- [x] 2.1 Write failing tests for the request (cloud bearer, LAN headers, `If-None-Match` only when younger than half the life, unconditional after, branch server not retried to the cloud); implement `sync.ts` request part with a stub; make pass (`sync.ts`: cloud bearer or `createLanFetch`, `If-None-Match` only below half of the life, no cloud fallback from the LAN; `sync.test.ts`)
- [x] 2.2 Write failing tests for validation (valid 3 operators, invalid verifier, duplicate id, role without definition counted, older version refused unless expired, 5,001 operators) and for the failure mapping table; implement `snapshot.ts`; make pass (`snapshot.ts` `validateSnapshotWire`, status mapping in `sync.ts`; 17 invalid cases; unknown members of the body are ignored: shortcut noted in the code until P05 freezes its schema)
- [x] 2.3 Write failing tests for the one transaction (a fault at write 1 and at write 2 of `replaceSnapshot` keeps the old directory and the old role definitions, attempt counters kept, `roleDefinitions` passed to `replaceSnapshot`, no replica write); implement the store step; make pass (one `store.transaction` with `replaceSnapshot` carrying the role definitions; fault at write 1 and 2 keeps the old directory and roles; counters kept)
- [x] 2.4 Write failing tests for `snapshotState` boundaries (21,601, 21,600, 1, 0 s) and clock skew; implement; make pass (`snapshotState` in `snapshot.ts`; clock skew is any `now` before `issuedAt`, with no tolerance, so a terminal a few seconds behind sets the flag)
- [x] 2.5 Write failing tests for `policyTableFrom` and `loadPolicyTable` (missing limit is zero, no definitions gives the default table and the notice, unknown limit name counted, the table follows a second sync without restart, the snapshot-synced table is the one `OperatorContext.policy()` returns); implement; make pass (`policy.ts`: `policyTableFrom`, `loadPolicyTable`, `createPolicySource`; permission strings outside P01 are dropped instead of kept, since the type is `Permission[]` and they could never match)
- [x] 2.6 Write the poll coalescing test (one request at a time, 300 s cadence with a fake timer); implement; make pass (`poll.ts` `createSnapshotPoller`: one request at a time, start syncs at once then every 300 s, a failing sync does not stop the poll)

## 3. SQLite repository (specs/operator-sqlite-repository)

- [x] 3.1 Write `identity/650-operator.sql` (with `operator_role`) and `651-operator-attempt.sql` and the failing schema, range and constraint tests (the identity migrations are `.ts` modules, `650-operator.ts` and `651-operator-attempt.ts`, listed in `operators.index.ts`, not `.sql` files; `tests/schema/operator-schema.test.ts`; `check:store-migrations` ok)
- [x] 3.2 Run the `operator` conformance block (including its role-definition scenarios) against SQLite; implement `operator.sqlite.ts` in place of the E4 stub (nine methods, `operator_role` table); make pass (`operator.sqlite.ts`: 10 of 10 conformance cases, run from its own `tests/conformance/operator.conformance.test.ts` so the shared `IMPLEMENTED_BLOCKS` list stays untouched; `getRoleDefinitions` returns the order of storage (`ORDER BY rowid`), not `role_id` as design D9 said, because the E4 block expects `[cashier, supervisor, manager]` in that order)
- [x] 3.3 Write failing tests for atomic replace, swap of the whole set, verifier kept as received, restart, and the role definitions (write, read after reopen, swap, empty on a fresh store, no `REPLICA_` record written); make pass (`tests/repositories/operator.sqlite.test.ts`, 9 tests; they passed on first run because 3.2 already implemented the repository, so no separate red step)
- [x] 3.4 Write the test that `git diff` of `src/adapter/repositories.ts` is empty (E4 pre-created it, amendment A-10; this change replaced its own stub in place and edits no wiring) (already covered by the existing `sqlite-store.test.ts` test `leaves the E4 wiring file unchanged against the wave base`; a duplicate test was written and removed; also updated there and in `wipe.test.ts`: schema `identity` 651, 16 migrations, the operator is no longer a stub)

## 4. Approvals (specs/supervisor-approvals)

- [x] 4.1 Write failing tests for the order of checks in `grant` (each result code in the spec, `APPROVAL_SELF` before hashing, cashier chosen as approver gives a non-revealing result) (`broker.test.ts`; a cashier or any operator without `approval.grant` gets APPROVER_NOT_ALLOWED already at the directory check, the same code as a revoked one, so the screen cannot tell them apart; the spec order put the grant check last and it stays there as a guard)
- [x] 4.2 Implement `broker.ts` `grant` up to the approval object; make pass (`broker.ts` `grant`; a wrong or malformed supervisor PIN is `PIN_NOT_ACCEPTED`)
- [x] 4.3 Write failing tests for the audit event (offline and online scope, event written first, write failure refuses, refusals recorded locally and not uploaded, no PIN in the entry); implement through `recordUploadedEvent`; make pass (event written in one `store.transaction` before the approval is returned; `AUDIT_WRITE_FAILED` tested with a store whose `transaction` rejects, because `FaultPlan` hits the next transaction, which is the attempt counter clear; refusals go to the event log only)
- [x] 4.4 Write failing tests for `consume` (299 s and 301 s, second use, larger request, other permission, restart loses unused approvals); implement; make pass (`consume`: unknown, used, expired at 300 s or more, mismatch; a dimension the approval never covered counts as a mismatch)
- [x] 4.5 Write failing tests for the expiry bound (expired snapshot, revoked approver after sync, revoked offline until expiry, lease expired with a valid snapshot inside an open sale) with the test names that state which control applies; make pass (names state the three controls: directory, snapshot expiry, and that the lease only starts a sale)
- [x] 4.6 Write the failing test that an offline approval reaches the E5 in-memory server through the queue (reference driver of E5); make pass (`broker.test.ts` last describe: the E5 reference driver and in-memory server accept the `AUDIT_EVENT`; the driver is imported by relative path from `sync-core/conformance` because the barrel does not export it)

## 5. Session and screens (specs/operator-login-and-session)

- [x] 5.1 Write failing tests for `signIn` rules and the session (valid, expired, never synced, removed operator), `SaleStartGate` truth table and reason codes, revocation during a sale (finish then end), idle lock (299 s, 301 s, scanner event restarts, sale byte-equal, wrong operator on the lock screen, sign-out refused with a tender); implement `session.ts`; make pass
- [x] 5.2 Write failing Vitest tests for the page (keyboard-only sign-in, accents, 120 operators gives 50 and a count, lock countdown with `aria-live`, snapshot line in both languages, PIN cleared and focused after a failure, submit disabled while hashing, states: loading, empty, expired, error with retry)
- [x] 5.3 Implement the page, the `operator.*` strings in both catalogues (only the key `operator`) and `scrypt.adapter.ts`; run `npm run check:i18n`; run the vectors through the adapter in Vitest; make pass
- [x] 5.4 Write failing Vitest tests for the approval dialog (keyboard only, Escape returns null and restores focus, requester not listed, lock and refusal texts, focus trap); implement; make pass
- [x] 5.5 Write the providers file: `OperatorContext`, `SaleStartGate`, `ApprovalRequester`, the sync trigger; test that the root injector resolves them and that each differs from its fail-closed default; make pass
- [x] 5.6 Run `npm run terminal:build` and `check:terminal-build`; confirm no cost module and no test-signer module in the bundle, and that the vendored `@noble/hashes` code is the only new bundle addition (record the bundle size delta in the report) (ran 2026-12-24 lane scr: build and `check:terminal-build` ok, no cost module, no test-signer text; `scrypt` chunk 13.97 kB raw (4.85 kB); the delta against a build without P06 is not measurable on this base; see reports/2026-12-24-par6-scr-build-and-screens.md)

## 6. Mutation spot checks

- [x] 6.1 By hand: remove the half-life rule (always conditional), compare hashes with `===`, make the lock count login and supervisor failures together, let `consume` ignore the percent, let a revoked id sign in; the suite fails each time; restore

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

- [x] 10.1 List in the report the Playwright scenarios this change needs (one line per screen scenario, by name from `specs/*/spec.md`); write the spec files under `apps/terminal/e2e/` only if that folder is inside the lane's owned paths, otherwise leave them to P23. No lane runs Playwright before wave 6 (`parallel-plan.md` section 1) (scenarios listed in reports/2026-12-24-par6-scr-build-and-screens.md; no spec file written: `apps/terminal/e2e/` is outside lane L9 and the repository has no Playwright configuration)
- [x] 10.2 Record in the report that the specs are written but not run, and that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment) (recorded in reports/2026-12-24-par6-scr-build-and-screens.md: no spec exists, so none is run; traces must not hold the PIN or the credential)

## 11. Update Technical Documentation (MANDATORY)

- [x] 11.1 Write `apps/terminal/src/app/features/operator-login/README.md`: tokens, lockout numbers (placeholders), approval flow, how P07 and P08 use the tokens, the stated limit on offline PIN guessing (`apps/terminal/src/app/features/operator-login/README.md` written 2026-12-24)
- [x] 11.2 Add a short note in the report for P19 (the `APPROVAL_GRANTED` event shape) and P20 (the `AUDIT_EVENT` body) (notes for P19 (`APPROVAL_GRANTED` shape) and P20 (`AUDIT_EVENT` body) in reports/2026-12-24-par6-scr-build-and-screens.md)
- [ ] 11.3 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report

## 12. Lane gate

- [ ] 12.1 `node scripts/check-lane-ownership.mjs L9 --base <wave base>` exits 0; paste its output in the report
- [ ] 12.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Still open" list of `design.md` section "Resolved by S-1 amendments and still open", updated with what the build found)
