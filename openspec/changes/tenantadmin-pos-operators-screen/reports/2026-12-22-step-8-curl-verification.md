# Step 8: curl verification of what the operators screen calls (tenantadmin-pos-operators-screen)

Date 2026-12-22. This change adds no endpoint: the screen calls the operator directory API of the POS sync service. The checks are the calls the screen makes, run against the real service code, plus the preflight of the deployed service. No token appears here (`<token>`), and the PINs of the run are test values shown as `<hidden>`.

## 1. The calls of the screen against the local service (task 8.1)

Setup: the bundle of `services/sync` (`npm run build`) started with `node dist/src/local/server.js` on `127.0.0.1:3300` (ports 3100 and 3300 free before), `ADAPTERS=local`, the local PostgreSQL of my Docker project `pos-pos-sync-deploy` (database `pos_sync`, every directory table at 0 rows before). A throwaway script generated an RSA key at run time, served its JWKS on `127.0.0.1:3100/jwks` and signed the K2 test tokens (`admin` and `adminB` are `tenant_admin` tokens of tenant 1 and tenant 2, `cashier` is a user token without the role). Each line is `[id] METHOD path token body => status | headers | start of the body`.

```
== roles and lifetime (what the roles page does)
[r1] GET /pos/v1/roles <token> => HTTP/1.1 200 OK | | {"items":[]}
[r2] PUT /pos/v1/roles/cashier <token> body={"permissions":["sale.create","till.open"],"limits":{"maxDiscountPercent":"5","maxLineVoidAmount":"20000","maxCashMovement":"50000","maxReturnAmount":"0","maxVarianceAmount":"1000"}} => HTTP/1.1 200 OK | | {"roleId":
[r2] PUT /pos/v1/roles/supervisor <token> body={"permissions":["sale.create","approval.grant"],"limits":{"maxDiscountPercent":"5","maxLineVoidAmount":"20000","maxCashMovement":"50000","maxReturnAmount":"0","maxVarianceAmount":"1000"}} => HTTP/1.1 200 OK | | {"
[r2] PUT /pos/v1/roles/manager <token> body={"permissions":["sale.create","approval.grant"],"limits":{"maxDiscountPercent":"5","maxLineVoidAmount":"20000","maxCashMovement":"50000","maxReturnAmount":"0","maxVarianceAmount":"1000"}} => HTTP/1.1 200 OK | | {"rol
[r3] GET /pos/v1/roles <token> => HTTP/1.1 200 OK | | {"items":[{"roleId":"cashier","permissions":["sale.create","till.open"],"limits":{"maxCashMovement":"50000","maxReturnAmount":"0","maxLineVoidAmount":"20000","maxVarianceAmount":"1000","maxDiscountPercent":
[r4] GET /pos/v1/settings <token> => HTTP/1.1 200 OK | | {"snapshotTtlHours":72}
[r5] PUT /pos/v1/settings <token> body={"snapshotTtlHours":48} => HTTP/1.1 200 OK | | {"snapshotTtlHours":48}
[r6] PUT /pos/v1/settings <token> body={"snapshotTtlHours":721} => HTTP/1.1 422 Unprocessable Entity | | {"code":"VALIDATION_FAILED","message":"Invalid snapshotTtlHours"}
== create three operators (the form)
[o1] POST /pos/v1/operators <token> body={"displayName":"Ana","roles":["cashier"],"storeIds":["5b1f3c2e-8a44-4d7b-b2d1-0000000000a1"],"pin":"<hidden>","supervisorPin":"<hidden>"} => HTTP/1.1 201 Created | ETag: "1" | {"operatorId":"d314d707-c6bd-45ac-9056-28f3
[o2] POST /pos/v1/operators <token> body={"displayName":"Bob","roles":["cashier","supervisor"],"storeIds":[],"pin":"<hidden>"} => HTTP/1.1 201 Created | ETag: "1" | {"operatorId":"b785a86d-30cc-43c4-a6a8-59efec3a5cd1","displayName":"Bob","roles":["cashier","su
[o3] POST /pos/v1/operators <token> body={"displayName":"Cy","roles":["cashier"],"storeIds":[],"pin":"<hidden>"} => HTTP/1.1 201 Created | ETag: "1" | {"operatorId":"47a6222f-eb00-4e6f-8ef3-f692c3f92a35","displayName":"Cy","roles":["cashier"],"storeIds":[],"ac
[o4] POST /pos/v1/operators <token> body={"displayName":"Dee","roles":["cashier"],"storeIds":[],"pin":"<hidden>"} => HTTP/1.1 400 Bad Request | | {"code":"PIN_REJECTED","message":"PIN_REJECTED: ALL_SAME"}
[o5] POST /pos/v1/operators <token> body={"displayName":"Dee","roles":["cashier"],"storeIds":[],"pin":"<hidden>","supervisorPin":"<hidden>"} => HTTP/1.1 400 Bad Request | | {"code":"PIN_REJECTED","message":"PIN_REJECTED: SAME_AS_LOGIN_PIN"}
== list: filter and cursor (the list page)
[l1] GET /pos/v1/operators?limit=2 <token> => HTTP/1.1 200 OK | | {"items":[{"operatorId":"d314d707-c6bd-45ac-9056-28f35309b9ad","displayName":"Ana","roles":["cashier"],"storeIds":["5b1f3c2e-8a44-4d7b-b2d1-0000000000a1"],"active":true,"version":1},{"operatorId
[l2] GET /pos/v1/operators?limit=2&cursor=WyJCb2IiLCJiNzg1YTg2ZC0zMGNjLTQzYzQtYTZhOC01OWVmZWMzYTVjZDEiXQ <token> => HTTP/1.1 200 OK | | {"items":[{"operatorId":"47a6222f-eb00-4e6f-8ef3-f692c3f92a35","displayName":"Cy","roles":["cashier"],"storeIds":[],"active"
[l3] GET /pos/v1/operators?status=inactive <token> => HTTP/1.1 200 OK | | {"items":[],"nextCursor":null}
== read, edit with the version, conflict (the edit dialog)
[e1] GET /pos/v1/operators/d314d707-c6bd-45ac-9056-28f35309b9ad <token> => HTTP/1.1 200 OK | ETag: "1" | {"operatorId":"d314d707-c6bd-45ac-9056-28f35309b9ad","displayName":"Ana","roles":["cashier"],"storeIds":["5b1f3c2e-8a44-4d7b-b2d1-0000000000a1"],"active":t
[e2] PATCH /pos/v1/operators/d314d707-c6bd-45ac-9056-28f35309b9ad <token> body={"roles":["cashier","supervisor"]} => HTTP/1.1 200 OK | ETag: "2" | {"operatorId":"d314d707-c6bd-45ac-9056-28f35309b9ad","displayName":"Ana","roles":["cashier","supervisor"],"storeI
[e3] PATCH /pos/v1/operators/d314d707-c6bd-45ac-9056-28f35309b9ad <token> body={"displayName":"Ana M"} => HTTP/1.1 412 Precondition Failed | | {"code":"VERSION_CONFLICT","message":"VERSION_CONFLICT"}
[e4] PATCH /pos/v1/operators/d314d707-c6bd-45ac-9056-28f35309b9ad <token> body={"displayName":"Ana M"} => HTTP/1.1 428 Precondition Required | | {"code":"PRECONDITION_REQUIRED","message":"If-Match is required"}
== PIN reset (the PIN dialog)
[p1] POST /pos/v1/operators/d314d707-c6bd-45ac-9056-28f35309b9ad/pin <token> body={"pin":"<hidden>"} => HTTP/1.1 204 No Content | | 
[p2] POST /pos/v1/operators/d314d707-c6bd-45ac-9056-28f35309b9ad/pin <token> body={"clearSupervisorPin":true} => HTTP/1.1 204 No Content | | 
[p3] POST /pos/v1/operators/d314d707-c6bd-45ac-9056-28f35309b9ad/pin <token> body={"supervisorPin":"<hidden>","clearSupervisorPin":true} => HTTP/1.1 422 Unprocessable Entity | | {"code":"VALIDATION_FAILED","message":"Invalid body"}
[p4] POST /pos/v1/operators/d314d707-c6bd-45ac-9056-28f35309b9ad/pin <token> body={} => HTTP/1.1 422 Unprocessable Entity | | {"code":"VALIDATION_FAILED","message":"Invalid body"}
== deactivate twice, filter, reactivate (the confirmation)
[d1] POST /pos/v1/operators/b785a86d-30cc-43c4-a6a8-59efec3a5cd1/deactivation <token> => HTTP/1.1 200 OK | | {"operatorId":"b785a86d-30cc-43c4-a6a8-59efec3a5cd1","displayName":"Bob","roles":["cashier","supervisor"],"storeIds":[],"active":false,"version":2}
[d2] POST /pos/v1/operators/b785a86d-30cc-43c4-a6a8-59efec3a5cd1/deactivation <token> => HTTP/1.1 200 OK | | {"operatorId":"b785a86d-30cc-43c4-a6a8-59efec3a5cd1","displayName":"Bob","roles":["cashier","supervisor"],"storeIds":[],"active":false,"version":2}
[d3] GET /pos/v1/operators?status=inactive <token> => HTTP/1.1 200 OK | | {"items":[{"operatorId":"b785a86d-30cc-43c4-a6a8-59efec3a5cd1","displayName":"Bob","roles":["cashier","supervisor"],"storeIds":[],"active":false,"version":2}],"nextCursor":null}
[d4] POST /pos/v1/operators/b785a86d-30cc-43c4-a6a8-59efec3a5cd1/reactivation <token> => HTTP/1.1 200 OK | | {"operatorId":"b785a86d-30cc-43c4-a6a8-59efec3a5cd1","displayName":"Bob","roles":["cashier","supervisor"],"storeIds":[],"active":true,"version":3}
[d5] GET /pos/v1/operators?status=inactive <token> => HTTP/1.1 200 OK | | {"items":[],"nextCursor":null}
== another tenant and no role
[t1] GET /pos/v1/operators <token> => HTTP/1.1 200 OK | | {"items":[],"nextCursor":null}
[t2] GET /pos/v1/operators <token> => HTTP/1.1 403 Forbidden | | {"code":"FORBIDDEN","message":"The caller is not allowed to do this"}
```

