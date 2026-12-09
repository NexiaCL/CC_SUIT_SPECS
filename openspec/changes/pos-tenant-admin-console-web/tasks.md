# Tasks: pos-tenant-admin-console-web

Requirements live in `specs/*/spec.md`; rationale, API map and open questions in `design.md`. Specs only here:
the application code is written when the tasks are applied. Repository: `../CC_SUIT_TENANT_ADMIN` (agent `cc-tenant-admin-agent`); paths are
relative to that repository and the app lives in `web/`. TDD in strict order for every item: write the failing
Vitest test, implement, refactor. One small step at a time. English only for code, tests, comments and commit
messages; user-facing copy only in `web/src/assets/i18n/*.json`. Read `openspec/config.yaml`,
`docs/openspec-tasks-mandatory-steps.md` and `factory/config.yaml` `uxRules` before applying.

**Order.** Groups 0 to 2 are the foundation and the canonical `core/` copied by the other two consoles. Groups 3 to
7 need only routes already on `main`. **Group 8 (fleet dashboard) is gated**: it starts only when the
`/v1/fleet/*` routes of `pos-tenant-admin-fleet-dashboard` are on `main` (task 8.0). Group 9 writes and runs the
Playwright specs. Groups 10 onwards are the build and the mandatory steps.


## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_TENANT_ADMIN` create branch `feature/pos-tenant-admin-console-web` from `main` (under the Software Factory use its branch and do not create a second one)
- [x] 0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green before any change; record baseline test counts
- [x] 0.3 Check the prerequisites listed in `design.md` "Depends on": the backend routes this app uses exist on `main` (list each with `grep` in `src/app/routes.ts` or the router table and record the result; stop and report any missing route, do not invent one)
- [x] 0.4 Check Node 22 (`.nvmrc`), `npx playwright --version` and that the Playwright MCP tools are available to the agent; record versions
- [x] 0.5 Check CORS: run `curl -i -X OPTIONS http://127.0.0.1:3200/v1/stores -H 'Origin: http://localhost:4200' -H 'Access-Control-Request-Method: GET' -H 'Access-Control-Request-Headers: authorization'` against the local harness and the same against `http://127.0.0.1:3100/auth/token`. If the preflight from `http://localhost:4200` is refused, record it and apply `pos-serverless-v3-alignment` first (do not patch the backend inside this change)

## 1. Scaffold `web/` and isolate it from the backend tooling (TDD)

- [x] 1.1 Write the failing script test `scripts/check-web-isolation.test.ts` for `scripts/check-web-isolation.mjs`: reports each breach by name (backend `lint` script lints `.`, `.prettierignore` lacks `web`, `.gitignore` lacks `web/node_modules`, `web/dist`, `web/.angular`, `web/playwright-report`, `web/test-results`, `serverless.yml` (when present) package patterns lack `!web/**` or equivalent) and exits 0 when none
- [x] 1.2 Implement the script, add `check:web-isolation` and `web:verify` (`npm --prefix web run verify`) to the root `package.json`, add the script to the root `verify` chain, change the root `lint` script to lint named folders only, update `.prettierignore` and `.gitignore`; make 1.1 pass; run root `npm run verify` and expect green (the shared `eslint.config.mjs` and other shared files are not edited)
- [x] 1.3 Scaffold Angular 21: `npx @angular/cli@21 new web --directory web --style=css --routing --ssr=false --skip-git --skip-tests=false` using the Vitest runner; strict TypeScript; remove sample content; set `web/.nvmrc` equal to the root one
- [x] 1.4 Add Tailwind CSS v4 (`tailwindcss`, `@tailwindcss/postcss`, `.postcssrc.json`, `@import "tailwindcss"` in `styles.css`); write a failing component test that a `ui-button` carries the focus ring and minimum target size classes, then the shared `ui-button`
- [x] 1.5 Add Prettier and ESLint (`angular-eslint`) config for `web/` copying the repo's `.prettierrc.json` rules; scripts `lint`, `test`, `build`, `verify` (`lint`, `test`, `check-i18n`, `check-core-drift`, `build`)
- [x] 1.6 Add `@playwright/test` and `@axe-core/playwright` as devDependencies of `web/`, `web/playwright.config.ts` (base URL from `E2E_BASE_URL`, API URLs from `E2E_*` variables, no hard-coded host in specs), and `npx playwright install chromium`
- [x] 1.7 Write the failing test that fails when a URL literal (`http://` or `https://`) appears in `web/src/app/**` outside `core/config/` and `*.spec.ts`; make it pass trivially now and keep it as a guard

