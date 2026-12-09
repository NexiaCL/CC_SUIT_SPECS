# Tasks: pos-master-catalogue-web

Requirements live in `specs/*/spec.md`; rationale, API map and open questions in `design.md`. Specs only here:
the application code is written when the tasks are applied. Repository: `../CC_SUIT_MAESTRA` (agent `cc-maestra-agent`); paths are
relative to that repository and the app lives in `web/`. TDD in strict order for every item: write the failing
Vitest test, implement, refactor. One small step at a time. English only for code, tests, comments and commit
messages; user-facing copy only in `web/src/assets/i18n/*.json`. Read `openspec/config.yaml`,
`docs/openspec-tasks-mandatory-steps.md` and `factory/config.yaml` `uxRules` before applying.

**Order.** Groups 0 to 2 are the foundation; group 2 **copies** the canonical `core/` and `shared/ui/` from
`pos-tenant-admin-console-web` (if that change is not applied yet, stop at task 2.0 and report; do not write a second
implementation). Group 3 is the session. **Group 4 proves the domain library builds in Angular and must pass
before groups 5 to 11.** Groups 5 to 11 are the features. Group 12 is the Playwright specs and group 13 onwards the
build and the mandatory steps. The E2E needs the harness of `pos-serverless-v3-alignment` group M (design D10) and
the identity unit running locally.


## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_MAESTRA` create branch `feature/pos-master-catalogue-web` from `main` (under the Software Factory use its branch and do not create a second one)
- [x] 0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green before any change; record baseline test counts
- [x] 0.3 Check the prerequisites listed in `design.md` "Depends on": the backend routes this app uses exist on `main` (list each with `grep` in `src/app/routes.ts` or the router table and record the result; stop and report any missing route, do not invent one)
- [x] 0.4 Check Node 22 (`.nvmrc`), `npx playwright --version` and that the Playwright MCP tools are available to the agent; record versions
- [x] 0.5 Check CORS: start the local API as `npm run dev` does today (port from `PORT`, default 3000) and run `curl -i -X OPTIONS http://127.0.0.1:3000/v1/units -H 'Origin: http://localhost:4202' -H 'Access-Control-Request-Method: GET' -H 'Access-Control-Request-Headers: authorization,if-match'`. If the preflight from `http://localhost:4202` is refused, record it and apply `pos-serverless-v3-alignment` first (do not patch the backend inside this change)

## 1. Scaffold `web/` and isolate it from the backend tooling (TDD)

- [x] 1.1 Write the failing script test `scripts/check-web-isolation.test.ts` for `scripts/check-web-isolation.mjs`: reports each breach by name (backend `lint` script lints `.`, `.prettierignore` lacks `web`, `.gitignore` lacks `web/node_modules`, `web/dist`, `web/.angular`, `web/playwright-report`, `web/test-results`, `serverless.yml` (when present) package patterns lack `!web/**` or equivalent) and exits 0 when none
- [x] 1.2 Implement the script, add `check:web-isolation` and `web:verify` (`npm --prefix web run verify`) to the root `package.json`, add the script to the root `verify` chain, change the root `lint` script to lint named folders only, update `.prettierignore` and `.gitignore`; make 1.1 pass; run root `npm run verify` and expect green (the shared `eslint.config.mjs` and other shared files are not edited)
- [x] 1.3 Scaffold Angular 21: `npx @angular/cli@21 new web --directory web --style=css --routing --ssr=false --skip-git --skip-tests=false` using the Vitest runner; strict TypeScript; remove sample content; set `web/.nvmrc` equal to the root one
- [x] 1.4 Add Tailwind CSS v4 (`tailwindcss`, `@tailwindcss/postcss`, `.postcssrc.json`, `@import "tailwindcss"` in `styles.css`); write a failing component test that a `ui-button` carries the focus ring and minimum target size classes, then the shared `ui-button`
- [x] 1.5 Add Prettier and ESLint (`angular-eslint`) config for `web/` copying the repo's `.prettierrc.json` rules; scripts `lint`, `test`, `build`, `verify` (`lint`, `test`, `check-i18n`, `check-core-drift`, `build`)
- [x] 1.6 Add `@playwright/test` and `@axe-core/playwright` as devDependencies of `web/`, `web/playwright.config.ts` (base URL from `E2E_BASE_URL`, API URLs from `E2E_*` variables, no hard-coded host in specs), and `npx playwright install chromium`
- [x] 1.7 Write the failing test that fails when a URL literal (`http://` or `https://`) appears in `web/src/app/**` outside `core/config/` and `*.spec.ts`; make it pass trivially now and keep it as a guard

