# Design: Product master catalogue console (Angular)

Target repo: `../CC_SUIT_MAESTRA` (agent `cc-maestra-agent`), folder `web/`. Sources:
`factory/jobs/003-pos-platform-discovery/answers.md` (decisions round 6 binding), `CC_SUIT_MAESTRA/openapi/master.v1.yaml`,
`src/http/catalogue/routes.ts`, `schemas.ts`, `request.ts`, `src/auth/permissions.ts`, `docs/catalogue-rules.md`,
`packages/domain/README.md` and `src/*` (inspected 2026-12-03), `openspec/changes/pos-master-catalog-core`
(design D12 rules V1 to V5, V11), `factory/config.yaml` `uxRules`, `ai-specs/agents/cc-frontend-agent.md`.

## Context

The catalogue API is complete. Rules that make it safe (immutable base unit, base quantity at scale 6 and a whole
multiple of the unit resolution, label equals base quantity, increment multiples, one default variant with a base
presentation of quantity 1) are enforced in three places: the pure library, the service and the database. A UI
that hides these rules produces a stream of 422 errors; a UI that shows them before the request teaches the user
the model. The library is pure TypeScript with no IO, so the browser can run the **same** function as the master.

## Goals / Non-Goals

**Goals**: a catalogue manager builds units, categories and products with variants and presentations without curl; the
base quantity is previewed with the library and checked against the server's answer; barcodes and prices have a
place in the navigation without a request.

**Non-Goals**: see the proposal.

## API map (real routes, `openapi/master.v1.yaml`, 2026-12-03)

Responses are `{ data, message }`; lists are `{ data: [...], pagination: { limit, nextCursor }, message }`. Updates and
retires need the header `If-Match: <rowVersion>` (428 `PRECONDITION_REQUIRED` when absent, 409
`VERSION_CONFLICT` when stale). Decimals are strings (a JSON number answers 400 `DECIMAL_MUST_BE_STRING`). Lists
take `status` (`ACTIVE`, `RETIRED`, `ALL`), `limit`, `cursor` and `q`. There is no DELETE: retire is a tombstone.

| Area | Calls |
|---|---|
| Units | `GET/POST /v1/units`, `GET/PATCH /v1/units/{id}`, `POST /v1/units/{id}/retire` |
| Categories | `GET/POST /v1/categories`, `GET/PATCH /v1/categories/{id}`, `POST /v1/categories/{id}/retire` |
| Products | `GET/POST /v1/products`, `GET/PATCH /v1/products/{id}`, `POST /v1/products/{id}/retire` |
| Variants | `GET/POST /v1/products/{id}/variants`, `PATCH /v1/variants/{id}` |
| Presentations | `POST /v1/variants/{id}/presentations`, `GET/PATCH /v1/presentations/{id}`, `POST /v1/presentations/{id}/retire`, `GET /v1/presentations/{id}/base-quantity?quantity=` |
| Tax | `GET/POST /v1/products/{id}/tax-assignments`, `GET /v1/products/{id}/tax?country=&at=` |
| Attributes | `GET/POST /v1/attribute-definitions`, `PATCH /v1/attribute-definitions/{id}`, `POST /v1/attribute-definitions/{id}/retire` |
| Stores (read only, for the country list) | `GET /v1/stores`, `GET /v1/stores/{storeId}` |

Not in the API today (gaps, reported and not patched):

- **OQ-CW1, resolved in this change (decision 2026-12-04).** `src/auth/permissions.ts` granted `catalogue:read` and
  `catalogue:write` to the working roles `tenant-owner`, `catalogue-manager`, `catalogue-reader`. The K2 token of the
  first administrator carries `tenant_admin` (`POST /auth/invitations/accept`), so a real first administrator got 403
  on every catalogue route. Resolution: the master maps `tenant_admin` to `catalogue:read` and `catalogue:write`
  **only** (least privilege: no barcode, price, cost, audit or feed permission, which stay with their own roles).
  This is the one backend edit of this change, limited to `src/auth/permissions.ts` and its test, written first
  (task 3.0). The console treats `tenant_admin` like `catalogue-manager` for showing write controls. The 403 message of the
  session capability stays for any token that has none of the mapped roles. The long-term role model remains OQ-K1-3.
