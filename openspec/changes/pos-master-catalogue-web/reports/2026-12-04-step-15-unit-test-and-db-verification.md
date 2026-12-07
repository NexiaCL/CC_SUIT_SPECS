# Step 15 Report - Unit Tests and Database Verification

- Date: 2026-12-04
- Change: pos-master-catalogue-web
- Agent: cc-frontend-agent (job 025, phase C), worktree `.factory-worktrees/025-pos-master-catalogue-web/CC_SUIT_MAESTRA`, branch `factory/025-pos-master-catalogue-web`

## Commands Executed

Environment: `export PATH=/Users/adrianlogane/.nvm/versions/node/v22.22.3/bin:$PATH MAESTRA_DB_PORT=55433 MAESTRA_PGBOUNCER_PORT=56433 COMPOSE_PROJECT_NAME=job025-maestra`
(Node v22.22.3; PostgreSQL 16 and PgBouncer from `compose.yaml` under the project `job025-maestra`).

- `npm run db:up && npm run db:migrate` (15.1), then a count of every table (script `/tmp/db-counts.sh`, `psql` through `docker compose exec db`).
- `npm run db:reset` and the same counts again, to start the run from the migrated state.
- `cd web && npm test` (15.2): `test:scripts`, `test:unit`, `check:i18n`, `check:core-drift`.
- `npm --prefix web run verify`: lint, tests, production build, `check:build`.
- Five more runs of `npm run test:unit` with Vitest `sequence.shuffle` (files and tests) switched on in `web/vitest.config.ts` for the run only (not committed).
- `npm run verify` in the repository root (15.3), see "Root verify".
- `node e2e/support/teardown.mjs` / `npm run db:reset` and the counts again (15.4).

## Unit Test Results

- `cd web && npm test`:
  - Node tests (`scripts/` and `e2e/support/`): 79 passed, 0 failed, 0 skipped.
  - Vitest: 61 files, 564 tests passed, 0 failed, 0 skipped.
  - `check:i18n`: "catalogues and templates are consistent" (also the source scans of `check-sources.mjs`, including the new list-page scan).
  - `check:core-drift`: exit 0.
  - Runtime: 16.4 s for `npm test` (Vitest itself 5.3 s).
- `npm --prefix web run verify`: exit 0. Production build initial bundle 349.32 kB raw, 95.02 kB estimated transfer; `check-build`: "ok, initial bundle 104.1 kB transferred (gzip)" against the 500 kB budget. Runtime 32 s.
- Order independence (task 14.1): three shuffled runs found one failure, `core/auth/auth.spec.ts` "keeps the access token and the refresh token in memory only" expected `localStorage.length` 0 but another test of the same file had written the locale. Fixed with `localStorage.clear()` in that describe's `beforeEach`. After the fix five shuffled runs: 61 files, 564 tests passed each time. The same test exists in `CC_SUIT_TENANT_ADMIN/web`; it was not touched there.
- Real clock (task 14.1): the two specs that waited 350 ms of real time for the 300 ms server-comparison pause (`presentation-form.component.spec.ts`, `presentation.dialog.spec.ts`) now move the clock with `vi.useFakeTimers()` and `advanceTimersByTimeAsync`. A filler test (`keeps the checkbox helper exercised`) was removed. No spec holds a token, a password or a PIN other than placeholders such as `access-1` and `pw-value`; no spec calls the real network (`provideApiTesting` and `vi.fn()` stubs only).
- Root `npm run verify` (15.3): see below.

### Root verify (15.3)

`npm run verify` chain: `check-node-major`, `typecheck`, `lint` (+ `lint:domain`), `check:secrets`, `check:changelog`, `check:web-isolation`, `check:vectors`, `check-shared-drift`, `test:unit`, `test:db`.

