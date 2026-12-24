# Step 17: credential generation check and HTTP client of the master feed

Job: 023-security-fixes-tenant-admin. Worktree `.factory-worktrees/023-security-fixes-tenant-admin/CC_SUIT_TENANT_ADMIN`, branch `factory/023-security-fixes-tenant-admin`. Node 22.22.3, Postgres 16 (Docker, `COMPOSE_PROJECT_NAME=job023-tadmin`, `TADMIN_DB_PORT=55434`, `TADMIN_PGBOUNCER_PORT=56434`), jest `--maxWorkers=2` for unit and `--runInBand` for db. The run was resumed after an interruption (network loss, Docker crash): the leftover containers and volume were removed and the database was created again from the changelog (27 changesets, 24 applied in the default contexts).

## Result
`ingestHeartbeat` rejects a credential whose generation differs from the terminal's or that lacks `cnf` (commit 22b5078, `src/fleet/ingest.db.test.ts`). `HttpMasterFeedHead` (`src/adapters/http-master-feed.ts`, commit 2433cbd) calls the master routes of `CC_SUIT_MAESTRA/docs/terminal-feed.md` with `X-Service-Key`, selected in `compose.ts` by `MASTER_FEED_URL` plus `MASTER_FEED_SERVICE_KEY` (https only, http to localhost in the local stage, key of at least 32 characters, both or none). The file fake stays for local.

## Commands and real output
- `src/adapters/http-master-feed.test.ts` runs against a fake HTTP server (`test-support/http/fake-http-server.ts`): head, empty feed, 404 `STORE_NOT_FOUND`, `SEQ_NOT_FOUND`, 401/403/500/503, invalid body, redirect, oversized body, timeout, unreachable, path encoding, key not echoed. Included in the unit run: **1381 passed, 18 skipped, 107 suites passed**.
- `src/fleet/ingest.db.test.ts` is part of the db run (821 passed, see step 19 report).
- Not run against a live CC_SUIT_MAESTRA server (only the fake); the route shapes follow its document.
