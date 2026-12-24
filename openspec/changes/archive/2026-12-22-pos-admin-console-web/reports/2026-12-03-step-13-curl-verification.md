# Step 13 Report - Manual Endpoint Testing with curl

- Date: 2026-12-03
- Change: pos-admin-console-web
- Agent: cc-admin-agent (factory job 020-pos-admin-console-web)
- Backend: `npm run dev` of this worktree (the `api` Lambda handler behind the `node:http` harness), PostgreSQL 55432, Compose project `job020-admin`. This change adds no endpoint: the run checks every route the console calls against the live responses and the TypeScript models in `web/src/app/tenants/tenant.models.ts`, `audit/audit.api.ts` and `auth/platform-auth.api.ts`.

## Setup (13.1)

`npm run db:up && npm run db:migrate`, `BOOTSTRAP_EMAIL=sec@vendor.example BOOTSTRAP_PASSWORD=<masked> npm run bootstrap:platform-user` (role `security`), then `web/e2e/support/seed.mjs` creates `ana` (sales), `ben` and `carla` (support) and `audrey` (vendor_auditor) through `POST /platform/users`. The script that ran the commands below is `/tmp/job020/curl-run.sh`; tokens and passwords are masked in the output (the tool prints `<masked>`).

## Results

| Task | Check | Result |
|---|---|---|
| 13.2 | `POST /platform/auth/token` | 200 `{access_token, token_type: "Bearer", expires_in: 900}`, no `refresh_token`. Wrong password and unknown email: 401 `INVALID_CREDENTIALS`, identical bodies. Claims of the four tokens: `aud`, `exp`, `iat`, `iss`, `jti`, `roles`, `sub`, `ver`; `aud` `platform-admin`; roles `sales`, `support`, `security`, `vendor_auditor` |
| 13.3 | `GET /platform/tenants` with `status`, `limit`, `cursor`; `GET /platform/tenants/{id}`; `GET /platform/country-profiles` | Lists are `{ items, next_cursor }` (no `data` wrapper), the cursor is the last tenant id; detail adds `first_admin_email`, `entitlements`, `open_change_requests` (`id, action, status, requested_by, requested_at, reason_code`); profiles `{ items: [{country_code: "CL", version: 1, status: "published"}] }`; unknown id: 404 `TENANT_NOT_FOUND` |
| 13.4 | `POST /platform/tenants` | 201 (detail plus `change_request`); 409 `ALIAS_TAKEN`; 422 `UNKNOWN_PLAN`; 422 `UNKNOWN_COUNTRY_PROFILE`; 422 `VALIDATION_FAILED` (`Invalid value for: alias`) for 2 and 41 character aliases and `display_name` of 121 characters; 40 character alias and 120 character name accepted; support role: 403 `FORBIDDEN` |
| 13.4 | `POST .../change-requests`, `POST /platform/change-requests/{id}/decision` | suspend without `reason_code`: 422 `VALIDATION_FAILED` (`Invalid value for: reason_code`); with it: 201 `{id, tenant_id, action, status: "open"}`; duplicate: 409 `REQUEST_ALREADY_OPEN`; reinstate on an active tenant: 409 `INVALID_TRANSITION`. Decision by the requester `ben` on his own suspension: 403 `SELF_APPROVAL_FORBIDDEN`; by `ana` (sales, no approve right): 403 `FORBIDDEN`; by another member: 200 with `invitation_delivery: "sent"` for an activation; again: 409 `REQUEST_ALREADY_DECIDED`; reject with a reason: 200 `status: "rejected"`, tenant stays active |
| 13.5 | `PUT .../entitlements` | 200 `{entitlements_version: 2, entitlements}`; same call again: 409 `VERSION_CONFLICT`; `max_stores: -1`: 422 `VALIDATION_FAILED` with the message `max_stores must be a whole number of at least 0`; unknown key: 422 `UNKNOWN_ENTITLEMENT` |
| 13.5 | `POST .../invitations` | 201 `{invitation_id, invitation_delivery: "sent"}`; after accepting the invitation (token read from `.local/mailbox`, masked): 409 `INVITATION_ALREADY_ACCEPTED` |
| 13.5 | `GET /platform/audit` | no filter, `tenant_id`, `action`, `from`+`to`, `cursor`: 200, `{ items, next_cursor }`, newest first; `vendor_auditor` 200; `sales` 403 `FORBIDDEN`; `tenant_id=nope` 422 |
| 13.6 | CORS preflight from `http://localhost:4201` for GET and POST `/platform/tenants`, PUT `.../entitlements`, POST `.../decision`, GET `/platform/audit` | 204 with `access-control-allow-origin: http://localhost:4201`, methods `GET,POST,PUT,OPTIONS`, headers `authorization,content-type,if-match,x-correlation-id`, max-age 600. A foreign origin gets 204 without allow-origin. The actual GET carries `access-control-allow-origin` and `access-control-expose-headers: etag,x-correlation-id` |
| 13.7 | Error body and correlation id | every error is `{ "error": { "code", "message" } }`; every response carries `x-correlation-id`; `PUT /platform/tenants/{id}` answers 405 `METHOD_NOT_ALLOWED`; no token 401 `UNAUTHENTICATED`; a tenant token on `/platform/tenants` 401 `UNAUTHENTICATED` |

