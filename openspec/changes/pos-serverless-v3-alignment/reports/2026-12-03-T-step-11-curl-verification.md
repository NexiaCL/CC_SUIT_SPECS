# Step 11 Report - Manual Endpoint Testing (curl and invoke local), CC_SUIT_TENANT_ADMIN

- Date: 2026-12-03
- Change: pos-serverless-v3-alignment (group T, tasks T11.1 to T11.7, T12.1)
- Agent: cc-tenant-admin-agent (factory job 019-serverless-v3-tenant-admin)
- Worktree: `.factory-worktrees/019-serverless-v3-tenant-admin/CC_SUIT_TENANT_ADMIN`, branch `factory/019-serverless-v3-tenant-admin`

## Setup (T11.1)

- Database: Compose project `job019-tadmin`, PostgreSQL 16 on 55434 and PgBouncer on 56434 (`npm run db:up && npm run db:migrate`), empty at the start.
- `.env` copied from `.env.example` (development placeholders; `ADAPTERS=local`), removed at the end.
- Tenant: one K1 `tenant-activated` event (fixture of `test-support/fixtures/k1`, new tenant and event ids) applied with `npm run k1:consume` (`handled 1 of 1 record(s)`).
- Token: `npm run dev:token -- --tenant <tenant> --roles tenant_admin` (not printed here).
- Harness: `npm run dev`, which builds an API Gateway event from each request and calls the exported `handler`:

```

> cc-suit-tenant-admin@0.1.0 dev
> npm run build --silent && node dist/scripts/dev-server.js

cc-suit-tenant-admin dev harness listening on http://127.0.0.1:3200
{"level":"WARN","event":"k9.heartbeat_rejected","code":"UNAUTHENTICATED"}
```

- For `serverless invoke local` the key set is served by a throw-away static server on 127.0.0.1:3191 (`.local/jwks.json` copied under `.well-known/`) and `KEYSET_URL` points at it
  (`params.local.keysetUrl` reads `${env:KEYSET_URL, ...}`). Clean AWS environment for every invoke:
  `env -u AWS_ACCESS_KEY_ID -u AWS_SECRET_ACCESS_KEY -u AWS_SESSION_TOKEN -u AWS_PROFILE AWS_SHARED_CREDENTIALS_FILE=/dev/null AWS_CONFIG_FILE=/dev/null SLS_TELEMETRY_DISABLED=1`.
- Tenant id used below: `0f8acbfc-1d40-4c22-84e9-a02ea8ce024d`. Dev PIN and device credential values are masked (`<PIN>`, `<redacted>`); they were development placeholders.

## T11.2 `docs/api.md` examples through the harness (transcript, headers `date`, `connection`, `keep-alive`, `transfer-encoding`, `content-length` filtered)

