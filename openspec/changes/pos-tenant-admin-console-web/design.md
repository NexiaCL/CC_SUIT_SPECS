# Design: Tenant administration console (Angular)

Target repo: `../CC_SUIT_TENANT_ADMIN` (agent `cc-tenant-admin-agent`), folder `web/`. Sources:
`factory/jobs/003-pos-platform-discovery/answers.md` (decisions round 6, binding; rounds 4 and 5),
`CC_SUIT_TENANT_ADMIN/docs/api.md` and `src/app/routes.ts` (real routes, inspected 2026-12-03),
`CC_SUIT_ADMIN/docs/api.md` (sign-in routes), `openspec/changes/pos-tenant-admin-store-registry`,
`pos-tenant-admin-terminal-registry`, `pos-tenant-admin-fleet-dashboard` (`specs/fleet-status-api`,
`specs/fleet-dashboard-ui`, design D9 and D10), `factory/config.yaml` `uxRules`, `ai-specs/agents/cc-frontend-agent.md`
(Angular 21 conventions of the existing client).

## Context

The unit has a Node backend with routes for stores and terminals and a fleet read model. Every earlier change
left the screen to "a later change". Round 6 sets Angular 21 + Tailwind v4 + Vitest for every front end. The
reference client `03-frontEnd` is a different repository and a different product (the old suite); its
conventions (one service per resource, an interceptor for tokens, signals, lazy features, visible errors,
disabled buttons) are followed, its code is not reused.

## Goals / Non-Goals

**Goals**

- A tenant administrator signs in, creates a store, adds terminals, reads each PIN once and sees the fleet.
- Every rule of `uxRules` is a tested property of the app, not a reviewer's hope.
- The same static build serves any environment through `config.json`.
- The fleet dashboard capability is owned by exactly one change (this one).

**Non-Goals**: see the proposal. No backend change; a missing route or field is a reported gap.

## API map (real routes, 2026-12-03)

| Screen action | Call | Notes |
|---|---|---|
| Sign in | `POST {issuer}/auth/token` | body `tenant_alias`, `email`, `password`; 401 `INVALID_CREDENTIALS` (same body for any cause), 403 `TENANT_SUSPENDED` or `TENANT_NOT_ACTIVE` |
| Refresh | `POST {issuer}/auth/refresh` | `refresh_token`; 401 `INVALID_REFRESH_TOKEN` |
| Store list | `GET /v1/stores?status=&limit=&cursor=` | `{data: {items, next_cursor}}` confirmed in `src/stores/read-stores.ts` (`items`, `next_cursor`) and checked live by the curl group; closed stores are included unless filtered |
| Store read | `GET /v1/stores/{storeId}` | |
| Create store | `POST /v1/stores` | `{code, name}`; 201; 409 `STORE_LIMIT_REACHED`, `STORE_CODE_CONFLICT`; 422 `UNKNOWN_FIELD`, `VALIDATION_FAILED`; 403 `TENANT_SUSPENDED` |
| Change store | `PATCH /v1/stores/{storeId}` | `{code?, name?, expected_version}`; 409 `VERSION_CONFLICT`, `STORE_CLOSED` |
| Close store | `POST /v1/stores/{storeId}/close` | optional `{expected_version}` |
| Terminal list | `GET /v1/stores/{storeId}/terminals?status=&limit=&cursor=` | |
| Create terminal | `POST /v1/stores/{storeId}/terminals` | `{code, name}`; 201 with `pin` once and `Cache-Control: no-store`; 409 `TERMINAL_LIMIT_REACHED`, `TERMINAL_CODE_CONFLICT`, `STORE_CLOSED` |
| Change terminal | `PATCH /v1/terminals/{terminalId}` | `{code?, name?, expected_version}`; 409 `TERMINAL_RETIRED` |
| Reissue PIN | `POST /v1/terminals/{terminalId}/pin/reissue` | 200 with new `pin` once |
| Retire terminal | `POST /v1/terminals/{terminalId}/retire` | optional `{expected_version}`; 409 `TERMINAL_RETIRED` |
| Fleet list | `GET /v1/fleet/stores?status=&limit=&cursor=` | from `pos-tenant-admin-fleet-dashboard` D9: status, reasons, node counts, worst signing level, largest `seq_behind`, last seen, `as_of`, `head_stale` |
| Fleet store | `GET /v1/fleet/stores/{storeId}` | branch server and terminals with the fields of D9 |
| Node history | `GET /v1/fleet/stores/{storeId}/nodes/{nodeId}/history?window=` | |
| Fleet settings | `GET` and `PUT /v1/fleet/settings` | `tenant_admin` for the write |