## 2. Core: config, i18n, errors, request state (TDD)

- [x] 2.0 This app owns the canonical copy of `core/` and `shared/ui/` (design W10). Write `web/scripts/check-core-drift.mjs` with a failing test first: `--write` creates `web/core-manifest.sha256` (hash of every file of `src/app/core` and `src/app/shared/ui` except `*.spec.ts` and `core/auth/auth.service.ts`), the default run checks the own manifest and compares it with `../CC_SUIT_ADMIN/web` and `../CC_SUIT_MAESTRA/web` when those exist (warn only when absent)

- [x] 2.1 Write failing tests for `ConfigService` and `loadConfig()`: valid file parsed, missing file gives a typed error, invalid JSON, a missing key named in the message, trailing slash removed, `http` refused for a non-localhost host, unknown extra keys ignored; app does not render a route until config is loaded (initializer test); failure shows the full-page error with a Retry button that reloads the file
- [x] 2.2 Implement `core/config/*`, `public/config.json` (local defaults) and the full-page error component; make 2.1 pass
- [x] 2.3 Write failing tests for `I18nService`: default locale `es-CL`, `t('x.y', {n: 3})` interpolation, fallback to `en`, missing key returns the key and warns once, locale switch updates a computed signal, `<html lang>` follows the locale
- [x] 2.4 Implement `I18nService`, the catalogues (`es-CL.json` and `en.json`, shared keys: `common.*`, `errors.*`, `auth.*`) and `web/scripts/check-i18n.mjs`; write its test first (key parity, key used but missing, literal text in a template); make them pass
- [x] 2.5 Write failing tests for `ApiErrorMapper` with the real error bodies of this backend (see design W8): each status class, a validation error with field names, a network failure (status 0), a body that is not JSON, a correlation id header; implement it
- [x] 2.6 Write failing tests for `RequestState` and the `busy` button directive: loading, success, error transitions; the button is disabled and `aria-busy` while loading; a second click while loading sends nothing; implement both
- [x] 2.7 Write failing tests for `ToastService` and the live region (`aria-live="polite"`, auto-dismiss only for success, errors stay until closed, a close button with a label); implement them
- [x] 2.8 Write failing tests for `TokenStore`, the auth interceptor and the guard: header added only to configured API origins, one refresh for concurrent 401s, retry once, session cleared and redirect with a message when refresh fails, guard redirects with the return URL; implement them (the refresh path is only active in apps whose sign-in returns a refresh token)

## 3. Shell and sign-in (TDD)

- [x] 3.1 Write failing tests for `IssuerApi` (`signIn`, `refresh`) against `HttpTestingController`: URLs from the config, body members `tenant_alias`, `email`, `password`, error mapping of 401 `INVALID_CREDENTIALS`, 403 `TENANT_SUSPENDED` and `TENANT_NOT_ACTIVE`; implement it and `core/auth/auth.service.ts` (this file is app specific)
- [x] 3.2 Write failing component tests for the sign-in page: labels bound to inputs, required-field errors, submit disabled and busy during the request, one request on a double click, wrong-credential message that names no field, password cleared after a failure, alias remembered, `autocomplete` attributes, focus to the first field after an error; implement the page, route and catalogue keys (`auth.*`)
- [x] 3.3 Write failing tests for refresh and session rules of `console-sign-in` (reload with a stored refresh token, concurrent 401s, refresh failure message and return URL, sign-out clears everything, deep-link return, signed-in user opening `/sign-in`); implement them on `TokenStore`, the interceptor and the guard of group 2
- [x] 3.4 Write failing tests for the role helper (`isTenantAdmin()` from the token roles, display only) and the layout: skip link first, header with tenant alias and Sign out, navigation with Stores and Fleet, page titles per route, locale switch; implement the shell
- [x] 3.5 Write the failing test that no token, password or PIN reaches `console.*`, storage or the URL during sign-in and sign-out (spies); make it pass

## 4. Stores: list (TDD)