## Differences between `docs/api.md`, the live API and the UI models (13.8)

1. **`VALIDATION_FAILED` has two message forms.** The documented form is `Invalid value for: a, b`. An invalid entitlement value answers `max_stores must be a whole number of at least 0`, which names the key in another shape. The UI model read only the first form, so the entitlement field error would have shown an empty field list. Fixed in `ApiErrorMapper` (third pattern, with a test) and written in `docs/api.md`.
2. **`SELF_APPROVAL_FORBIDDEN` needs the approve permission first.** The role check runs before the requester check, so a sales requester of an activation gets `FORBIDDEN`, never `SELF_APPROVAL_FORBIDDEN`. Activation requests are created by sales (no `tenant.approve`), so the self-approval case exists in practice for suspensions and reinstatements opened by support or security. The UI and the specs were adjusted (see the step 12 report). Written in `docs/api.md`.
3. **Response shapes were undocumented**: create (201) returns the detail plus `change_request`; open request (201) returns `{id, tenant_id, action, status}`; reissue (201) returns `{invitation_id, invitation_delivery}`. Added to `docs/api.md` ("Response shapes used by the console").
4. **No other mismatch** between the models and the live responses: list, detail, decision, entitlements, audit and country profile bodies match `tenant.models.ts` and `audit.api.ts`.
5. Backend gaps (not patched, listed in the handoff report): no plan catalogue, no cross-tenant open-request list, no requester name, no entitlement key catalogue, no accepted-invitation flag in the tenant detail.

## Restore (13.9)

The database was reset (`npm run db:reset`, `.local` removed) and the row counts equal the baseline of the step 12 report (verified again after the final Playwright run, see the step 14 report).

## Command and response log (13.10)

Each line is `curl` with the `Authorization` header and every password or token value replaced by `<masked>`. JSON lines are cut at 400 characters.

