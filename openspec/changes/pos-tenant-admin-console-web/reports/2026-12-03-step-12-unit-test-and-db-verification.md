# Step 12: unit tests and database state (pos-tenant-admin-console-web)

Worktree `CC_SUIT_TENANT_ADMIN` on branch `factory/021-pos-tenant-admin-console-web`, Node 22.22.3, Docker project `job021-tadmin` (ports 55434 and 56434).

## Baseline (12.1)
Database after `db:up` and `db:migrate`, before any E2E data (`/tmp` script `counts.sh`, run as superuser through the container):
`databasechangelog` 21 rows; every unit table (`store`, `terminal`, `tenant_ref`, `store_event`, `terminal_event`, the audit tables, `fleet_*`, `enrolment_attempt`, `source_lockout`, `terminal_pin_lookup`, `processed_event`, `rejected_event`) 0 rows; roles `tadmin_app`, `tadmin_enrol`, `tadmin_migrator`, `tadmin_relay`.
Root baseline run (`npm run verify`, started while `web/` was being scaffolded): 1278 passed, 18 skipped, 1 failed. The one failure was `tests/scaffold/no-angular.test.ts` ("no angular.json anywhere"), caused by the new `web/angular.json`; the test was updated in this change (see deviations).

## Results
| Run | Command | Result |
|---|---|---|
| Web unit tests | `cd web && npm run test:unit` (`ng test --no-watch`, Vitest 4.0.18, 2 workers) | 26 files, 230 tests passed, 0 failed, 0 skipped, no unhandled errors (3 repeated runs) |
| Web script tests | `npm run test:scripts` (`node --test`) | 26 passed, 0 failed |
| i18n and source guards | `npm run check:i18n` | catalogues and templates consistent; no URL literal, console call or stray storage access |
| Core drift | `npm run check:core-drift` | own manifest equal (29 files); siblings `CC_SUIT_ADMIN/web`, `CC_SUIT_MAESTRA/web` absent, warning only |
| Web verify | `npm run verify` | lint, test, build, `check:build` all exit 0; initial bundle 318.45 kB raw, 100.1 kB gzip (budget 500 kB) |
| Root verify | `npm run verify -- --maxWorkers=2` | exit 0. Unit: 101 suites passed, 1290 passed, 18 skipped. DB: 71 suites, 787 passed. `check:web-isolation` ok |

An earlier web verify failed with 2 unhandled errors in `terminals.section.spec.ts` (an unmocked `api.get`); fixed and re-run green.

## Post-test state (12.4)
After the E2E and curl runs and `npm run e2e:teardown` (`db:reset`), the counts equal the baseline: `diff` of the two count files is empty.

## Scenario mapping (11.2)
| Capability and requirement | Tests |
|---|---|
| console-sign-in: tenant sign-in, wrong credentials, suspended, disabled submit, required fields, alias remembered | `auth/sign-in.page.spec.ts`, `auth/issuer.api.spec.ts`, `auth/no-secret-leak.spec.ts`, E2E `errors.spec.ts` (wrong credentials, suspended) |
| console-sign-in: refresh on 401, concurrent 401s, refresh fails, token only to configured APIs, reload keeps session | `core/auth/auth.spec.ts`, `app.spec.ts`, E2E `session.spec.ts` (expired token, invalid refresh) |
| console-sign-in: sign-out, guarded routes, deep link, signed-in user on `/sign-in` | `core/auth/auth.spec.ts` (guards), `shell/shell.page.spec.ts`, E2E `session.spec.ts` (sign-out and Back, deep link) |
| console-sign-in: role-aware controls, 403, tokens never exposed | `stores/*.spec.ts`, `terminals/terminals.section.spec.ts`, `fleet/fleet-settings.page.spec.ts`, `auth/no-secret-leak.spec.ts`, E2E `errors.spec.ts` (read-only user) |
| console-foundation: config loader, full-page error, i18n, error mapper, request state, toasts, a11y basics, URL guard | `core/config`, `core/i18n`, `core/errors`, `core/state`, `core/toast` specs, `scripts/*.test.mjs`, E2E `a11y.spec.ts` |
| store-management-ui: list, empty, filter, paging, create, rename, close, conflicts, limits | `stores/*.spec.ts`, E2E `main-flow.spec.ts`, `errors.spec.ts` (limits, stale version) |
| terminal-management-ui: list, create, show-once PIN, reissue, rename, retire, unknown result after a network failure | `terminals/*.spec.ts`, E2E `main-flow.spec.ts`, `errors.spec.ts` |
| fleet-dashboard-ui: four states, reasons, open a store, price sequence behind, signing level, last seen | `fleet/fleet-dashboard.page.spec.ts`, `fleet/fleet-reasons.spec.ts`, `fleet/status-dot.component.spec.ts`, E2E `fleet.spec.ts` |
| fleet-dashboard-ui: loading, errors, old data, backoff, interval, hidden tab, no overlap, stop on leave | `fleet/fleet-refresh.controller.spec.ts`, `fleet-dashboard.page.spec.ts`, E2E `fleet.spec.ts` (hidden tab, failed refresh), `zz-resilience.spec.ts` (real backend stop) |
| fleet-dashboard-ui: settings, empty and grey states, keyboard, tablet width | `fleet/fleet-settings.page.spec.ts`, `fleet-dashboard.page.spec.ts`, E2E `fleet.spec.ts` (Enter, 768 px, axe) |

Not measured by a test: contrast ratios (Tailwind palette chosen for AA; axe `color-contrast` passes on the pages visited) and the design token test named in W7 was replaced by axe.