- **No tax category or country listing.** The tax form takes the country from the tenant's stores (`GET /v1/stores`
  returns each store's `country_code`) and the tax category as a code typed by the user, with the server's
  `TAX_CATEGORY_NOT_FOUND` and `COUNTRY_NOT_FOUND` shown (OQ-CW2). The category default (`defaultTaxCategoryCode`)
  is offered when set.
- **No unit list filter by dimension.** The unit pickers filter the loaded list in the browser.
- **No count endpoint.** Lists show what was loaded and a Load more button.

## Decisions

### D1. Feature layout and routes

`web/src/app/`: `core/`, `shared/ui/`, lazy features `auth/`, `units/`, `categories/`, `products/`, `attributes/`,
`later/`. Routes: `/sign-in`, `/units`, `/categories`, `/products`, `/products/new`, `/products/:id`,
`/products/:id/tax`, `/attributes`, `/barcodes` and `/prices` (placeholders). One API service per resource
(`UnitsApi`, `CategoriesApi`, `ProductsApi`, `VariantsApi`, `PresentationsApi`, `TaxApi`, `AttributesApi`, `StoresApi`),
URLs from `ConfigService`. Pages hold no `HttpClient`.

### D2. Using the domain library in the browser

The preview calls `toBaseQuantity`, `checkBaseQuantity`, `checkLabel`, `checkMinIncrement` and `checkCatalogueInvariants` of
`@cc-suit/pos-domain` (`CC_SUIT_MAESTRA/packages/domain`, `main: src/index.ts`, no IO, ES2020, no dependencies).
Options compared:

| Option | For | Against |
|---|---|---|
| Import the package source through a TypeScript path `@cc-suit/pos-domain` to `../packages/domain/src/index.ts` (chosen) | One implementation, no copy, no drift; the package is already pure and runs on terminals | The Angular build compiles files outside `web/`; the domain tsconfig is stricter (CommonJS, `exactOptionalPropertyTypes`) |
| Copy the sources into `web/` | Simple build | Drift between two copies of money-relevant arithmetic |
| Publish the package to a registry | Clean dependency | No registry exists (OQ-C1 of the core change) |
| Call only the server for every preview | No browser dependency | A network call per keystroke, no offline form checking |

Rules: the path alias is set in `web/tsconfig.json` and the Vitest config; the Angular build must not need any
edit of `packages/domain`; a test asserts that `web/src` imports the library only through the alias (never a relative
path into `packages`); a test runs the library's **conformance vectors**
(`packages/domain/conformance/unit-conversion.v1.json`, through `runVectors`) inside the Vitest run of the app, so the
browser build of the library proves the same results as the master; `npm run lint:domain` stays green (no change to the
package). Decimals are strings end to end in the UI models (`type DecimalText = string`); the code never converts a
quantity to `number`, and a lint rule in `web/` forbids `parseFloat`, `Number(` and unary `+` on fields named
`*quantity*`, `*factor*`, `*increment*` (a test over the sources).

The preview is a convenience. The server stays the authority: after the save the app shows the server's stored
`baseQuantity` and, for a saved presentation, calls `GET /v1/presentations/{id}/base-quantity?quantity=` and
**compares** it with the library result; a difference shows a visible warning "preview and server differ" with both
values (it should never happen; it is the alarm for a library version skew).

### D3. The guided product create

`ProductCreate` carries the product, its variants and their presentations in one request, because V1 needs a default
variant with a base presentation of quantity exactly 1 inside one transaction. The create page is a stepper:
1. Product: code (immutable, says so), name, description, category (tree select), base unit (immutable, says so),
   stocked flag, attributes (D8).
2. Default variant: code, name, attributes (axis values immutable after creation, says so).
3. Base presentation: code, name, `FIXED`, base quantity `1` (fixed in the UI, V1) and its preview "1 {unit}".
4. Extra presentations (optional): code, name, kind `FIXED` or `VARIABLE`, base quantity, label (unit and quantity),
   minimum increment for `VARIABLE`, can sell, can buy, can count, default sale; each row has a live preview.
5. Tax (optional): country (from the stores) and an optional tax category; an empty category uses the default of the chosen category, which applies only here (`src/catalogue/tax.ts`), and the product body then carries `taxAssignments`.
6. Review: a summary with every field, the library check of V1 (`checkCatalogueInvariants`) and every presentation
   check; Create is enabled only when the library says the whole product is valid. The server may still answer 409
   `CODE_CONFLICT` or 422 with a rule code, which are shown on the step they belong to.

