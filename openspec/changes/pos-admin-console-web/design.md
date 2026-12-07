# Design: Platform administration console (Angular)

Target repo: `../CC_SUIT_ADMIN` (agent `cc-admin-agent`), folder `web/`. Sources:
`factory/jobs/003-pos-platform-discovery/answers.md` (decisions round 6 binding; round 3 OQ-13; round 4 OQ-1),
`CC_SUIT_ADMIN/docs/api.md`, `src/app/routes.ts`, `src/auth/permissions.ts`, `src/tenants/*`, `src/audit/audit-query.ts`
(inspected 2026-12-03), `openspec/changes/pos-admin-tenant-lifecycle` (design D4 permission matrix, D12 route table),
`factory/config.yaml` `uxRules`, `ai-specs/agents/cc-frontend-agent.md`.

## Context

Staff of the vendor (sales, support, security, vendor auditor) create and run tenants. Every change that matters
needs two people: one requests, another approves (`SELF_APPROVAL_FORBIDDEN`). The API has the full lifecycle; the
console is the only missing piece.

## Goals / Non-Goals

**Goals**: staff can onboard a tenant end to end through the UI; the two-person rule is visible and cannot be
bypassed from the UI; every rule of `uxRules` is a tested property; one static build for every environment.

**Non-Goals**: see the proposal. No backend change.

## API map (real routes, 2026-12-03)

| Screen action | Call | Permission (staff role, display only) | Notes |
|---|---|---|---|
| Sign in | `POST /platform/auth/token` | none | `{email, password}`, 401 `INVALID_CREDENTIALS`, no refresh |
| Tenant list | `GET /platform/tenants?status=&limit=&cursor=` | `tenant.read` (all roles) | `{items, next_cursor}`, no `data` wrapper |
| Tenant detail | `GET /platform/tenants/{id}` | `tenant.read` | tenant, `entitlements`, `open_change_requests` with `requested_by` |
| Country profiles | `GET /platform/country-profiles` | `tenant.read` | `{items: [{country_code, version, status}]}` |
| Create tenant | `POST /platform/tenants` | `tenant.create` (sales) | `{alias, display_name, country_code, plan_code, first_admin_email}`, 201, a `pending` tenant with an open `activate` request. 409 `ALIAS_TAKEN`, 422 `UNKNOWN_PLAN`, `UNKNOWN_COUNTRY_PROFILE`, `PROFILE_NOT_PUBLISHED`, `VALIDATION_FAILED` |
| Open a request | `POST /platform/tenants/{id}/change-requests` | `tenant.suspend.request`, `tenant.reinstate.request` (support, security) | `{action, reason_code?, reason?}`; `reason_code` required for `suspend`; 409 `REQUEST_ALREADY_OPEN`, `INVALID_TRANSITION` |
| Decide | `POST /platform/change-requests/{id}/decision` | `tenant.approve` (support, security) | `{decision: 'approve'|'reject', reason?}`; 403 `SELF_APPROVAL_FORBIDDEN`; 409 `REQUEST_ALREADY_DECIDED`, `PROFILE_NOT_PUBLISHED`; approving an activation returns `invitation_delivery` |
| Entitlements | `PUT /platform/tenants/{id}/entitlements` | `entitlement.edit` (sales, support) | `{expected_version, values}`; 409 `VERSION_CONFLICT`; 422 `UNKNOWN_ENTITLEMENT`, `VALIDATION_FAILED` |
| Reissue invitation | `POST /platform/tenants/{id}/invitations` | `invitation.reissue` (sales, support) | active tenant only; 409 `INVITATION_ALREADY_ACCEPTED` |
| Audit | `GET /platform/audit?tenant_id=&action=&from=&to=&limit=&cursor=` | `audit.read` (security, vendor auditor) | newest first, `{items, next_cursor}` |

Not in the API today (gaps, reported and not patched):

- **No plan catalogue endpoint** (`plan_code` is validated against a table, but nothing lists it). The create form
  takes the plan code as text with the same pattern as the API (`^[a-z0-9]+(-[a-z0-9]+)*$`) and shows
  `UNKNOWN_PLAN` from the server. A `GET /platform/plans` would let the UI offer a list (OQ-PA1).
- **No cross-tenant list of open change requests.** The "pending approvals" view is the tenant list filtered by
  `status=pending` (activations) plus tenants whose detail shows open suspend or reinstate requests; the
  console cannot list every open request in one call (OQ-PA2). It uses a `pending` filter and, for active and
  suspended tenants, the detail page.
- **No staff user lookup for non-security roles**, so a request shows the requester's id (shortened) and "you"
  when it equals `sub`, not a name (OQ-PA3).
- The list of **entitlement keys** is the key set of the tenant's `entitlements` object; there is no catalogue
  endpoint, so a key the tenant lacks cannot be added from the UI (OQ-PA4).

## Decisions

### D1. Feature layout