## 2. Core: config, i18n, errors, request state (TDD)

- [x] 2.0 Copy `web/src/app/core/` and `web/src/app/shared/ui/` (and `web/scripts/check-i18n.mjs`, `check-core-drift.mjs`, `core-manifest.sha256`) from `../CC_SUIT_TENANT_ADMIN/web` of `main` or of the feature branch of `pos-tenant-admin-console-web`, byte for byte, except `core/auth/auth.service.ts` (the tenant sign-in variant is identical in behaviour; copy it as well and note that); run `node web/scripts/check-core-drift.mjs` and expect exit 0 against the sibling
- [x] 2.0a Run the copied tests here and record the totals; write only the tests specific to this app (config keys `issuerBaseUrl`, `apiBaseUrl`, `defaultLocale`; the catalogue error codes in `errors.*`: `CODE_CONFLICT`, `VERSION_CONFLICT`, `PRECONDITION_REQUIRED`, `IMMUTABLE_FIELD`, `DECIMAL_MUST_BE_STRING`, `VALIDATION_ERROR`, `TAX_*`, `ATTRIBUTE_*`, `NO_DEFAULT_VARIANT`, `MULTIPLE_DEFAULT_VARIANTS`, `NO_BASE_PRESENTATION`, `LAST_BASE_PRESENTATION`, the library codes of design D4, and the master's `details.issues[]` mapping in `ApiErrorMapper` tests)

- [x] 2.1 Write failing tests for `ConfigService` and `loadConfig()`: valid file parsed, missing file gives a typed error, invalid JSON, a missing key named in the message, trailing slash removed, `http` refused for a non-localhost host, unknown extra keys ignored; app does not render a route until config is loaded (initializer test); failure shows the full-page error with a Retry button that reloads the file
- [x] 2.2 Implement `core/config/*`, `public/config.json` (local defaults) and the full-page error component; make 2.1 pass
- [x] 2.3 Write failing tests for `I18nService`: default locale `es-CL`, `t('x.y', {n: 3})` interpolation, fallback to `en`, missing key returns the key and warns once, locale switch updates a computed signal, `<html lang>` follows the locale
- [x] 2.4 Implement `I18nService`, the catalogues (`es-CL.json` and `en.json`, shared keys: `common.*`, `errors.*`, `auth.*`) and `web/scripts/check-i18n.mjs`; write its test first (key parity, key used but missing, literal text in a template); make them pass
- [x] 2.5 Write failing tests for `ApiErrorMapper` with the real error bodies of this backend (see design W8): each status class, a validation error with field names, a network failure (status 0), a body that is not JSON, a correlation id header; implement it
- [x] 2.6 Write failing tests for `RequestState` and the `busy` button directive: loading, success, error transitions; the button is disabled and `aria-busy` while loading; a second click while loading sends nothing; implement both
- [x] 2.7 Write failing tests for `ToastService` and the live region (`aria-live="polite"`, auto-dismiss only for success, errors stay until closed, a close button with a label); implement them
- [x] 2.8 Write failing tests for `TokenStore`, the auth interceptor and the guard: header added only to configured API origins, one refresh for concurrent 401s, retry once, session cleared and redirect with a message when refresh fails, guard redirects with the return URL; implement them (the refresh path is only active in apps whose sign-in returns a refresh token)

## 3. Session and shell (TDD)

- [x] 3.0 (OQ-CW1) Write the failing tests in `src/auth/permissions.test.ts` first: roles `['tenant_admin']` grant `catalogue:read` and `catalogue:write` and grant none of `barcode.*`, `price.*`, `cost.*`, `audit.read`, `feed.*`; then map `tenant_admin` in `src/auth/permissions.ts` for those two permissions only; run the unit tests of `src/auth`, `src/http/catalogue` and expect green
- [x] 3.1 Write failing tests for the catalogue session: tenant sign-in through `IssuerApi` (same behaviour as `pos-tenant-admin-console-web` `console-sign-in`), refresh, guard, sign-out, the role cases (manager, `tenant_admin` treated as manager, reader, a token without a mapped role refused by the master with a 403 message and no retry loop), no token in storage or logs; implement the sign-in page and `auth.service.ts` (copied variant) with keys `auth.*`
- [x] 3.2 Write failing tests for the layout and navigation: skip link, section links Units, Categories, Products, Attributes with `aria-current`, Barcodes and Prices entries as disabled items marked "coming later", page titles, locale switch; implement the shell and the placeholder routes `/barcodes` and `/prices` that make no request
- [x] 3.3 Write the failing source-scan test that no service file name contains `barcode` or `price`; make it pass

## 4. Domain library in the Angular build (TDD, gate for groups 5 to 11)

- [x] 4.1 Write the failing spike test `web/src/app/shared/domain/domain-library.spec.ts` that imports `toBaseQuantity`, `Decimal` and `runVectors` from `@cc-suit/pos-domain` and asserts `toBaseQuantity({ quantityKind: 'FIXED', baseQuantity: '6' }, { dimension: 'COUNT', factorToReference: '1', quantityScale: 0 }, '3')` gives `{ ok: true, value: '18.000000' }`
- [x] 4.2 Add the path alias `@cc-suit/pos-domain` to `web/tsconfig.json` and to the Vitest config, pointing at `../packages/domain/src/index.ts`; make the Angular application build and the Vitest run compile it (adjust `include`, `rootDir` and `moduleResolution` of `web/` only, never of `packages/domain`); run `npm run lint:domain` and the root `npm run verify` and expect green
- [x] 4.3 If the build cannot consume the source (design OQ-CW3), stop, record the exact error, and propose the fallback (a build script that emits a generated copy under `web/src/generated/` that is gitignored and never edited); do not hand-copy the library
- [x] 4.4 Write the test that runs the conformance vectors of `packages/domain/conformance/unit-conversion.v1.json` through `runVectors` inside the Vitest run and expects every vector to pass; make it pass (reading the JSON through a Vitest raw import, not the file system API of Node in app code)
- [x] 4.5 Write the failing source-scan tests: every import of the library uses the alias and none uses a relative path into `packages`; no `parseFloat`, `Number(` or unary `+` is applied to values named `*quantity*`, `*factor*` or `*increment*`; make them pass
- [x] 4.6 Add `DecimalText` (a string brand) and the model types shared by the API services (`rowVersion`, `Pagination`, `ListResponse<T>`, `ItemResponse<T>`), with tests for the envelope parsing of `{ data, pagination: { limit, nextCursor }, message }`
- [x] 4.7 Write failing tests for the shared `ListController` used by all lists: status `ACTIVE` default, `ALL` and `RETIRED`, search with 300 ms debounce and cancel of the previous call, cursor paging without duplicates, loading and error states, reset on filter change; implement it before any list page so groups 5 to 8 are built on it (a pattern found in four pages, per AGENTS.md section 1)

## 5. Units (TDD)

- [x] 5.1 Write failing tests for `UnitsApi` (`list` with `status`, `limit`, `cursor`, `q`; `get`; `create`; `update` with `If-Match`; `retire` with `If-Match`) using `HttpTestingController`; implement the service and models; the `If-Match` value is the `rowVersion` as text
- [x] 5.2 Write failing component tests for the unit list (reference units `UN`, `G`, `KG`, status filter, loading, error with Retry, empty state by role, Load more); implement it with keys `units.*`
- [x] 5.3 Write failing tests for the unit form validation as a pure function (factor decimal text up to 9 fractional digits and positive, scale integer 0 to 6, code and name rules read from `src/http/catalogue/schemas.ts` and the OpenAPI limits) with the table of inputs of the spec; implement it
- [x] 5.4 Write failing component tests for create (body shape with strings, immutable warning, `CODE_CONFLICT`, busy button, double click), rename (`If-Match`, read-only fields, `VERSION_CONFLICT` with Reload) and retire (confirmation text, `If-Match`); implement them

## 6. Categories (TDD)

- [x] 6.1 Write failing tests for `CategoriesApi` and for the pure `buildCategoryTree(items)` (reference tree `ALIM`, `LACT`, `QUES`, orphans, cycle guard giving an error row, ordering by code); implement them
- [x] 6.2 Write failing component tests for the tree view (`role="tree"`, arrow keys, Enter, loading, error with Retry, empty state); implement it
- [x] 6.3 Write failing component tests for create with parent and default tax category (body shape), rename, move (server cycle error on the parent field), retire (confirmation, `If-Match`), read-only code; implement them

## 7. Attribute definitions and values editor (TDD)

- [x] 7.1 Write failing tests for `AttributesApi` (`list`, `create`, `update`, `retire`) and implement it
- [x] 7.2 Write failing component tests for the definitions page (reference definitions `marca` and `sabor`, create an OPTION attribute with the exact body, options field only for OPTION and at least one option, NUMBER with a unit select and the scale explanation, edit with read-only fields, retire, `CODE_CONFLICT`, `VERSION_CONFLICT`); implement it with keys `attributes.*`
- [x] 7.3 Write failing tests for the reusable `AttributeValuesEditor` component: one field per active definition of the level in display order, TEXT limit 500, BOOLEAN, DATE `YYYY-MM-DD` (real dates only), OPTION select, NUMBER as a decimal string with the unit scale check (`2.5` accepted, `2.5555` gives `QUANTITY_SCALE_EXCEEDED` for scale 3), mandatory fields, server violations by key, read-only axis values, hidden when the level has no definition; implement it

## 8. Products: list and guided create (TDD)

- [x] 8.1 Write failing tests for `ProductsApi` (`list`, `get`, `create`, `update`, `retire`) and `VariantsApi.list/create/update`; implement them with the nested `ProductCreate` body
- [x] 8.2 Write failing component tests for the product list (two reference products, `q` search with a 300 ms pause and cancellation of the previous request using fake timers, status filter, loading, error with Retry, empty state by role, Load more); implement it with keys `products.*`
- [x] 8.3 Write failing tests for the product draft model and its checks with the library: V1 through `checkCatalogueInvariants` (`NO_DEFAULT_VARIANT`, `MULTIPLE_DEFAULT_VARIANTS`, `NO_BASE_PRESENTATION`), per-presentation V2, V3, V4 through `checkBaseQuantity`, `checkLabel`, `checkMinIncrement`; implement the pure `validateProductDraft(draft, unitsById)`
- [x] 8.4 Write failing component tests for the stepper (steps 1 to 6 of design D3): immutable-field notes, the base presentation fixed to `1` and its preview `1 UN`, extra presentations with live preview, optional tax step with the category default text, review with the V1 result, Create disabled until valid, exact request body with decimal strings, one request on a double click, server errors returned to the owning step with values kept; implement it
- [x] 8.5 Write the failing body test that fails if any quantity, factor or increment is a JSON number in any request built by the app (walk the recorded bodies of all service tests); make it pass

## 9. Product detail, variants and presentations with the preview (TDD)

- [x] 9.1 Write failing component tests for the product detail (reference product with one variant and two presentations, edit with `If-Match`, read-only code and base unit, retire confirmation, `VERSION_CONFLICT`, 404 message, the placeholder panel for barcodes and prices, no delete control); implement it
- [x] 9.2 Write failing component tests for add variant (axis attribute, base presentation required, `NO_BASE_PRESENTATION` shown, request body) and edit variant (`PATCH /v1/variants/{id}` with `If-Match`, read-only code and axis values, no control to unset the default); implement them
- [x] 9.3 Write failing component tests for the presentation form and its preview with the worked values of design D4: `PACK6` base `6` entered `3` gives `18.000000`; entered `2.5` gives `FIXED_QUANTITY_NOT_WHOLE`; `BOLSA500` base `0.500` with label 500 `G` passes and label 400 `G` gives `LABEL_MISMATCH`; base `0.0005` on `KG` gives `NOT_MULTIPLE_OF_RESOLUTION` with `CHOOSE_FINER_BASE_UNIT`; `0.0000005` gives `EXCEEDS_STORAGE_SCALE`; `VARIABLE` base `1` increment `0.050` entered `1.250` gives `1.250000` and `1.253` gives `NOT_MULTIPLE_OF_INCREMENT`; `VARIABLE` without increment gives `MIN_INCREMENT_REQUIRED`; implement the form
- [x] 9.4 Write failing tests for the server comparison of a saved presentation (`GET /v1/presentations/{id}/base-quantity?quantity=3`): equal values show nothing extra, a differing value shows the warning with both values, a failed call keeps the library result with a notice and Retry; implement it
- [x] 9.5 Write failing component tests for editing a saved presentation (read-only code, kind, base quantity, label, increment; editable name and flags and attributes with `If-Match`) and retiring it (`LAST_BASE_PRESENTATION` shown, row stays active); implement them

## 10. Tax assignment (TDD)

- [x] 10.1 Write failing tests for `TaxApi` (`listAssignments`, `assign`, `effective`) and `StoresApi.list` used for the country options; implement them
- [x] 10.2 Write failing component tests for the assign form (country from stores, loading and empty-stores cases, valid body with the ISO date-time built from the date, omitted start, category required, `TAX_CATEGORY_NOT_FOUND`, `COUNTRY_NOT_FOUND`, `TAX_PERIOD_OVERLAP`, `PRODUCT_RETIRED`, date validation of `2026-02-30`, busy button); implement it
- [x] 10.3 Write failing component tests for the list and the effective tax (list with current marker, `IVA` then `EXENTO` succession at `2026-08-31` and `2026-09-01` as the API answers, rate `0.190000` shown as `19%` by string handling, null rate dash, 404 `TAX_ASSIGNMENT_NOT_FOUND` message, role); implement them
- [x] 10.4 Write the pure `rateToPercent(text)` function tests first (`0.190000` to `19%`, `0.050000` to `5%`, `0.195000` to `19.5%`, `1.000000` to `100%`, invalid text to the raw text) and implement it with string manipulation only

## 11. Lists, search and paging shared behaviour (TDD)

- [x] 11.1 Write the failing source-scan test that every list page (units, categories, products, attributes) is built on the shared `ListController` of task 4.7 and none keeps its own debounce, cursor or filter-reset logic; make it pass

## 12. Playwright E2E specs (written against the real local backend)

- [x] 12.1 Write `web/e2e/support/seed.mjs`, `fake-issuer.mjs` and `teardown.mjs` of design D10 with tests of their safety checks (refuse non-local hosts, no secret printed); the seed loads the tenant state with `npm run consume:local`, the country profile with `npm run profile:load`, the units with `seed:units`; run the seed once and record the mode (`real` or `fake`) used
- [x] 12.2 Write the failing spec `web/e2e/main-flow.spec.ts`: sign in as catalogue manager, create unit `L` (if absent) and category `LACT`, create attribute definition `sabor` (OPTION), create product `E2E-LECHE` with base unit `UN`, default variant and base presentation `UNIDAD`, add presentation `PACK6` base `6`, preview entered `3` and see `18.000000`, see the server comparison agree, assign tax `IVA` for `CL` from `2026-01-01`, read the effective tax, retire the presentation `PACK6` and the product, and confirm the lists show them under status Retired
- [x] 12.3 Write `web/e2e/rules.spec.ts`: the visible errors for `NO_DEFAULT_VARIANT` in the stepper, `LABEL_MISMATCH` and `NOT_MULTIPLE_OF_RESOLUTION` before any request, a duplicate product code (`CODE_CONFLICT` returned to the right step), a stale version in a second browser context (`VERSION_CONFLICT` with Reload), and a reader token with no write control
- [x] 12.4 Write `web/e2e/a11y.spec.ts` running axe on sign-in, units, product list, product detail with the presentation dialog open, and attributes; fail on serious or critical violations
- [x] 12.5 Write `web/e2e/session.spec.ts`: expired access token leads to one refresh and the action succeeds, invalid refresh leads to sign-in with the message, sign-out and Back shows no data; and the first-administrator case (`tenant_admin` only) can list and create now that the master maps the role (and a `cashier` token shows the permission message)

## 13. Build and static artifact (TDD)

- [x] 13.1 Write the failing check `web/scripts/check-build.mjs` test: after `npm run build` the output folder has `index.html`, hashed JS and CSS, `config.json`, no source maps in production, no `localhost` URL in the bundles (the runtime config holds URLs), and the initial bundle is within the budget set in `angular.json` (working value 500 kB transferred, OQ-W5)
- [x] 13.2 Run `cd web && npm run build` and make the check pass; record sizes
- [x] 13.3 Serve the output with a static server (`npx http-server web/dist/web/browser -p 4202 -P http://localhost:4202?`) and confirm a deep link works with the SPA fallback; record the result
- [x] 13.4 Write `web/README.md`: scripts, ports, `config.json` keys, the CloudFront rules (no-cache on `config.json` and `index.html`, long cache on hashed assets, 403 and 404 to `/index.html` with 200) and the fact that no infrastructure is created here

## 14. Review and Update Existing Unit Tests (MANDATORY)

- [x] 14.1 Review all Vitest specs of this change: names state input and expected result, no dependence on order or on the real clock (fake timers), no real network, no hard-coded token or PIN
- [x] 14.2 Map every scenario of the capability specs of this change to at least one test (Vitest or Playwright) and write the mapping in the report of the next group; fix any scenario without a test
- [x] 14.3 Review the backend tests touched by `scripts/check-web-isolation` and the root scripts; confirm `npm run verify` is green

## 15. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 15.1 Start the local database and the backend (`npm run db:up && npm run db:migrate`); capture the pre-test baseline: row counts of every table of the unit, `databasechangelog` count, roles present
- [x] 15.2 Run `cd web && npm test` (Vitest, `check-i18n`, `check-core-drift`) and record passed, failed, skipped, and runtime
- [x] 15.3 Run the root `npm run verify` and record totals (Result in the report: red at `check-shared-drift` as on `main` for `eslint.config.mjs`, a cross-repository drift this change does not touch; unit and database suites run to the end and passed.)
- [x] 15.4 Verify the post-test state equals the baseline (the Vitest run does not touch the database); run `npm run db:reset` and re-seed if it differs
- [x] 15.5 Create `openspec/changes/pos-master-catalogue-web/reports/YYYY-MM-DD-step-15-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md` and the scenario mapping of 14.2
- [x] 15.6 Mark this group complete only after the tests pass and the report exists

## 16. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

This change adds no endpoint. The agent runs curl against every route the UI calls, to confirm the real contract before and after the E2E run.

- [x] 16.1 Start the database and the master harness, and create the tenant state, the CL profile and the units through the seed tooling; mint a manager token (fake issuer) and a reader token
- [x] 16.2 `curl` the units routes: `GET /v1/units` (with `status`, `limit`, `cursor`, `q`), `POST /v1/units` (201, 409 `CODE_CONFLICT`, 400 `DECIMAL_MUST_BE_STRING` when a number is sent), `PATCH` with and without `If-Match` (200, 428), stale (409), `POST .../retire`
- [x] 16.3 `curl` categories, attribute definitions and products (`POST /v1/products` with the nested variants and presentations: 201, 422 `NO_DEFAULT_VARIANT`, 422 `NO_BASE_PRESENTATION`), variants and presentations (`POST /v1/variants/{id}/presentations`: 422 `LABEL_MISMATCH`, `NOT_MULTIPLE_OF_RESOLUTION`, `EXCEEDS_STORAGE_SCALE`, `MIN_INCREMENT_REQUIRED`), `GET /v1/presentations/{id}/base-quantity?quantity=3` (`18.000000` for `PACK6`) and compare it with the library result
- [x] 16.4 `curl` tax: `POST /v1/products/{id}/tax-assignments` (201, 422 `TAX_CATEGORY_NOT_FOUND`, `TAX_PERIOD_OVERLAP`, `TAX_CATEGORY_REQUIRED`), `GET .../tax-assignments`, `GET .../tax?country=CL&at=` (200 and 404 `TAX_ASSIGNMENT_NOT_FOUND`) and `GET /v1/stores`
- [x] 16.5 `curl` the roles: reader token on a write (403), a `tenant_admin` token on a list (200 after task 3.0), a `cashier` token on a list (403) and record the body; record the CORS preflight headers for `GET`, `POST`, `PATCH` with `If-Match` from `Origin: http://localhost:4202`
- [x] 16.6 Check the error body shape `{ message, code, details? }`, the list envelope with `pagination.nextCursor`, and that no `DELETE` route answers other than 405
- [x] 16.7 Compare each real response with the TypeScript model of the UI; list every difference between `docs/api.md` (or `openapi`) and the live response and fix the model or report the backend gap
- [x] 16.8 Restore the database state and confirm the baseline of 15.1
- [x] 16.9 Record every command and response in `openspec/changes/pos-master-catalogue-web/reports/YYYY-MM-DD-step-16-curl-verification.md` (tokens and PINs masked)

## 17. E2E Testing with Playwright (MANDATORY - AGENT MUST EXECUTE)

- [x] 17.1 Start the database and the master through the harness of `pos-serverless-v3-alignment` group M (`npm run db:up && npm run db:migrate`, `npm run dev`), the fake issuer or the identity unit (design D10), and the console (`cd web && npm start -- --port 4202`); run the seed of 12.1
- [x] 17.2 Run `cd web && npx playwright test` (all specs of group 12) and fix failures; record pass and fail counts and the HTML report path
- [ ] 17.3 Execute the walk-through with the Playwright MCP tools (`browser_navigate`, `browser_snapshot`, `browser_type`, `browser_click`, `browser_wait_for`): sign in, create a unit, a category, an attribute definition, a product through the stepper, add a presentation and use the preview, assign a tax category, retire; take snapshots **BLOCKED**: the Playwright MCP tools are not available to the agent; the scripted specs of group 12 ran instead (see the step 17 report).
  Blocked: (2026-12-09) Playwright MCP tools unavailable to the builder. Scripted specs cover the flows (see final QA). Owner: a session that has the MCP tools; P23 (`pos-phase2-acceptance`) task group 12 runs the same flows if the tools exist in wave 6. Does not block Phase 2.
- [ ] 17.4 Test the error scenarios through MCP: wrong password, duplicate code, label mismatch, resolution error, missing default variant, stale version (second tab), a reader token, a 403 for a role without catalogue permission, network stopped and recovery with Retry **BLOCKED**: the Playwright MCP tools are not available to the agent; every scenario but the MCP reading is covered by scripted specs (see the step 17 report).
  Blocked: (2026-12-09) Playwright MCP tools unavailable to the builder. Scripted specs cover the flows (see final QA). Owner: a session that has the MCP tools; P23 (`pos-phase2-acceptance`) task group 12 runs the same flows if the tools exist in wave 6. Does not block Phase 2.
- [x] 17.5 Verify persistence: after each flow read the same rows with curl (`GET /v1/products/{id}` and the presentation base quantity) and compare them with the UI, including `baseQuantity` strings with 6 decimals
- [x] 17.6 Restore: run the teardown (`db:reset`), stop the fake issuer and servers, close browsers; confirm the baseline of 15.1
- [x] 17.7 Write `openspec/changes/pos-master-catalogue-web/reports/YYYY-MM-DD-step-17-e2e-verification.md` with the scenarios executed, the issuer mode used, results, screenshot path and the cleanup

## 18. Update Technical Documentation (MANDATORY)

- [x] 18.1 Update `CC_SUIT_MAESTRA/docs/dev-environment.md`: how to run the console (`cd web && npm start`), port 4202, `config.json`, the seed and the issuer modes, the E2E commands
- [x] 18.2 Update `CC_SUIT_MAESTRA/CLAUDE.md`: `web/` exists, the alias to `packages/domain`, the rule that the library is never edited for the UI, strings only for decimals, root `verify` includes `check:web-isolation`
- [x] 18.3 Update `docs/catalogue-rules.md` with a column or note "where the UI shows it" for V1 to V5 and V11
- [x] 18.4 Update `openapi/master.v1.yaml` or `docs` only where the curl group found a difference between the document and the live behaviour (No difference found by the curl group: no document changed.)
- [x] 18.5 Report to the specs workspace the backend gaps found (role mapping OQ-CW1 resolved by task 3.0, tax category and country listing OQ-CW2) and the open questions OQ-CW1 to OQ-CW6, OQ-W1 to OQ-W6 with the defaults used
- [x] 18.6 Run `openspec validate pos-master-catalogue-web --strict` and fix findings
