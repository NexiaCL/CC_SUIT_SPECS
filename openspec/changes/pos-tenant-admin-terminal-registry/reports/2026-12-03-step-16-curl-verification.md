# Step 16 Report - Manual Endpoint Testing with curl

- Date: 2026-12-03
- Change: pos-tenant-admin-terminal-registry
- Agent: cc-tenant-admin-agent (factory job 009-pos-tenant-admin-terminal-registry)
- Repository: `CC_SUIT_TENANT_ADMIN` worktree `.factory-worktrees/009-pos-tenant-admin-terminal-registry/CC_SUIT_TENANT_ADMIN`, branch `factory/009-pos-tenant-admin-terminal-registry`

The agent ran every command below against the real dev server (`npm run dev`, local adapters, the development credential issuer, the fake key set) and the Dockerized PostgreSQL 16.16 (Compose project `job009-tadmin`, port 55434). The responses are the real output.

Presentation:

- Tokens, ids, PINs and the device key are shown as the shell variables that held them (`$TA_ADMIN`, `$S01`, `$PIN_C01`, `$DEVICE_KEY`, ...).
- `"pin"` values are written as `<PIN masked>` and `"device_credential"` values as `<credential masked>`.
- The `Date`, `Connection`, `Keep-Alive`, `Transfer-Encoding`, `Content-Length` and `x-content-type-options` headers are dropped.
- The value of `x-correlation-id` is shown as `<uuid>`.
- Three lines longer than 1500 characters (the list and full-state answers) are cut and marked `...(cut)`. They were complete in the run.
- One label printed by the run script was wrong ("8 issued, 1 wrong"). It reads "7 issued, 1 wrong" here: 7 PINs were issued (5 creations and 2 reissues), plus 1 random wrong PIN.

Setup and variables:

- `TA_ADMIN` and `TB_ADMIN` are `tenant_admin` tokens of T-A (`5b1f3c2e-8a44-4d7b-b2d1-0000000000a1`) and T-B (`...0000000000b1`). `TA_USER` is a T-A token with no role. `KEY` is the dev `K3_SERVICE_KEY`. All tokens come from `npm run dev:token`.
- `BASE` is `http://127.0.0.1:3209`, the `HTTP_PORT` of this worktree's `.env`; port 3200 is the default of other worktrees.
- `DEVICE_KEY` is the base64 SPKI public key of a fresh Ed25519 pair made with `node:crypto`.
- `WRONG_PIN` is a random 10-digit value checked against the issued ones.
- Both tenants were activated through the real K1 consumer from the golden `tenant-activated` example (retargeted): `max_stores` 4, `max_terminals` 24.

Test-only interventions, all done as the `postgres` superuser through `docker compose exec db psql`. The application never runs as this role.

- **Expiry**: a real wait would take 72 hours, and `PIN_LIFETIME_HOURS` cannot go below 1. So `pin_issued_at`, `pin_expires_at` and `terminal_pin_lookup.expires_at` of `C05` were moved 73 hours and 1 hour into the past. The automated tests cover the 71 and 73 hour cases with a fake clock (`src/terminals/enrolment/exchange.db.test.ts`).
- **Isolating the limiter scenarios**: every call here comes from one source (127.0.0.1). So `enrolment_attempt` and `source_lockout` were emptied before the expiry, rate-limit and lockout scenarios, each step printed in the transcript.
- **Rate limit**: the server was restarted with `ENROL_LOCKOUT_FAILURES=1000 ENROL_TERMINAL_LOCK_FAILURES=1000` for that scenario only. Otherwise the lockout (5 failures) answers before the 10-per-minute limit is reached. The lockout scenario then ran with the default configuration.

## Summary