Add-variant and add-presentation on an existing product use small dialogs with the same preview. A variant created
later must also carry its base presentation (`VariantCreate.presentations`).

### D4. Presentation form and the preview

Inputs: kind (`FIXED`, `VARIABLE`), base quantity, label unit and quantity (optional), minimum increment (shown for
`VARIABLE`, required), flags. Live checks, in this order, each with its own message from the code:

- V2 `checkBaseQuantity(baseQuantity, baseUnit)`: positive, at most 6 fractional digits (`EXCEEDS_STORAGE_SCALE`), a whole
  multiple of the unit resolution (`NOT_MULTIPLE_OF_RESOLUTION`, hint `CHOOSE_FINER_BASE_UNIT`).
- V3 `checkLabel(label, baseQuantity, baseUnit)` (`LABEL_MISMATCH`) when the label unit has the base unit's dimension.
- V4 `checkMinIncrement` (`MIN_INCREMENT_NOT_MULTIPLE_OF_RESOLUTION`, `MIN_INCREMENT_REQUIRED` for `VARIABLE`).
- Preview: "enter a quantity" field (default `1`); the result of `toBaseQuantity(presentation, baseUnit, entered)` as
  `entered x baseQuantity = result {unit code}` or the library error code translated (`FIXED_QUANTITY_NOT_WHOLE`,
  `NOT_MULTIPLE_OF_INCREMENT`, `QUANTITY_NOT_POSITIVE`).

Worked values used by tests (recomputed): base unit `UN` (COUNT, scale 0): presentation `PACK6` FIXED base 6, entered
`3` gives `18.000000`, entered `2.5` gives `FIXED_QUANTITY_NOT_WHOLE`. Base unit `KG` (MASS, factor 1000 to the reference
`G`, scale 3): `BOLSA500` FIXED base `0.500` with label 500 `G` passes V3 (500 x 1 = 0.5 x 1000), label 400 `G` gives
`LABEL_MISMATCH`; base `0.0005` gives `NOT_MULTIPLE_OF_RESOLUTION` with hint `CHOOSE_FINER_BASE_UNIT`; base `0.0000005`
gives `EXCEEDS_STORAGE_SCALE`; a `VARIABLE` presentation with base `1`, increment `0.050`: entered `1.250` gives
`1.250000`, entered `1.253` gives `NOT_MULTIPLE_OF_INCREMENT`. The immutable fields after creation are shown read-only:
`baseQuantity`, `label`, `quantityKind`, `minIncrement`, `code` (V5, `IMMUTABLE_FIELD`).

### D5. Concurrency, retire and the tombstone

Each resource model keeps `rowVersion`. PATCH and retire send `If-Match: <rowVersion>`; a stale version (409
`VERSION_CONFLICT`) offers Reload. A missing header cannot happen from the UI; the 428 `PRECONDITION_REQUIRED` is
still mapped to a message. Retire asks for confirmation naming the object and explaining that it is a tombstone (the
row stays, nothing is deleted, the code stays reserved, history is kept). `LAST_BASE_PRESENTATION` on retiring the
last base presentation is shown with its meaning. There is no delete control anywhere.

### D6. Categories tree

The categories list (`status=ACTIVE` by default) is flat with `parentId`; the UI builds the tree client-side (a pure
function with a test, including a cycle guard that shows an error row instead of looping) and renders it as a nested
list with `role="tree"` semantics (keyboard: arrows, Enter). Move is a PATCH of `parentId`; the server's cycle error
is mapped. The default tax category of a category is a code field.

### D7. Tax assignment

For an existing product, the user adds an assignment `{countryCode, taxCategoryCode, validFrom?}`: country from the tenant's stores (distinct `country_code`), the category code typed and required (the category default applies only at product creation, D3), and the start date sent as an ISO date-time (midnight UTC of the chosen day; omitted means now). A newer assignment closes the open one; one that starts at or before an existing active assignment of the country is refused with `TAX_PERIOD_OVERLAP`. The list shows assignments with their dates; "effective tax" calls
`GET /v1/products/{id}/tax?country=&at=` for a chosen date and shows `taxCategoryCode`, `kind`
(`TAXABLE`, `ZERO_RATE`, `EXEMPT`, `SPECIFIC`) and `rate` (string with 6 decimals, shown as a percentage by string
manipulation, not by floating point). `TAX_CATEGORY_NOT_FOUND`, `COUNTRY_NOT_FOUND` and the no-default case are shown.

