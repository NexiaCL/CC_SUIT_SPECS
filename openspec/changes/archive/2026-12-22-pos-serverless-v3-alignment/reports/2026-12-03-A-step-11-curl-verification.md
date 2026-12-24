# Step 11 Report - Manual Endpoint Testing with curl and invoke local (Part A, CC_SUIT_ADMIN)

- Date: 2026-12-03
- Change: pos-serverless-v3-alignment (tasks A11 and A12)
- Agent: cc-admin-agent (factory job 018-serverless-v3-admin)

Setup: database `job018-admin` on 55432 (migrated, baseline listing in the step 10 report), `.env` copied from `.env.example` (deleted afterwards), harness started with `npm run dev` (the `node:http` server over the Lambda handler, port 3100). Passwords below are development values chosen for this run and shown as `<pw>` or not at all. Tokens are not printed.

Two lines of the first log are artefacts of my shell script, not product behaviour: the first `bootstrap` line ran with the literal text `$SECPW` as the password and failed with `WeakPasswordError` (the real bootstrap ran right after and succeeded silently, the later sign-in proves it), and the first `POST /platform/users` line sent the placeholder `<pw>` and got 422 `WEAK_PASSWORD` (the two real user creations follow: `ana HTTP 201`, `ben HTTP 201`).

## A11.1 and A11.2: examples of `docs/api.md` through the harness

```
## A11.1 bootstrap and harness
$ BOOTSTRAP_EMAIL=sec@vendor.example BOOTSTRAP_PASSWORD='$SECPW' npm run bootstrap:platform-user --silent
bootstrap: failed (WeakPasswordError)

bootstrap: created the first staff user a313865e-88c5-4447-83e3-4472586834c3 with role security
$ npm run dev   (started, pid 78252)
cc-suit-admin dev server listening on http://127.0.0.1:3100
## A11.2 examples of docs/api.md
$ curl -X POST http://127.0.0.1:3100/platform/auth/token -d '{email,password}'   (security, sales, support)
security token length: 661
$ curl -s -w '\nHTTP %{http_code}\n' -X POST http://127.0.0.1:3100/platform/users -H "Authorization: Bearer $SEC" -H 'Content-Type: application/json' -d '{"email":"ana@vendor.example","password":"<pw>","roles":["sales"]}'
{"error":{"code":"WEAK_PASSWORD","message":"The password must have at least 12 characters"}}
HTTP 422

ana HTTP 201
ben HTTP 201
$ curl -s -w '\nHTTP %{http_code}\n' -X POST http://127.0.0.1:3100/platform/tenants -H "Authorization: Bearer $ANA" -d '{alias:acme-demo,...}'
{"id":"eaea9334-6fa4-4ed7-85aa-0d5e8fbe562e","alias":"acme-demo","display_name":"Acme Demo","status":"pending","country_code":"CL","country_profile_version":null,"plan_code":"standard-example","entitlements_version":1,"created_at":"2026-12-03T15:57:20.499Z","activated_at":null,"suspended_at":null,"first_admin_email":"owner@acme-demo.example","entitlements":{"max_stores":4,"max_terminals":24,"module.pos":true,"module.product_master":true},"open_change_requests":[{"id":"37577161-d56a-4917-b0f9-a1c79f052798","action":"activate","status":"open","requested_by":"b7a1d1c3-33ee-4b13-8d90-bc29a7eb69b7","requested_at":"2026-12-03T15:57:20.499Z","reason_code":null}],"change_request":{"id":"37577161-d56a-4917-b0f9-a1c79f052798","action":"activate","status":"open","requested_by":"b7a1d1c3-33ee-4b13-8d90-bc29a7eb69b7","requested_at":"2026-12-03T15:57:20.499Z","reason_code":null}}
HTTP 201

tenant id: eaea9334-6fa4-4ed7-85aa-0d5e8fbe562e
request id: 37577161-d56a-4917-b0f9-a1c79f052798
-- decision by a second staff member (expect 200)
$ curl -s -w '\nHTTP %{http_code}\n' -X POST http://127.0.0.1:3100/platform/change-requests/37577161-d56a-4917-b0f9-a1c79f052798/decision -H "Authorization: Bearer $BEN" -H 'Content-Type: application/json' -d '{"decision":"approve"}'
{"id":"37577161-d56a-4917-b0f9-a1c79f052798","status":"approved","tenant":{"id":"eaea9334-6fa4-4ed7-85aa-0d5e8fbe562e","status":"active"},"invitation_delivery":"sent"}
HTTP 200

-- decision by the same member (expect 403 SELF_APPROVAL_FORBIDDEN): ben requests a suspension, then decides it
{"id":"1c5cc75d-9928-488f-a86f-905f8549f9bd","tenant_id":"eaea9334-6fa4-4ed7-85aa-0d5e8fbe562e","action":"suspend","status":"open"}

$ curl -s -w '\nHTTP %{http_code}\n' -X POST http://127.0.0.1:3100/platform/change-requests/1c5cc75d-9928-488f-a86f-905f8549f9bd/decision -H "Authorization: Bearer $BEN" -H 'Content-Type: application/json' -d '{"decision":"approve"}'
{"error":{"code":"SELF_APPROVAL_FORBIDDEN","message":"The requester cannot decide their own request"}}
HTTP 403

-- reject the suspension request with the security user so that the tenant stays active
$ curl -s -w '\nHTTP %{http_code}\n' -X POST http://127.0.0.1:3100/platform/change-requests/1c5cc75d-9928-488f-a86f-905f8549f9bd/decision -H "Authorization: Bearer $SEC" -H 'Content-Type: application/json' -d '{"decision":"reject"}'
{"id":"1c5cc75d-9928-488f-a86f-905f8549f9bd","status":"rejected","tenant":{"id":"eaea9334-6fa4-4ed7-85aa-0d5e8fbe562e","status":"active"}}
HTTP 200

-- entitlements: current version, then a first edit and a stale one (expect 200 then 409)
$ curl -s -w '\nHTTP %{http_code}\n' -X PUT http://127.0.0.1:3100/platform/tenants/eaea9334-6fa4-4ed7-85aa-0d5e8fbe562e/entitlements -H "Authorization: Bearer $ANA" -H 'Content-Type: application/json' -d '{"expected_version":1,"values":{"max_stores":5}}'
{"entitlements_version":2,"entitlements":{"max_stores":5,"max_terminals":24,"module.pos":true,"module.product_master":true}}
HTTP 200

$ curl -s -w '\nHTTP %{http_code}\n' -X PUT http://127.0.0.1:3100/platform/tenants/eaea9334-6fa4-4ed7-85aa-0d5e8fbe562e/entitlements -H "Authorization: Bearer $ANA" -H 'Content-Type: application/json' -d '{"expected_version":1,"values":{"max_stores":5}}'
{"error":{"code":"VERSION_CONFLICT","message":"The entitlements changed since they were read"}}
HTTP 409

-- key set
$ curl -s -i http://127.0.0.1:3100/.well-known/jwks.json | sed -E 's/"(n|e)":"[^"]*"/"\1":"..."/g' | cut -c1-160
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: public, max-age=300
x-content-type-options: nosniff
x-correlation-id: 6fd403ce-a63c-46d6-8dbb-8f544c31e9b4
Date: Thu, 03 Dec 2026 15:57:21 GMT
Connection: keep-alive
Keep-Alive: timeout=5
Transfer-Encoding: chunked

{"keys":[{"e":"...","n":"...","alg":"RS256","kid":"k1","kty":"RSA","use":"sig"}]}
-- tenant sign-in with the invitation
invitation file: .local/mailbox/1796313440884-0001.json (token not printed)
{"user_id":"e51158b6-4bf5-4049-af35-f42da9af783b","tenant_id":"eaea9334-6fa4-4ed7-85aa-0d5e8fbe562e","roles":["tenant_admin"]}accept HTTP 201
tenant token length 823
$ curl -s -w '\nHTTP %{http_code}\n' http://127.0.0.1:3100/tenant/self -H "Authorization: Bearer $TT"
{"id":"eaea9334-6fa4-4ed7-85aa-0d5e8fbe562e","alias":"acme-demo","display_name":"Acme Demo","status":"active","country_code":"CL","country_profile_version":1,"entitlements_version":2}
HTTP 200

done part 1
```

