# Step 17 Report - E2E Testing with Playwright

- Date: 2026-12-04
- Change: pos-master-catalogue-web
- Agent: cc-frontend-agent (job 025, phase C)

## Environment (17.1)

- Issuer mode: **fake**. `e2e/support/fake-issuer.mjs` signs RS256 tokens (key generated at start, kept in memory) and serves `/.well-known/jwks.json`; the master verifies through `K2_JWKS_URL`. The identity unit (`CC_SUIT_ADMIN`) is not wired in this environment, so mode `real` was not run (it needs `E2E_TENANT_ID`). Users: `manager` (`catalogue-manager`), `reader` (`catalogue-reader`), `admin` (`tenant_admin` only), `cashier` (`cashier`), tenant alias `e2e-catalogue`.
- Master: `node e2e/support/api-harness.mjs`, the real `api` Lambda handler, on `127.0.0.1:3200`. `npm run dev` cannot serve the run (it verifies tokens against an in-memory key set); `playwright.config.ts` starts the harness instead (change made in this phase).
- Console: the production build served by `e2e/support/serve.mjs` on `localhost:4202` (default of `E2E_BASE_URL`; the master's CORS policy allows only that origin). `config.json` is answered with the issuer and API of the run.
- Database: PostgreSQL 16 and PgBouncer under `COMPOSE_PROJECT_NAME=job025-maestra`, ports 55433 and 56433. Seed `e2e/support/seed.mjs` (tenant state, Chilean profile with `IVA` and `EXENTO`, template units `g`, `kg`, `l`, `ml`, `unit`).
- Browser: Chromium only, headless, 1 worker. Screenshots, traces and videos are **off** (security review L-7), so a run stores no password; the HTML report holds no sign-in text (searched).
- Command: `cd web && npm run e2e` (= `e2e:prepare`: root build, console build, `teardown`, `seed`; then `playwright test`).

## 17.2 Results

- Final run: **21 passed, 0 failed, 0 skipped**, 42.4 s of tests, 1 min 21 s for the whole command. An earlier full run of the first 19 tests also passed. No retries, no flaky test seen in the runs of this phase.
- HTML report: `web/playwright-report/index.html` (572 kB, git-ignored).

| Spec | Tests | Result |
| --- | --- | --- |
| `e2e/a11y.spec.ts` (12.4) | axe (WCAG 2.0/2.1 A and AA, serious and critical) on sign-in, units, product list, attributes and the product detail with the add-presentation dialog open; dialog focus in, kept inside, Escape closes and focus returns; Tab reaches the create control with a visible focus ring; reduced motion | 8 passed |
| `e2e/main-flow.spec.ts` (12.2) | units `UN` and `L` created, category `LACT`, attribute `sabor`, product `E2E-LECHE` through the six steps, `PACK6` added, preview `3 x 6 = 18.000000 UN`, saved-presentation preview `3 x 6.000000 = 18.000000 UN` with the server comparison agreeing, tax `IVA` for `CL` from 2026-01-01 listed as current, effective tax at 2026-06-01 `IVA` 19%, `PACK6` and the product retired, product list under Retirados shows it, the detail shows `PACK6` and `UNIDAD` retired | 1 passed |
| `e2e/rules.spec.ts` (12.3) | `NO_DEFAULT_VARIANT` in the review with Create disabled; `LABEL_MISMATCH`, `NOT_MULTIPLE_OF_RESOLUTION` (with the finer-unit hint) and `EXCEEDS_STORAGE_SCALE` before any request (no write request recorded); duplicate product code returns to the product step with the values kept; stale version from a second browser context shows `VERSION_CONFLICT` with Reload and keeps the typed name; reader sees no write control and still opens the preview | 5 passed |
| `e2e/session.spec.ts` (12.5) | expired access token: exactly one `/auth/refresh` and the list loads; refused refresh token: back to sign-in with "Tu sesión expiró"; sign-out then Back shows no data; `tenant_admin` lists and creates a category; `cashier` sees "Tu cuenta no tiene permiso sobre el catálogo"; wrong password: one message, password cleared; stopped network: error with Retry, then the list after recovery | 7 passed |

Defects of the lane C skeleton that this phase found and fixed (they made the first three a11y tests scan the sign-in page): the session lives in memory, so `page.goto('/units')` after sign-in ended the session and axe analysed the sign-in page four times. Specs now move with the navigation links (`openSection`). The set-up call of the product-detail test lacked `canSell: true` (the API answered 422 `DEFAULT_SALE_NOT_SELLABLE`) and used variant and presentation codes that are unique across the tenant but fixed. Per-test timeout 90 s, action timeout 15 s, so a failure shows within seconds.

## 17.3 and 17.4 Walk-through with the Playwright MCP tools

**Blocked.** The Playwright MCP tools (`browser_navigate`, `browser_snapshot`, `browser_type`, `browser_click`, `browser_wait_for`) are not available to this agent. No MCP snapshot was taken and no MCP walk-through was done. The same flows ran as the scripted specs above; this is not a substitute for a person or the MCP tools reading the page, and the tasks stay open for that.

Scenario list of 17.4 and where a scripted spec covers it: wrong password (`session.spec.ts`), duplicate code, label mismatch, resolution error, missing default variant, stale version in a second tab, reader token (`rules.spec.ts`), role without catalogue permission (`session.spec.ts`, `cashier`), network stopped and recovery with Retry (`session.spec.ts`).

## 17.5 Persistence

`main-flow.spec.ts` reads the rows back with the API (the same requests as `curl`) while the page is open: `GET /v1/products/{id}` returns `E2E-LECHE` and `PACK6` with `baseQuantity` `6.000000` (the page shows `6.000000 UN`); `GET /v1/presentations/{id}/base-quantity?quantity=3` returns `18.000000` (the page preview shows `18.000000`); after the retires the product and both presentations read `RETIRED`. The curl run of step 16 compares the library and the server on six more values.

## 17.6 Cleanup

Playwright stops the fake issuer, the harness and the static host itself (`lsof` shows nothing on 3100, 3200 and 4202 afterwards); browsers close with each test. `node e2e/support/teardown.mjs` (`db:reset`) removed the seed state and the data. The counts equal the baseline of 15.1 (`diff` empty). The containers are removed with `docker compose down -v` at the end of the job.

## Outcome
- Step 17 status: scripted E2E PASS (21 of 21); 17.3 and 17.4 blocked (no Playwright MCP tools).
- Blocking issues: the MCP walk-through needs an agent session with the Playwright MCP tools.
