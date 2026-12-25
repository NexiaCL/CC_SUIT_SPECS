# Design: MFL fiscal console web (M13)

## Context

E6 built the shell: Angular 21 standalone and signals, Tailwind v4, Vitest `~4.0.18`, nine lazy area stubs under `src/app/features/<area>/<area>.routes.ts`, i18n catalogues `es-CL` and `en` with one empty key per area, `public/config.json` with `issuerBaseUrl`, `fiscalConfigBaseUrl`, `outboxBaseUrl`, CSP at build time, `core/` (auth, config, errors, i18n, state, toast) and `shared/ui/` (button, dialog, confirm-dialog, alert, badge, error-panel, loading, status-dot, text-field) copied from TENANT_ADMIN. E7b froze 73 operations. The console implements the 50 that a console user (`userToken`) calls.

## Goals / Non-Goals

**Goals**: every console operation reachable and every error code explained in two languages; destructive and legal actions guarded; no secret ever displayed or kept; keyboard-first and accessible; testable without a backend.
**Non-Goals**: the shell, instance routes, audit screens, standby promotion, a design system of its own (uses `shared/ui`).

## Decisions

### D1a. Issuer fields on the entity form (S-1 amendment A-18)

The form binds the six members of `CreateLegalEntityRequest` and `UpdateLegalEntityRequest` (all optional, closed). Empty text sends nothing on create and `null` on update (a cleared `acteco` list sends `[]`); the client types come from the generated schema, so a field the contract lacks is a compile error. The required marks are profile hints read from a console constant `issuerRequirements.CL` (`bindRequired`: the four; `signingNeeded`: the two), not from the server, and the server stays the authority: `bindStoreToLegalEntity` answers 422 `VALIDATION_FAILED` with `details.missing` (E7b names exactly the members `giro`, `comuna`, `resolutionNumber`, `resolutionDate`), and the binding dialog shows one line per missing member (`errors.issuerFieldMissing` with the field label) and keeps the chosen store, `effectiveFrom` and reason. Field messages for bounds come from the `VALIDATION_FAILED` pointers (`/acteco/0`, `/resolutionNumber`) through the existing mapping. Whether the SII requires each field is UNCONFIRMED, so the help text says "supplied by the fiscal administrator" and never states a rule as legal.

### D1. Operations covered (recomputed)

| Area | Operations (E7b operation ids) | Count |
|---|---|---|
| legal-entities | `listLegalEntities`, `createLegalEntity`, `getLegalEntity`, `updateLegalEntity`, `getStoreLegalEntity`, `bindStoreToLegalEntity`, `listStoreLegalEntityHistory` | 7 |
| certificates | `importCertificate`, `listCertificates`, `getCertificate`, `retireCertificate`, `revokeCertificate`, `startCertificateRotation`, `listCertificateRotations`, `getCertificateRotation` | 8 |
| caf | `importCaf`, `listCafs`, `getCaf` | 3 |
| leases | `listLeases`, `getLease`, `grantLease`, `revokeLease` | 4 |
| ledger | `getLedgerSummary`, `listLedgerEntries`, `annulNumbers` | 3 |
| alerts | `listAlerts`, `acknowledgeAlert`, `getAlertSettings`, `putAlertSettings` | 4 |
| outbox | `getOutboxSummary`, `listOutboxDocuments`, `getOutboxDocument`, `retryOutboxDocument`, `getOutboxSettings`, `putOutboxSettings` | 6 |
| in-doubt | `listInDoubtItems`, `getInDoubtItem`, `checkInDoubtStatus`, `resolveInDoubt`, `listSaleKeyPairs`, `getSaleKeyPair`, `resolveSaleKeyPair` | 7 |
| provisioning | `createProvisioningCode`, `listProvisioningCodes`, `revokeProvisioningCode`, `listInstances`, `getInstance`, `revokeInstance`, `getSigningEnvironment`, `switchSigningEnvironment` | 8 |
| **Total** | 7 + 8 + 3 + 4 + 3 + 4 + 6 + 7 + 8 | **50** (of the 74 operations of E7b; the other 24 are not console operations: an operation is a console operation when `userToken` is its only security scheme, which leaves out `lookupRegistryKey`) |

Check against the files: fiscal-config 26 = 7 + 5 (certificates: import, list, get, retire, revoke) + 3 + 4 + 3 + 4; provisioning console 11 = 3 codes + 3 instances + 2 environment + 3 rotation; outbox console 13 = 6 + 7. 26 + 11 + 13 = 50.

### D2. API layer (`features/_api/`)

