# Design: POS cloud reporting (P20)

Sources: `docs/pos-platform/04-roadmap.md` 6.1 (2.8) and the minimal reporting list; `docs/pos-platform/02-technical-architecture.md` 9.4; `architecture.md` placement decisions and notes 6 and 7; frozen inputs of `proposal.md`. No tax or SII statement is made.

## Context

The cloud holds every accepted sale as a row of `sync_item` (P12) with its body text and a generated `body jsonb`, alerts in `sync_alert`, terminal marks and gaps, and the directory audit of P05. The legal documents live in the MFL outbox (another unit, another database) and are reached by its API. The report service reads both and writes nothing.

## Goals / Non-goals

Goals: totals that equal the sum of the stored sales for the same scope (proved against a brute-force oracle), exact decimal arithmetic, tenant isolation by the caller's token and by RLS, bounded ranges and result sizes, a read-only database session, degraded answers when the outbox is down.
Non-goals: a screen, CSV or PDF export, scheduled reports, till and variance reports (terminal, P19), stock, taxes by rate, per-document tax statements, any fiscal rule.

## D1. Routes (all `GET`, JSON, `Cache-Control: private, no-store`)

| # | Route | Purpose |
|---|---|---|
| 1 | `/reports/v1/sales/daily?from&to&storeId&timeZone&currency` | Sales per day, store and tender |
| 2 | `/reports/v1/sync/summary?from&to&storeId` | Per terminal marks, gaps, last receipt, upload lag per day |
| 3 | `/reports/v1/sync/alerts?severity&code&from&to&storeId&limit&cursor` | Alert feed (audit of the duplicate-sale layers) |
| 4 | `/reports/v1/fiscal/summary?legalEntityId&from&to&storeId&timeZone` | Outbox summary and sale to document counts |
| 5 | `/reports/v1/fiscal/documents?status&from&to&storeId&typeCode&timeZone&limit&cursor` | Document list with submission status |
| 6 | `/reports/v1/audit/directory?from&to&limit&cursor` | Operator directory audit rows |

