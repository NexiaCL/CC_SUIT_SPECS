# Step 14 Report - Manual Endpoint Testing with curl

- Date: 2026-12-03
- Change: pos-admin-tenant-lifecycle
- Agent: cc-admin-agent (factory job 005-pos-admin-tenant-lifecycle)
- Repository: `CC_SUIT_ADMIN` worktree, branch `factory/005-pos-admin-tenant-lifecycle`

Every command below was executed by the agent against the real dev server and the Dockerized PostgreSQL; the responses are the real output. Presentation only: JWTs are shown as `<jwt>` and the random part of invitation and refresh tokens as `<random>`. A line `=> <status> OK` means the status equals the expected one (the run counted 0 mismatches, see the summary). Notes on the run:

- The task list names `ana` for "approving her own request". `ana` has only the `sales` role and no `tenant.approve`, so she gets `403 FORBIDDEN`; the self-approval rule itself (`SELF_APPROVAL_FORBIDDEN`) is shown with `sam`, a staff user with the roles `sales` and `support`.
- The dev server creates the first signing key (`k1`, with the audit record `key.rotated`) at startup, so `signing_key` and `platform_audit` hold one row each before the first request.
- Staff tokens last 900 s; the whole run took well under that.

## 14.1 Environment

Database: Dockerized PostgreSQL 16.16 (Compose project `job005-admin`, port 55432), migrated with contexts `schema,reference-data`. Server: `npm run dev` on http://127.0.0.1:3100 (local adapters: file key store, file mailbox, JSON-lines publisher).

```
$ BOOTSTRAP_EMAIL=carla@vendor.example BOOTSTRAP_PASSWORD=<from env> npm run bootstrap:platform-user
bootstrap: created the first staff user b7d88358-ca85-4aad-abc4-ef4a8a8c0612 with role security
```

The command refuses a second run:
```
$ BOOTSTRAP_EMAIL=second@vendor.example BOOTSTRAP_PASSWORD=<from env> npm run bootstrap:platform-user
bootstrap: refused, the bootstrap command refuses to run when a staff user exists
exit code: 1
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/auth/token' -H 'Content-Type: application/json' -d '{"email":"carla@vendor.example","password":"dev-only-staff-pass-1"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: ab499692-8738-45d2-93b9-f7c7e10f0a4b
{"access_token":"<jwt>","token_type":"Bearer","expires_in":900}
=> 200 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/users' -H 'Authorization: Bearer <carla-token>' -H 'Content-Type: application/json' -d '{"email":"ana@vendor.example","password":"dev-only-staff-pass-1","roles":["sales"]}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: e73ec543-6221-4d16-9fdb-4a542018ddd7
{"id":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","email":"ana@vendor.example","roles":["sales"],"status":"active"}
=> 201 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/users' -H 'Authorization: Bearer <carla-token>' -H 'Content-Type: application/json' -d '{"email":"ben@vendor.example","password":"dev-only-staff-pass-1","roles":["support"]}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 9364736f-dc40-4e40-8f9c-d44b3c9ac0db
{"id":"d7f90a4c-61e3-4770-a57e-dd4799a06c88","email":"ben@vendor.example","roles":["support"],"status":"active"}
=> 201 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/users' -H 'Authorization: Bearer <carla-token>' -H 'Content-Type: application/json' -d '{"email":"dora@vendor.example","password":"dev-only-staff-pass-1","roles":["vendor_auditor"]}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: dbd79e58-2602-4e5d-86e4-cf45cdf30414
{"id":"a10de896-9080-4c4b-934c-2de20d85a3ec","email":"dora@vendor.example","roles":["vendor_auditor"],"status":"active"}
=> 201 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/users' -H 'Authorization: Bearer <carla-token>' -H 'Content-Type: application/json' -d '{"email":"sam@vendor.example","password":"dev-only-staff-pass-1","roles":["sales","support"]}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: b0fed757-a517-43d5-b218-4aeb80306f2d
{"id":"cdc29240-1313-4f02-8664-006e7092be1e","email":"sam@vendor.example","roles":["sales","support"],"status":"active"}
=> 201 OK
```

