# Tasks: shared drift check lists POS and MFL (E8)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD: failing test, then the script change, then refactor. One small step at a time.
Target repos `../CC_SUIT_ADMIN`, `../CC_SUIT_TENANT_ADMIN`, `../CC_SUIT_MAESTRA`, one at a time, wave 5, no Docker. Agents: `cc-admin-agent`, `cc-tenant-admin-agent`, `cc-maestra-agent`.
Reports go to `openspec/changes/pos-shared-drift-siblings/reports/`.
Tests that run git or bash scripts drop every `GIT_*` variable from the child environment; tests build temporary repositories under `os.tmpdir()` and never touch the real checkouts; jest `--maxWorkers=2`.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the factory branch of the lane in each repo (`factory/027-E8`); outside the factory create `feature/pos-shared-drift-siblings` from `main` in each repo. Do not create a second branch _(build: branch `par/e8` from `origin/qa` in a worktree of each repo (ADMIN e484205, MAESTRA 9a7df87d, TENANT_ADMIN 8cdaf2f))_
- [ ] 0.2 `git status` is clean in the three repos; confirm E3 is merged and `../CC_SUIT_POS/scripts/check-shared-drift.sh` exists (E6 is not built: MFL is absent by design, see design.md Update 2026-12-24); record the five commit ids
- [x] 0.3 Run the current check in each repo with explicit siblings (`bash scripts/check-shared-drift.sh ../CC_SUIT_POS`, MFL is absent) to learn the real baseline before any edit: expected `identical to` once. Any difference is a defect of E3 or E6 to hand back, not to patch here _(build: baseline read from the code: ADMIN and MAESTRA lists differ (each omits itself), siblings are `../../CC_SUIT_X` (design Update lane par5-e8))_
- [x] 0.4 `diff` the ADMIN and MAESTRA scripts (expected empty) and the TENANT_ADMIN script (expected: the K9 section only); record the result _(build: ADMIN vs MAESTRA: only the default list; TENANT_ADMIN: K9 section, list, comments; test files differ (accepted-deviation cases only in ADMIN))_

## 1. Sibling list and extra-file reporting (ADMIN first, TDD)

- [x] 1.1 In `../CC_SUIT_ADMIN/tests/shared/check-shared-drift.test.ts` write the failing cases: five repositories side by side print four `identical to` lines; only three repositories print two lines and two `not found, skipped` warnings; a lone checkout exits 0; explicit argument overrides; byte changed in POS; file missing in MFL; extra hook in POS only (with the `all five repositories together` line); extra `test-support/tenant-isolation` file in MFL only; per-repo files outside the shared set pass _(build: ADMIN `1102e0c`, 17 new cases in a nested fixture)_
- [x] 1.2 Update the existing case "without arguments checks the default siblings" so it asserts the two new warnings _(build: done)_
- [x] 1.3 Edit `scripts/check-shared-drift.sh`: `DEFAULT_SIBLINGS` with the five entries; add the one explanatory line after a drift report; make 1.1 and 1.2 pass _(build: done)_
- [x] 1.4 Refactor: none expected; run the whole test file and `bash scripts/check-shared-drift.sh` against the real siblings (warnings or identical lines only) _(build: done; real worktree siblings: two `identical to`, two warnings)_

## 2. --require-all (ADMIN)

- [x] 2.1 Write the failing cases: missing MFL with the flag exits 1 with `required sibling not found: ../CC_SUIT_MFL`; all present exits 0; explicit list `--require-all ../CC_SUIT_MAESTRA ../nope` exits 1 naming `../nope`; flag before and after the arguments gives one result; `--write --require-all` exits 2 and leaves the manifest unchanged; `package.json` `verify` and `check:shared-drift` do not contain the flag _(build: done)_
- [x] 2.2 Implement argument parsing (flag anywhere, `--write` conflict, usage message) and the error branch; make 2.1 pass _(build: done)_
- [ ] 2.3 Run `npm run typecheck`, `lint`, `npm run test:unit -- tests/shared`, then `npm run verify` (alone, one database)

## 3. Same change in MAESTRA