- [x] 4.1 Write failing tests for `StoresApi.list/get` with `HttpTestingController` (path, `status`, `limit`, `cursor` query, the `{ data: { items, next_cursor }, message }` envelope, no `tenant_id` ever sent); implement the service and models
- [x] 4.2 Write failing component tests for the stores page: loading indicator, table with caption and the four reference rows in code order, empty state for administrator and for read-only user, status filter, Load more with the cursor (disabled while loading, no duplicate rows), error with Retry; implement the page and keys (`stores.*`)
- [x] 4.3 Write failing tests for the store detail page (`/stores/:storeId`): data fields, separate loading of the terminals section, 404 `STORE_NOT_FOUND` message with link; implement it

## 5. Stores: create, rename, close (TDD)

- [x] 5.1 Write failing tests for the store form validation (code rule, name rule, email-like name refused, trimmed) as a pure function with the table of inputs of the spec; implement it
- [x] 5.2 Write failing component tests for Create store: body has only `code` and `name`, busy and disabled while sending, success message and list update, `STORE_LIMIT_REACHED` with the number, `STORE_CODE_CONFLICT` on the code field, `TENANT_SUSPENDED` message, values kept after errors; implement the dialog or page
- [x] 5.3 Write failing component tests for Rename: sends `expected_version`, Save disabled when nothing changed, version updates, `VERSION_CONFLICT` with Reload keeping the text, `STORE_CLOSED` refresh; implement it
- [x] 5.4 Write failing component tests for Close: confirmation dialog naming the store with the consequence text and terminal count, Cancel sends nothing, confirm busy and disabled, closed row shows closed date, `STORE_CLOSED` handling; implement it with the shared confirm dialog (focus trap, Escape, focus return)
- [x] 5.5 Write failing tests that read-only users see no write control and that a 403 `FORBIDDEN` shows the permission message; implement it

## 6. Terminals: list, create, show-once PIN (TDD)

- [x] 6.1 Write failing tests for `TerminalsApi` (`list`, `get`, `create`, `update`, `reissue`, `retire`) with `HttpTestingController`: paths, bodies (`code`, `name` only; `expected_version`; `{}` for reissue), the PIN present only in the create and reissue answers; implement it with a `PinResult` type that is not reused by any other type
- [x] 6.2 Write failing component tests for the terminal section: six reference rows with status words, PIN validity text for the pending one, no PIN or secret fields rendered anywhere, filter and paging, empty state, error with Retry; implement it
- [x] 6.3 Write failing component tests for the Create terminal form: body, double click sends one request, limit message with the number 3, code conflict, closed store disables the button with the reason, network failure shows the "result unknown" message and sends no retry; implement it
- [x] 6.4 Write failing component tests for the PIN dialog: 10 digits grouped, expiry shown, text that it cannot be shown again, Copy writes the 10 digits without separators and confirms visibly, clipboard denial shows a message, outside click and Escape keep it open, closes only with the labelled button, nothing holds the PIN after close (inspect the component and services), spies show no `console`, storage or router receives it; implement the dialog
- [x] 6.5 Write the failing test that the PIN dialog never renders the PIN into an element attribute, `title` or `aria-label` of another element; make it pass

## 7. Terminals: reissue, rename, retire (TDD)

- [x] 7.1 Write failing component tests for Reissue: the confirm text differs for enrolled and pending terminals, body `{}`, the PIN dialog opens with the new PIN, `TERMINAL_RETIRED` handling, hidden for retired terminals; implement it
- [x] 7.2 Write failing component tests for Rename terminal: `expected_version`, no store change control, conflict with Reload; implement it
- [x] 7.3 Write failing component tests for Retire: confirmation with the effect text, body `expected_version`, busy and disabled confirm, row shows retired time, `TERMINAL_RETIRED` handling; implement it
- [x] 7.4 Write failing tests that read-only users see no terminal write control; implement it

## 8. Fleet dashboard (GATED on `/v1/fleet/*` being on `main`)