### D8. Attributes

Definitions (`appliesTo` `PRODUCT`, `VARIANT`, `PRESENTATION`; `dataType` `TEXT`, `NUMBER`, `BOOLEAN`, `DATE`, `OPTION`;
requirement; variation axis; POS visible; display order) are created and edited in one page. After creation code,
`appliesTo`, `dataType`, unit and axis are read-only (V5). The **values editor** renders one field per active
definition of the level, in display order: text (max 500), number (string, scale from the unit), boolean, date
(`YYYY-MM-DD`), option (select). Mandatory definitions are required in the UI; `ATTRIBUTE_REQUIRED`,
`ATTRIBUTE_UNKNOWN`, `ATTRIBUTE_TYPE_MISMATCH` and `QUANTITY_SCALE_EXCEEDED` from the server are shown on the field by key.
A NUMBER value is always sent as a string.

### D9. Deferred sections

`/barcodes` and `/prices` are navigation entries marked "coming later", with `aria-disabled`, not links, and a route
that shows an explanatory page. No request is made from them and no model for their APIs exists (a test fails if a
service file named `*barcode*` or `*price*` appears before their changes are applied). The product detail has a
placeholder panel "barcodes and prices" with the same text.

## Decisions common to the three consoles

These decisions are the same in `pos-tenant-admin-console-web`, `pos-admin-console-web` and
`pos-master-catalogue-web`. Each design states them in full so that a change can be applied alone.

### W1. Location: a `web/` folder inside the unit repository

The Angular app lives in `CC_SUIT_MAESTRA/web/` with its own `package.json`, lockfile, `node_modules`, tests and
build output. Reasons:

- **One owner and one agent per unit.** The factory manifest assigns one agent to the repo
  (`cc-maestra-agent`). The screen and the endpoint it calls change in one branch and one review, and the
  OpenSpec change names one target repo.
- **Contract next to code.** The backend `docs/api.md`, route table and `serverless.yml` are in the same
  checkout, so a route change and its screen cannot drift between repositories.
- **Separate toolchain.** `web/` has its own Angular, TypeScript and Node tooling. The backend `package.json`
  stays free of Angular dependencies and the Lambda artifact never contains the console.
- **Static artifact.** `ng build` writes static files to `web/dist/web/browser/`. They are uploaded to S3 and
  served by CloudFront later; the Lambda package does not include `web/` (tested in `pos-serverless-v3-alignment`).

Alternatives considered and rejected: a **separate repository per console** (four repos are fixed by the user
on 2026-12-01 and a fifth, sixth and seventh would multiply review and release work), a **sibling folder
`apps/`** (the user asked for `web/`), and **one console for all units** (units have different owners, tokens,
roles and release rhythm; a shared shell is deferred, OQ-W2).

What `web/` must not disturb in the backend (checked by `scripts/check-web-isolation.mjs`, run by
`npm run verify`): the backend `lint` script lints named folders (`src scripts tests test-support`) and not `.`
(the shared `eslint.config.mjs` is byte-identical across repos and is not edited), `.prettierignore` lists
`web`, jest and `tsc` roots do not include `web` (they already name `src`, `tests`, `test-support`),
`.gitignore` ignores `web/node_modules`, `web/dist`, `web/.angular`, `web/playwright-report`,
`web/test-results`, and `serverless.yml` package patterns exclude `web/**` once `pos-serverless-v3-alignment`
is applied.

### W2. Stack

Angular 21 (same major as `03-frontEnd`, decisions round 6), standalone components only, `inject()`, signals
for component and service state, `provideRouter` with lazy `loadComponent` and `loadChildren` per feature,
`provideHttpClient(withInterceptors([...]))`. Tailwind CSS v4 through `@tailwindcss/postcss`. Unit and component
tests with Vitest (the Angular 21 default runner) and `TestBed`; HTTP through `HttpTestingController`. E2E with
Playwright (`@playwright/test`) against the local backend. TypeScript `strict`, no `any` in new code. No
second UI library (`factory/config.yaml` `uxRules`): the set of small presentational components in
`web/src/app/shared/ui/` (button, field, table, dialog, badge, toast) is built with Tailwind utilities. The
`cc-frontend` app (`03-frontEnd`) is the style reference for tokens; this repo has no established library yet, so
none is added (OQ-W3).

