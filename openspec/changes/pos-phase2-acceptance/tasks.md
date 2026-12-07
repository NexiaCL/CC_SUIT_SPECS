# Tasks: Phase 2 and Phase 2S acceptance (P23)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. Strict TDD adapted to a test change: the harness libraries and the controls (mutants, positive controls) are written test first and must fail before they pass; a criterion run is then executed and reported. One criterion at a time. No product code is edited to pass (owned paths: `proposal.md`).
Target repos `../CC_SUIT_POS` (agent `cc-pos-agent`) and `../CC_SUIT_MFL` (agent `cc-mfl-agent`); the fleet suite runs from `../CC_SUIT_TENANT_ADMIN` (agent `cc-tenant-admin-agent`, read only). Wave 6, serial, exclusive Docker: nothing else runs on the machine.
Reports go to `openspec/changes/pos-phase2-acceptance/reports/` of the specs workspace.
Docker rules: Docker has 6 GB; one stack session; ports bound to `127.0.0.1`; `COMPOSE_PROJECT_NAME` prefix `027-acc-<repo>`; jest `--maxWorkers=2` for unit, `--runInBand` for db; tests that run git drop every `GIT_*` variable; no Playwright trace or screenshot with credentials; no real certificate, authority or production endpoint; `docker compose down -v` at the end.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [ ] 0.1 Use the factory branch of the wave (`factory/027-wave-6`) in POS and MFL; outside the factory create `feature/pos-phase2-acceptance` from the integration branch of each. Do not create a second branch
- [ ] 0.2 `git status` clean in both repos; `git log -1` of the five repos recorded; the P23 row of the lane file exists (OQ-P23-6) or the orchestrator confirms the paths; `scripts/check-lane-ownership.mjs` accepts the lane
- [ ] 0.3 `docker ps -a`, `docker volume ls`, `docker network ls` show nothing of `027-*`; nothing else is running (`lsof -i :3100 -i :3200 -i :3300 -i :3400 -i :4201 -i :4202 -i :4203 -i :4204` is empty); Docker memory is 6 GB (`docker info`)
- [ ] 0.4 Read the S-2 change files named in `proposal.md` that this change quotes by id (P01, P03, P09, P11, P18, P19, P20, P21, P25, M04, M09, M10, M12) and list in the report every value this spec says "per P0N" with the value found; a missing or different one is a spec update first

## 1. Baseline and stack script (TDD)

- [ ] 1.1 Write failing tests `tests/acceptance/stack.test.ts` for `stack.mjs up --check-only`: five commit ids printed, `baseline ok`; missing sibling exits 1 naming it; leftover `027-*` container exits 1; the script text contains `--require-all`; production variable refused (`SII_ENVIRONMENT=PRODUCTION`); occupied port 3300 refused
- [ ] 1.2 Implement `scripts/acceptance/stack.mjs` (`up`, `down`, `status`, `--check-only`): baseline checks, one compose project per repo with the prefix, port table of the plan, Liquibase one at a time, `docker stats` sampling every 5 s to `reports/<date>-resources.csv`, LIMITED flag above 5.0 GB; make 1.1 pass
- [ ] 1.3 Write failing tests for `down`: no resource with the prefix remains and the temporary folder is removed; run `up` then `down` once on the real machine and paste `docker ps -a` before and after
- [ ] 1.4 Write the failing bridge-double parity check (the operations the outbox uses exist in the double and in `../DTE-SII-BRIDGE/docs/api-spec.yml` with the same required fields); if the double does not exist stop and raise a spec update against M09
- [ ] 1.5 Run `npm run verify` in the five repos one at a time and `bash scripts/check-shared-drift.sh --require-all` in the three Phase 1 repos; paste the summary lines (this is the precondition, not a criterion)

## 2. Harness libraries (TDD)