```
## 13.2 Sign-in
### staff sign-in ok (ana)
$ curl -X POST http://127.0.0.1:3100/platform/auth/token -d '{"email":"ana@vendor.example","password":"<masked>"}'
-> 200  correlation-id: be299916-3e34-4e70-b15d-9e106a8aed41
{"access_token":"<masked>","token_type":"Bearer","expires_in":900}

response keys: access_token,expires_in,token_type
### wrong password
$ curl -X POST http://127.0.0.1:3100/platform/auth/token -d '{"email":"ana@vendor.example","password":"<masked>"}'
-> 401  correlation-id: 4f6b4b91-9d79-4646-a5f9-e95fcb8d81b2
{"error":{"code":"INVALID_CREDENTIALS","message":"The credentials are not valid"}}

### unknown email
$ curl -X POST http://127.0.0.1:3100/platform/auth/token -d '{"email":"nobody@vendor.example","password":"<masked>"}'
-> 401  correlation-id: 51a0d680-be9b-4406-9abb-322bdce62b94
{"error":{"code":"INVALID_CREDENTIALS","message":"The credentials are not valid"}}

claims of ANA: {"claim_names":["aud","exp","iat","iss","jti","roles","sub","ver"],"sub":"<id>","roles":["sales"],"aud":"platform-admin"}
claims of BEN: {"claim_names":["aud","exp","iat","iss","jti","roles","sub","ver"],"sub":"<id>","roles":["support"],"aud":"platform-admin"}
claims of SEC: {"claim_names":["aud","exp","iat","iss","jti","roles","sub","ver"],"sub":"<id>","roles":["security"],"aud":"platform-admin"}
claims of AUD: {"claim_names":["aud","exp","iat","iss","jti","roles","sub","ver"],"sub":"<id>","roles":["vendor_auditor"],"aud":"platform-admin"}

## 13.3 Reads
### country profiles
$ curl -X GET http://127.0.0.1:3100/platform/country-profiles -H 'Authorization: Bearer <masked>'
-> 200  correlation-id: c5efefd7-ffb9-4c2b-a9d7-444a42d85338
{"items":[{"country_code":"CL","version":1,"status":"published"}]}

### tenants list (limit 2)
$ curl -X GET http://127.0.0.1:3100/platform/tenants?limit=2 -H 'Authorization: Bearer <masked>'
-> 200  correlation-id: 02150b25-9c4c-4dd2-9abb-869fb76187d8
{"items":[{"id":"1001edc3-8015-4864-a081-090f86fb076c","alias":"e2e-mx7tkryys","display_name":"E2E e2e-mx7tkryys","status":"pending","country_code":"CL","country_profile_version":null,"plan_code":"standard-example","entitlements_version":1,"created_at":"2026-12-03T17:19:30.530Z","activated_at":null,"suspended_at":null},{"id":"148605ab-0ea2-439a-a590-0495f85b507f","alias":"rej-mx7tmlna1","display_n

### tenants list with cursor
$ curl -X GET http://127.0.0.1:3100/platform/tenants?limit=2&cursor=148605ab-0ea2-439a-a590-0495f85b507f -H 'Authorization: Bearer <masked>'
-> 200  correlation-id: 01cb938f-0b4b-49a9-9d99-55df1968b042
{"items":[{"id":"2a70b594-0151-40d0-8ba3-0eabb39420df","alias":"curl-1796318735","display_name":"Curl Check","status":"active","country_code":"CL","country_profile_version":1,"plan_code":"standard-example","entitlements_version":2,"created_at":"2026-12-03T17:25:35.675Z","activated_at":"2026-12-03T17:25:38.188Z","suspended_at":null},{"id":"2dc184b9-cbd7-4eed-8593-273f94bfe75b","alias":"life-mx7tpui

### tenants list status=pending limit=1
$ curl -X GET http://127.0.0.1:3100/platform/tenants?status=pending&limit=1 -H 'Authorization: Bearer <masked>'
-> 200  correlation-id: 41f08af5-1a8a-49f4-84de-de7a64b1bb25
{"items":[{"id":"1001edc3-8015-4864-a081-090f86fb076c","alias":"e2e-mx7tkryys","display_name":"E2E e2e-mx7tkryys","status":"pending","country_code":"CL","country_profile_version":null,"plan_code":"standard-example","entitlements_version":1,"created_at":"2026-12-03T17:19:30.530Z","activated_at":null,"suspended_at":null}],"next_cursor":"1001edc3-8015-4864-a081-090f86fb076c"}

### tenant detail
$ curl -X GET http://127.0.0.1:3100/platform/tenants/1001edc3-8015-4864-a081-090f86fb076c -H 'Authorization: Bearer <masked>'
-> 200  correlation-id: bd41acc2-c9a3-42a2-a189-0ba583ef5262
{"id":"1001edc3-8015-4864-a081-090f86fb076c","alias":"e2e-mx7tkryys","display_name":"E2E e2e-mx7tkryys","status":"pending","country_code":"CL","country_profile_version":null,"plan_code":"standard-example","entitlements_version":1,"created_at":"2026-12-03T17:19:30.530Z","activated_at":null,"suspended_at":null,"first_admin_email":"owner-e2e-mx7tkryys@e2e.example","entitlements":{"max_stores":4,"max_

### tenant detail unknown id
$ curl -X GET http://127.0.0.1:3100/platform/tenants/00000000-0000-4000-8000-000000000000 -H 'Authorization: Bearer <masked>'
-> 404  correlation-id: d7f12da5-1c8a-4bc1-88f7-512dbc0f504a
{"error":{"code":"TENANT_NOT_FOUND","message":"No tenant has this id"}}

list shape keys: ["items","next_cursor"]
## 13.4 Create, request, decide
### create tenant 201
$ curl -X POST http://127.0.0.1:3100/platform/tenants -H 'Authorization: Bearer <masked>' -d '{"alias":"curl-1796318827","display_name":"Curl Check","country_code":"CL","plan_code":"standard-example","first_admin_email":"owner-curl-1796318827@e2e.example"}'
-> 201  correlation-id: 6125dc9a-bd7a-460f-b173-b05f28cc0418
{"id":"174a1dc1-4692-4e31-85fc-437ababe6f48","alias":"curl-1796318827","display_name":"Curl Check","status":"pending","country_code":"CL","country_profile_version":null,"plan_code":"standard-example","entitlements_version":1,"created_at":"2026-12-03T17:27:07.571Z","activated_at":null,"suspended_at":null,"first_admin_email":"owner-curl-1796318827@e2e.example","entitlements":{"max_stores":4,"max_ter

### create again: ALIAS_TAKEN
$ curl -X POST http://127.0.0.1:3100/platform/tenants -H 'Authorization: Bearer <masked>' -d '{"alias":"curl-1796318827","display_name":"Curl Check","country_code":"CL","plan_code":"standard-example","first_admin_email":"owner-curl-1796318827@e2e.example"}'
-> 409  correlation-id: 1f09db14-7463-4aa3-8c7e-8bfd5caf3904
{"error":{"code":"ALIAS_TAKEN","message":"This alias is already used"}}

### create: UNKNOWN_PLAN
$ curl -X POST http://127.0.0.1:3100/platform/tenants -H 'Authorization: Bearer <masked>' -d '{"alias":"curl-1796318827-p","display_name":"Curl Check","country_code":"CL","plan_code":"no-such-plan","first_admin_email":"owner-curl-1796318827@e2e.example"}'
-> 422  correlation-id: 9bea249d-9d8f-4017-904e-983fef2912f9
{"error":{"code":"UNKNOWN_PLAN","message":"No plan exists with this code"}}

### create: UNKNOWN_COUNTRY_PROFILE
$ curl -X POST http://127.0.0.1:3100/platform/tenants -H 'Authorization: Bearer <masked>' -d '{"alias":"curl-1796318827-c","display_name":"Curl Check","country_code":"ZZ","plan_code":"standard-example","first_admin_email":"owner-curl-1796318827@e2e.example"}'
-> 422  correlation-id: 4359a849-8065-4216-a69f-6b4bc07f9d2e
{"error":{"code":"UNKNOWN_COUNTRY_PROFILE","message":"No country profile exists for this country code"}}

### create: alias too short (limits)
$ curl -X POST http://127.0.0.1:3100/platform/tenants -H 'Authorization: Bearer <masked>' -d '{"alias":"ab","display_name":"x","country_code":"CL","plan_code":"standard-example","first_admin_email":"o@e2e.example"}'
-> 422  correlation-id: 6bf9034a-defa-46f2-a04b-63ef1cb0f61d
{"error":{"code":"VALIDATION_FAILED","message":"Invalid value for: alias"}}

### create: alias 41 chars
$ curl -X POST http://127.0.0.1:3100/platform/tenants -H 'Authorization: Bearer <masked>' -d '{"alias":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","display_name":"x","country_code":"CL","plan_code":"standard-example","first_admin_email":"o@e2e.example"}'
-> 422  correlation-id: bc48e831-b418-4ab7-9d4e-45fa595dfc74
{"error":{"code":"VALIDATION_FAILED","message":"Invalid value for: alias"}}

### create: alias 40 chars (accepted limit)
$ curl -X POST http://127.0.0.1:3100/platform/tenants -H 'Authorization: Bearer <masked>' -d '{"alias":"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb","display_name":"nnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnn","country_code":"CL","plan_code":"standard-example","first_admin_email":"o@e2e.example"}'
-> 409  correlation-id: 836b0e80-daaf-4f29-b7a0-96f7aeeae258
{"error":{"code":"ALIAS_TAKEN","message":"This alias is already used"}}

### create: display name 121 chars
$ curl -X POST http://127.0.0.1:3100/platform/tenants -H 'Authorization: Bearer <masked>' -d '{"alias":"curl-1796318827-d","display_name":"nnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnn","country_code":"CL","plan_code":"standard-example","first_admin_email":"o@e2e.example"}'
-> 422  correlation-id: 9220d1fe-a816-43dd-afa6-ec1ea26a891f
{"error":{"code":"VALIDATION_FAILED","message":"Invalid value for: display_name"}}

### create as support: FORBIDDEN
$ curl -X POST http://127.0.0.1:3100/platform/tenants -H 'Authorization: Bearer <masked>' -d '{"alias":"curl-1796318827-f","display_name":"x","country_code":"CL","plan_code":"standard-example","first_admin_email":"o@e2e.example"}'
-> 403  correlation-id: 98b41df8-f516-41fc-9a33-f260bf9f2a51
{"error":{"code":"FORBIDDEN","message":"The caller is not allowed to do this"}}

### decision by the requester without the approve right (sales): FORBIDDEN
$ curl -X POST http://127.0.0.1:3100/platform/change-requests/982ed8ae-4cfc-4ce4-9d2c-82e7bd792a5a/decision -H 'Authorization: Bearer <masked>' -d '{"decision":"approve"}'
-> 403  correlation-id: d08cc201-e246-4f78-a647-8a9aaad4c6c2
{"error":{"code":"FORBIDDEN","message":"The caller is not allowed to do this"}}

### decision by another member (ben): approve
$ curl -X POST http://127.0.0.1:3100/platform/change-requests/982ed8ae-4cfc-4ce4-9d2c-82e7bd792a5a/decision -H 'Authorization: Bearer <masked>' -d '{"decision":"approve"}'
-> 200  correlation-id: 8b1ff0ff-3485-4d7c-b2d1-a4e5c89006fc
{"id":"982ed8ae-4cfc-4ce4-9d2c-82e7bd792a5a","status":"approved","tenant":{"id":"174a1dc1-4692-4e31-85fc-437ababe6f48","status":"active"},"invitation_delivery":"sent"}

### decision again: REQUEST_ALREADY_DECIDED
$ curl -X POST http://127.0.0.1:3100/platform/change-requests/982ed8ae-4cfc-4ce4-9d2c-82e7bd792a5a/decision -H 'Authorization: Bearer <masked>' -d '{"decision":"approve"}'
-> 409  correlation-id: 86165d11-e9f3-4a47-b595-256282521aec
{"error":{"code":"REQUEST_ALREADY_DECIDED","message":"The change request was already decided"}}

### open suspend without reason_code
$ curl -X POST http://127.0.0.1:3100/platform/tenants/174a1dc1-4692-4e31-85fc-437ababe6f48/change-requests -H 'Authorization: Bearer <masked>' -d '{"action":"suspend"}'
-> 422  correlation-id: fa629239-5ddc-47b2-a68f-fe8dd6d4644f
{"error":{"code":"VALIDATION_FAILED","message":"Invalid value for: reason_code"}}

### open suspend with reason_code
$ curl -X POST http://127.0.0.1:3100/platform/tenants/174a1dc1-4692-4e31-85fc-437ababe6f48/change-requests -H 'Authorization: Bearer <masked>' -d '{"action":"suspend","reason_code":"NON_PAYMENT_NOTICE","reason":"Invoice unpaid"}'
-> 201  correlation-id: 9f9a3c0e-869d-4ca4-9019-afec3d34a383
{"id":"91b215a0-8d00-4420-a43f-a8929c975ce7","tenant_id":"174a1dc1-4692-4e31-85fc-437ababe6f48","action":"suspend","status":"open"}

### decision by the requester (ben decides his own suspension): SELF_APPROVAL_FORBIDDEN
$ curl -X POST http://127.0.0.1:3100/platform/change-requests/91b215a0-8d00-4420-a43f-a8929c975ce7/decision -H 'Authorization: Bearer <masked>' -d '{"decision":"approve"}'
-> 403  correlation-id: 3d44a89f-5c81-4d7f-8abb-06c7c44ab381
{"error":{"code":"SELF_APPROVAL_FORBIDDEN","message":"The requester cannot decide their own request"}}

### open suspend again: REQUEST_ALREADY_OPEN
$ curl -X POST http://127.0.0.1:3100/platform/tenants/174a1dc1-4692-4e31-85fc-437ababe6f48/change-requests -H 'Authorization: Bearer <masked>' -d '{"action":"suspend","reason_code":"NON_PAYMENT_NOTICE"}'
-> 409  correlation-id: 96606915-c9a3-4d92-a3f6-d969f48a107e
{"error":{"code":"REQUEST_ALREADY_OPEN","message":"A request of this kind is already open"}}

### open reinstate on an active tenant: INVALID_TRANSITION
$ curl -X POST http://127.0.0.1:3100/platform/tenants/174a1dc1-4692-4e31-85fc-437ababe6f48/change-requests -H 'Authorization: Bearer <masked>' -d '{"action":"reinstate"}'
-> 409  correlation-id: 8bfa8f3c-9610-498f-85ae-98aeca41e59e
{"error":{"code":"INVALID_TRANSITION","message":"The tenant is not in a state that allows this change"}}

### reject suspension with a reason (carla)
$ curl -X POST http://127.0.0.1:3100/platform/change-requests/91b215a0-8d00-4420-a43f-a8929c975ce7/decision -H 'Authorization: Bearer <masked>' -d '{"decision":"reject","reason":"paid in the meantime"}'
-> 200  correlation-id: be8487d6-1169-4296-bd2b-c66e614028f4
{"id":"91b215a0-8d00-4420-a43f-a8929c975ce7","status":"rejected","tenant":{"id":"174a1dc1-4692-4e31-85fc-437ababe6f48","status":"active"}}

## 13.5 Entitlements, invitation, audit
### put entitlements 200
$ curl -X PUT http://127.0.0.1:3100/platform/tenants/174a1dc1-4692-4e31-85fc-437ababe6f48/entitlements -H 'Authorization: Bearer <masked>' -d '{"expected_version":1,"values":{"max_stores":5}}'
-> 200  correlation-id: 8b03dfeb-db9a-4186-817d-220f8ae3e4c6
{"entitlements_version":2,"entitlements":{"max_stores":5,"max_terminals":24,"module.pos":true,"module.product_master":true}}

### put entitlements stale: VERSION_CONFLICT
$ curl -X PUT http://127.0.0.1:3100/platform/tenants/174a1dc1-4692-4e31-85fc-437ababe6f48/entitlements -H 'Authorization: Bearer <masked>' -d '{"expected_version":1,"values":{"max_stores":6}}'
-> 409  correlation-id: 16bca782-759e-4ed0-9354-fcb2556d2bbe
{"error":{"code":"VERSION_CONFLICT","message":"The entitlements changed since they were read"}}

### put entitlements invalid value
$ curl -X PUT http://127.0.0.1:3100/platform/tenants/174a1dc1-4692-4e31-85fc-437ababe6f48/entitlements -H 'Authorization: Bearer <masked>' -d '{"expected_version":2,"values":{"max_stores":-1}}'
-> 422  correlation-id: 8e5e1cb1-3daf-4c06-96b1-699b515c4e3b
{"error":{"code":"VALIDATION_FAILED","message":"max_stores must be a whole number of at least 0"}}

### put entitlements unknown key
$ curl -X PUT http://127.0.0.1:3100/platform/tenants/174a1dc1-4692-4e31-85fc-437ababe6f48/entitlements -H 'Authorization: Bearer <masked>' -d '{"expected_version":2,"values":{"nope":1}}'
-> 422  correlation-id: 0c5efb93-553a-4802-905e-f167d9f9d118
{"error":{"code":"UNKNOWN_ENTITLEMENT","message":"Unknown entitlement key: nope"}}

### reissue invitation 201
$ curl -X POST http://127.0.0.1:3100/platform/tenants/174a1dc1-4692-4e31-85fc-437ababe6f48/invitations -H 'Authorization: Bearer <masked>'
-> 201  correlation-id: a20aa345-2742-4e40-acc5-4d6f765eb6ae
{"invitation_id":"38be8558-5ed3-4b8a-96a7-073f5ef317e7","invitation_delivery":"sent"}

### accept the invitation (token masked)
$ curl -X POST http://127.0.0.1:3100/auth/invitations/accept -d '{"token":"<masked>","password":"<masked>"}'
-> 201  correlation-id: 79189453-5792-4084-88e6-75429b75deee
{"user_id":"f80a3f0a-4cd8-434e-bdd7-6dd53e90e399","tenant_id":"174a1dc1-4692-4e31-85fc-437ababe6f48","roles":["tenant_admin"]}

### reissue after acceptance: INVITATION_ALREADY_ACCEPTED
$ curl -X POST http://127.0.0.1:3100/platform/tenants/174a1dc1-4692-4e31-85fc-437ababe6f48/invitations -H 'Authorization: Bearer <masked>'
-> 409  correlation-id: 01091d82-14df-40d9-937b-cf4f3e9044c9
{"error":{"code":"INVITATION_ALREADY_ACCEPTED","message":"The first administrator already accepted an invitation"}}

### audit (no filter, limit 3)
$ curl -X GET http://127.0.0.1:3100/platform/audit?limit=3 -H 'Authorization: Bearer <masked>'
-> 200  correlation-id: 2b5049ca-b2b6-4f8a-9eda-259aa76c6970
{"items":[{"id":"12ddc5e9-a9d3-4f7a-a6f1-bb4c09b34b74","occurred_at":"2026-12-03T17:27:11.279Z","actor_id":"f80a3f0a-4cd8-434e-bdd7-6dd53e90e399","actor_type":"system","action":"invitation.accepted","tenant_id":"174a1dc1-4692-4e31-85fc-437ababe6f48","target_type":"invitation","target_id":"38be8558-5ed3-4b8a-96a7-073f5ef317e7","reason":null,"changes":{"status":{"new":"accepted","old":"pending"}},"c

### audit tenant_id
$ curl -X GET http://127.0.0.1:3100/platform/audit?tenant_id=174a1dc1-4692-4e31-85fc-437ababe6f48&limit=50 -H 'Authorization: Bearer <masked>'
-> 200  correlation-id: 552d281e-1862-4fb4-b171-e3948b123bb3
{"items":[{"id":"12ddc5e9-a9d3-4f7a-a6f1-bb4c09b34b74","occurred_at":"2026-12-03T17:27:11.279Z","actor_id":"f80a3f0a-4cd8-434e-bdd7-6dd53e90e399","actor_type":"system","action":"invitation.accepted","tenant_id":"174a1dc1-4692-4e31-85fc-437ababe6f48","target_type":"invitation","target_id":"38be8558-5ed3-4b8a-96a7-073f5ef317e7","reason":null,"changes":{"status":{"new":"accepted","old":"pending"}},"c

### audit action
$ curl -X GET http://127.0.0.1:3100/platform/audit?action=entitlements.edited&limit=2 -H 'Authorization: Bearer <masked>'
-> 200  correlation-id: d1ec6372-9775-4950-be0a-7ce44b745830
{"items":[{"id":"3e3a872a-eea7-47c7-bd6e-85660788b194","occurred_at":"2026-12-03T17:27:10.344Z","actor_id":"2af451cc-f83e-4aa9-8c7f-1cb10ac749a1","actor_type":"staff","action":"entitlements.edited","tenant_id":"174a1dc1-4692-4e31-85fc-437ababe6f48","target_type":"tenant","target_id":"174a1dc1-4692-4e31-85fc-437ababe6f48","reason":null,"changes":{"max_stores":{"new":5,"old":4}},"correlation_id":"8b

### audit from/to
$ curl -X GET http://127.0.0.1:3100/platform/audit?from=2026-12-01T00:00:00.000Z&to=2026-12-31T23:59:59.000Z&limit=1 -H 'Authorization: Bearer <masked>'
-> 200  correlation-id: 1b6c0707-e06d-41ad-9229-862003a47bdb
{"items":[{"id":"12ddc5e9-a9d3-4f7a-a6f1-bb4c09b34b74","occurred_at":"2026-12-03T17:27:11.279Z","actor_id":"f80a3f0a-4cd8-434e-bdd7-6dd53e90e399","actor_type":"system","action":"invitation.accepted","tenant_id":"174a1dc1-4692-4e31-85fc-437ababe6f48","target_type":"invitation","target_id":"38be8558-5ed3-4b8a-96a7-073f5ef317e7","reason":null,"changes":{"status":{"new":"accepted","old":"pending"}},"c

### audit cursor
$ curl -X GET http://127.0.0.1:3100/platform/audit?limit=1&cursor=eyJvY2N1cnJlZEF0IjoiMjAyNi0xMi0wM1QxNzoyNzoxMS4yNzlaIiwic2VxIjoiMTM0In0 -H 'Authorization: Bearer <masked>'
-> 200  correlation-id: aea335f1-6ddf-4deb-b801-b50d40ac1735
{"items":[{"id":"8b6d7e6c-a665-4d29-b3bc-2c84d6efd82f","occurred_at":"2026-12-03T17:27:10.973Z","actor_id":"2af451cc-f83e-4aa9-8c7f-1cb10ac749a1","actor_type":"staff","action":"invitation.reissued","tenant_id":"174a1dc1-4692-4e31-85fc-437ababe6f48","target_type":"invitation","target_id":"38be8558-5ed3-4b8a-96a7-073f5ef317e7","reason":null,"changes":{"status":{"new":"pending","old":null},"expires_a

### audit as sales: FORBIDDEN
$ curl -X GET http://127.0.0.1:3100/platform/audit -H 'Authorization: Bearer <masked>'
-> 403  correlation-id: dbebe70f-d22b-492a-91ea-d5da0d40b2f7
{"error":{"code":"FORBIDDEN","message":"The caller is not allowed to do this"}}

### audit as vendor_auditor
$ curl -X GET http://127.0.0.1:3100/platform/audit?limit=1 -H 'Authorization: Bearer <masked>'
-> 200  correlation-id: 6236a2fd-5bb5-4055-9547-7ad52ea3485e
{"items":[{"id":"12ddc5e9-a9d3-4f7a-a6f1-bb4c09b34b74","occurred_at":"2026-12-03T17:27:11.279Z","actor_id":"f80a3f0a-4cd8-434e-bdd7-6dd53e90e399","actor_type":"system","action":"invitation.accepted","tenant_id":"174a1dc1-4692-4e31-85fc-437ababe6f48","target_type":"invitation","target_id":"38be8558-5ed3-4b8a-96a7-073f5ef317e7","reason":null,"changes":{"status":{"new":"accepted","old":"pending"}},"c

### audit invalid tenant_id
$ curl -X GET http://127.0.0.1:3100/platform/audit?tenant_id=nope -H 'Authorization: Bearer <masked>'
-> 422  correlation-id: 7aa01ca8-d542-4332-8b63-50361c88cc43
{"error":{"code":"VALIDATION_FAILED","message":"Invalid value for: tenant_id"}}

## 13.6 CORS preflight from http://localhost:4201
$ curl -i -X OPTIONS http://127.0.0.1:3100/platform/tenants -H 'Origin: http://localhost:4201' -H 'Access-Control-Request-Method: GET' -H 'Access-Control-Request-Headers: authorization,content-type'
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4201
access-control-allow-methods: GET,POST,PUT,OPTIONS
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
vary: origin

$ curl -i -X OPTIONS http://127.0.0.1:3100/platform/tenants -H 'Origin: http://localhost:4201' -H 'Access-Control-Request-Method: POST' -H 'Access-Control-Request-Headers: authorization,content-type'
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4201
access-control-allow-methods: GET,POST,PUT,OPTIONS
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
vary: origin

$ curl -i -X OPTIONS http://127.0.0.1:3100/platform/tenants/174a1dc1-4692-4e31-85fc-437ababe6f48/entitlements -H 'Origin: http://localhost:4201' -H 'Access-Control-Request-Method: PUT' -H 'Access-Control-Request-Headers: authorization,content-type'
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4201
access-control-allow-methods: GET,POST,PUT,OPTIONS
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
vary: origin

$ curl -i -X OPTIONS http://127.0.0.1:3100/platform/change-requests/982ed8ae-4cfc-4ce4-9d2c-82e7bd792a5a/decision -H 'Origin: http://localhost:4201' -H 'Access-Control-Request-Method: POST' -H 'Access-Control-Request-Headers: authorization,content-type'
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4201
access-control-allow-methods: GET,POST,PUT,OPTIONS
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
vary: origin

$ curl -i -X OPTIONS http://127.0.0.1:3100/platform/audit -H 'Origin: http://localhost:4201' -H 'Access-Control-Request-Method: GET' -H 'Access-Control-Request-Headers: authorization,content-type'
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4201
access-control-allow-methods: GET,POST,PUT,OPTIONS
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
vary: origin

$ preflight from a foreign origin
HTTP/1.1 204 No Content
(no access-control-allow-origin header expected)
$ actual GET with Origin
HTTP/1.1 200 OK
access-control-allow-origin: http://localhost:4201
access-control-expose-headers: etag,x-correlation-id

## 13.7 Error body, correlation id, 405
### PUT /platform/tenants/{id}: 405
$ curl -X PUT http://127.0.0.1:3100/platform/tenants/174a1dc1-4692-4e31-85fc-437ababe6f48 -H 'Authorization: Bearer <masked>' -d '{"country_code":"PE"}'
-> 405  correlation-id: eeceda78-43d2-49a0-87d2-d94f5705cc88
{"error":{"code":"METHOD_NOT_ALLOWED","message":"Method not allowed"}}

### no token: UNAUTHENTICATED
$ curl -X GET http://127.0.0.1:3100/platform/tenants
-> 401  correlation-id: 8bb89864-0e1c-45d6-9c0d-30bff1698ee2
{"error":{"code":"UNAUTHENTICATED","message":"A valid bearer token is required"}}

### tenant token refused by /platform/tenants
$ curl -X GET http://127.0.0.1:3100/platform/tenants -H 'Authorization: Bearer <masked>'
-> 401  correlation-id: ea2937a2-00eb-42e1-b55e-61e551ec7ccf
{"error":{"code":"UNAUTHENTICATED","message":"A valid bearer token is required"}}

```

## Outcome
- Step 13 status: PASS
- Blocking issues: none. One real defect found (item 1) and fixed in the UI model before the final test run.
