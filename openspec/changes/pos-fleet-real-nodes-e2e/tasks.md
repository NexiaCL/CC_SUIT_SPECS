# Tasks: POS fleet real-nodes e2e (P21)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Test-first throughout: for every helper, the unit test is written before the helper; the Playwright scenarios are written before the harness code that satisfies them and are run in this wave.
Target repo `../CC_SUIT_TENANT_ADMIN`, agent `cc-tenant-admin-agent`, wave 6 (serial, exclusive Docker, Playwright runs here). Owned paths: `web/e2e/fleet/**` and `web/e2e/support/**` only; no edit of `web/playwright.config.ts`, `web/e2e/fleet.spec.ts`, `web/e2e/zz-resilience.spec.ts` or any `src/**` file.
Reports go to `openspec/changes/pos-fleet-real-nodes-e2e/reports/` of the specs workspace (and the measured distribution to `web/e2e/fleet/reports/`).
Preconditions: P15, P16, P17, P18, P04, P03 and E1 are merged on the integration branches of the four repositories and `npm run verify` is green in each; no other lane runs; `docker ps` lists no `027-*` container; the machine has at least 6 GB for Docker. Ports of design D1 are free (`lsof -i :<port>`). Playwright runs with one worker; `trace`, `screenshot` and `video` stay off.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the branch of the factory worktree for TENANT_ADMIN; outside the factory create `feature/pos-fleet-real-nodes-e2e` from the integration branch. Do not create a second branch
- [ ] 0.2 Record in the report the exact start commands and variables used for ADMIN, MAESTRA, the TENANT_ADMIN backend, the POS gateway, the branch server and the terminal build, taken from each repository's own `docs/dev-environment.md` or `CLAUDE.md` (finding F-6), and any difference
- [ ] 0.3 Run `npm run verify` of TENANT_ADMIN and the baseline `npm run web:verify` e2e (`fleet.spec.ts`) once to prove the baseline is green before any change
- [ ] 0.4 Read the enrolment screen of the merged P04 code (labels, roles, test ids) and the connectivity chip of P18; write the selectors as accessible names in `web/e2e/support/terminal-pages.ts`; if the PIN cannot be entered in the screen, stop and report (finding F-3)
- [ ] 0.5 Spike (one sitting): which issuer wiring works for the real-mode backend (merged key set with one `iss`, or real ADMIN users); record the result and the files needed (OQ-P21-2)

## 1. Harness helpers (unit tests first, fake child processes)

- [ ] 1.1 Write failing tests for `assertLocal` use in the harness (refused hosts, `https`, `AWS_*`, `*PROD*`) and the plan builder (every spawn bound to `127.0.0.1`); implement `web/e2e/support/real-nodes-plan.mjs`
- [ ] 1.2 Write failing tests for the free-port check (port taken names the variable, nothing started) and the readiness waiter (order, 60 s timeout, last 20 redacted lines); implement `ports.mjs` and `ready.mjs`
- [ ] 1.3 Write failing tests for teardown (reverse order, SIGKILL after 10 s, runs after a failed `beforeAll`, no listener left) and implement `teardown-real.mjs`
- [ ] 1.4 Write failing tests for secrets (modes 0700 and 0600, redaction of bearer, JWT-shaped strings and digits after `pin`, logs deleted unless `E2E_KEEP_LOGS=1`) and implement `secrets.mjs` and `redact.mjs`
- [ ] 1.5 Write failing tests for `cors-proxy.mjs` (path preserved, preflight, other origin, unknown path 404) and implement it
- [ ] 1.6 Write `harness-env.real.json` and a test that `MASTER_FEED_URL` is set there and that `harness-env.json` is byte-identical to its previous version
- [ ] 1.7 Write failing tests for the provisioning helpers (terminal creation returns the PIN only to the caller, branch identity file content and mode, ADMIN issue call with the harness key) against fakes; implement `provision.mjs`
- [ ] 1.8 Refactor: one HTTP helper with timeout used by the readiness waiter and the provisioning helpers

## 2. Fleet dashboard spec (scenarios first)

- [ ] 2.1 Write `web/e2e/fleet/real-nodes.spec.ts` with the scenarios of `fleet-dashboard-real-nodes` (green stores and states, silent terminal with keyboard and axe, recovery, branch stopped and back, store dark, behind then caught up, loading, failed refresh and retry, disabled save, other tenant); it fails (red) because the harness does not start nodes yet
- [ ] 2.2 Implement `real-nodes.mjs` (start in dependency order, probes, store and terminal creation, terminal enrolment through the screen, branch provisioning) until the first scenario passes
- [ ] 2.3 Make the silent-terminal and recovery scenarios pass (page close and reopen in the same browser context)
- [ ] 2.4 Make the branch-stopped, branch-back and store-dark scenarios pass (process control helpers with SIGSTOP and SIGCONT or stop and start with the same identity file; record which)
- [ ] 2.5 Make the behind-then-caught-up scenario pass using the proxy block control of the CORS proxy (a time-boxed block of the K4 routes for one origin)
- [ ] 2.6 Make the loading, retry and disabled-button scenarios pass with the existing page object helpers
- [ ] 2.7 Run the whole spec 3 times in a row; record pass counts and durations; a flaky scenario is a finding, not a retry setting

## 3. Propagation spec

