# Step 11 Report - curl and invoke local, CC_SUIT_MAESTRA

- Date: 2026-12-03
- Change: pos-serverless-v3-alignment (group M, tasks M11, M12)
- Agent: cc-maestra-agent (factory job 022-serverless-v3-maestra)

M12.1: N/A. This change builds no user interface in this repo (the catalogue web console is a separate change).

## Setup

Database as in the step 10 report. A tenant row (`tenant_ref` and `tenant_change_counter`, tenant `11111111-1111-4111-8111-111111111111`) was inserted with `psql`, the five template units seeded with `npm run seed:units -- --tenant ...`. `PORT=3055 DEV_TOKEN_TENANTS=A=<tenant> npm run dev` started the harness (`node:http` server over the `api` handler, bound to 127.0.0.1). Bearer tokens are redacted below.

## Harness (curl), every command and response

| # | Request | Status | Body (shortened) |
|---|---|---|---|
| 1 | `GET /v1/stores?limit=2` reader token | 200 | `{"data":[],"pagination":{"limit":2,"nextCursor":null},"message":"Stores retrieved successfully"}` |
| 2 | `POST /v1/units` manager token, `{"code":"tst","name":"Test unit","dimension":"OTHER","factorToReference":"1","isReference":true,"quantityScale":2}` | 201 | `{"data":{"id":"1c6693dc-...","code":"tst",...,"rowVersion":6},"message":"Unit created successfully"}` |
| 3 | `POST /v1/products` (product BUT, base unit `g`, presentations BASE = 1 g and P250 = 250 g) | 201 | product with one variant and two presentations |
| 4 | `GET /v1/presentations/{P250}/base-quantity?quantity=6` | 200 | `"enteredQuantity":"6","baseQuantity":"1500.000000","baseUnit":{"code":"g"}` (6 x 250 g) |
| 5 | `PATCH /v1/units/{id}` `If-Match: "99"` (stale) | 409 | `VERSION_CONFLICT` |
| 6 | `PATCH /v1/units/{id}` correct `If-Match` | 200 | `rowVersion` 7, name changed |
| 7 | `PATCH /v1/units/{id}` no `If-Match` | 428 | `PRECONDITION_REQUIRED` |
| 8 | `GET /v1/stores` no token | 401 | `UNAUTHORIZED` |
| 9 | `GET /v1/nope` | 404 | `NOT_FOUND` |
| 10 | `DELETE /v1/stores` | 405, `allow: GET` | `METHOD_NOT_ALLOWED` |
| 11 | `GET /v1/stores/%zz` | 400 | `{"message":"The path is not valid","code":"BAD_REQUEST"}` |
| 12 | `POST /v1/units` body `{"code":"x"}` | 400 | `VALIDATION_ERROR` with the missing fields |
| 13 | `POST /v1/units` body of 1,100,000 bytes | 413 | `PAYLOAD_TOO_LARGE` |
| 14 | `OPTIONS /v1/units` origin `http://localhost:4202` | 204 | `access-control-allow-origin: http://localhost:4202`, methods `GET,POST,PATCH,PUT`, headers `authorization,content-type,if-match,x-correlation-id`, `max-age: 600` |

Note: the first attempts to create a unit and a product returned 404 and 422 because the tenant had no `tenant_change_counter` row and the product had no base presentation; both were fixture errors, fixed, and the table above shows the final runs. Validation errors in this API are 400 `VALIDATION_ERROR`; a business-rule refusal is 422 (for example `REFERENCE_UNIT_EXISTS`, `MIN_INCREMENT_REQUIRED`).

## invoke local (`npx serverless invoke local -f api --stage local --path <event>`)

The dev tokens of the harness are signed by an in-memory key, so a throwaway script served a key set on `127.0.0.1:3100` (the `jwksUrl` of the stage `local`) and wrote tokens signed by it. Unauthenticated cases need no key set.

| Event | statusCode | Same as harness |
|---|---|---|
| `GET /v1/units?limit=2`, reader token | 200, list of units | yes (same body shape as curl 1) |
| `POST /v1/units` JSON body (dimension AREA) | 201, `Unit created successfully` | yes (curl 2) |
| `POST /v1/units` JSON body, unit of dimension OTHER while one exists | 422 `REFERENCE_UNIT_EXISTS` | n/a (extra 422 case) |
| `POST /v1/units` body `{"code":"x"}` | 400 `VALIDATION_ERROR`, same issue list | yes (curl 12) |
| `GET /v1/stores`, no token | 401 `UNAUTHORIZED` | yes (curl 8) |
| `GET /v1/nope` | 404 `NOT_FOUND` | yes (curl 9) |
| `DELETE /v1/stores` | 405, `allow: GET` | yes (curl 10) |
| `GET /v1/stores/%zz` | 400 `BAD_REQUEST` | yes (curl 11) |
| `POST /v1/units`, body 1,100,000 bytes | 413 `PAYLOAD_TOO_LARGE` | yes (curl 13) |
| token valid but key set unreachable (first attempt, nothing on port 3100) | 500 `INTERNAL_ERROR`, log `unhandled error in GET /v1/stores: TypeError`, no value in the log | fail closed, as the spec requires |
| `events/options-preflight.json` | 405 `METHOD_NOT_ALLOWED` | **differs by design** |

The preflight difference: on AWS the HTTP API answers `OPTIONS` itself from `provider.httpApi.cors` and never calls the Lambda; the harness imitates that from the same CORS constant, so curl shows 204 with the CORS headers, while `invoke local` calls the handler directly and the router has no `OPTIONS` route. The rendered CORS block is in `serverless print --stage local`.

## Guard

`STAGE=dev node dist-dev/scripts/dev-server.js` exits 1 with "The development server runs only with STAGE=local or no STAGE set" before any port or connection.

## Restore (M11.5)

Harness and key set processes stopped (no listener on 3055 or 3100). The tenant rows were deleted; `audit_log` kept 18 rows (append-only), so `npm run db:reset` was run and the table counts equal the baseline of the step 10 report.
