# Tasks: MFL fiscal console web (M13)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time. Angular conventions: standalone components, signals, no `@NgModule`, Tailwind v4, Vitest, `shared/ui` components, es-CL and en catalogues, loading states, visible errors with retry, disabled buttons during requests.
Target repo `../CC_SUIT_MFL`, folder `web/`, agent `cc-mfl-agent` (frontend conventions of the three Phase 1 consoles), lane L14, wave 3. Owned paths: `web/src/app/features/**`, `web/src/assets/i18n/**`, `web/e2e/**`.
Reports go to `openspec/changes/pos-mfl-fiscal-console-web/reports/` of the specs workspace.
No Docker, no database. No lane runs Playwright: specs are written, type-checked and listed here, and run by P23 in wave 6. Jest does not apply (`web/` uses Vitest, `npm run web:test`). Ports: dev server 4204 (`FISCAL_CONSOLE_PORT`), fake API 3400 and 3403 from `FISCAL_CONFIG_PORT` and `OUTBOX_PORT`, all `127.0.0.1`; check `lsof -i` first. No lockfile commit from the lane: `web/package-lock.json` and `web/package.json` are lane 0B's; this change adds no dependency to `web/` itself (own package in `web/e2e/` carries `@playwright/test`, `@axe-core/playwright`, `js-yaml`, `ajv`; report them).
Key hygiene: no certificate, CAF, token or passphrase in any file; test values are generated at run time; Playwright `trace`, `video`, `screenshot` off.
Frozen inputs read only: E7b OpenAPI files and examples, E6 shell; `core/`, `shared/ui/`, `app.routes.ts`, `public/config.json`, `scripts/**`, `web/package.json` are not edited; a need there is a finding for the orchestrator (AGENTS.md section 7).
Test and fixture paths without a prefix are relative to `web/`.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the factory worktree branch (`factory/027-L14`) or create `feature/pos-mfl-fiscal-console-web` from the wave base (branch `mfl1/l14` of the MFL run 1 worktree)
- [x] 0.2 Verify `git branch --show-current` and a clean `git status`
- [x] 0.3 Confirm the shell is merged: nine area stubs, `shared/ui`, `core/config` exposing `fiscalConfigBaseUrl` and `outboxBaseUrl`, the auth claims accessor (OQ-M13-2); if the claims accessor is missing, stop and report finding F-2 (claims accessor `TokenStore.claims()` present; `core/config` does NOT expose `fiscalConfigBaseUrl` and `outboxBaseUrl`: finding F-1 in the step-14 report; the feature reads one injection token `CONSOLE_ENDPOINTS`)
- [x] 0.4 Confirm the E7b files exist: the five YAML files, 74 operations, the success examples (`examples/<operationId>.success.json`) and the error examples (`examples/errors/` of fiscal-config; the outbox has none), `error-codes.v1.json`; run `npm run check:i18n` and `npm run web:test` green on the skeleton (baseline Vitest 103 tests passed at the start)

## 1. API layer

