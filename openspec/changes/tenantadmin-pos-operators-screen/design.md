## Context

The operator directory of the POS cloud sync service (`pos-cloud-operator-directory`, deployed per customer by `pos-sync-service-aws-deploy`) has 13 administrator routes under `https://pos.<alias>.<base domain>/pos/v1`, protected by a K2 user token with the role `tenant_admin`. Its CORS already allows `https://admin.<alias>.<base domain>`. The customer console (`CC_SUIT_TENANT_ADMIN/frontend`: Angular 21, standalone, signals, zoneless, Tailwind v4, Vitest, Playwright) signs in against the same identity issuer, so its access token is the token the service wants.

What the console gives and constrains:

- `config.json` is written per customer by the ADMIN provisioning run (`createSiteStackStep`, parameters `ConfigJson` and `OrigenesConnectCsp`); the build has no environment. Today it holds `issuerBaseUrl`, `apiBaseUrl`, `defaultLocale`.
- The page carries a Content-Security-Policy whose `connect-src` is the customer's API and issuer origins, repeated as a response header by the customer stage. A request to another origin is blocked by the browser.
- `frontend/src/app/core` and `frontend/src/app/shared/ui` are a canonical copy shared with the other two consoles (`core-manifest.sha256`, `check:core-drift`). The auth interceptor adds the bearer token only to the configured API and issuer origins; `AppConfig` is in that copy.
- Tokens live in memory only. The terminal enrolment PIN is shown once in a dialog and is held by no model, service, storage, URL, toast or log.
- The Stitch layout (`tenantadmin-stitch-layout`) gives the sidebar, the light and dark tokens and the shared components (`dialog`, `confirm-dialog`, `text-field`, `badge`, `filter-group`, `alert`, `error-panel`, `loading`).
- The API of the POS service answers raw objects (`{ items, nextCursor }`, `{ code, message }`), not the `{ data, message }` envelope of the tenant API. A row is changed with `PATCH` and `If-Match`; roles and settings have no version.

## Goals / Non-Goals

**Goals:**

- A tenant administrator creates, edits, deactivates and reactivates operators, resets their PINs, and defines roles and the snapshot lifetime, without the vendor and without a shell.
- Zero change to the shared `core` and `shared/ui` copies, so the other consoles do not drift.
- The screen appears only for a customer whose console has the address of its POS service; every other customer keeps today's console.
- A PIN is never kept by the console after the request.

**Non-Goals:**

- The device revocation list, an audit view, import of operators, search by text, and any change to the POS service or its API.
- The iOS origin of the terminal (`capacitor://localhost`), which API Gateway refuses.
- A new design of the shell; the screen follows the Stitch layout as it is.

## Decisions

**D1. One feature folder, two lazy routes.** `frontend/src/app/operators/` with `operators.routes.ts`: `/operators` (the list) and `/operators/roles` (roles and lifetime). One sidebar entry "Operadores" with the existing icon `pin` (the icon set is in the shared copy and is not extended). Creation and edit of an operator, PIN reset, deactivation and the role form are dialogs, like the terminal dialogs. Alternative: a page per form, as the stores do; refused because an operator form is short and the list stays in view.

**D2. The address of the service is `posSyncBaseUrl`, read by the feature, not by `core`.** A new optional key of `config.json`, validated like the other base URLs (https, or http to localhost). Because `AppConfig` lives in the shared copy, the feature has its own small `PosOrigin` service that reads the same `config.json` once and exposes only this key; unknown keys are already ignored by `core`. A guard on the routes and the sidebar entry hide the section when the key is absent. Alternative: add the key to `AppConfig` and to the interceptor and copy the change to the other two consoles; refused for now (drift of three repositories for a feature of one), listed as OQ-OP1.

**D3. The bearer token is added by the feature.** The interceptor does not add it to an origin that is not configured, and it must not be changed (D2). A small `PosHttp` wrapper (in `operators/`) adds `Authorization: Bearer <access token>` from `TokenStore`; on a 401 it asks `RefreshCoordinator` for one refresh, repeats the request once with the new token and otherwise ends the session as the interceptor does (`SessionService.end('expired')`). A 401 means the service did not run the request, so repeating a POST after a refresh creates nothing twice; no other retry exists (the API has no idempotency key). The token is sent only to the origin of `posSyncBaseUrl`.