The legacy `docs/frontend-standards.md` describes single-spa micro-frontends on Angular 16 with SCSS and "no
Tailwind in web". It describes the old suite and does not apply to these apps. Decisions round 6 are binding.
Updating that document is out of scope and is an open question (OQ-W4).

### W3. Static build and runtime configuration

The build is environment-free. At start the app loads `/config.json` (served next to `index.html`, never cached:
`Cache-Control: no-cache`) before the first route renders, with `provideAppInitializer`. Keys:
`issuerBaseUrl` (CC_SUIT_ADMIN, sign-in and refresh), `apiBaseUrl` (CC_SUIT_MAESTRA), `defaultLocale` (`es-CL`).
Rules, each tested: a missing or invalid file shows a full-page error with a retry and the file name, never a
blank page; URLs end without a slash and use `https` unless the host is `localhost`; **no URL literal appears in
`web/src/app/**` outside the config loader and tests** (a test greps the sources); the dev default
`web/public/config.json` points at the local backend ports. A deployment replaces only `config.json`.
CloudFront needs an error response that maps 403 and 404 to `/index.html` with status 200 for deep links;
this is noted in `web/README.md` and no infrastructure is written here.

### W4. Authentication with the K2 tokens

The consoles sign in against the platform identity unit (`CC_SUIT_ADMIN`, contract K2, `docs/contracts.md` of
that repo). Sign-in is `POST {issuerBaseUrl}/auth/token` with `{ tenant_alias, email, password }` (tenant users; the product master is tenant data). The master verifies the K2 token (audience `cc-suite`) and maps its `roles` to the working permissions `catalogue:read` and `catalogue:write` (`src/auth/permissions.ts`, OQ-K1-3). Tokens are RS256 JWTs with 900 s lifetime (`ACCESS_TOKEN_TTL_SECONDS`).

- The **access token and the refresh token are kept in memory** (`TokenStore`), never in `localStorage` or
  `sessionStorage` (security review L-2 of the tenant console; OQ-W6 resolved as memory only, because `core/` is
  byte-identical to the tenant console). A page reload therefore asks for sign-in again. The refresh call is
  `POST {issuerBaseUrl}/auth/refresh` (rotating) and runs only after a 401.
- An interceptor adds `Authorization: Bearer` to calls to the configured API origins only, never to another
  origin. On 401 it makes one refresh attempt (when a refresh token exists), retries the request once, and
  otherwise clears the session and navigates to sign-in with a "session expired" message. Concurrent 401s share
  one refresh call.
- A route guard protects every route except sign-in. Features never read, store or send a token themselves.
- Role-based UI is a convenience only: buttons the role cannot use are hidden or disabled, and the API remains
  the authority (a 403 is still handled and shown).
- Tokens, passwords and PINs are never written to the console, to logs or to error reports.

### W5. Language: Spanish (es-CL) by default, English keys

AGENTS.md requires English for code, comments, tests, schemas and documentation. The product copy that end
users read is the one exception allowed here, and it is kept out of the code: **every user-facing string lives in
an i18n catalogue** `web/src/assets/i18n/es-CL.json` (default locale) with an English catalogue `en.json`.
Keys are English, dotted and stable (`stores.create.title`). Components and templates contain keys only. A small
`I18nService` (signals) provides `t(key, params)` and the active locale; it falls back to `en` for a missing
key and to the key itself in development with a console warning. The locale comes from `config.json`
(`defaultLocale`, default `es-CL`) and a user choice kept in `sessionStorage`. `<html lang>` follows the locale.
Compile-time `@angular/localize` was rejected because it builds one bundle per locale and the static artifact
must stay one bundle with a runtime configuration. A script `web/scripts/check-i18n.mjs` (run in `npm test`
and CI) fails when the two catalogues differ in keys, when a key used in a template or a `t()` call is missing, and
when a template has literal text outside an interpolation.

### W6. UX rules (from `factory/config.yaml` `uxRules`)

- Every async operation shows a loading state (skeleton or spinner with `aria-busy`), and a page is never
  empty while loading.