- [ ] 3.1 Write `web/e2e/fleet/propagation-real-nodes.spec.ts` with the scenarios of `propagation-real-nodes`; the checker function for `excluded_clock` has its own unit test with the failure message
- [ ] 3.2 Implement the master write helper (product category through the master API with a token of the real issuer) and the report reader; make the single-change scenario pass
- [ ] 3.3 Make the five-change distribution scenario pass; write the distribution file (p50, p95, max, share, excluded counts by reason) to `web/e2e/fleet/reports/`
- [ ] 3.4 Make the gateway-stopped and gateway-back scenarios pass; when the poll path misses 20 s, report the measured maximum and the budget terms instead of changing a constant here
- [ ] 3.5 Confirm `MASTER_FEED_URL` is used (not the file feed) and that no sample stays pending after 40 s

## 4. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 4.1 Run the unit tests of every workspace this change touches and of the E3 skeleton tests (`workspaces`, `scripts`, `stubs`, `paths`, `ownership`); update only the stub tests that this change legitimately outdates (a stub that became real), never a frozen contract test
- [ ] 4.2 Map every scenario of `specs/*/spec.md` of this change to a test (table in the report: scenario, test file, test name); add the missing tests before the code is considered done
- [ ] 4.3 Mutation spot check by hand for the three rules with the highest risk named in `design.md` (change the rule, see a test fail, restore)

## 5. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 5.1 Prepare: no table is created by this change; capture the baseline of the databases it connects to (user table count per database) through `scripts/with-docker-slot.sh` so the post-test check can prove nothing changed
- [ ] 5.2 Run targeted tests (`npm run test:unit --workspace <workspace>` with `--maxWorkers=2`, database tests with `--runInBand`); record passed, failed, skipped (0 skipped expected)
- [ ] 5.3 Run the broader suite `npm run verify` (Docker steps through the slot script); record totals and runtime
- [ ] 5.4 Verify the post-test database state equals the baseline (test data is removed by the tests; no leftover rows); restore if not
- [ ] 5.5 `npm run db:destroy`; confirm `docker ps` and `docker volume ls` list nothing of the project
- [ ] 5.6 Create `openspec/changes/pos-fleet-real-nodes-e2e/reports/YYYY-MM-DD-step-5-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [ ] 5.7 Mark this step complete only after the tests pass and the report exists

## 6. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [ ] 6.1 Start the real-mode stack through the harness (ports of design D1 free first); use tokens obtained from the real ADMIN for the harness user only, never print them
- [ ] 6.2 With `curl` read `GET /v1/fleet/stores`, `/v1/fleet/stores/{storeId}` and `/v1/fleet/propagation?store_id=` of the real-mode backend (200 with the real fleet administrator token, 401 without a token, 404 for a store of another tenant) and compare with what the console shows
- [ ] 6.3 This change adds no write route. The harness writes only through existing routes (store, terminal, enrolment, master category). Run the baseline `web/e2e/support/teardown.mjs` at the end and verify the tenant row counts equal the baseline captured in step 5.1
- [ ] 6.4 Check response headers named in the specs (`X-Sync-*`, `Cache-Control`, `Retry-After` where applicable) and that no body or token appears in the service log
- [ ] 6.5 Document every command and response (with tokens replaced by `<token>`) in `reports/YYYY-MM-DD-step-6-curl.md`

## 7. E2E Testing with Playwright (MANDATORY if applicable - AGENT MUST EXECUTE in wave 6)

- [ ] 7.1 AGENT MUST EXECUTE in this wave: run `npx playwright test e2e/fleet/real-nodes.spec.ts e2e/fleet/propagation-real-nodes.spec.ts` with the harness and record the result, the duration and the distribution file
- [ ] 7.2 Component and unit tests of the lane run with the Angular test builder (Vitest) and cover loading state, visible error with retry and disabled buttons during a request
- [ ] 7.3 Playwright config sets `trace: 'off'` and `screenshot: 'only-on-failure'` with no request bodies, so no credential is stored in an artifact

## 8. Update Technical Documentation (MANDATORY)

- [ ] 8.1 Add a section "Real-nodes e2e" to `web/README.md` or `docs/dev-environment.md` (inside the owned path only: a `web/e2e/support/README.md`) with the processes, ports, variables, how to run (`npx playwright test e2e/fleet/real-nodes.spec.ts`), expected duration, how to stop leftovers and the safety rules
- [ ] 8.2 In the report record the runtime of both specs, the memory used, the distribution file path, the issuer wiring chosen (OQ-P21-2), and a list of every defect found in other lanes (with the lane and the symptom) rather than patching them here
- [ ] 8.3 If the build finds a difference with `design.md` (a route, a number, a name), update the OpenSpec artifacts first (AGENTS.md section 7), name the change in the report and continue only after the orchestrator confirms the edit touches no frozen contract
- [ ] 8.4 In the report list every input this change needed that no frozen contract provides (the list in `design.md` "Needed but not in a frozen input") and what was done about each

## 9. Lane gate

- [ ] 9.1 TENANT_ADMIN has no lane-check script: run `git diff --name-only <wave base>..HEAD` and confirm every path starts with `web/e2e/fleet/` or `web/e2e/support/`, and that `web/playwright.config.ts`, `web/e2e/fleet.spec.ts`, `web/e2e/zz-resilience.spec.ts` and `src/` are untouched; no lockfile change
- [ ] 9.2 `npm run verify` of TENANT_ADMIN green; `git status` shows no secret, certificate, key or token file