- **Red at `check-shared-drift`, as on `main` before this change** (phase A, task 0.2): `test-support/SHARED_MANIFEST.sha256 is stale for these files: eslint.config.mjs`. `eslint.config.mjs` (sha256 `e7321929…`) was changed on `main` by another change; `CC_SUIT_ADMIN` and `CC_SUIT_TENANT_ADMIN` still hold `0edbae7a…`. This change does not touch `eslint.config.mjs` or the manifest. Fixing it needs the same file in all three repositories and `--write` in each; I did not do it (build-common: a shared file is not edited in one repository only). **Open item for the orchestrator.**
- To prove the rest of the chain, I regenerated the manifest locally once (`bash scripts/check-shared-drift.sh --write`), ran `npm run verify` to the end, then restored the manifest from `main` (commit "chore: keep the shared manifest as on main"). Result with the regenerated manifest, runtime 7 min 41 s:
  - `check-secrets: ok`, `check-web-isolation: ok`, "conformance vectors compatible with the frozen baseline (package version 0.1.0)".
  - `test:unit`: 108 suites passed, 1 skipped (109); 1431 tests passed, 37 skipped, 0 failed. Includes `tests/scaffold/check-web-isolation.test.ts` and `tests/scaffold/claude-md.test.ts` (run after the CLAUDE.md edit of task 18.2).
  - `test:db` (against the Dockerized database): 65 suites, 767 tests passed, 0 failed.
- 14.3: the backend tests touched by the web scaffold are `scripts/check-web-isolation.mjs` with `tests/scaffold/check-web-isolation.test.ts` (7 tests: ignored by lint and Prettier, excluded from the package, every breach named in one run) and `src/auth/permissions.test.ts` (15 tests, `tenant_admin` mapping). They passed in the run above and were read for dependence on order, clock and network: none.

## Database State Verification

- Pre-test baseline (15.1; migrated database `cc_maestra`, nothing seeded; identical after `db:reset`; 37 tables):
  - Non-empty tables: `barcode_prefix_rule` 18, `databasechangelog` 35, `databasechangeloglock` 1, `unit_of_measure_template` 5. Every other table 0 rows.
  - Roles: `maestra_app, maestra_consumer, maestra_loader, maestra_migrator, maestra_retention, postgres`.
- Post-test validation (15.4), after `npm test`, `web verify` and the root `verify` with `test:db`: the full count listing is **identical** to the baseline (`diff` empty). The Vitest run does not touch the database; the `test:db` suites clean up after themselves.
- State restored: Yes (nothing to restore after the Vitest and `test:db` runs).
- Restoration actions: none needed for this step. The seeded E2E data of steps 16 and 17 was removed with `db:reset`, see the reports of those steps.

Full baseline listing (`table|rows`):

```
public.attribute_definition|0
public.audit_log|0
public.barcode|0
public.barcode_prefix_rule|18
public.barcode_scale_pattern|0
public.change_feed|0
public.cost_event|0
public.cost_record|0
public.country_profile|0
public.country_profile_load|0
public.customer_segment|0
public.databasechangelog|35
public.databasechangeloglock|1
public.presentation|0
public.price_entry|0
public.price_list|0
public.price_list_assignment|0
public.price_override|0
public.processed_event|0
public.product|0
public.product_category|0
public.product_tax_assignment|0
public.rejected_event|0
public.store_ref|0
public.supplier_ref|0
public.tax_category|0
public.tax_rate|0
public.tenant_barcode_setting|0
public.tenant_change_counter|0
public.tenant_cost_setting|0
public.tenant_feed_state|0
public.tenant_ref|0
public.terminal_sync_status|0
public.unit_of_measure|0
public.unit_of_measure_template|5
public.variant|0
public.variant_supplier|0
roles|maestra_app,maestra_consumer,maestra_loader,maestra_migrator,maestra_retention,postgres
```

## Mapping of every scenario to a test (task 14.2)

143 scenarios in the 7 capability specs, 143 rows below, no scenario without a test. A script read each row and checked that the file exists and that the quoted test name appears in it. The spec text was changed where the code is the decision (see "Spec updates").

Tests are Vitest (`src/app/...`), Node tests (`scripts/`, `e2e/support/`), root Jest (`../tests/...`) or Playwright (`e2e/...`). Paths are relative to `web/` (`src/app/` dropped).

### attribute-definitions-ui

