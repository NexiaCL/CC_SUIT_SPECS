# Step 14 report: M13 fiscal console web (MFL run 1, lane l14)

Worktree `.factory-worktrees/mfl1/l14/CC_SUIT_MFL`, branch `mfl1/l14`, base `a0a1653`. Date 2026-12-25. No database, no Docker, no AWS call, no push.

## 14.1 Baseline (before and after)

No database is used. Lockfile hashes (first 16 hex of SHA-256), unchanged at the end: `web/package-lock.json` 5ef10ad5ecfba8ca, root `package-lock.json` 13899ca6eb9c6170. `git status` clean after each commit. The only untracked-by-design differences are the gitignored `web/dist` (build output) and `web/e2e/node_modules` (own package, installed with `--no-package-lock`, no lockfile written). 14.5: `docker ps` shows no container of this lane; none was started.

## 14.2 and 14.3 Commands and real results

| Command | Result |
|---|---|
| `npm run web:test` (script tests, then Vitest) | script tests 42 passed; Vitest 24 files, 198 tests: **189 passed, 9 failed** (see below) |
| `cd web/e2e && npm run test:fake` (`node --test`) | 21 passed (12 fake API, 9 contract checks), 0 failed, 0 skipped |
| `npm --prefix web run lint` | clean (0 errors, 0 warnings) |
| `npm run web:build` | ok; `npm run check:web-build`: "ok, initial bundle 103.1 kB transferred (gzip)" |
| `npm run check:i18n` (also `check:sources`) | catalogues and templates consistent; no URL literal, console call or storage access outside owners |
| `npm run check:core-drift` | **warning, not a pass**: sibling `CC_SUIT_TENANT_ADMIN/web` not found, 0 files compared; this lane did not touch `core/` or `shared/ui/` |
| `npm run check:ownership` | "10 lanes checked: schema valid, no same-wave overlap, orchestrator self-run clean" |
| `node scripts/check-lane-ownership.mjs L14 --base a0a1653` | "L14: 110 paths checked, 0 outside" |
| `npm run check:no-key-deps`, `check:secrets` | ok |
| `npx playwright test --list` (in `web/e2e`) | 42 tests in 24 files; not run |
| `npm run verify` | **not run**: it starts Docker steps; this lane's gate is the commands above |

The 9 Vitest failures are all `src/app/app.routes.spec.ts` "/<area> activates its lazy placeholder page" (one per area). That shell test, owned by lane 0B and outside L14, expects the shell placeholder (`[data-area-title]`, `[data-area-not-built]`); M13 replaces the placeholders by design. Request to the orchestrator: change that `it.each` to assert the area renders `[data-title]` (or drop it). Nothing else fails. Step 14.7 stays open until that file is updated.

Packages installed in `web/e2e` (own package, no lockfile committed): `@playwright/test`, `@axe-core/playwright`, `ajv`, `js-yaml`, `@types/node`, `typescript` (the last two beyond the four named in the task). `openapi-typescript@7.13.0` was run through `npx` for the generated types and is not a dependency. `web/package.json` and `web/package-lock.json` were not touched.

## 15 Manual checks (fake API on 3400 and 3403, static console on 4204, all 127.0.0.1; `lsof` free before, free after)

`GET /v1/legal-entities` 200; `PATCH /v1/legal-entities/<id>` without `If-Match` 428, with `If-Match: "99"` 412; `X-Fake-Error: TENANT_SUSPENDED` on `/v1/leases` 403 with the envelope; `POST /v1/legal-entities` with one `Idempotency-Key` twice: 201 then 201 with `Idempotency-Replayed: true`, another body 409; outbox `GET /v1/outbox/summary` 200; a resolution body with an unknown property 422; `curl http://127.0.0.1:4204/ | grep -c Content-Security-Policy` prints 1, `unsafe-eval` count 0. No token or secret appears.

## 13.1 Scenario to test map