```

$ curl -s -i -X POST http://127.0.0.1:3200/v1/stores -d '{"code":"S01","name":"Centro"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
x-correlation-id: f00c0a08-2f95-4b8e-9235-e35c71fa2ab7

{"data":{"store_id":"7ceb9bdf-9856-4c82-97c7-f01573074912","code":"S01","name":"Centro","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T16:18:49.719Z","updated_at":"2026-12-03T16:18:49.719Z","closed_at":null},"message":"Store created"}

$ (the same code again)
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
x-correlation-id: 7f5c23c0-c06c-4183-b8ee-68b3603d6421

{"message":"A store with this code already exists","code":"STORE_CODE_CONFLICT"}

$ curl -s -i -X PATCH http://127.0.0.1:3200/v1/stores/7ceb9bdf-9856-4c82-97c7-f01573074912 -d '{"name":"Centro Norte","expected_version":1}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
x-correlation-id: 03a1c6aa-bc1f-4654-bcd6-67ecdbe4d7c8

{"data":{"store_id":"7ceb9bdf-9856-4c82-97c7-f01573074912","code":"S01","name":"Centro Norte","country_code":"CL","status":"active","version":2,"created_at":"2026-12-03T16:18:49.719Z","updated_at":"2026-12-03T16:18:49.855Z","closed_at":null},"message":"Store updated"}

$ (PATCH with the stale version 1 again)
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
x-correlation-id: 7372bbe7-7091-4989-b91f-37ab35bb687b

{"message":"The store was changed by someone else: reload it and try again","code":"VERSION_CONFLICT"}

$ curl -s -i -X POST http://127.0.0.1:3200/v1/stores/7ceb9bdf-9856-4c82-97c7-f01573074912/terminals -d '{"code":"C01","name":"Lane 1"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
x-correlation-id: 3fd4d225-aeb5-41e7-aef7-f3f3aff68308

{"data":{"terminal_id":"675397ad-5595-47f1-8778-1ac9b37f3480","store_id":"7ceb9bdf-9856-4c82-97c7-f01573074912","code":"C01","name":"Lane 1","status":"pending_enrolment","version":1,"has_valid_pin":true,"pin_expires_at":"2026-12-06T16:18:49.932Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T16:18:49.932Z","updated_at":"2026-12-03T16:18:49.932Z","pin":"<PIN>"},"message":"Terminal created"}

$ curl -s -i -X POST http://127.0.0.1:3200/device/v1/enrolments -d '{"pin":"<PIN>","device_public_key":"dev-device-key"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
x-correlation-id: 2f653123-1c78-49ff-af28-d473a42f5b1b

{"data":{"terminal_id":"675397ad-5595-47f1-8778-1ac9b37f3480","tenant_id":"0f8acbfc-1d40-4c22-84e9-a02ea8ce024d","store_id":"7ceb9bdf-9856-4c82-97c7-f01573074912","device_credential":"dev-credential.<redacted>","device_credential_expires_at":"2027-01-02T16:18:50.056Z"},"message":"Terminal enrolled"}

$ (the same PIN again)
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
x-correlation-id: a68c6938-6dd5-4075-a6ec-ac76e79adc77

{"message":"The enrolment was refused","code":"ENROLMENT_REJECTED"}

$ (attempts 3 to 12 within a minute, wrong PINs; status of each)
attempt  3: HTTP/1.1 401 Unauthorized 
attempt  4: HTTP/1.1 401 Unauthorized 
attempt  5: HTTP/1.1 401 Unauthorized 
attempt  6: HTTP/1.1 401 Unauthorized 
attempt  7: HTTP/1.1 429 Too Many Requests retry-after: 900 
attempt  8: HTTP/1.1 429 Too Many Requests retry-after: 900 
attempt  9: HTTP/1.1 429 Too Many Requests retry-after: 900 
attempt 10: HTTP/1.1 429 Too Many Requests retry-after: 900 
attempt 11: HTTP/1.1 429 Too Many Requests retry-after: 900 
attempt 12: HTTP/1.1 429 Too Many Requests retry-after: 900 

$ curl -s -i -H 'X-Service-Key: $KEY' http://127.0.0.1:3200/k3/tenants/0f8acbfc-1d40-4c22-84e9-a02ea8ce024d/stores
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
x-correlation-id: b759713a-2fe6-44f0-9325-c412529d6887

{"data":{"tenant_id":"0f8acbfc-1d40-4c22-84e9-a02ea8ce024d","last_event_seq":2,"stores":[{"store_id":"7ceb9bdf-9856-4c82-97c7-f01573074912","code":"S01","name":"Centro Norte","country_code":"CL","status":"active","version":2,"created_at":"2026-12-03T16:18:49.719Z","updated_at":"2026-12-03T16:18:49.855Z","closed_at":null}]},"message":"OK"}
```

Result: store 201; same code 409 `STORE_CODE_CONFLICT`; `PATCH` 200 then with the stale version 409 `VERSION_CONFLICT`; terminal 201 with the PIN
shown once in the body and `cache-control: no-store`; enrolment 201, same PIN again 401 `ENROLMENT_REJECTED`; `/k3/tenants/{id}/stores` with `X-Service-Key` 200.

