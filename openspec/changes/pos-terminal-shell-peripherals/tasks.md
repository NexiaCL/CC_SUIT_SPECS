# Tasks: terminal desktop shell and real peripherals (P22), GATED

**Do not start until both gates are open (group 1).** Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: a failing contract or loopback test, then the adapter, then refactor. One device at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L18, no Docker. Owned paths: `apps/terminal/shells/**`, `packages/device-ports/adapters/**`. Reports go to `openspec/changes/pos-terminal-shell-peripherals/reports/`.
Hardware steps need a person or an agent with the reference terminal attached. A step that needs hardware the agent cannot reach stays unticked with the note "blocked: no hardware attached"; it is never ticked from a fake run.
Tests that run git drop every `GIT_*` variable; jest `--maxWorkers=2`.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the factory branch of the lane (`factory/027-L18`); outside the factory create `feature/pos-terminal-shell-peripherals` from the integration branch. Do not create a second branch
- [ ] 0.2 `git status` clean; `npm run verify` green before any change; record the counts
- [ ] 0.3 Confirm P07, P10, E3 and E4 are merged and `apps/terminal/shells/` and `packages/device-ports/adapters/` hold only their `README.md`

## 1. Gate check (stop here if any item fails)

- [ ] 1.1 Q7: read `factory/jobs/003-pos-platform-discovery/answers.md` and record the round and the answers for printer, scanner, scale, drawer, payment terminal. Missing or only the labelled default: STOP, write "gate Q7 closed" in the report
- [ ] 1.2 PoC-4: read `reports/poc-4-report.md` and check the fields of the spec (date, devices, 200 repetitions, 0 restarts, shell, runtime, driver versions). Missing or incomplete: STOP, write "gate PoC-4 closed"
- [ ] 1.3 List, per device, gate open or closed; only open devices continue
- [ ] 1.4 Write the section "Shell record" in `design.md` (shell, runtime, version, report path) and run `openspec validate pos-terminal-shell-peripherals --strict`
- [ ] 1.5 Write `reports/<date>-gate-check.md` with the table of 1.3

## 2. Boundary and harness (TDD)

- [ ] 2.1 Write failing tests: lane check `L18` rejects an edit of `packages/device-ports/src/index.ts`; the E4 "no native dependency" test; the policy-not-weaker test; the no-raw-handle test (skeleton shell)
- [ ] 2.2 Create `apps/terminal/shells/<name>/` (workspace `package.json`, wrapper loading `dist/terminal/browser`, provider file with the profile switch of the spec) and the adapter workspace skeletons (one folder per open device, own `package.json`, no code); make 2.1 pass
- [ ] 2.3 Write failing tests for the profile rules: device named with no adapter fails at start-up; `production` with a fake refuses; `development` binds fakes
- [ ] 2.4 Implement the provider file; make 2.3 pass
- [ ] 2.5 Write `npm run test:hardware` (refuses with exit 2 without `HARDWARE_PROFILE`, tags `@hardware`, excluded from `verify`) and the control run with fakes
- [ ] 2.6 Refactor; `npm run verify` and `check:ownership L18` green

## 3. Printer and drawer adapters (only if open)

- [ ] 3.1 Write the loopback transport and the failing contract run `runPrinterContract` against the adapter; add failing tests: 4,096 bytes with all values unchanged, paper out on job 2 of 3, cover open, offline, timeout mapping
- [ ] 3.2 Implement the printer adapter; make 3.1 pass
- [ ] 3.3 Write failing drawer tests: open once per call, no double pulse on retry; implement the drawer adapter through the path of the Q7 answer
- [ ] 3.4 Run the two E4 mutant tests (still fail) and the fakes (still pass)
- [ ] 3.5 `@hardware` run: 200 print repetitions and 200 drawer repetitions, then the fault cases 20 times each. Save the report rows (hardware step)

## 4. Scanner adapter (only if open)

