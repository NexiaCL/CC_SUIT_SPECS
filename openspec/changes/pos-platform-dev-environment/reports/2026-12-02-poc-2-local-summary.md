# PoC-2 local result — summary for the roadmap owner (CC_SUIT_ADMIN)

- Date: 2026-12-02
- Source: `CC_SUIT_ADMIN/reports/poc-2-local-2026-12-02.json` (commit `ee4f2b2` on branch
  `factory/004-pos-platform-dev-environment`), produced by `POC2_RECORD=1 npm run test:isolation`.
- MAESTRA and TENANT_ADMIN runs: part B of the job.

Managed proxy: NOT TESTED

This is the local part of PoC-2 only. It does not show that PoC-2 passed for ADR-001.

## Setup

| Item | Value |
|---|---|
| Database | PostgreSQL 16.16 (`postgres:16.16-alpine`), Docker, host port 55432 |
| Pooler | PgBouncer 1.26.1 (`edoburu/pgbouncer:v1.26.1-p0`), `pool_mode=transaction`, `default_pool_size=4`, host port 56432 |
| Application pool | `pg.Pool` `max` 10, every request through `withTenant` (`set_config('app.tenant_id', $1, true)` inside `BEGIN`/`COMMIT`) |
| Load | 200 requests, 100 tenant A and 100 tenant B, interleaved, 20 concurrent workers |
| Data | `probe_item` built from `db/templates/tenant-table.sql`: forced RLS, tenant A 3 rows, tenant B 5 rows |
| Role | `admin_app_tenant` (NOSUPERUSER, NOBYPASSRLS, owns nothing) |

## Numbers

| Run | Requests | Foreign rows | Wrong row counts | Distinct backend pids | Pids serving both tenants | Passed |
|---|---|---|---|---|---|---|
| Direct | 200 | 0 | 0 | 10 (limit 10) | 10 | yes |
| PgBouncer | 200 | 0 | 0 | 4 (limit 4) | 4 | yes |

Every server connection served both tenants in both runs, so the zero result does not come from
connections that were never reused.

## Canary

- Leaky runner (session-level `set_config(..., false)`, no reset) on a pool of one connection:
  request 1 for tenant A, request 2 without a tenant value. Request 2 returned the 3 rows of tenant A
  and `assertNoLeak` threw `CROSS_TENANT_LEAK`: `leak_detected: true`.
- Control: the same two requests through `withTenant` on a pool of one connection: no leak.
- Bypass canary: a throwaway `BYPASSRLS` role saw 8 rows under tenant A and the read probes failed:
  `bypass_detected: true`.
- A missing PgBouncer makes the run fail with "start the pooler profile" (tested against a closed port).

Verdict of the local part: `PASS (local part only; managed proxy NOT TESTED)`.

## What staging must still prove

- The same harness against the chosen managed proxy (OQ-E5, blocked by OQ-15), in its real
  connection mode, with zero foreign rows and measured reuse of server connections.
- Serverless concurrency: one pool per Lambda container, many containers at once, cold starts
  (OQ-E7). Pool defaults (`max` 10) are provisional.
- UNCONFIRMED: that a managed proxy keeps transaction-local settings as safe as PgBouncer in
  transaction mode does here.
- UNCONFIRMED: that a managed proxy pins connections when a session-level setting is used, and what
  that does to throughput.
- The canary against the managed proxy (the leak must still be detected there).
- Only then may ADR-001 cite PoC-2 (roadmap Phase 0b acceptance criterion 2).