`web/src/app/`: `core/`, `shared/ui/`, lazy features `auth/`, `tenants/`, `approvals/`, `audit/`. Routes:
`/sign-in`, `/tenants`, `/tenants/new`, `/tenants/:id`, `/approvals`, `/audit`. One API service per resource
(`PlatformAuthApi`, `TenantsApi`, `ChangeRequestsApi`, `EntitlementsApi`, `InvitationsApi`, `CountryProfilesApi`,
`AuditApi`) with its URL from `ConfigService`. Pages are `*.page.ts` with separate `.html`; pages hold no `HttpClient`.

### D2. Two-person rule in the UI

The API is the authority (`SELF_APPROVAL_FORBIDDEN` is also audited on the server). The UI adds a second line:

- Every open request is shown with `requested_by`. When `requested_by` equals the token `sub`, the Approve and
  Reject buttons are **disabled**, carry `aria-disabled` and the text "you requested this; another staff member
  must decide", and **no decision request is sent** (tested by counting calls).
- When a 403 `SELF_APPROVAL_FORBIDDEN` arrives anyway (a stale page, a second tab), the localised message is shown and the
  request list is reloaded. The UI never retries.
- The request creator sees the open request in the tenant detail with a "waiting for another staff member" state.
- Approve and Reject open a dialog that names the tenant and the action ("Activate acme-demo?") with an optional
  reason field (max length as the API's `freeTextSchema`, 500 working value) and a disabled-while-sending confirm button.
  Reject needs a reason in the UI (server allows none) so the audit explains the decision (a UI rule, OQ-PA5).
- Role gating: Approve and Reject are shown to `support` and `security`; Create tenant to `sales`; a `vendor_auditor` sees reads only.
  The matrix is a constant in `core/auth/permissions.ts` mirrored from `src/auth/permissions.ts` (design D4 of
  `pos-admin-tenant-lifecycle`), tagged as a proposal there (OQ-A2). A mismatch with the server shows up as a
  403, which is handled; a test pins the constant to the documented matrix.

### D3. Session without refresh

A staff access token lives 900 s with no refresh. The console decodes `exp` for display only (no signature check;
the server verifies), shows a banner at 120 s left ("your session ends in 2 min, finish or save your work"), and at
expiry the next call answers 401 and the app goes to sign-in with the text "session expired" and the return URL.
Forms with unsent input show a note on the sign-in page that the input was lost. A **"Sign in again"** dialog that
keeps the page state is out of scope (OQ-PA6).

### D4. Create tenant

Fields: alias (`^[a-z0-9]+(-[a-z0-9]+)*$`, 3 to 40 characters, working limits taken from the API's schema during the curl
group), display name, country (a select filled from `GET /platform/country-profiles`, one entry per `country_code`
showing the highest published version as "CL v1"; a tenant is pinned to a version when approved, so the select
shows the country and the text "the published version at activation is used"), plan code (text), first administrator email.
After 201 the detail page opens with the `pending` status and the open `activate` request. The form never sends
`country_profile_version`, `status`, `id` or `created_by`.

### D5. Entitlements

The edit form shows the keys of `entitlements` (`max_stores`, `max_terminals`, `module.product_master`, `module.pos`
in the reference tenant): integers get a number input (min 0) and booleans a switch (checkbox with label). Only
changed keys are sent in `values`, with `expected_version` from the detail. A success shows the new version. A 409
`VERSION_CONFLICT` offers Reload. Unknown or invalid values show the API's field message mapped through the code.
A tenant's new limits are enforced by the other units on their next K1 event; the page says so (the UI does not
wait for propagation).

### D6. Invitation

After an approved activation the answer carries `invitation_delivery` (for example `sent`). The page shows it and,
for an active tenant whose first administrator has not accepted, offers **Reissue invitation** (confirm dialog,
busy button). `INVITATION_ALREADY_ACCEPTED` shows the localised message. With the local mailbox adapter
(`.local/mailbox/`) the token is a file, never shown in the UI; the UI shows only the delivery status.

### D7. Audit view

Table with time (local, exact in `title`), actor type and id, action, tenant (id with a link to the detail),
target, reason and the changes summary (`changes` is a JSON document: shown as old to new for known keys, raw
text in a `<pre>` for others, with a "copy" action) and the correlation id. Filters: tenant id (UUID), action,
from and to (date-time). The filter values are put in the URL query so a view can be shared. The page needs
`audit.read`; other roles see a permission message and no request is sent. Paging by `next_cursor`. No export.

## Decisions common to the three consoles

These decisions are the same in `pos-tenant-admin-console-web`, `pos-admin-console-web` and
`pos-master-catalogue-web`. Each design states them in full so that a change can be applied alone.

### W1. Location: a `web/` folder inside the unit repository

The Angular app lives in `CC_SUIT_ADMIN/web/` with its own `package.json`, lockfile, `node_modules`, tests and
build output. Reasons:

- **One owner and one agent per unit.** The factory manifest assigns one agent to the repo
  (`cc-admin-agent`). The screen and the endpoint it calls change in one branch and one review, and the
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
`apiBaseUrl` (CC_SUIT_ADMIN, staff sign-in and platform routes), `defaultLocale` (`es-CL`).
Rules, each tested: a missing or invalid file shows a full-page error with a retry and the file name, never a
blank page; URLs end without a slash and use `https` unless the host is `localhost`; **no URL literal appears in
`web/src/app/**` outside the config loader and tests** (a test greps the sources); the dev default
`web/public/config.json` points at the local backend ports. A deployment replaces only `config.json`.
CloudFront needs an error response that maps 403 and 404 to `/index.html` with status 200 for deep links;
this is noted in `web/README.md` and no infrastructure is written here.

### W4. Authentication with the K2 tokens

The consoles sign in against the platform identity unit (`CC_SUIT_ADMIN`, contract K2, `docs/contracts.md` of
that repo). Staff sign in with `POST {apiBaseUrl}/platform/auth/token` and `{ email, password }`; the answer is `{ access_token, token_type, expires_in }` with audience `platform-admin` and **no refresh token**. The claims used by the UI are `sub` and `roles` (`sales`, `support`, `security`, `vendor_auditor`). A tenant token is refused by the platform routes. Tokens are RS256 JWTs with 900 s lifetime (`ACCESS_TOKEN_TTL_SECONDS`).

- The **access token is kept in memory** (a signal in `TokenStore`), never in `localStorage`. A page reload
  asks for sign-in again unless a refresh token exists.
- There is **no refresh**: the session ends when the access token expires (900 s). The interceptor therefore skips the refresh step of the common core, a 401 ends the session at once, and the app warns two minutes before expiry (see D3). Nothing is written to `localStorage` or `sessionStorage`: a reload asks for sign-in again (a deliberate property for a high-privilege console).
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
`{ status, code, message?, correlationId? }`: `{ error: { code, message } }` from `CC_SUIT_ADMIN` for every route. The UI shows the **localised text of the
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
- Reports go in `openspec/changes/pos-admin-console-web/reports/`.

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


### D8. E2E data

The E2E setup creates two staff users through `npm run bootstrap:platform-user` (role `security`) and
`POST /platform/users` (`ana` sales, `ben` support), then the specs sign in as each. `web/e2e/support/seed.mjs` prints no
secret; the teardown runs `db:reset` for the local database and refuses non-local hosts. Staff passwords come from
environment variables read by the seed and are never written to the report.

## Relation to legacy changes

The legacy changes (`tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation`,
`pos-punto-de-venta`) are archived (round 4). This console shares nothing with the old suite's admin screens.
Whether the platform console later joins a shared shell is OQ-W2.

## Risks / Trade-offs

| Risk | Mitigation |
|---|---|
| A high-privilege console with an in-memory token only loses state on reload | Deliberate (D3), expiry warning, no refresh token to steal |
| Self-approval bypass | UI blocks and API enforces; the test counts requests |
| Role matrix drifts from the server | A pinned constant and tests; 403 handled; OQ-A2 tracks the matrix |
| Missing plan list leads to typos | Server error `UNKNOWN_PLAN` shown; OQ-PA1 proposes an endpoint |
| Pending approvals not listable in one call | Filter by `pending` plus detail pages; OQ-PA2 |
| Audit contains sensitive text | The API redacts; the UI renders as text only (no HTML), never logs |
| A mistaken suspension | Confirmation naming the tenant, reason code mandatory, second person decides |

## Open questions

| Id | Question | Default used here |
|---|---|---|
| OQ-PA1 | Add `GET /platform/plans` to the identity unit | Free text plan code |
| OQ-PA2 | Add `GET /platform/change-requests?status=open` | Tenant list filter plus detail |
| OQ-PA3 | Show the requester's email or name | Shortened id and "you" |
| OQ-PA4 | Entitlement key catalogue endpoint | Keys of the tenant object |
| OQ-PA5 | Reject requires a reason in the UI | Yes (UI rule only) |
| OQ-PA6 | Re-authenticate in a dialog keeping the page state | No, sign-in page with return URL |
| OQ-PA7 | Staff user administration and support grants UI | Later changes |
| OQ-A2 | Permission matrix of the staff roles is a proposal | Mirrored as a constant |
| OQ-A3 | Converge `CC_SUIT_ADMIN/web` `core/` and `shared/ui/` onto the canonical core of `CC_SUIT_TENANT_ADMIN`, then drop the exclusion from `check-core-drift.mjs` (needs a port of the 29 canonical files, the ADMIN `AuthService` and the ADMIN specs) | Not converged now. ADMIN stays excluded and checks only its own manifest |
| OQ-W1 to OQ-W6 | As in `pos-tenant-admin-console-web` design | Same defaults |