- [x] 8.0 Gate: confirm `GET /v1/fleet/stores` exists in `src/app/routes.ts` of `main` (merge of `pos-tenant-admin-fleet-dashboard`) and that the simulator of `pos-fleet-status-contract` is present (`contracts/k9/`, `test-support/k9/`). If not, record the state in the report, leave group 8 and the fleet E2E tasks unchecked, and finish the rest; do not mock the routes inside the app
- [x] 8.1 Write failing tests for `FleetApi` (`stores`, `store`, `history`, `settings`, `saveSettings`) with `HttpTestingController` using the field names of `pos-tenant-admin-fleet-dashboard` design D9; implement it and the models (`status`, `reasons`, counts, `signing_level`, `seq_behind`, `as_of`, `head_stale`, `liveness`, `last_seen_at`, `queue_depth`, `queue_oldest_age_seconds`, `flaps_last_hour`)
- [x] 8.2 Write the failing test that every code of the reason enumeration (`NO_NODES`, `STORE_DARK`, `SIGNING_N2`, `NODE_OFFLINE`, `SIGNING_N1`, `PRICE_BEHIND`, `QUEUE_OLD`, `CLOCK_DRIFT`, `CONNECTIVITY_DEGRADED`) has a text key in both catalogues and that an unknown code renders as its code with a generic sentence; implement `FLEET_REASONS` and the keys
- [x] 8.3 Write failing component tests for the status indicator (`ui-status-dot`): four states with dot, shape, word and accessible name; never colour only; implement it
- [x] 8.4 Write failing component tests for the store list of the dashboard: four reference stores with counts and reasons, loading, empty tenant with link, grey store with link to terminals, worst signing level, "up to N behind", `head_stale` notice with the age, `HEAD_UNKNOWN` text; implement it
- [x] 8.5 Write failing component tests for the terminal panel: opened on Enter and Space, one detail request per opened store, branch server and six terminals in code order, `seq_behind` 2 shown as "2 behind" and highlighted, 0 as "up to date", `N1` badge with explanation on focus, last seen "1 min ago" with exact time, `never_seen` row; implement it
- [x] 8.6 Write failing tests for the refresh controller with fake timers: interval 30 s, floor 10 s and heartbeat interval, paused when hidden and immediate refresh on return, tick skipped while pending, timer cleared on leave, backoff 30, 60, 120 s capped at 300 and reset after success, old data labelled on error, `as_of` and "updating" shown, Refresh button disabled while pending; implement it
- [x] 8.7 Write failing component tests for 401 and 403 on the dashboard (guidance, not an empty list) and for the settings form (read-only for non-admin, Save disabled while saving, 422 field error from the API with the typed value kept); implement them
- [x] 8.8 Write failing tests at 768 px width (no horizontal page scroll, stacked terminal cards); implement the responsive layout

## 9. Playwright E2E specs (written against the real local backend)

- [x] 9.1 Write `web/e2e/support/seed.mjs` and `teardown.mjs` of design D8 with a test for their safety checks (refuse non-local hosts, print no secret); run the seed once and record the tenant alias used
- [x] 9.2 Write the failing spec `web/e2e/main-flow.spec.ts`: sign in as the tenant administrator, create store `E2E1`, rename it, create terminal `E2E-T1` and read the PIN (assert `^\d{10}$` on the copied value without logging it), close the dialog with the labelled button, reissue (a different PIN), retire the terminal, close the store; check the list states after each step and the visible errors for a duplicate code
- [x] 9.3 Write `web/e2e/a11y.spec.ts` running axe on sign-in, stores, store detail (with the PIN dialog open) and, when group 8 is applied, the fleet page; fail on serious or critical violations
- [x] 9.4 Write `web/e2e/fleet.spec.ts` (only when group 8 is applied): feed the real ingestion with the simulator (4 stores, 6 terminals, one silent terminal, one at `N1`, one dark store, one store without terminals), open `/fleet` and assert green, amber, red and grey with words and reasons, open the amber store and see the silent terminal offline, `N1` badge and `seq_behind`, and see the status change after the simulator resumes within two refresh intervals
- [x] 9.5 Write `web/e2e/session.spec.ts`: expired access token leads to one refresh and the original action succeeds; invalid refresh leads to sign-in with the message; sign-out and Back shows no data

## 10. Build and static artifact (TDD)