| Scenario | Test (file, test name or start of it) |
| --- | --- |
| List | `features/attributes/attributes.page.spec.ts` "lists marca and sabor" |
| Create an option attribute | `features/attributes/attributes.page.spec.ts` "creates an OPTION attribute with exactly the keys"<br>`features/attributes/attribute-form.spec.ts` "holds exactly code, name, appliesTo" |
| Options only for option type | `features/attributes/attributes.page.spec.ts` "shows the options field only for OPTION"<br>`features/attributes/attribute-form.spec.ts` "requires at least one option for OPTION only" |
| Number with a unit | `features/attributes/attributes.page.spec.ts` "offers a unit select for NUMBER" |
| Edit | `features/attributes/attributes.page.spec.ts` "edits name, options and requirement with If-Match 2" |
| Retire | `features/attributes/attributes.page.spec.ts` "retires after a confirmation that says the definition stays" |
| Conflicts | `features/attributes/attributes.page.spec.ts` "shows CODE_CONFLICT on the code field"<br>`features/attributes/attributes.page.spec.ts` "shows VERSION_CONFLICT with Reload" |
| Fields by type | `features/attributes/attribute-values-editor.component.spec.ts` "renders one field per definition by type" |
| Mandatory | `features/attributes/attribute-values-editor.component.spec.ts` "marks mandatory fields" |
| Number as string | `features/attributes/attribute-values-editor.component.spec.ts` "keeps the values as text" |
| Server errors on the field | `features/attributes/attribute-values-editor.component.spec.ts` "shows the errors the parent passes" |
| Variation axis is immutable | `features/attributes/attributes.page.spec.ts` "keeps code, level, type and axis read-only" |
| No definitions | `features/attributes/attribute-values-editor.component.spec.ts` "renders nothing when the level has no definition" |

### catalogue-navigation

| Scenario | Test (file, test name or start of it) |
| --- | --- |
| Navigation entries | `shell/shell.page.spec.ts` "lists Units, Categories, Products and Attributes as links" |
| Deferred sections make no request | `shell/shell.page.spec.ts` "activating a disabled entry sends no request"<br>`shell/shell.page.spec.ts` "opens /barcodes and /prices on an explanation that makes no request" |
| No barcode or price client exists yet | `scripts/check-sources.test.mjs` "reports a service file whose name contains barcode or price" |
| Product placeholder | `features/products/product-detail.page.spec.ts` "shows the placeholder panel for barcodes and prices" |
| Deep link | `features/products/product-detail.page.spec.ts` "shows "not found" with a link to the list"<br>`features/products/products.routes.spec.ts` "shows the product detail and its tax page by id" |
| Title | `shell/shell.page.spec.ts` "sets a distinct page title per route" |
| Status filter | `catalogue/list-controller.spec.ts` "sends status RETIRED and ALL" |
| Text search | `features/products/products.page.spec.ts` "sends q after a 300 ms pause" |
| Paging | `catalogue/list-controller.spec.ts` "pages by cursor without duplicates" |

### catalogue-session

| Scenario | Test (file, test name or start of it) |
| --- | --- |
| Successful sign-in | `auth/sign-in.page.spec.ts` "navigates to the return URL after a successful sign-in"<br>`core/auth/auth.spec.ts` "keeps the access token and the refresh token in memory only"<br>`e2e/main-flow.spec.ts` "creates the catalogue rows" |
| Wrong credentials | `auth/sign-in.page.spec.ts` "shows one message for wrong credentials" |
| Suspended or inactive tenant | `auth/sign-in.page.spec.ts` "TENANT_SUSPENDED"<br>`auth/issuer.api.spec.ts` "TENANT_SUSPENDED" |
| Submit disabled while signing in | `auth/sign-in.page.spec.ts` "disables the button, marks it busy" |
| Required fields | `auth/sign-in.page.spec.ts` "shows field errors and sends no request" |
| Alias remembered, password never | `auth/sign-in.page.spec.ts` "prefills the remembered alias"<br>`auth/no-secret-leak.spec.ts` "keeps tokens and passwords out of console" |
| Refresh on 401 | `core/auth/auth.spec.ts` "refreshes once on 401"<br>`e2e/session.spec.ts` "an expired access token leads to one refresh" |
| Concurrent 401s | `core/auth/auth.spec.ts` "sends exactly one refresh for three concurrent 401s" |
| Refresh fails | `core/auth/auth.spec.ts` "clears the session and goes to sign-in with the return URL when the refresh fails"<br>`e2e/session.spec.ts` "a refresh token the issuer refuses" |
| Reload asks for sign-in | `core/auth/auth.spec.ts` "has no refresh token after a reload"<br>`core/auth/auth.spec.ts` "removes a refresh token that an older version left" |
| Token goes only to the configured APIs | `core/auth/auth.spec.ts` "adds no header to another origin" |
| Sign out | `e2e/session.spec.ts` "signing out and going Back shows no data"<br>`core/auth/auth.spec.ts` "clear() removes the token" |
| Deep link without session | `core/auth/auth.spec.ts` "redirects to sign-in with the return URL when there is no session" |
| Signed-in user opens sign-in | `auth/catalogue.guards.spec.ts` "lets a guest open sign-in and sends a signed-in user to /products" |
| Manager | `features/products/product-detail.page.spec.ts` "shows the write controls to a manager"<br>`features/units/units.page.spec.ts` "shows an explanation with Create unit to a manager" |
| Reader | `auth/catalogue-access.spec.ts` "lets a reader read but not write"<br>`shell/shell.page.spec.ts` "shows the read-only note to a reader only"<br>`e2e/rules.spec.ts` "a reader token sees no write control" |
| First administrator is mapped by the master | `features/units/units.page.spec.ts` "shows write controls to the first administrator"<br>`e2e/session.spec.ts` "the first administrator" |
| Token without a mapped role is refused | `features/units/units.page.spec.ts` "tells a token without a catalogue role"<br>`e2e/session.spec.ts` "a cashier token shows the permission message" |
| Server says no | `features/products/product-edit.dialog.spec.ts` "does not retry when the write answers 403 FORBIDDEN" |
| Console and URL | `auth/no-secret-leak.spec.ts` "keeps tokens and passwords out of console" |