- Every API error shows a visible message: an inline alert near the action for a form, a toast for a
  background failure, and a full-section error with Retry for a failed list. Never only `console.log`.
- A button that triggers async work is disabled while the request is in flight and shows a busy label; a second
  click cannot send a second request (tested).
- A shared `RequestState<T>` (`idle | loading | success | error`, signals) and a `busy` directive on buttons
  implement this once; features do not hand-roll it.
- Destructive actions (close, retire, reject, suspend) ask for confirmation in a dialog with the consequence in
  plain words, and name the object.
- Concurrency: an update sends the version the user saw; a 409 version conflict shows "changed by someone else"
  with a reload action, and does not overwrite.

### W7. Accessibility basics (checked by tests and by the Playwright accessibility pass)

Every input has a visible label bound with `for`/`id`; errors are linked with `aria-describedby` and announced
by an `aria-live="polite"` region; status is never colour alone (text and icon too); focus is visible; every
action works with the keyboard; dialogs use the native `<dialog>` element with focus moved in and restored;
tables have captions and header scope; each route sets a distinct page title; a skip-to-content link exists;
touch targets are at least 40 px; text meets WCAG AA contrast (Tailwind palette checked in the design tokens
test); `prefers-reduced-motion` disables animation. The Playwright run includes `@axe-core/playwright` on the
main pages and fails on serious or critical violations.

### W8. Error model

The backends use different error bodies. `ApiErrorMapper` (in `core/`) normalises them to
`{ status, code, message?, correlationId? }`: `{ message, code, details? }` from `CC_SUIT_MAESTRA` (`details.issues[]` with `path` and `message` for a rejected body; `details.path` for `DECIMAL_MUST_BE_STRING`) and `{ error: { code, message } }` from the identity routes of `CC_SUIT_ADMIN`. The UI shows the **localised text of the
code** (`errors.<CODE>` in the catalogues) and falls back to a generic message per status class (401, 403, 404, 409,
422, 429, 5xx, network). It does not show the server's English `message` to the user, except the field names of
a validation error. The `x-correlation-id` response header, when present, is shown as a "reference" the user can
read to support.

### W9. Tests and mandatory steps

- Component and service tests with Vitest come first for every task; the Playwright E2E test of the main flow is
  written against the real local backend and run by the agent.
- The agent **must execute** the Playwright run and the Playwright MCP walk-through (steps of
  `docs/openspec-tasks-mandatory-steps.md`), restore the database afterwards and write the reports.
- The curl step does not test new endpoints (none are added). It checks, with curl, **every route the UI uses**
  against the live local backend and records the real response shapes next to the TypeScript models, so a
  mismatch between `docs/api.md` and the code is found before the UI relies on it. The agent executes it.
- Reports go in `openspec/changes/pos-master-catalogue-web/reports/`.

### W10. Code shared by the three consoles

The folders `core/` (config loader, `TokenStore`, interceptor, guard, `ApiErrorMapper`, `I18nService`,
`RequestState`, toast) and `shared/ui/` are the same in the three apps. `AuthService` differs per console (the sign-in
endpoints differ). Pattern detection (AGENTS.md section 1) says this is a repeated block, so it is **named
here and not hidden**: the canonical copy is built by `pos-tenant-admin-console-web` first. The other two
changes copy it unchanged (task group 2 of each) and a script `web/scripts/check-core-drift.mjs` compares a
hash manifest of `core/` and `shared/ui/` with the sibling checkouts, in the same way as
`scripts/check-shared-drift.sh` does for the backends. Extraction into a private npm package
(`@cc-suit/web-core`) is the better long-term shape and is open question OQ-W1; it needs a registry the
project does not have yet.

**Policy (job 026, supersedes the "three apps are identical" wording above).** The canonical set is
`CC_SUIT_TENANT_ADMIN/web` (owner) and `CC_SUIT_MAESTRA/web` (copy). Their `core/`, `shared/ui/` and the files
`scripts/check-core-drift.mjs` and `scripts/check-core-drift.test.mjs` must be byte-identical, which the check proves by
comparing their `core-manifest.sha256` files. `CC_SUIT_ADMIN/web` is **explicitly excluded**: job 020 built its console
before the canonical core existed, so its `core/` and `shared/ui/` are a different codebase (20 manifest lines against 29).
Its check validates only its own manifest and never compares with the other two. The three copies of
`check-core-drift.mjs` are the same file and part of the hashed set. The script finds the canonical sibling next to the
repository (plain checkout or the worktrees of one factory job) and otherwise in the primary checkout above
`.factory-worktrees/<job>/<repo>/web`; an absent sibling only warns. Converging ADMIN onto the canonical core is a
follow-up (open question OQ-A3 in `pos-admin-console-web`), not part of this policy.

