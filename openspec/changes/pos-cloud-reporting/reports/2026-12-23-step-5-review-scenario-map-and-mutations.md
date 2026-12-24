# Step 5 Report - existing tests, scenario map and mutation spot check (P20, lane L17)

- Date: 2026-12-23
- Change: pos-cloud-reporting, tasks 5.1 to 5.3
- Agent: cc-pos-agent (Sonnet 5.5), worktree `.factory-worktrees/par/c20/CC_SUIT_POS`, branch `par/c20`, base `824b20e`

## 5.1 Unit tests of the touched workspaces and of the E3 skeleton

| Command (from the folder named) | Result |
|---|---|
| `services/reporting`: `npx jest --selectProjects unit --maxWorkers=2` | 14 suites, 158 of 158 passed |
| `services/sync`: `npx jest --selectProjects unit --maxWorkers=2` (owner of the changelog folder `reporting/`) | 31 suites, 335 of 335 passed |
| `packages/cloud-kit`: same command | 12 suites, 71 passed, 1 skipped (a skip that was already there; this change does not touch cloud-kit) |
| root: `npx jest tests/scaffold tests/scripts tests/ownership tests/services tests/shared tests/vendor --selectProjects unit --maxWorkers=2` | 29 suites: 27 passed, 2 failed; 497 passed, 2 failed, 3 skipped |

The two failures are the known red at the base and not this change: `tests/scaffold/workspaces.test.ts` ("declares exactly the three workspace globs, engines and the sibling .nvmrc") and `tests/shared/shared-files.test.ts` ("check-shared-drift.sh exits 0 against the three Phase 1 siblings"; real drift in the four repositories is being fixed elsewhere). The skeleton suites `scripts`, `stubs`, `paths` and `ownership` pass. No stub test needed an update.

One test name was wrong and is fixed (name only, the assertion was already right): `src/params.test.ts` said "defaults the zone to UTC" while asserting `America/Santiago` (left by the c16 commit `016f707`). It now says "defaults the zone to America/Santiago and leaves store and currency out".

## 5.2 Scenario map

Test files are under `services/reporting/src/` unless a path starts with `tests/`. `db` = needs the Docker database (`--selectProjects db --runInBand`).

### sales-reports