Not in the API today: a call that returns the current user's name or roles (the console
reads `sub`, `tenant_id`, `roles` from the access token for display only, OQ-TC3) and a call to count stores or
terminals against the plan limit (the console learns the limit from the 409 message and does not guess it, OQ-TC4).

## Decisions

### D1. Feature layout

`web/src/app/` holds `core/` (W10), `shared/ui/`, and lazy features `auth/`, `stores/`, `terminals/`,
`fleet/`. Routes: `/sign-in`, `/stores`, `/stores/new`, `/stores/:storeId` (store detail with its terminals),
`/fleet`, `/fleet/:storeId`, `/fleet/settings`. One `@Injectable({ providedIn: 'root' })` API service per
resource (`StoresApi`, `TerminalsApi`, `FleetApi`, `IssuerApi`) takes its base URL from `ConfigService`; a
component never builds a URL. The pages are `*.page.ts` with a separate `.html`, state in signals, and a page
class has no `HttpClient`.

### D2. The show-once PIN

The create and reissue answers carry `pin` once (`docs/security-pin.md`: 10 digits, 72 h life). The console:

- holds the PIN only in the dialog component's signal, never in a service, route state, `localStorage`,
  `sessionStorage`, the URL, a toast or any log, and clears it when the dialog closes or the route changes;
- shows it in groups (`1234 567 890` is a display choice, the value copied has no separators) in a large
  monospace block with a **Copy** button (clipboard API; failure shows a visible message and the PIN stays
  selectable) and the expiry (`pin_expires_at`) in local time;
- says in words that the PIN cannot be shown again and that **Reissue** makes a new one and stops the old one;
- opens the dialog only after a 201 or 200 answer and keeps the dialog open if the user clicks outside; closing
  needs an explicit "I have noted the PIN" action (a checkbox is avoided; the button is labelled);
- never prints the PIN into the Playwright report (and Playwright runs with `trace: 'off'` and `screenshot: 'off'` so a failed run holds neither a password nor a PIN, round 1 review L-7): the E2E test masks it (it asserts the shape `^\d{10}$` on the
  copied value and does not log it);
- `Cache-Control: no-store` on the answer is respected by the browser; the app does not retry the POST on a
  network error, because a second call would create a second terminal or a new PIN. It shows "unknown result:
  reload the list" instead (idempotency is not provided by the API, OQ-TC5).

Showing a terminal later never shows a PIN; the row shows `has_valid_pin` and `pin_expires_at` only.

### D3. Optimistic concurrency