Results: staff sign-in 200 (token issued); `POST /platform/tenants` 201; decision by a second staff member 200 (tenant active, `invitation_delivery: sent`); decision by the same member 403 `SELF_APPROVAL_FORBIDDEN`; `PUT .../entitlements` 200 then the same stale version 409 `VERSION_CONFLICT`; `GET /.well-known/jwks.json` 200 with `cache-control: public, max-age=300`; invitation accepted 201, tenant sign-in, `GET /tenant/self` 200.

## A11.3: `npm run relay:once` and `k1Relay` through `serverless invoke local`

The outbox held 2 pending events. `relay:once` published them to `.local/events/k1-events.jsonl`. I then marked them pending again in the database, emptied the file, and invoked the Lambda function. The file written by `k1Relay` is byte-identical to the one written by the command, and a second invocation on the empty outbox returns `published: 0`. The file and the `.local/` folder were removed afterwards.

```
## A11.3 relay: command and k1Relay
ls: .local/events: No such file or directory
$ psql_pending() { docker exec -e PGPASSWORD=postgres_dev_only $(docker ps -qf name=job018-admin-db-1) psql -U postgres -d cc_admin -At -c "$1"; }; psql_pending "select count(*) filter (where published_at is null) as pending, count(*) as total from outbox_event"
2|2

$ npm run relay:once --silent
relay: published 2 event(s)

       2 .local/events/k1-events.jsonl
{"event_id":"966fe18c-dea0-4db8-92a0-0f9b4acf1dfe","event_type":"tenant-activated","tenant_id":"eaea9334-6fa4-4ed7-85aa-0d5e8fbe562e","version":1}
{"event_id":"20251cd6-9062-4745-8af6-73cf981e3aee","event_type":"tenant-entitlements-changed","tenant_id":"eaea9334-6fa4-4ed7-85aa-0d5e8fbe562e","version":2}
-- restore: mark the events pending again and empty the events file, then invoke k1Relay
UPDATE 2
$ npx serverless invoke local -f k1Relay --stage local

Warning: Invalid configuration encountered
  at 'provider.runtime': must be equal to one of the allowed values [dotnet6, go1.x, java21, java17, java11, java8, java8.al2, nodejs14.x, nodejs16.x, nodejs18.x, nodejs20.x, provided, provided.al2, provided.al2023, python3.7, python3.8, python3.9, python3.10, python3.11, ruby2.7, ruby3.2]

Learn more about configuration validation here: http://slss.io/configuration-validation
{
    "published": 2
}

1 deprecation found: run 'serverless doctor' for more details

       2 .local/events/k1-events.jsonl
events file after k1Relay IDENTICAL to the file after npm run relay:once
0
-- empty outbox run (idempotent): invoke again
$ npx serverless invoke local -f k1Relay --stage local

Warning: Invalid configuration encountered
  at 'provider.runtime': must be equal to one of the allowed values [dotnet6, go1.x, java21, java17, java11, java8, java8.al2, nodejs14.x, nodejs16.x, nodejs18.x, nodejs20.x, provided, provided.al2, provided.al2023, python3.7, python3.8, python3.9, python3.10, python3.11, ruby2.7, ruby3.2]

Learn more about configuration validation here: http://slss.io/configuration-validation
{
    "published": 0
}

1 deprecation found: run 'serverless doctor' for more details
```

