# Step 7: unit tests, database state and scenario map (tenantadmin-pos-operators-screen)

Status: section 1 (task 6.2) written 2026-12-22; the sections of tasks 6.3 and 7.x are added when those steps run.

Paths: `FE/` = `CC_SUIT_TENANT_ADMIN/frontend/src/app/` (worktree `.factory-worktrees/pos-operators-screen`, branch `feature/tenantadmin-pos-operators-screen`), `ADMIN/` = `CC_SUIT_ADMIN/backend/src/provisioning/` (branch `feature/admin-console-pos-origin`). Test titles are shortened to their distinctive part.

## 1. Scenario map (task 6.2)

35 scenarios of two specs.

### tenant-console-operators (26)

| Scenario | File | Test |
|---|---|---|
| Customer with the service | `FE/shell/sidebar.component.spec.ts`, `FE/operators/operators.routes.spec.ts` | adds the Operators entry only when the console knows the address; opens the list at /operators for a tenant administrator of a customer with the service |
| Customer without the service | same files | has a labelled navigation with exactly Stores and Fleet; sends a visit to the stores when the console has no address |
| First page and more | `FE/operators/operators.page.spec.ts` | pages 120 operators as 50, 50 and 20 and then offers no more; loads more with the cursor, appends without repeats |
| Inactive operators | `operators.page.spec.ts` | asks for the page of 50 and filters by state, reloading the list; renders a table ... one row per operator (badge Inactivo) |
| No role yet | `operators.page.spec.ts` | with no role at all, points to the base roles and disables the creation with its reason |
| Created | `FE/operators/operator-form.dialog.spec.ts` | sends one POST with the name, roles, stores and PIN, and emits the operator without the PIN |
| Weak PIN | `pin-fields.component.spec.ts`, `operator-form.dialog.spec.ts`, `pin-rules.spec.ts` | refuses the PIN 1111 and 123456 and says why; refuses an empty name, no role and a weak PIN |
| The service refuses the PIN | `operator-form.dialog.spec.ts`, `pos-error-text.spec.ts` | stays open and says the reason when the service refuses the PIN, and empties the PIN fields |
| Limit reached | `operator-form.dialog.spec.ts` | says the customer reached its limit |
| Edited | `operator-form.dialog.spec.ts` | sends only the changed members with the version it read |
| Concurrent change | `operator-form.dialog.spec.ts` | keeps what was typed, reloads and shows the current values on a version conflict |
| PIN reset | `FE/operators/reset-pin.dialog.spec.ts` | sends only the PIN when only the PIN is typed; keeps the PIN in no storage, no console output and no emitted value |
| Deactivate | `operators.page.spec.ts` | deactivates once on confirmation, reloads the list and says it in a notice |
| Already inactive | `operators.page.spec.ts` | reactivates an inactive operator the same way; the service answers with the state and no error is shown |
| A role is saved | `FE/operators/role.dialog.spec.ts` | saves the role with a PUT: the permissions as a list and the five limits as decimal strings |
| Bad limit | `role.dialog.spec.ts`, `permissions.spec.ts` | refuses the limit -5, abc, 1,5 and says why |
| Base roles | `FE/operators/roles.page.spec.ts`, `base-roles.spec.ts` | creates the three base roles in order and reloads the list |
| Out of range | `roles.page.spec.ts` | refuses 0, 721, 72.5, empty, abc, -3 and sends nothing |
| Dialog closed | `operator-form.dialog.spec.ts`, `reset-pin.dialog.spec.ts`, `pin-fields.component.spec.ts` | empties the PIN fields when the request succeeds; empties the fields when the dialog is closed without sending; empties every field when it is told to |
| Token on the service call | `FE/operators/pos-http.spec.ts` | sends the bearer token to the origin of the service and nowhere else |
| Expired token | `pos-http.spec.ts` | on a 401 asks for one refresh and repeats the request once with the new token |
| Refresh fails | `pos-http.spec.ts` | ends the session when the refresh fails, and gives the caller the 401 |
| Service down | `operators.page.spec.ts`, `roles.page.spec.ts` | shows the unavailable panel with the host of the service and retries |
| No permission | `operators.page.spec.ts`, `role.dialog.spec.ts`, `roles.page.spec.ts`, `pos-error-text.spec.ts` | keeps the confirmation open and says why when the service refuses; says why the service refused, and keeps what was typed |
| Both languages | `frontend/scripts/check-i18n.mjs` (`npm run check:i18n`) | catalogues and templates are consistent |
| Keyboard | `FE/operators/operators.a11y.spec.ts` | closes a dialog on Escape; names a dialog by its heading; native buttons and links; the focus return is the shared `ui-dialog` (its own spec) |

### tenant-console-pos-service-origin (9)