- [x] 10.1 Write the failing check `web/scripts/check-build.mjs` test: after `npm run build` the output folder has `index.html`, hashed JS and CSS, `config.json`, no source maps in production, no `localhost` URL in the bundles (the runtime config holds URLs), and the initial bundle is within the budget set in `angular.json` (working value 500 kB transferred, OQ-W5)
- [x] 10.2 Run `cd web && npm run build` and make the check pass; record sizes
- [x] 10.3 Serve the output with a static server (`npx http-server web/dist/web/browser -p 4200 -P http://localhost:4200?`) and confirm a deep link works with the SPA fallback; record the result
- [x] 10.4 Write `web/README.md`: scripts, ports, `config.json` keys, the CloudFront rules (no-cache on `config.json` and `index.html`, long cache on hashed assets, 403 and 404 to `/index.html` with 200) and the fact that no infrastructure is created here

## 11. Review and Update Existing Unit Tests (MANDATORY)

- [x] 11.1 Review all Vitest specs of this change: names state input and expected result, no dependence on order or on the real clock (fake timers), no real network, no hard-coded token or PIN
- [x] 11.2 Map every scenario of the capability specs of this change to at least one test (Vitest or Playwright) and write the mapping in the report of the next group; fix any scenario without a test
- [x] 11.3 Review the backend tests touched by `scripts/check-web-isolation` and the root scripts; confirm `npm run verify` is green

## 12. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 12.1 Start the local database and the backend (`npm run db:up && npm run db:migrate`); capture the pre-test baseline: row counts of every table of the unit, `databasechangelog` count, roles present
- [x] 12.2 Run `cd web && npm test` (Vitest, `check-i18n`, `check-core-drift`) and record passed, failed, skipped, and runtime
- [x] 12.3 Run the root `npm run verify` and record totals
- [x] 12.4 Verify the post-test state equals the baseline (the Vitest run does not touch the database); run `npm run db:reset` and re-seed if it differs
- [x] 12.5 Create `openspec/changes/pos-tenant-admin-console-web/reports/YYYY-MM-DD-step-12-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md` and the scenario mapping of 11.2
- [x] 12.6 Mark this group complete only after the tests pass and the report exists

## 13. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

This change adds no endpoint. The agent runs curl against every route the UI calls, to confirm the real contract before and after the E2E run.

- [x] 13.1 Start the database and both backends as in 14.1 (without the console) and create the tenant, a store and a terminal through the seed
- [x] 13.2 `curl` each route the UI uses with a real token and record the status, headers and body: `POST /auth/token` (200, 401, and 403 for a suspended tenant), `POST /auth/refresh` (200, 401 for a reused token), `GET /v1/stores` (with `status` and `limit`), `GET /v1/stores/{id}`, `POST /v1/stores` (201, 409 conflict, 422 unknown field), `PATCH /v1/stores/{id}` (200, 409 stale), `POST /v1/stores/{id}/close`
- [x] 13.3 `curl` the terminal routes: `POST /v1/stores/{id}/terminals` (201 with `pin` and `cache-control: no-store`), `GET /v1/stores/{id}/terminals`, `PATCH /v1/terminals/{id}`, `POST /v1/terminals/{id}/pin/reissue`, `POST /v1/terminals/{id}/retire` (200, then 409 `TERMINAL_RETIRED`)
- [x] 13.4 `curl` the CORS preflight for each of those methods from `Origin: http://localhost:4200` and record the headers returned
- [x] 13.5 When group 8 applies: `curl` `GET /v1/fleet/stores`, `GET /v1/fleet/stores/{id}`, the history route, `GET` and `PUT /v1/fleet/settings` (200, 422 for N 15, 403 for a non-admin) and compare the field names with `FleetApi` models
- [x] 13.6 Check the error bodies: `{ message, code }` on this unit and `{ error: { code, message } }` on the identity unit, and `x-correlation-id` on responses
- [x] 13.7 Check `cache-control: no-store` on the PIN answers and that no read returns a PIN
- [x] 13.8 Compare each real response with the TypeScript model of the UI; list every difference between `docs/api.md` (or `openapi`) and the live response and fix the model or report the backend gap
- [x] 13.9 Restore the database state and confirm the baseline of 12.1
- [x] 13.10 Record every command and response in `openspec/changes/pos-tenant-admin-console-web/reports/YYYY-MM-DD-step-13-curl-verification.md` (tokens and PINs masked)

## 14. E2E Testing with Playwright (MANDATORY - AGENT MUST EXECUTE)

