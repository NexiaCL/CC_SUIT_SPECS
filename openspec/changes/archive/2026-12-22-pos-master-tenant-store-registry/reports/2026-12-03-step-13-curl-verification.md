# Step 13 Report - Manual Endpoint Testing with curl

- Date: 2026-12-03
- Change: pos-master-tenant-store-registry
- Agent: cc-maestra-agent (factory job 007)
- Stack: PostgreSQL 16.16 in Docker (port 55433), Liquibase applied, the local API server `npm run dev` (node:http over the same router and handlers the Lambda uses) on 127.0.0.1:3007, tokens signed by an in-memory K2 stub key set. Output below is real, copied from the run of `/tmp/job007-curl.sh`.
- Deviations from the task text: `serverless invoke local` is replaced by `npm run consume:local` (the Serverless Framework is not a dependency of the scaffold). It calls the same SQS handler (`createSqsHandler`) with the same batch JSON. `npm run simulate` is the simulator CLI. Token values are elided as `$TA` (tenant A, role `catalogue-reader`), `$TB` (tenant B) and `$TNS` (tenant A, role `cashier`, no read permission). Response bodies print without a trailing newline, so the closing fence follows the JSON.

## 13.1 Baseline

```
$ scripts: database state dump (psql metrics)
rows tenant_ref: 0
rows tenant_change_counter: 0
rows store_ref: 0
rows processed_event: 0
rows rejected_event: 0
roles: maestra_app(super=false,bypassrls=false), maestra_consumer(super=false,bypassrls=false), maestra_migrator(super=false,bypassrls=false)
databasechangelog rows: 4
tables: databasechangelog,databasechangeloglock,processed_event,rejected_event,store_ref,tenant_change_counter,tenant_ref
```
## 13.2 Inject events through the consumer

```
$ npm run -s simulate -- basic --out /tmp/job007-batch.json
{"tenantA":"fa518dcc-1b68-4072-84fb-867feebecbfb","tenantB":"5d0c838c-acae-4765-bbca-5978f3c9147d","storeOneOfA":"48244ffb-dee0-4c0a-9a49-4069244f0ef2","storeTwoOfA":"b1db8e85-c506-48b3-bb96-661b8271b8ee","storeOfB":"b0cb071b-5fa1-4073-9ce8-988a62f65666"}
```

```
$ npm run -s consume:local -- /tmp/job007-batch.json | tail -3
{"level":"INFO","code":"EVENT_PROCESSED","eventId":"6ea64b02-f992-4b35-a78a-658b8b4bfdb4","eventType":"tenant-activated","tenantId":"5d0c838c-acae-4765-bbca-5978f3c9147d","status":"APPLIED"}
{"level":"INFO","code":"EVENT_PROCESSED","eventId":"3d76684f-bdf1-4a3e-81d3-6f690ca63b41","eventType":"store-created","tenantId":"5d0c838c-acae-4765-bbca-5978f3c9147d","status":"APPLIED"}
{"batchItemFailures":[]}
```

```
$ PSQL -c "SELECT tenant_id, country_code, country_profile_version, entitlements FROM tenant_ref ORDER BY country_code, tenant_id"
              tenant_id               | country_code | country_profile_version |                                       entitlements                                        
--------------------------------------+--------------+-------------------------+-------------------------------------------------------------------------------------------
 5d0c838c-acae-4765-bbca-5978f3c9147d | CL           |                       1 | {"max_stores": 4, "module.pos": true, "max_terminals": 24, "module.product_master": true}
 fa518dcc-1b68-4072-84fb-867feebecbfb | CL           |                       1 | {"max_stores": 2}
(2 rows)

```

```
$ PSQL -c "SELECT tenant_id, value FROM tenant_change_counter ORDER BY tenant_id"
              tenant_id               | value 
--------------------------------------+-------
 5d0c838c-acae-4765-bbca-5978f3c9147d |     1
 fa518dcc-1b68-4072-84fb-867feebecbfb |     2
(2 rows)

```

```
$ PSQL -c "SELECT tenant_id, store_id, code, name, status, source_version, row_version FROM store_ref ORDER BY tenant_id, code"
              tenant_id               |               store_id               | code |   name    | status | source_version | row_version 
--------------------------------------+--------------------------------------+------+-----------+--------+----------------+-------------
 5d0c838c-acae-4765-bbca-5978f3c9147d | b0cb071b-5fa1-4073-9ce8-988a62f65666 | B01  | Bee Store | ACTIVE |              1 |           1
 fa518dcc-1b68-4072-84fb-867feebecbfb | 48244ffb-dee0-4c0a-9a49-4069244f0ef2 | S01  | Store One | ACTIVE |              1 |           1
 fa518dcc-1b68-4072-84fb-867feebecbfb | b1db8e85-c506-48b3-bb96-661b8271b8ee | S02  | Store Two | ACTIVE |              1 |           2
(3 rows)

```