- [ ] 2.1 Write failing tests for `tests/acceptance/seeds.json` and `targets.json` (content of the spec, `status` and `source` on every target) and a reproducibility test (same seed gives byte-identical generated inputs); create the files; make them pass
- [ ] 2.2 Write failing dependency test that `tests/acceptance/oracle/**` imports none of `vendor/pos-domain`, `packages/numbering`, `packages/fiscal-port`, `packages/test-signer` (repeat in MFL); implement the oracle (decimal arithmetic with `BigInt`, half-up rounding, range checker, five-equality totals check) test first with 30 hand-computed cases including the butter 3 x 0.250 and x.5 boundaries
- [ ] 2.3 Write failing tests for the report validator (no MET without a number and a control result; PLACEHOLDER label; addendum rule; the 8 items of "Not proved"); implement `scripts/acceptance/report.mjs`
- [ ] 2.4 Write failing tests for the log and report scanner (private key markers, Luhn runs, PINs, tokens) including the planted control line; implement
- [ ] 2.5 Write failing tests for `run.mjs --dry-run all` (23 criteria, skew, web suites, order, seeds, targets, starts nothing); implement `scripts/acceptance/run.mjs`
- [ ] 2.6 Write the boundary test (no product import of `tests/acceptance` or `tests/skew`) and the `package.json` entries `acceptance:stack` and `acceptance:run`; refactor; run POS and MFL `typecheck` and `lint`

## 3. Controls and mutants first (they must fail on bad input)

- [ ] 3.1 Receiver that acknowledges and discards: the P-1 count check reports 0 of 200 (control detected)
- [ ] 3.2 Restore without counter recovery: the P-2 run raises `UUID_MISMATCH` alerts (control detected)
- [ ] 3.3 Tampered total (one smallest unit): the P-4 check blocks 10 of 10
- [ ] 3.4 Overlapping leases: the S-1 checks and the property test flag 100 of 100 overlapping sets
- [ ] 3.5 Split-transaction instance: the S-2 check finds at least one violation in 100 kills
- [ ] 3.6 Planted key bytes in a control file and in the heap of a control process: the S-3 scan finds at least one hit in each
- [ ] 3.7 Terminal marker scan with 50 A markers present and 50 B markers absent for P-9 (positive control)
- [ ] 3.8 Record each control result in `reports/<date>-controls.md`; no criterion run starts until all eight pass

## 4. Criteria P-1 and P-2 (`phase2-sales-and-sync-criteria`)

- [ ] 4.1 Write the failing P-1 test (200 sales offline, both topologies, coverage rule, totals equality, K5 count 200); implement the terminal harness and the TCP proxy; run it; write `criterion-P-01.md`
- [ ] 4.2 Write the failing P-2 tests (3 resends of every batch; 12 named kill points; the dry-run await count and one kill per point; 100 seeded random kills; journal replay; key reuse and UUID mismatch alerts; restored terminal and the control; chaos seeds 1 to 20 on the real transports through the branch server); run; write `criterion-P-02.md` with N and the instants
- [ ] 4.3 Keep the scan-to-line samples of P-1 for P-8

## 5. Criteria P-3 and P-4

- [ ] 5.1 Write the failing P-3 tests (butter, weighted item, 50 stamp comparisons with the master, changed price stamped with the new version); run against the real K4 feed; write `criterion-P-03.md`
- [ ] 5.2 Write the failing P-4 tests (1,000 baskets through the test signer and the real local instance, tax category coverage, 20 rounding boundary baskets, 10 tampered totals); run; write `criterion-P-04.md` with the 0.3% bound sentence

## 6. Criteria P-5 to P-10

- [ ] 6.1 P-5 till (limit minus 1, equal, plus 1; provisional close with 5 unsynced sales; closed till totals unchanged): test, run, `criterion-P-05.md`
- [ ] 6.2 P-6 returns (linked credit note, retired product at retention minus 1 and plus 1 day, quantity above sold): test, run, `criterion-P-06.md`
- [ ] 6.3 P-7 offline credentials (revoked user at lease expiry minus 1 s and plus 1 s, override within and above limits, terminal and cloud report rows): test, run, `criterion-P-07.md`
- [ ] 6.4 P-8 scan-to-line from the P-1 samples topped up to 1,000: PARTIAL unless the P22 report exists; `criterion-P-08.md`
- [ ] 6.5 P-9 isolation (50 markers per tenant, byte scan, 10 foreign feed requests, foreign store upload, database level, tenant from the token): test, run, `criterion-P-09.md`
- [ ] 6.6 P-10 stale replica (master stopped, maximum age 120 s, 119 s, past the limit with the policy off and on, recovery time): test, run, `criterion-P-10.md`

## 7. Criteria P-12 and P-13

- [ ] 7.1 P-12 enrolment against the real registry and issuer (valid PIN, start without PIN, three equal refusals and the minimum duration, source lock at the configured limit, revocation bound with a 20 s token, wrong store, PIN scan of logs): test, run, `criterion-P-12.md`
- [ ] 7.2 P-13: start real nodes (gateway, branch server, 6 terminals), run the P21 fleet suite from TENANT_ADMIN with trace and screenshot off, plus the scenarios of the spec that the suite does not cover (green, silent terminal, store dark, price behind, N1, UI states); `criterion-P-13.md` with the suite counts

## 8. Criteria S-2 to S-10 and the in-doubt matrix (MFL)

- [ ] 8.1 S-2: warm-up of 200 requests for the p99 window, 100 seeded kills with the phase trace, invariant after each, at least 10 in the commit window (repeat with shifted seeds up to 3 times), split-transaction control; `criterion-S-02.md`
- [ ] 8.2 S-3: key scans of storage, heap snapshot and traffic after 200 signed documents, positive controls, `check:no-key-deps` in both repos; `criterion-S-03.md`
- [ ] 8.3 S-4: cloud signing with local stopped (1,000 requests, p95 and switch time), promoted standby range, the 6-variant in-doubt matrix of 20 runs each, same-key test; `criterion-S-04.md`
- [ ] 8.4 S-5 annulment by both policy paths; `criterion-S-05.md` with the OQ-17 statement
- [ ] 8.5 S-6 outbox (1,000 documents, 50 dropped responses, duplicate-number answer, oldest-unsent age with a 120 s outage); `criterion-S-06.md`
- [ ] 8.6 S-7 all unreachable, suspend and resume, no-N2 collection over every heartbeat of the run and the source search; `criterion-S-07.md`
- [ ] 8.7 S-8 conformance on four targets and the case-list hash comparison; `criterion-S-08.md`
- [ ] 8.8 S-9 numbering administration (expiry alert, 500 issued and 20 voided listed by range, lease gap); `criterion-S-09.md`
- [ ] 8.9 S-10 parity script and 200 sampled documents, production request refused on each instance kind; `criterion-S-10.md`

## 9. Criterion P-11 propagation (heavy, alone)

- [ ] 9.1 Confirm nothing else runs (`docker stats`, `ps`); start the reference stores: store with branch server and 6 terminals, store without server and 6 terminals
- [ ] 9.2 Write the failing P-11 tests and the host-clock oracle; run the five runs (server hint up; server hint down; no server own socket up; no server socket down; server with one terminal offline), 30 changes each, 10 s apart
- [ ] 9.3 Resolve the TENANT_ADMIN propagation samples (`fleet:resolve --tenant <id>`), compare the two instruments per sample, list differences above 1,000 ms
- [ ] 9.4 Write `criterion-P-11.md` and `<date>-propagation-report.md` with the numbers, the samples above 20 s, the derived poll interval and the limits sentences

## 10. Criterion S-1 uniqueness and the folio property (heavy, alone)

- [ ] 10.1 Write the failing property test (1,000 non-overlapping sets, 100 overlapping, ledger constraints, restore test); run it against the real ledger; keep the output
- [ ] 10.2 Write the failing 2,000-request overlap mutation run and the 50,000-request run script with 24 clients, the distribution of the spec, two document types, the 60-minute cap; run the mutation first, then the full run
- [ ] 10.3 Run the oracle over the ledger: distinct triples, numbers inside leases, per-instance counts, latency percentiles, throughput; `criterion-S-01.md` with the 0.006% bound sentence

## 11. Skew matrix (R-4)

- [ ] 11.1 Write the failing matrix generator test (33 cells, ids, REAL and SYNTHETIC labels with fixtures); implement `tests/skew/matrix.ts` and the per-contract fixtures using the negotiation code of K4, K9, sync-v1 and the port
- [ ] 11.2 Write the failing hold tests (sync hold with 20 sales and resume, K4 hold, signing path out of window, no path in window, the topology run with 50 sales); implement and run
- [ ] 11.3 Run the domain library vectors (baseline against current) on the terminal and cloud copies
- [ ] 11.4 Write `<date>-skew-matrix.md` with 33 rows and the list of contracts that have only SYNTHETIC cells

## 12. E2E Testing with Playwright MCP: web suites and the blocked walk-throughs (MANDATORY if applicable - AGENT MUST EXECUTE)

- [ ] 12.1 Run the terminal Playwright suite, then the fiscal console suite, then the fleet suite of P21, one at a time, trace and screenshot off; record counts and the Playwright version
- [ ] 12.2 If Playwright MCP tools exist in this session, run the three walk-throughs left blocked by E0 (`pos-master-catalogue-web` 17.3 and 17.4, `pos-tenant-admin-console-web` 14.3) and tick them with a report; otherwise leave them blocked and say so in the summary
- [ ] 12.3 Write `reports/<date>-web-suites.md`

## 13. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 13.1 No product test is edited. Record "N/A: product tests untouched" with `git diff --name-only <wave-base>..HEAD` limited to the owned paths
- [ ] 13.2 Run the harness self-tests of groups 1 to 3 once more after all criteria; a self-test that needed a change during the runs is reported

## 14. Run Unit Tests and Verify Database State (MANDATORY)

- [ ] 14.1 Capture the pre-run database baseline: table row counts of the sync, branch, fiscal and ledger databases on a freshly migrated stack (all zero except seed tables)
- [ ] 14.2 Run the harness self-tests (`npx jest --selectProjects unit tests/acceptance tests/skew --maxWorkers=2` in POS and MFL) and `npm run verify` in both repos
- [ ] 14.3 The criteria change the databases by design; after `stack.mjs down` the volumes are gone, so the post-state is "no project, no volume". Record both states; no restore action beyond `down`
- [ ] 14.4 Write `reports/<date>-step-14-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`

## 15. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [ ] 15.1 With the stack up, run one curl per service for the routes the criteria rely on and record status and the headers checked: `GET /healthz` of the branch server; `GET /sync/v1/terminals/{id}/high-water-mark` with a device token (200 and the mark); `POST /sync/v1/uploads` with a body of one item twice (`ACCEPTED`, then `ALREADY_KNOWN`) and with `X-Sync-Api-Version: 2` (426); the K4 feed with `X-Feed-Max-Schema-Version: 2`; `POST /fiscal/v1/sign` on the test signer and on the local instance (refused without an environment); `GET /fiscal/v1/` (404 `UNKNOWN_OPERATION`); `GET /.well-known/jwks.json` of ADMIN
- [ ] 15.2 Restore: delete the test terminal, sale and document rows through the stack's teardown; confirm the baseline of 14.1 after `down`; write `reports/<date>-step-15-curl-verification.md`

## 16. Update Technical Documentation (MANDATORY)

- [ ] 16.1 Write `docs/acceptance.md` in POS and MFL (commands copied from a green run: `acceptance:stack up`, `acceptance:run <id>`, the seeds, the targets file, reading a report)
- [ ] 16.2 Write the summary `reports/<date>-summary.md` with the 23 criteria, skew, web suites, durations, resource peak, findings and "Not proved by this run"
- [ ] 16.3 For each NOT MET or PARTIAL criterion write the finding for the orchestrator (criterion, seed, command, observed, expected, owner change); do not patch product code
- [ ] 16.4 Update E0's three blocked tasks only if 12.2 ran them
- [ ] 16.5 Run `openspec validate pos-phase2-acceptance --strict` and paste the output
- [ ] 16.6 `stack.mjs down`; `docker ps -a`, `docker volume ls` and `docker network ls` show nothing of `027-*`; `git status` shows only owned paths
