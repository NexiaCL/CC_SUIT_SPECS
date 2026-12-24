# Capability: http-api-lambda-adapter

One `api` Lambda per repo, a thin API Gateway v2 (payload 2.0) adapter over the existing router, route parity
with the router table, and the `node:http` server reduced to a local harness. Applies to `CC_SUIT_MAESTRA`,
`CC_SUIT_ADMIN` and `CC_SUIT_TENANT_ADMIN`.

## ADDED Requirements

### Requirement: One api Lambda owns every route
Each repo SHALL declare exactly one function named `api` with `httpApi` events, and one `httpApi` event for each
route of its router table, with the HTTP method and the path in API Gateway form (`{id}` for `:id`).

#### Scenario: Events equal routes, both directions
- **WHEN** the config test builds the set `METHOD /path` from the router table (`api.routes` in MAESTRA, `ALL_ROUTES` in ADMIN and TENANT_ADMIN) and the set from the `httpApi` events
- **THEN** the two sets SHALL be equal, and the failure message SHALL list the routes without an event and the events without a route

#### Scenario: A new route without an event
- **WHEN** a route is added to the table and no event is added
- **THEN** the config test SHALL fail naming that route

#### Scenario: An event without a route
- **WHEN** an event is declared for a path the router does not serve
- **THEN** the config test SHALL fail naming that event

#### Scenario: Reference counts on 2026-12-03
- **WHEN** the tests run against `main` as inspected on 2026-12-03
- **THEN** MAESTRA SHALL have 32 events (2 store routes, 30 catalogue routes) and no `DELETE` event, and ADMIN and TENANT_ADMIN SHALL have as many events as entries of `ALL_ROUTES`, which includes in ADMIN `GET /.well-known/jwks.json`, `POST /auth/token`, `POST /auth/refresh`, `POST /auth/invitations/accept`, `POST /platform/auth/token`, `GET /k1/tenants`, `GET /k1/tenants/{id}` and the `/platform/*` routes, and in TENANT_ADMIN `POST /device/v1/enrolments` and the `/k3/*` routes

#### Scenario: Only api has HTTP events
- **WHEN** the config test reads every function other than `api`
- **THEN** none SHALL have an `httpApi` or `http` event

#### Scenario: Duplicate method and path
- **WHEN** two events declare the same method and path
- **THEN** the config test SHALL fail

### Requirement: Thin adapter, no duplicated logic
The adapter SHALL convert an `APIGatewayProxyEventV2` to the repo's `ApiRequest` and an `ApiResponse` to an
`APIGatewayProxyStructuredResultV2`, and SHALL contain no routing, authentication, validation or business rule.

#### Scenario: Request mapping
- **WHEN** the event has `requestContext.http.method` `post`, `rawPath` `/v1/stores`, headers `Authorization: Bearer t` and `Content-Type: application/json`, query `{limit: '2'}` and body `{"code":"S01","name":"Centro"}`
- **THEN** the `ApiRequest` SHALL have method `POST`, path `/v1/stores`, query `{limit: '2'}`, headers with lower-case names `authorization` and `content-type`, and the body (text in MAESTRA, the parsed object in ADMIN and TENANT_ADMIN), with empty `params`

#### Scenario: Base64 body
- **WHEN** the event has `isBase64Encoded` true and `body` the base64 of `{"code":"S02","name":"Sur"}`
- **THEN** the body SHALL equal the decoded text, or in ADMIN and TENANT_ADMIN the parsed object `{code: 'S02', name: 'Sur'}`

#### Scenario: Absent body
- **WHEN** the event has no `body` (a `GET`)
- **THEN** the request SHALL have no body in MAESTRA and a `null` body in ADMIN and TENANT_ADMIN, as the harness gives today

#### Scenario: Undefined query and header values are dropped
- **WHEN** the event has `queryStringParameters` with a key whose value is `undefined`, or no `queryStringParameters` at all
- **THEN** the request query SHALL contain only defined values, and be an empty object when none

#### Scenario: Path is passed unchanged
- **WHEN** `rawPath` is `/v1/stores/a%20b`
- **THEN** the request path SHALL be `/v1/stores/a%20b` and the router SHALL decode the segment once, with no double decoding in the adapter

#### Scenario: Source address from the gateway
- **WHEN** a TENANT_ADMIN event carries `requestContext.http.sourceIp` `203.0.113.7` and a header `x-forwarded-for: 198.51.100.9`
- **THEN** `ApiRequest.remoteAddress` SHALL be `203.0.113.7` and the header SHALL be ignored

#### Scenario: Response mapping
- **WHEN** the router returns status 201, body `{data: {...}, message: 'Store created'}` and header `x-correlation-id: abc`
- **THEN** the result SHALL have `statusCode` 201, `body` the JSON text of the body, and headers `content-type: application/json; charset=utf-8`, `cache-control: no-store`, `x-content-type-options: nosniff` and `x-correlation-id: abc`

