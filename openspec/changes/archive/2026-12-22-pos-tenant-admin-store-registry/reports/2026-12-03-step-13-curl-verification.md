# Step 13 Report - Manual Endpoint Testing with curl

- Date: 2026-12-03
- Change: pos-tenant-admin-store-registry
- Agent: cc-tenant-admin-agent (factory job 006-pos-tenant-admin-store-registry)
- Repository: `CC_SUIT_TENANT_ADMIN` worktree, branch `factory/006-pos-tenant-admin-store-registry`

Every command below was run by the agent against the real dev server (`npm run dev`, local adapters) and the Dockerized PostgreSQL; the responses are the real output. Presentation only: tokens are written as the shell variables that held them (`$TA_ADMIN` and so on), the `Date`, `Connection`, `Keep-Alive`, `Transfer-Encoding`, `cache-control` and `x-content-type-options` headers are dropped, and the value of `x-correlation-id` is shown as `<uuid>`. Lines longer than 1500 characters (the list and full-state answers) are cut at that length in this file; they were complete in the run.

Notes on the run:

- Tokens come from `npm run dev:token`, which signs K2-shaped tokens with a development key under `.local/` (git-ignored) and writes the public half as the fake key set `.local/jwks.json`; the server verifies them through `KEYSET_FILE`. Real K2 tokens from `CC_SUIT_ADMIN` are verified the same way through `KEYSET_URL`.
- Variables: `TA_ADMIN` and `TB_ADMIN` are `tenant_admin` tokens of T-A and T-B, `TA_USER` is a T-A token with no role, `TA_EXPIRED` was issued 2000 s ago, `STAFF` has the audience `platform-admin`, `KEY` is the dev `K3_SERVICE_KEY`.
- T-A is tenant `5b1f3c2e-8a44-4d7b-b2d1-0000000000a1` (limit `max_stores` 4), T-B is `5b1f3c2e-8a44-4d7b-b2d1-0000000000b1` (limit 4), both country CL, both activated by golden K1 events.
- Tokens last 900 s. The whole run took well under that.
- The expected status of every line matched (see the summary at the end).

## 13.1 Environment, K1 events for T-A and T-B, dev server

Database: PostgreSQL 16.16, Compose project `job006-tadmin`, port 55434, migrated with `npm run db:migrate` (8 changesets). Baseline: all tables empty (see the step 12 report).

K1 events for both tenants were written to `.local/k1-events.jsonl` (the golden `tenant-activated` example retargeted at each tenant) and applied through the consumer entry point:

```
$ npm run k1:consume
> cc-suit-tenant-admin@0.1.0 k1:consume
> npm run build --silent && node dist/scripts/k1-consume.js

k1:consume: handled 2 of 2 record(s)

$ psql -c "select tenant_id, status, country_code, max_stores, last_k1_version, event_seq from tenant_ref order by tenant_id"
5b1f3c2e-8a44-4d7b-b2d1-0000000000a1|active|CL|4|1|0
5b1f3c2e-8a44-4d7b-b2d1-0000000000b1|active|CL|4|1|0

$ npm run dev
cc-suit-tenant-admin dev server listening on http://127.0.0.1:3200

$ curl -s -i http://127.0.0.1:3200/v1/stores
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
x-content-type-options: nosniff
x-correlation-id: <uuid>

{"message":"A valid credential is required","code":"UNAUTHENTICATED"}
```

## 13.2 to 13.5 Create, limit, change, close, read