In the first run the wrong-PIN attempts hit the **lockout** (M4: 5 failures in 10 minutes lock the source for 15 minutes, `retry-after: 900`) before the
10 per minute source limit. To show the rate limit itself (M3) the rows of this source were deleted and a second harness instance on port 3201 was started with
`ENROL_LOCKOUT_FAILURES=100` (same code, same database):

```

$ (instance 2 on port 3201 with ENROL_LOCKOUT_FAILURES=100 so that only the per-source rate limit of 10 per minute applies; 11 wrong-PIN attempts in a minute)
attempt  1: HTTP/1.1 401 Unauthorized cache-control: no-store 
attempt  2: HTTP/1.1 401 Unauthorized cache-control: no-store 
attempt  3: HTTP/1.1 401 Unauthorized cache-control: no-store 
attempt  4: HTTP/1.1 401 Unauthorized cache-control: no-store 
attempt  5: HTTP/1.1 401 Unauthorized cache-control: no-store 
attempt  6: HTTP/1.1 401 Unauthorized cache-control: no-store 
attempt  7: HTTP/1.1 401 Unauthorized cache-control: no-store 
attempt  8: HTTP/1.1 401 Unauthorized cache-control: no-store 
attempt  9: HTTP/1.1 401 Unauthorized cache-control: no-store 
attempt 10: HTTP/1.1 401 Unauthorized cache-control: no-store 
attempt 11: HTTP/1.1 429 Too Many Requests cache-control: no-store retry-after: 60
```

The 11th attempt in a minute is 429 with `retry-after: 60`. The second instance was stopped afterwards.

Fleet and K9 routes through the same handler:

```
$ curl -s -i -H 'Authorization: Bearer $TA' http://127.0.0.1:3200/v1/fleet/stores
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
x-correlation-id: 0a1a2ba7-1dee-4cbc-8007-3fd0adb83088

{"data":{"items":[{"store_id":"7ceb9bdf-9856-4c82-97c7-f01573074912","code":"S01","name":"Centro Norte","closed":false,"status":"red","reasons":[{"code":"STORE_DARK","text_key":"fleet.reason.store_dark"}],"notes":[{"code":"HEAD_UNKNOWN","text_key":"fleet.note.head_unknown"}],"counts":{"expected":1,"

$ curl -s -i -X POST http://127.0.0.1:3200/k9/v1/heartbeats -d '{ not json'   (raw body route, no token)
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
x-correlation-id: c9d79ea5-1c82-498c-9ca3-f2c8c6f5725e

{"type":"heartbeat-rejected","schemaVersion":1,"messageId":null,"code":"UNAUTHENTICATED"}
```

## T11.3 Relay and cleanup: CLI against the scheduled handlers

```
$ pending K3 events before
2|2
$ npm run relay:once
relay: published 4 event(s)
$ lines in K3_EVENTS_FILE
       4
$ (create store S02 to get one new pending event)
201
$ npx serverless invoke local -f k3Relay --stage local


relay: published 1 event(s)
{
    "published": 1
}

$ lines in K3_EVENTS_FILE
       5
$ pending after
0|0
```

Counts agree: the CLI published the 4 pending events (2 store, 2 terminal), the `k3Relay` handler published the 1 new event, and both left 0 pending.

```
$ rows before
10|0|2
UPDATE 2
$ (2 attempts aged 8 days, the rest new)
$ npm run enrolment:cleanup
enrolment:cleanup: deleted 2 attempt(s) and 0 lockout(s) older than 7 day(s)
UPDATE 8
UPDATE 0
$ (all remaining rows aged 8 days)
$ npx serverless invoke local -f enrolmentCleanup --stage local


enrolment:cleanup: deleted 8 attempt(s) and 0 lockout(s) older than 7 day(s)
{
    "attempts": 8,
    "lockouts": 0
}

$ rows after
0|0|2
```