### console-foundation

| Scenario | Test (file, test name or start of it) |
| --- | --- |
| Stack versions | `scripts/stack.test.mjs` "@angular/core is major 21"<br>`scripts/stack.test.mjs` "no NgModule exists" |
| Backend tooling is not disturbed | `../tests/scaffold/check-web-isolation.test.ts` "exits 0 when the backend tooling ignores web/" |
| Isolation check detects a breach | `../tests/scaffold/check-web-isolation.test.ts` "reports every breach by name in one run" |
| Not in the Lambda package | `../tests/scaffold/check-web-isolation.test.ts` "reports serverless package patterns that do not exclude web/" |
| Build output | `scripts/check-build.test.mjs` "reports a missing config.json" |
| Config loaded before the first route | `app.spec.ts` "renders no route until the config is loaded" |
| Missing or invalid config | `app.spec.ts` "shows a full-page error naming the file"<br>`core/config/config.spec.ts` "records a typed error for a missing file" |
| Insecure URL | `core/config/config.spec.ts` "refuses http for a host that is not localhost" |
| No URL literals in the sources | `scripts/check-sources.test.mjs` "reports a URL literal outside core/config" |
| SPA deep link | `e2e/support/serve.test.mjs` "a deep link falls back to index.html with 200" |
| Default locale | `core/i18n/i18n.spec.ts` "uses es-CL by default" |
| Catalogues have the same keys | `scripts/check-i18n.test.mjs` "reports a key present in one catalogue only" |
| Missing key in a template | `scripts/check-i18n.test.mjs` "reports a key used in a template but missing from the catalogues" |
| Literal text in a template | `scripts/check-i18n.test.mjs` "reports literal text in a template and in an attribute" |
| Fallback | `core/i18n/i18n.spec.ts` "falls back to the en catalogue" |
| Interpolation | `core/i18n/i18n.spec.ts` "interpolates named parameters" |
| Loading | `core/state/request-state.spec.ts` "is disabled and aria-busy while loading"<br>`features/units/units.page.spec.ts` "shows a loading indicator while the request is pending" |
| Visible error on a list | `features/units/units.page.spec.ts` "shows the failure with Retry that loads again" |
| Visible error on a form | `features/units/units.page.spec.ts` "shows the localised conflict on the code field"<br>`features/products/product-edit.dialog.spec.ts` "maps 422 IMMUTABLE_FIELD to its message" |
| Double submit | `features/products/product-create.page.spec.ts` "sends exactly one request on a double click"<br>`auth/sign-in.page.spec.ts` "disables the button, marks it busy" |
| Network failure | `catalogue/api-details.spec.ts` "treats status 0 as a network failure"<br>`core/errors/api-error.spec.ts` "maps status 0 to a network failure" |
| Error text comes from the code | `core/errors/api-error.spec.ts` "uses the text of a known code" |
| Unknown code | `catalogue/error-catalogue.spec.ts` "has a generic text for every status class" |
| Confirm close | `features/products/product-detail.page.spec.ts` "names the product and offers Cancel and Retire"<br>`features/units/units.page.spec.ts` "confirms the retire naming the unit" |
| Cancel sends nothing | `features/products/product-detail.page.spec.ts` "sends no request when the dialog is cancelled" |
| Version conflict | `features/units/units.page.spec.ts` "offers Reload on a stale version"<br>`e2e/rules.spec.ts` "a stale version from a second browser context" |
| Labels and errors | `auth/sign-in.page.spec.ts` "binds every label to its input"<br>`auth/sign-in.page.spec.ts` "shows field errors and sends no request" |
| Keyboard | `e2e/a11y.spec.ts` "a dialog takes the focus, keeps it inside"<br>`e2e/a11y.spec.ts` "Tab reaches the create control" |
| Page title and skip link | `app.spec.ts` "has the skip link as the first focusable element"<br>`shell/shell.page.spec.ts` "sets a distinct page title per route" |
| Automated accessibility pass | `e2e/a11y.spec.ts` "product detail with the presentation dialog open" |
| Reduced motion | `e2e/a11y.spec.ts` "with reduced motion requested" |