```text
### 13.2 POST /v1/stores

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S01","name":"Centro"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"store_id":"facb1adb-5ea9-47c0-918a-026b9c402137","code":"S01","name":"Centro","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.020Z","updated_at":"2026-12-03T06:05:25.020Z","closed_at":null},"message":"Store created"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"s01","name":"Otra"}'
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"A store with this code already exists","code":"STORE_CODE_CONFLICT"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S09","name":"Con id","store_id":"11111111-1111-4111-8111-111111111111"}'
HTTP/1.1 422 Unprocessable Entity
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"Fields not accepted: store_id","code":"UNKNOWN_FIELD"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S09","name":"Otro tenant","tenant_id":"5b1f3c2e-8a44-4d7b-b2d1-0000000000b1"}'
HTTP/1.1 422 Unprocessable Entity
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"Fields not accepted: tenant_id","code":"UNKNOWN_FIELD"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"s 01","name":"Bad code"}'
HTTP/1.1 422 Unprocessable Entity
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"Invalid value for: code (1 to 20 letters, digits or hyphens)","code":"VALIDATION_FAILED"}
$ curl -s -i -H "Authorization: Bearer $TA_USER" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S09","name":"Sin rol"}'
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}
$ curl -s -i -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S09","name":"Sin token"}'
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"A valid credential is required","code":"UNAUTHENTICATED"}
$ curl -s -i -H "Authorization: Bearer $TA_EXPIRED" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S09","name":"Token vencido"}'
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"A valid credential is required","code":"UNAUTHENTICATED"}
$ curl -s -i -H "Authorization: Bearer $STAFF" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S09","name":"Token de staff"}'
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"A valid credential is required","code":"UNAUTHENTICATED"}
T-B can use the same code S01:

$ curl -s -i -H "Authorization: Bearer $TB_ADMIN" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S01","name":"Centro de B"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"store_id":"7f2817bb-66c0-4145-abb6-b74e49cdf5e2","code":"S01","name":"Centro de B","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.336Z","updated_at":"2026-12-03T06:05:25.336Z","closed_at":null},"message":"Store created"}
### 13.3 The limit (max_stores 4 for T-A)

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S02","name":"Sucursal 02"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"store_id":"34594565-b2da-4934-a68d-53b74ca30187","code":"S02","name":"Sucursal 02","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.394Z","updated_at":"2026-12-03T06:05:25.394Z","closed_at":null},"message":"Store created"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S03","name":"Sucursal 03"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"store_id":"a09cfd2e-d946-4c50-ba0e-50211cfee084","code":"S03","name":"Sucursal 03","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.460Z","updated_at":"2026-12-03T06:05:25.460Z","closed_at":null},"message":"Store created"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S04","name":"Sucursal 04"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"store_id":"248b003e-b28a-4041-a7b5-1fba4c0f68de","code":"S04","name":"Sucursal 04","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.520Z","updated_at":"2026-12-03T06:05:25.520Z","closed_at":null},"message":"Store created"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S05","name":"Quinta"}'
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"The store limit of the plan (4) is reached","code":"STORE_LIMIT_REACHED"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -X POST http://127.0.0.1:3200/v1/stores/248b003e-b28a-4041-a7b5-1fba4c0f68de/close
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"store_id":"248b003e-b28a-4041-a7b5-1fba4c0f68de","code":"S04","name":"Sucursal 04","country_code":"CL","status":"closed","version":2,"created_at":"2026-12-03T06:05:25.520Z","updated_at":"2026-12-03T06:05:25.618Z","closed_at":"2026-12-03T06:05:25.618Z"},"message":"Store closed"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S05","name":"Quinta"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"store_id":"36269270-622c-4c07-b6f3-e51ee371df0f","code":"S05","name":"Quinta","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.750Z","updated_at":"2026-12-03T06:05:25.750Z","closed_at":null},"message":"Store created"}
### 13.4 PATCH and close

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X PATCH http://127.0.0.1:3200/v1/stores/facb1adb-5ea9-47c0-918a-026b9c402137 -d '{"name":"Centro Norte","expected_version":1}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"store_id":"facb1adb-5ea9-47c0-918a-026b9c402137","code":"S01","name":"Centro Norte","country_code":"CL","status":"active","version":2,"created_at":"2026-12-03T06:05:25.020Z","updated_at":"2026-12-03T06:05:25.800Z","closed_at":null},"message":"Store updated"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X PATCH http://127.0.0.1:3200/v1/stores/facb1adb-5ea9-47c0-918a-026b9c402137 -d '{"name":"Centro Norte","expected_version":1}'
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"The store was changed by someone else: reload it and try again","code":"VERSION_CONFLICT"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X PATCH http://127.0.0.1:3200/v1/stores/facb1adb-5ea9-47c0-918a-026b9c402137 -d '{"name":"Centro Norte","expected_version":2}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"store_id":"facb1adb-5ea9-47c0-918a-026b9c402137","code":"S01","name":"Centro Norte","country_code":"CL","status":"active","version":2,"created_at":"2026-12-03T06:05:25.020Z","updated_at":"2026-12-03T06:05:25.800Z","closed_at":null},"message":"Store updated"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X PATCH http://127.0.0.1:3200/v1/stores/facb1adb-5ea9-47c0-918a-026b9c402137 -d '{"country_code":"MX","expected_version":2}'
HTTP/1.1 422 Unprocessable Entity
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"Fields not accepted: country_code","code":"UNKNOWN_FIELD"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X PATCH http://127.0.0.1:3200/v1/stores/34594565-b2da-4934-a68d-53b74ca30187 -d '{"code":"S01","expected_version":1}'
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"A store with this code already exists","code":"STORE_CODE_CONFLICT"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -X POST http://127.0.0.1:3200/v1/stores/34594565-b2da-4934-a68d-53b74ca30187/close
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"store_id":"34594565-b2da-4934-a68d-53b74ca30187","code":"S02","name":"Sucursal 02","country_code":"CL","status":"closed","version":2,"created_at":"2026-12-03T06:05:25.394Z","updated_at":"2026-12-03T06:05:25.970Z","closed_at":"2026-12-03T06:05:25.970Z"},"message":"Store closed"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X PATCH http://127.0.0.1:3200/v1/stores/34594565-b2da-4934-a68d-53b74ca30187 -d '{"name":"Cerrada","expected_version":2}'
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"The store is closed and cannot be changed","code":"STORE_CLOSED"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -X POST http://127.0.0.1:3200/v1/stores/34594565-b2da-4934-a68d-53b74ca30187/close
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"The store is already closed","code":"STORE_CLOSED"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -X DELETE http://127.0.0.1:3200/v1/stores/34594565-b2da-4934-a68d-53b74ca30187
HTTP/1.1 405 Method Not Allowed
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"Method not allowed","code":"METHOD_NOT_ALLOWED"}
### 13.5 GET

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" http://127.0.0.1:3200/v1/stores
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"items":[{"store_id":"facb1adb-5ea9-47c0-918a-026b9c402137","code":"S01","name":"Centro Norte","country_code":"CL","status":"active","version":2,"created_at":"2026-12-03T06:05:25.020Z","updated_at":"2026-12-03T06:05:25.800Z","closed_at":null},{"store_id":"34594565-b2da-4934-a68d-53b74ca30187","code":"S02","name":"Sucursal 02","country_code":"CL","status":"closed","version":2,"created_at":"2026-12-03T06:05:25.394Z","updated_at":"2026-12-03T06:05:25.970Z","closed_at":"2026-12-03T06:05:25.970Z"},{"store_id":"a09cfd2e-d946-4c50-ba0e-50211cfee084","code":"S03","name":"Sucursal 03","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.460Z","updated_at":"2026-12-03T06:05:25.460Z","closed_at":null},{"store_id":"248b003e-b28a-4041-a7b5-1fba4c0f68de","code":"S04","name":"Sucursal 04","country_code":"CL","status":"closed","version":2,"created_at":"2026-12-03T06:05:25.520Z","updated_at":"2026-12-03T06:05:25.618Z","closed_at":"2026-12-03T06:05:25.618Z"},{"store_id":"36269270-622c-4c07-b6f3-e51ee371df0f","code":"S05","name":"Quinta","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.750Z","updated_at":"2026-12-03T06:05:25.750Z","closed_at":null}],"next_cursor":null},"message":"OK"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" 'http://127.0.0.1:3200/v1/stores?status=closed'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"items":[{"store_id":"34594565-b2da-4934-a68d-53b74ca30187","code":"S02","name":"Sucursal 02","country_code":"CL","status":"closed","version":2,"created_at":"2026-12-03T06:05:25.394Z","updated_at":"2026-12-03T06:05:25.970Z","closed_at":"2026-12-03T06:05:25.970Z"},{"store_id":"248b003e-b28a-4041-a7b5-1fba4c0f68de","code":"S04","name":"Sucursal 04","country_code":"CL","status":"closed","version":2,"created_at":"2026-12-03T06:05:25.520Z","updated_at":"2026-12-03T06:05:25.618Z","closed_at":"2026-12-03T06:05:25.618Z"}],"next_cursor":null},"message":"OK"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" 'http://127.0.0.1:3200/v1/stores?status=active&limit=2'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"items":[{"store_id":"facb1adb-5ea9-47c0-918a-026b9c402137","code":"S01","name":"Centro Norte","country_code":"CL","status":"active","version":2,"created_at":"2026-12-03T06:05:25.020Z","updated_at":"2026-12-03T06:05:25.800Z","closed_at":null},{"store_id":"a09cfd2e-d946-4c50-ba0e-50211cfee084","code":"S03","name":"Sucursal 03","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.460Z","updated_at":"2026-12-03T06:05:25.460Z","closed_at":null}],"next_cursor":"S03"},"message":"OK"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" http://127.0.0.1:3200/v1/stores/facb1adb-5ea9-47c0-918a-026b9c402137
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"store_id":"facb1adb-5ea9-47c0-918a-026b9c402137","code":"S01","name":"Centro Norte","country_code":"CL","status":"active","version":2,"created_at":"2026-12-03T06:05:25.020Z","updated_at":"2026-12-03T06:05:25.800Z","closed_at":null},"message":"OK"}
$ curl -s -i -H "Authorization: Bearer $TB_ADMIN" http://127.0.0.1:3200/v1/stores/facb1adb-5ea9-47c0-918a-026b9c402137
HTTP/1.1 404 Not Found
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"The store was not found","code":"STORE_NOT_FOUND"}
$ curl -s -i -H "Authorization: Bearer $TB_ADMIN" http://127.0.0.1:3200/v1/stores/927470ad-5991-4404-a5e7-5de1b1169423
HTTP/1.1 404 Not Found
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"The store was not found","code":"STORE_NOT_FOUND"}
$ curl -s -i -H "Authorization: Bearer $TA_USER" http://127.0.0.1:3200/v1/stores/facb1adb-5ea9-47c0-918a-026b9c402137
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"store_id":"facb1adb-5ea9-47c0-918a-026b9c402137","code":"S01","name":"Centro Norte","country_code":"CL","status":"active","version":2,"created_at":"2026-12-03T06:05:25.020Z","updated_at":"2026-12-03T06:05:25.800Z","closed_at":null},"message":"OK"}
$ curl -s -i -H "X-Service-Key: $KEY" http://127.0.0.1:3200/k3/tenants/5b1f3c2e-8a44-4d7b-b2d1-0000000000a1/stores
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"tenant_id":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","last_event_seq":8,"stores":[{"store_id":"facb1adb-5ea9-47c0-918a-026b9c402137","code":"S01","name":"Centro Norte","country_code":"CL","status":"active","version":2,"created_at":"2026-12-03T06:05:25.020Z","updated_at":"2026-12-03T06:05:25.800Z","closed_at":null},{"store_id":"34594565-b2da-4934-a68d-53b74ca30187","code":"S02","name":"Sucursal 02","country_code":"CL","status":"closed","version":2,"created_at":"2026-12-03T06:05:25.394Z","updated_at":"2026-12-03T06:05:25.970Z","closed_at":"2026-12-03T06:05:25.970Z"},{"store_id":"a09cfd2e-d946-4c50-ba0e-50211cfee084","code":"S03","name":"Sucursal 03","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.460Z","updated_at":"2026-12-03T06:05:25.460Z","closed_at":null},{"store_id":"248b003e-b28a-4041-a7b5-1fba4c0f68de","code":"S04","name":"Sucursal 04","country_code":"CL","status":"closed","version":2,"created_at":"2026-12-03T06:05:25.520Z","updated_at":"2026-12-03T06:05:25.618Z","closed_at":"2026-12-03T06:05:25.618Z"},{"store_id":"36269270-622c-4c07-b6f3-e51ee371df0f","code":"S05","name":"Quinta","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.750Z","updated_at":"2026-12-03T06:05:25.750Z","closed_at":null}]},"message":"OK"}
$ curl -s -i -H "X-Service-Key: $KEY" 'http://127.0.0.1:3200/k3/tenants/5b1f3c2e-8a44-4d7b-b2d1-0000000000a1/events?after=2&limit=100'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"tenant_id":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","events":[{"tenantSeq":3,"event":{"eventId":"c98a5892-2bca-4311-843c-55e28b3a4c83","eventType":"store-created","tenantId":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","occurredAt":"2026-12-03T06:05:25.463Z","version":1,"schemaVersion":1,"data":{"code":"S03","name":"Sucursal 03","storeId":"a09cfd2e-d946-4c50-ba0e-50211cfee084","countryCode":"CL","legalEntityRef":null}}},{"tenantSeq":4,"event":{"eventId":"ff1bcbaa-ef34-4064-af74-57fd5fae41b7","eventType":"store-created","tenantId":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","occurredAt":"2026-12-03T06:05:25.523Z","version":1,"schemaVersion":1,"data":{"code":"S04","name":"Sucursal 04","storeId":"248b003e-b28a-4041-a7b5-1fba4c0f68de","countryCode":"CL","legalEntityRef":null}}},{"tenantSeq":5,"event":{"eventId":"46bc3d40-cd45-46bb-82a6-bd42fd00386a","eventType":"store-closed","tenantId":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","occurredAt":"2026-12-03T06:05:25.621Z","version":2,"schemaVersion":1,"data":{"storeId":"248b003e-b28a-4041-a7b5-1fba4c0f68de"}}},{"tenantSeq":6,"event":{"eventId":"b36968ce-c6bd-45a4-ab82-9b6d9920146e","eventType":"store-created","tenantId":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","occurredAt":"2026-12-03T06:05:25.754Z","version":1,"schemaVersion":1,"data":{"code":"S05","name":"Quinta","storeId":"36269270-622c-4c07-b6f3-e51ee371df0f","countryCode":"CL","legalEntityRef":null}}},{"tenantSeq":7,"event":{"eventId":"9964ffc1-cb22-4f03-98ad-bb4506ee3b77","eventType":"s
$ curl -s -i -H "X-Service-Key: wrong" http://127.0.0.1:3200/k3/tenants/5b1f3c2e-8a44-4d7b-b2d1-0000000000a1/stores
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"A valid credential is required","code":"UNAUTHENTICATED"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" http://127.0.0.1:3200/k3/tenants/5b1f3c2e-8a44-4d7b-b2d1-0000000000a1/stores
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"A valid credential is required","code":"UNAUTHENTICATED"}```