Counts agree: CLI deleted the 2 aged attempts, `enrolmentCleanup` deleted the 8 aged ones, and `terminal_audit` stayed at 2 rows (the audit is out of reach of the enrolment role).

## T11.4 `serverless invoke local -f api` with the sample events and the harness

The samples hold the placeholder `Bearer REPLACE_WITH_NPM_RUN_DEV_TOKEN_OUTPUT`; the run used temp copies with the dev token in `headers.authorization`
(the committed samples are loaded and mapped by the adapter test).

```
$ npx serverless invoke local -f api --stage local --path events/get-stores.json   (token placed in a temp copy of the sample)


{
    "statusCode": 200,
    "headers": {
        "content-type": "application/json; charset=utf-8",
        "cache-control": "no-store",
        "x-content-type-options": "nosniff",
        "x-correlation-id": "sample-get-stores"
    },
    "body": "{\"data\":{\"items\":[{\"store_id\":\"7ceb9bdf-9856-4c82-97c7-f01573074912\",\"code\":\"S01\",\"name\":\"Centro Norte\",\"country_code\":\"CL\",\"status\":\"active\",\"version\":2,\"created_at\":\"2026-12-03T16:18:49.719Z\",\"updated_at\":\"2026-12-03T16:18:49.855Z\",\"closed_at\":null},{\"store_id\":\"dd7d68e7-8e1a-483a-ad5e-350880a2d759\",\"code\":\"S02\",\"name\":\"Sur\",\"country_code\":\"CL\",\"status\":\"active\",\"version\":1,\"created_at\":\"2026-12-03T16:19:22.899Z\",\"updated_at\":\"2026-12-03T16:19:22.899Z\",\"closed_at\":null}],\"next_cursor\":null},\"message\":\"OK\"}"
}


$ curl -s -i -H 'Authorization: Bearer $TA' 'http://127.0.0.1:3200/v1/stores?limit=2'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
x-correlation-id: 5041db3e-96a8-429c-b068-73a06e34d98e

{"data":{"items":[{"store_id":"7ceb9bdf-9856-4c82-97c7-f01573074912","code":"S01","name":"Centro Norte","country_code":"CL","status":"active","version":2,"created_at":"2026-12-03T16:18:49.719Z","updated_at":"2026-12-03T16:18:49.855Z","closed_at":null},{"store_id":"dd7d68e7-8e1a-483a-ad5e-350880a2d759","code":"S02","name":"Sur","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T16:19:22.899Z","updated_at":"2026-12-03T16:19:22.899Z","closed_at":null}],"next_cursor":null},"message":"OK"}

$ npx serverless invoke local -f api --stage local --path events/post-store.json   (code S01 exists)


{
    "statusCode": 409,
    "headers": {
        "content-type": "application/json; charset=utf-8",
        "cache-control": "no-store",
        "x-content-type-options": "nosniff",
        "x-correlation-id": "sample-post-store"
    },
    "body": "{\"message\":\"A store with this code already exists\",\"code\":\"STORE_CODE_CONFLICT\"}"
}


$ curl -s -i ... -X POST /v1/stores -d '{"code":"S01","name":"Centro"}'
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
x-correlation-id: ffab9275-5065-42c6-b3d7-15b41f822b7a

{"message":"A store with this code already exists","code":"STORE_CODE_CONFLICT"}

$ npx serverless invoke local -f api --stage local --path events/post-store.json   (body with code S03: created)


{
    "statusCode": 201,
    "headers": {
        "content-type": "application/json; charset=utf-8",
        "cache-control": "no-store",
        "x-content-type-options": "nosniff",
        "x-correlation-id": "sample-post-store"
    },
    "body": "{\"data\":{\"store_id\":\"20752f7d-dd53-43dc-aac2-bc86af174fec\",\"code\":\"S03\",\"name\":\"Poniente\",\"country_code\":\"CL\",\"status\":\"active\",\"version\":1,\"created_at\":\"2026-12-03T16:22:10.579Z\",\"updated_at\":\"2026-12-03T16:22:10.579Z\",\"closed_at\":null},\"message\":\"Store created\"}"
}


$ npx serverless invoke local -f api --stage local --path events/options-preflight.json


{
    "statusCode": 405,
    "headers": {
        "content-type": "application/json; charset=utf-8",
        "cache-control": "no-store",
        "x-content-type-options": "nosniff",
        "x-correlation-id": "25660706-5cc4-4117-b4e1-45ebf6076b2c"
    },
    "body": "{\"message\":\"Method not allowed\",\"code\":\"METHOD_NOT_ALLOWED\"}"
}


$ curl -s -i -X OPTIONS -H 'Origin: http://localhost:4200' -H 'Access-Control-Request-Method: POST' http://127.0.0.1:3200/v1/stores
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4200
access-control-allow-methods: GET,POST,PATCH,PUT
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
vary: origin
```

