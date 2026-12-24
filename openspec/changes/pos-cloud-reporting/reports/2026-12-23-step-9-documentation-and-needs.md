# Step 9 Report - documentation, timing, finding F-3, outbox paths and needs (P20, lane L17)

- Date: 2026-12-23
- Change: pos-cloud-reporting, tasks 9.1 to 9.4
- Agent: cc-pos-agent (Sonnet 5.5), worktree `.factory-worktrees/par/c20/CC_SUIT_POS`, branch `par/c20`, base `824b20e`
- Commit: `3e369fd` (`services/reporting/README.md` and the name of one test)

## 9.1 README

`services/reporting/README.md` already held the fiscal section and the "Business day and report roles" section (lane c16). The commit adds: the route table with the six `GET` routes, the parameters and the 92-day, 5,000-row and page rules; the amount rules (`numeric`, strings, no float, no sum across currencies); returns reduce revenue (A-12) with `netTotal` and `tenderMinusNet`; the counting of unmappable sales and the terminal-clock caveat; the read-only session; the variables; the local run; and the timing of route 1 against the limit of 120,000 ms. The tax words stay marked: the scan test (`fiscal/text-scan.test.ts`) passes on the new README (unit 158 of 158).

## 9.2 Timing, plan, F-3, outbox paths, needs

**Timing and plan of the synthetic load** (372,000 rows, 24 terminals, 31 days, 4 stores, limit 120,000 ms):

| Run | Host load average | Insert | `dailySales` | Result |
|---|---|---|---|---|
| c16, full db project | 16 to 48 | 150.8 s | 125,798 ms | failed on the limit only; every exactness check passed |
| c16, test alone | 19 to 33 | 54.1 s | 91,784 ms | passed |
| c20 run 1, test alone, nothing else of mine running | 24 at the start, up to 372 during the run (a macOS disk image process, `diskimagesiod`, at about 380 % CPU, plus other lanes) | 98.1 s | 352,993 ms (the plan query alone, `EXPLAIN ANALYZE`, took 155,463 ms) | failed on the limit; the jest timeout of 600,000 ms also expired |
| c20 run 2, test alone, started when the load had fallen | 9 at the start, 17 at the end | 70.7 s | 147,325 ms (plan query, `EXPLAIN ANALYZE`, 81,338 ms) | failed on the limit only (the exactness checks passed; `Expected <= 120000, Received 147325`) |

Task 4.5 stays ticked on the c16 run that passed, but the two runs of this lane both failed on the limit, the second one on a host that was calmer than the one of the c16 pass (load 9 to 17 against 19 to 33), so the 120,000 ms limit is not a stable gate: four runs gave 91.8 s, 125.8 s, 147.3 s and 353.0 s. The spread cannot be explained by the load average alone (other lanes and the Docker VM share the machine). The limit was not changed (it is a decision of the user); a decision is needed on whether the timing test stays a gate, moves to an opt-in script, or waits for the stored `completed_at` column (need 3). The plan is the one recorded by c16: a `Merge Left Join` of two `GroupAggregate` branches, each a parallel `Sort` with an external merge of a `Parallel Seq Scan on sync_item`, so two full scans of `sync_item` per request; the cause is the guarded date pattern evaluated on every row and the second read by the tender view. The row counts of the five tables after the failed run equal the baseline (the test cleans up after itself even when it fails).

**Finding F-3 (the real sale body of P01 against the expectation).** P01 is merged (`packages/pos-core/src/sale/upload-body.ts`, `buildSaleUploadBody`) and its own test (`upload-body.test.ts`, "frozen expectation file of the K5 mapper") reads the same `contracts/k5/sale-body-expectation.json` as the reporting test `views.sql-paths.test.ts`, so both sides are tied to one file. As a direct check, the two bodies of that test (a sale and a return, with the values P01 asserts: `kind`, `completedAt` `2026-12-09T10:30:00.000Z`, `currency` `CLP`, `total` `9705`, a `CASH` tender `10000`, and the return tender `-9705` with a positive total) were put in `sync_item` in a transaction that was rolled back: `v_sale_fact` gave `doc_kind` `SALE` and `RETURN`, `total` 9705, `completed_at` and `currency` mapped, `mappable` true for both; `v_sale_tender_fact` gave the tenders `10000` and `-9705`, `mappable` true. The bodies were typed from the values of the P01 test and not produced by running the builder; no difference was found. The return convention (positive `total`, negative refund tender) is the one the report already handles with `abs`.

