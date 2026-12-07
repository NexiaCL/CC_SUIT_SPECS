# Tasks: POS terminal failover client (P25)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L15, wave 4 (after P24). Reports go to `openspec/changes/pos-terminal-failover-client/reports/` of the specs workspace.
No Docker. `packages/fiscal-client` tests use Jest (`--maxWorkers=2`), the terminal uses Vitest through `ng test`. Tests that run `git` drop every `GIT_*` variable. No real network: three test-signer instances behind in-memory fetches, a registry shim in `tests/matrix/`, and a fake clock. No real code, key or token is written in any file or report.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the branch of lane L15 that the factory worktree provides (P24 is already merged there); outside the factory create `feature/pos-terminal-failover-client` from the P24 branch. Do not create a second branch
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change
- [ ] 0.3 Confirm the inputs: P24 (`createFiscalClient`, `probe`, `readiness`, the harness), the terminal API file with `registerDevice`, `renewDeviceRegistration` and `fetchDocumentBySigningKey`, the test signer's `startLease` and fault control, P04 (`createLanFetch({deviceAuth, baseFetch, recoverOn401})`, `lanHeaders`, `recoverLanAuth`, `DeviceCredentialRecord.deviceKeyAlias` and `TerminalConfig.fiscal`), E4 (`KeyStorePort.getPublicKey`, journal `markInDoubt` and state `IN_DOUBT`). Re-read the M10 and M11 designs for the registry rule and the levels; if either changed a name used here, update this change first (AGENTS.md section 7)

## 1. Order, candidates, stickiness, level (specs/failover-ordering-and-stickiness)

- [ ] 1.1 Build `tests/matrix/harness.ts`: three instances (leases 1 to 10,000, 10,001 to 20,000, 20,001 to 30,000) with `stop()`, `slow(ms)`, request and number counters, and a fake clock shared with the probes
- [ ] 1.2 Write failing tests for `order.ts` (order of kinds, duplicate kind, skip by a fresh not-ready probe, stale probe still tried, cloud-only store); implement; make pass
- [ ] 1.3 Write failing tests for the error routing of `sign` (`other_instance` continues with the same `inDoubt`, `VALIDATION_ERROR` returned, `UNAUTHENTICATED` from local flags and continues, from cloud returned, unknown outcome stops, marks the entry and returns, all fail gives `NO_INSTANCE` with `tried` and one `SIGN_BLOCKED`); implement `failover.ts` sign loop; make pass
- [ ] 1.4 Write failing tests for stickiness (stays on the fallback at 119 s, returns at 120 s, a not-ready probe resets, restart starts from the primary) and the anti-flapping property (10 minutes, 20 observations, 1 transition); implement; make pass
- [ ] 1.5 Write failing tests for `level()` and `warnSupervisor` (the three-state truth table), the status slot rendering (Vitest), and the absence of `N2` in source and event types; implement; make pass
- [ ] 1.6 Write failing tests for `counters` and event idempotence (10 passes give 1 of each, payloads without bodies); implement `counters.ts` and the `recordEvent` wiring in the provider; make pass

## 2. In-doubt resolution (specs/in-doubt-resolution)

- [ ] 2.1 Write failing tests for the flag (`inDoubt` after an unknown outcome with the entry marked `IN_DOUBT` and reason `UNKNOWN_OUTCOME`, after a restart with an entry stored as `IN_DOUBT`, false for a `REQUESTED` entry even when 60 s old, false for a 2 s old `REQUESTED` entry, unchanged after a definite error, a second unknown outcome leaves the mark unchanged, first reason wins in both orders between P24's `WAIT_EXPIRED` and this change's `UNKNOWN_OUTCOME`); implement the flag logic over the explicit journal state (`get`, `markInDoubt`); make pass
- [ ] 2.2 Write failing tests for the multi-instance `consult` (timing at most 17,000 ms, signed on the second attempt of the local, not found everywhere clears the suspect, not found where reachable keeps it, hash differs, two signed with the central fetch and without it); implement `consult` aggregation; make pass
- [ ] 2.3 Write failing tests for `resolveElsewhere` (consult the named instance, central fetch, `pair_open`, cannot resolve and retry later, hash check); implement `resolution.ts` with the synthetic response; make pass
- [ ] 2.4 Write failing tests for the registry cases (fail closed returns `REGISTRY_UNREACHABLE` and asks no other instance, availability default writes `SIGN_UNCHECKED` once, a non-doubtful unchecked signing writes nothing); implement; make pass
- [ ] 2.5 Write failing tests for no instance (all stopped, restored, suspend through the P08 command and recall later); make pass

## 3. Device registration (specs/device-registration-and-lease)

- [ ] 3.1 Write failing tests for `registerWithInstance` (success with the lease numbers 604,800 and 483,840, code normalisation and refusal of 11 and 13 characters, closed body with `devicePublicKey` from `getPublicKey` of the alias in `DeviceCredentialRecord.deviceKeyAlias`, every fetch for a local instance created with `recoverOn401: false` and `recoverLanAuth` never called, a 401 flagging `NOT_REGISTERED`, proof headers only from the injected P04 fetch, no `<alias>:public-jwk` read, the four refusals with their texts, no code in logs); implement `registration.ts`; make pass
- [ ] 3.2 Write failing tests for renewal (due at 483,840 s, not at 483,839 s, retry spacing of 300 s, summary replaced) and for expiry and revocation (flag, skip, N1 through the cloud, re-register); implement; make pass
- [ ] 3.3 Write failing Vitest tests for `supervisor/register` (keyboard only, cashier denied with the approval offer, list of both targets, loading and error states, double Enter, announcements); implement; add the strings (only the key `supervisor`); run `npm run check:i18n`; make pass