| Task | Check | Expected | Got |
|---|---|---|---|
| 16.2 | create `C01` as `tenant_admin` | 201, PIN in body, `cache-control: no-store` | 201, PIN, no-store |
| 16.2 | same code in lower case | 409 `TERMINAL_CODE_CONFLICT` | 409 |
| 16.2 | body with `terminal_id` | 422 `UNKNOWN_FIELD` | 422 |
| 16.2 | user without role | 403 `FORBIDDEN` | 403 |
| 16.2 | no token | 401 `UNAUTHENTICATED` | 401 |
| 16.2 | closed store | 409 `STORE_CLOSED` | 409 |
| 16.3 | limit 3 reached | 409 `TERMINAL_LIMIT_REACHED` | 409 |
| 16.3 | retire one, create again | 200, then 201 | 200, 201 |
| 16.4 | PIN exchange with `expected_store_id` (happy path) | 201 with ids and credential | 201 |
| 16.4 | same PIN again (single use) | 401 `ENROLMENT_REJECTED` | 401 |
| 16.4 | wrong PIN | 401 with the identical body | 401, identical body |
| 16.4 | 9-digit PIN, missing public key | 422 `VALIDATION_FAILED` | 422, 422 |
| 16.4 | store binding: valid PIN, wrong expected store | 401, PIN stays valid, reason `STORE_MISMATCH` | 401, then 201 with the right store |
| 16.4 | expired PIN | 401, reason `PIN_EXPIRED`, `has_valid_pin` false | 401, audited `PIN_EXPIRED`, false |
| 16.4 | 11 attempts in a minute from one source | 10 x 401, then 429 with `Retry-After` | 10 x 401, 429 `retry-after: 59` |
| 16.4 | 5 failures, then the correct PIN | 429 `retry-after: 900`, PIN not consumed | 429, 900 s, C04 still pending with its lookup row |
| 16.5 | rename with `expected_version` 2 (enrolled C01) | 200 version 3 | 200 v3 |
| 16.5 | repeat with version 2 | 409 `VERSION_CONFLICT` | 409 |
| 16.5 | reissue pending C04: old PIN refused, new PIN works | 200 (version 1), 401, 201 | 200 v1, 401, 201 |
| 16.5 | reissue enrolled C01 | 200 `pending_enrolment` version 4, generation raised | 200 v4, generation 2 |
| 16.5 | retire, retire again | 200 version 5, 409 `TERMINAL_RETIRED`, lookup row gone | 200 v5, 409, 0 rows |
| 16.6 | list, `status=enrolled`, read by id | 200, ordered by code, no PIN | 200 |
| 16.6 | T-A terminal with a T-B token, unknown id | identical 404 `TERMINAL_NOT_FOUND` | identical 404 |
| 16.6 | service full state, terminal feed from cursor 1 | 200 | 200, `last_event_seq` 12 |
| 16.6 | wrong service key, tenant token on `/k3` | 401 | 401, 401 |
| 16.6 | `DELETE /v1/terminals/{id}` | 405 | 405 |
| 16.7 | `relay:once` twice | 15 published (12 terminal + 3 store), then 0 | 15, 0 |
| 16.7 | `k3:replay --family terminal` 1..3 | identical event ids, no new row, audit `k3.replayed` | identical, 12 rows, 1 audit |
| 16.7 | replay of an empty range | exit 1, nothing published | exit 1 |
| 16.7 | PIN scan of event file, K1 file, server log, data dump | no PIN | none found |
| 16.8 | `db:reset`, files removed | baseline of 15.1 | baseline |

Every row matched its expectation.

## Step 17 (Playwright)

17.1 is N/A: this change has no user interface. The Angular console is a later change (OQ-T1 and the console of OQ-S2).

## Transcript