### products-variants-presentations-ui

| Scenario | Test (file, test name or start of it) |
| --- | --- |
| List | `features/products/products.page.spec.ts` "lists the two reference products in code order" |
| Search and filter | `features/products/products.page.spec.ts` "sends q after a 300 ms pause" |
| Loading, error, empty | `features/products/products.page.spec.ts` "shows a loading indicator, an error with Retry, and an empty state by role" |
| Valid product | `features/products/product-draft.spec.ts` "is valid for the reference product"<br>`e2e/main-flow.spec.ts` "creates the catalogue rows" |
| Base presentation quantity is fixed to 1 | `features/products/product-create.page.spec.ts` "fixes the base presentation to quantity 1" |
| No default variant | `features/products/product-create.page.spec.ts` "shows NO_DEFAULT_VARIANT in the review"<br>`e2e/rules.spec.ts` "NO_DEFAULT_VARIANT is shown in the review" |
| Two default variants | `features/products/product-create.page.spec.ts` "shows MULTIPLE_DEFAULT_VARIANTS when two variants are marked default" |
| Immutable fields said before creating | `features/products/product-create.page.spec.ts` "says that the product code and the base unit cannot change" |
| Server rejection on the right step | `features/products/product-create.page.spec.ts` "returns to the product step on a 409 CODE_CONFLICT"<br>`e2e/rules.spec.ts` "a duplicate product code returns to the product step" |
| Decimal strings only | `testing/request-bodies.spec.ts` "every service call that sends a body sends decimals as strings"<br>`testing/decimal-bodies.spec.ts` "reports the path of a number" |
| Double click | `features/products/product-create.page.spec.ts` "sends exactly one request on a double click" |
| Detail | `features/products/product-detail.page.spec.ts` "reads the product once and shows its data" |
| Edit | `features/products/product-detail.page.spec.ts` "sends the new name with If-Match 3 and shows rowVersion 4"<br>`features/products/product-edit.dialog.spec.ts` "sends only the new name with the version the user saw" |
| Immutable fields are read-only | `features/products/product-edit.dialog.spec.ts` "shows the code and the base unit as read-only text"<br>`features/products/product-edit.dialog.spec.ts` "maps 422 IMMUTABLE_FIELD to its message" |
| Retire | `features/products/product-detail.page.spec.ts` "says the row stays and nothing is deleted" |
| Stale version | `features/products/product-edit.dialog.spec.ts` "on VERSION_CONFLICT keeps the typed text and offers Reload"<br>`features/products/product-detail.page.spec.ts` "on a stale version offers Reload" |
| No delete | `features/products/product-detail.page.spec.ts` "offers no delete control"<br>`scripts/check-sources.test.mjs` "reports a DELETE request" |
| Add a variant | `features/products/variant-add.dialog.spec.ts` "sends the variant with axis attribute sabor = light" |
| Variant without a base presentation | `features/products/variant-add.dialog.spec.ts` "shows NO_BASE_PRESENTATION and disables Add" |
| Edit a variant | `features/products/variant-edit.dialog.spec.ts` "renames the variant with the version the user saw"<br>`features/products/variant-edit.dialog.spec.ts` "shows the code and the axis value as read-only text" |
| Default variant cannot be unset by the UI | `features/products/variant-edit.dialog.spec.ts` "offers no control to unset the default variant" |
| Fixed pack | `features/products/presentation-add.dialog.spec.ts` "adds PACK6 with base quantity 6 as a string"<br>`e2e/main-flow.spec.ts` "creates the catalogue rows" |
| Fixed needs a whole count | `features/products/presentation-form.component.spec.ts` "entered 2.5 shows the message of FIXED_QUANTITY_NOT_WHOLE" |
| Label matches base quantity | `features/products/presentation-form.component.spec.ts` "on KG, BOLSA500 base 0.500 with the label 500 G passes V3"<br>`e2e/rules.spec.ts` "LABEL_MISMATCH and NOT_MULTIPLE_OF_RESOLUTION are shown before any request" |
| Resolution of the base unit | `features/products/presentation-form.component.spec.ts` "on KG, base 0.0005 shows NOT_MULTIPLE_OF_RESOLUTION" |
| Variable quantity | `features/products/presentation-form.component.spec.ts` "a VARIABLE presentation, base 1, increment 0.050" |
| Variable needs an increment | `features/products/presentation-form.component.spec.ts` "a VARIABLE presentation without an increment shows MIN_INCREMENT_REQUIRED" |
| Increment on the resolution | `features/products/presentation-form.component.spec.ts` "shows MIN_INCREMENT_NOT_MULTIPLE_OF_RESOLUTION" |
| Library results equal the shared vectors | `shared/domain/domain-library.spec.ts` "runs every conformance vector" |
| Server comparison for a saved presentation | `features/products/presentation-form.component.spec.ts` "shows a visible warning with both values when the server differs"<br>`e2e/main-flow.spec.ts` "creates the catalogue rows" |
| Server comparison fails | `features/products/presentation-form.component.spec.ts` "keeps the library result with a notice and offers Retry" |
| No floating point | `scripts/check-sources.test.mjs` "reports parseFloat, Number( and unary +" |
| Library imported by alias | `scripts/check-sources.test.mjs` "accepts the library through its alias" |
| Immutable presentation fields | `features/products/presentation.dialog.spec.ts` "shows code, kind, base quantity, label and increment read-only" |
| Retire a presentation | `features/products/product-detail.page.spec.ts` "shows LAST_BASE_PRESENTATION in the dialog and keeps the row active" |
| Role | `features/products/product-detail.page.spec.ts` "shows no create, edit or retire control to a reader"<br>`features/products/presentation.dialog.spec.ts` "gives a reader the preview and no Save button" |