- [x] 1.1 Write failing test `features/_api/generated.stale.test.ts` (header hashes equal the YAML hashes; one-byte change fails; absent folder warns) (form: `node --test web/e2e/checks/contract.test.mjs`, the Angular runner has no Node types; headers `// source-sha256:` in `_api/generated/*.ts`; openapi-typescript@7.13.0)
- [x] 1.2 Generate the types with `npx openapi-typescript@7` (pin the exact version in the report) into `features/_api/generated/`, with the hash header added by a throwaway script (not committed); make 1.1 pass (`npx openapi-typescript@7.13.0`; 4 files committed, each with the source SHA-256 header)
- [x] 1.3 Write failing inventory test: the client has the 50 operation ids of `design.md` D1 and none of the other 24 (74 in all); runs as `node --test "checks/*.test.mjs"` in `web/e2e` because `ng test` bundles specs for the browser and has no Node types (the same applies to 1.1, 1.8 and 2.1); counts 26, 11, 13 (`web/e2e/checks/contract.test.mjs`; the typed client is `ConsoleHttp.call(operationId, args)` behind `FiscalConfigApi` and `OutboxApi`, one table `OPERATIONS` of 50 entries)
- [x] 1.4 Write the interceptor tests (bearer only to the two configured origins, correlation id, base URLs); implement `FiscalConfigApi`, `OutboxApi` and the interceptor (`_api/console-http.spec.ts`; the bearer is added by the shell interceptor; the client never sets it, outbox origin is finding F-1)
- [x] 1.5 Write failing tests for `ETag` and `If-Match` (five writes), the 412 dialog with preserved form text, 428 never shown, `Idempotency-Key` reuse on retry and renewal after success, double-click guard; implement `ConcurrencyStore`, `IdempotencyIntent` (`console-http.spec.ts`, `legal-entities.spec.ts`, `alerts.spec.ts`, `outbox.spec.ts`; `ConcurrencyStore`, `IdempotencyIntent`, `RequestState` as the in-flight guard)
- [x] 1.6 Write failing tests for `Page<T>` and "Load more", filters in the URL without cursors; implement the pagination helper
- [x] 1.7 Write failing tests for `ApiError` parsing (envelope, `NETWORK`, `INVALID_RESPONSE`), the retry classes, validation pointer mapping, suspended tenant banner, unknown code fallback; implement the error panel binding with `shared/ui/error-panel`
- [x] 1.8 Write failing tests for `permissions.ts` (39 cells, 17 true, every `x-permission` among the 13 names) and `Permissions.can`; implement (matrix in `web/e2e/checks/contract.test.mjs`, `Permissions.can` in `_shared/shared.spec.ts`)
- [x] 1.10 Write failing tests for the area frame: a banner states a non-production environment (any legal entity not in `production`, source `listLegalEntities` behind the fake; the M12 certificate environment guard replaces the source later) and the suspended tenant banner; implement `AreaFrameComponent` and `EnvironmentStatus` in `features/_shared/` and wrap every area route in it (spec gap found by the lane brief, added before coding)
- [x] 1.9 Write failing tests for the secrecy rules (storage scan, field hygiene, size check, code once); implement the shared `SecretFileField` and `OneTimeCodeModal` components with the clearing in `finally` (`SecretFileFieldComponent`, `OneTimeCodeModalComponent`; tests in `_shared/shared.spec.ts`, `certificates.spec.ts`, `caf-leases-ledger.spec.ts`)

## 2. i18n catalogue

- [x] 2.1 Write failing test: `errors.<CODE>` exists in both catalogues for the 60 codes and the 3 item codes; `status.*` keys exist for every enum value used; both catalogues have the same keys; `npm run check:i18n` green (`web/e2e/checks/i18n.test.mjs`: 62 distinct codes, `NETWORK`, `INVALID_RESPONSE`, `status.*` from `checks/status-enums.json`)
- [x] 2.2 Write the keys as each area is built (areas, `errors`, `status`, `common`); keep keys sorted; messages say what happened and what to do

## 3. legal-entities

- [x] 3.1 Write failing component tests: list states (loading, empty, error, content), load more, create with idempotent retry, duplicate tax id field error, edit with 412, country refusal, binding history order and no edit, and the three issuer scenarios of A-18 (fields shown and edited with `acteco` bounds, Chile required marks that do not block saving, bind refused with `details.missing` listed per field with focus links); i18n keys for the six fields and `errors.issuerFieldMissing` in `es-CL` and `en`
- [x] 3.2 Implement the area (`legal-entities.routes.ts`, list, form with the issuer data section, `issuerRequirements.CL`, store binding with the missing-field report, history); make pass

## 4. certificates and rotations

- [x] 4.1 Write failing tests: only the 20 metadata properties rendered, days to expiry warning, import dialog (file, passphrase hygiene, `wrong_passphrase` message, size limit), retire and revoke confirmations with the issuer note, rotation start form, rotation progress with counts and cloud state
- [x] 4.2 Implement certificates and rotations; make pass

## 5. caf, leases, ledger

- [x] 5.1 Write failing tests: CAF list counts and expiry help text, CAF import; lease grant (capacity link to alerts), revoke confirmation; ledger summary footer sum check and the inconsistency warning, entries filters, annul dialog with the conflict list and the legal notice
- [x] 5.2 Implement the three areas; make pass