- [x] 3.1 Copy the test file from ADMIN (`cp -p`; the two test files are identical today) and run it: fails _(build: 15 failed before the copy of the script)_
- [x] 3.2 Copy the script from ADMIN (`cp -p`; the two scripts are identical today) and run the tests: pass _(build: MAESTRA `eef4ccf6`)_
- [x] 3.3 `bash scripts/check-shared-drift.sh --require-all` against the real five checkouts, expecting four `identical to` lines (record the output) _(build: worktrees e8: two `identical to` + POS and MFL warnings, `--require-all` exits 1 naming both; primary checkouts still old shared files, MFL has only a README (not touched))_
- [ ] 3.4 `npm run verify` in MAESTRA

## 4. TENANT_ADMIN: list, flag and K9 de-duplication

- [x] 4.1 Write the failing cases of group 1 and 2 in `tests/shared/check-shared-drift.test.ts` (same helper; copy from ADMIN) _(build: done)_
- [x] 4.2 Write failing K9 cases in `tests/shared/check-shared-drift-k9.test.ts`: POS with `contracts/k9`, default list gives the K9 line once; explicit list once; difference reported once; two spellings of one path once; POS with `vendor/k9` only gives no K9 line; the existing cases unchanged _(build: done (5 new K9 cases))_
- [x] 4.3 Edit the script: list, flag, parsing, extra line (same hunks as ADMIN), and the K9 loop over a de-duplicated list of real paths; make 4.1 and 4.2 pass _(build: TENANT_ADMIN `db12bb2`)_
- [x] 4.4 `diff` against the ADMIN script shows only the K9 section and its hunks; record the diff size _(build: diff against ADMIN is 84 lines: K9 section, comments, K9 constants)_
- [x] 4.5 `bash scripts/check-shared-drift.sh --require-all` against the real five checkouts: four `identical to` lines and no K9 line for POS (record) _(build: same as 3.3)_
- [ ] 4.6 `npm run verify` in TENANT_ADMIN

## 5. Review and Update Existing Unit Tests (MANDATORY)

- [x] 5.1 List every existing test that reads the script output or the default list (`grep -rn "check-shared-drift" tests docs package.json`) and confirm each still passes; record any assertion changed and why _(build: done: only the three test files and docs/dev-environment.md read the script; no existing assertion changed)_
- [x] 5.2 Confirm no test depends on the sibling folders being absent or present on the machine (they use temporary repositories) _(build: done)_

## 6. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 6.1 Targeted: `npx jest --selectProjects unit tests/shared --maxWorkers=2` in each repo _(build: ADMIN 100, MAESTRA 96, TENANT_ADMIN 110 passed)_
- [ ] 6.2 Required: `npm run verify` in each repo (root), one repo at a time, with the five repos side by side; totals must not be below the final QA floor (609, 1381, 1445 unit passed) plus the new cases
- [ ] 6.3 Database state: E8 touches no table. Capture `docker ps -a` before and after, and a row count of one table per repo only if the verify starts a database; both must be unchanged at the end
- [ ] 6.4 Write `reports/2026-12-04-step-6-unit-test-and-db-verification.md` (template of `docs/openspec-tasks-mandatory-steps.md`)

## 7. Manual Endpoint Testing with curl (MANDATORY)

- [ ] 7.1 N/A: no HTTP endpoint. Instead the manual check is the script itself against the real checkouts: default list, `--require-all`, a temporary byte change in a throwaway copy of POS under `/tmp` (never in the real repo) exits 1 naming the file; delete the copy. Document commands and output

## 8. E2E Testing with Playwright MCP (N/A)

- [x] 8.1 Record N/A: no UI _(build: N/A)_

## 9. Update Technical Documentation (MANDATORY)

- [x] 9.1 Edit "Shared files" of `docs/dev-environment.md` in the three repos (list, warning rule, `--require-all`, the all-five rule); edit the sibling sentence of `docs/onboarding-new-unit.md` in ADMIN and TENANT_ADMIN only where it names the siblings _(build: dev-environment.md in the three repos; onboarding notes name no sibling list, left unchanged)_
- [x] 9.2 Doc test of the spec (`CC_SUIT_POS`, `CC_SUIT_MFL`, `--require-all`, `all five repositories`) passes _(build: doc case in the shared test file passes)_
- [x] 9.3 `openspec validate pos-shared-drift-siblings --strict`; paste the output _(build: `Change ... is valid`)_
- [x] 9.4 Hand to the orchestrator: the wave 5 gate command `bash scripts/check-shared-drift.sh --require-all` for the three repos and for P23 task 1.2 _(build: handoffs/par5-e8.md)_
