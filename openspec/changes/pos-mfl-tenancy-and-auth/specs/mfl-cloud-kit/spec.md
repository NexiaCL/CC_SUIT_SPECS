# Capability: mfl-cloud-kit

`packages/cloud-kit/` of `../CC_SUIT_MFL`, package `@cc-suit/cloud-kit`. Detail in `design.md` D1, D3.

## ADDED Requirements

### Requirement: Plumbing copied with provenance
The package SHALL contain router, body reader, correlation id, CORS, request context, validation, tenant transaction, pool, tenant-id check, config loader and Lambda wrapper, each copied or adapted from `../CC_SUIT_TENANT_ADMIN` with a first-line header naming the source file and commit, and `PROVENANCE.json` listing every file with its class (`copied` or `adapted`).

#### Scenario: Headers and manifest
- **WHEN** the provenance test scans `src/**/*.ts`
- **THEN** every non-test file SHALL have the header and an entry in `PROVENANCE.json`, and an entry SHALL exist for no missing file

#### Scenario: Sibling moved on
- **WHEN** the sibling is present and a source hash differs from `sourceSha256`
- **THEN** the test SHALL print a warning naming the file and SHALL NOT fail

### Requirement: One error envelope
Every non-2xx answer built by the package SHALL be `{ "error": { "code", "message", "correlationId", "details" } }` with `details` null or an object, `message` at most 200 characters and no request content, and SHALL carry `X-Correlation-Id` and `Cache-Control: no-store`. An unexpected exception SHALL produce `INTERNAL_ERROR` 500 with a generic message and no stack.

#### Scenario: Unexpected throw
- **WHEN** a handler throws an `Error` whose message holds the text `SECRET-TEXT`
- **THEN** the response SHALL be 500 `INTERNAL_ERROR`, the body SHALL not contain `SECRET-TEXT`, and the correlation id SHALL equal the logged one

#### Scenario: Correlation id echoed or generated
- **WHEN** a request has `X-Correlation-Id: abc-1` and another has none
- **THEN** the first response SHALL echo `abc-1` and the second SHALL carry a generated UUID

#### Scenario: Body cap
- **WHEN** a body of 1,048,577 bytes is posted to a route with the default cap
- **THEN** the answer SHALL be 413 `PAYLOAD_TOO_LARGE`, and a route with an override of 4,194,304 SHALL accept 4,000,000 bytes

### Requirement: Tenant transaction sets the tenant once, parameterised
`withTenant(pool, tenantId, work)` SHALL accept only a lower-case UUID, SHALL set `app.tenant_id` with a parameterised `set_config(..., true)` inside the transaction and SHALL NOT interpolate the id in SQL text.

#### Scenario: Invalid id
- **WHEN** `withTenant` receives `"x'; drop table tenant_state; --"`
- **THEN** it SHALL reject before any query is sent

#### Scenario: Concurrent tenants
- **WHEN** two transactions of different tenants read `tenant_state` at the same time (database test)
- **THEN** each SHALL see only its own row

#### Scenario: Lambda wrapper
- **WHEN** an API Gateway v2 event with a JSON body is passed to `toLambdaHandler`
- **THEN** the router SHALL receive method, path, query, headers and parsed body, and the response SHALL be a v2 result with `statusCode`, `headers` and a string `body`

### Requirement: Serverless configuration follows the Phase 1 lessons
`services/fiscal-config/serverless.yml` SHALL use `frameworkVersion: '3'`, `runtime: nodejs22.x`, CORS with `exposedResponseHeaders`, `package.patterns` allow-list `dist/src/**`, no `${ssm:}` in the main file, and per-stage files `params/<stage>.yml` loaded only for the selected stage.

#### Scenario: Package without credentials
- **WHEN** `serverless package --stage local` runs with no AWS credentials
- **THEN** it SHALL succeed and the package listing SHALL contain no `src/**/*.test.js`, no `.env` and no `*.pem`

#### Scenario: Health route
- **WHEN** `GET /health` is called on the dev server (port 3400)
- **THEN** it SHALL answer 200 `{ "status": "ok" }` with no tenant data