`GET` with query and `POST` with JSON give the same status and body through `invoke local` and through curl (the correlation id differs only because the
sample sets `x-correlation-id`). The `POST` of the sample (code `S01` already exists) gives 409 on both paths, and a body with a new code gives 201 through the handler.

**Difference recorded, by design:** the `OPTIONS` preflight is answered by the harness (204 with the CORS headers of `src/http/cors.ts`) and by API Gateway
on AWS, never by the Lambda. `invoke local` calls the Lambda handler, which has no `OPTIONS` route and answers 405 `METHOD_NOT_ALLOWED`. So for this one
sample the result object does not equal the curl answer. The parity of the CORS values is covered by the config test (`serverless.yml` equals `LOCAL_CORS`),
the CloudFormation template (`CorsConfiguration` equals the constant) and `src/http/harness-parity.test.ts`.

## T11.5 One error case per class, both paths

```
=== 401
curl (harness):   status=401 body={"message":"A valid credential is required","code":"UNAUTHENTICATED"}
invoke local:     status=401 body={"message":"A valid credential is required","code":"UNAUTHENTICATED"}
IDENTICAL
=== 404
curl (harness):   status=404 body={"message":"Unknown route","code":"NOT_FOUND"}
invoke local:     status=404 body={"message":"Unknown route","code":"NOT_FOUND"}
IDENTICAL
=== 405
curl (harness):   status=405 body={"message":"Method not allowed","code":"METHOD_NOT_ALLOWED"}
invoke local:     status=405 body={"message":"Method not allowed","code":"METHOD_NOT_ALLOWED"}
IDENTICAL
=== 413
curl (harness):   status=413 body={"message":"The request body is not acceptable","code":"PAYLOAD_TOO_LARGE"}
invoke local:     status=413 body={"message":"The request body is not acceptable","code":"PAYLOAD_TOO_LARGE"}
IDENTICAL
=== 422
curl (harness):   status=422 body={"message":"Fields not accepted: tenant_id","code":"UNKNOWN_FIELD"}
invoke local:     status=422 body={"message":"Fields not accepted: tenant_id","code":"UNKNOWN_FIELD"}
IDENTICAL
```

All five answers (401, 404, 405, 413, 422) are identical on the harness and on `invoke local`.

## T11.6 Restore

Harness and the static key set server stopped (ports 3200, 3191, 3201 free). `npm run db:reset` re-created the database; the row counts of every table,
the `databasechangelog` count (21) and the four `tadmin_*` roles equal the baseline of the unit-test step (all tables empty). `.env` and `.local/` removed.

## T12.1 E2E with Playwright MCP

N/A. This change builds no user interface in this repo (the Angular console is `pos-tenant-admin-console-web`).

## Outcome

- Step 11 status: PASS
- Blocking issues: none. Open point: preflight through `invoke local` differs from the harness (see T11.4), a consequence of the spec scenario that makes the harness, not the handler, answer `OPTIONS`.