```
$ PSQL -c "SELECT tenant_id, event_type, outcome FROM processed_event ORDER BY tenant_id, event_type"
              tenant_id               |    event_type    | outcome 
--------------------------------------+------------------+---------
 5d0c838c-acae-4765-bbca-5978f3c9147d | store-created    | APPLIED
 5d0c838c-acae-4765-bbca-5978f3c9147d | tenant-activated | APPLIED
 fa518dcc-1b68-4072-84fb-867feebecbfb | store-created    | APPLIED
 fa518dcc-1b68-4072-84fb-867feebecbfb | store-created    | APPLIED
 fa518dcc-1b68-4072-84fb-867feebecbfb | tenant-activated | APPLIED
(5 rows)

```
## Start the API (port 3007)

```
$ cat /tmp/job007-api.log; ls .local/dev-tokens
master API on http://127.0.0.1:3007 (tokens in /Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/007-pos-master-tenant-store-registry/CC_SUIT_MAESTRA/.local/dev-tokens)
A-no-scope.jwt
A.jwt
B-no-scope.jwt
B.jwt
```
## 13.3 GET /v1/stores as tenant A (token elided as $TA)

```
$ curl -sS -i -H "Authorization: Bearer $TA" http://127.0.0.1:3007/v1/stores
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
Date: Thu, 03 Dec 2026 05:44:24 GMT
Connection: keep-alive
Keep-Alive: timeout=5
Transfer-Encoding: chunked

{"data":[{"storeId":"48244ffb-dee0-4c0a-9a49-4069244f0ef2","code":"S01","name":"Store One","countryCode":"CL","legalEntityRef":null,"status":"ACTIVE","rowVersion":1,"createdAt":"2026-12-03T05:44:21.313Z","updatedAt":"2026-12-03T05:44:21.313Z"},{"storeId":"b1db8e85-c506-48b3-bb96-661b8271b8ee","code":"S02","name":"Store Two","countryCode":"CL","legalEntityRef":null,"status":"ACTIVE","rowVersion":2,"createdAt":"2026-12-03T05:44:21.335Z","updatedAt":"2026-12-03T05:44:21.335Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Stores retrieved successfully"}```

```
$ curl -sS -i -H "Authorization: Bearer $TA" 'http://127.0.0.1:3007/v1/stores?limit=1'
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
Date: Thu, 03 Dec 2026 05:44:24 GMT
Connection: keep-alive
Keep-Alive: timeout=5
Transfer-Encoding: chunked

{"data":[{"storeId":"48244ffb-dee0-4c0a-9a49-4069244f0ef2","code":"S01","name":"Store One","countryCode":"CL","legalEntityRef":null,"status":"ACTIVE","rowVersion":1,"createdAt":"2026-12-03T05:44:21.313Z","updatedAt":"2026-12-03T05:44:21.313Z"}],"pagination":{"limit":1,"nextCursor":"UzAx"},"message":"Stores retrieved successfully"}```

```
$ curl -sS -H "Authorization: Bearer $TA" 'http://127.0.0.1:3007/v1/stores?status=RETIRED'
{"data":[],"pagination":{"limit":50,"nextCursor":null},"message":"Stores retrieved successfully"}```

```
$ curl -sS -H "Authorization: Bearer $TA" 'http://127.0.0.1:3007/v1/stores?tenantId=5d0c838c-acae-4765-bbca-5978f3c9147d'
{"data":[{"storeId":"48244ffb-dee0-4c0a-9a49-4069244f0ef2","code":"S01","name":"Store One","countryCode":"CL","legalEntityRef":null,"status":"ACTIVE","rowVersion":1,"createdAt":"2026-12-03T05:44:21.313Z","updatedAt":"2026-12-03T05:44:21.313Z"},{"storeId":"b1db8e85-c506-48b3-bb96-661b8271b8ee","code":"S02","name":"Store Two","countryCode":"CL","legalEntityRef":null,"status":"ACTIVE","rowVersion":2,"createdAt":"2026-12-03T05:44:21.335Z","updatedAt":"2026-12-03T05:44:21.335Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Stores retrieved successfully"}```
## 13.4 GET /v1/stores/{storeId}

