# Tasks: MFL contingency levels (M11)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane L16 (first of M11, M12), wave 5. Owned paths: `packages/mfl-core/src/levels/**`.
Reports go to `openspec/changes/pos-mfl-contingency-levels/reports/` of the specs workspace.
Test and fixture paths written without a prefix (for example `tests/...`) are relative to the package or service of the task, inside the owned paths; the root `tests/**` and `scripts/**` belong to lane 0B except where the owned paths say otherwise.
No Docker and no database. Jest `--maxWorkers=2`; tests that run `git` drop every `GIT_*` variable; no lockfile commit from the lane.
Key hygiene: nothing secret exists in this change. Tax statements: none; N0 and N1 are unvalidated (doc 3 section 7.8).
Frozen inputs read only: E7b, E7, K9 schema excerpt (from `../CC_SUIT_TENANT_ADMIN`, read only).

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the factory worktree branch (`factory/027-L16`) or create `feature/pos-mfl-contingency-levels` from the wave base
- [ ] 0.2 Verify `git branch --show-current` and a clean `git status`
- [ ] 0.3 Confirm M06 and M07 are merged (health answers exist) and `packages/mfl-core/src/levels/index.ts` is the empty E6 stub

## 1. State machine

- [ ] 1.1 Write failing tests for the six edges, the stability boundary (119 and 120 seconds), `degraded` and `in_doubt` local, standby only when ready, store without a branch server
- [ ] 1.2 Implement `initialLevelState`, `nextLevelState` with `localHealthySince` handling; make pass
- [ ] 1.3 Write the failing anti-flapping test (20 alternations of 30 seconds, one N0 to N1 transition and no return); make pass
- [ ] 1.4 Write failing tests for `reportedSigningLevel`, `canSign`, `warnSupervisor` (the 3-row table) and the K9 enum excerpt fixture with the sibling commit id (the fixture is compared with the sibling file when present); implement; make pass

## 2. Health mapping, meters, scripted scenario

- [ ] 2.1 Write failing tests for `observationFromHealth` (six inputs) built from the `HealthResponse` schema of `instance.v1.yaml`; implement; make pass
- [ ] 2.2 Write failing tests for `LevelMeter` (6 hours N1, 30 minutes BLOCKED, remainder N0 of 86,400 seconds); implement; make pass
- [ ] 2.3 Write the scripted everything-down scenario with health fakes and a fake `FiscalPort` set returning `NO_INSTANCE`; failing first; make pass; check zero stored documents

## 3. Vectors

- [ ] 3.1 Write the generator test and the 14 scenarios of `design.md` D4 in `vectors/scenarios.ts`; failing byte-equality test against the committed file
- [ ] 3.2 Generate `vectors/levels.v1.json` at `packages/mfl-core/src/levels/vectors/levels.v1.json` with a `$comment` naming P23 as reader (read from the sibling, never copied into the POS repository, F-2); make pass; check that changing `stabilitySeconds` changes the file; add the "Stable path" test

## 4. The N2 guard

- [ ] 4.1 Write the failing exhaustive test (750 cases) and the random test (10,000 sequences, seeds 1 to 10,000)
- [ ] 4.2 Write the repository scan test and `no-n2-allowlist.json` (this test and the K9 fixture; each reason at least 20 characters), the planted-token case and the comment case in temporary copies, the catalogue scan; make pass
- [ ] 4.3 Write `packages/mfl-core/src/levels/README.md` (rules, UNCONFIRMED labels, what the terminal must do, vectors and who reads them (P24 own vectors, P23 reads this file from the sibling), UNCONFIRMED readings F-1 and F-3 with their fallbacks) and keep the word N2 out of quoted or assigned forms there
- [ ] 4.4 Refactor; run `typecheck`, `lint`, `check:secrets`, `check:no-key-deps`, `scripts/check-lane-ownership.mjs L16`

## 5. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 5.1 List the tests that exist after the groups above and map each to a scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones
- [ ] 5.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name or on a `GIT_*` variable (tests that run `git` drop every `GIT_*` variable from the child environment)
- [ ] 5.3 Mutation spot check: break the behaviour named in the first scenario of each spec (one line each) and confirm the matching test fails; restore

## 6. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 6.1 Prepare: no database is used by this change; record that in the report and capture `git status` and the lockfile hash as the baseline
- [ ] 6.2 Run the targeted tests of this change first (`npm test -w <workspace> -- --maxWorkers=2`) and record passed, failed and skipped
- [ ] 6.3 Run `npm run verify` of `../CC_SUIT_MFL` (Jest `--maxWorkers=2`, Docker steps through the slot script) and record totals, runtime and flaky tests
- [ ] 6.4 Verify the post-test state equals the baseline; restore and document any difference
- [ ] 6.5 Confirm no container or volume of the project was started
- [ ] 6.6 Write the report `openspec/changes/pos-mfl-contingency-levels/reports/YYYY-MM-DD-step-6-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup)
- [ ] 6.7 Mark this step complete only after the tests pass and the report exists

## 7. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: this change serves no HTTP endpoint (a pure module). The curl step is N/A.

- [ ] 7.1 Record N/A with this reason in the report
- [ ] 7.2 Instead run `node` on the built module with the vector file and print, for each of the 14 scenarios, the final phase and the reported level; confirm none prints `N2`

## 8. E2E Testing with Playwright MCP

- [ ] 8.1 Record N/A: no user interface in this change

## 9. Update Technical Documentation (MANDATORY)

- [ ] 9.1 Update `packages/mfl-core/src/levels/README.md` with commands copy-pasted from a green run
- [ ] 9.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [ ] 9.3 Run `openspec validate pos-mfl-contingency-levels --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit
