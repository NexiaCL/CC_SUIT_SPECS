# Design: Phase 2 and Phase 2S acceptance (P23)

Sources: `docs/pos-platform/04-roadmap.md` section 6 (Phase 2 criteria 1 to 13, increments 2.1 to 2.11) and section 7 (Phase 2S criteria 1 to 10, risks RK1 to RK16), `docs/pos-platform/02-technical-architecture.md` sections 6.3 (acceptance rule), 6.5, 6.12 (PP-1), 7.6 (in-doubt), `architecture.md` risks R-1 to R-4, R-7 and "Gates and defaults" (OQ-16, OQ-23, Q7, PoC-4), `parallel-plan.md` sections 1, 4 (wave 6), 5 and 8, S-1 changes named in `proposal.md`. No tax or SII statement is made. Chile document, folio and annulment behaviour that the roadmap marks UNCONFIRMED (OQ-2, OQ-3, OQ-4, OQ-17) stays UNCONFIRMED: the user's round 3 statements are the working assumption, and the fallback is cloud-only signing by configuration.

## Context

The roadmap criteria carry numbers (200 sales, 1,000 baskets, 20 s, 50,000 requests, 100 kills, 6 terminals) and several targets that are not defined (scan-to-line, signing latency, production objective for 20 s). `architecture.md` decides the labelled placeholders (scan-to-line 150 ms, signing p95 500 ms local and 1,500 ms cloud, reference sizing 24 terminals as 4 stores of 6). P23 uses exactly these and labels them.

## Goals / Non-goals

Goals: each criterion run end to end with the real adapters (SQLite, PostgreSQL, real services, real MFL instances), a number per criterion, a check that can fail (mutation or positive control), and reports that say what was and was not proved.
Non-goals: product code; Phase 2G; real hardware (P22); the real authority or bridge; load beyond the reference sizing; performance tuning; Android runs (the terminal harness is Node with the SQLite adapter, the encrypted Android store is PoC-8).

## D1. The stack and the budget

One session of the stack script starts, in this order: the five PostgreSQL containers (ADMIN 55432, MAESTRA 55433, TENANT_ADMIN 55434, POS 55435, MFL 55436; PgBouncer 56432 to 56436), the standby pair of lane L13 (55437, 55438) when a standby run needs it, then the services on their plan ports: issuer 3100, TENANT_ADMIN harness 3200, MAESTRA API, POS sync 3300, gateway 3301, reporting 3302, branch server container 3303, MFL fiscal-config 3400, local instance container 3401, cloud instance 3402, outbox 3403, terminal dev server 4203, fiscal console 4204. Liquibase runs one at a time at start (one JVM, 512 MB cap) and is gone before the runs begin.

Deviation recorded: the plan says "one compose project". The five repos each own a `compose.yaml` with services named `db`, `pgbouncer` and `liquibase`; merging them into one project would collide on service names (UNCONFIRMED until the POS and MFL compose files exist; check at build time). The stack script therefore starts one project per repo with a common prefix (`027-acc-admin`, `027-acc-maestra`, `027-acc-tenant-admin`, `027-acc-pos`, `027-acc-mfl`, `027-acc-standby`) and a single `stack down` that removes all of them. The intent (one environment, one teardown, nothing else running) holds. OQ-P23-1.

Budget: Docker has 6 GB. Five PostgreSQL containers are about 1 GB (plan). `docker stats --no-stream` is sampled every 5 s into `reports/<date>-resources.csv`; a peak above 5.0 GB marks the run LIMITED and stops further load until the cause is known. Terminals are Node worker processes (headless harness), not containers, up to 24 at once, each with its own SQLite file in a temporary folder.

## D2. Run order and why

1. Preconditions (spec). 2. Criteria P-1, P-2, P-3, P-4 (Phase 2 criteria 1 to 4). 3. P-5, P-6, P-7, P-9, P-10 (P-8 is measured at the same time as P-1 and reported separately). 4. P-12, P-13. 5. S-2 to S-10 (each isolated, short, they restart instances). 6. Then the two timing-sensitive heavy runs alone: P-11 (propagation) and S-1 (50,000 requests). 7. The skew matrix. 8. The web Playwright suites (terminal, fiscal console, fleet) and, if the MCP tools exist, the three E0 walk-throughs.
This extends the plan's order ("criteria 1, 2, 3, 4, 5 to 7, 9, 10, 12, 13, then 11 and the 50,000-request run, then the skew matrix, then Playwright") by placing S-2 to S-10 before the heavy runs. Heavy runs go last of the backend part because they need a quiet machine; the plan's order is kept for the Phase 2 criteria.

Estimate (UNCONFIRMED, from run counts only, not measured): P-1 and P-2 about 25 minutes (the restarts dominate), P-3 and P-4 about 5, P-5 to P-10 about 20, P-12 and P-13 about 20, S-2 to S-10 about 90 (100 kills with a restart of about 15 s each is 25 minutes; the in-doubt matrix of 120 runs at about 20 s is 40 minutes), P-11 about 50 (30 price changes at 10 s spacing is 5 minutes per run, 5 runs, plus set-up), S-1 capped at 60, skew about 15, Playwright about 30. About 5 to 6 hours of wall time. The report records the real durations.

## D3. Determinism, targets and oracles

- Every random choice takes a seed from `tests/acceptance/seeds.json` (one integer per criterion). A failure prints the seed and the command that repeats it.
- `tests/acceptance/targets.json` is the single file of numbers that are not decided: scan-to-line 150 ms (PLACEHOLDER, OQ-16), signing p95 500 ms local and 1,500 ms cloud (PLACEHOLDER), price propagation 20,000 ms (DECIDED, round 5, PP-1), reference sizing 24 terminals (PLACEHOLDER). Each entry has `status` (`DECIDED` or `PLACEHOLDER`) and `source`. A verdict that uses a placeholder says so.
- **Independent oracles**: a total, a base quantity, a rounding or a Chile number range that a criterion checks is computed by a small decimal and range checker written in the test folder with `BigInt` and string arithmetic. It never imports the domain library, `numbering` or the fiscal port under test. The 1,000-basket oracle recomputes line totals, tax and the five equalities of the document independently of the test signer's own check.
- **Positive controls and mutants** (a check that cannot fail proves nothing): a planted key in a control process for the key scan (S-3); a deliberately overlapping lease set for uniqueness (S-1) and for the property test (R-1 a); a tampered total for the totals check (P-4); a drop-everything receiver for exactly-once (P-2); a skipped counter recovery for restores (P-2, the E5 scenario "A restore without the counter rule is caught"). Each mutant must be detected, and the report prints the detection count.

## D4. Sample sizes (recomputed, not copied)

A run with zero failures does not prove a zero rate. With zero failures in n independent trials, the one-sided 95% upper bound on the failure rate is about 3 divided by n (rule of three). The reports quote it:

| Check | n | Bound at 95% with 0 failures |
|---|---|---|
| P-2 / P-1 sales stored exactly once per topology | 200 sales | 1.5% per sale |
| P-4 total mismatches (two signers) | 1,000 baskets each | 0.3% per basket |
| P-11 propagation misses, per topology and hint mode | 30 changes x 6 terminals = 180 | 1.7% per delivery (3 / 180) |
| S-1 duplicate numbers | 50,000 | 0.006% per request |
| S-2 torn state per kill | 100 kills | 3% per kill |
| R-2 matrix per case | 20 repetitions | 15% (weak: the faults are deterministic, repetitions vary only timing; the matrix proves the logic, not a rate) |

Propagation: 30 price changes per run, spaced 10 s apart, each on a different product, 6 online terminals per store. Runs: store with a branch server, hint on; same, hint off; store without a branch server, hint on; same, hint off; and one run with 1 of the 6 terminals taken offline before the commit (30 x 5 = 150 measured and 30 excluded as `excluded_offline`). Total 4 x 180 + 150 = 870 measured samples. With 180 samples the p95 rests on 9 samples above it; the report gives the maximum and every sample above 20 s by name.

## D5. Measurement of propagation (two instruments)

