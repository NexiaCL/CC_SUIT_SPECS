# Step 14 Report - E2E Testing with Playwright

- Date: 2026-12-03
- Change: pos-admin-console-web
- Agent: cc-admin-agent (factory job 020-pos-admin-console-web)
- Setup: Docker DB (`COMPOSE_PROJECT_NAME=job020-admin`, 55432/56432), backend `npm run dev` with `HTTP_PORT=3110`, console `npm start` on 4201, chromium (Playwright 1.65.2) headless.
- Port note: job 021 used port 3100 (fake issuer) and 3200 at the same time, so this run used 3110 for the backend and a temporary `web/public/config.json` pointing at it (restored before the commit; `E2E_API_URL=http://127.0.0.1:3110`).

## Commands Executed
- `npm run db:reset`, bootstrap of the security user, `HTTP_PORT=3110 npm run dev`, `cd web && npm start`, `npm run e2e:seed`
- `npx playwright test` (run three times on a fresh database: first pass after the specs were written, then two full runs after the last UI changes)
- `curl` against the API for persistence (below), `npm run e2e:teardown`, row-count diff against the step 12 baseline

## Results
- Final runs: **18 passed, 0 failed**, 41 s each (two consecutive runs on fresh databases, no retries, no flakiness).
- HTML report: `web/playwright-report/index.html` in the worktree (gitignored); screenshots of every test with `E2E_SCREENSHOTS=1` in `web/test-results/*/test-finished-1.png` (for example the audit page after the main flow, checked by eye: filter form, captioned table, "status: open a approved" summary).
- Specs: `main-flow` (2: create, approve, edit limit, audit; sales waiting state), `lifecycle` (2: suspend, reject with reason, reinstate, second approver), `a11y` (3: axe wcag2a/2aa/21a/21aa, no serious or critical violation on sign-in, tenants, approvals, tenant detail with and without an open dialog, audit), `session` (5: expiry with return URL, reload, sign-out then Back, 2-minute banner with the Playwright clock, deep link), `errors` (6, task 14.4 scenarios).
- Earlier failures fixed along the way: status badge text includes an icon, so specs use `data-testid="tenant-status"`; Playwright refuses to click `aria-disabled` elements, so the self-approval click uses `force: true` to prove nothing opens; the backend refuses to start with leftover `.local/issuer-keys` after a `db:reset` (the teardown now removes `.local`).

## 14.3 and 14.4: Playwright MCP tools were not available
The agent had no `browser_navigate`, `browser_snapshot`, `browser_type`, `browser_click` tools in this session, so the MCP walk-through could not be run. **BLOCKED (tool missing).** The same walk-through (sign in as ana, create a tenant, ben approves, edit entitlements, security reads the audit) and every error scenario of 14.4 were executed as scripted Playwright specs on the real backend: wrong password, alias taken, unknown plan, stale entitlement version (changed behind the page through the API), invalid transition (tenant suspended meanwhile), request already decided, session expiry (401), backend unreachable then Retry (request aborted; the process was not stopped). Reissue of the invitation is covered by unit tests and by curl (13.5) but has no browser spec.

## 14.5 Persistence
- `lifecycle.spec` reads the tenant through the API after each UI transition (`suspended`, `active`, `pending`): all matched.
- After the first 18-spec run the audit was read by API: 59 rows; `tenant.created` 11 = 11 tenants; `tenant.activated` 6, `tenant.suspended` 2, `tenant.reinstated` 1 give 5 active and 1 suspended, equal to the tenant list; `entitlements.edited` 2 (UI edit and the API change of the stale-version spec); `staff.signin_failed` 1 (the wrong-password spec); `platform_user.created` 4 (the seed).

## 14.6 Restore
Backend and dev server stopped, `npm run e2e:teardown` (db:reset, `.local` removed), temporary `config.json` restored, row counts identical to the baseline of the step 12 report (`diff` empty), `docker compose down -v` at the end.

## Outcome
- Step 14 status: PASS for 14.1, 14.2, 14.5, 14.6; 14.3 and 14.4 done with scripted Playwright instead of MCP tools (MCP tools unavailable)
- Blocking issues: none