## A11.4 and A11.5: `invoke local -f api` against the harness, same events

Script: for each case the event is passed to `npx serverless invoke local -f api --stage local --path <event>` and the equivalent request to the harness; status, body and headers are compared. The samples of `events/` were used with a real staff token and real credentials substituted in a copy under `/tmp`.

```
get-tenants (sample, GET with query): invoke local 200 / harness 200; status same; body same; lambda headers subset of harness True
post-staff-token (sample, POST with JSON): invoke local 200 / harness 200; status same; body DIFFERENT; lambda headers subset of harness True
   invoke local body: {"access_token":"<redacted dev token>
   harness body: {"access_token":"<redacted dev token>
options-preflight (sample, OPTIONS): invoke local 405 / harness 204; status DIFFERENT; body DIFFERENT; lambda headers subset of harness False
   invoke local body: {"error":{"code":"METHOD_NOT_ALLOWED","message":"Method not allowed"}}
   harness body: 
401 no token: invoke local 401 / harness 401; status same; body same; lambda headers subset of harness True
   body: {"error":{"code":"UNAUTHENTICATED","message":"A valid bearer token is required"}}
404 unknown path: invoke local 404 / harness 404; status same; body same; lambda headers subset of harness True
   body: {"error":{"code":"NOT_FOUND","message":"Unknown route"}}
405 wrong method: invoke local 405 / harness 405; status same; body same; lambda headers subset of harness True
   body: {"error":{"code":"METHOD_NOT_ALLOWED","message":"Method not allowed"}}
413 body over 1 MiB: invoke local 413 / harness 413; status same; body same; lambda headers subset of harness True
   body: {"error":{"code":"PAYLOAD_TOO_LARGE","message":"The request body is not acceptable"}}
422 validation: invoke local 422 / harness 422; status same; body same; lambda headers subset of harness True
   body: {"error":{"code":"VALIDATION_FAILED","message":"Invalid value for: tenant_alias, password"}}
400 invalid JSON: invoke local 400 / harness 400; status same; body same; lambda headers subset of harness True
   body: {"error":{"code":"INVALID_JSON","message":"The request body is not acceptable"}}
```

- Same status and body in every case except two, both expected:
  - `post-staff-token`: both return 200 with an `access_token`. The tokens differ because every sign-in issues a new token (`jti`, `iat`), so the bodies cannot be byte-equal.
  - `options-preflight`: the harness answers 204 with the CORS headers, the Lambda handler answers 405 `METHOD_NOT_ALLOWED`. This is by design (spec: the harness answers `OPTIONS` from the shared CORS constant). In AWS the HTTP API answers the preflight from `provider.httpApi.cors` and the request never reaches the Lambda. The task text asks for the same result on the preflight; that cannot hold without routing logic in the handler. Recorded as an open question.
- One case per class: 401, 404, 405, 413, 422 (and 400 invalid JSON) give identical status and body on both paths.

## A11.6: restore

Harness stopped (port 3100 free again), `npm run db:reset` run, `.local/` and `.env` removed. The database listing equals the baseline of the step 10 report (`diff` empty).

## A12: E2E with Playwright

N/A. This change builds no user interface in this repository.

## Outcome

- Step 11 status: PASS (one documented difference: the preflight)
- Blocking issues: none