Instrument A is the TENANT_ADMIN propagation report (`pos-tenant-admin-fleet-dashboard` D7): per store, samples per outcome (`measured`, `excluded_offline`, `excluded_clock`, `excluded_not_enrolled`, `unavailable`), and for `measured` the share within 20 s, p50, p95, maximum. Instrument B is a host-clock oracle in the harness: t0 is the master's `committed_at` of the feed entry whose `seq` equals the `row_version` of the price version (PP-1); t1 is the commit time of the terminal's local transaction that applied the page, read from the terminal's own SQLite change log. All processes run on one host, so the clock offset is 0 and loopback latency is a lower bound; real stores will be slower. The two instruments must agree per sample within 1,000 ms (the heartbeat sends at once on cursor change, but its own transit adds time) or the sample is flagged and listed.
Verdict: MET when every `measured` sample in the measurement population is at or below 20,000 ms (OQ-23 test reading, not a percentile) and no population terminal is silently missing. The production objective (percentile) is left open and the report says so.
The hint-down run stops the hint channel (the gateway socket for the branch server, and the terminal's own socket in the no-server store) and relies on the derived poll interval of P18 (`02` section 6.12 and P18 spec). The report gives that interval and the measured lags; if a lag exceeds 20 s the shortfall is reported (OQ-23) and the verdict for that mode is NOT MET with the number.

## D6. Exactly-once runs (P-1, P-2)

Terminal harness: the production `pos-core`, `sync-core`, `store-sqlite` (real file, WAL), `replica-client` and `fiscal-client` code in a Node process; no UI. UI coverage comes from the Playwright suites (D8). Network faults come from a TCP proxy placed between the terminal and each receiver (cut, delay, drop response after forward, duplicate) and from process kills (`SIGKILL`) at named points. The two topologies are branch server in the middle and terminal direct to the cloud.
200 sales are generated from the seed with a coverage rule: each of quantity edit, weighted item, discount, void line appears in at least 20 sales, every sale has a tender and a receipt, and the scan set comes from the replicated catalogue (K4 feed of the real master), not a fixture.
Kill points for P-2: the chaos transport's named points per batch (before send, after send before response, after response before the local acknowledgement write, after the local acknowledgement) at the first, a middle and the last batch position (4 x 3 = 12 runs), plus a dry run that counts the await points of the upload driver and one kill per counted point (the E5 scenario "Kill at every await", rerun on the real store), plus 100 kills at seeded random instants during a 200-sale upload. Count, not assumption: the dry run's number is printed.

## D7. Folio and in-doubt runs (S-1, S-2, S-4, S-5, R-1, R-2)

- Uniqueness (S-1): 24 concurrent terminal clients; 50,000 requests as 20,000 through the local instance and 10,000 through the cloud instance while both are up, then the local instance is stopped, the standby is promoted by the controlled procedure, and 10,000 more go through the standby and 10,000 through the cloud instance. The distribution is a plan of this change, not a roadmap number: the roadmap says only "spread over a local instance, a standby and the cloud instance". At least two document types are used (a sale type and a credit-note type; at least 1,000 requests of the second) so that per-type ranges are exercised. A 60-minute cap applies; if reached the run is reported with the count done and the verdict NOT MET.
- Property test (R-1 a), end to end: the MFL property generator produces 1,000 seeded sets of 2 to 6 instances with non-overlapping ranges and issues numbers in random interleavings against the real ledger tables, expecting 0 duplicates; and 100 sets with a deliberate overlap of at least 1 number, expecting every one flagged (by the ledger constraint or the check). The ledger constraints (R-1 b) are exercised directly: an insert outside the lease range and a duplicate (legal entity, document type, number) must be refused by the database.
- Kill test (S-2): 100 `SIGKILL`s of the instance at seeded instants uniformly over a request's duration window (taken from the p99 latency of a warm-up of 200 requests), each followed by restart and an invariant check: counter value, last signed document and last outbox row agree (all present or all absent). The test-only trace marks the phase at the kill; the run requires at least 10 kills inside the one transaction (after the counter step, before commit), repeating up to 3 times with shifted seeds, else the verdict is NOT CONCLUSIVE (reported as NOT MET).
- In-doubt matrix (R-2): primary commits and the response is dropped; primary slow beyond the terminal timeout and the terminal resends elsewhere; promoted standby lagging behind the primary; registry unreachable, with the tenant fail-closed option on and off. Six variants, 20 repetitions each (seeded timing) = 120 runs. Every run ends with exactly one active document per sale key and a recorded pair or annulment (AN-1 or AN-2 per the Chile correction policy data), and with the sale-derived key test: the same sale key on the same instance returns the same document and number.

## D8. Web suites

The terminal suite (`apps/terminal/e2e` written by P04, P07 and others), the fiscal console suite (`web/e2e` of M13) and the fleet suite of P21 run alone, one at a time, with `trace: 'off'` and `screenshot: 'off'` (credentials), against the real stack. The three Playwright MCP walk-throughs left blocked by E0 are run in this step only when the MCP tools exist in the session; otherwise they stay blocked and the report says so.

## D9. Safety

Environment is always `certification`; the field is explicit on every signing and dispatch call (bridge rule), and the stack script refuses to start if any environment variable names a production endpoint of the authority, a production certificate path or a `PRODUCTION` environment value. Test certificates and numbering authorizations are generated by the MFL test helpers into a temporary folder at run time and removed at the end. The "bridge" is a double that implements `../DTE-SII-BRIDGE/docs/api-spec.yml` including the duplicate-number answer (provided by M09 and M10; if it does not exist P23 stops with a spec update against M09). No real call to the authority is made. A request to sign in the production environment must be refused (M12 guard), and the run tests it once (S-10 group). Logs and reports are scanned at the end for private key markers, 13 to 19 digit Luhn-valid runs, device PINs, bearer tokens and refresh tokens.

## D10. Scripts and files

POS: `scripts/acceptance/stack.mjs` (`up`, `down`, `status`), `scripts/acceptance/run.mjs <criterion|group>`, `tests/acceptance/{p01..p13}/`, `tests/acceptance/{oracle,seeds.json,targets.json}`, `tests/skew/`, and two `package.json` script entries `acceptance:stack` and `acceptance:run`. MFL: `scripts/acceptance/run.mjs`, `tests/acceptance/{s01..s10}/`, `tests/acceptance/{oracle,seeds.json,targets.json}`, entries `acceptance:run`. Reports are written to this change's `reports/` folder in the specs workspace, outside both repos. Nothing from the acceptance folders is imported by product code (a lint boundary test). A `--dry-run` prints the plan, seeds and targets without starting anything.

## Risks and trade-offs

| Risk | Mitigation |
|---|---|
| The run exceeds the 6 GB budget and the Docker VM dies mid-run | D1 sampling and the LIMITED rule; one heavy run at a time; resume by criterion (each run is independent and re-seeded) |
| A flaky harness is read as a product defect | Mutation and control runs first (group 2 of tasks); a failure repeats with its seed before it is reported |
| Single host hides latency and clock problems | Stated in every report; the production objective stays open (OQ-23) |
| Placeholders read as requirements | `status` field and the label PLACEHOLDER in every verdict that uses one |
| The bridge double differs from the real bridge | Parity check against `docs/api-spec.yml` in the stack self-test; the claim is limited to the contract |
| The run is long and an agent session ends | Each criterion writes its report on completion; the summary lists which criteria ran |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-P23-1 | One compose project or one per repo | One per repo with a common prefix (D1) |
| OQ-P23-2 | Scan-to-line, signing latency and reference sizing targets | The labelled placeholders of `architecture.md` |
| OQ-P23-3 | Percentile and production objective for 20 s | Open (OQ-23). Test reading: every measured sample at or below 20 s |
| OQ-P23-4 | Whether S-1 must include the standby after promotion (roadmap: "a standby") | Yes, after a controlled promotion |
| OQ-P23-5 | Android and the encrypted store on a real device | Out of scope (PoC-8 and P22) |
| OQ-P23-6 | Plan amendment: add a P23 row to section 6 and allow the `acceptance:*` script entries | Requested of the orchestrator |
| OQ-P23-7 | Whether a failed criterion blocks the Phase 3 start or only records | Records; the orchestrator decides with the user |