| Scenario | Test file | Test name |
|---|---|---|
| Range of 92 and 93 days | `params.test.ts` | accepts 92 days inclusive and refuses 93 with RANGE_TOO_LARGE |
| Bad inputs | `params.test.ts` | refuses %s with VALIDATION_FAILED and does not echo the value (9 cases) |
| Missing dates | `params.test.ts` | refuses a missing to / a missing from (same `it.each`); `http/routes.test.ts` refuses a bad parameter before any connection is opened |
| Acceptance of increment 2.8 | `sales/daily.db.test.ts` (db) | matches both oracles for 200 sales of 3 stores over 5 days uploaded through the real receiver |
| Exact decimals | `sales/daily.db.test.ts` (db) | adds 1590.50 and 409.50 to the string 2000.00 |
| Large and small amounts | `sales/daily.db.test.ts` (db) | sums 1,000 small amounts and one large amount without rounding error |
| Other tenant's sales are invisible | `sales/daily.db.test.ts` (db); `views.isolation.test.ts` (db) | does not show the sales of another tenant; the three views read 0 rows of tenant A for tenant B |
| Midnight in Santiago | `sales/daily.db.test.ts` (db) | puts 03:30 UTC of 2 July on 1 July in Santiago and on 2 July in UTC |
| Boundary instants | `sales/daily.db.test.ts` (db); `range.test.ts` | separates the last millisecond of a local day from the first of the next; gives the UTC instants of the local day bounds |
| Daylight saving day | `sales/daily.db.test.ts` (db); `range.test.ts`; `range.db.test.ts` (db) | puts every hourly sale on exactly one day across the offset change (2 cases); has a 23 hour local day ... and a 25 hour day; same local midnight as PostgreSQL for every day of 2030 |
| Sale and return on one day | `sales/daily.db.test.ts` (db) | shows a sale of 2000.00 and a return of 410.00 with the net 1590.00 |
| Return with a negative total | `sales/daily.db.test.ts` (db) | takes the magnitude of a return with a negative total and counts its tender as negative |
| Only returns | `sales/daily.db.test.ts` (db) | shows a day with only returns with sales 0.00 and a negative net |
| Returns are not hidden in sales | `sales/daily.db.test.ts` (db) | keeps 3 sales and 2 returns apart and equal to the oracle filtered by kind |
| Other kind value | `sales/daily.db.test.ts` (db) | counts a body kind REFUND as unmappable and leaves it out of every sum |
| Two tenders | `sales/daily.db.test.ts` (db) | lists the two tenders of a sale and has no difference |
| Cash change | `sales/daily.db.test.ts` (db) | shows the cash change as the difference between tenders and net |
| No tender | `sales/daily.db.test.ts` (db) | counts a sale with no tender in the sales total and adds 0 to the tender total |
| Malformed total | `sales/daily.db.test.ts` (db) | excludes a comma total and a missing currency and counts them as unmappable |
| Malformed tender amount | `sales/daily.db.test.ts` (db) | drops a tender with a malformed amount and keeps the sale in the sales total |
| Body is not an object (`tenders` a string) | `sales/daily.db.test.ts` (db) | counts a sale whose tenders is a string with no tender rows |
| Two currencies | `sales/daily.db.test.ts` (db) | separates the currencies into rows and totals |
| Cap | `sales/daily.db.test.ts` (db) | answers 422 RESULT_TOO_LARGE when the row cap is lowered to 3 and 4 rows would result |
| No data | `sales/daily.db.test.ts` (db); `http/routes.test.ts` | answers empty arrays and 0 unmappable for a range without sales; answers the empty daily report for a tenant without sales |

### sync-and-audit-reports

| Scenario | Test file | Test name |
|---|---|---|
| Marks and gaps | `sync/summary.db.test.ts` (db) | shows the mark, the accepted sales and the open gap of a terminal that uploaded 1 to 3 and 7 |
| Gap filled | `sync/summary.db.test.ts` (db) | splits the gap when sequence 5 arrives afterwards |
| Lag percentiles | `sync/summary.db.test.ts` (db); `views.db.test.ts` (db) | gives the continuous percentiles 30, 88 and 100 of 5 uploads; ... for the 5-item example |
| Scope and isolation | `sync/summary.db.test.ts` (db) | limits the listing to one store and shows the other tenant an empty list |
| Offline terminal story | `sync/summary.db.test.ts` (db) | shows the story of a terminal that sold 4 hours offline and uploaded 120 sales at once |
| No bodies | `sync/summary.db.test.ts` (db) | never contains a stored body |
| Filter by severity | `sync/alerts.db.test.ts` (db) | filters by severity and lists newest first |
| Paging | `sync/alerts.db.test.ts` (db) | pages 120 alerts as 50, 50 and 20 with none repeated or missing, ties included |
| Unknown code | `params.test.ts` | the `parseAlertsQuery` block (a code outside the 7 is VALIDATION_FAILED) |
| Alert content has no secrets | `sync/alerts.db.test.ts` (db) | shows an alert raised by the real receiver without the body, its hash or a token |
| Cross-tenant | `sync/alerts.db.test.ts` (db) | shows tenant B nothing of tenant A |
| Rows after changes | `audit/directory.db.test.ts` (db) | lists the rows of the range newest first with the actor |
| Range required | `params.test.ts` | require both dates (the `parseSyncSummaryQuery and parseAuditQuery` block) |
| Isolation (audit) | `audit/directory.db.test.ts` (db) | shows another tenant no row of the first |
| Device token | `http/routes.test.ts` | %s refuses a device token with 401 and opens no connection (6 routes) |
| Any role by default | `http/routes.test.ts` | %s allows any role of the tenant by default (REPORT_ROLES is *) (6 routes) |
| Role outside a restricting list | `http/routes.test.ts` | %s refuses a role outside a restricting REPORT_ROLES list with 403 FORBIDDEN and opens no connection (6 routes) |