```
$ curl -sS -i -H "Authorization: Bearer $TA" http://127.0.0.1:3007/v1/stores/48244ffb-dee0-4c0a-9a49-4069244f0ef2
HTTP/1.1 200 OK
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
Date: Thu, 03 Dec 2026 05:44:25 GMT
Connection: keep-alive
Keep-Alive: timeout=5
Transfer-Encoding: chunked

{"data":{"storeId":"48244ffb-dee0-4c0a-9a49-4069244f0ef2","code":"S01","name":"Store One","countryCode":"CL","legalEntityRef":null,"status":"ACTIVE","rowVersion":1,"createdAt":"2026-12-03T05:44:21.313Z","updatedAt":"2026-12-03T05:44:21.313Z"},"message":"Store retrieved successfully"}```

```
$ curl -sS -i -H "Authorization: Bearer $TB" http://127.0.0.1:3007/v1/stores/48244ffb-dee0-4c0a-9a49-4069244f0ef2
HTTP/1.1 404 Not Found
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
Date: Thu, 03 Dec 2026 05:44:25 GMT
Connection: keep-alive
Keep-Alive: timeout=5
Transfer-Encoding: chunked

{"message":"The resource was not found","code":"NOT_FOUND"}```

```
$ curl -sS -H "Authorization: Bearer $TB" http://127.0.0.1:3007/v1/stores
{"data":[{"storeId":"b0cb071b-5fa1-4073-9ce8-988a62f65666","code":"B01","name":"Bee Store","countryCode":"CL","legalEntityRef":null,"status":"ACTIVE","rowVersion":1,"createdAt":"2026-12-03T05:44:21.361Z","updatedAt":"2026-12-03T05:44:21.361Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Stores retrieved successfully"}```
## 13.5 Error cases

```
$ curl -sS -i http://127.0.0.1:3007/v1/stores
HTTP/1.1 401 Unauthorized
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
Date: Thu, 03 Dec 2026 05:44:25 GMT
Connection: keep-alive
Keep-Alive: timeout=5
Transfer-Encoding: chunked

{"message":"A valid bearer token is required","code":"UNAUTHORIZED"}```

```
$ curl -sS -i -H "Authorization: Bearer $TNS" http://127.0.0.1:3007/v1/stores
HTTP/1.1 403 Forbidden
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
Date: Thu, 03 Dec 2026 05:44:25 GMT
Connection: keep-alive
Keep-Alive: timeout=5
Transfer-Encoding: chunked

{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}```

```
$ curl -sS -i -H "Authorization: Bearer $TA" http://127.0.0.1:3007/v1/stores/not-a-uuid
HTTP/1.1 400 Bad Request
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
Date: Thu, 03 Dec 2026 05:44:25 GMT
Connection: keep-alive
Keep-Alive: timeout=5
Transfer-Encoding: chunked

{"message":"storeId must be a UUID","code":"VALIDATION_ERROR"}```

```
$ curl -sS -i -X POST -H "Authorization: Bearer $TA" -H 'content-type: application/json' -d '{"tenantId":"5d0c838c-acae-4765-bbca-5978f3c9147d","code":"X"}' http://127.0.0.1:3007/v1/stores
HTTP/1.1 405 Method Not Allowed
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
allow: GET
Date: Thu, 03 Dec 2026 05:44:25 GMT
Connection: keep-alive
Keep-Alive: timeout=5
Transfer-Encoding: chunked

{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}```

```
$ curl -sS -i -X DELETE -H "Authorization: Bearer $TA" http://127.0.0.1:3007/v1/stores/48244ffb-dee0-4c0a-9a49-4069244f0ef2
HTTP/1.1 405 Method Not Allowed
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
allow: GET
Date: Thu, 03 Dec 2026 05:44:25 GMT
Connection: keep-alive
Keep-Alive: timeout=5
Transfer-Encoding: chunked

{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}```

```
$ curl -sS -i -H "Authorization: Bearer $TA" http://127.0.0.1:3007/v1/products
HTTP/1.1 404 Not Found
content-type: application/json; charset=utf-8
cache-control: no-store
x-content-type-options: nosniff
Date: Thu, 03 Dec 2026 05:44:25 GMT
Connection: keep-alive
Keep-Alive: timeout=5
Transfer-Encoding: chunked

{"message":"The resource was not found","code":"NOT_FOUND"}```

```
$ PSQL -c "SELECT count(*) AS store_rows_after_write_attempts FROM store_ref"
 store_rows_after_write_attempts 
---------------------------------
                               3
(1 row)

```
## 13.6 Replay and unknown tenant

```
$ npm run -s consume:local -- /tmp/job007-batch.json | tail -1
{"batchItemFailures":[]}
```