#### Scenario: Handler headers win over defaults
- **WHEN** the router returns the header `cache-control: public, max-age=300` (ADMIN `GET /.well-known/jwks.json`)
- **THEN** the result header `cache-control` SHALL be `public, max-age=300`

#### Scenario: Response without body
- **WHEN** the router returns a status with no body
- **THEN** the result `body` SHALL be the empty string and SHALL NOT be the text `undefined`

#### Scenario: Status passes through
- **WHEN** the router returns 404, 405 (with `allow`), 409, 422, 429 (with `retry-after`) or 500
- **THEN** `statusCode` and the listed headers SHALL be returned unchanged

#### Scenario: No second router
- **WHEN** the code of `src/handlers/` is searched for route patterns and for authentication code
- **THEN** none SHALL be found outside the adapter's own tests

### Requirement: Body limits and JSON errors are defined once
In ADMIN and TENANT_ADMIN the body size limit and the JSON error answers SHALL live in one module used by both
the adapter and the local harness.

#### Scenario: Invalid JSON
- **WHEN** the event body is `{not json` (not base64)
- **THEN** the handler SHALL return 400 with the error code `INVALID_JSON` in the repo's error body format, and the router SHALL not be called

#### Scenario: Body above 1 MiB
- **WHEN** the decoded body is larger than 1,048,576 bytes
- **THEN** the handler SHALL return 413 with the code `PAYLOAD_TOO_LARGE` and the router SHALL not be called

#### Scenario: Same answer from the harness
- **WHEN** the harness receives the same invalid JSON and the same oversize body
- **THEN** it SHALL answer with the same status, code and body as the Lambda handler

#### Scenario: Existing server tests unchanged
- **WHEN** the existing `server.db.test.ts` (ADMIN), `store-routes.db.test.ts` and `terminal-routes.db.test.ts` (TENANT_ADMIN) and `api.db.test.ts` (MAESTRA) run after the change
- **THEN** they SHALL pass with no change to their expected statuses, codes or bodies

### Requirement: Runtime is built once and a failed start is retried
The `api` handler SHALL build its runtime (pools, services) on the first invocation, reuse it for later
invocations of the same container, and SHALL discard a failed start so the next invocation tries again.

#### Scenario: Reuse
- **WHEN** the handler is invoked 3 times in one container with a counting runtime factory
- **THEN** the factory SHALL be called once

#### Scenario: Failed start is not cached
- **WHEN** the factory rejects on the first invocation and succeeds on the second
- **THEN** the first invocation SHALL return 500 `INTERNAL_ERROR` with no detail of the cause, the second SHALL succeed, and the factory SHALL be called twice

#### Scenario: Configuration error fails closed
- **WHEN** `ADAPTERS` is not `local` in ADMIN or TENANT_ADMIN, because the AWS adapters do not exist yet
- **THEN** the runtime factory SHALL throw a configuration error naming the variable and the handler SHALL answer 500 without falling back to file adapters

#### Scenario: Deferred work is completed before returning
- **WHEN** a TENANT_ADMIN response carries a `deferred` function (the audit of an expired PIN)
- **THEN** the handler SHALL await it before returning, and a failure of the deferred work SHALL be logged by type and SHALL NOT change the response

### Requirement: Local harness calls the same handler
The `node:http` server SHALL remain only as a development harness, SHALL build an `APIGatewayProxyEventV2` from
each request and SHALL call the exported `handler` of `src/handlers/api.ts`, and SHALL contain no routing.

#### Scenario: Same answers
- **WHEN** a fixed set of requests (one per status class: 200, 201, 400, 401, 403, 404, 405, 409, 413, 422) is sent to the harness and the same events are passed to `handler`
- **THEN** status, headers and body SHALL be equal for both

#### Scenario: Harness maps source address
- **WHEN** a TENANT_ADMIN request reaches the harness from `127.0.0.1`
- **THEN** the event SHALL carry `requestContext.http.sourceIp` `127.0.0.1`

#### Scenario: Dev script
- **WHEN** `npm run dev` starts in each repo
- **THEN** it SHALL start the harness over the Lambda handler on the same port as before (MAESTRA `HTTP_PORT` as configured, ADMIN 3100, TENANT_ADMIN 3200) and the existing curl examples of `docs/api.md` SHALL still work

#### Scenario: Harness is not a deployable entry point
- **WHEN** the config test reads `serverless.yml`
- **THEN** no function handler SHALL point at `src/http/server` or at a file under `scripts/`

### Requirement: Invocation without AWS
The `api` function SHALL be invocable locally with `npx serverless invoke local`, with a sample event, so the
agent can check a route through the real handler path.

#### Scenario: Invoke local
- **WHEN** `npx serverless invoke local -f api --stage local --path events/get-stores.json` runs with a database up and a valid dev token in the event
- **THEN** the output SHALL be a result object with `statusCode` 200 and a JSON `body`

#### Scenario: Sample events are kept
- **WHEN** the repo is inspected
- **THEN** it SHALL hold `events/*.json` samples (a `GET` with query, a `POST` with JSON, a preflight `OPTIONS`) that the adapter test also loads, so a sample cannot rot
