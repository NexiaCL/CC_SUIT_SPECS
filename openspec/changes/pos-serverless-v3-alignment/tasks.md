# Tasks: Serverless Framework v3 Alignment

Requirements live in `specs/*/spec.md`; rationale, handler inventory and open questions in `design.md`.
Specs only here: the application code is written when the tasks are applied. TDD in strict order for every
item: write the failing test, implement, refactor. One small step at a time. English only. Read
`openspec/config.yaml` and `docs/openspec-tasks-mandatory-steps.md` before applying.

**Parallel work.** Groups **M** (CC_SUIT_MAESTRA, agent `cc-maestra-agent`), **A** (CC_SUIT_ADMIN, agent
`cc-admin-agent`) and **T** (CC_SUIT_TENANT_ADMIN, agent `cc-tenant-admin-agent`) touch only their own repo,
share no file and can run at the same time on three builders. Task ids carry the group letter (`M1.1`) so the
three lists stay independent. Each group has its own Step 0 and its own mandatory steps, in order. Group **X**
runs after M, A and T are done. Paths in a group are relative to that group's repo. The byte-identical shared
files of `scripts/check-shared-drift.sh` are not edited by any task; if a task seems to need one, stop and
raise it (the drift check must stay at exit 0 in every repo).

**Mandatory steps adapted.** Unit tests and database state: applicable. Manual endpoint testing with curl:
applicable, against the local harness and with `serverless invoke local`. E2E with Playwright: N/A, no UI is
built (reason recorded in each group's report). Reports go in
`openspec/changes/pos-serverless-v3-alignment/reports/`.

## Part M: CC_SUIT_MAESTRA
## M0. CC_SUIT_MAESTRA: Setup, create feature branch (MANDATORY - FIRST STEP)

- [x] M0.1 In `../CC_SUIT_MAESTRA` create branch `feature/pos-serverless-v3-alignment` from `main` (under the Software Factory use its branch and do not create a second one)
- [x] M0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green before any change. Record the baseline test counts
- [x] M0.3 Record the route table size and the current handler list in the report notes (so the parity test can be checked against a known number)
- [x] M0.4 Confirm `src/handlers/api-adapter.ts`, `api.ts`, `consumer.ts`, `store-events.ts`, `profile-load.ts` and `serverless-config.test.ts` exist and note their current tests

## M1. CC_SUIT_MAESTRA: Serverless 3.40 dependency and config test (TDD)

- [x] M1.1 Write the failing config test `src/handlers/serverless-config.test.ts` (extend the existing file in MAESTRA, create it elsewhere; add the `yaml` devDependency if absent) with the scenarios of `serverless-v3-packaging`: `frameworkVersion` is `'3'`, `package.json` `devDependencies.serverless` is exactly `^3.40.0`, runtime `nodejs22.x`, no `stages`, `org`, `app` or `dashboard` key. Run it and see it fail
- [x] M1.2 Add `serverless` `^3.40.0` as a devDependency (`npm install -D serverless@^3.40.0`), commit the lockfile, set the exact range string in `package.json` if npm wrote a different prefix, and confirm `npx serverless --version` reports 3.40.x
- [x] M1.3 Create or edit `serverless.yml`: `service`, `frameworkVersion: '3'`, provider `aws`, `runtime: nodejs22.x`, `region: ${opt:region, 'us-east-1'}`, `stage: ${opt:stage, 'dev'}`, `timeout` and `memorySize` working values (OQ-SA5). Make the first tests pass
- [x] M1.4 Add `.serverless/` to `.gitignore` and `.prettierignore` if missing
- [x] M1.5 Write the failing config tests of the local stage: every `${param:x}` used has a value in `params.local` or `params.default`; `${ssm:` and `${aws:` appear only under `params.<stage>` of a stage that is not `local`; `params.local` placeholders equal the values of `.env.example`; no stage allows `*` origin together with `authorization`
- [x] M1.6 Write `params` for `default`, `local` and `dev`: `dbHost`, `dbPort`, `dbName`, `dbAppUser`, `dbConsumerUser`, `jwksUrl` (`http://127.0.0.1:3100/.well-known/jwks.json` locally), `eventQueueArn`, `corsAllowedOrigins`; the two existing `${ssm:}` passwords move under `params.dev` as `dbAppPassword` and `dbConsumerPassword`. Placeholders for `local` are the local compose values (not secrets); `dev` reads secrets with `${ssm:/cc-suit/maestra/dev/...}`
- [x] M1.7 Run the new tests and `npm run check:secrets`; both must pass

## M2. CC_SUIT_MAESTRA: HTTP API adapter (TDD)

- [x] M2.1 Write the failing adapter tests of `http-api-lambda-adapter` in `src/handlers/api-adapter.test.ts` (extend the existing adapter cases from `serverless-config.test.ts`, moving them here): request mapping, base64 body, absent body, undefined values dropped, encoded path unchanged, response defaults and header precedence, empty body, pass-through statuses 404, 405 with `allow`, 409, 422, 500. Run and see the new cases fail
- [x] M2.2 Extend `src/handlers/api-adapter.ts` only where a case fails (base64 and absent body already work; check `cookies`, multi-value query and empty body); keep it free of routing
- [x] M2.3 Add the types `@types/aws-lambda` as a devDependency and type the adapter with `APIGatewayProxyEventV2` and `APIGatewayProxyStructuredResultV2`, keeping the minimal `HttpApiEvent` as a structural subset so existing tests still compile
- [x] M2.4 Add the sample events `events/get-stores.json`, `events/post-unit.json`, `events/options-preflight.json`, and a test that loads each through the adapter
- [x] M2.5 Refactor: delete any duplicated mapping between `src/http/server.ts` and the adapter (done in the harness group)

## M3. CC_SUIT_MAESTRA: `api` handler and runtime memoisation (TDD)

- [x] M3.1 Write failing tests for `src/handlers/api.ts` with a fake runtime factory: built once over 3 invocations, a rejected start returns 500 `INTERNAL_ERROR` and is retried on the next invocation, no cause text in the body
- [x] M3.2 Implement `handler` (memoised promise cleared on rejection) over the existing router; make the tests pass

## M4. CC_SUIT_MAESTRA: Queue, scheduled and job handlers (TDD)

- [x] M4.1 Write the failing config cases for the functions: inventory equals `api`, `eventConsumer`, `profileLoad`; `eventConsumer` has `ReportBatchItemFailures`, `batchSize` at most 10 and its queue ARN from `${param:eventQueueArn}`; `profileLoad` has no events. Run and see `profileLoad` fail
- [x] M4.2 Declare `profileLoad` (`handler: dist/src/handlers/profile-load.handler`, no events, DB variables like the loader needs) in `serverless.yml`; make the tests pass
- [x] M4.3 Write the failing test that `profile-load.ts` handler with `dryRun: true` writes no row (fake store) and that its report equals the CLI's for the same file; adjust only if it fails
- [x] M4.4 Confirm `src/handlers/consumer.test.ts` and the consumer config tests pass unchanged

## M5. CC_SUIT_MAESTRA: One `httpApi` event per route (TDD)

- [x] M5.1 Write the failing parity test in both directions using `createApi(...)` `.routes` (already in `serverless-config.test.ts`); add the cases for a missing event and an extra event using in-memory copies, and the duplicate method and path case
- [x] M5.2 Run it against the current file: it must pass for the 32 existing events; if a catalogue route has been added on `main` since, add its event (use the script of the next task for the block)
- [x] M5.3 Write `scripts/print-http-api-events.ts` (prints the `httpApi` YAML for `api.routes`, converting `:id` to `{id}`) with a unit test of the conversion; use it, do not generate the file at build time
- [x] M5.4 Add the CORS block (`provider.httpApi.cors`) with origins from `${param:corsAllowedOrigins}` (local value `http://localhost:4202`), methods GET, POST, PATCH, OPTIONS, headers `authorization`, `content-type`, `if-match`, `x-correlation-id`, exposed `etag` and `x-correlation-id`; config tests for the wildcard rule and the local origin; the constant is shared with the harness
- [x] M5.5 Confirm `DELETE` has no event (existing assertion) and that `/v1/stores` still has exactly the two read routes

## M6. CC_SUIT_MAESTRA: Local harness calls the same handler (TDD)

- [x] M6.1 Write the failing harness-parity test: a fixed request set (200, 201, 400, 401, 403, 404, 405, 409, 413, 422) goes to `createHttpServer(handler)` and the same events to `handler`; compare status, headers and body. Run and see it fail
- [x] M6.2 Change `src/http/server.ts` to `createHttpServer(handler)`: build the `APIGatewayProxyEventV2` from the `IncomingMessage` (base64 when the body is not valid UTF-8, `OPTIONS` answered from the shared CORS constant) and write the structured result; delete its private mapping, header and body code
- [x] M6.3 Change `scripts/dev-server.ts` to import `handler`; check `npm run dev` starts on the same port and the curl examples of `openapi/master.v1.yaml` still work
- [x] M6.4 Run `src/http/api.db.test.ts`, `src/http/catalogue/api.db.test.ts` and `isolation.db.test.ts`; they must pass with no edit to their expectations

## M7. CC_SUIT_MAESTRA: Build check and package contents (TDD)

- [x] M7.1 Write the failing script test for `scripts/check-handlers-built.mjs`: given a fixture `dist` and a fixture `serverless.yml`, it reports a missing file and a missing export by function name and exits 1, and exits 0 when all exist
- [x] M7.2 Implement the script and `npm run check:package` (`npm run build && node scripts/check-handlers-built.mjs`); requiring a handler must not open a connection (scenario 'Requiring a handler does not start the runtime')
- [x] M7.3 Write the failing package-content test (it reads `.serverless/cc-suit-maestra.zip` with `unzip -l`, skipped with a clear message when the zip is absent and run by the package task below): handlers and `node_modules/pg` and `node_modules/zod` present; no `web/`, `.local/`, `db/`, `docs/`, `reports/`, `src/`, `tests/`, `test-support/`, `.env*`, `*.test.js`
- [x] M7.4 Set `package.patterns` (D7) and make the content test pass in the package task

## M8. CC_SUIT_MAESTRA: Run `npx serverless package --stage local` and record the output (MANDATORY - AGENT MUST EXECUTE)

- [x] M8.1 Unset every `AWS_*` credential variable in the shell (`env -u AWS_ACCESS_KEY_ID -u AWS_SECRET_ACCESS_KEY -u AWS_SESSION_TOKEN -u AWS_PROFILE`) and set `SLS_TELEMETRY_DISABLED=1`
- [x] M8.2 Run `npm run build && npx serverless package --stage local`; it must exit 0. Do not edit the output; capture it whole
- [x] M8.3 If it asks for AWS credentials or resolves `${ssm:}`: apply the fallback of design D1 (one params file per stage), update the config test, and run again. Record which path was needed (closes OQ-SA8)
- [x] M8.4 Run `npm run check:package` and the package-content test against the produced zip; fix findings
- [x] M8.5 Run `npx serverless print --stage local` and confirm the rendered `httpApi` event count equals the router table size and every function is listed
- [x] M8.6 Write `openspec/changes/pos-serverless-v3-alignment/reports/YYYY-MM-DD-M-serverless-package-local.md` with: commands, full output, exit code, framework version line, zip size, `unzip -l` summary, function list, and the OQ-SA8 finding

## M9. CC_SUIT_MAESTRA: Review and Update Existing Unit Tests (MANDATORY)

- [x] M9.1 Review every test touched by the moved body parsing, the harness change and the new handlers: names state input and expected result, independence from order, no hard-coded secrets
- [x] M9.2 Update the existing `serverless-config.test.ts` expectations that name `frameworkVersion` (none today) and the handler list (add `profileLoad`)

## M10. CC_SUIT_MAESTRA: Run Unit Tests and Verify Database State (MANDATORY)

- [x] M10.1 Start the local database (`npm run db:up && npm run db:migrate`) and capture the pre-test baseline: row counts of every table, `databasechangelog` count, roles present
- [x] M10.2 Run targeted tests: `npx jest --selectProjects unit src/handlers`, then the repo's server tests (`test:db` for the route tests)
- [x] M10.3 Run `npm run verify` (typecheck, lint, check:secrets, check:changelog, shared drift, unit, db) and record totals, runtime and flaky tests
- [x] M10.4 Verify the post-test state equals the baseline; restore with `npm run db:reset` if not and document it
- [x] M10.5 Create `openspec/changes/pos-serverless-v3-alignment/reports/YYYY-MM-DD-M-step-10-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [x] M10.6 Mark this group complete only after the tests pass and the report exists

## M11. CC_SUIT_MAESTRA: Manual Endpoint Testing with curl and invoke local (MANDATORY - AGENT MUST EXECUTE)

- [x] M11.1 Start the database and `npm run dev` (the harness over the Lambda handler); create what the checks need with the dev tooling of the repo
- [x] M11.2 Start the harness and curl: `GET /v1/stores` (200 with a dev token), `POST /v1/units` (201) then clean it up, `GET /v1/presentations/{id}/base-quantity?quantity=...` for an existing fixture, `PATCH` with a stale `If-Match` (409) and without it (428)
- [x] M11.3 Run `npx serverless invoke local -f api --stage local --path events/<sample>.json` for a `GET` with query, a `POST` with JSON and an `OPTIONS` preflight; the result object must show the same status and body as curl
- [x] M11.4 Run one error case per class through both paths: 401 (no token), 404 (unknown path), 405 (wrong method), 413 (body over 1 MiB), 422 (validation) and confirm identical answers
- [x] M11.5 Restore the database state: remove created records or run `npm run db:reset`; stop the harness; confirm the baseline of the unit-test group
- [x] M11.6 Record every command and response in `openspec/changes/pos-serverless-v3-alignment/reports/YYYY-MM-DD-M-step-11-curl-verification.md`

## M12. CC_SUIT_MAESTRA: E2E Testing with Playwright MCP (MANDATORY if applicable)

- [x] M12.1 N/A: this change builds no user interface in this repo. Record the reason in the curl report of the previous group

## M13. CC_SUIT_MAESTRA: Update Technical Documentation (MANDATORY)

- [x] M13.1 Update `docs/dev-environment.md`: how to run the harness, `npm run check:package`, `npx serverless package --stage local`, `serverless invoke local`, and the rule that a route needs an `httpApi` event
- [x] M13.2 Update `CLAUDE.md` of the repo: framework 3.40, one `api` Lambda, adapter, parity test, `web/` excluded from the package, the harness is not a deploy target
- [x] M13.3 Update the header comment of `serverless.yml` (no longer 'frameworkVersion 4') and `openapi/master.v1.yaml` servers note about CORS if needed; update `docs/onboarding-new-unit.md` where it describes serverless
- [x] M13.4 Run `openspec validate pos-serverless-v3-alignment --strict` and fix findings

## M14. CC_SUIT_MAESTRA: Security findings of round 1 (M-6, L-1, L-4, L-8) (TDD)

Requirements: `specs/maestra-auth-hardening/spec.md`. Added after the first apply under `AGENTS.md` section 7.

- [x] M14.1 Write the failing config tests for `K2_JWKS_URL` (https only, loopback http only with `STAGE=local`, error names the variable and not the value) and `K2_ISSUER` required; implement in `src/config/index.ts`; wire `STAGE` and `K2_ISSUER` in `serverless.yml` and the params files
- [x] M14.2 Write the failing fetcher tests (timeout 2000 ms, body over 65536 bytes refused by header and by stream); implement in `src/auth/jwks-key-set.ts`
- [x] M14.3 Write the failing verifier tests (wrong and missing `iss`, wrong and missing `typ`, future and non-numeric `nbf`, valid `nbf`); implement in `src/auth/token-verifier.ts` and align `test-support/k2/test-issuer.ts`
- [x] M14.4 Write the failing router test (`GET /v1/stores/%zz` gives 400 `BAD_REQUEST`); implement in `src/http/router.ts`
- [x] M14.5 Move the dev server and the fake issuer out of the package: `tsconfig.build.json` compiles `src/` only, a separate `tsconfig.dev.json` builds the dev scripts; package test asserts no `test-issuer` or `dev-server` in the zip
- [x] M14.6 Write the failing test that every published port of `db` and `pgbouncer` in `compose.yaml` starts with `127.0.0.1:`; change `compose.yaml` (finding L-5)
- [x] M14.7 Write the failing tests that the dev server refuses `STAGE` other than `local` before any connection, and that no source reachable from `src/app/compose.ts` or `src/handlers/*.ts` imports `test-support/` or `scripts/`; implement the guard in `scripts/dev-server.ts`

## Part A: CC_SUIT_ADMIN
## A0. CC_SUIT_ADMIN: Setup, create feature branch (MANDATORY - FIRST STEP)

- [x] A0.1 In `../CC_SUIT_ADMIN` create branch `feature/pos-serverless-v3-alignment` from `main` (under the Software Factory use its branch and do not create a second one)
- [x] A0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green before any change. Record the baseline test counts
- [x] A0.3 Record the route table size and the current handler list in the report notes (so the parity test can be checked against a known number)
- [x] A0.4 Confirm `src/app/routes.ts` (`ALL_ROUTES`), `src/http/server.ts`, `scripts/relay-once.ts`, `src/events/relay.ts`, `src/events/relay-command.ts` and `src/app/compose.ts` (`createRuntime`) and note the number of routes

## A1. CC_SUIT_ADMIN: Serverless 3.40 dependency and config test (TDD)

- [x] A1.1 Write the failing config test `src/handlers/serverless-config.test.ts` (extend the existing file in MAESTRA, create it elsewhere; add the `yaml` devDependency if absent) with the scenarios of `serverless-v3-packaging`: `frameworkVersion` is `'3'`, `package.json` `devDependencies.serverless` is exactly `^3.40.0`, runtime `nodejs22.x`, no `stages`, `org`, `app` or `dashboard` key. Run it and see it fail
- [x] A1.2 Add `serverless` `^3.40.0` as a devDependency (`npm install -D serverless@^3.40.0`), commit the lockfile, set the exact range string in `package.json` if npm wrote a different prefix, and confirm `npx serverless --version` reports 3.40.x
- [x] A1.3 Create or edit `serverless.yml`: `service`, `frameworkVersion: '3'`, provider `aws`, `runtime: nodejs22.x`, `region: ${opt:region, 'us-east-1'}`, `stage: ${opt:stage, 'dev'}`, `timeout` and `memorySize` working values (OQ-SA5). Make the first tests pass
- [x] A1.4 Add `.serverless/` to `.gitignore` and `.prettierignore` if missing
- [x] A1.5 Write the failing config tests of the local stage: every `${param:x}` used has a value in `params.local` or `params.default`; `${ssm:` and `${aws:` appear only under `params.<stage>` of a stage that is not `local`; `params.local` placeholders equal the values of `.env.example`; no stage allows `*` origin together with `authorization`
- [x] A1.6 Write `params` for `default`, `local` and `dev`: database hosts, users and ports for both roles (`platform`, `tenant`), password parameters, `k1ServiceKey`, issuer settings (`ACCESS_TOKEN_TTL_SECONDS`, `SUPPORT_GRANT_MAX_SECONDS`), `adapters`, `corsAllowedOrigins`. Placeholders for `local` are the local compose values (not secrets); `dev` reads secrets with `${ssm:/cc-suit/admin/dev/...}`
- [x] A1.7 Run the new tests and `npm run check:secrets`; both must pass

## A2. CC_SUIT_ADMIN: HTTP API adapter (TDD)

- [x] A2.1 Write the failing tests of `src/http/body.ts` (`parseJsonBody(raw, maxBytes)`): empty gives `null`, valid JSON parsed, `{not json` throws the `INVALID_JSON` 400 error, 1,048,577 bytes throws `PAYLOAD_TOO_LARGE` 413, exactly 1,048,576 accepted
- [x] A2.2 Extract the limit and JSON handling from `src/http/server.ts` into `src/http/body.ts` and use it from the server; the existing `server.db.test.ts` must pass unchanged
- [x] A2.3 Write the failing adapter tests in `src/handlers/http-api-adapter.test.ts`: request mapping with parsed JSON body, base64 body, absent body gives `null`, undefined query values dropped, path unchanged, response defaults and header precedence (`cache-control: public, max-age=300` for the key set), empty body, status pass-through (401, 403, 404, 405 with `allow`, 409, 413, 422, 500), invalid JSON gives 400 without calling the router, oversize gives 413
- [x] A2.4 Implement `toApiRequest` and `toHttpApiResult` in `src/handlers/http-api-adapter.ts` (pure, no I/O, no routing); add `@types/aws-lambda` as a devDependency; make the tests pass
- [x] A2.5 Add the sample events `events/get-tenants.json`, `events/post-staff-token.json`, `events/options-preflight.json` and a test that loads each through the adapter

## A3. CC_SUIT_ADMIN: `api` handler and runtime memoisation (TDD)

- [x] A3.1 Write failing tests for `src/handlers/api.ts` with a fake runtime factory: built once over 3 invocations, a rejected start returns 500 `INTERNAL_ERROR` and is retried on the next invocation, no cause text in the body
- [x] A3.2 Implement `handler` (memoised promise cleared on rejection) over the existing router; make the tests pass

## A4. CC_SUIT_ADMIN: Queue, scheduled and job handlers (TDD)

- [x] A4.1 Write the failing tests for `src/handlers/runtime.ts` (`composeLambdaRuntime(env)`): `ADAPTERS=local` builds the runtime through `createRuntime`, any other value or an unset one throws a configuration error naming `ADAPTERS` and creates no pool
- [x] A4.2 Implement it; make the tests pass. Confirm no new AWS adapter is written (design D9, OQ-SA1)
- [x] A4.3 Write the failing test for `src/handlers/relay.ts`: with 7 pending events and a fake publisher the result is `published: 7`; empty outbox returns 0; a publisher failure on event 3 stops, leaves 3 to 7 unpublished and throws without the error text
- [x] A4.4 Implement `relay.handler` over `publishPending` and `runRelayCommand` logic (the same function `scripts/relay-once.ts` uses); make the tests pass
- [x] A4.5 Declare `k1Relay` (`dist/src/handlers/relay.handler`, `schedule: rate(1 minute)` with `enabled` false for stage `local`) and extend the config test inventory (`api`, `k1Relay`)

## A5. CC_SUIT_ADMIN: One `httpApi` event per route (TDD)

- [x] A5.1 Write the failing parity test: the set of `METHOD /path` of `ALL_ROUTES` (pattern `:id` to `{id}`) equals the set of `httpApi` events, both directions, with the missing, extra and duplicate cases on in-memory copies
- [x] A5.2 Write `scripts/print-http-api-events.ts` (YAML block for `ALL_ROUTES`) with a unit test of the conversion; run it once and paste the block into `serverless.yml` under `functions.api.events`
- [x] A5.3 Declare the `api` function (`handler: dist/src/handlers/api.handler`) and its environment from `${param:...}` (database hosts and users for both roles, `K1_SERVICE_KEY` source, issuer settings, `ADAPTERS`); secrets only under non-local `params`
- [x] A5.4 Add the CORS block as in design D5 and its config tests; the allowed origins for local are `http://localhost:4200` (tenant console), `http://localhost:4201` (platform console) and `http://localhost:4202` (catalogue console, which signs in here) and the constant is shared with the harness
- [x] A5.5 Run the parity test and the role wiring test (`src/app/role-wiring.test.ts`) together and confirm both pass

## A6. CC_SUIT_ADMIN: Local harness calls the same handler (TDD)

- [x] A6.1 Write the failing harness-parity test: a fixed request set (200, 201, 400, 401, 403, 404, 405, 409, 413, 422) goes to `createHttpServer(handler)` and the same events to `handler`; compare status, headers and body
- [x] A6.2 Change `src/http/server.ts` to `createHttpServer(handler)` building the event from the `IncomingMessage` and answering `OPTIONS` from the shared CORS constant; remove its own router call. Change `scripts/dev-server.ts` accordingly; port 3100 unchanged
- [x] A6.3 Run `src/http/server.db.test.ts`, `src/app/compose.db.test.ts` and `role-wiring.db.test.ts` with no edit to their expectations

## A7. CC_SUIT_ADMIN: Build check and package contents (TDD)

- [x] A7.1 Write the failing script test for `scripts/check-handlers-built.mjs`: given a fixture `dist` and a fixture `serverless.yml`, it reports a missing file and a missing export by function name and exits 1, and exits 0 when all exist
- [x] A7.2 Implement the script and `npm run check:package` (`npm run build && node scripts/check-handlers-built.mjs`); requiring a handler must not open a connection (scenario 'Requiring a handler does not start the runtime')
- [x] A7.3 Write the failing package-content test (it reads `.serverless/cc-suit-admin.zip` with `unzip -l`, skipped with a clear message when the zip is absent and run by the package task below): handlers and `node_modules/pg` and `node_modules/zod` present; no `web/`, `.local/`, `db/`, `docs/`, `reports/`, `src/`, `tests/`, `test-support/`, `.env*`, `*.test.js`
- [x] A7.4 Set `package.patterns` (D7) and make the content test pass in the package task

## A8. CC_SUIT_ADMIN: Run `npx serverless package --stage local` and record the output (MANDATORY - AGENT MUST EXECUTE)

- [x] A8.1 Unset every `AWS_*` credential variable in the shell (`env -u AWS_ACCESS_KEY_ID -u AWS_SECRET_ACCESS_KEY -u AWS_SESSION_TOKEN -u AWS_PROFILE`) and set `SLS_TELEMETRY_DISABLED=1`
- [x] A8.2 Run `npm run build && npx serverless package --stage local`; it must exit 0. Do not edit the output; capture it whole
- [x] A8.3 If it asks for AWS credentials or resolves `${ssm:}`: apply the fallback of design D1 (one params file per stage), update the config test, and run again. Record which path was needed (closes OQ-SA8)
- [x] A8.4 Run `npm run check:package` and the package-content test against the produced zip; fix findings
- [x] A8.5 Run `npx serverless print --stage local` and confirm the rendered `httpApi` event count equals the router table size and every function is listed
- [x] A8.6 Write `openspec/changes/pos-serverless-v3-alignment/reports/YYYY-MM-DD-A-serverless-package-local.md` with: commands, full output, exit code, framework version line, zip size, `unzip -l` summary, function list, and the OQ-SA8 finding

## A9. CC_SUIT_ADMIN: Review and Update Existing Unit Tests (MANDATORY)

- [x] A9.1 Review every test touched by the moved body parsing, the harness change and the new handlers: names state input and expected result, independence from order, no hard-coded secrets
- [x] A9.2 Update `src/http/server.db.test.ts` only to construct the server with the handler (the expectations stay)

## A10. CC_SUIT_ADMIN: Run Unit Tests and Verify Database State (MANDATORY)

- [x] A10.1 Start the local database (`npm run db:up && npm run db:migrate`) and capture the pre-test baseline: row counts of every table, `databasechangelog` count, roles present
- [x] A10.2 Run targeted tests: `npx jest --selectProjects unit src/handlers`, then the repo's server tests (`test:db` for the route tests)
- [x] A10.3 Run `npm run verify` (typecheck, lint, check:secrets, check:changelog, shared drift, unit, db) and record totals, runtime and flaky tests
- [x] A10.4 Verify the post-test state equals the baseline; restore with `npm run db:reset` if not and document it
- [x] A10.5 Create `openspec/changes/pos-serverless-v3-alignment/reports/YYYY-MM-DD-A-step-10-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [x] A10.6 Mark this group complete only after the tests pass and the report exists

## A11. CC_SUIT_ADMIN: Manual Endpoint Testing with curl and invoke local (MANDATORY - AGENT MUST EXECUTE)

- [x] A11.1 Start the database and `npm run dev` (the harness over the Lambda handler); create what the checks need with the dev tooling of the repo
- [x] A11.2 Run the examples of `docs/api.md` through the harness: staff sign-in, `POST /platform/tenants`, a decision by a second staff member (200) and by the same member (403 `SELF_APPROVAL_FORBIDDEN`), `PUT /platform/tenants/{id}/entitlements` with a stale version (409), `GET /.well-known/jwks.json` (200 with `cache-control: public, max-age=300`), `GET /tenant/self` with a tenant token
- [x] A11.3 Run `npm run relay:once` and invoke `k1Relay` locally with `serverless invoke local -f k1Relay --stage local`; both publish the same pending events to `.local/events/k1-events.jsonl`; restore the file afterwards
- [x] A11.4 Run `npx serverless invoke local -f api --stage local --path events/<sample>.json` for a `GET` with query, a `POST` with JSON and an `OPTIONS` preflight; the result object must show the same status and body as curl
- [x] A11.5 Run one error case per class through both paths: 401 (no token), 404 (unknown path), 405 (wrong method), 413 (body over 1 MiB), 422 (validation) and confirm identical answers
- [x] A11.6 Restore the database state: remove created records or run `npm run db:reset`; stop the harness; confirm the baseline of the unit-test group
- [x] A11.7 Record every command and response in `openspec/changes/pos-serverless-v3-alignment/reports/YYYY-MM-DD-A-step-11-curl-verification.md`

## A12. CC_SUIT_ADMIN: E2E Testing with Playwright MCP (MANDATORY if applicable)

- [x] A12.1 N/A: this change builds no user interface in this repo. Record the reason in the curl report of the previous group

## A13. CC_SUIT_ADMIN: Update Technical Documentation (MANDATORY)

- [x] A13.1 Update `docs/api.md` (running locally: harness over the Lambda handler; CORS; `npx serverless package --stage local`) and `docs/dev-environment.md`
- [x] A13.2 Update `CLAUDE.md`: framework 3.40, one `api` Lambda, parity test, `ADAPTERS=local` only, AWS adapters are a later change
- [x] A13.3 Update `docs/contracts.md` only if a header of the K1 or K2 contract is affected (expected: no change; record that)
- [x] A13.4 Run `openspec validate pos-serverless-v3-alignment --strict` and fix findings

## Part T: CC_SUIT_TENANT_ADMIN
## T0. CC_SUIT_TENANT_ADMIN: Setup, create feature branch (MANDATORY - FIRST STEP)

- [x] T0.1 In `../CC_SUIT_TENANT_ADMIN` create branch `feature/pos-serverless-v3-alignment` from `main` (under the Software Factory use its branch and do not create a second one)
- [x] T0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green before any change. Record the baseline test counts
- [x] T0.3 Record the route table size and the current handler list in the report notes (so the parity test can be checked against a known number)
- [x] T0.4 Confirm `src/app/routes.ts` (`ALL_ROUTES`), `src/http/server.ts`, `src/k1/handle-k1-batch.ts`, `src/events/relay.ts`, `src/terminals/enrolment/cleanup.ts`, `scripts/*` and `src/app/compose.ts` (`createApiRuntime`) and note the number of routes. If branch `factory/014-pos-tenant-admin-fleet-dashboard` has merged, include its `/k9` and `/v1/fleet` routes

## T1. CC_SUIT_TENANT_ADMIN: Serverless 3.40 dependency and config test (TDD)

- [x] T1.1 Write the failing config test `src/handlers/serverless-config.test.ts` (extend the existing file in MAESTRA, create it elsewhere; add the `yaml` devDependency if absent) with the scenarios of `serverless-v3-packaging`: `frameworkVersion` is `'3'`, `package.json` `devDependencies.serverless` is exactly `^3.40.0`, runtime `nodejs22.x`, no `stages`, `org`, `app` or `dashboard` key. Run it and see it fail
- [x] T1.2 Add `serverless` `^3.40.0` as a devDependency (`npm install -D serverless@^3.40.0`), commit the lockfile, set the exact range string in `package.json` if npm wrote a different prefix, and confirm `npx serverless --version` reports 3.40.x
- [x] T1.3 Create or edit `serverless.yml`: `service`, `frameworkVersion: '3'`, provider `aws`, `runtime: nodejs22.x`, `region: ${opt:region, 'us-east-1'}`, `stage: ${opt:stage, 'dev'}`, `timeout` and `memorySize` working values (OQ-SA5). Make the first tests pass
- [x] T1.4 Add `.serverless/` to `.gitignore` and `.prettierignore` if missing
- [x] T1.5 Write the failing config tests of the local stage: every `${param:x}` used has a value in `params.local` or `params.default`; `${ssm:` and `${aws:` appear only under `params.<stage>` of a stage that is not `local`; `params.local` placeholders equal the values of `.env.example`; no stage allows `*` origin together with `authorization`
- [x] T1.6 Write `params` for `default`, `local` and `dev`: database host, user and port, password parameter, `k3ServiceKey`, `keysetUrl` (`http://127.0.0.1:3100/.well-known/jwks.json` locally), PIN hash key id and secret, `k1QueueArn`, `adapters`, `corsAllowedOrigins`. Placeholders for `local` are the local compose values (not secrets); `dev` reads secrets with `${ssm:/cc-suit/tenant-admin/dev/...}`
- [x] T1.7 Run the new tests and `npm run check:secrets`; both must pass

## T2. CC_SUIT_TENANT_ADMIN: HTTP API adapter (TDD)

- [x] T2.1 Write the failing tests of `src/http/body.ts` (`parseJsonBody(raw, maxBytes)`): empty gives `null`, valid JSON parsed, invalid gives `INVALID_JSON` 400, 1,048,577 bytes gives `PAYLOAD_TOO_LARGE` 413, exactly 1,048,576 accepted
- [x] T2.2 Extract the limit and JSON handling from `src/http/server.ts` into `src/http/body.ts`; the existing `store-routes.db.test.ts` and `terminal-routes.db.test.ts` must pass unchanged
- [x] T2.3 Write the failing adapter tests in `src/handlers/http-api-adapter.test.ts`: request mapping, base64 body, absent body gives `null`, `requestContext.http.sourceIp` becomes `remoteAddress` and `x-forwarded-for` is ignored, response defaults and header precedence (`cache-control: no-store`, `retry-after` on 429), empty body, status pass-through, invalid JSON 400, oversize 413 without calling the router, `deferred` awaited before the result is returned and a deferred failure leaves the response unchanged
- [x] T2.4 Implement `toApiRequest` and `toHttpApiResult` in `src/handlers/http-api-adapter.ts` and the `deferred` handling in `api.ts`; add `@types/aws-lambda` as a devDependency; make the tests pass
- [x] T2.5 Add the sample events `events/get-stores.json`, `events/post-store.json`, `events/post-enrolment.json`, `events/options-preflight.json` and a test that loads each through the adapter

## T3. CC_SUIT_TENANT_ADMIN: `api` handler and runtime memoisation (TDD)

- [x] T3.1 Write failing tests for `src/handlers/api.ts` with a fake runtime factory: built once over 3 invocations, a rejected start returns 500 `INTERNAL_ERROR` and is retried on the next invocation, no cause text in the body
- [x] T3.2 Implement `handler` (memoised promise cleared on rejection) over the existing router; make the tests pass

## T4. CC_SUIT_TENANT_ADMIN: Queue, scheduled and job handlers (TDD)

- [x] T4.1 Write the failing tests for `src/handlers/runtime.ts` (`composeLambdaRuntime(env)`): `ADAPTERS=local` builds the runtime through `createApiRuntime`, any other value throws a configuration error naming `ADAPTERS` and creates no pool
- [x] T4.2 Implement it; make the tests pass. No AWS adapter is written (design D9, OQ-SA1)
- [x] T4.3 Write the failing tests for `src/handlers/k1-consumer.ts` with fake ports: the 3-record scenario (applied, broken JSON recorded and acknowledged, unknown tenant recorded and reported with its `messageId`), database down reports every record, no connection text logged. Implement over `handleK1Batch`
- [x] T4.4 Write the failing tests for `src/handlers/relay.ts` (7 pending events published in order, empty outbox returns 0, failure on event 3 stops and throws without the error text) and implement over `publishPending` of `src/events/relay.ts`
- [x] T4.5 Write the failing tests for `src/handlers/enrolment-cleanup.ts` (rows aged 6 and 8 days with retention 7: the 8 day row deleted, audit untouched, counts returned) and implement over `src/terminals/enrolment/cleanup.ts` and `cleanup-command.ts`
- [x] T4.6 Declare `k1Consumer` (SQS, `ReportBatchItemFailures`, `batchSize` 10, ARN from `${param:k1QueueArn}`), `k3Relay` (`rate(1 minute)`), `enrolmentCleanup` (`rate(1 day)`) with `enabled` false for stage `local`; extend the config test inventory to `api`, `k3Relay`, `k1Consumer`, `enrolmentCleanup` and confirm `k3-replay` is not a function

## T5. CC_SUIT_TENANT_ADMIN: One `httpApi` event per route (TDD)

- [x] T5.1 Write the failing parity test: the set of `METHOD /path` of `ALL_ROUTES` equals the set of `httpApi` events, both directions, with the missing, extra and duplicate cases on in-memory copies; no `DELETE` and no `PUT` event (api.md: `DELETE` answers 405)
- [x] T5.2 Write `scripts/print-http-api-events.ts` (YAML block for `ALL_ROUTES`) with a unit test of the conversion; run it once and paste the block under `functions.api.events`
- [x] T5.3 Declare the `api` function with its environment from `${param:...}` (`DB_*`, `K3_SERVICE_KEY` source, `KEYSET_URL` for the key set of the admin unit, PIN hash key id and secret under non-local `params` only, `ADAPTERS`)
- [x] T5.4 Add the CORS block as in design D5; the allowed origin for local is `http://localhost:4200` and the allowed headers include `x-correlation-id`; config tests as in the spec; the constant is shared with the harness
- [x] T5.5 Confirm the device route `POST /device/v1/enrolments` and the `/k3/*` routes are events of `api` and that the K3 routes still demand `X-Service-Key` (existing route tests)

## T6. CC_SUIT_TENANT_ADMIN: Local harness calls the same handler (TDD)

- [x] T6.1 Write the failing harness-parity test: a fixed request set (200, 201, 400, 401, 403, 404, 405, 409, 413, 422, 429) goes to `createHttpServer(handler)` and the same events to `handler`; compare status, headers and body
- [x] T6.2 Change `src/http/server.ts` to `createHttpServer(handler)` building the event (with `sourceIp` from the socket) and answering `OPTIONS` from the shared CORS constant; remove its router call and its own `deferred` handling. Change `scripts/dev-server.ts`; port 3200 unchanged
- [x] T6.3 Run `src/stores/store-routes.db.test.ts`, `src/terminals/terminal-routes.db.test.ts`, `src/terminals/enrolment/device-route.db.test.ts` and `src/app/runtime.db.test.ts` with no edit to their expectations

## T7. CC_SUIT_TENANT_ADMIN: Build check and package contents (TDD)

- [x] T7.1 Write the failing script test for `scripts/check-handlers-built.mjs`: given a fixture `dist` and a fixture `serverless.yml`, it reports a missing file and a missing export by function name and exits 1, and exits 0 when all exist
- [x] T7.2 Implement the script and `npm run check:package` (`npm run build && node scripts/check-handlers-built.mjs`); requiring a handler must not open a connection (scenario 'Requiring a handler does not start the runtime')
- [x] T7.3 Write the failing package-content test (it reads `.serverless/cc-suit-tenant-admin.zip` with `unzip -l`, skipped with a clear message when the zip is absent and run by the package task below): handlers and `node_modules/pg` and `node_modules/zod` present; no `web/`, `.local/`, `db/`, `docs/`, `reports/`, `src/`, `tests/`, `test-support/`, `.env*`, `*.test.js`
- [x] T7.4 Set `package.patterns` (D7) and make the content test pass in the package task

## T8. CC_SUIT_TENANT_ADMIN: Run `npx serverless package --stage local` and record the output (MANDATORY - AGENT MUST EXECUTE)

- [x] T8.1 Unset every `AWS_*` credential variable in the shell (`env -u AWS_ACCESS_KEY_ID -u AWS_SECRET_ACCESS_KEY -u AWS_SESSION_TOKEN -u AWS_PROFILE`) and set `SLS_TELEMETRY_DISABLED=1`
- [x] T8.2 Run `npm run build && npx serverless package --stage local`; it must exit 0. Do not edit the output; capture it whole
- [x] T8.3 If it asks for AWS credentials or resolves `${ssm:}`: apply the fallback of design D1 (one params file per stage), update the config test, and run again. Record which path was needed (closes OQ-SA8)
- [x] T8.4 Run `npm run check:package` and the package-content test against the produced zip; fix findings
- [x] T8.5 Run `npx serverless print --stage local` and confirm the rendered `httpApi` event count equals the router table size and every function is listed
- [x] T8.6 Write `openspec/changes/pos-serverless-v3-alignment/reports/YYYY-MM-DD-T-serverless-package-local.md` with: commands, full output, exit code, framework version line, zip size, `unzip -l` summary, function list, and the OQ-SA8 finding

## T9. CC_SUIT_TENANT_ADMIN: Review and Update Existing Unit Tests (MANDATORY)

- [x] T9.1 Review every test touched by the moved body parsing, the harness change and the new handlers: names state input and expected result, independence from order, no hard-coded secrets
- [x] T9.2 Update `src/http/correlation-id.test.ts` and `src/app/runtime.db.test.ts` only if they construct the server directly (expectations unchanged)

## T10. CC_SUIT_TENANT_ADMIN: Run Unit Tests and Verify Database State (MANDATORY)

- [x] T10.1 Start the local database (`npm run db:up && npm run db:migrate`) and capture the pre-test baseline: row counts of every table, `databasechangelog` count, roles present
- [x] T10.2 Run targeted tests: `npx jest --selectProjects unit src/handlers`, then the repo's server tests (`test:db` for the route tests)
- [x] T10.3 Run `npm run verify` (typecheck, lint, check:secrets, check:changelog, shared drift, unit, db) and record totals, runtime and flaky tests
- [x] T10.4 Verify the post-test state equals the baseline; restore with `npm run db:reset` if not and document it
- [x] T10.5 Create `openspec/changes/pos-serverless-v3-alignment/reports/YYYY-MM-DD-T-step-10-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [x] T10.6 Mark this group complete only after the tests pass and the report exists

## T11. CC_SUIT_TENANT_ADMIN: Manual Endpoint Testing with curl and invoke local (MANDATORY - AGENT MUST EXECUTE)

- [x] T11.1 Start the database and `npm run dev` (the harness over the Lambda handler); create what the checks need with the dev tooling of the repo
- [x] T11.2 Run the examples of `docs/api.md` through the harness with a dev token (`npm run dev:token`): create a store (201), the same code again (409 `STORE_CODE_CONFLICT`), `PATCH` with a stale version (409), create a terminal (201, PIN shown once, `cache-control: no-store`), `POST /device/v1/enrolments` with the PIN (201) and again (401 `ENROLMENT_REJECTED`), the 11th attempt in a minute (429 with `retry-after`), `GET /k3/tenants/{id}/stores` with `X-Service-Key`
- [x] T11.3 Run `npm run relay:once` and invoke `k3Relay` locally; run `npm run enrolment:cleanup` and invoke `enrolmentCleanup` locally; compare counts; restore the database
- [x] T11.4 Run `npx serverless invoke local -f api --stage local --path events/<sample>.json` for a `GET` with query, a `POST` with JSON and an `OPTIONS` preflight; the result object must show the same status and body as curl
- [x] T11.5 Run one error case per class through both paths: 401 (no token), 404 (unknown path), 405 (wrong method), 413 (body over 1 MiB), 422 (validation) and confirm identical answers
- [x] T11.6 Restore the database state: remove created records or run `npm run db:reset`; stop the harness; confirm the baseline of the unit-test group
- [x] T11.7 Record every command and response in `openspec/changes/pos-serverless-v3-alignment/reports/YYYY-MM-DD-T-step-11-curl-verification.md`

## T12. CC_SUIT_TENANT_ADMIN: E2E Testing with Playwright MCP (MANDATORY if applicable)

- [x] T12.1 N/A: this change builds no user interface in this repo. Record the reason in the curl report of the previous group

## T13. CC_SUIT_TENANT_ADMIN: Update Technical Documentation (MANDATORY)

- [x] T13.1 Update `docs/api.md` (the sentence 'Serverless packaging and the AWS adapters are a later change' becomes: packaging is done, AWS adapters are later; CORS; `sourceIp` answers OQ-T4 for AWS) and `docs/dev-environment.md`
- [x] T13.2 Update `docs/security-pin.md` with OQ-SA2 (the deferred audit is awaited on Lambda) and the source address rule
- [x] T13.3 Update `CLAUDE.md`: framework 3.40, one `api` Lambda plus three handlers, parity test, `ADAPTERS=local` only
- [x] T13.4 Run `openspec validate pos-serverless-v3-alignment --strict` and fix findings

## X0. Cross-repo record and validation (after groups M, A and T)

- [x] X0.1 Confirm the three package reports exist and each shows exit code 0 for `npx serverless package --stage local` with no AWS credentials
- [x] X0.2 Write `openspec/changes/pos-serverless-v3-alignment/reports/2026-12-04-summary.md`: per repo the route count, the function list, the test totals, and the answer to OQ-SA8 (did v3 resolve `${ssm:}` for stage `local`)
- [x] X0.3 Run `bash scripts/check-shared-drift.sh` in each of the three repos and confirm exit 0 (no shared file was edited)
- [x] X0.4 Run `openspec validate pos-serverless-v3-alignment --strict` and `openspec validate --strict` for every `pos-*` change and record the output
- [x] X0.5 Hand the list of open questions OQ-SA1 to OQ-SA9 to the user with the defaults used