## 4. Fault matrix (specs/failover-fault-matrix)

- [ ] 4.1 Build `tests/matrix/registry-shim.ts` and write its own failing tests (known key gives 409 with details, consult gives `known_elsewhere`, unreachable with and without fail-closed, pair listing, fetch of the surviving document); make pass
- [ ] 4.2 Write the failing cases S1 to S7 over `requestDocument` and the failover gateway, asserting documents per instance, journal, events, level and outcome as in the spec; make them pass
- [ ] 4.3 Write the failing cases S8 to S12; make them pass
- [ ] 4.4 Write the failing property run (500 scripts, seed 20261204, the four properties) and the mutant that resends without consulting (the run must fail); make pass; record the number of pair sales and the elapsed time in the report
- [ ] 4.5 Write the report text that states that the shim simulates the contract and that P23 and the MFL matrix exercise the real registry

## 5. Wiring and gate input

- [ ] 5.1 Update `supervisor.providers.ts` to provide the failover gateway when more than one target is configured and the single client otherwise; write the test that both configurations resolve `FiscalGateway` and `FISCAL_POLICY` correctly
- [ ] 5.2 Run `npm run terminal:build` and `check:terminal-build`; confirm no test-signer module and no `tests/matrix` code in the bundle
- [ ] 5.3 Mutation spot checks by hand: resend before consulting, drop the `inDoubt` flag, let sticky clear at 60 s, treat the cloud's `UNAUTHENTICATED` as fallbackable, write `SIGN_UNCHECKED` for non-doubtful requests; the suite fails each time; restore

## 6. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 6.1 Run the tests of every package this change touches and the terminal tests; fix any test that fails only because a signature or a name moved in this change (documents first: if the cause is a requirement, update the spec before the test)
- [ ] 6.2 Map every scenario of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the tests that are missing
- [ ] 6.3 Mutation spot check by hand on the rules this change adds (change one comparison, drop one guard, swap one constant); the suite must fail each time; restore

## 7. Run Unit Tests and Verify State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 7.1 Prepare: no database is used by this change; record that fact. The Docker slot script is not needed
- [ ] 7.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/fiscal-client`; record passed, failed, skipped (0 skipped expected)
- [ ] 7.3 Run targeted tests: `npm run terminal:test`; record passed, failed, skipped (0 skipped expected)
- [ ] 7.4 Run the broader suite `npm run verify:fast` (Jest `--maxWorkers=2`); run `npm run verify` through `scripts/with-docker-slot.sh` only if the lane has Docker allocated; record totals and runtime
- [ ] 7.5 Verify the post-test state equals the baseline (no change under `vendor/**`, no leftover process); restore if not
- [ ] 7.6 Create `openspec/changes/pos-terminal-failover-client/reports/YYYY-MM-DD-step-7-unit-test-and-state-verification.md` from the template of `docs/openspec-tasks-mandatory-steps.md` with the counts and the scenario map of 6.2
- [ ] 7.7 Mark this step complete only after the tests pass and the report exists

## 8. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [ ] 8.1 If the MFL local instance dev container is running (port 3401) and a registration code was issued by the fiscal console, run `curl -i -X POST http://127.0.0.1:3401/instance/v1/devices/registrations` with a development device token and the code and record the status (201 expected); otherwise record N/A with that reason. No code or token is pasted in the report

## 9. E2E Testing with Playwright MCP (written here, run in P23)

- [ ] 9.1 List in the report the Playwright scenarios this change needs (one line per screen scenario, by name from `specs/*/spec.md`); write the spec files under `apps/terminal/e2e/` only if that folder is inside the lane's owned paths, otherwise leave them to P23. No lane runs Playwright before wave 6 (`parallel-plan.md` section 1)
- [ ] 9.2 Record in the report that the specs are written but not run, and that traces must not hold credentials (the PIN and the credential are never typed into a recorded step; use the fake enrolment)

## 10. Update Technical Documentation (MANDATORY)

- [ ] 10.1 Write `packages/fiscal-client/docs/failover.md`: the order, the sticky rule, the protocol per case (the table of the design), the counters, the limits of the shim
- [ ] 10.2 Add the registration screen and the failover sections to `apps/terminal/src/app/features/supervisor/README.md` (shared with P24 and P19)
- [ ] 10.3 List in the report the Playwright scenarios of design D9 for P23 and findings 1 to 6 of the design
- [ ] 10.4 Update `design.md` of this change if the build found a difference (a signature, a code, a number), documents first (AGENTS.md section 7), and name the change in the report

## 11. Lane gate

- [ ] 11.1 `node scripts/check-lane-ownership.mjs L15 --base <wave base>` exits 0; paste its output in the report
- [ ] 11.2 List in the report any contract, port or path this change needed that no S-1 contract or section 6 row provides (the "Resolved by S-1 amendments and remaining notes" list of `design.md`, updated with what the build found)