### fiscal-reports

| Scenario | Test file | Test name |
|---|---|---|
| Projection | `fiscal/documents.test.ts` | projects the canonical example to the 13 listed members and none of the 4 omitted |
| Filters are forwarded | `fiscal/documents.test.ts`; `fiscal/outbox-client.test.ts` | forwards the status, the UTC bounds of the local days and the caller token; passes the status, the type, the entity, the UTC bounds and the page size |
| Environment stays visible | `fiscal/documents.test.ts` | shows the environment of every document, certification and production |
| Token goes to one host only | `fiscal/outbox-client.test.ts`; `http/routes.test.ts` | sends the caller token to the one configured host and to no other; accepts http only for the local stage and only on loopback; sends the caller token to the outbox for the fiscal routes and not to anything else |
| Filter across pages | `fiscal/outbox-client.test.ts` | lists the 40 documents of the store found in 3 pages of 200 and is not truncated |
| Page cap | `fiscal/outbox-client.test.ts` | stops after 10 pages with truncated true when 12 pages hold no document of the store |
| Unavailable | `fiscal/outbox-client.test.ts` | answers FISCAL_UNAVAILABLE for a 5xx and for a network failure; ... does not answer within 3,000 ms of the fake clock |
| Caller lacks the fiscal permission | `fiscal/outbox-client.test.ts` | maps a %i to 403 FISCAL_FORBIDDEN with a generic message (401 and 403) |
| Bad response | `fiscal/outbox-client.test.ts` | answers 502 FISCAL_BAD_RESPONSE for an item with the status exploded |
| Counts match | `fiscal/summary.test.ts` | has delta 0 when 10 sales and 10 documents of the day exist |
| Returns count as documents | `fiscal/summary.test.ts` | counts returns with the credit notes: 8 sales and 2 returns against 8 receipts and 2 credit notes |
| Missing documents | `fiscal/summary.test.ts` | has delta 2 when 10 sales and 8 documents exist and names the delta an indicator of counts |
| Annulled documents do not count | `fiscal/summary.test.ts` | does not count an annulled document |
| Summary pass-through | `fiscal/summary.test.ts` | passes the outbox summary through |
| Outbox down | `fiscal/summary.test.ts`; `http/routes.test.ts` | answers 200 with fiscal unavailable and the sale counts only when the outbox fails or does not answer; maps the outbox errors (degraded 200 on the summary) |
| Text scan | `fiscal/text-scan.test.ts` | marks every sentence that names deadline, legal, SII or plazo |

### reporting-service-and-views