| Scenario | File | Test |
|---|---|---|
| Valid address | `FE/operators/pos-origin.spec.ts` | accepts `https://pos.dealer.nexia.cl/` as `https://pos.dealer.nexia.cl` |
| Not acceptable | `pos-origin.spec.ts` | refuses http, ftp, empty, a path, a query, credentials, and a file that is not JSON |
| Absent | `pos-origin.spec.ts`, `pos-origin.wiring.spec.ts` | stays null when the key is absent; the start-up reads config.json once and keeps the key |
| Release with pos-sync | `ADMIN/steps/stack-steps.test.ts` | writes the address of the POS service in config.json when the release names pos-sync; allows the origin of the POS service in the CSP |
| Release without pos-sync | `stack-steps.test.ts` | points the console at the API of the customer and allows only that origin in the CSP (the tests of before, unchanged) |
| The catalogue console | `stack-steps.test.ts` | does not give the catalogue console the POS service, even for a release that names it |
| Adding pos-sync | `ADMIN/release-update/plan.test.ts`, `preview.test.ts` | plans the data unit, its migration, the console and its stack for a pos-sync change; adds the pos-sync unit to a customer whose release did not name it |
| New console version | `plan.test.ts`, `stack-steps.test.ts` | covers all 31 non-empty combinations (a `web` change lists `tenant-admin-web`); the step writes the key when the manifest names pos-sync |
| Repeating the step | `stack-steps.test.ts` | deploys the same parameters when the step runs again with the same release |

### Tests added by 6.2

- `FE/operators/operators.page.spec.ts`: "pages 120 operators as 50, 50 and 20".
- `ADMIN/steps/stack-steps.test.ts`: "deploys the same parameters when the step runs again with the same release".

## 2. Mutation spot check (task 6.3)

Each mutation was applied by hand to one source file, the spec that must catch it was run, the file was restored from a copy and the md5 of the six files compared (identical before and after). The suite failed each time.

| Mutation | File changed | Failing tests |
|---|---|---|
| Let a path leave the service (the path check of `PosHttp` removed) | `FE/operators/pos-http.ts` | 17 tests of `pos-http.spec.ts`, among them "refuses a path that could leave the service" |
| Keep the PIN after the fields are cleared (`pin` not emptied by `clear()`) | `FE/operators/pin-fields.component.ts` | "empties every field when it is told to, and keeps no value afterwards" |
| Show the section without the address (guard always true) | `FE/operators/pos-origin.guard.ts` | "sends the visit to the stores when there is no address" and "... not acceptable" |
| Drop `If-Match` on an edit | `FE/operators/operators.api.ts` | "changes only the members it is given, with If-Match" |
| Write the POS origin when the manifest does not name `pos-sync` | `ADMIN/steps/stack-steps.ts` | 3 tests of the web stack (the config.json and CSP expectations of before) |
| Leave `tenant-admin-web` out of the `pos-sync` plan | `ADMIN/release-update/plan.ts` | 10 tests of `plan.test.ts` (the 31 combinations and the explicit lists) |

## 3. Baseline, test runs and state (tasks 7.1 to 7.4)

Node 22.22.3. The frontend has no database: its tests use a fake HTTP backend. The only database is the one of ADMIN, a Docker project of mine (`admin-pos-operators-screen`, `npm run db:up`, `db:reset`).

| Item | Result |
|---|---|
| Baseline (7.1) after `db:reset` | database `cc_admin`, roles `admin_app_platform`, `admin_app_tenant`, `admin_migrator`; 26 changesets applied; every table of the tests at its seed count (`plan` 1, `country_profile` 1, `entitlement_definition` 4, `plan_entitlement` 4, the rest 0) |
| Baseline of the code before this change | frontend `npm run verify` green, 36 files, 317 tests; ADMIN unit 1806 passed, 4 skipped |

### Targeted (7.2)

| Suite | Passed | Failed | Skipped |
|---|---|---|---|
| frontend `src/app/operators/**` and the sidebar, routes and app specs | 262 | 0 | 0 |
| ADMIN `stack-steps` unit | 84 | 0 | 0 |
| ADMIN `src/provisioning/release-update` unit | 80 | 0 | 0 |
| ADMIN database: engines, update handlers, update tables, full run, database step | 104 | 0 | 0 |

### Broader (7.3)

| Suite | Result |
|---|---|
| frontend `npm run verify` (lint with the type check of the E2E files, script tests, 54 files and 588 unit tests, `check:i18n`, `check:sources`, `check:design-tokens`, build, `check:build`) | exit 0, 43 s; initial bundle 34.9 kB gzip; `check:core-drift` only warns that the manifest of the sibling console is not in this worktree layout; `core` and `shared/ui` are byte-identical to the base |
| ADMIN unit | 1811 passed, 4 skipped (1 suite skipped), 33 s; `tsc` and `eslint src` clean |
| ADMIN database, the whole project (`npm run test:db` equivalent, `--runInBand`) | 70 suites, 894 passed, 0 failed, 756 s |

### State after the tests (7.4)

The same snapshot of databases, roles, schemas and row counts after all runs equals the baseline (`diff` empty). The two containers of the project were stopped afterwards (`docker stop`, no removal).

## 4. Status of the step

7.1 to 7.4 done. Nothing outside this change was found failing in either repository.
