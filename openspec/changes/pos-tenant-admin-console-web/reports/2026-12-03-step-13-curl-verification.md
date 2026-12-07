# Step 13: curl verification (pos-tenant-admin-console-web)

Date 2026-12-03. Local harness (`node dist/scripts/dev-server.js`, port 3200, `ADAPTERS=local`), database `job021-tadmin`, identity routes served by the E2E fake issuer (port 3100, signs tokens with this unit's dev key). Tokens, refresh tokens, device credentials and PINs are masked by the script; every response header shown is a real one (names lowercased, values as sent). `x-correlation-id` values are replaced by `<uuid>`.

## Summary
- 44 calls, every status as expected: sign-in 200, 401 `INVALID_CREDENTIALS`, 403 `TENANT_SUSPENDED`; refresh 200 then 401 `INVALID_REFRESH_TOKEN` on reuse; stores 201, 409 `STORE_CODE_CONFLICT`, 422 `UNKNOWN_FIELD`, 422 `VALIDATION_FAILED`, 403 `FORBIDDEN`, 401, 404 `STORE_NOT_FOUND`, PATCH 200 and 409 `VERSION_CONFLICT`, close 200; terminals 201 (pin once), reads without a `pin` member (0 matches), PATCH, reissue (new pin once), retire 200 then 409 `TERMINAL_RETIRED`, reissue of a retired terminal 409, create in a closed store 409 `STORE_CLOSED`; fleet list, store, history, settings GET, PUT 200, 422 `VALIDATION_FAILED` (N 15), 422 `UNKNOWN_FIELD`, 403 for the read-only user.
- CORS: preflights for GET, POST, PATCH and PUT from `http://localhost:4200` answer 204 with `access-control-allow-origin`, methods `GET,POST,PATCH,PUT`, headers `authorization,content-type,if-match,x-correlation-id`; another origin gets no `access-control-allow-origin`. Actual responses carry `access-control-expose-headers: etag,x-correlation-id`.
- Error bodies: `{ message, code }` on this unit, `{ error: { code, message } }` on the identity routes. `x-correlation-id` is present on every answer. Every answer (reads and PIN answers) carries `cache-control: no-store`; the PIN is in the create and reissue answers only.
- Harness log of the run: no password, token, PIN or credential (`grep` found none).

## Model comparison (13.8)
Keys of the live answers against the TypeScript models (`/tmp` script, declared members only; `PinResult` and `FleetStoreDetail` extend other models, hence their "extra" rows):

| Route | Model | In the model, not in the answer | In the answer, not in the model |
|---|---|---|---|
| POST /v1/stores | Store | - | - |
| GET /v1/stores | Page | - | - |
| GET /v1/terminals/{id} | Terminal | - | - |
| POST .../terminals (create) | PinResult | - | terminal_id, store_id, code, name, status, version, has_valid_pin, pin_expires_at, enrolled_at, retired_at, created_at, updated_at |
| GET /v1/fleet/stores | FleetStoreList | - | - |
| GET /v1/fleet/stores (item) | FleetStoreSummary | - | - |
| GET /v1/fleet/stores/{id} | FleetStoreDetail | - | store_id, code, name, closed, status, reasons, notes, counts, pending_terminals, worst_signing_level, max_seq_behind, last_seen_at, head_stale |
| GET /v1/fleet/stores/{id} (terminal) | FleetNode | - | - |
| GET /v1/fleet/settings | FleetSettingsView | - | - |

Settings keys of the answer (effective): heartbeat_interval_seconds, offline_after_seconds, online_after_consecutive, behind_grace_seconds, queue_age_amber_seconds, clock_offset_amber_ms
History answer keys: node_id, window_seconds, transitions, open_offline_since, flap_count, as_of
Error body of this unit: keys message, code
Error body of the identity routes: keys error / code, message

Differences between `docs/api.md` and the live answers, all documentation gaps, no model change needed except the history type:
1. The fleet store detail does not list retired terminals; a store with only pending terminals is grey with `NO_NODES` and `pending_terminals` above 0. Added to `docs/api.md`.
2. The history answer shape (`node_id`, `window_seconds`, `transitions`, `open_offline_since`, `flap_count`, `as_of`) was undocumented; added to `docs/api.md` and typed as `FleetNodeHistory`.
No backend gap: every field the UI shows is returned.

## Restore (13.9)
Servers stopped, `npm run e2e:teardown` run, row counts equal the baseline of step 12.

## Transcript
```text
# Step 13 curl run, 2026-12-03T17:56:51Z

### 13.2 identity routes (fake issuer standing in for CC_SUIT_ADMIN)
## POST /auth/token (200)
HTTP 200 (token masked)
{"access_token":"<masked>","token_type":"Bearer","expires_in":900,"refresh_token":"<masked>"}

## POST /auth/token wrong password (401)
$ curl -X POST $ISS/auth/token -d '{"tenant_alias":"e2e-tenant","email":"admin@e2e.test","password":"wrong"}' -H 'Origin: http://localhost:4200'
HTTP 401 Unauthorized
content-type: application/json
access-control-allow-origin: http://localhost:4200
access-control-allow-headers: content-type,authorization,x-correlation-id
access-control-allow-methods: POST,OPTIONS
access-control-expose-headers: x-correlation-id
x-correlation-id: <uuid>
cache-control: no-store
{"error":{"code":"INVALID_CREDENTIALS","message":"Invalid credentials"}}
## POST /auth/token suspended tenant (403)
$ curl -X POST $ISS/auth/token -d '{"tenant_alias":"e2e-suspended","email":"admin@suspended.e2e.test","password":"<masked>"}'
HTTP 403 Forbidden
content-type: application/json
access-control-allow-origin: http://localhost:4200
access-control-allow-headers: content-type,authorization,x-correlation-id
access-control-allow-methods: POST,OPTIONS
access-control-expose-headers: x-correlation-id
x-correlation-id: <uuid>
cache-control: no-store
{"error":{"code":"TENANT_SUSPENDED","message":"The tenant is suspended"}}
## POST /auth/refresh (200, rotated)
$ curl -X POST $ISS/auth/refresh -d '{"refresh_token":"<masked>"}'
HTTP 200 OK
content-type: application/json
access-control-allow-origin: http://localhost:4200
access-control-allow-headers: content-type,authorization,x-correlation-id
access-control-allow-methods: POST,OPTIONS
access-control-expose-headers: x-correlation-id
x-correlation-id: <uuid>
cache-control: no-store
{"access_token":"<masked>","token_type":"Bearer","expires_in":900,"refresh_token":"<masked>"}
## POST /auth/refresh with the used token (401)
$ curl -X POST $ISS/auth/refresh -d '{"refresh_token":"<masked>"}'
HTTP 401 Unauthorized
content-type: application/json
access-control-allow-origin: http://localhost:4200
access-control-allow-headers: content-type,authorization,x-correlation-id
access-control-allow-methods: POST,OPTIONS
access-control-expose-headers: x-correlation-id
x-correlation-id: <uuid>
cache-control: no-store
{"error":{"code":"INVALID_REFRESH_TOKEN","message":"Invalid refresh token"}}
### 13.2 store routes

## POST /v1/stores (201)
$ curl -X POST $API/v1/stores -H 'Authorization: Bearer <token>' -d '{"code":"c01","name":"Centro"}' -H 'Origin: http://localhost:4200'
HTTP 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
access-control-allow-origin: http://localhost:4200
access-control-expose-headers: etag,x-correlation-id
vary: origin
{"data":{"store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"C01","name":"Centro","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T17:56:54.333Z","updated_at":"2026-12-03T17:56:54.333Z","closed_at":null},"message":"Store created"}
## POST /v1/stores second store (201)
$ curl -X POST $API/v1/stores -H 'Authorization: Bearer <token>' -d '{"code":"C02","name":"Norte"}'
HTTP 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"store_id":"f216d5ec-249b-4a51-8d51-a28b595cb2b8","code":"C02","name":"Norte","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T17:56:54.604Z","updated_at":"2026-12-03T17:56:54.604Z","closed_at":null},"message":"Store created"}
## POST /v1/stores duplicate code (409 STORE_CODE_CONFLICT)
$ curl -X POST $API/v1/stores -H 'Authorization: Bearer <token>' -d '{"code":"C01","name":"Otra"}'
HTTP 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"A store with this code already exists","code":"STORE_CODE_CONFLICT"}
## POST /v1/stores unknown field (422 UNKNOWN_FIELD)
$ curl -X POST $API/v1/stores -H 'Authorization: Bearer <token>' -d '{"code":"C03","name":"X","tenant_id":"x"}'
HTTP 422 Unprocessable Entity
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"Fields not accepted: tenant_id","code":"UNKNOWN_FIELD"}
## POST /v1/stores invalid code (422 VALIDATION_FAILED)
$ curl -X POST $API/v1/stores -H 'Authorization: Bearer <token>' -d '{"code":"bad code","name":"X"}'
HTTP 422 Unprocessable Entity
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"Invalid value for: code (1 to 20 letters, digits or hyphens)","code":"VALIDATION_FAILED"}
## POST /v1/stores read-only user (403 FORBIDDEN)
$ curl -X POST $API/v1/stores -H 'Authorization: Bearer <token>' -d '{"code":"C09","name":"X"}'
HTTP 403 Forbidden
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}
## POST /v1/stores no token (401)
$ curl -X POST $API/v1/stores -d '{"code":"C09","name":"X"}'
HTTP 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"A valid credential is required","code":"UNAUTHENTICATED"}
## GET /v1/stores?status=active&limit=1
$ curl -X GET $API/v1/stores?status=active&limit=1 -H 'Authorization: Bearer <token>'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"items":[{"store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"C01","name":"Centro","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T17:56:54.333Z","updated_at":"2026-12-03T17:56:54.333Z","closed_at":null}],"next_cursor":"C01"},"message":"OK"}
## GET /v1/stores/{id}
$ curl -X GET $API/v1/stores/3c84891c-73b3-4445-9348-0783143c662c -H 'Authorization: Bearer <token>'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"C01","name":"Centro","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T17:56:54.333Z","updated_at":"2026-12-03T17:56:54.333Z","closed_at":null},"message":"OK"}
## GET /v1/stores/{unknown} (404 STORE_NOT_FOUND)
$ curl -X GET $API/v1/stores/00000000-0000-4000-8000-000000000000 -H 'Authorization: Bearer <token>'
HTTP 404 Not Found
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"The store was not found","code":"STORE_NOT_FOUND"}
## PATCH /v1/stores/{id} (200)
$ curl -X PATCH $API/v1/stores/3c84891c-73b3-4445-9348-0783143c662c -H 'Authorization: Bearer <token>' -d '{"name":"Centro renombrado","expected_version":1}'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"C01","name":"Centro renombrado","country_code":"CL","status":"active","version":2,"created_at":"2026-12-03T17:56:54.333Z","updated_at":"2026-12-03T17:56:56.328Z","closed_at":null},"message":"Store updated"}
## PATCH /v1/stores/{id} stale version (409 VERSION_CONFLICT)
$ curl -X PATCH $API/v1/stores/3c84891c-73b3-4445-9348-0783143c662c -H 'Authorization: Bearer <token>' -d '{"name":"Otra vez","expected_version":1}'
HTTP 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"The store was changed by someone else: reload it and try again","code":"VERSION_CONFLICT"}
### 13.3 terminal routes

## POST /v1/stores/{id}/terminals (201, pin once)
$ curl -X POST $API/v1/stores/3c84891c-73b3-4445-9348-0783143c662c/terminals -H 'Authorization: Bearer <token>' -d '{"code":"t-01","name":"Caja 1"}'
HTTP 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"terminal_id":"5707fc73-c1f9-439c-bc3c-5aede12e383f","store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"T-01","name":"Caja 1","status":"pending_enrolment","version":1,"has_valid_pin":true,"pin_expires_at":"2026-12-06T17:56:56.750Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T17:56:56.750Z","updated_at":"2026-12-03T17:56:56.750Z","pin":"<masked, 10 digits>"},"message":"Terminal created"}(check) the create answer carries a 10-digit pin: 1

## POST /v1/stores/{id}/terminals second terminal
$ curl -X POST $API/v1/stores/3c84891c-73b3-4445-9348-0783143c662c/terminals -H 'Authorization: Bearer <token>' -d '{"code":"T-02","name":"Caja 2"}'
HTTP 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"terminal_id":"a0f77ddf-bf06-455a-b3ae-8088c43fe2f7","store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"T-02","name":"Caja 2","status":"pending_enrolment","version":1,"has_valid_pin":true,"pin_expires_at":"2026-12-06T17:56:57.096Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T17:56:57.096Z","updated_at":"2026-12-03T17:56:57.096Z","pin":"<masked, 10 digits>"},"message":"Terminal created"}
## GET /v1/stores/{id}/terminals (no pin in a read)
$ curl -X GET $API/v1/stores/3c84891c-73b3-4445-9348-0783143c662c/terminals?limit=50 -H 'Authorization: Bearer <token>'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"items":[{"terminal_id":"5707fc73-c1f9-439c-bc3c-5aede12e383f","store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"T-01","name":"Caja 1","status":"pending_enrolment","version":1,"has_valid_pin":true,"pin_expires_at":"2026-12-06T17:56:56.750Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T17:56:56.750Z","updated_at":"2026-12-03T17:56:56.750Z"},{"terminal_id":"a0f77ddf-bf06-455a-b3ae-8088c43fe2f7","store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"T-02","name":"Caja 2","status":"pending_enrolment","version":1,"has_valid_pin":true,"pin_expires_at":"2026-12-06T17:56:57.096Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T17:56:57.096Z","updated_at":"2026-12-03T17:56:57.096Z"}],"next_cursor":null},"message":"OK"}(check) a read carries no 'pin' member: 0 matches

## GET /v1/terminals/{id} (no pin)
$ curl -X GET $API/v1/terminals/5707fc73-c1f9-439c-bc3c-5aede12e383f -H 'Authorization: Bearer <token>'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"terminal_id":"5707fc73-c1f9-439c-bc3c-5aede12e383f","store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"T-01","name":"Caja 1","status":"pending_enrolment","version":1,"has_valid_pin":true,"pin_expires_at":"2026-12-06T17:56:56.750Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T17:56:56.750Z","updated_at":"2026-12-03T17:56:56.750Z"},"message":"OK"}(check) a read carries no 'pin' member: 0 matches

## PATCH /v1/terminals/{id}
$ curl -X PATCH $API/v1/terminals/5707fc73-c1f9-439c-bc3c-5aede12e383f -H 'Authorization: Bearer <token>' -d '{"name":"Caja uno","expected_version":1}'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"terminal_id":"5707fc73-c1f9-439c-bc3c-5aede12e383f","store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"T-01","name":"Caja uno","status":"pending_enrolment","version":2,"has_valid_pin":true,"pin_expires_at":"2026-12-06T17:56:56.750Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T17:56:56.750Z","updated_at":"2026-12-03T17:56:58.025Z"},"message":"Terminal updated"}
## POST /v1/terminals/{id}/pin/reissue (200, new pin once)
$ curl -X POST $API/v1/terminals/5707fc73-c1f9-439c-bc3c-5aede12e383f/pin/reissue -H 'Authorization: Bearer <token>' -d '{}'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"terminal_id":"5707fc73-c1f9-439c-bc3c-5aede12e383f","store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"T-01","name":"Caja uno","status":"pending_enrolment","version":2,"has_valid_pin":true,"pin_expires_at":"2026-12-06T17:56:58.531Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T17:56:56.750Z","updated_at":"2026-12-03T17:56:58.531Z","pin":"<masked, 10 digits>"},"message":"PIN reissued"}
## POST /v1/terminals/{id}/retire (200)
$ curl -X POST $API/v1/terminals/5707fc73-c1f9-439c-bc3c-5aede12e383f/retire -H 'Authorization: Bearer <token>' -d '{}'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"terminal_id":"5707fc73-c1f9-439c-bc3c-5aede12e383f","store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"T-01","name":"Caja uno","status":"retired","version":3,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":null,"retired_at":"2026-12-03T17:56:58.856Z","created_at":"2026-12-03T17:56:56.750Z","updated_at":"2026-12-03T17:56:58.856Z"},"message":"Terminal retired"}
## POST /v1/terminals/{id}/retire again (409 TERMINAL_RETIRED)
$ curl -X POST $API/v1/terminals/5707fc73-c1f9-439c-bc3c-5aede12e383f/retire -H 'Authorization: Bearer <token>' -d '{}'
HTTP 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"The terminal is already retired","code":"TERMINAL_RETIRED"}
## POST /v1/terminals/{id}/pin/reissue on a retired terminal (409 TERMINAL_RETIRED)
$ curl -X POST $API/v1/terminals/5707fc73-c1f9-439c-bc3c-5aede12e383f/pin/reissue -H 'Authorization: Bearer <token>' -d '{}'
HTTP 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"The terminal is retired: its PIN cannot be reissued","code":"TERMINAL_RETIRED"}
## POST /v1/stores/{id}/close (200)
$ curl -X POST $API/v1/stores/f216d5ec-249b-4a51-8d51-a28b595cb2b8/close -H 'Authorization: Bearer <token>' -d '{}'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"store_id":"f216d5ec-249b-4a51-8d51-a28b595cb2b8","code":"C02","name":"Norte","country_code":"CL","status":"closed","version":2,"created_at":"2026-12-03T17:56:54.604Z","updated_at":"2026-12-03T17:56:59.482Z","closed_at":"2026-12-03T17:56:59.482Z"},"message":"Store closed"}
## POST /v1/stores/{id}/terminals on a closed store (409 STORE_CLOSED)
$ curl -X POST $API/v1/stores/f216d5ec-249b-4a51-8d51-a28b595cb2b8/terminals -H 'Authorization: Bearer <token>' -d '{"code":"T-01","name":"X"}'
HTTP 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"The store is closed: terminals cannot be created in it","code":"STORE_CLOSED"}
### 13.4 CORS preflight from http://localhost:4200
## OPTIONS /v1/stores (request method GET)
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4200
access-control-allow-methods: GET,POST,PATCH,PUT
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
## OPTIONS /v1/stores (request method POST)
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4200
access-control-allow-methods: GET,POST,PATCH,PUT
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
## OPTIONS /v1/stores/3c84891c-73b3-4445-9348-0783143c662c (request method PATCH)
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4200
access-control-allow-methods: GET,POST,PATCH,PUT
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
## OPTIONS /v1/fleet/settings (request method PUT)
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4200
access-control-allow-methods: GET,POST,PATCH,PUT
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
## OPTIONS $ISS/auth/token (fake issuer)
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4200
access-control-allow-headers: content-type,authorization,x-correlation-id
access-control-allow-methods: POST,OPTIONS
access-control-expose-headers: x-correlation-id
## OPTIONS from another origin (expect no allow-origin)
HTTP/1.1 204 No Content
0

### 13.5 fleet routes

## GET /v1/fleet/stores
$ curl -X GET $API/v1/fleet/stores?limit=100 -H 'Authorization: Bearer <token>'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"items":[{"store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"C01","name":"Centro renombrado","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":1,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false},{"store_id":"f216d5ec-249b-4a51-8d51-a28b595cb2b8","code":"C02","name":"Norte","closed":true,"status":"grey","reasons":[],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":0,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false}],"next_cursor":null,"as_of":"2026-12-03T17:57:00.437Z","head_stale":false,"head_age_seconds":null},"message":"OK"}
## GET /v1/fleet/stores/{id}
$ curl -X GET $API/v1/fleet/stores/3c84891c-73b3-4445-9348-0783143c662c -H 'Authorization: Bearer <token>'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"store_id":"3c84891c-73b3-4445-9348-0783143c662c","code":"C01","name":"Centro renombrado","closed":false,"status":"grey","reasons":[{"code":"NO_NODES","text_key":"fleet.reason.no_nodes"}],"notes":[],"counts":{"expected":0,"online":0,"offline":0},"pending_terminals":1,"worst_signing_level":null,"max_seq_behind":0,"last_seen_at":null,"head_stale":false,"as_of":"2026-12-03T17:57:00.605Z","head_age_seconds":null,"branch_servers":[],"terminals":[{"node_id":"a0f77ddf-bf06-455a-b3ae-8088c43fe2f7","node_type":"terminal","terminal_id":"a0f77ddf-bf06-455a-b3ae-8088c43fe2f7","code":"T-02","name":"Caja 2","registry_status":"pending_enrolment","liveness":"never_seen","last_seen_at":null,"last_seen_age_seconds":null,"connectivity_state":null,"signing_level":null,"feed_cursor_seq":null,"seq_behind":null,"behind":false,"queue_depth":null,"queue_oldest_age_seconds":null,"package_version":null,"c

## GET /v1/fleet/stores/{id}/nodes/{nodeId}/history?window=1h
$ curl -X GET $API/v1/fleet/stores/3c84891c-73b3-4445-9348-0783143c662c/nodes/a0f77ddf-bf06-455a-b3ae-8088c43fe2f7/history?window=1h -H 'Authorization: Bearer <token>'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"node_id":"a0f77ddf-bf06-455a-b3ae-8088c43fe2f7","window_seconds":3600,"transitions":[],"open_offline_since":null,"flap_count":0,"as_of":"2026-12-03T17:57:00.910Z"},"message":"OK"}
## GET /v1/fleet/settings
$ curl -X GET $API/v1/fleet/settings -H 'Authorization: Bearer <token>'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"defaults":{"heartbeat_interval_seconds":10,"offline_after_seconds":30,"online_after_consecutive":2,"behind_grace_seconds":30,"queue_age_amber_seconds":300,"clock_offset_amber_ms":60000},"overrides":{"heartbeat_interval_seconds":null,"offline_after_seconds":null,"online_after_consecutive":null,"behind_grace_seconds":null,"queue_age_amber_seconds":null,"clock_offset_amber_ms":null},"effective":{"heartbeat_interval_seconds":10,"offline_after_seconds":30,"online_after_consecutive":2,"behind_grace_seconds":30,"queue_age_amber_seconds":300,"clock_offset_amber_ms":60000}},"message":"OK"}
## PUT /v1/fleet/settings (200)
$ curl -X PUT $API/v1/fleet/settings -H 'Authorization: Bearer <token>' -d '{"offline_after_seconds":60}' -H 'Origin: http://localhost:4200'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
access-control-allow-origin: http://localhost:4200
access-control-expose-headers: etag,x-correlation-id
vary: origin
{"data":{"defaults":{"heartbeat_interval_seconds":10,"offline_after_seconds":30,"online_after_consecutive":2,"behind_grace_seconds":30,"queue_age_amber_seconds":300,"clock_offset_amber_ms":60000},"overrides":{"heartbeat_interval_seconds":null,"offline_after_seconds":60,"online_after_consecutive":null,"behind_grace_seconds":null,"queue_age_amber_seconds":null,"clock_offset_amber_ms":null},"effective":{"heartbeat_interval_seconds":10,"offline_after_seconds":60,"online_after_consecutive":2,"behind_grace_seconds":30,"queue_age_amber_seconds":300,"clock_offset_amber_ms":60000}},"message":"Settings saved"}
## PUT /v1/fleet/settings N 15 with interval 10 (422 VALIDATION_FAILED)
$ curl -X PUT $API/v1/fleet/settings -H 'Authorization: Bearer <token>' -d '{"offline_after_seconds":15}'
HTTP 422 Unprocessable Entity
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"Invalid settings: offlineAfterSeconds must be at least 2 times heartbeatIntervalSeconds","code":"VALIDATION_FAILED"}
## PUT /v1/fleet/settings unknown field (422 UNKNOWN_FIELD)
$ curl -X PUT $API/v1/fleet/settings -H 'Authorization: Bearer <token>' -d '{"tenant_id":"x"}'
HTTP 422 Unprocessable Entity
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"Fields not accepted: tenant_id","code":"UNKNOWN_FIELD"}
## PUT /v1/fleet/settings read-only user (403)
$ curl -X PUT $API/v1/fleet/settings -H 'Authorization: Bearer <token>' -d '{"offline_after_seconds":60}'
HTTP 403 Forbidden
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}
## PUT /v1/fleet/settings restore defaults (200)
$ curl -X PUT $API/v1/fleet/settings -H 'Authorization: Bearer <token>' -d '{}'
HTTP 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"data":{"defaults":{"heartbeat_interval_seconds":10,"offline_after_seconds":30,"online_after_consecutive":2,"behind_grace_seconds":30,"queue_age_amber_seconds":300,"clock_offset_amber_ms":60000},"overrides":{"heartbeat_interval_seconds":null,"offline_after_seconds":null,"online_after_consecutive":null,"behind_grace_seconds":null,"queue_age_amber_seconds":null,"clock_offset_amber_ms":null},"effective":{"heartbeat_interval_seconds":10,"offline_after_seconds":30,"online_after_consecutive":2,"behind_grace_seconds":30,"queue_age_amber_seconds":300,"clock_offset_amber_ms":60000}},"message":"Settings saved"}
## GET /v1/fleet/stores/{unknown} (404)
$ curl -X GET $API/v1/fleet/stores/00000000-0000-4000-8000-000000000000 -H 'Authorization: Bearer <token>'
HTTP 404 Not Found
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>
{"message":"The store was not found","code":"STORE_NOT_FOUND"}
### 13.6 / 13.7 summary checks
x-correlation-id is returned on every answer above (shown as <uuid>); error bodies: { message, code } here, { error: { code, message } } on the identity routes.
done
```
