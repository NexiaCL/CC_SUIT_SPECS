# Tasks: Phase 1 closeout (E0)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Specs workspace and read-only verification of three repos. Strict TDD adapted: the check scripts of group 1 are written first and fail before the edit they guard. One small step at a time.
Agent: `cc-admin-agent`, `cc-tenant-admin-agent` and `cc-maestra-agent` run the gate in their repo (read only); the orchestrator edits the specs workspace. Lane 0C, wave 0, first change.
Reports go to `openspec/changes/pos-phase1-closeout/reports/`.
Docker rules: one repo's database at a time; `COMPOSE_PROJECT_NAME=e0-<repo>`; ports through the repo's own variables on `127.0.0.1`; jest with `--maxWorkers=2` and db with `--runInBand`; tests that run git drop every `GIT_*` variable; no Playwright trace or screenshot that holds a credential. Before the first start: `docker ps` shows no container of job 026 or another lane.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch the factory provides (`factory/027-0C`) in each of the three repos; outside the factory create `feature/pos-phase1-closeout` from `main` of the specs workspace. Do not create a second branch
  Done: the factory branch is `factory/027c-wave0-platform-identity` (not `factory/027-0C`) in each of the three worktrees; no second branch created.
- [x] 0.2 `git branch --show-current` and `git status --porcelain` are clean in the specs workspace and in each repo (record the three repo commit ids in the report)
  Done for the three repos (branch `factory/027c-wave0-platform-identity`, clean): ADMIN `8b1f406`, TENANT_ADMIN `bd043a8`, MAESTRA `481fd68e`. The specs workspace is on `specs/027-phase2-pos-and-signing` with other lanes' uncommitted edits (58 entries): not clean, not mine; this session only touched its own files.
- [x] 0.3 Confirm the three repos sit side by side (`../CC_SUIT_ADMIN`, `../CC_SUIT_TENANT_ADMIN`, `../CC_SUIT_MAESTRA`) and that `docker ps` is empty of `027-*` and `e0-*` projects
  Done: the three worktrees sit side by side in `.factory-worktrees/027c-wave0-platform-identity/`; `docker ps -a` empty before the run.
- [x] 0.4 Check the ports 55432, 55433, 55434, 56432 to 56434, 3100, 3200, 3209, 4201, 4202 are free (`lsof -i :<port>`)
  Done: `lsof` found no listener on any of the listed ports before the runs.

## 1. Bookkeeping checks first (failing before the edits)

- [x] 1.1 Write `reports/check-bookkeeping.mjs` (a throwaway script kept in the report folder, no dependency) that reads the files and prints one line per rule: task 11.4 ticked; `OQ-SA10` present; each of the 3 walk-through tasks unticked with a `Blocked:` note; every column of B3.8 named in design D2 present; no SQL keyword outside Mermaid fences; `## ` heading count equal to the recorded count
  Done: `reports/check-bookkeeping.mjs`.
- [x] 1.2 Run it. Expected before the edits: 11.4 unticked, no OQ-SA10, no notes, 4 column groups missing. Save the output (it is the "before" evidence)
  Done: before evidence in `reports/2026-12-04-step-1-bookkeeping-before.txt` (9 FAIL; the two PASS are the SQL and heading rules).
- [x] 1.3 Record the heading count of Document 4 (`grep -c '^## ' docs/pos-platform/03-phase1-product-master-data-model.md`) in the report
  Done: Document 4 has 36 `## ` headings (the script constant, unchanged after the edits).

## 2. Green gate (design D1). Agent must execute

- [x] 2.1 ADMIN: `npm ci`, `npx npm@11 install` in `web/`, `npm run verify`, `npm --prefix web run verify`, `npx serverless package --stage local` with an empty `HOME`, `npm --prefix web run e2e`, teardown, `docker compose down -v`. Paste the summary lines
  Done, all three repos green: `reports/2026-12-04-step-2-green-gate.md`.
- [x] 2.2 TENANT_ADMIN: the same, with `npm ci` in `web/`
  Done: `reports/2026-12-04-step-2-green-gate.md`.
- [x] 2.3 MAESTRA: the same, with `npm ci` in `web/`
  Done: `reports/2026-12-04-step-2-green-gate.md`.
- [x] 2.4 Compare the totals with the floor of the spec (609/457, 1381/822, 1445/767; e2e 18, 23, 21) and explain any lower number
  Done: every total equals the floor, none lower.
- [x] 2.5 Run the four drift scenarios of the spec: excluded ADMIN console, canonical pair, and the throwaway-copy drift (copy `../CC_SUIT_MAESTRA/web` to `/tmp/e0-drift/`, change one byte, run the TENANT_ADMIN script with that sibling, expect exit 1 naming the file, delete the copy)
  Done with a spec bug found: the literal scenario (one byte in the sibling, run the other console) exits 0 because the sibling check compares manifests only. Drift is caught by the changed console's own check (exit 1, names the file) and by `sibling drift` after `--write`. Evidence: `reports/2026-12-04-step-2-drift-scenarios.txt`. The throwaway copy was made in the session scratchpad instead of `/tmp` and deleted.
- [x] 2.6 `docker ps -a` and `docker volume ls` show no `e0-*` resource; `git status --porcelain` is empty in the three repos
  Done: no container and no `027c` volume remains; `git status --porcelain` is empty in the three worktrees.