Common rules. Authentication: `Authorization: Bearer <K2 user token>`, no `node_type`, role gate by the allow-list `REPORT_ROLES` (default `*`: any role of the tenant may read; a comma list restricts to those roles; OQ-P20-2, decided 2026-12-23). Tenant from the token only. `from` and `to` are dates `YYYY-MM-DD`, both required for routes 1, 2, 4 and 6 (optional on routes 3 and 5), inclusive, range at most 92 days (422 `RANGE_TOO_LARGE`). `storeId` optional uuid. `timeZone` is an IANA name checked against `Intl.supportedValuesOf('timeZone')`, default `America/Santiago` (OQ-P20-1, decided 2026-12-23: no frozen input gives the store's zone; TENANT_ADMIN holds one but POS does not consume K3 in Phase 2, finding F-5). The business day of a sale is the date of `completedAt` in that zone. A result with more than 5,000 rows answers 422 `RESULT_TOO_LARGE` (narrow the range or the store). Lists use `limit` 1 to 200 (default 50) and an opaque cursor. Errors: `{error: {code, message}}`, no request values echoed.

## D2. Views (changelog folder `reporting/`, files 0400 to 0499, `security_invoker = true` so the caller's row-level security applies)

`v_sale_fact` over `sync_item` where `kind = 'SALE'` (the upload kind, which holds sales and returns, amendment A-12): `tenant_id`, `store_id`, `terminal_id`, `sequence`, `item_uuid`, `received_at`, `created_at` (terminal clock), `doc_kind` (the body root `kind`, only when it is exactly `SALE` or `RETURN`, else null), `completed_at`, `currency`, `total`, `mappable`. The body paths are those of `contracts/k5/sale-body-expectation.json`. Casts are guarded so a malformed body gives nulls and never an error that fails the whole query: `total` is `CASE WHEN body->>'total' ~ '^-?[0-9]+(\.[0-9]+)?$' THEN (body->>'total')::numeric END`, `completed_at` is cast only when the text matches the ISO pattern with `Z`, `currency` only when it matches `^[A-Z]{3}$`. `mappable` is true when `doc_kind`, `total`, `completed_at` and `currency` are all not null. (The ingest validator of P12 already refuses another `kind` with `BODY_KIND_INVALID`, so a null `doc_kind` only comes from a row written outside the receiver; the view stays defensive.)
`v_sale_tender_fact`: one row per element of `body->'tenders'` with `tenant_id`, `store_id`, `terminal_id`, `sequence`, `method` (pattern `^[A-Z][A-Z0-9_]{1,31}$` or null), `amount` (guarded numeric), joined with `v_sale_fact` columns `doc_kind`, `completed_at`, `currency` and `mappable` (the report counts the tenders of mappable sales only, so a tender never counts for a sale that is excluded from the sums). An element that is not an object, or a `tenders` value that is not an array, yields no rows (`jsonb_typeof` guard).
`v_sync_lag_day`: per `(tenant_id, store_id, terminal_id, day of received_at in UTC)`: `items`, `lag_p50_seconds`, `lag_p95_seconds`, `lag_max_seconds` where lag is `received_at - created_at` (terminal clock, so a terminal with a wrong clock shows odd lags; the report states it), computed with `percentile_cont`.
Reports 3 and 6 read `sync_alert` and `pos_directory_audit` directly (no view needed). Indexes: the existing `sync_item (tenant_id, store_id, received_at)` serves the date bound; the report adds no index in this change and records the timing (D8).

## D3. Sales report (route 1)

Query: group by business day (`completed_at AT TIME ZONE tz`), `store_id`, `currency` over `v_sale_fact`, and tenders by `method` over `v_sale_tender_fact`. The answer:

```
{ apiVersion: "1", from, to, timeZone,
  rows: [ { date, storeId, currency, salesCount, salesTotal, returnsCount, returnsTotal, netTotal,
            tenders: [ { method, amount } ], tenderTotal, tenderMinusNet } ],
  totals: [ { currency, salesCount, salesTotal, returnsCount, returnsTotal, netTotal, tenderTotal } ],
  unmappableSales }          // count of SALE items in the range by received_at that are not mappable
```
The report branches on the body root `kind` (amendment A-12). Items with `doc_kind` `SALE` give `salesCount` and `salesTotal` (the sum of `total`). Items with `doc_kind` `RETURN` give `returnsCount` and `returnsTotal` and **reduce revenue**: `netTotal = salesTotal - returnsTotal`. A return is a credit document whose body holds a positive `total` and negative refund tenders (P11), while the E5 wire example shows a negative return total; the report therefore takes the magnitude of a `RETURN` total (`abs(total)`) and counts a `RETURN` tender as `-abs(amount)`, so either sign convention gives the same answer and a return is never counted as revenue. Returns appear in their own columns, never hidden inside `salesTotal`. A day with only returns has `salesTotal` `0.00` and a negative `netTotal`.
Amounts are decimal strings produced from PostgreSQL `numeric` (exact; the scale is that of the inputs, so `1590.50 + 409.50` gives `2000.00`). `tenderTotal` is the sum of the sale tenders minus the sum of the return tenders and `tenderMinusNet` (`tenderTotal - netTotal`) exposes cash change and rounding (OQ-P20-3: whether a tender amount is net of change is decided by P10; the report shows the difference instead of assuming). A sale without tenders counts in `salesTotal` and contributes 0 to `tenderTotal`. Unmappable items (including a missing or other `kind`) are excluded from the sums and counted in `unmappableSales`, so a body problem is visible, never silently dropped. The `unmappableSales` window is `received_at` within the same dates in the same zone (a sale with no `completedAt` has no business day).
Acceptance oracle (roadmap 2.8): a test inserts N sales and M returns through the real receiver (P12) with known totals and compares `totals[].salesTotal`, `returnsTotal` and `netTotal` with `SELECT sum(...)` computed by a brute-force query over `sync_item` (filtered by the body `kind`) and with the sums computed in the test from the generator; all three must be equal.

## D4. Sync summary and alerts (routes 2 and 3)

Route 2 returns `terminals: [{terminalId, storeId, highWaterMark, acceptedSales, openGapCount, openGapMissing, lastReceivedAt}]` from `sync_terminal`, `sync_gap` and `sync_item`, and `lagByDay: [{date, storeId, terminalId, items, lagP50Seconds, lagP95Seconds, lagMaxSeconds}]` from `v_sync_lag_day` for the dates (UTC days of receipt). `openGapMissing` is the sum of the lengths of `OPEN` ranges. No body, no key string beyond the alert feed.
Route 3 returns `sync_alert` rows (`alertId`, `storeId`, `terminalId`, `severity`, `code`, `keyString` or null, `details`, `raisedAt`, `notifiedAt`) newest first, filters `severity` (`HIGH`, `MEDIUM`), `code` (one of 7), dates (by `raised_at`), `storeId`; `details` already holds no body (P12). This is the supervisor view that doc 3 names for risk R-3.

## D5. Fiscal reports (routes 4 and 5, finding F-4)

Route 5 calls the outbox `GET {OUTBOX_URL}/v1/outbox/documents` with the **caller's bearer token** (OQ-P20-5: the outbox authorises with `fiscal.outbox.read` on a user token, and no service credential for reporting exists in E7b, so the token is forwarded to the one configured URL, over https, and never logged), passing `status`, `typeCode`, `issuedFrom` and `issuedTo` (the dates converted to UTC instants in the requested zone) and the page cursor. `listOutboxDocuments` has no `storeId` filter, so when `storeId` is given the service filters the returned items by `OutboxDocument.storeId`, fetching at most 10 pages of the maximum page size per request and answering with `truncated: true` if more pages remained (OQ-P20-4). The answer projects each document to `documentId`, `storeId`, `terminalId`, `kind`, `typeCode`, `series`, `number`, `issuedAt`, `environment`, `status`, `attempts`, `lastError` (code and message) and `updatedAt`; it omits `signingKey`, `correlationId`, `instanceId` and `authority` (internal keys and authority text are not needed by a sales report). `environment` stays visible so a certification document is never read as a production one.
Route 4 returns the outbox summary (`counts` of the 8 statuses, `oldestUnsentAgeSeconds`, `openInDoubt`, `openPairs`, `asOf`) and a reconciliation block per store and day from the sync database and the outbox list: `salesCount` (mappable items of `doc_kind` `SALE`), `returnsCount` (mappable items of `doc_kind` `RETURN`, each of which normally gives one credit note), `documentCount` (documents issued that day by `issuedAt`, any status except `annulled`, credit notes included), `delta` (`salesCount + returnsCount - documentCount`). The delta is an indicator by counts: one sale gives one document in the normal case and one return gives one credit note, but voids and the Chile rules for sales that need no document change the relation, so a non-zero delta is a prompt to look, not an error, and the exact per-key reconciliation is layer L8 (P23 and M10). If the outbox does not answer within 3,000 ms or answers 5xx, route 4 answers 200 with `fiscal: {available: false, reason: "OUTBOX_UNAVAILABLE"}` and the sync part, and route 5 answers 503 `FISCAL_UNAVAILABLE`. A 401 or 403 from the outbox is passed as 403 `FISCAL_FORBIDDEN` (the caller lacks the fiscal permission). Responses of the outbox are validated against the E7b schemas with Ajv before projection; a response that fails validation is 502 `FISCAL_BAD_RESPONSE`.

## D6. Read-only session and authentication

The service connects as `pos_sync_app` to `pos_sync` with the connection option `-c default_transaction_read_only=on` and every request uses `withTenant`; a test proves that an `INSERT`, `UPDATE`, `DELETE` and `CREATE TABLE` through the reporting pool fail (finding F-2: a dedicated read-only role needs an E3 change to `docker/initdb`). Row-level security applies through `security_invoker` views. The user token verifier is `cloud-kit` user mode (P12).

## D7. Packaging

`services/reporting/serverless.yml`: `frameworkVersion: '3'`, `nodejs22.x`, one `api` function with the 6 `httpApi` events, `timeout: 15` (a report that needs longer is a bounded-size problem, D1), `memorySize: 512`, CORS with the stage origins (no wildcard outside `local`), per-stage params files, `package.patterns` allow-list `dist/src/**`. Local server on `127.0.0.1:${REPORTING_PORT:-3302}` (E3). Variables: `DB_*`, `K2_JWKS_URL`, `K2_ISSUER`, `OUTBOX_URL`, `ADAPTERS`, `OUTBOX_TIMEOUT_MS` (3000).

## D8. Sizing and timing (labelled placeholders)

Reference sizing of 24 terminals (4 stores x 6). A synthetic load of 24 terminals x 500 sales a day x 31 days = 372,000 sale rows is used for the timing test only (it is a test volume, not a forecast: no frozen input gives a sales volume, Q8 open). Placeholder target (raised 2026-12-23 by the user after finding F-7): route 1 over 31 days and 4 stores in at most 120,000 ms on the reference development machine; the test records the time and the plan; the limit is asserted only by the opt-in `npm run perf` run, not by the normal database run (finding F-8). The previous 2,000 ms target is not met by the views of D2; bringing the time back down is a later change (a generated `completed_at` column on `sync_item`, a P12 table, or a cheaper date guard in the views).

## D9. Findings: needed but not in a frozen input

| # | Finding | Resolution |
|---|---|---|
| F-1 | `architecture.md` lists P12 and M09 as dependencies of P20 but the sale body paths come from P13, the audit table from P05, and the document contract from E7b. | Dependencies written in `proposal.md`; the lane order (L5 before L17) satisfies them. |
| F-2 | No read-only database role exists (initdb creates `pos_sync_app` only). | Read-only transaction option and `security_invoker` views; recorded for an E3 update. |
| F-3 | The sale body shape is P01's (return bodies P11's); the views assume the P13 expectation, including the root `kind`. | `mappable` flag and `unmappableSales` make a mismatch visible; P23 checks with the real body. |
| F-4 | E7b `listOutboxDocuments` has no `storeId` filter although `OutboxDocument` has `storeId`. | D5 client-side filter with a page cap. A filter in E7b is a spec update of that contract if the cap proves too small. |
| F-5 | The store's time zone is not available to POS. | Request parameter with default `America/Santiago` (decided 2026-12-23). |
| F-6 | No change builds a screen over these routes. | Stated; the routes are the interface (like the operator directory). |
| F-7 | The 2,000 ms placeholder of D8 is not met by the views of D2 on 372,000 rows (2026-12-22, par-p20, Docker on a loaded laptop): `dailySales` took 178 s under load average about 45 and the rows query alone about 51 s on a quieter machine; the plan is a scan of `sync_item` that evaluates the guarded date pattern, the cause being the pattern (4.2 s per scan of 372,000 rows) and the second read of `sync_item` by `v_sale_tender_fact`. Totals of the generator were exact. | DECIDED 2026-12-23 by the user: the limit of the timing test goes up to 120,000 ms (D8), so task 4.5 can close in this change. The stored `completed_at` column or a cheaper date guard stays as a later change that brings the time back toward 2,000 ms; the exactness checks are unchanged. |
| F-8 | The 120,000 ms limit is not a stable gate on a shared machine: the same test took 61.8 s idle, 91.8 s, 125.8 s, 147.3 s, 150.5 s (load 16 to 24) and 353 s (load 24 to 372). The exactness checks passed in every run. | DECIDED 2026-12-23 by the user (option A): the normal database run asserts the exactness only and records the time and plan; the 120,000 ms limit moves to the opt-in `npm run perf` run (`REPORTING_PERF=1`). Bringing the time down stays the later change of F-7. |

## Open questions (defaults used)

| Id | Question | Default taken |
|---|---|---|
| OQ-P20-1 | Business day timezone | Query parameter, default `America/Santiago` (decided 2026-12-23) |
| OQ-P20-2 | Who may read reports | Decided 2026-12-23: every role for now, held as the allow-list `REPORT_ROLES` (default `*`). A later change adds a per-role checkbox list in the tenant console so a tenant can deselect roles; this change builds no screen |
| OQ-P20-3 | Tender amounts and cash change | Report both and the difference |
| OQ-P20-4 | Documents of one store | Client-side filter, 10 pages cap, `truncated` flag |
| OQ-P20-5 | Credential toward the outbox | Forward the caller's token |

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| jsonb extraction on every query | Slow reports at volume | Range bound of 92 days, row cap, timing test, noted fix |
| Terminal clock wrong | Sales on the wrong day, odd lags | Stated in the answer text for lag; day follows `completedAt`, flagged in the README |
| Token forwarding | A bug could send the token elsewhere | One configured URL, https only, test that no other host is called, token never logged |
| Outbox outage | No fiscal report | Degraded answer in route 4, 503 in route 5 |
| Decimal rendering | Wrong digits | `numeric` end to end, no float, vectors |