## 6. alerts

- [x] 6.1 Write failing tests: list and filters, acknowledge twice and `ALERT_STATE_CONFLICT`, settings with `If-Match`, null as "profile default", pointer errors
- [x] 6.2 Implement; make pass

## 7. outbox

- [x] 7.1 Write failing tests: summary cards and `hh:mm` age, polling with a fake clock (3 requests in 65 seconds, none while hidden, stop after 3 failures), documents filter, detail with attempts and no content, retry control states for all 8 statuses, settings ranges and the fail-closed text
- [x] 7.2 Implement; make pass

## 8. in-doubt and pairs

- [x] 8.1 Write failing tests: items list, check status (rate-limit message, `NO_TRACK_ID`), manual resolution rules (note 9 and 10 characters, reference required for `accepted`, confirmation text), already-resolved reload; pairs side by side, options, proposal, kept chooser, AN-1 typed confirmation in both languages, `DOCUMENT_ALREADY_SUBMITTED` preselecting AN-2, `OPTION_NOT_OFFERED` reload, AN-2 closing form
- [x] 8.2 Implement; make pass

## 9. provisioning

- [x] 9.1 Write failing tests: code create and one-time modal (DOM and state scan after close), code list without text, `STORE_NOT_BOUND` link, instances list and detail, revoke dialog effects list, environment page, switch dialog gating (reason, checkbox, typed word, prerequisites from `details.missing`), `PRODUCTION_BLOCKED` message
- [x] 9.2 Implement; make pass

## 10. Fake API

- [x] 10.1 Write failing tests for `e2e/fake-api/server.mjs`: 74 routes (run with `node --test "fake-api/*.test.mjs"` in `web/e2e`), example validation, bad body 422, 412 and 428, idempotency replay and 409, `X-Fake-Error`, `X-Fake-Delay`, loopback binding, port in use, secret scan of examples
- [x] 10.2 Implement the server and the reset endpoint; make pass

## 11. Playwright specs (written, not run)

- [x] 11.1 Create `e2e/package.json` and `e2e/playwright.config.ts` (`trace`, `video`, `screenshot` off, one worker, no retries) and the support helpers (`failNext(code)`, `session(role)` with a token built at run time by the helper)
- [x] 11.2 Write the 24 spec files of `design.md` D5, one at a time, each type-checked
- [x] 11.3 Run `npx playwright test --list` and record 24 files and the test count; do not run the tests; confirm no secrets or credentials in the specs (scan) (`playwright test --list`: 24 files, 42 tests, not run; e2e dev dependencies installed without a lockfile: `@playwright/test`, `@axe-core/playwright`, `ajv`, `js-yaml`, plus `@types/node` and `typescript`)

## 12. Build, CSP and refactor

- [x] 12.1 Run `npm run web:build` and `npm run check:web-build` (CSP meta once, no `unsafe-eval`, `connect-src` unchanged by this change); run `npm run check:core-drift` (build ok, CSP meta once, no `unsafe-eval`; `check:core-drift` only warns: sibling repository not found, `core/` untouched)
- [x] 12.2 Refactor: remove duplication between areas (list page base, confirm-with-note dialog) inside `features/_shared/`; run `npm run web:test`, `npm run check:i18n`, `scripts/check-lane-ownership.mjs L14`

## 13. Review and Update Existing Unit Tests (MANDATORY)

- [x] 13.1 List the tests that exist after the groups above and map each to a scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones (table in `reports/2026-12-25-step-14-unit-test-and-db-verification.md`)
- [x] 13.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name or on a `GIT_*` variable (tests that run `git` drop every `GIT_*` variable from the child environment)
- [x] 13.3 Mutation spot check: break the behaviour named in the first scenario of each spec (one line each) and confirm the matching test fails; restore