- [ ] 4.1 Write failing tests with recorded key bursts: scan is not typed text, typing is not a scan, configuration is mandatory, listener error isolated, `runScannerContract`
- [ ] 4.2 Implement the adapter with the configured timing and terminator; make 4.1 pass
- [ ] 4.3 Measure the real burst timing of the scanner and the typing gaps of two people; write the configuration values and the measurements into the report (hardware step)
- [ ] 4.4 `@hardware` run: 200 repetitions of the 10-code set; unplug and plug 20 times

## 5. Scale adapter (only if open)

- [ ] 5.1 Write failing tests: decimal string, unstable never stable, timeout 2,000 ms, `runScaleContract`
- [ ] 5.2 Implement; make 5.1 pass
- [ ] 5.3 `@hardware` run: 200 weighings of the reference weight, unstable and no-reading faults 20 times each

## 6. Payment terminal adapter (only if open)

- [ ] 6.1 Write failing tests: reference kept, long text cut to 64, card number in the device answer rejected and not logged, decline and timeout mapping, `runPaymentTerminalContract`
- [ ] 6.2 Implement; make 6.1 pass; add the log and store scan test for Luhn-valid runs
- [ ] 6.3 `@hardware` run: 200 handshake repetitions (approved and declined alternating)

## 7. Key store adapter

- [ ] 7.1 Write failing tests: ES256 P-256 JWK shape, 64-byte P1363 signature verified by a standard verifier, no private export, `isHardwareBacked` honest, app data folder and heap scan for key bytes, `runKeyStoreContract`
- [ ] 7.2 Implement over the shell's protected storage; make 7.1 pass
- [ ] 7.3 Run `check:no-key-deps` and the terminal bundle test (no key material, no fiscal library)

## 8. Criterion 8 on the reference terminal (hardware step)

- [ ] 8.1 Run the 1,000-scan timing through the real scanner adapter and the checkout screen; write p50, p95, max and the target with its source (placeholder label)
- [ ] 8.2 Write `reports/<date>-criterion-8-reference-terminal.md`

## 9. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 9.1 Confirm no test of E3 or E4 changed (`git diff --name-only <wave-base>..HEAD -- packages/device-ports/conformance packages/device-ports/src apps/terminal/src` prints nothing)
- [ ] 9.2 Confirm the E3 test that lists `apps/terminal/shells/` and the E4 test that lists `adapters/` are updated by the E3 and E4 owners if they assert "README only": record the exact test names and raise a spec update against E3 and E4 (this change may not edit them)

## 10. Run Unit Tests and Verify Database State (MANDATORY)

- [ ] 10.1 Targeted: adapter loopback and contract tests, profile tests, boundary tests
- [ ] 10.2 Required: `npm run verify` (no database is used; record "no database in this lane" and `docker ps` unchanged)
- [ ] 10.3 Write `reports/<date>-step-10-unit-test-and-db-verification.md` (template of `docs/openspec-tasks-mandatory-steps.md`)

## 11. Manual Endpoint Testing with curl (MANDATORY)

- [ ] 11.1 N/A: this change adds no HTTP endpoint. Record the reason in the report

## 12. E2E Testing with Playwright MCP (applies to the browser build only)

- [ ] 12.1 Playwright cannot drive real peripherals. Run the existing checkout e2e of the browser build once (alone) to prove `apps/terminal` is unchanged; record the count
- [ ] 12.2 A manual cashier session on the reference terminal (scan, weigh, tender, receipt, drawer) is recorded by the person at the terminal with the checklist in the report; the agent does not tick it without that record

## 13. Update Technical Documentation (MANDATORY)

- [ ] 13.1 Write `packages/device-ports/adapters/README.md` (devices supported, the profile file format, how to run `test:hardware`) and `apps/terminal/shells/README.md` (shell, packaging status, OQ-P22-2)
- [ ] 13.2 Update `design.md` where the build found a difference; add the open items (packaging, signing, update channel, encrypted desktop store OQ-P22-3)
- [ ] 13.3 `openspec validate pos-terminal-shell-peripherals --strict`; paste the output
- [ ] 13.4 Hand to P23: criterion 8 numbers and the PoC-4 reference