## 13.6 to 13.7 Relay, replay, suspension

```text
### 13.6 Relay and replay

$ npm run relay:once
relay: published 9 event(s)

$ wc -l .local/k3-events.jsonl
9

$ jq -c '[.tenantId[-4:], .eventType, .version, .eventId]' .local/k3-events.jsonl
["00a1","store-created",1,"584fe64e-0e52-4be5-8c70-999da4b5f061"]
["00a1","store-created",1,"e1c6fa5c-231b-4b7a-bbc4-761567b956b0"]
["00a1","store-created",1,"c98a5892-2bca-4311-843c-55e28b3a4c83"]
["00a1","store-created",1,"ff1bcbaa-ef34-4064-af74-57fd5fae41b7"]
["00a1","store-closed",2,"46bc3d40-cd45-46bb-82a6-bd42fd00386a"]
["00a1","store-created",1,"b36968ce-c6bd-45a4-ab82-9b6d9920146e"]
["00a1","store-changed",2,"9964ffc1-cb22-4f03-98ad-bb4506ee3b77"]
["00a1","store-closed",2,"f3f6cf67-1f24-4c37-b6c1-3b50733753b4"]
["00b1","store-created",1,"53471abf-317b-480f-a5c0-bc8cfb1c4bd8"]

$ npm run relay:once   # nothing is pending any more
relay: published 0 event(s)

$ psql: events of T-A, published flags
1|store-created|1|t|1
2|store-created|1|t|1
3|store-created|1|t|1
4|store-created|1|t|1
5|store-closed|2|t|1
6|store-created|1|t|1
7|store-changed|2|t|1
8|store-closed|2|t|1

$ npm run k3:replay -- --tenant 5b1f3c2e-8a44-4d7b-b2d1-0000000000a1 --from 1 --to 3 --operator ops-curl
k3:replay: republished 3 event(s) of tenant 5b1f3c2e-8a44-4d7b-b2d1-0000000000a1 (tenant_seq 1 to 3)

$ ids of the 3 replayed events (last 3 lines) against the originals (first 3 lines of T-A)
originals:
584fe64e-0e52-4be5-8c70-999da4b5f061
e1c6fa5c-231b-4b7a-bbc4-761567b956b0
c98a5892-2bca-4311-843c-55e28b3a4c83
replayed:
584fe64e-0e52-4be5-8c70-999da4b5f061
e1c6fa5c-231b-4b7a-bbc4-761567b956b0
c98a5892-2bca-4311-843c-55e28b3a4c83
IDENTICAL: the replayed event ids equal the original ids

$ npm run k3:replay -- --tenant 5b1f3c2e-8a44-4d7b-b2d1-0000000000a1 --from 50 --to 60 --operator ops-curl   # no events in range
k3:replay: no events of this tenant in tenant_seq 50 to 60; nothing published
exit code: 1

$ psql: no new store_event rows, one k3.replayed audit record
8
k3.replayed|ops-curl|{"to": 3, "from": 1, "count": 3}

$ curl feed after the replay: same events, same ids

$ curl -s -i -H "X-Service-Key: $KEY" 'http://127.0.0.1:3200/k3/tenants/5b1f3c2e-8a44-4d7b-b2d1-0000000000a1/events?after=7&limit=100'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"tenant_id":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","events":[{"tenantSeq":8,"event":{"eventId":"f3f6cf67-1f24-4c37-b6c1-3b50733753b4","eventType":"store-closed","tenantId":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","occurredAt":"2026-12-03T06:05:25.973Z","version":2,"schemaVersion":1,"data":{"storeId":"34594565-b2da-4934-a68d-53b74ca30187"}}}],"next_after":8},"message":"OK"}
### 13.7 Suspend T-A through a K1 event
$ npm run k1:consume   # the file still holds the two activations: they are duplicates and change nothing
k1:consume: handled 3 of 3 record(s)

5b1f3c2e-8a44-4d7b-b2d1-0000000000a1|suspended|4|2
5b1f3c2e-8a44-4d7b-b2d1-0000000000b1|active|4|1

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S06","name":"Suspendida"}'
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"The tenant is suspended: stores cannot be changed","code":"TENANT_SUSPENDED"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X PATCH http://127.0.0.1:3200/v1/stores/facb1adb-5ea9-47c0-918a-026b9c402137 -d '{"name":"Nuevo","expected_version":2}'
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"The tenant is suspended: stores cannot be changed","code":"TENANT_SUSPENDED"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -X POST http://127.0.0.1:3200/v1/stores/facb1adb-5ea9-47c0-918a-026b9c402137/close
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"message":"The tenant is suspended: stores cannot be changed","code":"TENANT_SUSPENDED"}
$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" http://127.0.0.1:3200/v1/stores
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"items":[{"store_id":"facb1adb-5ea9-47c0-918a-026b9c402137","code":"S01","name":"Centro Norte","country_code":"CL","status":"active","version":2,"created_at":"2026-12-03T06:05:25.020Z","updated_at":"2026-12-03T06:05:25.800Z","closed_at":null},{"store_id":"34594565-b2da-4934-a68d-53b74ca30187","code":"S02","name":"Sucursal 02","country_code":"CL","status":"closed","version":2,"created_at":"2026-12-03T06:05:25.394Z","updated_at":"2026-12-03T06:05:25.970Z","closed_at":"2026-12-03T06:05:25.970Z"},{"store_id":"a09cfd2e-d946-4c50-ba0e-50211cfee084","code":"S03","name":"Sucursal 03","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.460Z","updated_at":"2026-12-03T06:05:25.460Z","closed_at":null},{"store_id":"248b003e-b28a-4041-a7b5-1fba4c0f68de","code":"S04","name":"Sucursal 04","country_code":"CL","status":"closed","version":2,"created_at":"2026-12-03T06:05:25.520Z","updated_at":"2026-12-03T06:05:25.618Z","closed_at":"2026-12-03T06:05:25.618Z"},{"store_id":"36269270-622c-4c07-b6f3-e51ee371df0f","code":"S05","name":"Quinta","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T06:05:25.750Z","updated_at":"2026-12-03T06:05:25.750Z","closed_at":null}],"next_cursor":null},"message":"OK"}
$ curl -s -i -H "X-Service-Key: $KEY" http://127.0.0.1:3200/k3/tenants/5b1f3c2e-8a44-4d7b-b2d1-0000000000a1/events?after=100
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
x-correlation-id: <uuid>

{"data":{"tenant_id":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","events":[],"next_after":100},"message":"OK"}```