**Outbox paths used for the fake outbox.** `../CC_SUIT_MFL/services/outbox/openapi/outbox.v1.yaml` (E7b, commit `a0a1653` as recorded in `test-support/fake-outbox.ts`); examples `examples/listOutboxDocuments.success.json` and `examples/getOutboxSummary.success.json`, copied to `services/reporting/test-support/outbox-examples/`. The real run (step 7) served the same two files verbatim over loopback http.

**Needs for the orchestrator** (nothing here is built by this change):
1. A read-only database role in `docker/initdb` (E3) for the reporting service (F-2). Today the service is `pos_sync_app` with the session option `default_transaction_read_only=on`.
2. A `storeId` filter in `listOutboxDocuments` (E7b, F-4): today the service filters on its side and stops after 10 pages of 200 with `truncated: true`.
3. A stored `completed_at` column on `sync_item` (P12 table) or a cheaper date guard in the views (F-7): the only way the route 1 time comes back from minutes toward the 2,000 ms of the first target. A decision on a limit that holds on a loaded host is also open.
4. The store time zone (F-5): TENANT_ADMIN holds it, POS does not consume K3 in Phase 2; until then the zone is a request parameter with the default `America/Santiago`.
5. A later change that lets a tenant deselect roles of `REPORT_ROLES` in the tenant console (OQ-P20-2); this change builds no screen.
6. The `serverless.yml` line `REPORT_ROLES: ${param:reportRoles, '*'}` has not been run through `serverless print` against a real stage (no AWS call is allowed here); `serverless package` runs without credentials in the root test `tests/services/serverless-package.test.ts`, which passes.

## 9.3 Differences with `design.md` found by this build

Artifacts edited first (CLAUDE.md section 7), no frozen contract and no vendored file touched, no code changed for these two:
1. `design.md` D1: the table lists `timeZone` for route 1 only, but the shared parser gives it to routes 4 and 5 as well (named by c16 and shown by the real run). Rows 4 and 5 now list `timeZone`.
2. `design.md` D1 common rules: "both required for routes 1, 2 and 6" omitted route 4, whose parser requires the range (and `params.test.ts` asserts it); route 3 and route 5 take it as optional. The sentence now reads "required for routes 1, 2, 4 and 6 (optional on routes 3 and 5)".

Differences in the text of `tasks.md` (no code change): 7.2 asks for a 403 with a token of another store or tenant; the design has no such answer (the tenant comes from the token, RLS gives an empty 200, no store scope exists in the token). The run shows the actual answers (step 7, finding 3). Also found and fixed: a wrong test name left by c16 (`params.test.ts` said UTC and asserted `America/Santiago`).

## 9.4 Inputs the change needed that no frozen contract provides (design D9)

| # | Input | What was done |
|---|---|---|
| F-1 | Dependencies listed in `architecture.md` differ from the real ones (P13 body paths, P05 audit table, E7b contract) | Written in `proposal.md`; lane order L5 before L17 satisfies them; nothing to do |
| F-2 | No read-only database role | Session option `default_transaction_read_only=on` plus `security_invoker` views; need 1 above |
| F-3 | Sale body shape is P01's | `mappable` flag and `unmappableSales`; real P01 body checked above, no difference |
| F-4 | No `storeId` filter in the outbox list | Client-side filter, 10-page cap, `truncated`; need 2 above |
| F-5 | Store time zone not available to POS | Request parameter, default `America/Santiago`; need 4 above |
| F-6 | No change builds a screen over the routes | Stated; the routes are the interface; step 8 is N/A |
| F-7 | The 2,000 ms placeholder is not met | Limit raised to 120,000 ms by the user on 2026-12-23; the timing is recorded above; need 3 above |