The list and detail models keep `version`. PATCH, close and retire send `expected_version`. On 409
`VERSION_CONFLICT` the dialog shows "this record was changed by someone else", offers **Reload** (re-reads the
record and keeps the user's unsent text visible beside it) and does not retry by itself.

### D4. Limits

`STORE_LIMIT_REACHED` and `TERMINAL_LIMIT_REACHED` carry the limit in the message (`docs/api.md`). The console
shows the localised sentence and the number parsed from the message when it matches `\((\d+)\)`; if the
message format changes, the sentence still appears without the number. Create buttons are not disabled in
advance (the limit is not in the API, OQ-TC4). A closed store disables "add terminal" (409 `STORE_CLOSED`
would come back anyway).

### D5. Fleet dashboard

The page is a list of store rows, each with an **indicator** and, when opened, its terminals underneath. It is
the `fleet-dashboard-ui` capability of this change.

- Indicator: colour dot plus a word (`Green`, `Amber`, `Red`, `Grey` in `es-CL`: "Operativa", "Atención",
  "Crítica", "Sin equipos", working copy in OQ-TC6) plus an icon shape per state (circle, triangle, octagon,
  dash), so colour is never the only signal (W7). Reason codes from the API map to localised sentences
  (`fleet.reason.<CODE>` for `NO_NODES`, `STORE_DARK`, `SIGNING_N2`, `NODE_OFFLINE`, `SIGNING_N1`, `PRICE_BEHIND`, `QUEUE_OLD`, `CLOCK_DRIFT`, `CONNECTIVITY_DEGRADED`, the enumeration of `pos-tenant-admin-fleet-dashboard` design D5, kept in one list `FLEET_REASONS` with a test that every code has a text key in both catalogues; an unknown code is shown as its raw code with a generic sentence, never dropped).
- Terminal row: code and name, liveness, `last_seen_at` as a relative age with the exact time in a `title` and a
  visually hidden full timestamp, `signing_level` badge `N0`, `N1`, `N2` with a text explanation on focus and
  hover, `seq_behind` as "N behind" (the **price sequence**, the K4 feed sequence; the label says "price
  version" because the API counts feed versions, which include more than prices, OQ-TC7), queue depth and age.
- Refresh: an interval of `fleetRefreshSeconds` (default 30, minimum 10, never below the heartbeat interval the
  API reports in settings), paused when `document.visibilityState` is `hidden`, resumed with an immediate
  refresh on return, stopped on route leave, and a manual **Refresh** button that is disabled while a request is
  in flight. A refresh keeps the previous data visible and shows `as_of` and a "refreshing" indicator. Overlapping
  requests never run: a tick is skipped while one is pending.
- Failure: an error keeps the older data, labels it "old" with its `as_of`, and shows Retry. Repeated failures
  back off (30, 60, 120 s, max 300 s) and the interval returns to normal after a success.
- `head_stale` shows a notice with the age; `HEAD_UNKNOWN` shows "price versions cannot be compared now".
- The terminals of a store come from `GET /v1/fleet/stores/{storeId}`, loaded when a row is opened (not for
  every store at once), so a tenant with 120 stores does not make 120 calls.

### D6. Sign-in and the tenant alias

The sign-in form asks for the **tenant alias**, email and password, as `POST /auth/token` requires. The alias is
remembered in `localStorage` (not a secret) to prefill. A 401 shows one message for every cause (the API
answers identically, so the UI cannot and must not tell which field is wrong). 403 `TENANT_SUSPENDED` shows a
specific message. The password field has `autocomplete="current-password"` and no value is kept after submit.

### D7. Roles

Writes need the role `tenant_admin` (API). The console shows write controls only when `roles` includes it, and
shows the read-only view otherwise. A 403 `FORBIDDEN` still shows a message (role changed after sign-in).

## Decisions common to the three consoles

These decisions are the same in `pos-tenant-admin-console-web`, `pos-admin-console-web` and
`pos-master-catalogue-web`. Each design states them in full so that a change can be applied alone.

### W1. Location: a `web/` folder inside the unit repository

The Angular app lives in `CC_SUIT_TENANT_ADMIN/web/` with its own `package.json`, lockfile, `node_modules`, tests and
build output. Reasons:

- **One owner and one agent per unit.** The factory manifest assigns one agent to the repo
  (`cc-tenant-admin-agent`). The screen and the endpoint it calls change in one branch and one review, and the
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
`issuerBaseUrl` (CC_SUIT_ADMIN, sign-in and refresh), `apiBaseUrl` (CC_SUIT_TENANT_ADMIN), `defaultLocale` (`es-CL`), `fleetRefreshSeconds` (default 30, minimum 10).
Rules, each tested: a missing or invalid file shows a full-page error with a retry and the file name, never a
blank page; URLs end without a slash and use `https` unless the host is `localhost`; **no URL literal appears in
`web/src/app/**` outside the config loader and tests** (a test greps the sources); the dev default
`web/public/config.json` points at the local backend ports. A deployment replaces only `config.json`.
CloudFront needs an error response that maps 403 and 404 to `/index.html` with status 200 for deep links;
this is noted in `web/README.md` and no infrastructure is written here.

### W4. Authentication with the K2 tokens

The consoles sign in against the platform identity unit (`CC_SUIT_ADMIN`, contract K2, `docs/contracts.md` of
that repo). Sign-in is `POST {issuerBaseUrl}/auth/token` with `{ tenant_alias, email, password }` and answers `{ access_token, token_type, expires_in, refresh_token }`. The claims used by the UI are `sub`, `tenant_id` and `roles`. Tenant APIs verify audience `cc-suite`; a staff token is refused with 401. Tokens are RS256 JWTs with 900 s lifetime (`ACCESS_TOKEN_TTL_SECONDS`).

- The **access token is kept in memory** (a signal in `TokenStore`), never in `localStorage`. A page reload
  asks for sign-in again unless a refresh token exists.
- The **refresh token** (`POST {issuerBaseUrl}/auth/refresh`, rotating) is returned in the body, because the identity unit sets no cookie. It is kept **in memory only**, like the access token (security review round 1, L-2, job 023): it is not in `sessionStorage`, `localStorage` or the URL, so a script that reads storage finds nothing. The price is that a page reload asks for sign-in again; the refresh still renews the access token silently during the life of the page. A backend-for-frontend with an httpOnly cookie is the later alternative (OQ-W6).
- A **Content-Security-Policy** is shipped with the page (a `<meta http-equiv>` in `index.html` as the baseline, and the same value as a response header at the static host): `default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; font-src 'self'; connect-src 'self' <apiBaseUrl> <issuerBaseUrl>; base-uri 'self'; form-action 'self'; object-src 'none'`. `frame-ancestors` cannot be set by a meta element and is set at the host (`'none'`). The connect origins are written from `config.json` at start by the static host notes; the local value allows `http://localhost:3100` and `http://localhost:3200`.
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
`{ status, code, message?, correlationId? }`: `{ message, code }` from `CC_SUIT_TENANT_ADMIN` and `{ error: { code, message } }` from the identity routes of `CC_SUIT_ADMIN`. The UI shows the **localised text of the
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
- Reports go in `openspec/changes/pos-tenant-admin-console-web/reports/`.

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


### D8. Mandatory steps and E2E data

The E2E run needs a tenant with an administrator. The task group creates it through the real APIs with a script
`web/e2e/support/seed.mjs`: staff users `ana` (sales) and `ben` (support) through `bootstrap-platform-user` and
`POST /platform/users` of `CC_SUIT_ADMIN`, `POST /platform/tenants`, a decision by the other user,
`POST /auth/invitations/accept`, then `npm run relay:once` in ADMIN and `npm run k1:consume` here so the unit holds
the tenant snapshot. The seed prints no secret and writes `web/e2e/.auth/*.json` (gitignored). A teardown script
runs `db:reset` on both databases (local only; refuses when `NODE_ENV` or a host name is not local). The fleet
specs feed the real ingestion with the simulator of `pos-fleet-status-contract` over `POST /k9/v1/heartbeats`.

**Build adaptation (factory job 021).** The E2E run does not start `CC_SUIT_ADMIN`. A local fake issuer
(`web/e2e/support/fake-issuer.mjs`, port 3100) answers `POST /auth/token` and `POST /auth/refresh` with the same bodies
and error shapes as the identity unit, and signs K2-shaped tokens with the dev key of this unit's own dev token facility
(`src/dev/dev-token.ts`), so the real API verifies them. The seed (`web/e2e/support/seed.mjs`) therefore creates the
tenants as K1 `tenant-activated` events applied with `npm run k1:consume`, and generates the users with random passwords
(`web/e2e/.auth/users.json`). The sign-in, refresh, error and CORS shapes of the real identity routes are the ones in
`CC_SUIT_ADMIN/docs/api.md`; checking the console against the real identity unit stays a manual step until both units run
together. The teardown runs `db:reset` on this unit's database only. The fleet spec drives the K9 HTTP driver of
`test-support/k9-http`.

## Relation to legacy changes

The legacy changes (`tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation`,
`pos-punto-de-venta`) are archived (round 4). This console shares no code, route, token or data with the old
`03-frontEnd` client. Whether the two clients converge on one shell later is OQ-TC8 (and OQ-W2).

## Risks / Trade-offs

| Risk | Mitigation |
|---|---|
| The PIN leaks through the UI (screenshot, log, history) | D2: memory only, no storage, masked in E2E, explicit close, no retry of the POST |
| A script on the page could read the tokens | Tokens in memory only, CSP, no `innerHTML`, Angular sanitisation, OQ-W6 |
| Dashboard routes are not on `main` yet | Separate task group gated by a check; other groups proceed |
| Colour is the only signal | Word and shape per state, tested |
| A double click creates two terminals | Disabled button and in-flight guard, tested; API has no idempotency key (OQ-TC5) |
| Backend envelope differs from the docs | The curl group compares live responses with the models before the E2E |
| Polling load grows with tenants | 30 s minimum default, pause when hidden, one list request per refresh |

## Open questions

| Id | Question | Default used here |
|---|---|---|
| OQ-TC1 | Fleet dashboard needs `/v1/fleet/*` on `main`: confirm the merge order of `pos-tenant-admin-fleet-dashboard` | Dashboard group gated on the routes; the rest proceeds |
| OQ-TC2 | Sign-in asks for the tenant alias: should the alias come from the host name (`acme.console.example`) later? | Typed field, remembered |
| OQ-TC3 | No "who am I" endpoint | Read `sub`, `tenant_id`, `roles` from the token for display |
| OQ-TC4 | Plan limits are not readable before a create | Learn from the 409 |
| OQ-TC5 | Create calls have no idempotency key | UI guards against double submit and never auto-retries a POST |
| OQ-TC6 | Spanish copy for statuses and messages is a working draft | `es-CL` catalogue is reviewed by a native speaker before release |
| OQ-TC7 | "Price version behind" counts feed sequence numbers, not only prices | Label says "versions behind" (`seq_behind`), see fleet change OQ-FD |
| OQ-TC8 | One shell for the platform console, tenant console and catalogue later? | No, three apps (OQ-W2) |
| OQ-W1 | Shared `core/` as a package | Copy plus drift check |
| OQ-W2 | One shell or three apps | Three apps |
| OQ-W3 | Design system tokens shared with `03-frontEnd` | Tailwind defaults plus a small token file |
| OQ-W4 | Update `docs/frontend-standards.md` (old micro-frontend rules) for the new platform | Not done here |
| OQ-W5 | Bundle size budget | 500 kB transferred initial, working value |
| OQ-W6 | Refresh token storage (memory, `sessionStorage` or BFF cookie) | Memory only (round 1 security review); a BFF cookie later |