**D4. A typed API service for the service's own shapes.** `operators.api.ts` exposes `list`, `get`, `create`, `update`, `resetPin`, `deactivate`, `reactivate`, `listRoles`, `putRole`, `getSettings`, `putSettings`, with the types of the service (`apiVersion` not used). Errors are mapped from `{ code }` to a closed set the screens translate: `VALIDATION_FAILED`, `PIN_REJECTED` (with its reason), `ROLE_UNKNOWN`, `LIMIT_NAME_UNKNOWN`, `OPERATOR_NOT_FOUND`, `VERSION_CONFLICT` (412), `OPERATOR_LIMIT_REACHED` (409), `FORBIDDEN`, `UNAUTHENTICATED`, and an `UNAVAILABLE` for network, CORS, CSP and 5xx. No message of the service is shown as it comes.

**D5. Edits are versioned.** `get` returns the row version from the `ETag`; the edit dialog sends it as `If-Match`. A 412 closes nothing: the dialog says that someone changed the operator, reloads the row and keeps what the user typed. A 428 cannot happen from the screen.

**D6. The PIN rule.** The PIN fields are in the create dialog and the reset dialog only: `type="password"`, `inputmode="numeric"`, `autocomplete="new-password"`, a second field to confirm. The value lives in the form control of the open dialog; it is read once to build the body, the control is cleared when the request ends or the dialog closes, and the value is in no signal shared with another component, no service, no storage, no URL, no toast and no log. The screen checks the rules before sending only to answer faster (4 to 8 digits, not all the same digit, not a straight run, the supervisor PIN different from the PIN); the service stays the authority and its `PIN_REJECTED` reasons (`NOT_DIGITS`, `TOO_SHORT`, `TOO_LONG`, `ALL_SAME`, `RUN`, `SAME_AS_LOGIN_PIN`) have their own texts. The service never returns a verifier, so there is nothing else to hide.

**D7. Roles.** The permission names are a closed list of 15 in `operators/permissions.ts` (the names `packages/pos-core` of the POS evaluates), grouped for reading (sales, till, returns, receipts, approvals, reports); the service accepts any name that matches its pattern, but a name the terminal does not know is dropped by it, so the screen offers only the known ones. The five limits (`maxDiscountPercent`, `maxLineVoidAmount`, `maxCashMovement`, `maxReturnAmount`, `maxVarianceAmount`) are non-negative decimal strings (the service accepts `-?\d+(\.\d+)?`; the screen refuses the sign). Role id on creation: `^[a-z][a-z0-9_]{1,31}$`, not editable afterwards. The copy of the permission list can drift from `pos-core`; a unit test pins its 15 names and the file says where they come from (OQ-OP3).

**D8. First-run help.** When the customer has no role, the roles page and the operator dialog offer "Crear roles base": three idempotent `PUT` with the default table of `pos-core` and of `scripts/pos-operators.sh` (the numbers are the placeholders OQ-P01-3, shown as such in the text). Roles and settings have no version, so concurrent edits are last write wins and the page says so.

**D9. Stores.** The store picker uses the existing `StoresApi` (active stores). No store selected means every store of the customer and says so in words ("Todas las tiendas"); the list shows the count or the word.

**D10. The ADMIN run writes the address and the origin.** In `createSiteStackStep`, only for the tenant console and only when the pinned release names `pos-sync`, `configJson` gets `posSyncBaseUrl` = `https://pos.<alias>.<base domain>` and `OrigenesConnectCsp` gets that origin, so the CSP header of the stage allows the connection. The catalogue console keeps its two origins. A customer whose manifest does not name `pos-sync` gets the same file as today. For the update of a customer the plan `STEPS_OF_UNIT['pos-sync']` gains `tenant-admin-web` (the step is listed before `pos-sync`, so the order is unchanged), so a customer that receives `pos-sync` also gets its console configured; a customer that already has `pos-sync` (the case of `dealer`) receives the key with the next `web` version, which is the release that carries this screen. Alternative: derive the origin in the console from `window.location` (`admin.` to `pos.`); refused, because the CSP header would still need the ADMIN change and a derived address hides a wrong configuration.