## 2. Reading

- Roles and lifetime (what the roles page does): r1 empty list; r2 three PUT answer 200 with the role; r3 the three roles; r4 default `72`; r5 `48` stored; r6 `721` is a 422.
- Create (the form): o1 to o3 answer 201 with `ETag: "1"` and the operator without a PIN or verifier; o4 PIN `1111` is a 400 `PIN_REJECTED: ALL_SAME`; o5 a supervisor PIN equal to the PIN is a 400 `PIN_REJECTED: SAME_AS_LOGIN_PIN`. These are the reasons the screen translates.
- List: l1 `limit=2` answers two operators and a cursor; l2 with that cursor answers the third and `nextCursor: null`; l3 the filter `inactive` answers none yet.
- Edit with the version: e1 read gives `ETag: "1"`; e2 PATCH with that `If-Match` answers 200 and `ETag: "2"`; e3 the same `If-Match` again is a 412 `VERSION_CONFLICT`; e4 with no `If-Match` is a 428 (the screen never sends it that way).
- PIN dialog: p1 a PIN alone answers 204; p2 `clearSupervisorPin` alone answers 204; p3 a supervisor PIN together with `clearSupervisorPin` and p4 an empty body are 422, which the dialog prevents before sending.
- Deactivate and reactivate: d1 and d2 answer 200 with the same state both times (version 2); d3 the filter `inactive` lists the operator; d4 reactivation 200; d5 the filter is empty again.
- Tenants and roles: t1 the other tenant sees an empty list; t2 a user without the role is a 403.