```
$ PSQL -c "SELECT (SELECT count(*) FROM tenant_ref) AS tenant_ref, (SELECT count(*) FROM tenant_change_counter) AS counters, (SELECT count(*) FROM store_ref) AS store_ref, (SELECT count(*) FROM processed_event) AS processed_event, (SELECT sum(value) FROM tenant_change_counter) AS counter_sum, (SELECT max(row_version) FROM store_ref) AS max_row_version"
 tenant_ref | counters | store_ref | processed_event | counter_sum | max_row_version 
------------+----------+-----------+-----------------+-------------+-----------------
          2 |        2 |         3 |               5 |           3 |               2
(1 row)

```

```
$ node dist/scripts/simulate-batch.js unknown-tenant --out /tmp/job007-unknown.json
{"tenantA":"fa518dcc-1b68-4072-84fb-867feebecbfb","tenantB":"5d0c838c-acae-4765-bbca-5978f3c9147d","storeOneOfA":"48244ffb-dee0-4c0a-9a49-4069244f0ef2","storeTwoOfA":"b1db8e85-c506-48b3-bb96-661b8271b8ee","storeOfB":"b0cb071b-5fa1-4073-9ce8-988a62f65666"}
```

```
$ npm run -s consume:local -- /tmp/job007-unknown.json | tail -1
{"batchItemFailures":[{"itemIdentifier":"unknown-tenant-1"}]}
```

```
$ npm run -s consume:local -- /tmp/job007-unknown.json | tail -1
{"batchItemFailures":[{"itemIdentifier":"unknown-tenant-1"}]}
```

```
$ PSQL -c "SELECT event_id, tenant_id_claimed, event_type, reason, attempts, resolved_at FROM rejected_event"
               event_id               |          tenant_id_claimed           |  event_type   |     reason     | attempts | resolved_at 
--------------------------------------+--------------------------------------+---------------+----------------+----------+-------------
 3887f59e-4143-404f-b139-dd2531a2aee7 | 4e3c11f8-ae5c-4e86-9ebe-b633696f3f65 | store-created | UNKNOWN_TENANT |        2 | 
(1 row)

```

```
$ PSQL -c "SELECT count(*) AS store_rows FROM store_ref"
 store_rows 
------------
          3
(1 row)

```
/tmp/job007-curl.sh: line 52:  3978 Terminated: 15          nohup node dist/scripts/dev-server.js > /tmp/job007-api.log 2>&1
## 13.7 Restore

```
$ scripts: database state dump (psql metrics)
rows tenant_ref: 0
rows tenant_change_counter: 0
rows store_ref: 0
rows processed_event: 0
rows rejected_event: 0
roles: maestra_app(super=false,bypassrls=false), maestra_consumer(super=false,bypassrls=false), maestra_migrator(super=false,bypassrls=false)
databasechangelog rows: 4
tables: databasechangelog,databasechangeloglock,processed_event,rejected_event,store_ref,tenant_change_counter,tenant_ref
```

## Results against the task list

| Task | Result |
|---|---|
| 13.1 stack up, state noted | PASS (baseline above: all five tables empty, 4 changesets) |
| 13.2 inject events with the simulator CLI through the consumer, verify rows with psql | PASS: 2 `tenant_ref`, 2 counters (values 2 and 1), 3 `store_ref` (row versions 1, 2 for A and 1 for B), 5 inbox rows, `batchItemFailures: []` |
| 13.3 `GET /v1/stores` as T-A: 200 and two stores | PASS (also `limit=1` gives a `nextCursor`, `status=RETIRED` gives an empty list, a `tenantId` query parameter of T-B is ignored) |
| 13.4 `GET /v1/stores/{storeId}` found, T-B token gives 404 | PASS (200 for T-A, 404 `NOT_FOUND` for T-B, T-B list shows only its own store) |
| 13.5 error cases | PASS: no token 401 `UNAUTHORIZED`, wrong role 403 `FORBIDDEN`, malformed id 400 `VALIDATION_ERROR`, `POST` and `DELETE` 405 `METHOD_NOT_ALLOWED` with `allow: GET`, unknown path 404; store rows still 3 after the write attempts |
| 13.6 replay unchanged, unknown tenant gives one `rejected_event` row | PASS: replay returned no failure and every count, the counter sum (3) and the max row version (2) were unchanged; the unknown-tenant event was reported as a batch item failure (retry) both times, with one `rejected_event` row (`UNKNOWN_TENANT`, attempts 2) and no store row |
| 13.7 restore and compare with the baseline | PASS: tenants deleted by id as `maestra_migrator` (tenant value set; foreign keys cascade), the rejection row deleted, dev tokens removed; the final dump equals the baseline |
| 13.8 document | This file |

## 14. E2E testing with Playwright MCP

N/A. This change has no user interface (task 14.1). The administration UI for the catalogue is a separate later change.

## Outcome
- Step 13 status: PASS
- Blocking issues: none