### W11. CORS and ports

Browsers call the APIs from another origin. The backends send no CORS headers today;
`pos-serverless-v3-alignment` adds them. Local console ports: tenant console 4200, platform console 4201,
catalogue console 4202. Until that change is applied, the local harness of the unit must allow the same
origins; task group 1 of each change checks this and stops with a clear message if the preflight fails (it does
not patch the backend).


### D10. E2E identity

The real flow needs a token the master accepts. **Today `scripts/dev-server.ts` verifies tokens against an in-memory stub key set** (`test-support/k2/test-issuer.ts`) and writes dev tokens to `.local/dev-tokens`; no browser sign-in can produce those tokens, and the harness listens on `PORT` (default 3000). The E2E therefore needs the harness of `pos-serverless-v3-alignment` (group M: the harness calls the Lambda handler, which builds the verifier from `K2_JWKS_URL`). Two modes, chosen by `E2E_ISSUER`:

- `real` (default now that OQ-CW1 is resolved): sign-in against `CC_SUIT_ADMIN` with a tenant whose first administrator
  can use the catalogue.
- `fake` (used until then): `web/e2e/support/fake-issuer.mjs` starts a local server that answers `POST /auth/token` and
  `/auth/refresh` and `GET /.well-known/jwks.json`, mints RS256 tokens (audience `cc-suite`, `tenant_id` of the seeded
  tenant, role `catalogue-manager`) with a key generated at start, and the master runs with `K2_JWKS_URL` pointing at it.
  The seed prints no secret. This tests the console and the master for real; only the issuer is replaced, and the report
  says so.

The seed applies the tenant K1 state to the master with its own tooling (`npm run consume:local`) and loads the country
profile (`npm run profile:load` with the repo's sample file) and the units template (`seed:units`) so tax and unit
screens have data. Teardown runs `db:reset` (local only).

## Relation to legacy changes

The legacy changes (`tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation`,
`pos-punto-de-venta`) are archived (round 4). The old suite's product screens (`cc-frontend` maestra pages) are not
reused. Whether the catalogue console later joins a shared shell is OQ-W2.

## Risks / Trade-offs

| Risk | Mitigation |
|---|---|
| Floating point enters a quantity | Strings only, a source scan, library for arithmetic, conformance vectors in the app tests |
| Library build differs from the server's | Vectors run in the browser test, server base-quantity comparison with a visible warning |
| The Angular build cannot compile `packages/domain` | Task group 1 proves it with a spike test first; fallback is the alias to a built copy produced by a script, never a hand copy (OQ-CW3) |
| First administrator gets 403 | `tenant_admin` mapped to the catalogue permissions only (OQ-CW1, task 3.0); visible message for tokens without a mapped role |
| Large catalogues in one list | Cursor paging and `q` search; no client-side full load |
| Mistaken retire | Confirmation naming the object, tombstone explained |
| Immutable fields edited by mistake | Read-only after creation, said in words before creation |

## Open questions

| Id | Question | Default used here |
|---|---|---|
| OQ-CW1 | Which tenant role may use the catalogue (`tenant_admin` was not mapped) | Resolved: `tenant_admin` maps to `catalogue:read` and `catalogue:write` only (task 3.0); other roles still get the 403 guidance |
| OQ-CW2 | Endpoints to list tax categories and countries | Typed codes and the stores' countries |
| OQ-CW3 | How the Angular build consumes `packages/domain` (path alias to source, or a built package) | Path alias to source |
| OQ-CW4 | Roles for read-only users (`catalogue-reader`) in the UI | Read-only mode when the token lacks `catalogue-manager` and `tenant-owner` |
| OQ-CW5 | Category tree depth limit | No limit in the UI, server decides |
| OQ-CW6 | Bulk edit and import | Not in this change |
| OQ-W1 to OQ-W6 | As in `pos-tenant-admin-console-web` design | Same defaults |