### tax-assignment-ui

| Scenario | Test (file, test name or start of it) |
| --- | --- |
| Country options from the tenant's stores | `features/tax/tax-assign-form.component.spec.ts` "fills the country select with the distinct countries" |
| Valid assignment | `features/tax/tax-assign-form.component.spec.ts` "sends the exact body with the ISO date-time"<br>`e2e/main-flow.spec.ts` "creates the catalogue rows" |
| Start omitted | `features/tax/tax-assign-form.component.spec.ts` "says that an empty start means now" |
| Category is required after creation | `features/tax/tax-assign-form.component.spec.ts` "requires the category and sends nothing when it is empty" |
| Category default at product creation | `features/products/product-create.page.spec.ts` "uses the category default tax category text" |
| Unknown category or country | `features/tax/tax-assign-form.component.spec.ts` "TAX_CATEGORY_NOT_FOUND" |
| Overlap | `features/tax/tax-assign-form.component.spec.ts` "TAX_PERIOD_OVERLAP" |
| Retired product | `features/tax/tax-assign-form.component.spec.ts` "tells the host the product is retired on PRODUCT_RETIRED"<br>`features/products/product-tax.page.spec.ts` "reads the product again when the server says it is retired" |
| Date validation | `features/tax/tax-assign-form.component.spec.ts` "refuses 2026-02-30" |
| Busy button | `features/tax/tax-assign-form.component.spec.ts` "disables Assign while the request is in flight" |
| List | `features/tax/tax-assignments-list.component.spec.ts` "lists the assignments with a caption" |
| Effective tax | `features/tax/effective-tax.component.spec.ts` "asks for CL at midnight UTC"<br>`e2e/main-flow.spec.ts` "creates the catalogue rows" |
| Rate shown without floating point | `features/tax/tax-rate.spec.ts`<br>`features/tax/effective-tax.component.spec.ts` "rate as 19% by string handling" |
| Succession of assignments | `features/tax/effective-tax.component.spec.ts` "answers IVA at 2026-08-31 and EXENTO at 2026-09-01" |
| No tax at the instant | `features/tax/effective-tax.component.spec.ts` "says that no tax category applies on 404" |
| Role | `features/tax/tax-assign-form.component.spec.ts` "renders nothing for a reader"<br>`features/products/product-tax.page.spec.ts` "hides the assign form from a reader" |