```text
## 16.1 Environment

$ npm run db:migrate   # already applied: 16 changesets
$ psql -c "select count(*) from databasechangelog"
16

$ (T-A and T-B tenant-activated, max_stores 4, max_terminals 24, written to .local/k1-events.jsonl)
$ npm run k1:consume 2>&1 | tail -n 1
k1:consume: handled 2 of 2 record(s)

$ psql -c "select tenant_id, status, max_stores, max_terminals, terminal_event_seq from tenant_ref order by tenant_id"
5b1f3c2e-8a44-4d7b-b2d1-0000000000a1|active|4|24|0
5b1f3c2e-8a44-4d7b-b2d1-0000000000b1|active|4|24|0

$  npm run dev
cc-suit-tenant-admin dev server listening on http://127.0.0.1:3209

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/stores -d "{\"code\":\"S01\",\"name\":\"Centro\"}"
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"S01","name":"Centro","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T10:51:34.010Z","updated_at":"2026-12-03T10:51:34.010Z","closed_at":null},"message":"Store created"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/stores -d "{\"code\":\"S02\",\"name\":\"Norte\"}"
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"store_id":"3b612fcb-5d08-47f6-88ae-851f44454948","code":"S02","name":"Norte","country_code":"CL","status":"active","version":1,"created_at":"2026-12-03T10:51:34.161Z","updated_at":"2026-12-03T10:51:34.161Z","closed_at":null},"message":"Store created"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/stores/$S02/close -d "{}"
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"store_id":"3b612fcb-5d08-47f6-88ae-851f44454948","code":"S02","name":"Norte","country_code":"CL","status":"closed","version":2,"created_at":"2026-12-03T10:51:34.161Z","updated_at":"2026-12-03T10:51:34.345Z","closed_at":"2026-12-03T10:51:34.345Z"},"message":"Store closed"}

## 16.2 Create

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/stores/$S01/terminals -d "{\"code\":\"C01\",\"name\":\"Lane 1\"}"
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"3993881b-9ff6-4cef-9a8f-49317a42b72e","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C01","name":"Lane 1","status":"pending_enrolment","version":1,"has_valid_pin":true,"pin_expires_at":"2026-12-06T10:51:34.479Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T10:51:34.479Z","updated_at":"2026-12-03T10:51:34.479Z","pin":"<PIN masked>"},"message":"Terminal created"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/stores/$S01/terminals -d "{\"code\":\"c01\",\"name\":\"Lane 1 again\"}"
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"A terminal with this code already exists in the store","code":"TERMINAL_CODE_CONFLICT"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/stores/$S01/terminals -d "{\"code\":\"C09\",\"name\":\"With id\",\"terminal_id\":\"11111111-1111-4111-8111-111111111111\"}"
HTTP/1.1 422 Unprocessable Entity
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"Fields not accepted: terminal_id","code":"UNKNOWN_FIELD"}

$ curl -s -i -H "Authorization: Bearer $TA_USER" -H "Content-Type: application/json" -X POST $BASE/v1/stores/$S01/terminals -d "{\"code\":\"C09\",\"name\":\"No role\"}"
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}

$ curl -s -i -H "Content-Type: application/json" -X POST $BASE/v1/stores/$S01/terminals -d "{\"code\":\"C09\",\"name\":\"No token\"}"
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"A valid credential is required","code":"UNAUTHENTICATED"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/stores/$S02/terminals -d "{\"code\":\"C01\",\"name\":\"Closed store\"}"
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"The store is closed: terminals cannot be created in it","code":"STORE_CLOSED"}

## 16.3 Limit (test limit max_terminals 3 through a K1 entitlements event)

$ npm run k1:consume 2>&1 | tail -n 1
k1:consume: handled 3 of 3 record(s)

$ psql -c "select max_terminals from tenant_ref where tenant_id = '5b1f3c2e-8a44-4d7b-b2d1-0000000000a1'"
3

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/stores/$S01/terminals -d "{\"code\":\"C02\",\"name\":\"Lane 2\"}"
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"b1d81196-f769-4fcc-8671-bfcc92ef2897","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C02","name":"Lane 2","status":"pending_enrolment","version":1,"has_valid_pin":true,"pin_expires_at":"2026-12-06T10:51:40.276Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T10:51:40.276Z","updated_at":"2026-12-03T10:51:40.276Z","pin":"<PIN masked>"},"message":"Terminal created"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/stores/$S01/terminals -d "{\"code\":\"C03\",\"name\":\"Lane 3\"}"
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"4545090b-90f0-4e47-b50a-588493be9a66","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C03","name":"Lane 3","status":"pending_enrolment","version":1,"has_valid_pin":true,"pin_expires_at":"2026-12-06T10:51:40.451Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T10:51:40.451Z","updated_at":"2026-12-03T10:51:40.451Z","pin":"<PIN masked>"},"message":"Terminal created"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/stores/$S01/terminals -d "{\"code\":\"C04\",\"name\":\"Lane 4\"}"
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"The terminal limit of the plan (3) is reached","code":"TERMINAL_LIMIT_REACHED"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/terminals/$C03/retire -d "{}"
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"4545090b-90f0-4e47-b50a-588493be9a66","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C03","name":"Lane 3","status":"retired","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":null,"retired_at":"2026-12-03T10:51:40.689Z","created_at":"2026-12-03T10:51:40.451Z","updated_at":"2026-12-03T10:51:40.689Z"},"message":"Terminal retired"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/stores/$S01/terminals -d "{\"code\":\"C04\",\"name\":\"Lane 4\"}"
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"8935f4d3-568a-4231-9e7c-4a93ea4186c1","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C04","name":"Lane 4","status":"pending_enrolment","version":1,"has_valid_pin":true,"pin_expires_at":"2026-12-06T10:51:40.842Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T10:51:40.842Z","updated_at":"2026-12-03T10:51:40.842Z","pin":"<PIN masked>"},"message":"Terminal created"}

$ npm run k1:consume 2>&1 | tail -n 1
k1:consume: handled 4 of 4 record(s)

$ psql -c "select max_terminals from tenant_ref where tenant_id = '5b1f3c2e-8a44-4d7b-b2d1-0000000000a1'"
24

## 16.4 Device API: exchange, single use, uniform failure, validation, store binding

$ curl -s -i -H "Content-Type: application/json" -X POST $BASE/device/v1/enrolments -d "{\"pin\":\"$PIN_C01\",\"device_public_key\":\"$DEVICE_KEY\",\"expected_store_id\":\"$S01\"}"
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"3993881b-9ff6-4cef-9a8f-49317a42b72e","tenant_id":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","device_credential":"<credential masked>","device_credential_expires_at":"2027-01-02T10:51:45.984Z"},"message":"Terminal enrolled"}

$ curl -s -i -H "Content-Type: application/json" -X POST $BASE/device/v1/enrolments -d "{\"pin\":\"$PIN_C01\",\"device_public_key\":\"$DEVICE_KEY\"}"
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"The enrolment was refused","code":"ENROLMENT_REJECTED"}

$ curl -s -i -H "Content-Type: application/json" -X POST $BASE/device/v1/enrolments -d "{\"pin\":\"$WRONG_PIN\",\"device_public_key\":\"$DEVICE_KEY\"}"
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"The enrolment was refused","code":"ENROLMENT_REJECTED"}

$ curl -s -i -H "Content-Type: application/json" -X POST $BASE/device/v1/enrolments -d "{\"pin\":\"123456789\",\"device_public_key\":\"$DEVICE_KEY\"}"
HTTP/1.1 422 Unprocessable Entity
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"Invalid value for: pin (ten digits)","code":"VALIDATION_FAILED"}

$ curl -s -i -H "Content-Type: application/json" -X POST $BASE/device/v1/enrolments -d "{\"pin\":\"$PIN_C02\"}"
HTTP/1.1 422 Unprocessable Entity
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"Invalid value for: device_public_key","code":"VALIDATION_FAILED"}

### Store binding: the PIN of C02 (store S01) with expected_store_id S02, then with S01

$ curl -s -i -H "Content-Type: application/json" -X POST $BASE/device/v1/enrolments -d "{\"pin\":\"$PIN_C02\",\"device_public_key\":\"$DEVICE_KEY\",\"expected_store_id\":\"$S02\"}"
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"The enrolment was refused","code":"ENROLMENT_REJECTED"}

$ psql -c "select code, status, version, pin_failed_attempts from terminal where terminal_id = 'b1d81196-f769-4fcc-8671-bfcc92ef2897'"
C02|pending_enrolment|1|1

$ curl -s -i -H "Content-Type: application/json" -X POST $BASE/device/v1/enrolments -d "{\"pin\":\"$PIN_C02\",\"device_public_key\":\"$DEVICE_KEY\",\"expected_store_id\":\"$S01\"}"
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"b1d81196-f769-4fcc-8671-bfcc92ef2897","tenant_id":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","device_credential":"<credential masked>","device_credential_expires_at":"2027-01-02T10:51:47.397Z"},"message":"Terminal enrolled"}

$ psql -c "select reason, count(*) from enrolment_attempt group by reason order by reason"
STORE_MISMATCH|1
UNKNOWN_PIN|2
|2

$ psql -c "select action, changes->>'reason' as reason from terminal_audit where action like 'terminal.enrol%' order by occurred_at"
terminal.enrolled|
terminal.enrolment_rejected|STORE_MISMATCH
terminal.enrolled|

### Expiry: the PIN of C05 is moved past its window by the superuser (a real wait would be 72 hours)

$ psql (superuser): delete from enrolment_attempt; delete from source_lockout   # isolate the next scenario
DELETE 5
DELETE 0

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/stores/$S01/terminals -d "{\"code\":\"C05\",\"name\":\"Lane 5\"}"
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"42bf1b16-facb-4678-8732-099fe4aaa77d","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C05","name":"Lane 5","status":"pending_enrolment","version":1,"has_valid_pin":true,"pin_expires_at":"2026-12-06T10:51:48.646Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T10:51:48.646Z","updated_at":"2026-12-03T10:51:48.646Z","pin":"<PIN masked>"},"message":"Terminal created"}

$ psql -c "update terminal set pin_issued_at = now() - interval '73 hours', pin_expires_at = now() - interval '1 hour' where terminal_id = '42bf1b16-facb-4678-8732-099fe4aaa77d'; update terminal_pin_lookup set expires_at = now() - interval '1 hour' where terminal_id = '42bf1b16-facb-4678-8732-099fe4aaa77d'"
UPDATE 1
UPDATE 1

$ curl -s -i -H "Content-Type: application/json" -X POST $BASE/device/v1/enrolments -d "{\"pin\":\"$PIN_C05\",\"device_public_key\":\"$DEVICE_KEY\"}"
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"The enrolment was refused","code":"ENROLMENT_REJECTED"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" $BASE/v1/terminals/$C05
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"42bf1b16-facb-4678-8732-099fe4aaa77d","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C05","name":"Lane 5","status":"pending_enrolment","version":1,"has_valid_pin":false,"pin_expires_at":"2026-12-03T09:51:49.055Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T10:51:48.646Z","updated_at":"2026-12-03T10:51:48.646Z"},"message":"OK"}

$ psql -c "select action, changes->>'reason' as reason from terminal_audit where terminal_id = '42bf1b16-facb-4678-8732-099fe4aaa77d' order by occurred_at"
terminal.created|
terminal.enrolment_rejected|PIN_EXPIRED

### Rate limit: 11 attempts in one minute from one source (lockout threshold raised to 1000 for this run only, so the per-source limit is what answers)

$ psql (superuser): delete from enrolment_attempt; delete from source_lockout   # isolate the next scenario
DELETE 1
DELETE 0

$ ENROL_LOCKOUT_FAILURES=1000 ENROL_TERMINAL_LOCK_FAILURES=1000 npm run dev
cc-suit-tenant-admin dev server listening on http://127.0.0.1:3209

$ curl -s -o /dev/null -w '%{http_code}' ... (attempt 1, wrong PIN)
401
$ curl -s -o /dev/null -w '%{http_code}' ... (attempt 2, wrong PIN)
401
$ curl -s -o /dev/null -w '%{http_code}' ... (attempt 3, wrong PIN)
401
$ curl -s -o /dev/null -w '%{http_code}' ... (attempt 4, wrong PIN)
401
$ curl -s -o /dev/null -w '%{http_code}' ... (attempt 5, wrong PIN)
401
$ curl -s -o /dev/null -w '%{http_code}' ... (attempt 6, wrong PIN)
401
$ curl -s -o /dev/null -w '%{http_code}' ... (attempt 7, wrong PIN)
401
$ curl -s -o /dev/null -w '%{http_code}' ... (attempt 8, wrong PIN)
401
$ curl -s -o /dev/null -w '%{http_code}' ... (attempt 9, wrong PIN)
401
$ curl -s -o /dev/null -w '%{http_code}' ... (attempt 10, wrong PIN)
401
$ curl -s -o /dev/null -w '%{http_code}' ... (attempt 11, wrong PIN)
429

(answer of attempt 11)
HTTP/1.1 429 Too Many Requests
content-type: application/json; charset=utf-8
retry-after: 59
{"message":"Too many attempts: try again later","code":"TOO_MANY_ATTEMPTS"}

$ psql -c "select count(*) as attempts, count(distinct source_key) as sources, max(length(source_key)) as key_length from enrolment_attempt"
10|1|36

### Lockout: 5 failures, then the correct PIN of C04 while locked

$ psql (superuser): delete from enrolment_attempt; delete from source_lockout   # isolate the next scenario
DELETE 10
DELETE 0

$  npm run dev
cc-suit-tenant-admin dev server listening on http://127.0.0.1:3209

$ curl ... (failure 1, wrong PIN)
{"message":"The enrolment was refused","code":"ENROLMENT_REJECTED"} 401
$ curl ... (failure 2, wrong PIN)
{"message":"The enrolment was refused","code":"ENROLMENT_REJECTED"} 401
$ curl ... (failure 3, wrong PIN)
{"message":"The enrolment was refused","code":"ENROLMENT_REJECTED"} 401
$ curl ... (failure 4, wrong PIN)
{"message":"The enrolment was refused","code":"ENROLMENT_REJECTED"} 401
$ curl ... (failure 5, wrong PIN)
{"message":"The enrolment was refused","code":"ENROLMENT_REJECTED"} 401

$ curl -s -i -H "Content-Type: application/json" -X POST $BASE/device/v1/enrolments -d "{\"pin\":\"$PIN_C04\",\"device_public_key\":\"$DEVICE_KEY\"}"
HTTP/1.1 429 Too Many Requests
content-type: application/json; charset=utf-8
cache-control: no-store
retry-after: 900
x-correlation-id: <uuid>

{"message":"Too many attempts: try again later","code":"TOO_MANY_ATTEMPTS"}

$ psql -c "select lock_count, locked_until > now() as locked, round(extract(epoch from locked_until - now()) / 60) as minutes_left from source_lockout"
1|t|15

$ psql -c "select t.code, t.status, (select count(*) from terminal_pin_lookup l where l.terminal_id = t.terminal_id) as lookup_rows from terminal t where t.terminal_id = '8935f4d3-568a-4231-9e7c-4a93ea4186c1'"
C04|pending_enrolment|1

$ psql (superuser): delete from enrolment_attempt; delete from source_lockout   # isolate the next scenario
DELETE 5
DELETE 1

## 16.5 PATCH, reissue, retire

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X PATCH $BASE/v1/terminals/$C01 -d "{\"name\":\"Lane 1 North\",\"expected_version\":2}"
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"3993881b-9ff6-4cef-9a8f-49317a42b72e","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C01","name":"Lane 1 North","status":"enrolled","version":3,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T10:51:45.933Z","retired_at":null,"created_at":"2026-12-03T10:51:34.479Z","updated_at":"2026-12-03T10:52:05.228Z"},"message":"Terminal updated"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X PATCH $BASE/v1/terminals/$C01 -d "{\"name\":\"Lane 1 South\",\"expected_version\":2}"
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"The terminal was changed by someone else: reload it and try again","code":"VERSION_CONFLICT"}

### Reissue a pending terminal (C04): new PIN, the old one is refused, the new one enrols

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/terminals/$C04/pin/reissue -d "{}"
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"8935f4d3-568a-4231-9e7c-4a93ea4186c1","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C04","name":"Lane 4","status":"pending_enrolment","version":1,"has_valid_pin":true,"pin_expires_at":"2026-12-06T10:52:05.524Z","enrolled_at":null,"retired_at":null,"created_at":"2026-12-03T10:51:40.842Z","updated_at":"2026-12-03T10:52:05.524Z","pin":"<PIN masked>"},"message":"PIN reissued"}

$ curl -s -i -H "Content-Type: application/json" -X POST $BASE/device/v1/enrolments -d "{\"pin\":\"$PIN_C04\",\"device_public_key\":\"$DEVICE_KEY\"}"
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"The enrolment was refused","code":"ENROLMENT_REJECTED"}

$ curl -s -i -H "Content-Type: application/json" -X POST $BASE/device/v1/enrolments -d "{\"pin\":\"$PIN_C04B\",\"device_public_key\":\"$DEVICE_KEY\"}"
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"8935f4d3-568a-4231-9e7c-4a93ea4186c1","tenant_id":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","device_credential":"<credential masked>","device_credential_expires_at":"2027-01-02T10:52:05.873Z"},"message":"Terminal enrolled"}

### Reissue an enrolled terminal (C01): back to pending, new PIN

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/terminals/$C01/pin/reissue -d "{}"
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"3993881b-9ff6-4cef-9a8f-49317a42b72e","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C01","name":"Lane 1 North","status":"pending_enrolment","version":4,"has_valid_pin":true,"pin_expires_at":"2026-12-06T10:52:06.019Z","enrolled_at":"2026-12-03T10:51:45.933Z","retired_at":null,"created_at":"2026-12-03T10:51:34.479Z","updated_at":"2026-12-03T10:52:06.019Z","pin":"<PIN masked>"},"message":"PIN reissued"}

$ psql -c "select code, status, version, credential_generation from terminal where terminal_id = '3993881b-9ff6-4cef-9a8f-49317a42b72e'"
C01|pending_enrolment|4|2

### Retire C01 twice

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/terminals/$C01/retire -d "{}"
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"3993881b-9ff6-4cef-9a8f-49317a42b72e","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C01","name":"Lane 1 North","status":"retired","version":5,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T10:51:45.933Z","retired_at":"2026-12-03T10:52:06.573Z","created_at":"2026-12-03T10:51:34.479Z","updated_at":"2026-12-03T10:52:06.573Z"},"message":"Terminal retired"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -H "Content-Type: application/json" -X POST $BASE/v1/terminals/$C01/retire -d "{}"
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"The terminal is already retired","code":"TERMINAL_RETIRED"}

$ psql -c "select count(*) as lookup_rows_of_c01 from terminal_pin_lookup where terminal_id = '3993881b-9ff6-4cef-9a8f-49317a42b72e'"
0

## 16.6 Reads

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" $BASE/v1/stores/$S01/terminals
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"items":[{"terminal_id":"3993881b-9ff6-4cef-9a8f-49317a42b72e","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C01","name":"Lane 1 North","status":"retired","version":5,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T10:51:45.933Z","retired_at":"2026-12-03T10:52:06.573Z","created_at":"2026-12-03T10:51:34.479Z","updated_at":"2026-12-03T10:52:06.573Z"},{"terminal_id":"b1d81196-f769-4fcc-8671-bfcc92ef2897","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C02","name":"Lane 2","status":"enrolled","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T10:51:47.371Z","retired_at":null,"created_at":"2026-12-03T10:51:40.276Z","updated_at":"2026-12-03T10:51:47.371Z"},{"terminal_id":"4545090b-90f0-4e47-b50a-588493be9a66","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C03","name":"Lane 3","status":"retired","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":null,"retired_at":"2026-12-03T10:51:40.689Z","created_at":"2026-12-03T10:51:40.451Z","updated_at":"2026-12-03T10:51:40.689Z"},{"terminal_id":"8935f4d3-568a-4231-9e7c-4a93ea4186c1","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C04","name":"Lane 4","status":"enrolled","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T10:52:05.844Z","retired_at":null,"created_at":"2026-12-03T10:51:40.842Z","updated_at":"2026-12-03T10:52:05.844Z"},{"terminal_id":"42bf1b16-facb-4678-8732-099fe4aaa77d","store ...(cut)

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" "$BASE/v1/stores/$S01/terminals?status=enrolled"
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"items":[{"terminal_id":"b1d81196-f769-4fcc-8671-bfcc92ef2897","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C02","name":"Lane 2","status":"enrolled","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T10:51:47.371Z","retired_at":null,"created_at":"2026-12-03T10:51:40.276Z","updated_at":"2026-12-03T10:51:47.371Z"},{"terminal_id":"8935f4d3-568a-4231-9e7c-4a93ea4186c1","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C04","name":"Lane 4","status":"enrolled","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T10:52:05.844Z","retired_at":null,"created_at":"2026-12-03T10:51:40.842Z","updated_at":"2026-12-03T10:52:05.844Z"}],"next_cursor":null},"message":"OK"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" $BASE/v1/terminals/$C02
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"terminal_id":"b1d81196-f769-4fcc-8671-bfcc92ef2897","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C02","name":"Lane 2","status":"enrolled","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T10:51:47.371Z","retired_at":null,"created_at":"2026-12-03T10:51:40.276Z","updated_at":"2026-12-03T10:51:47.371Z"},"message":"OK"}

$ curl -s -i -H "Authorization: Bearer $TB_ADMIN" $BASE/v1/terminals/$C02
HTTP/1.1 404 Not Found
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"The terminal was not found","code":"TERMINAL_NOT_FOUND"}

$ curl -s -i -H "Authorization: Bearer $TB_ADMIN" $BASE/v1/terminals/99999999-9999-4999-8999-999999999999
HTTP/1.1 404 Not Found
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"The terminal was not found","code":"TERMINAL_NOT_FOUND"}

$ curl -s -i -H "X-Service-Key: $KEY" $BASE/k3/tenants/$TA/terminals
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"tenant_id":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","last_event_seq":12,"terminals":[{"terminal_id":"3993881b-9ff6-4cef-9a8f-49317a42b72e","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C01","name":"Lane 1 North","status":"retired","version":5,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T10:51:45.933Z","retired_at":"2026-12-03T10:52:06.573Z","created_at":"2026-12-03T10:51:34.479Z","updated_at":"2026-12-03T10:52:06.573Z"},{"terminal_id":"b1d81196-f769-4fcc-8671-bfcc92ef2897","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C02","name":"Lane 2","status":"enrolled","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T10:51:47.371Z","retired_at":null,"created_at":"2026-12-03T10:51:40.276Z","updated_at":"2026-12-03T10:51:47.371Z"},{"terminal_id":"4545090b-90f0-4e47-b50a-588493be9a66","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C03","name":"Lane 3","status":"retired","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":null,"retired_at":"2026-12-03T10:51:40.689Z","created_at":"2026-12-03T10:51:40.451Z","updated_at":"2026-12-03T10:51:40.689Z"},{"terminal_id":"8935f4d3-568a-4231-9e7c-4a93ea4186c1","store_id":"2f1d6bde-841e-450e-ab59-ff588b590d37","code":"C04","name":"Lane 4","status":"enrolled","version":2,"has_valid_pin":false,"pin_expires_at":null,"enrolled_at":"2026-12-03T10:52:05.844Z","retired_at":null,"created_at":"2026-12-03T10:51:40.842Z","updated_at":"2026-12-03T1 ...(cut)

$ curl -s -i -H "X-Service-Key: $KEY" "$BASE/k3/tenants/$TA/terminal-events?after=1&limit=100"
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"data":{"tenant_id":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","events":[{"tenantSeq":10,"event":{"eventId":"644a9a95-ef98-4e8f-b7cf-85ad7e5bb713","eventType":"terminal-changed","tenantId":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","occurredAt":"2026-12-03T10:52:05.889Z","version":2,"schemaVersion":1,"data":{"code":"C04","name":"Lane 4","status":"enrolled","storeId":"2f1d6bde-841e-450e-ab59-ff588b590d37","terminalId":"8935f4d3-568a-4231-9e7c-4a93ea4186c1"}}},{"tenantSeq":11,"event":{"eventId":"c427e182-7c7c-4301-a8dd-22916f715175","eventType":"terminal-changed","tenantId":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","occurredAt":"2026-12-03T10:52:06.031Z","version":4,"schemaVersion":1,"data":{"code":"C01","name":"Lane 1 North","status":"pending_enrolment","storeId":"2f1d6bde-841e-450e-ab59-ff588b590d37","terminalId":"3993881b-9ff6-4cef-9a8f-49317a42b72e"}}},{"tenantSeq":12,"event":{"eventId":"98abf6c0-6518-4d6d-b47e-b503ad813291","eventType":"terminal-retired","tenantId":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","occurredAt":"2026-12-03T10:52:06.584Z","version":5,"schemaVersion":1,"data":{"storeId":"2f1d6bde-841e-450e-ab59-ff588b590d37","terminalId":"3993881b-9ff6-4cef-9a8f-49317a42b72e"}}},{"tenantSeq":2,"event":{"eventId":"9b0eafb1-0831-4db4-9801-0741ad8170c8","eventType":"terminal-created","tenantId":"5b1f3c2e-8a44-4d7b-b2d1-0000000000a1","occurredAt":"2026-12-03T10:51:40.287Z","version":1,"schemaVersion":1,"data":{"code":"C02","name":"Lane 2","status":"pending_enrolment","storeId":"2f1d6 ...(cut)

$ curl -s -i -H "X-Service-Key: wrong" $BASE/k3/tenants/$TA/terminals
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"A valid credential is required","code":"UNAUTHENTICATED"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" $BASE/k3/tenants/$TA/terminal-events
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"A valid credential is required","code":"UNAUTHENTICATED"}

$ curl -s -i -H "Authorization: Bearer $TA_ADMIN" -X DELETE $BASE/v1/terminals/$C02
HTTP/1.1 405 Method Not Allowed
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: <uuid>

{"message":"Method not allowed","code":"METHOD_NOT_ALLOWED"}

## 16.7 Relay and replay

$ npm run relay:once 2>&1 | tail -n 1
relay: published 15 event(s)

$ npm run relay:once 2>&1 | tail -n 1
relay: published 0 event(s)

$ jq: terminal events of T-A in .local/k3-events.jsonl
["terminal-created","2d632d91-30c1-4fd3-98b3-2eb2fe79754f",1,"C01","pending_enrolment"]
["terminal-created","9b0eafb1-0831-4db4-9801-0741ad8170c8",1,"C02","pending_enrolment"]
["terminal-created","709a71b1-8479-42eb-9076-dc6ad9288ae1",1,"C03","pending_enrolment"]
["terminal-retired","01317440-2a71-4cc9-bb1c-e926374225dd",2,null,null]
["terminal-created","263ba69b-d7a2-4b03-a536-f8a400c1bea2",1,"C04","pending_enrolment"]
["terminal-changed","4b7a45ff-70a3-4d46-bd0f-2fc3fcb28447",2,"C01","enrolled"]
["terminal-changed","3f0b03a5-f93e-4a94-b376-2bf4c3393355",2,"C02","enrolled"]
["terminal-created","c9dff9be-1d6b-4adb-be1a-82ae027e5980",1,"C05","pending_enrolment"]
["terminal-changed","1632b240-3593-40ea-a010-26249fa02b90",3,"C01","enrolled"]
["terminal-changed","644a9a95-ef98-4e8f-b7cf-85ad7e5bb713",2,"C04","enrolled"]
["terminal-changed","c427e182-7c7c-4301-a8dd-22916f715175",4,"C01","pending_enrolment"]
["terminal-retired","98abf6c0-6518-4d6d-b47e-b503ad813291",5,null,null]

$ psql -c "select tenant_seq, event_type, published_at is not null as published from terminal_event where tenant_id = '5b1f3c2e-8a44-4d7b-b2d1-0000000000a1' order by tenant_seq"
1|terminal-created|t
2|terminal-created|t
3|terminal-created|t
4|terminal-retired|t
5|terminal-created|t
6|terminal-changed|t
7|terminal-changed|t
8|terminal-created|t
9|terminal-changed|t
10|terminal-changed|t
11|terminal-changed|t
12|terminal-retired|t

$ psql -c "select tenant_seq, event_id from terminal_event where tenant_id = '5b1f3c2e-8a44-4d7b-b2d1-0000000000a1' and tenant_seq <= 3 order by tenant_seq"
1|2d632d91-30c1-4fd3-98b3-2eb2fe79754f
2|9b0eafb1-0831-4db4-9801-0741ad8170c8
3|709a71b1-8479-42eb-9076-dc6ad9288ae1

$ npm run k3:replay -- --family terminal --tenant $TA --from 1 --to 3 --operator ops-curl 2>&1 | tail -n 1
k3:replay: republished 3 terminal event(s) of tenant 5b1f3c2e-8a44-4d7b-b2d1-0000000000a1 (tenant_seq 1 to 3)

$ jq: the last 3 lines of .local/k3-events.jsonl
["terminal-created","2d632d91-30c1-4fd3-98b3-2eb2fe79754f",1]
["terminal-created","9b0eafb1-0831-4db4-9801-0741ad8170c8",1]
["terminal-created","709a71b1-8479-42eb-9076-dc6ad9288ae1",1]

$ compare event ids of tenant_seq 1 to 3, published versus replayed
identical event ids

$ psql -c "select count(*) as terminal_event_rows from terminal_event where tenant_id = '5b1f3c2e-8a44-4d7b-b2d1-0000000000a1'"
12

$ psql -c "select action, actor_sub, changes from terminal_audit where action = 'k3.replayed'"
k3.replayed|ops-curl|{"to": 3, "from": 1, "count": 3}

$ npm run k3:replay -- --family terminal --tenant $TA --from 50 --to 60 --operator ops-curl 2>&1 | tail -n 1; echo "exit ${PIPESTATUS[0]}"
k3:replay: no terminal events of this tenant in tenant_seq 50 to 60; nothing published
exit 1

### PIN scan: every PIN of this run against the event file, the server log, the K1 file and a data dump

$ scanned 8 PINs (7 issued, 1 wrong) in 4 files: no PIN found

## 16.8 Restore

$ npm run db:reset 2>&1 | tail -n 1
Liquibase command 'update' was executed successfully.

$ rm .local/k3-events.jsonl .local/k1-events.jsonl

$ baseline
roles|tadmin_app,tadmin_enrol,tadmin_migrator,tadmin_relay
databasechangelog|16
enrolment_attempt|0
processed_event|0
rejected_event|0
source_lockout|0
store|0
store_audit|0
store_event|0
tenant_ref|0
terminal|0
terminal_audit|0
terminal_event|0
terminal_pin_lookup|0
```