- **Generated types** (OQ-M13-1): `generated/{fiscal-config,provisioning,outbox,components}.ts` produced by `npx openapi-typescript@7` (version pinned in the task) run against the five files, **committed**, each with a header holding the SHA-256 of its source YAML. A unit test recomputes the hash of the sibling-folder YAML (path `../services/...` from `web/`) and fails when stale (it is a warning when the folder is absent, as the other sibling checks). Types are read only; no hand edit.
- **Client**: `FiscalConfigApi` and `OutboxApi` classes (`HttpClient`, base URL from `core/config`, injected), one method per operation, return `Observable` or a `Resource` signal wrapper. Every call adds `X-Correlation-Id` (UUID), expects `Cache-Control: no-store`, never sends the token to a host other than the configured two (an interceptor test).
- **Concurrency**: GET responses give `ETag`; the page keeps `{ value, etag }` and sends `If-Match` on `PUT`, `PATCH` and the listed state-changing `POST`s. On 412 `PRECONDITION_FAILED` the page shows the "changed meanwhile" dialog with `details.currentVersion`, reloads, and keeps the user's text in the form. 428 is a programming error (never shown to a user; logged without payload in development).
- **Idempotency**: an `IdempotencyIntent` is created when a form opens and reused on retry of the same submit; a new UUID is made only after success or when the form is edited. A double click sends one request (button disabled while pending, plus an in-flight guard).
- **Pagination**: `Page<T> { items, nextCursor }`, `limit` 50, "Load more" appends, cursor kept in the URL query only for filters, not for cursors (cursors are opaque and short-lived).
- **Errors**: `ApiError { status, code, message, correlationId, details }` parsed from the envelope; a network failure is `NETWORK`, a non-envelope body `INVALID_RESPONSE`. A message is looked up at `errors.<CODE>` in the catalogue; unknown codes fall back to `errors.status.<class>`. The error panel shows the translated message, the correlation id with a copy button, and "Try again" for `NETWORK`, 5xx, `SERVICE_UNAVAILABLE` and `AUTH_UNAVAILABLE`. `VALIDATION_FAILED` maps `details.violations[].pointer` to form fields. `TENANT_SUSPENDED` and `TENANT_NOT_ACTIVE` show a page-level banner and disable every action. 401 goes to the shell's sign-in; 403 `FORBIDDEN` shows the permission named in `details.permission`.
- **Permissions**: `permissions.ts` has the 13 working names and the three roles of E7b D2 (17 of 39 cells true); `Permissions.can(name)` reads the roles of the user token from the copied `core/auth` (OQ-M13-2: the shell's `AuthService` exposes the decoded claims; the test uses its fake) and every write control is hidden when the permission is missing and disabled with a reason when the page is loading. The server stays the authority; the UI never assumes success.
- **Secrets**: the console never receives a secret except the one-time codes. It sends two write-only secrets: `pkcs12Base64` with `passphrase` (`importCertificate`) and `cafXmlBase64` (`importCaf`). Rules: files are read with `FileReader` into memory, size checked before sending (decoded at most 65,536 bytes for both, E7b D11), the form control for the passphrase is `type=password` with `autocomplete="new-password"`, the values are overwritten with empty strings in `finally`, never put in a signal that outlives the dialog, the URL, `localStorage`, `sessionStorage`, an error message, a toast, a log or a Playwright trace. Provisioning codes are shown once in a modal with a copy button and a warning, are cleared on close, and are not kept in any list state.

### D3. Screens

Common layout per area: title, filters (as URL query), list table (`<table>` with `scope`d headers, status as text plus icon), "Load more", empty state with the next action, row detail route, create or action dialogs from `shared/ui`. Dates are ISO UTC from the API shown in the user's locale with the UTC value in a tooltip and in the accessible name; folios use `Intl.NumberFormat` with the locale; amounts do not appear (no money in these APIs).

| Area | Routes | Screens and rules |
|---|---|---|
| legal-entities | `/legal-entities`, `/:id`, `/stores/:storeId` | entity list and form (country select shows only the profile the API accepts: `CL`; the server decides; **issuer data section of S-1 amendment A-18**: `giro` (1 to 80), `acteco` (a list of 0 to 4 six-digit codes, add and remove), `comuna` (1 to 100), `branchCode` (1 to 9), `resolutionNumber` (integer >= 0), `resolutionDate` (date); for country `CL` the four members of the bind rule, `giro`, `comuna`, `resolutionNumber` and `resolutionDate`, carry a "required to bind a store" mark and help text, and `branchCode` and `acteco` carry "needed to sign (confirm with the SII)"; none blocks saving, because the schema keeps them optional), store binding with history (dated, never edited in place; a refused bind lists each member of `details.missing` by its label with a link that opens the entity form focused on that field), status badge |
| certificates | `/certificates`, `/:id`, `/rotations`, `/rotations/:id` | metadata table with days to expiry and a visible warning below the alert lead; import dialog (file, passphrase, label, environment); retire and revoke with confirmation and a note that revoking at the issuer is a separate act; rotation start (from, to, `effectiveFrom`) and progress (counts, per instance state, cloud state) |
| caf | `/caf`, `/caf/:id` | list with counts per state, range, expiry (shown as given, "validity rule unconfirmed" help text), import dialog (file) |
| leases | `/leases`, `/leases/:id` | list by instance and type, grant dialog (instance, type, series, size with the 10,800 example as a help text, `expiresAt`), revoke with confirmation; capacity error shows the alert link |
| ledger | `/ledger`, `/ledger/entries` | summary per CAF with the sum check (`byState` adds up to `total`, shown as a footer figure), entries filters by number range and state, annul dialog (ranges, reason, note, authority reference) with the all-or-nothing conflict list (at most 20) and the unconfirmed-legal-form notice |
| alerts | `/alerts`, `/alerts/settings` | list with severity and state, acknowledge, settings form with `If-Match`, null shown as "profile default" |
| outbox | `/outbox`, `/outbox/documents/:id`, `/outbox/settings` | summary cards (8 counts, oldest unsent age as `hh:mm`), documents table with the status filter, detail with attempt history (last 50), retry button enabled only for `queued` and `retrying` (others show the reason code from the server's refusal as help), settings form (hold 0 to 172,800 s, retry numbers in their ranges, fail-closed toggle with its trade-off text) |
| in-doubt | `/in-doubt`, `/in-doubt/:id`, `/in-doubt/pairs`, `/in-doubt/pairs/:id` | in-doubt items with track id, "Check status" (rate-limited message at 6 per minute), manual resolution (decision, authority reference, note of 10 to 200 characters, confirmation stating the administrator checked the authority outside the system); pairs with both documents side by side, options with their approval level, `keepDocumentId` chooser, AN-1 disabled with the server's `DOCUMENT_ALREADY_SUBMITTED` reason when the extra document is submitted, AN-2 closing step shown for `follow_up_pending` |
| provisioning | `/provisioning/codes`, `/instances`, `/instances/:id`, `/environment` | create code dialog (store, kind, label, life), result modal shown once; code list (never the text); instances list and detail with deliveries summary; revoke instance (reason, note, confirmation); environment page with the switch dialog |

**Legal and irreversible actions** (OQ-M13-4): annul numbers, resolve in-doubt, resolve pair (AN-1, AN-2), revoke certificate, revoke instance, revoke lease, switch to production use a confirmation dialog that states the effect in one sentence, requires a note where the API does, and for **production** and **AN-1** also requires typing the word shown (`PRODUCCIÓN` or `PRODUCTION`, `RETIRAR` or `WITHDRAW`, per language) before the confirm button enables. Every dialog traps focus, closes with Escape, and returns focus to its trigger. The notice "the legal form is unconfirmed (OQ-5, OQ-17)" is shown in the AN-1, AN-2 and annulment dialogs; it is text, not a link.

**Polling** (OQ-M13-5): the outbox summary refreshes every 30 seconds while the page is visible (`document.visibilityState`), stops on errors after 3 failures with a retry control, and never polls other pages.

### D4. i18n and text

`es-CL` is the default (OQ-M13-3), `en` the second. Keys: nine area blocks plus `errors` (one key per code of `error-codes.v1.json`: 60, and the three item codes `NUMBER_CONFLICT`, `INVALID_ITEM`, `SCOPE_VIOLATION` shown in the outbox detail; `SCOPE_VIOLATION` is in both lists, so 62 distinct codes, plus the client codes `NETWORK` and `INVALID_RESPONSE`), `status.*` for the enums (certificate, CAF, lease, ledger, alert, submission, rotation, delivery, instance, pair), `common.*`. `check:i18n` forbids literal template text and different key sets. Messages are in plain language: what happened and what to do, never the code alone. Terms follow the documents: "folio" is shown as "folio" in `es-CL` and "document number" in `en` (the profile term is Chile-specific, doc 3 section 7.11).

### D5. Fake API and e2e (`web/e2e/`)

Own package `web/e2e/package.json` with `@playwright/test`, `@axe-core/playwright`, `js-yaml`, `ajv`; `web/e2e/playwright.config.ts` (the root config is not owned): `trace: 'off'`, `video: 'off'`, `screenshot: 'off'` (lesson: no traces with credentials; failures print the assertion only), `baseURL` `http://127.0.0.1:${FISCAL_CONSOLE_PORT:-4204}`, `workers: 1`, `retries: 0`. `fake-api/server.mjs`: Node `http` server on 3400 and 3403 (two listeners, ports from the same variables as the services, `127.0.0.1`), built from the five YAML files: routes by `operationId`, request validated by Ajv against the schema (a bad body gives the `VALIDATION_FAILED` envelope: it catches client bugs), response from `examples/<operationId>.success.json` with the status of the first 2xx response, `ETag` from the example's `version`, `If-Match` required where the contract says so (428 and 412 answers from the error examples), `Idempotency-Key` replay (same key and body gives `Idempotency-Replayed: true`, another body 409), `X-Fake-Error: <CODE>` (request header set by the specs through a route handler) answers `examples/errors/<CODE>.json` with the catalogue status, `X-Fake-Delay` for loading states, a `/__fake/reset` endpoint. No state beyond idempotency records and a per-scenario counter. The fake never returns a secret: a test scans every success and error example for the markers.

24 Playwright specs, written here and run by P23: (1) session expiry to sign-in; (2) permissions of a `tenant-owner`; (3) entity create; (4) entity update conflict 412; (5) store binding and history; (6) certificate import; (7) certificate retire and revoke; (8) rotation start and detail; (9) CAF import and refusals; (10) lease grant and capacity error; (11) lease revoke; (12) ledger summary and entries; (13) annul conflict list; (14) alerts acknowledge and settings; (15) outbox summary and documents; (16) retry matrix messages; (17) outbox settings 412; (18) in-doubt check and resolve; (19) pairs list and detail; (20) pair resolve AN-1 with typed confirmation and `DOCUMENT_ALREADY_SUBMITTED`; (21) provisioning code shown once; (22) instance revoke; (23) environment switch blocked and typed confirmation; (24) accessibility with axe on the nine areas, and resilience (network error with retry, 5xx, `TENANT_SUSPENDED` banner) in the same file, which has two `test.describe` groups.

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| Generated types drift from the contract | wrong calls | source hash header and stale test |
| A secret ends in a trace, log or state | key exposure | rules of D2, traces off, scans in unit and e2e specs |
| Legal actions clicked by habit | wrong annulment | confirmation, typed words, notices |
| Fake diverges from services | late surprises | built from the same files; P23 runs against real services |
| Shell lacks the claims accessor | permissions not testable | OQ-M13-2; finding to the shell if absent |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M13-1 | Generated or hand-written types | generated, committed, hash header |
| OQ-M13-2 | Source of the user's roles | decoded claims of the copied `AuthService` |
| OQ-M13-3 | Default language | es-CL |
| OQ-M13-4 | Confirmation pattern | dialog, typed word for production and AN-1 |
| OQ-M13-5 | Outbox polling | 30 s while visible |
| OQ-M13-6 | Reading import files | `FileReader` in memory, size check first |

## Build notes (M13 build, MFL run 1, lane l14, 2026-12-25)

Differences found by the build, recorded here per task 17.2:

- Client shape: one `ConsoleHttp.call(operationId, args)` over a data table (`_api/operations.ts`, 50 entries) with `FiscalConfigApi` and `OutboxApi` as typed facades, instead of 50 hand-written methods. Types come from the generated files.
- Base URLs: `core/config` exposes only `apiBaseUrl`; both services use it through the injection token `CONSOLE_ENDPOINTS` until `core/` carries `fiscalConfigBaseUrl` and `outboxBaseUrl` and the interceptor sends the bearer to both origins (finding F-1). **Resolved by the orchestrator (MFL run 1)**: `AppConfig` carries both URLs (default to `apiBaseUrl` when absent), the interceptor sends the bearer to both origins, `CONSOLE_ENDPOINTS` reads them; `web:test` also runs `web/e2e` `test:fake` (F-3).
- Counts: 74 operations in the five contracts, 50 for the console, 24 not (see the step-14 report).
- Shared pieces added in `features/_shared/`: list frame, error block, note dialog (reason, reference, checkbox, typed word), conflict dialog, select field, status badge, entity picker, record detail page (caf, leases), area frame (banners).
- Banner: `EnvironmentStatus` reads `listLegalEntities` and shows a banner when any entity is not in production; the M12 guard will replace this source.
- Routes: `/ledger/entries` is an alias of `/ledger` (one page with summary and entries); `/provisioning` opens the codes page.
- Instance detail has no deliveries summary: `listInstanceDeliveries` is not a console operation.
- The fake API serves 74 routes: fiscal-config and provisioning and the two instance contracts on 3400 (the instance ones keep their `/instance/v1` prefix), the outbox on 3403; it answers CORS for the console origin.
- The 9 area tests of the shell (`app.routes.spec.ts`, placeholder markers) now assert `[data-title]` of the real pages (finding F-2, resolved).