## 3. The service log and the secrets

The six test PINs of the run appear in no answer above (0 matches each, searched by value), neither does `scrypt` or the word `verifier`, and the log of the service holds one line (`sync service listening on 127.0.0.1:3300`) with no PIN and no `scrypt`.

## 4. State after the run

The directory tables held 3 operators, 1 state row, 3 roles and 12 audit rows; they were emptied (the audit table refuses row deletion by trigger, so the superuser emptied it) and the snapshot of databases, roles and row counts equals the baseline. The throwaway key set and the service were stopped (ports 3100 and 3300 free), the local `dist` was removed and the two containers of the project were stopped.

## 5. Preflight of the deployed service (task 8.2)

Against `https://pos.dealer.nexia.cl`, with `Origin: https://admin.dealer.nexia.cl` (the console of `dealer`) and the request headers the screen sends:

| Request | Answer |
|---|---|
| `OPTIONS /pos/v1/operators/op-1`, `Access-Control-Request-Method: PATCH`, headers `authorization,content-type,if-match` | `HTTP/2 204`, `access-control-allow-origin: https://admin.dealer.nexia.cl`, `access-control-allow-methods: GET,PATCH,POST,PUT`, `access-control-allow-headers: authorization,content-type,if-match,if-none-match,x-correlation-id,x-sync-api-version` |
| the same for `POST` and for `PUT` on `/pos/v1/operators` | `204`, the origin and the four methods allowed |
| `Origin: https://admin.otro.nexia.cl` (not listed), method `PATCH` | `204` with no `access-control-allow-origin`: the browser refuses the call |
| a read with `Origin: https://admin.dealer.nexia.cl` | `access-control-expose-headers: etag,retry-after,x-correlation-id,...`: the browser can read the `ETag` the edit needs |

The console of `dealer` is therefore allowed to call the service with the headers it sends, once it has the address (task 10).

## Correction 2026-12-22 (after the first use on `dealer`)

The role calls of this run (`[r2]`) put roles of two permissions (`sale.create`, `till.open` or `approval.grant`), not the 15 of the base roles the page sends, so they could not show that the service refuses `return.retired-product` (a hyphen the permission pattern of P05 did not allow). The real call answers 422 `VALIDATION_FAILED` "Invalid permissions". The fix is in `pos-cloud-operator-directory` (design OQ-P05-5, task 4.3); the call with the full bodies is repeated in the report of that step once the service is fixed.