The WARN log line that the dev server wrote for the refused fifth store (13.3), taken from its console:

```
{"level":"WARN","code":"STORE_LIMIT_REACHED","tenantId":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","activeStores":4,"limit":4,"correlationId":"73dd8a1a-dc85-4503-85a6-25e5aebd795d"}
```

## 13.8 Restore

```
$ pkill -f dist/scripts/dev-server.js        # dev server stopped, port 3200 closed
$ npm run db:reset
Run:                          8
Liquibase: Update has been successful. Rows affected: 8
$ rm -rf .local dist .env                    # local event files, dev key, JWKS file, build output, dev .env
$ /tmp/dbstate.sh | diff baseline -          # empty: state equals the baseline of step 12.1
STATE EQUALS BASELINE (12.1)
```

State before the restore: `tenant_ref` 2, `processed_event` 3, `store` 6, `store_event` 9, `store_audit` 10, `rejected_event` 0.

## 13.9 Summary

| Check | Expected | Actual |
|---|---|---|
| Create `S01` as `tenant_admin` of T-A | 201 | 201 |
| `s01` again | 409 `STORE_CODE_CONFLICT` | 409 `STORE_CODE_CONFLICT` |
| Body with `store_id` | 422 `UNKNOWN_FIELD` | 422 `UNKNOWN_FIELD` |
| Body with `tenant_id` of T-B | 422 `UNKNOWN_FIELD` | 422 `UNKNOWN_FIELD` |
| Code `s 01` | 422 `VALIDATION_FAILED` | 422 `VALIDATION_FAILED` |
| User without role | 403 `FORBIDDEN` | 403 `FORBIDDEN` |
| No token, expired token, staff token | 401 | 401, 401, 401 |
| T-B creates `S01` too | 201 | 201 |
| `S02`, `S03`, `S04` | 201 | 201, 201, 201 |
| Fifth store | 409 `STORE_LIMIT_REACHED` (limit in the message) | 409, "The store limit of the plan (4) is reached" |
| Close `S04`, create the fifth again | 200, 201 | 200 (version 2, `closed_at` set), 201 |
| Rename `S01` with `expected_version` 1 | 200, version 2 | 200, version 2 |
| Repeat with `expected_version` 1 | 409 `VERSION_CONFLICT` | 409 `VERSION_CONFLICT` |
| Same name with `expected_version` 2 (no-op) | 200, version stays 2 | 200, version 2 |
| `country_code` in a change | 422 `UNKNOWN_FIELD` | 422 `UNKNOWN_FIELD` |
| Change `S02` to code `S01` | 409 `STORE_CODE_CONFLICT` | 409 `STORE_CODE_CONFLICT` |
| Close `S02`, change it, close it again | 200, 409 `STORE_CLOSED`, 409 `STORE_CLOSED` | 200, 409, 409 |
| `DELETE /v1/stores/{id}` | 404 or 405 | 405 `METHOD_NOT_ALLOWED` |
| List, filter `status=closed`, `status=active&limit=2`, read by id | 200 | 200 (cursor `S03` on the short page) |
| T-A store id with a T-B token, and an unknown id | 404 `STORE_NOT_FOUND`, identical | 404, identical body |
| Read with a user without role | 200 | 200 |
| Service read of the full state of T-A | 200, all states, `last_event_seq` | 200, 5 stores of T-A in both states, `last_event_seq` 8 |
| Event feed from cursor 2 | events 3 onward, original ids | 200, `tenantSeq` 3 to 8, `next_after` 8 |
| Wrong service key, tenant token on `/k3` | 401 | 401, 401 |
| `relay:once` | publishes 9 events, then 0 | "published 9 event(s)", then "published 0 event(s)" |
| `k3:replay` of 1 to 3 | same ids, no new row, one audit record | ids identical, 8 `store_event` rows still, one `k3.replayed` row |
| `k3:replay` of 50 to 60 | non-zero exit | exit code 1, nothing published |
| Suspend T-A (K1 `tenant-suspended` version 2), duplicates in the file | consumer idempotent | "handled 3 of 3", T-A suspended, T-B unchanged |
| Create, change, close while suspended | 403 `TENANT_SUSPENDED` | 403, 403, 403 |
| List and feed while suspended | 200 | 200, 200 |

Mismatches: 0.

## 14 E2E with Playwright

Task 14.1: not applicable. This change has no user interface; the Angular console is a later change (OQ-E9). No Playwright run was made.