- [x] 2.7 If any step failed: stop, write the report with "E1 not started" and hand back. Do not edit a repo to make it pass
  Not triggered: no step failed (the runner mistakes of the first attempts are in the report notes).

## 3. Document 4 update (task 11.4). Docs only

- [x] 3.1 Re-read the five changesets `../CC_SUIT_MAESTRA/db/changelog/changes/0027` to `0031` and confirm the four rows of design D2 are still exact (a changeset edited since this spec was written is a spec update first)
  Done: the five changesets 0027 to 0031 still match the four rows of D2 exactly.
- [x] 3.2 Edit B3.8 of `03-phase1-product-master-data-model.md`: the `corrects_event_id` row in `cost_event`; the `tenant_cost_setting` table; `retired_at` in `supplier_ref` and `variant_supplier` with the two rules; the append-only exception sentence
  Done in `docs/pos-platform/03-phase1-product-master-data-model.md` B3.8.
- [x] 3.3 Edit CR-7 (name `corrects_event_id`) and CR-11 (name the guard and keep "migration tool not built")
  Done (CR-7 and CR-11).
- [x] 3.4 Add the change-log row "B3.8 aligned with the built cost tables (job 027, E0)"
  Done as a new `### 21.4 Change log` at the end of the document (it had no change log; a `###` keeps the `## ` count at 36).
- [x] 3.5 Run the script of 1.1: column check passes, no SQL keyword, heading count unchanged
  Done: all rules pass for the document (11 of 11 after section 4).
- [x] 3.6 Tick `pos-master-costs/tasks.md` 11.4 and add the pointer line
  Done in `pos-master-costs/tasks.md`.

## 4. Runtime decision and blocked walk-throughs

- [x] 4.1 Add row OQ-SA10 to `pos-serverless-v3-alignment/design.md` (decision, reason, UNCONFIRMED marker, revisit condition)
  Done: row OQ-SA10.
- [x] 4.2 Add the dated `Blocked:` note under `pos-master-catalogue-web` 17.3 and 17.4 and `pos-tenant-admin-console-web` 14.3; leave the boxes unticked
  Done, dated 2026-12-09, boxes unticked.
- [x] 4.3 Run the script of 1.1 again: all rules pass. Save the output as the "after" evidence
  Done: `reports/2026-12-04-step-4-bookkeeping-after.txt`, 11 PASS, exit 0.
- [x] 4.4 `grep -n "runtime:" ../CC_SUIT_*/serverless.yml` shows `nodejs22.x` in the three repos
  Done: `nodejs22.x` in all three `serverless.yml` (ADMIN line 9, TENANT_ADMIN line 8, MAESTRA line 13).

## 5. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 5.1 No source file or test of the three repos is edited by this change. Record "N/A: no code changed" and the proof (`git status --porcelain` empty in each repo)
- [ ] 5.2 The only test-like artifact is the script of 1.1; confirm it fails on the "before" state and passes on the "after" state

## 6. Run Unit Tests and Verify Database State (MANDATORY)

- [ ] 6.1 The unit and db suites of the three repos ran in group 2; the report file is `reports/2026-12-04-step-6-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [ ] 6.2 Database pre and post state: each compose project is created and destroyed by the run, so the pre-state is "no project" and the post-state is "no project, no volume". Record both
- [ ] 6.3 Mark this step complete only after the report exists and the totals are compared with the floor

## 7. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [ ] 7.1 N/A for new endpoints: E0 adds none. Instead run one smoke per repo against the dev server started for the e2e run: `curl -i http://127.0.0.1:3100/.well-known/jwks.json` (ADMIN) answers 200 with a key set; TENANT_ADMIN and MAESTRA: one authenticated GET of a list route with a test token from their e2e support, 200 with `cache-control: no-store` or the documented header
- [ ] 7.2 Record command, status and the headers checked in the report. No data is created, so no restore is needed; confirm row counts are unchanged

## 8. E2E Testing with Playwright MCP (N/A: documents only)

- [ ] 8.1 Record N/A: no UI changed. The scripted Playwright suites ran in group 2 and their counts are in the report
- [ ] 8.2 The three MCP walk-throughs stay blocked (design D4). If Playwright MCP tools are available in this session, run them and tick; otherwise leave the notes of 4.2

## 9. Update Technical Documentation (MANDATORY)

- [ ] 9.1 Confirm `docs/pos-platform/03-phase1-product-master-data-model.md` and `../CC_SUIT_MAESTRA/docs/cost.md` now agree on the four items of D2 (cost.md is a repo file: if it differs, report it, do not edit it from here)
- [ ] 9.2 Write the final report `reports/2026-12-04-step-9-closeout.md`: the four required fixes with their state, the 9-row unticked table with the state of each row, the open questions OQ-E0-1 to OQ-E0-3
- [ ] 9.3 Run `openspec validate pos-phase1-closeout --strict` and `openspec validate pos-master-costs --strict`, `pos-serverless-v3-alignment`, `pos-master-catalogue-web`, `pos-tenant-admin-console-web` (all edited here); paste the output
- [ ] 9.4 Hand over to E1: "baseline green" or "baseline failed, E1 not started"
