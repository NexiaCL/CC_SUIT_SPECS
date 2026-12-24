# Step 10: manual checks with curl and a local database

Change `maestra-aws-runtime-adapters`, tasks 10.1, 10.2, 10.3 and 11.1. Run on 2026-12-13 on Node 22.22.3 against the
compiled code of `CC_SUIT_MAESTRA/backend` (`dist/`) and its Compose database
(`maestra-feature-maestra-aws-runtime-adapters-db-1`, port 55433). No AWS call was made: the credentials of this
machine are not valid, and the SSM reader was replaced by a file with the parameters of a customer `acme`.

## 10.1 The `api` function over HTTP with a start that reads its parameters

The harness wraps the real `startApiRuntime`, `createApiHandler`, `createEnvironmentSource` and `composeApi` in the
HTTP server of the project, with `TENANT_ALIAS=acme`, `ENVIRONMENT=qa` and a file instead of SSM. The file was read on
every call so a parameter could be added while the server ran.

| Step | Request | Result |
| --- | --- | --- |
| 1. `app-secret` missing | `GET /health` | `500 {"message":"Unexpected error","code":"INTERNAL_ERROR"}`; the log says `api: configuration is incomplete (The parameter app-secret of the database is missing)` and holds no value; three reads of SSM (customer database, customer secrets, platform) |
| 2. parameter added, no restart | `GET /health` | `200 {"data":{"status":"ok"},"message":"OK"}`; the failed start was dropped and retried (reads 4 to 6) |
| 3. warm container | `GET /health` again | `200`, no new read of SSM (the counter stayed at 6) |
| 4. protected route | `GET /v1/stores` without a token | `401 {"message":"A valid bearer token is required","code":"UNAUTHORIZED"}` |

Requirements covered: a start reads its parameters once before it builds anything; a start that cannot read them fails
closed with the standard body, names the parameter and not a value, and retries on the next invocation.

## 10.2 `tenantBootstrap` against the Compose database

The compiled `createTenantBootstrapEntry` with `composeConsumer`, the consumer role of the local database and the same
parameters file plus a generated `tenant-activated` event for a new tenant.

| Call | Outcome | Rows of the tenant afterwards |
| --- | --- | --- |
| first | `{"outcome":"seeded"}` | `tenant_ref` 1, `tenant_change_counter` 1, `processed_event` 1, `unit_of_measure` 5 |
| second | `{"outcome":"present"}` | unchanged |
| without the event (`NO_EVENT=1`) | `{"outcome":"absent"}` twice | nothing written |

The tenant was deleted afterwards (`DELETE FROM tenant_ref` cascades): `tenant_ref`, `unit_of_measure` and
`processed_event` are back to 0.

## 11.1 End-to-end with Playwright

Not applicable: this change has no UI.

## What was not checked

Nothing here ran in AWS: the real SSM client (`SsmParameterReader`, proved with a fake client), the layers, the VPC-less
functions and the invocation of the function by the run are first exercised by the QA customer of task 15.1, which
creates real resources and needs the approval of the user.