**D11. Tests.** Vitest: the API service with `HttpTestingController` (paths, `If-Match`, error mapping, no token to another origin), `PosHttp` (refresh once, then end the session), the PIN dialog (no value remains after close; no value in any emitted event), forms, roles, the guard, i18n keys in both languages (`check-i18n.mjs`), accessibility (labels, focus, dialogs). Playwright: the screen against the local fake issuer with the `/pos/v1/**` routes answered by `page.route` (the POS service is not part of the local harness), covering the main flows and the visible errors. The real service is checked once in QA by a person with an administrator account, because the agent has no credentials.

## Risks / Trade-offs

- [The feature duplicates a little of `core` (a config read, a bearer wrapper)] → it is small, tested, and OQ-OP1 keeps the door open to move it into `core` for the three consoles.
- [The list of 15 permission names can drift from `pos-core`] → a test pins it, the file names its source, and the service ignores nothing it does not know (the terminal drops unknown names, which is stated in the screen).
- [The console of a customer is redeployed to receive the key and the origin] → the step is the existing one, idempotent, and a customer without `pos-sync` gets the same file as before; rollback is pinning the previous `web` version, and a console that does not know the key ignores it.
- [CORS or CSP misconfigured shows as "unavailable"] → the error panel names the service address and suggests asking the vendor; the ADMIN smoke check already covers the service, and the console E2E covers the CSP origin through the generated page.
- [Roles and settings are last write wins] → the page says it; two administrators editing the same role at once is rare.
- [A PIN is typed in a browser] → TLS, no storage, cleared on close, the same rule as the enrolment PIN; the residual risk is the one of any password field.

## Migration Plan

1. ADMIN change first (it is backward compatible: the extra key is ignored by the current console): publish and deploy ADMIN `qa`.
2. TENANT_ADMIN console: the new `web` release is published by its release pipeline on `qa`.
3. In the ADMIN console, update the customer with `web` on "latest": the step writes `config.json` with `posSyncBaseUrl`, deploys the CSP header with the origin and publishes the site. The section "Operadores" appears for that customer.
4. A new customer gets all of it in its first run. Rollback: pin the previous `web` version; the data (operators, roles) lives in the POS service and is not touched.

## Open Questions

- **OQ-OP1** DECIDED 2026-12-22 by the user: the feature-local wrapper (`PosOrigin`, `PosHttp`); `core` and `shared/ui` stay untouched. Moving it into `core` for the three consoles stays possible later.
- **OQ-OP2** DECIDED 2026-12-22 by the user: `feature/tenantadmin-pos-operators-screen` from `feature/tenantadmin-stitch-layout` (ebd1d8f); the integration of that branch carries the layout with it.
- **OQ-OP3** DECIDED 2026-12-22 by the user: the base roles use the placeholder numbers of the POS (OQ-P01-3), editable, and the screen says they are initial values to review.
- **OQ-OP4** Should an operator be allowed to have both `cashier` and `supervisor`? The service allows up to 8 roles; the screen allows any combination of existing roles.

## Differences found by the build

- **The accessible name of the PIN button.** The button shows "Cambiar PIN" and had the name "Cambiar el PIN de {name}", which does not contain the visible text (WCAG 2.5.3, axe `label-content-name-mismatch`, found by the E2E accessibility run of step 9). The names of the row actions now start with their visible text: "Cambiar PIN de {name}" (es-CL) and "Change PIN of {name}" (en). The title of the dialog keeps its own text.
- **A permission with a hyphen was refused by the service.** The first real use of the screen on `dealer` (2026-12-22) answered 422 `VALIDATION_FAILED` "Invalid permissions" to `PUT /pos/v1/roles/supervisor`. The 15 permissions the screen sends are exactly those of the `pos-core` catalogue, but `return.retired-product` has a hyphen and the permission pattern of the service (P05, OQ-P05-5) was `^[a-z][a-z0-9_.]{1,63}$`. The fault is in the pattern of P05, not in the screen: the pattern gains `-` there (design, spec scenario "Every permission of the catalogue" and task 4.3 of `pos-cloud-operator-directory`), and this change adds a test that every permission it can send matches that pattern. Why it was not seen before: the curl run of step 8 put roles of two permissions and the E2E fake service validates nothing; task 8.1 now says the bodies are the real ones, and the step 8 report carries the correction. The two base roles that do not hold the permission (`cashier`) were created; `supervisor` and `manager` fail until the service is fixed and released.