## 14.3 (first part) Staff sign-in for each role

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/auth/token' -H 'Content-Type: application/json' -d '{"email":"ana@vendor.example","password":"dev-only-staff-pass-1"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: bf34f08b-dd16-445e-9216-c3954fd4d76c
{"access_token":"<jwt>","token_type":"Bearer","expires_in":900}
=> 200 OK
```

Claims of the ana token: `{"iss":"cc-suit-admin","sub":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","aud":"platform-admin","roles":["sales"],"iat":1796271393,"exp":1796272293,"jti":"8700c5a4-6e15-41b9-90e5-87660ae53be6","ver":1}`

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/auth/token' -H 'Content-Type: application/json' -d '{"email":"ben@vendor.example","password":"dev-only-staff-pass-1"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: a62aa7cd-8e5b-4f5a-92bb-0a2f94f94fe9
{"access_token":"<jwt>","token_type":"Bearer","expires_in":900}
=> 200 OK
```

Claims of the ben token: `{"iss":"cc-suit-admin","sub":"d7f90a4c-61e3-4770-a57e-dd4799a06c88","aud":"platform-admin","roles":["support"],"iat":1796271393,"exp":1796272293,"jti":"be4b7c6e-0945-4c0e-98b3-6d34a009cf7e","ver":1}`

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/auth/token' -H 'Content-Type: application/json' -d '{"email":"carla@vendor.example","password":"dev-only-staff-pass-1"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 8f3c28c2-ac1f-401c-bd60-40cbb80d73c4
{"access_token":"<jwt>","token_type":"Bearer","expires_in":900}
=> 200 OK
```

Claims of the carla token: `{"iss":"cc-suit-admin","sub":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","aud":"platform-admin","roles":["security"],"iat":1796271393,"exp":1796272293,"jti":"1f4252bc-61ca-47f3-9dc1-348e3caa5436","ver":1}`

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/auth/token' -H 'Content-Type: application/json' -d '{"email":"dora@vendor.example","password":"dev-only-staff-pass-1"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: da07572b-976a-4b50-98a5-38dbd9fa1496
{"access_token":"<jwt>","token_type":"Bearer","expires_in":900}
=> 200 OK
```

Claims of the dora token: `{"iss":"cc-suit-admin","sub":"a10de896-9080-4c4b-934c-2de20d85a3ec","aud":"platform-admin","roles":["vendor_auditor"],"iat":1796271393,"exp":1796272293,"jti":"6e2c4873-aea6-4f7d-ac56-f822e187e4bd","ver":1}`

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/auth/token' -H 'Content-Type: application/json' -d '{"email":"sam@vendor.example","password":"dev-only-staff-pass-1"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: d2dc5d92-c252-41c2-8a85-0ec5a8fd1753
{"access_token":"<jwt>","token_type":"Bearer","expires_in":900}
=> 200 OK
```

Claims of the sam token: `{"iss":"cc-suit-admin","sub":"cdc29240-1313-4f02-8664-006e7092be1e","aud":"platform-admin","roles":["sales","support"],"iat":1796271394,"exp":1796272294,"jti":"d0bd86e8-3c1b-47aa-8b4a-327b7895f48e","ver":1}`

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/auth/token' -H 'Content-Type: application/json' -d '{"email":"ana@vendor.example","password":"wrong-password-123"}'
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: d8025a78-a148-4b06-8e2d-d22e40570a04
{"error":{"code":"INVALID_CREDENTIALS","message":"The credentials are not valid"}}
=> 401 OK
```

## 14.2 GET endpoints

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/.well-known/jwks.json'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: public, max-age=300
x-correlation-id: 7dd1c8cc-eed1-42e4-946c-881df74c70be
{"keys":[{"e":"AQAB","n":"4UeRP3DXPBNqSH4eVaVrwfKKFsuj-LDtFhRJgzuKD3BMqG6DuA43fS98uMIGl0efoX8KEC1v1_qF3LpEsPIM8x9FbpdDJT_Qy5bsOmYli7kXsV-1lDhVUZVs0pyD7KHTZdqdGbwlByV4ZrURhI7ZouhatvABSLBkYG1I-vC3yAvc9_ye-Nyjqo4bp7aFRfj4tusIIU3o9Oy9cLdHNPAvcUxqh5RChTzI90q6SZWpLcUoz4W0kKwvhAGghqZUPi9JfFg62WWejOJYtvai21ErrNLWdC6m1mzy2x4nFuVuGgezleAvCNfggcLxjueyMkJTBrd2vz1s_EWeUp4bv2Au3w","alg":"RS256","kid":"k1","kty":"RSA","use":"sig"}]}
=> 200 OK
```

Private members in the key set (expect none): `[]`; keys listed: `[{"kid":"k1","alg":"RS256","use":"sig"}]`

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/platform/country-profiles' -H 'Authorization: Bearer <ana-token>'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 97bfe6a8-9ca7-4fde-8e72-6548963538c5
{"items":[{"country_code":"CL","version":1,"status":"published"}]}
=> 200 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/platform/tenants' -H 'Authorization: Bearer <carla-token>'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 9cff1d06-2d4b-49e9-bc6c-594446de404b
{"items":[],"next_cursor":null}
=> 200 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/platform/tenants'
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: bfac859c-d45e-4b93-8e49-18c1bb58ecd5
{"error":{"code":"UNAUTHENTICATED","message":"A valid bearer token is required"}}
=> 401 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/nope'
HTTP/1.1 404 Not Found
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 0ab987a3-aae3-40dd-8b84-b7b7268be812
{"error":{"code":"NOT_FOUND","message":"Unknown route"}}
=> 404 OK
```

```
$ curl -s -i -X DELETE 'http://127.0.0.1:3100/platform/tenants' -H 'Authorization: Bearer <carla-token>'
HTTP/1.1 405 Method Not Allowed
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 7cebb0b5-6ba2-429c-ba8e-f3835f972fb1
{"error":{"code":"METHOD_NOT_ALLOWED","message":"Method not allowed"}}
=> 405 OK
```

## 14.3 POST endpoints: creating tenants

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/tenants' -H 'Authorization: Bearer <ana-token>' -H 'X-Correlation-Id: curl-create-acme' -H 'Content-Type: application/json' -d '{"alias":"acme-demo","display_name":"Acme Demo","country_code":"CL","plan_code":"standard-example","first_admin_email":"owner@acme-demo.example"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: curl-create-acme
{"id":"a740fbc9-7624-4723-b154-70269e6b9167","alias":"acme-demo","display_name":"Acme Demo","status":"pending","country_code":"CL","country_profile_version":null,"plan_code":"standard-example","entitlements_version":1,"created_at":"2026-12-03T04:16:34.662Z","activated_at":null,"suspended_at":null,"first_admin_email":"owner@acme-demo.example","entitlements":{"max_stores":4,"max_terminals":24,"module.pos":true,"module.product_master":true},"open_change_requests":[{"id":"427c8bc5-8c85-4e48-86c3-ccfffda49247","action":"activate","status":"open","requested_by":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","requested_at":"2026-12-03T04:16:34.662Z","reason_code":null}],"change_request":{"id":"427c8bc5-8c85-4e48-86c3-ccfffda49247","action":"activate","status":"open","requested_by":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","requested_at":"2026-12-03T04:16:34.662Z","reason_code":null}}
=> 201 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/tenants' -H 'Authorization: Bearer <ben-token>' -H 'Content-Type: application/json' -d '{"alias":"acme-demo2","display_name":"Acme Demo 2","country_code":"CL","plan_code":"standard-example","first_admin_email":"o2@acme-demo.example"}'
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 5374bb3e-565f-4e7d-af13-31f2d6304370
{"error":{"code":"FORBIDDEN","message":"The caller is not allowed to do this"}}
=> 403 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/tenants' -H 'Authorization: Bearer <ana-token>' -H 'Content-Type: application/json' -d '{"alias":"ACME-DEMO","display_name":"Acme Again","country_code":"CL","plan_code":"standard-example","first_admin_email":"again@acme-demo.example"}'
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 3eecf83c-bbc9-44d9-a867-0a39fb11add5
{"error":{"code":"ALIAS_TAKEN","message":"This alias is already used"}}
=> 409 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/tenants' -H 'Authorization: Bearer <ana-token>' -H 'Content-Type: application/json' -d '{"alias":"mx-co","display_name":"Mexico","country_code":"MX","plan_code":"standard-example","first_admin_email":"o@mx.example"}'
HTTP/1.1 422 Unprocessable Entity
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: da426b0b-b113-43d5-9d6c-eefa578d673e
{"error":{"code":"UNKNOWN_COUNTRY_PROFILE","message":"No country profile exists for this country code"}}
=> 422 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/tenants' -H 'Authorization: Bearer <ana-token>' -H 'Content-Type: application/json' -d '{"alias":"A","display_name":"Bad","country_code":"CL","plan_code":"standard-example","first_admin_email":"owner"}'
HTTP/1.1 422 Unprocessable Entity
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 73722ff8-889e-4396-b6e0-612dd13a3121
{"error":{"code":"VALIDATION_FAILED","message":"Invalid value for: alias, first_admin_email"}}
=> 422 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/tenants' -H 'Authorization: Bearer <ana-token>' -H 'Content-Type: application/json' -d '{"alias":"second-co","display_name":"Second Co","country_code":"CL","plan_code":"standard-example","first_admin_email":"owner@second-co.example"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 4ab82408-395a-4f0a-8a69-797ec4b2965a
{"id":"d2a07564-7e48-4f1f-a8ec-cf59c449a444","alias":"second-co","display_name":"Second Co","status":"pending","country_code":"CL","country_profile_version":null,"plan_code":"standard-example","entitlements_version":1,"created_at":"2026-12-03T04:16:34.988Z","activated_at":null,"suspended_at":null,"first_admin_email":"owner@second-co.example","entitlements":{"max_stores":4,"max_terminals":24,"module.pos":true,"module.product_master":true},"open_change_requests":[{"id":"35cc494a-233e-40de-8ea0-35a2caea4f03","action":"activate","status":"open","requested_by":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","requested_at":"2026-12-03T04:16:34.988Z","reason_code":null}],"change_request":{"id":"35cc494a-233e-40de-8ea0-35a2caea4f03","action":"activate","status":"open","requested_by":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","requested_at":"2026-12-03T04:16:34.988Z","reason_code":null}}
=> 201 OK
```

## 14.4 Activation, two-person rule, event and invitation

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/change-requests/35cc494a-233e-40de-8ea0-35a2caea4f03/decision' -H 'Authorization: Bearer <ana-token>' -H 'Content-Type: application/json' -d '{"decision":"approve"}'
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 55fbe770-6540-4fb2-bdc2-118baa450f92
{"error":{"code":"FORBIDDEN","message":"The caller is not allowed to do this"}}
=> 403 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/tenants' -H 'Authorization: Bearer <sam-token>' -H 'Content-Type: application/json' -d '{"alias":"sam-co","display_name":"Sam Co","country_code":"CL","plan_code":"standard-example","first_admin_email":"owner@sam-co.example"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: eaded232-1a3c-4fc5-90cc-cd644bfb8983
{"id":"10ebd47b-8d45-4bf6-b3fa-85a4631fb9ed","alias":"sam-co","display_name":"Sam Co","status":"pending","country_code":"CL","country_profile_version":null,"plan_code":"standard-example","entitlements_version":1,"created_at":"2026-12-03T04:16:35.211Z","activated_at":null,"suspended_at":null,"first_admin_email":"owner@sam-co.example","entitlements":{"max_stores":4,"max_terminals":24,"module.pos":true,"module.product_master":true},"open_change_requests":[{"id":"ad75683b-002c-4ed3-9264-5938f381ed64","action":"activate","status":"open","requested_by":"cdc29240-1313-4f02-8664-006e7092be1e","requested_at":"2026-12-03T04:16:35.211Z","reason_code":null}],"change_request":{"id":"ad75683b-002c-4ed3-9264-5938f381ed64","action":"activate","status":"open","requested_by":"cdc29240-1313-4f02-8664-006e7092be1e","requested_at":"2026-12-03T04:16:35.211Z","reason_code":null}}
=> 201 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/change-requests/ad75683b-002c-4ed3-9264-5938f381ed64/decision' -H 'Authorization: Bearer <sam-token>' -H 'Content-Type: application/json' -d '{"decision":"approve"}'
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: e9b71bdc-27cd-41dd-934e-2d032b8d0e84
{"error":{"code":"SELF_APPROVAL_FORBIDDEN","message":"The requester cannot decide their own request"}}
=> 403 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/change-requests/427c8bc5-8c85-4e48-86c3-ccfffda49247/decision' -H 'Authorization: Bearer <ben-token>' -H 'X-Correlation-Id: curl-activate-acme' -H 'Content-Type: application/json' -d '{"decision":"approve"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: curl-activate-acme
{"id":"427c8bc5-8c85-4e48-86c3-ccfffda49247","status":"approved","tenant":{"id":"a740fbc9-7624-4723-b154-70269e6b9167","status":"active"},"invitation_delivery":"sent"}
=> 200 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/change-requests/427c8bc5-8c85-4e48-86c3-ccfffda49247/decision' -H 'Authorization: Bearer <carla-token>' -H 'Content-Type: application/json' -d '{"decision":"approve"}'
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 972429c8-6110-4357-ae29-fca0cc43e44b
{"error":{"code":"REQUEST_ALREADY_DECIDED","message":"The change request was already decided"}}
=> 409 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/platform/tenants/a740fbc9-7624-4723-b154-70269e6b9167' -H 'Authorization: Bearer <ben-token>'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: be76015f-141f-481f-8eb6-7e76e06c71e5
{"id":"a740fbc9-7624-4723-b154-70269e6b9167","alias":"acme-demo","display_name":"Acme Demo","status":"active","country_code":"CL","country_profile_version":1,"plan_code":"standard-example","entitlements_version":1,"created_at":"2026-12-03T04:16:34.662Z","activated_at":"2026-12-03T04:16:35.350Z","suspended_at":null,"first_admin_email":"owner@acme-demo.example","entitlements":{"max_stores":4,"max_terminals":24,"module.pos":true,"module.product_master":true},"open_change_requests":[]}
=> 200 OK
```

```
$ npm run relay:once
relay: published 1 event(s)
```

The local publisher file (`.local/events/k1-events.jsonl`), one line per published event:
```
{"event_id":"3fe106e1-3854-4376-bfca-4fd69098bf0d","event_type":"tenant-activated","schema_version":1,"tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","version":1,"occurred_at":"2026-12-03T04:16:35.355Z","payload":{"alias":"acme-demo","country_code":"CL","entitlements":{"max_stores":4,"module.pos":true,"max_terminals":24,"module.product_master":true},"entitlements_version":1,"country_profile_version":1}}
```

Published events for acme-demo: 1 (expect 1, type tenant-activated, country_profile_version 1)

The local mailbox (`.local/mailbox/`) holds 1 message(s); the first one:
```
{"to":"owner@acme-demo.example","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","token":"<token hidden here>","expires_at":"2026-12-10T04:16:35.358Z"}
```

## 14.5 Invitation, sign-in, tenant reads, refresh

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/auth/invitations/accept' -H 'Content-Type: application/json' -d '{"token":"a740fbc9-7624-4723-b154-70269e6b9167.<random>","password":"dev-only-owner-pass-1"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: dd60079e-a7e5-4c73-be3c-36f33bd34539
{"user_id":"1526cc44-6ce4-4571-becb-7a1c6e801054","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","roles":["tenant_admin"]}
=> 201 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/auth/invitations/accept' -H 'Content-Type: application/json' -d '{"token":"a740fbc9-7624-4723-b154-70269e6b9167.<random>","password":"dev-only-owner-pass-1"}'
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: ae2eb90a-612e-4f71-9cdd-935ad2710d25
{"error":{"code":"INVITATION_ALREADY_USED","message":"The invitation was already used"}}
=> 409 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/auth/token' -H 'Content-Type: application/json' -d '{"tenant_alias":"acme-demo","email":"owner@acme-demo.example","password":"dev-only-owner-pass-1"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 10feaba8-8f85-404f-91d2-7776be316fce
{"access_token":"<jwt>","token_type":"Bearer","expires_in":900,"refresh_token":"a740fbc9-7624-4723-b154-70269e6b9167.<random>"}
=> 200 OK
```

Claims of the tenant access token: `{"iss":"cc-suit-admin","sub":"1526cc44-6ce4-4571-becb-7a1c6e801054","aud":"cc-suite","roles":["tenant_admin"],"tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","scopes":[{"type":"tenant","id":"a740fbc9-7624-4723-b154-70269e6b9167"}],"iat":1796271399,"exp":1796272299,"jti":"559f06cc-cfd2-4772-b085-23feb879bfe9","ver":1}`

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/auth/token' -H 'Content-Type: application/json' -d '{"tenant_alias":"acme-demo","email":"owner@acme-demo.example","password":"wrong-password-123"}'
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 1ec693c8-d1e7-4ee1-a8f9-cb82720d4510
{"error":{"code":"INVALID_CREDENTIALS","message":"The credentials are not valid"}}
=> 401 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/tenant/self' -H 'Authorization: Bearer <owner-token>'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 21e7f6f0-daa1-4d62-8583-42440ed68329
{"id":"a740fbc9-7624-4723-b154-70269e6b9167","alias":"acme-demo","display_name":"Acme Demo","status":"active","country_code":"CL","country_profile_version":1,"entitlements_version":1}
=> 200 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/tenant/self/entitlements?tenant_id=d2a07564-7e48-4f1f-a8ec-cf59c449a444' -H 'Authorization: Bearer <owner-token>'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 2e86cc6b-7b17-4ff4-bf08-23972b3fb168
{"entitlements_version":1,"entitlements":{"max_stores":4,"max_terminals":24,"module.pos":true,"module.product_master":true}}
=> 200 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/tenant/self' -H 'Authorization: Bearer <ana-token>'
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 2016629d-7d3d-4ffb-af14-93bbeaad433f
{"error":{"code":"UNAUTHENTICATED","message":"A valid bearer token is required"}}
=> 401 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/platform/tenants' -H 'Authorization: Bearer <owner-token>'
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: c82fdb85-6e5d-484e-978e-70d248b598a2
{"error":{"code":"UNAUTHENTICATED","message":"A valid bearer token is required"}}
=> 401 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/auth/refresh' -H 'Content-Type: application/json' -d '{"refresh_token":"a740fbc9-7624-4723-b154-70269e6b9167.<random>"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: d0a01ec0-6ae5-443b-b98a-1afe1c675a2c
{"access_token":"<jwt>","token_type":"Bearer","expires_in":900,"refresh_token":"a740fbc9-7624-4723-b154-70269e6b9167.<random>"}
=> 200 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/auth/refresh' -H 'Content-Type: application/json' -d '{"refresh_token":"a740fbc9-7624-4723-b154-70269e6b9167.<random>"}'
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 2bc8e62e-717f-46cd-bde2-ef1b08484cad
{"error":{"code":"INVALID_REFRESH_TOKEN","message":"The refresh token is not valid"}}
=> 401 OK
```

## 14.6 PUT: entitlement edit (optimistic version)

```
$ curl -s -i -X PUT 'http://127.0.0.1:3100/platform/tenants/a740fbc9-7624-4723-b154-70269e6b9167/entitlements' -H 'Authorization: Bearer <ana-token>' -H 'Content-Type: application/json' -d '{"expected_version":1,"values":{"max_stores":5}}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 39e53822-b847-4e4e-8f31-4ee807a70ee8
{"entitlements_version":2,"entitlements":{"max_stores":5,"max_terminals":24,"module.pos":true,"module.product_master":true}}
=> 200 OK
```

```
$ curl -s -i -X PUT 'http://127.0.0.1:3100/platform/tenants/a740fbc9-7624-4723-b154-70269e6b9167/entitlements' -H 'Authorization: Bearer <ana-token>' -H 'Content-Type: application/json' -d '{"expected_version":1,"values":{"max_stores":5}}'
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: fb573b3b-9a1d-40ce-a568-c596ec71f6ee
{"error":{"code":"VERSION_CONFLICT","message":"The entitlements changed since they were read"}}
=> 409 OK
```

```
$ curl -s -i -X PUT 'http://127.0.0.1:3100/platform/tenants/a740fbc9-7624-4723-b154-70269e6b9167/entitlements' -H 'Authorization: Bearer <ana-token>' -H 'Content-Type: application/json' -d '{"expected_version":2,"values":{"max_warehouses":3}}'
HTTP/1.1 422 Unprocessable Entity
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: f6f85b6a-9630-4657-9d5b-488dc1449b22
{"error":{"code":"UNKNOWN_ENTITLEMENT","message":"Unknown entitlement key: max_warehouses"}}
=> 422 OK
```

```
$ curl -s -i -X PUT 'http://127.0.0.1:3100/platform/tenants/a740fbc9-7624-4723-b154-70269e6b9167/entitlements' -H 'Authorization: Bearer <dora-token>' -H 'Content-Type: application/json' -d '{"expected_version":2,"values":{"max_stores":6}}'
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: d2ebf390-92bc-4252-847b-32828343fb3c
{"error":{"code":"FORBIDDEN","message":"The caller is not allowed to do this"}}
=> 403 OK
```

```
$ curl -s -i -X PUT 'http://127.0.0.1:3100/platform/tenants/a740fbc9-7624-4723-b154-70269e6b9167/entitlements' -H 'Authorization: Bearer <ana-token>' -H 'Content-Type: application/json' -d '{"expected_version":2,"values":{"max_stores":4}}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 395747dd-76d3-470a-8ef5-b1f4b3473242
{"entitlements_version":3,"entitlements":{"max_stores":4,"max_terminals":24,"module.pos":true,"module.product_master":true}}
=> 200 OK
```

The edit and its restoration are audited and published; audit and outbox are append-only, so the cleanup of these rows is the database reset of task 14.9.

## 14.7 Suspension, K1 pull, reinstatement

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/tenants/a740fbc9-7624-4723-b154-70269e6b9167/change-requests' -H 'Authorization: Bearer <ben-token>' -H 'Content-Type: application/json' -d '{"action":"suspend","reason_code":"NON_PAYMENT_NOTICE"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 0a05483a-c60f-4920-8b3a-9ca4b6f548d1
{"id":"1f4ed078-25a9-4c24-9290-644769c6b028","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","action":"suspend","status":"open"}
=> 201 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/change-requests/1f4ed078-25a9-4c24-9290-644769c6b028/decision' -H 'Authorization: Bearer <carla-token>' -H 'Content-Type: application/json' -d '{"decision":"approve"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: e8ea705a-74e6-4e28-b66c-c63be4a12701
{"id":"1f4ed078-25a9-4c24-9290-644769c6b028","status":"approved","tenant":{"id":"a740fbc9-7624-4723-b154-70269e6b9167","status":"suspended"}}
=> 200 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/auth/refresh' -H 'Content-Type: application/json' -d '{"refresh_token":"a740fbc9-7624-4723-b154-70269e6b9167.<random>"}'
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: f4533ce6-5b35-43af-96e1-630b03b7046e
{"error":{"code":"TENANT_SUSPENDED","message":"The tenant is suspended"}}
=> 403 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/auth/token' -H 'Content-Type: application/json' -d '{"tenant_alias":"acme-demo","email":"owner@acme-demo.example","password":"dev-only-owner-pass-1"}'
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: edf3174b-016d-4855-af7b-7c7e5154eece
{"error":{"code":"TENANT_SUSPENDED","message":"The tenant is suspended"}}
=> 403 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/k1/tenants/a740fbc9-7624-4723-b154-70269e6b9167' -H 'X-Service-Key: dev-only-k1-service-key-change-me'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: ab15a14c-7b00-4b5c-a59d-9626dcce1acc
{"id":"a740fbc9-7624-4723-b154-70269e6b9167","alias":"acme-demo","status":"suspended","country_code":"CL","country_profile_version":1,"entitlements":{"max_stores":4,"max_terminals":24,"module.pos":true,"module.product_master":true},"entitlements_version":3,"last_event_version":4}
=> 200 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/k1/tenants/a740fbc9-7624-4723-b154-70269e6b9167' -H 'X-Service-Key: not-the-key'
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: a86a2cf4-2a97-4385-9df8-8ced0043893a
{"error":{"code":"UNAUTHENTICATED","message":"A valid service key is required"}}
=> 401 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/k1/tenants'
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: ef334c16-1d28-40ab-8d9a-e1a7cacee25c
{"error":{"code":"UNAUTHENTICATED","message":"A valid service key is required"}}
=> 401 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/k1/tenants' -H 'X-Service-Key: dev-only-k1-service-key-change-me'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 6c1185f1-6d2c-4c11-bb0a-ba75c25bfe5d
{"items":[{"id":"a740fbc9-7624-4723-b154-70269e6b9167","alias":"acme-demo","status":"suspended","country_code":"CL","country_profile_version":1,"entitlements":{"max_stores":4,"max_terminals":24,"module.pos":true,"module.product_master":true},"entitlements_version":3,"last_event_version":4}],"next_cursor":null}
=> 200 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/tenants/a740fbc9-7624-4723-b154-70269e6b9167/change-requests' -H 'Authorization: Bearer <ben-token>' -H 'Content-Type: application/json' -d '{"action":"reinstate"}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: d6305d00-7dfd-47f0-bade-a59298788423
{"id":"a74874e0-5869-4ab8-9b9a-6d8414be6f96","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","action":"reinstate","status":"open"}
=> 201 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/change-requests/a74874e0-5869-4ab8-9b9a-6d8414be6f96/decision' -H 'Authorization: Bearer <carla-token>' -H 'Content-Type: application/json' -d '{"decision":"approve"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 20b0f4eb-da1e-4625-90e5-2811a9f34042
{"id":"a74874e0-5869-4ab8-9b9a-6d8414be6f96","status":"approved","tenant":{"id":"a740fbc9-7624-4723-b154-70269e6b9167","status":"active"}}
=> 200 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/auth/refresh' -H 'Content-Type: application/json' -d '{"refresh_token":"a740fbc9-7624-4723-b154-70269e6b9167.<random>"}'
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: cff60a7f-97a7-4e26-929e-662a17916ab6
{"error":{"code":"INVALID_REFRESH_TOKEN","message":"The refresh token is not valid"}}
=> 401 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/auth/token' -H 'Content-Type: application/json' -d '{"tenant_alias":"acme-demo","email":"owner@acme-demo.example","password":"dev-only-owner-pass-1"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 713cb80c-f4d7-40b7-ac19-bf3f627fd6e8
{"access_token":"<jwt>","token_type":"Bearer","expires_in":900,"refresh_token":"a740fbc9-7624-4723-b154-70269e6b9167.<random>"}
=> 200 OK
```

```
$ npm run relay:once
relay: published 4 event(s)
```

Event versions published for acme-demo, in file order: `[1,"tenant-activated"] [2,"tenant-entitlements-changed"] [3,"tenant-entitlements-changed"] [4,"tenant-suspended"] [5,"tenant-reinstated"] `

## 14.8 K6 support grant and the audit

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/support-grants' -H 'Authorization: Bearer <ben-token>' -H 'Content-Type: application/json' -d '{"tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","scope":["read:tenant-config"],"reason":"Investigate ticket 123","duration_seconds":3600}'
HTTP/1.1 201 Created
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: eb200eeb-f936-4ddd-8f2a-740c331540a7
{"id":"e0663b6b-a299-4d1e-93cd-d988133079fc","status":"requested","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","scope":["read:tenant-config"],"duration_seconds":3600}
=> 201 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/support-grants/e0663b6b-a299-4d1e-93cd-d988133079fc/decision' -H 'Authorization: Bearer <ben-token>' -H 'Content-Type: application/json' -d '{"decision":"approve"}'
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 925052aa-d42e-42df-8320-38e7faca1017
{"error":{"code":"SELF_APPROVAL_FORBIDDEN","message":"The requester cannot approve their own grant"}}
=> 403 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/support-grants/e0663b6b-a299-4d1e-93cd-d988133079fc/decision' -H 'Authorization: Bearer <carla-token>' -H 'Content-Type: application/json' -d '{"decision":"approve"}'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 1d5d644f-ded9-43ea-9fb2-f758143cea91
{"id":"e0663b6b-a299-4d1e-93cd-d988133079fc","status":"approved","token":"<jwt>","expires_at":"2026-12-03T05:16:44.000Z"}
=> 200 OK
```

Grant token payload: `{"grant_id":"e0663b6b-a299-4d1e-93cd-d988133079fc","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","scope":["read:tenant-config"],"sub":"d7f90a4c-61e3-4770-a57e-dd4799a06c88","approved_by":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","iat":1796271404,"exp":1796275004}`

Verification with the published key set (node crypto, not our code): `{"typ":"support-grant+jwt","kid":"k1","signature_verifies_with_published_key":true}`

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/support-grants/e0663b6b-a299-4d1e-93cd-d988133079fc/revoke' -H 'Authorization: Bearer <carla-token>'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 14c59116-f90d-4187-a00f-70f13f0f7b66
{"id":"e0663b6b-a299-4d1e-93cd-d988133079fc","status":"revoked"}
=> 200 OK
```

```
$ curl -s -i -X POST 'http://127.0.0.1:3100/platform/support-grants/e0663b6b-a299-4d1e-93cd-d988133079fc/revoke' -H 'Authorization: Bearer <carla-token>'
HTTP/1.1 409 Conflict
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: 5db1719f-8d11-4c07-9896-d7dcb44c7f13
{"error":{"code":"INVALID_TRANSITION","message":"Only an approved grant can be revoked"}}
=> 409 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/platform/audit?limit=100' -H 'Authorization: Bearer <carla-token>'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: c2ebc366-c5df-479b-82fb-3e45ecf2b255
{"items":[{"id":"a6b769d6-972b-44db-bc06-20faac3949d0","occurred_at":"2026-12-03T04:16:45.104Z","actor_id":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","actor_type":"staff","action":"grant.revoked","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"support_access_grant","target_id":"e0663b6b-a299-4d1e-93cd-d988133079fc","reason":null,"changes":{"status":{"new":"revoked","old":"approved"}},"correlation_id":"14c59116-f90d-4187-a00f-70f13f0f7b66","tenant_visible":true},{"id":"cddff5ef-6524-4a34-a26c-9c8ce3b227af","occurred_at":"2026-12-03T04:16:44.762Z","actor_id":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","actor_type":"staff","action":"grant.approved","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"support_access_grant","target_id":"e0663b6b-a299-4d1e-93cd-d988133079fc","reason":null,"changes":{"status":{"new":"approved","old":"requested"},"expires_at":{"new":"2026-12-03T05:16:44.000Z","old":null}},"correlation_id":"1d5d644f-ded9-43ea-9fb2-f758143cea91","tenant_visible":true},{"id":"0f9018a8-d83a-42fd-8055-2caa7de991a2","occurred_at":"2026-12-03T04:16:44.648Z","actor_id":"d7f90a4c-61e3-4770-a57e-dd4799a06c88","actor_type":"staff","action":"grant.self_approval_denied","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"support_access_grant","target_id":"e0663b6b-a299-4d1e-93cd-d988133079fc","reason":null,"changes":{},"correlation_id":"925052aa-d42e-42df-8320-38e7faca1017","tenant_visible":true},{"id":"ed7cfe80-5489-4033-a164-c8635456de69","occurred_at":"2026-12-03T04:16:44.551Z","actor_id":"d7f90a4c-61e3-4770-a57e-dd4799a06c88","actor_type":"staff","action":"grant.requested","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"support_access_grant","target_id":"e0663b6b-a299-4d1e-93cd-d988133079fc","reason":"Investigate ticket 123","changes":{"scope":{"new":["read:tenant-config"],"old":null},"duration_seconds":{"new":3600,"old":null}},"correlation_id":"eb200eeb-f936-4ddd-8f2a-740c331540a7","tenant_visible":true},{"id":"0842e40a-c4f9-4801-84a1-95c63a187cb6","occurred_at":"2026-12-03T04:16:40.926Z","actor_id":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","actor_type":"staff","action":"tenant.reinstated","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"tenant","target_id":"a740fbc9-7624-4723-b154-70269e6b9167","reason":null,"changes":{"status":{"new":"active","old":"suspended"}},"correlation_id":"20b0f4eb-da1e-4625-90e5-2811a9f34042","tenant_visible":false},{"id":"08554053-0daa-4af8-92ef-42691d3bad5d","occurred_at":"2026-12-03T04:16:40.921Z","actor_id":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","actor_type":"staff","action":"change_request.approved","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"change_request","target_id":"a74874e0-5869-4ab8-9b9a-6d8414be6f96","reason":null,"changes":{"status":{"new":"approved","old":"open"}},"correlation_id":"20b0f4eb-da1e-4625-90e5-2811a9f34042","tenant_visible":false},{"id":"e65db513-c682-4036-b3ff-586c4b6155da","occurred_at":"2026-12-03T04:16:40.830Z","actor_id":"d7f90a4c-61e3-4770-a57e-dd4799a06c88","actor_type":"staff","action":"change_request.opened","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"change_request","target_id":"a74874e0-5869-4ab8-9b9a-6d8414be6f96","reason":null,"changes":{"action":{"new":"reinstate","old":null}},"correlation_id":"d6305d00-7dfd-47f0-bade-a59298788423","tenant_visible":false},{"id":"080d835d-5d81-4730-b796-9331ce9a800d","occurred_at":"2026-12-03T04:16:40.295Z","actor_id":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","actor_type":"staff","action":"tenant.suspended","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"tenant","target_id":"a740fbc9-7624-4723-b154-70269e6b9167","reason":null,"changes":{"status":{"new":"suspended","old":"active"},"reason_code":{"new":"NON_PAYMENT_NOTICE","old":null}},"correlation_id":"e8ea705a-74e6-4e28-b66c-c63be4a12701","tenant_visible":false},{"id":"9fdad802-6439-4e4c-9d48-48d1aae20b1e","occurred_at":"2026-12-03T04:16:40.287Z","actor_id":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","actor_type":"staff","action":"change_request.approved","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"change_request","target_id":"1f4ed078-25a9-4c24-9290-644769c6b028","reason":null,"changes":{"status":{"new":"approved","old":"open"}},"correlation_id":"e8ea705a-74e6-4e28-b66c-c63be4a12701","tenant_visible":false},{"id":"fd0ecb3e-b537-478d-b4a4-db999de64fb1","occurred_at":"2026-12-03T04:16:40.194Z","actor_id":"d7f90a4c-61e3-4770-a57e-dd4799a06c88","actor_type":"staff","action":"change_request.opened","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"change_request","target_id":"1f4ed078-25a9-4c24-9290-644769c6b028","reason":null,"changes":{"action":{"new":"suspend","old":null}},"correlation_id":"0a05483a-c60f-4920-8b3a-9ca4b6f548d1","tenant_visible":false},{"id":"54b77a49-7f8c-4eb9-a099-bde5354d1245","occurred_at":"2026-12-03T04:16:40.113Z","actor_id":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","actor_type":"staff","action":"entitlements.edited","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"tenant","target_id":"a740fbc9-7624-4723-b154-70269e6b9167","reason":null,"changes":{"max_stores":{"new":4,"old":5}},"correlation_id":"395747dd-76d3-470a-8ef5-b1f4b3473242","tenant_visible":false},{"id":"813de21d-a7b2-4cd6-a690-68ecea23ea24","occurred_at":"2026-12-03T04:16:39.836Z","actor_id":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","actor_type":"staff","action":"entitlements.edited","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"tenant","target_id":"a740fbc9-7624-4723-b154-70269e6b9167","reason":null,"changes":{"max_stores":{"new":5,"old":4}},"correlation_id":"39e53822-b847-4e4e-8f31-4ee807a70ee8","tenant_visible":false},{"id":"98fb87ad-9ad8-4d9c-b537-df2fd8c1dbcf","occurred_at":"2026-12-03T04:16:38.808Z","actor_id":"1526cc44-6ce4-4571-becb-7a1c6e801054","actor_type":"system","action":"invitation.accepted","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"invitation","target_id":"143c8ea0-212a-4f05-bf79-7478a56a75c2","reason":null,"changes":{"status":{"new":"accepted","old":"pending"}},"correlation_id":"dd60079e-a7e5-4c73-be3c-36f33bd34539","tenant_visible":false},{"id":"7be4c111-fbf9-423c-86b7-e04d919813da","occurred_at":"2026-12-03T04:16:35.363Z","actor_id":"d7f90a4c-61e3-4770-a57e-dd4799a06c88","actor_type":"staff","action":"tenant.activated","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"tenant","target_id":"a740fbc9-7624-4723-b154-70269e6b9167","reason":null,"changes":{"status":{"new":"active","old":"pending"},"country_profile_version":{"new":1,"old":null}},"correlation_id":"curl-activate-acme","tenant_visible":false},{"id":"9a383653-4acf-4007-b746-27630267ce45","occurred_at":"2026-12-03T04:16:35.362Z","actor_id":"d7f90a4c-61e3-4770-a57e-dd4799a06c88","actor_type":"staff","action":"invitation.issued","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"invitation","target_id":"143c8ea0-212a-4f05-bf79-7478a56a75c2","reason":null,"changes":{"status":{"new":"pending","old":null},"expires_at":{"new":"2026-12-10T04:16:35.358Z","old":null}},"correlation_id":"curl-activate-acme","tenant_visible":false},{"id":"c79b4ded-df63-475e-ba30-0f4ca2d07b9e","occurred_at":"2026-12-03T04:16:35.349Z","actor_id":"d7f90a4c-61e3-4770-a57e-dd4799a06c88","actor_type":"staff","action":"change_request.approved","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"change_request","target_id":"427c8bc5-8c85-4e48-86c3-ccfffda49247","reason":null,"changes":{"status":{"new":"approved","old":"open"}},"correlation_id":"curl-activate-acme","tenant_visible":false},{"id":"77f1ea7b-2667-4b16-9d1c-5a8837e7e076","occurred_at":"2026-12-03T04:16:35.289Z","actor_id":"cdc29240-1313-4f02-8664-006e7092be1e","actor_type":"staff","action":"change_request.self_approval_denied","tenant_id":"10ebd47b-8d45-4bf6-b3fa-85a4631fb9ed","target_type":"change_request","target_id":"ad75683b-002c-4ed3-9264-5938f381ed64","reason":null,"changes":{},"correlation_id":"e9b71bdc-27cd-41dd-934e-2d032b8d0e84","tenant_visible":false},{"id":"7288dc4c-a809-462e-ba3e-fd0da85369a5","occurred_at":"2026-12-03T04:16:35.220Z","actor_id":"cdc29240-1313-4f02-8664-006e7092be1e","actor_type":"staff","action":"change_request.opened","tenant_id":"10ebd47b-8d45-4bf6-b3fa-85a4631fb9ed","target_type":"change_request","target_id":"ad75683b-002c-4ed3-9264-5938f381ed64","reason":null,"changes":{"action":{"new":"activate","old":null}},"correlation_id":"eaded232-1a3c-4fc5-90cc-cd644bfb8983","tenant_visible":false},{"id":"305a17bd-f6c8-4d93-b203-8ca98a675ff6","occurred_at":"2026-12-03T04:16:35.219Z","actor_id":"cdc29240-1313-4f02-8664-006e7092be1e","actor_type":"staff","action":"tenant.created","tenant_id":"10ebd47b-8d45-4bf6-b3fa-85a4631fb9ed","target_type":"tenant","target_id":"10ebd47b-8d45-4bf6-b3fa-85a4631fb9ed","reason":null,"changes":{"status":{"new":"pending","old":null},"plan_code":{"new":"standard-example","old":null},"country_code":{"new":"CL","old":null}},"correlation_id":"eaded232-1a3c-4fc5-90cc-cd644bfb8983","tenant_visible":false},{"id":"1084e1e5-290d-45b2-8096-51b6da05b8f5","occurred_at":"2026-12-03T04:16:35.004Z","actor_id":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","actor_type":"staff","action":"change_request.opened","tenant_id":"d2a07564-7e48-4f1f-a8ec-cf59c449a444","target_type":"change_request","target_id":"35cc494a-233e-40de-8ea0-35a2caea4f03","reason":null,"changes":{"action":{"new":"activate","old":null}},"correlation_id":"4ab82408-395a-4f0a-8a69-797ec4b2965a","tenant_visible":false},{"id":"37af1565-200b-4540-8e65-598caab31809","occurred_at":"2026-12-03T04:16:35.000Z","actor_id":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","actor_type":"staff","action":"tenant.created","tenant_id":"d2a07564-7e48-4f1f-a8ec-cf59c449a444","target_type":"tenant","target_id":"d2a07564-7e48-4f1f-a8ec-cf59c449a444","reason":null,"changes":{"status":{"new":"pending","old":null},"plan_code":{"new":"standard-example","old":null},"country_code":{"new":"CL","old":null}},"correlation_id":"4ab82408-395a-4f0a-8a69-797ec4b2965a","tenant_visible":false},{"id":"7c286dd8-91c6-4b00-960f-dc383fd4bf0e","occurred_at":"2026-12-03T04:16:34.676Z","actor_id":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","actor_type":"staff","action":"change_request.opened","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"change_request","target_id":"427c8bc5-8c85-4e48-86c3-ccfffda49247","reason":null,"changes":{"action":{"new":"activate","old":null}},"correlation_id":"curl-create-acme","tenant_visible":false},{"id":"c839fcba-62ba-4d79-95dc-ee35da49fc56","occurred_at":"2026-12-03T04:16:34.674Z","actor_id":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","actor_type":"staff","action":"tenant.created","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"tenant","target_id":"a740fbc9-7624-4723-b154-70269e6b9167","reason":null,"changes":{"status":{"new":"pending","old":null},"plan_code":{"new":"standard-example","old":null},"country_code":{"new":"CL","old":null}},"correlation_id":"curl-create-acme","tenant_visible":false},{"id":"90f32bb0-df0b-4f9a-ba6a-144eaeccb21a","occurred_at":"2026-12-03T04:16:34.243Z","actor_id":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","actor_type":"staff","action":"staff.signin_failed","tenant_id":null,"target_type":"platform_user","target_id":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","reason":null,"changes":{},"correlation_id":"d8025a78-a148-4b06-8e2d-d22e40570a04","tenant_visible":false},{"id":"be2bcc35-67b7-4b7e-9f0c-3066dd2276ec","occurred_at":"2026-12-03T04:16:33.213Z","actor_id":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","actor_type":"staff","action":"platform_user.created","tenant_id":null,"target_type":"platform_user","target_id":"cdc29240-1313-4f02-8664-006e7092be1e","reason":null,"changes":{"roles":{"new":["sales","support"],"old":null}},"correlation_id":"b0fed757-a517-43d5-b218-4aeb80306f2d","tenant_visible":false},{"id":"00d27a38-f5f1-49ab-b369-30f14c3e7669","occurred_at":"2026-12-03T04:16:33.111Z","actor_id":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","actor_type":"staff","action":"platform_user.created","tenant_id":null,"target_type":"platform_user","target_id":"a10de896-9080-4c4b-934c-2de20d85a3ec","reason":null,"changes":{"roles":{"new":["vendor_auditor"],"old":null}},"correlation_id":"dbd79e58-2602-4e5d-86e4-cf45cdf30414","tenant_visible":false},{"id":"72fd307a-0423-4229-8bce-a23ae64b0725","occurred_at":"2026-12-03T04:16:32.999Z","actor_id":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","actor_type":"staff","action":"platform_user.created","tenant_id":null,"target_type":"platform_user","target_id":"d7f90a4c-61e3-4770-a57e-dd4799a06c88","reason":null,"changes":{"roles":{"new":["support"],"old":null}},"correlation_id":"9364736f-dc40-4e40-8f9c-d44b3c9ac0db","tenant_visible":false},{"id":"160de608-1713-4e8c-ad6f-98d59ed38775","occurred_at":"2026-12-03T04:16:32.899Z","actor_id":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","actor_type":"staff","action":"platform_user.created","tenant_id":null,"target_type":"platform_user","target_id":"b3a6d2c7-5a86-4c51-ab1e-8c2fd4a72a18","reason":null,"changes":{"roles":{"new":["sales"],"old":null}},"correlation_id":"e73ec543-6221-4d16-9fdb-4a542018ddd7","tenant_visible":false},{"id":"4ada9039-366d-40f9-a8eb-5ee8dd405e2c","occurred_at":"2026-12-03T04:16:29.671Z","actor_id":null,"actor_type":"system","action":"platform_user.bootstrapped","tenant_id":null,"target_type":"platform_user","target_id":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","reason":null,"changes":{"roles":{"new":["security"],"old":null}},"correlation_id":"bootstrap-2f26b2a8-4360-4fcb-b436-ab9218e59efa","tenant_visible":false},{"id":"0a2ab9fb-84a8-403d-bdc5-4de08ff67f8f","occurred_at":"2026-12-03T04:16:08.269Z","actor_id":null,"actor_type":"system","action":"key.rotated","tenant_id":null,"target_type":"signing_key","target_id":"k1","reason":null,"changes":{"active_kid":{"new":"k1","old":null}},"correlation_id":"keys-2509003f-5bc0-43f1-8437-778118a999c4","tenant_visible":false}],"next_cursor":null}
=> 200 OK
```

Audit actions in order (oldest last, newest first as served): `["grant.revoked","grant.approved","grant.self_approval_denied","grant.requested","tenant.reinstated","change_request.approved","change_request.opened","tenant.suspended","change_request.approved","change_request.opened","entitlements.edited","entitlements.edited","invitation.accepted","tenant.activated","invitation.issued","change_request.approved","change_request.self_approval_denied","change_request.opened","tenant.created","change_request.opened","tenant.created","change_request.opened","tenant.created","staff.signin_failed","platform_user.created","platform_user.created","platform_user.created","platform_user.created","platform_user.bootstrapped","key.rotated"]`

Secret scan of the audit response: occurrences of the staff password `0`, the owner password `0`, an email address `0`, the invitation random part `0`, a JWT `0`, a private key marker `0`

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/platform/audit' -H 'Authorization: Bearer <ana-token>'
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: dd53a636-c472-4b94-a708-a58182672169
{"error":{"code":"FORBIDDEN","message":"The caller is not allowed to do this"}}
=> 403 OK
```

```
$ curl -s -i -X GET 'http://127.0.0.1:3100/platform/audit?action=grant.revoked' -H 'Authorization: Bearer <dora-token>'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-correlation-id: b2c22a3c-407e-44f1-ba00-8883cf936961
{"items":[{"id":"a6b769d6-972b-44db-bc06-20faac3949d0","occurred_at":"2026-12-03T04:16:45.104Z","actor_id":"b7d88358-ca85-4aad-abc4-ef4a8a8c0612","actor_type":"staff","action":"grant.revoked","tenant_id":"a740fbc9-7624-4723-b154-70269e6b9167","target_type":"support_access_grant","target_id":"e0663b6b-a299-4d1e-93cd-d988133079fc","reason":null,"changes":{"status":{"new":"revoked","old":"approved"}},"correlation_id":"14c59116-f90d-4187-a00f-70f13f0f7b66","tenant_visible":true}],"next_cursor":null}
=> 200 OK
```

## Summary

Mismatches between expected and actual status: **0**

## 14.9 Restore

```
$ pkill -f dist/scripts/dev-server.js        # stop the dev server (port 3100 free afterwards)
$ npm run db:reset                            # drop and recreate cc_admin, re-apply contexts schema,reference-data
$ rm -rf .local dist .env                     # issuer key, mailbox, event file, build output, local env file
```

State before the restore (rows left by the run): `change_request` 5, `identity_user` 1, `invitation` 1, `outbox_event` 5, `platform_audit` 30, `platform_user` 5, `platform_user_role` 6, `refresh_token` 3, `signing_key` 1, `support_access_grant` 1, `tenant` 3, `tenant_entitlement` 12.

State after the restore, compared with the baseline of step 13.1 (`diff` empty): `country_profile` 1, `entitlement_definition` 4, `plan` 1, `plan_entitlement` 4, every other table 0, `databasechangelog` 16 rows (contexts `reference-data,schema`), roles `admin_app_platform`, `admin_app_tenant`, `admin_migrator`. `git status` shows no `.env`, `.local` or key file.

## 15.1 Playwright E2E

Not applicable: this change has no user interface (the admin web application is outside increment 1.0).

## Outcome
- Step 14 status: PASS
- Blocking issues: none

## Rework round 2 curl checks

Run against the dev server on 127.0.0.1:3100 and a fresh Dockerized database (project `job005-admin-r2`, port 55432), throwaway passwords, real output (ids shortened).

| Check | Command (summary) | Result |
|---|---|---|
| Accept with atomic audit | `POST /auth/invitations/accept` for `acme-one` | `201 {"user_id":"<id>","tenant_id":"...","roles":["tenant_admin"]}`; `GET /platform/audit?action=invitation.accepted` as security returns one record, actor_type `system`, changes `{status: {old: pending, new: accepted}}` |
| Reissue after acceptance | `POST /platform/tenants/<id>/invitations` as sales | `409 {"error":{"code":"INVITATION_ALREADY_ACCEPTED",...}}`; mailbox stayed at 1 message |
| Disabled staff | `UPDATE platform_user SET status='disabled'` for sales, then `GET /platform/tenants` with her earlier token | `401`; support token `200`; her sign-in `401`; after re-enable the same token `200` |
| Audit failure | `REVOKE INSERT ON platform_audit FROM admin_app_tenant`, accept for `acme-two` | `500 INTERNAL_ERROR`; 0 users, invitation `pending`; after `GRANT` the same token accepts with `201` |

The dev log held no password or key marker (0 matches). Server stopped, containers and volume removed, temporary files deleted.