| Scenario | Test file | Test name |
|---|---|---|
| Cross-tenant read | `views.isolation.test.ts` (db) | %s: a transaction of tenant B reads 0 rows of tenant A (3 views) |
| Guarded casts never fail the query | `views.db.test.ts` (db) | returns 7 rows for the 7 odd bodies, mappable for 2, and does not raise |
| Paths equal the expectation file | `views.sql-paths.test.ts` | equals the 7 paths of the sale body expectation that the reports read, with their types |
| Changelog hygiene | `tests/services/check-service-changelogs.test.ts`; `npm run check:service-changelogs`; second `db:migrate` | the check passes; the second migrate applied 0 changesets when the change was built (task 1.4) |
| Views grant nothing else | `views.db.test.ts` (db) | has security_invoker and grants SELECT to pos_sync_app only |
| Writes fail | `db/readonly-pool.db.test.ts` (db) | refuses %s with the read-only transaction error (INSERT, UPDATE, DELETE, CREATE TABLE) |
| Reads work | `db/readonly-pool.db.test.ts` (db) | sets the session option on every connection and still runs the reports |
| Event list | `serverless-config.test.ts` | has one api function with exactly the 6 GET events of the design |
| Headers | `http/routes.test.ts` | %s carries Cache-Control private, no-store on a 200 and on every error |
| Package content | `tests/services/serverless-package.test.ts` | exits 0 with no AWS variables and packages dist/src/** and package.json only |
| Wildcard refused | `config/config.test.ts` | refuses a wildcard origin at stage dev and accepts it at stage local |
| Port conflict | `local/server.test.ts` | exits naming REPORTING_PORT when the port is taken |
| Loopback only | `local/server.test.ts`; real run 7.4 | listens on the loopback address only and serves the router; `lsof` in the curl report |
| Scan (logs) | `http/routes.test.ts` | holds the route, the status, the tenant, the duration and the row count, and no token, amount, probe or parameter value |
| Synthetic load | `sales/load.db.test.ts` (db) | answers 31 days of 4 stores in at most 120,000 ms with the totals of the generator, and records the time and the plan |

Every one of the 72 scenarios (24 + 17 + 16 + 15) has a test; no test had to be added. The role and zone requirements added on 2026-12-23 (default zone, `REPORT_ROLES`) are covered by `params.test.ts` (default zone), `config/config.test.ts` and `http/routes.test.ts` (roles) and are exercised again in the real run (step 7).

## 5.3 Mutation spot check by hand

Rules chosen from the Risks table of `design.md` (the three with the highest cost if they break: money digits, the business day, and the bearer token that leaves the service), plus the A-12 sign rule as a fourth, cheap to try. Each mutation was applied with `sed`, the targeted tests were run, and the file was restored with `git checkout -- <file>`; `git diff` was empty after the last restore.

| # | Rule (design) | Mutation | Tests run | Result |
|---|---|---|---|---|
| M1 | Token forwarding: one origin, https, loopback http for `local` only (D5, risk "Token forwarding") | `outbox-client.ts`: drop `&& LOOPBACK.has(url.hostname)` so http is accepted for any host at stage `local` | `src/fiscal` (unit) | 1 failed: "accepts http only for the local stage and only on loopback" |
| M1b | Token forwarding: no redirect | `outbox-client.ts`: `redirect: 'error'` to `'follow'` | `src/fiscal` (unit) | 1 failed: "sends the caller token to the one configured host and to no other" |
| M2 | Decimal rendering: `numeric` end to end, no float (D3, risk "Decimal rendering") | `daily.ts`: `s.sales_total::text` to `s.sales_total::float8::text` for `salesTotal` | `src/sales/daily.db.test.ts` (db) | 14 of 26 failed (for example "adds 1590.50 and 409.50 to the string 2000.00", the oracle test, "sums 1,000 small amounts and one large amount") |
| M3 | Business day follows `completedAt` in the zone (D1, risk "Terminal clock wrong") | `daily.ts`: both `AT TIME ZONE $3::text` to `AT TIME ZONE replace($3::text, $3::text, 'UTC')` (the parameter stays in use) | same | 4 of 26 failed: "puts 03:30 UTC of 2 July on 1 July in Santiago and on 2 July in UTC", both daylight saving tests, "separates the last millisecond of a local day from the first of the next" |
| M4 | Returns reduce revenue, magnitude of a `RETURN` total (A-12, D3) | `daily.ts`: `THEN abs(total)` to `THEN total` in `RETURN_SUM` | same | 1 failed: "takes the magnitude of a return with a negative total and counts its tender as negative" |

Note on M3: a first try replaced the placeholder with a literal and left `$3` unused, so PostgreSQL refused the statement and all 26 tests failed for a mechanical reason, not for the rule; it was repeated with the parameter kept in use (the row above).

State after the last restore: `git diff` printed 0 lines in `services/reporting/src`, apart from the one-line test-name fix of 5.1.