## 14. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 14.1 Prepare: no database is used by this change; record that in the report and capture `git status` and the lockfile hash as the baseline
- [x] 14.2 Run the targeted tests of this change first (`npm test -w <workspace> -- --maxWorkers=2`) and record passed, failed and skipped (see the report: Vitest 189 passed, 9 failed in the shell placeholder test; node tests 21 passed)
- [ ] 14.3 Run `npm run verify` of `../CC_SUIT_MFL` (Jest `--maxWorkers=2`, Docker steps through the slot script) and record totals, runtime and flaky tests (NOT DONE in lane l14: `npm run verify` starts Docker steps; the web gate commands ran instead, see the report)
- [x] 14.4 Verify the post-test state equals the baseline; restore and document any difference (lockfile hashes equal the baseline)
- [x] 14.5 Confirm no container or volume of the project was started (no container started)
- [x] 14.6 Write the report `openspec/changes/pos-mfl-fiscal-console-web/reports/YYYY-MM-DD-step-14-unit-test-and-db-verification.md` in the specs workspace (template of `docs/openspec-tasks-mandatory-steps.md`: commands, results, pre and post state, cleanup) (`reports/2026-12-25-step-14-unit-test-and-db-verification.md`)
- [x] 14.7 Mark this step complete only after the tests pass and the report exists (F-2 resolved by the orchestrator: Vitest 204 passed, 0 failed)

## 15. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: the only HTTP servers of this change are the fake API (`web/e2e/fake-api/server.mjs`, ports 3400 and 3403) and the dev or built console (port 4204). The services come later.

- [x] 15.1 Start the fake API (`FISCAL_CONFIG_PORT=3400 OUTBOX_PORT=3403 node web/e2e/fake-api/server.mjs`) after `lsof -i` checks
- [x] 15.2 `curl -i http://127.0.0.1:3400/v1/legal-entities` returns 200 with the example list; `curl -i -X PATCH .../v1/legal-entities/<id>` with no `If-Match` returns 428, with a stale one 412; `curl -i -H "X-Fake-Error: TENANT_SUSPENDED" http://127.0.0.1:3400/v1/leases` returns 403 with the envelope
- [x] 15.3 `curl -i -X POST http://127.0.0.1:3400/v1/legal-entities -H "Idempotency-Key: <uuid>"` twice with the same body: the second has `Idempotency-Replayed: true`; with another body: 409
- [x] 15.4 `curl -i http://127.0.0.1:3403/v1/outbox/summary` returns 200; a body with an unknown property to `POST /v1/outbox/in-doubt/<id>/resolutions` returns 422
- [x] 15.5 Serve the built console (`web/dist/**/browser`) and `curl -s http://127.0.0.1:4204/ | grep -c Content-Security-Policy` prints 1; stop the servers; record commands and statuses (no tokens) in the report

## 16. E2E Testing with Playwright MCP

- [x] 16.1 Record in the report: the Playwright specs are written and listed here (24 files), and **run by P23 in wave 6**, because no lane runs Playwright in parallel (`parallel-plan.md` section 1). Mark this step N/A for execution in this lane with that reason (N/A for execution: Playwright runs in P23)
- [x] 16.2 Instead run the component and unit tests (`npm run web:test`) including the axe-free accessibility unit checks (labels, roles, focus return, keyboard activation of dialogs) and record the totals; confirm no trace, video or screenshot files exist under `web/e2e`

## 17. Update Technical Documentation (MANDATORY)

- [x] 17.1 Update `web/e2e/README.md` (how to run the fake API and the specs, the 24-spec list, scenario switches) and a console section in `web/src/app/features/README.md` (areas, operations, secrecy rules); the shell README belongs to lane 0B with commands copy-pasted from a green run
- [x] 17.2 Update `design.md` of this change where the build found a difference, and list in the report every port, contract or path the build needed that no S-1 contract or owned path provides (do not add it; AGENTS.md section 7)
- [x] 17.3 Run `openspec validate pos-mfl-fiscal-console-web --strict` in the specs workspace and record the output; run `scripts/check-lane-ownership.mjs <lane>` in `../CC_SUIT_MFL` before the last commit (`openspec validate pos-mfl-fiscal-console-web --strict`: valid; `check-lane-ownership L14`: 110 paths, 0 outside)