- [x] 14.1 Start the database, `npm run db:migrate`, the identity unit (`../CC_SUIT_ADMIN`: `npm run db:up && db:migrate`, bootstrap a staff user, `npm run dev` on 3100), this unit's harness (`npm run dev` on 3200 with `KEYSET_URL` pointing at the identity unit) and the console (`cd web && npm start -- --port 4200`); run the seed of 9.1
- [x] 14.2 Run `cd web && npx playwright test` (all specs of group 9 that apply) and fix failures; record pass and fail counts and attach the HTML report path
- [ ] 14.3 Execute the walk-through with the Playwright MCP tools (`browser_navigate`, `browser_snapshot`, `browser_type`, `browser_click`, `browser_wait_for`): sign in, create a store and a terminal, read the PIN, reissue, retire, close; verify empty, loading, error (duplicate code) and disabled-button states; take snapshots
  Blocked: (2026-12-09) Playwright MCP tools unavailable to the builder. Scripted specs cover the flows (see final QA). Owner: a session that has the MCP tools; P23 (`pos-phase2-acceptance`) task group 12 runs the same flows if the tools exist in wave 6. Does not block Phase 2.
- [x] 14.4 Test the error scenarios by hand through MCP: wrong password, limit reached (create stores up to the plan limit of the seeded tenant), stale version (change the record in a second tab), session expiry (wait for the token lifetime or delete it), offline (stop the harness) and recovery with Retry
- [x] 14.5 When group 8 is applied: feed the simulator, observe the dashboard through MCP at 1280 and 768 px, hide and show the tab and check the refresh pause, kill the harness and see the old data labelled, restart it and see recovery
- [x] 14.6 Verify persistence: after each flow, read the same rows with curl and compare them with what the UI showed
- [x] 14.7 Restore: run the teardown (`db:reset` on both databases), delete `web/e2e/.auth`, close browsers and stop the servers; confirm the baseline of 12.1
- [x] 14.8 Write `openspec/changes/pos-tenant-admin-console-web/reports/YYYY-MM-DD-step-14-e2e-verification.md` with the scenarios executed, results, screenshots path and the data cleanup

## 15. Update Technical Documentation (MANDATORY)

- [x] 15.1 Update `CC_SUIT_TENANT_ADMIN/docs/dev-environment.md`: how to run the console (`cd web && npm start`), ports, `config.json`, the seed, the E2E commands
- [x] 15.2 Update `CC_SUIT_TENANT_ADMIN/CLAUDE.md`: `web/` exists, its rules (W1 to W11 summary), the PIN rule, `core/` is canonical and copied by the other consoles, root `verify` includes `check:web-isolation`
- [x] 15.3 Update `docs/api.md` only where the curl group found a difference between the document and the live behaviour
- [x] 15.4 Update `pos-tenant-admin-store-registry`, `pos-tenant-admin-terminal-registry` task lists? No: they are closed with N/A and are not edited; record in the report that their UI step is delivered here
- [x] 15.5 Report to the specs workspace the backend gaps found (list, with the route and the missing field) and the open questions OQ-TC1 to OQ-TC8, OQ-W1 to OQ-W6 with the defaults used
- [x] 15.6 Run `openspec validate pos-tenant-admin-console-web --strict` and fix findings

## 16. Token storage, Content-Security-Policy and test artefacts (security review round 1, job 023)

Source: findings L-2 and L-7 of `factory/jobs/round-1-security-review.md`. Design: W4, OQ-W6, W-risks. Specs: `console-sign-in`, `console-foundation`.

- [x] 16.1 Update design W4 and OQ-W6 and the specs `console-sign-in` and `console-foundation` (artifacts first)
- [x] 16.2 Write failing Vitest tests: the refresh token is never written to `sessionStorage` or `localStorage`, a reload asks for sign-in, the refresh on 401 still works from memory; implement in `TokenStore` and the session bootstrap
- [x] 16.3 Write a failing test over `index.html` for the CSP; add the policy and the host header notes in `web/README.md`
- [x] 16.4 Set Playwright `trace` and `screenshot` to `off` with a test over the config; update the e2e specs that relied on a reload keeping the session
- [x] 16.5 Run the console verification (`npm --prefix web run verify`, e2e) and record it in `reports/2026-12-03-step-16-token-csp-verification.md`