| Scenario (spec) | Test file |
|---|---|
| api-client: Fresh, Stale, Absent folder | `web/e2e/checks/contract.test.mjs` |
| api-client: Inventory (50, 26+11+13), operation facts | `web/e2e/checks/contract.test.mjs` |
| api-client: Base URLs, correlation id, no bearer set by the client | `_api/console-http.spec.ts` |
| api-client: If-Match sent (five writes), ETag kept, same key on retry, parse envelope, NETWORK, INVALID_RESPONSE | `_api/console-http.spec.ts` |
| api-client: Conflict (412 keeps text), Double click | `legal-entities/legal-entities.spec.ts`, `outbox/outbox.spec.ts`, `alerts/alerts.spec.ts` |
| api-client: Catalogue coverage | `web/e2e/checks/i18n.test.mjs` |
| api-client: Validation mapping, Missing issuer data (A-18), Suspended tenant, Unknown code, Retry | `legal-entities.spec.ts`, `_shared/shared.spec.ts`, `_shared/area-frame.spec.ts` |
| api-client: Matrix (39 cells, 17 true, 13 names) | `web/e2e/checks/contract.test.mjs`, `_shared/shared.spec.ts` (Permissions) |
| api-client: Auditor | `features/accessibility.spec.ts` (read-only roles, 11 pages), `certificates.spec.ts`, `caf-leases-ledger.spec.ts` |
| api-client: Storage scan, Field hygiene, Size check, Code once | `certificates/certificates.spec.ts`, `caf-leases-ledger.spec.ts`, `_shared/shared.spec.ts`, `provisioning/provisioning.spec.ts` |
| fiscal-config: States, Load more | `legal-entities.spec.ts`, `_shared/shared.spec.ts` |
| fiscal-config: Filters in the URL | `legal-entities.spec.ts` (status); other filters share `_shared/query.ts` |
| fiscal-config: banner shown and absent (added) | `_shared/area-frame.spec.ts` |
| fiscal-config: entity create, A-18 shown and edited, required marks, bind refused, duplicate tax id, history | `legal-entities/legal-entities.spec.ts` |
| fiscal-config: metadata only, import errors, revoke note, rotation progress | `certificates/certificates.spec.ts` |
| fiscal-config: summary sums, grant and capacity, annul conflict, validity help | `caf-leases-ledger.spec.ts` |
| fiscal-config: Acknowledge, settings validation | `alerts/alerts.spec.ts` |
| outbox: Summary, Polling, Retry rules (8 statuses), No content, Settings ranges | `outbox/outbox.spec.ts` |
| outbox: Check, Resolve, Already resolved | `in-doubt/in-doubt.spec.ts` |
| outbox: AN-1 confirmation (both languages), Submitted extra, Option not offered, Follow-up | `in-doubt/in-doubt.spec.ts` |
| outbox: Code once, Store not bound, Revoke instance, Environment gate, Production confirmation | `provisioning/provisioning.spec.ts` |
| fake: Operation coverage, Bad body, Concurrency and replay, Error switch, No secret, Binding | `web/e2e/fake-api/server.test.mjs` |
| fake: List (24 files, 42 tests), Credentials in specs, Config | `playwright test --list`, scan of `specs/` and `support/`, `playwright.config.ts` |
| fake: Axe, Keyboard, Resilience | `specs/24-accessibility-and-resilience.spec.ts` (written, run by P23); unit side in `_shared/dialog-accessibility.spec.ts`, `accessibility.spec.ts` |

Known gaps, not covered by a unit test: document title and focus update on state change of a list (shell owns the title strategy); a second revoke of an instance showing the same state (server behaviour, left to P23); per-filter URL tests beyond the status filter.

## 13.3 Mutation spot check (one line broken, matching test must fail, then restored)

| Mutation | Result |
|---|---|
| `console-http.ts`: drop the `If-Match` header | 2 tests failed |
| `legal-entity-form.page.ts`: renew the idempotency key on every submit | 1 failed |
| `certificate-detail.page.ts`: remove one of the 20 properties | 1 failed |
| `outbox.page.ts`: poll every 10 s instead of 30 s | 1 failed |
| `pair-detail.page.ts`: do not preselect AN-2 | 1 failed |
| `environment.page.ts`: drop the typed word | 3 failed |
| `environment-status.ts`: invert the non-production test | 2 failed |
| `leases.page.ts`: grant button always enabled | survived; test added afterwards ("keeps the grant button disabled") |
| Stale hash header (one byte in a YAML copy) | `contract.test.mjs` "one-byte change" test proves it names the file |

## Spec bugs found (artifacts edited first, CLAUDE.md section 7)

1. Operation counts: the five contracts hold 74 operations (README: 26 + 21 + 18 + 7 + 2), not 73; the non-console ones are 24, not 23. A console operation is one whose only security scheme is `userToken`: `lookupRegistryKey` accepts `userToken` too but is instance-facing. Fixed in proposal, design D1, the api-client and fake specs, tasks 0.4, 1.3, 10.1.
2. "60 error examples": only fiscal-config has `examples/errors/`; the outbox has none. Fixed in task 0.4 and the scan scenario.
3. Error codes: 60 codes plus the three item codes is 62 distinct (`SCOPE_VIOLATION` is in both). Fixed in design D4 and the catalogue scenario.
4. Gap added: a non-production banner (brief of the lane): requirement and two scenarios in `console-fiscal-config-screens`, task 1.10.
5. Checks that read the OpenAPI files run with `node --test` in `web/e2e`, not in `ng test` (no Node types in the browser bundle). Written next to the tasks and in the fake-and-e2e spec.

## Findings and requests for the orchestrator (no edit made outside the lane)

- **F-1 (blocks outbox against real services and P23 specs 15 to 20)**: `core/config` exposes only `apiBaseUrl`; `public/config.json` already holds `fiscalConfigBaseUrl` and `outboxBaseUrl` but `parseConfig` drops them, and `authInterceptor` adds the bearer only to the `apiBaseUrl` and issuer origins. The console reads both services from `apiBaseUrl` (`features/_api/endpoints.ts`, one injection token). Fix in `core/`: add the two fields to `AppConfig` and both origins to the interceptor set, then change the token factory. Until then outbox calls go to port 3400 and get no bearer.
- **F-2**: update `app.routes.spec.ts` (9 placeholder tests) as described above.
- **F-3**: add `cd web/e2e && node --test "fake-api/*.test.mjs" "checks/*.test.mjs"` to the `web:test` chain (`web/package.json` is not an L14 path).
- **F-4**: `check:core-drift` needs the sibling `CC_SUIT_TENANT_ADMIN/web` to be a pass.
- Instance deliveries summary (spec 9.x): `listInstanceDeliveries` is an instance-facing operation, so the instance detail shows the instance data only.