### units-and-categories-ui

| Scenario | Test (file, test name or start of it) |
| --- | --- |
| Reference units | `features/units/units.page.spec.ts` "shows the reference units in a table with a caption" |
| Loading, error, empty | `features/units/units.page.spec.ts` "shows the failure with Retry that loads again"<br>`features/categories/categories.page.spec.ts` "shows a loading indicator, then an error with Retry" |
| Retired units | `features/units/units.page.spec.ts` "lists only retired units" |
| Valid create | `features/units/units.page.spec.ts` "sends the valid body with the factor as a string" |
| Client validation | `features/units/unit-form.spec.ts` "accepts the reference unit values of the spec"<br>`features/units/unit-form.spec.ts` |
| Immutable warning | `features/units/units.page.spec.ts` "says that code, dimension, factor and scale cannot change" |
| Code conflict | `features/units/units.page.spec.ts` "shows the localised conflict on the code field" |
| Busy button | `features/units/units.page.spec.ts` "disables the button while the request is in flight" |
| Rename | `features/units/units.page.spec.ts` "renames with If-Match through the version the user saw" |
| Immutable fields are read-only | `features/units/units.page.spec.ts` "opens the edit dialog with code, dimension, factor and scale read-only" |
| Retire with confirmation | `features/units/units.page.spec.ts` "confirms the retire naming the unit" |
| Stale version | `features/units/units.page.spec.ts` "offers Reload on a stale version" |
| Tree | `features/categories/categories.page.spec.ts` "shows ALIM at the top" |
| Create with parent and default tax category | `features/categories/categories.page.spec.ts` "creates YOG under LACT" |
| Move | `features/categories/categories.page.spec.ts` "moves QUES under ALIM" |
| Cycle in the data | `features/categories/category-tree.spec.ts` "does not loop on a cycle" |
| Retire a category | `features/categories/categories.page.spec.ts` "retires after a confirmation that says it stays" |
| Code is immutable | `features/categories/categories.page.spec.ts` "shows a code conflict on the code field" |

### Gaps the mapping found and the tests added

- Stack versions: `scripts/stack.test.mjs` (Angular 21, Tailwind 4, Vitest builder, no NgModule, own lockfile).
- Keyboard: `e2e/a11y.spec.ts` (dialog focus in, stays inside, Escape closes, focus back to the opener; Tab reaches the create control with a visible focus ring).
- Reduced motion: `e2e/a11y.spec.ts` (computed transition and animation are none).
- Server says no (403 on a write): `product-edit.dialog.spec.ts` "does not retry when the write answers 403 FORBIDDEN".
- Confirm close and Cancel sends nothing: two tests in `product-detail.page.spec.ts`.
- Task 11.1 had no test: `scripts/check-sources.mjs` now fails when a list page is not built on `ListController` or keeps its own debounce, timer or cursor (3 tests in `check-sources.test.mjs`).

### Spec updates made (AGENTS.md section 7)

- `specs/catalogue-session/spec.md` and `design.md` (W4): both tokens are kept in memory only (security review L-2; `core/` is byte-identical to the tenant console). The scenario "Reload keeps the session" became "Reload asks for sign-in", and "Sign out" no longer names `sessionStorage`.
- `specs/products-variants-presentations-ui/spec.md`, scenario "Detail": `GET /v1/products/{id}` returns the variants and their presentations, so the page makes that one read (no second `GET .../variants`).

## Outcome
- Step 15 status: PASS for the web suite, the database state and everything in the root chain except `check-shared-drift`, which is red on `main` for a reason outside this change.
- Blocking issues: none for this change. The `eslint.config.mjs` manifest drift needs a decision across the three repositories.
