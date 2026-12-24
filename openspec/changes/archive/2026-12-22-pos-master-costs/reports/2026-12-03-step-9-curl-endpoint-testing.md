# Step 9 Report - Manual Endpoint Testing with curl

- Date: 2026-12-03
- Change: pos-master-costs (factory job 015-pos-master-costs)
- Agent: cc-maestra-agent (builder)
- Commit under test: `18a9c36` (the later commits only add a test and rename a test)

## Setup

- Database: Docker PostgreSQL (project `job015-maestra`, port 55433) with all 54 changesets applied (`npm run db:migrate`).
- API: `npm run build`, then `node dist/scripts/dev-server.js` (the repo's local script) with `DB_USER=maestra_app`, `PORT=3015`, `MAESTRA_DB_PORT=55433`. Tokens come from the in-memory K2 stub (`DEV_TOKEN_TENANTS`), written to `.local/dev-tokens` (git-ignored, deleted afterwards). Token names in the commands below stand for the file content: `A-cost` = tenant A role `cost-manager`, `A-cost-read` = `cost-reader`, `A-write` = `catalogue-manager`, `A-audit` = `auditor`, `B-*` = the same roles for tenant B.
- Seed (throwaway data, inserted with `psql` as `postgres`): the Chile profile through `npm run profile:load -- --file test/fixtures/country-profiles/CL-v1.json`; tenants A (`aaaaaaaa-0015-...-00000000000a`) and B (`bbbbbbbb-0015-...-00000000000b`); in A the variants BUT-S (presentations kg, 250 g, pack of 6) and TOM-D (can, box of 12) and stores S-A and S-B; in B one variant BUT-S. Seed SQL: `/tmp/seed015.sql`.
- Script: `/tmp/curl015.sh`. Every command and the real response (body and `HTTP <status>`) is below. The `curl` shown elides the token and the `-s -w` flags are the ones in the script.

## Result summary

51 requests. Every status is the expected one: 201 for the writes (MANUAL x3, CORRECTION, suppliers x2, links x2), 200 for the reads, the scope changes and the retires, 409 (duplicate supplier code, duplicate link, scope change after costs), 400 (negative cost, missing and empty reason, JSON number, FIFO, TENANT scope against STORE setting, `tenantId` in the body, negative purchase price), 401, 403 (reader writes, catalogue manager reads cost), 404 (unknown variant, tenant B on tenant A's variant, unknown route), 405 (DELETE), 422 (RECEIPT, unknown store, presentation of another variant).

## 9.2 Reads on a seeded variant (tenant A, BUT-S, nothing recorded yet)

### GET costs of BUT-S
```
$ curl -s -X GET http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/costs -H 'Authorization: Bearer <A-cost-read.jwt>'
{"data":[],"message":"Costs retrieved successfully"}
HTTP 200```

### GET cost history of BUT-S
```
$ curl -s -X GET http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost-read.jwt>'
{"data":[],"pagination":{"limit":50,"nextCursor":null},"message":"Cost events retrieved successfully"}
HTTP 200```

### GET costing scope (default)
```
$ curl -s -X GET http://127.0.0.1:3015/v1/settings/costing-scope -H 'Authorization: Bearer <A-cost-read.jwt>'
{"data":{"costingScope":"STORE","rowVersion":null},"message":"Costing scope retrieved successfully"}
HTTP 200```

## 9.3 MANUAL events, record, history and audit (tenant A, store S-B)

### POST MANUAL 5,200 (opening)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'X-Correlation-Id: curl-015-1' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeId":"a0000000-0015-4000-8000-0000000000b2","unitCostPerBase":"5200.000000","reason":"opening cost"}'
{"data":{"event":{"id":"4c9ce979-c2bc-47e0-966b-53320122008f","variantId":"a0000000-0015-4000-8000-000000000011","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b2","eventType":"MANUAL","unitCostPerBase":"5200.000000","averageBefore":null,"averageAfter":null,"lastAfter":"5200.000000","supplierId":null,"purchasePresentationId":null,"documentRef":null,"correctsEventId":null,"occurredAt":"2026-12-03T17:21:32.041Z","createdAt":"2026-12-03T17:21:32.027Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":2},"record":{"variantId":"a0000000-0015-4000-8000-000000000011","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b2","currencyCode":"CLP","lastCostPerBase":"5200.000000","lastCostAt":"2026-12-03T17:21:32.041Z","averageCostPerBase":null,"averageCostAt":null,"costMethod":"WEIGHTED_AVERAGE","rowVersion":1,"createdAt":"2026-12-03T17:21:32.027Z","updatedAt":"2026-12-03T17:21:32.027Z"}},"message":"Cost event recorded successfully"}
HTTP 201```

### POST MANUAL 5,600 with average 5,353.846154 (example E1)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'X-Correlation-Id: curl-015-2' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeId":"a0000000-0015-4000-8000-0000000000b2","unitCostPerBase":"5600.000000","averageCostPerBase":"5353.846154","reason":"new supplier price"}'
{"data":{"event":{"id":"34b573a1-dcf6-4f5d-8229-dfb9073b772c","variantId":"a0000000-0015-4000-8000-000000000011","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b2","eventType":"MANUAL","unitCostPerBase":"5600.000000","averageBefore":null,"averageAfter":"5353.846154","lastAfter":"5600.000000","supplierId":null,"purchasePresentationId":null,"documentRef":null,"correctsEventId":null,"occurredAt":"2026-12-03T17:21:32.215Z","createdAt":"2026-12-03T17:21:32.205Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":4},"record":{"variantId":"a0000000-0015-4000-8000-000000000011","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b2","currencyCode":"CLP","lastCostPerBase":"5600.000000","lastCostAt":"2026-12-03T17:21:32.215Z","averageCostPerBase":"5353.846154","averageCostAt":"2026-12-03T17:21:32.215Z","costMethod":"WEIGHTED_AVERAGE","rowVersion":3,"createdAt":"2026-12-03T17:21:32.027Z","updatedAt":"2026-12-03T17:21:32.205Z"}},"message":"Cost event recorded successfully"}
HTTP 201```

### GET costs of BUT-S (derived presentation costs, CR-9)
```
$ curl -s -X GET http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/costs -H 'Authorization: Bearer <A-cost-read.jwt>'
{"data":[{"variantId":"a0000000-0015-4000-8000-000000000011","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b2","currencyCode":"CLP","lastCostPerBase":"5600.000000","lastCostAt":"2026-12-03T17:21:32.215Z","averageCostPerBase":"5353.846154","averageCostAt":"2026-12-03T17:21:32.215Z","costMethod":"WEIGHTED_AVERAGE","rowVersion":3,"createdAt":"2026-12-03T17:21:32.027Z","updatedAt":"2026-12-03T17:21:32.205Z","presentationCosts":[{"presentationId":"a0000000-0015-4000-8000-000000000013","code":"BUT-S-250","baseQuantity":"0.250000","basis":"AVERAGE","cost":"1338.4615"},{"presentationId":"a0000000-0015-4000-8000-000000000014","code":"BUT-S-250X6","baseQuantity":"1.500000","basis":"AVERAGE","cost":"8030.7692"},{"presentationId":"a0000000-0015-4000-8000-000000000012","code":"BUT-S-KG","baseQuantity":"1.000000","basis":"AVERAGE","cost":"5353.8462"}]}],"message":"Costs retrieved successfully"}
HTTP 200```

### GET cost history of BUT-S
```
$ curl -s -X GET http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events?limit=1 -H 'Authorization: Bearer <A-cost-read.jwt>'
{"data":[{"id":"34b573a1-dcf6-4f5d-8229-dfb9073b772c","variantId":"a0000000-0015-4000-8000-000000000011","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b2","eventType":"MANUAL","unitCostPerBase":"5600.000000","averageBefore":null,"averageAfter":"5353.846154","lastAfter":"5600.000000","supplierId":null,"purchasePresentationId":null,"documentRef":null,"correctsEventId":null,"occurredAt":"2026-12-03T17:21:32.215Z","createdAt":"2026-12-03T17:21:32.205Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":4}],"pagination":{"limit":1,"nextCursor":"eyJ0IjoiYWFhYWFhYWEtMDAxNS00MDAwLTgwMDAtMDAwMDAwMDAwMDBhIiwibyI6IjIwMjYtMTItMDNUMTc6MjE6MzIuMjE1MDAwWiIsImkiOiIzNGI1NzNhMS1kY2Y2LTRmNWQtODIyOS1kZmI5MDczYjc3MmMifQ"},"message":"Cost events retrieved successfully"}
HTTP 200```

### GET audit of correlation curl-015-2
```
$ curl -s -X GET http://127.0.0.1:3015/v1/audit?correlationId=curl-015-2 -H 'Authorization: Bearer <A-audit.jwt>'
{"data":[{"id":"bb77374b-c6be-45cf-8177-c92629caa40a","occurredAt":"2026-12-03T17:21:32.233360Z","actorType":"USER","actorId":"11111111-1111-4111-8111-111111111111","action":"cost.event.MANUAL","entityType":"COST_EVENT","entityId":"34b573a1-dcf6-4f5d-8229-dfb9073b772c","before":{"lastCostAt":"2026-12-03T17:21:32.041Z","averageCostAt":null,"lastCostPerBase":"5200.000000","averageCostPerBase":null},"after":{"lastCostAt":"2026-12-03T17:21:32.215Z","averageCostAt":"2026-12-03T17:21:32.215Z","lastCostPerBase":"5600.000000","averageCostPerBase":"5353.846154"},"reason":"new supplier price","correlationId":"curl-015-2","source":"API"}],"pagination":{"limit":50,"nextCursor":null},"message":"Audit entries retrieved successfully"}
HTTP 200```

### POST MANUAL tomato in store S-A (7,200 / 12 = 600)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000021/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeId":"a0000000-0015-4000-8000-0000000000b1","unitCostPerBase":"600.000000","reason":"box of 12 at 7,200"}'
{"data":{"event":{"id":"74ef1fac-033e-4810-9781-a04bc4a7f000","variantId":"a0000000-0015-4000-8000-000000000021","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b1","eventType":"MANUAL","unitCostPerBase":"600.000000","averageBefore":null,"averageAfter":null,"lastAfter":"600.000000","supplierId":null,"purchasePresentationId":null,"documentRef":null,"correctsEventId":null,"occurredAt":"2026-12-03T17:21:32.642Z","createdAt":"2026-12-03T17:21:32.632Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":6},"record":{"variantId":"a0000000-0015-4000-8000-000000000021","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b1","currencyCode":"CLP","lastCostPerBase":"600.000000","lastCostAt":"2026-12-03T17:21:32.642Z","averageCostPerBase":null,"averageCostAt":null,"costMethod":"WEIGHTED_AVERAGE","rowVersion":5,"createdAt":"2026-12-03T17:21:32.632Z","updatedAt":"2026-12-03T17:21:32.632Z"}},"message":"Cost event recorded successfully"}
HTTP 201```

## 9.4 Costing scope on the throwaway tenant B (no cost record yet)

### PUT scope TENANT (tenant B)
```
$ curl -s -X PUT http://127.0.0.1:3015/v1/settings/costing-scope -H 'Authorization: Bearer <B-cost.jwt>' -H 'Content-Type: application/json' -d '{"costingScope":"TENANT","reason":"one cost per tenant"}'
{"data":{"costingScope":"TENANT","rowVersion":1},"message":"Costing scope updated successfully"}
HTTP 200```

### GET scope (tenant B)
```
$ curl -s -X GET http://127.0.0.1:3015/v1/settings/costing-scope -H 'Authorization: Bearer <B-cost-read.jwt>'
{"data":{"costingScope":"TENANT","rowVersion":1},"message":"Costing scope retrieved successfully"}
HTTP 200```

### GET scope (tenant A is unchanged)
```
$ curl -s -X GET http://127.0.0.1:3015/v1/settings/costing-scope -H 'Authorization: Bearer <A-cost-read.jwt>'
{"data":{"costingScope":"STORE","rowVersion":null},"message":"Costing scope retrieved successfully"}
HTTP 200```

### PUT scope STORE (tenant B, restore)
```
$ curl -s -X PUT http://127.0.0.1:3015/v1/settings/costing-scope -H 'Authorization: Bearer <B-cost.jwt>' -H 'Content-Type: application/json' -d '{"costingScope":"STORE","reason":"restore"}'
{"data":{"costingScope":"STORE","rowVersion":2},"message":"Costing scope updated successfully"}
HTTP 200```

### GET scope (tenant B, restored)
```
$ curl -s -X GET http://127.0.0.1:3015/v1/settings/costing-scope -H 'Authorization: Bearer <B-cost-read.jwt>'
{"data":{"costingScope":"STORE","rowVersion":2},"message":"Costing scope retrieved successfully"}
HTTP 200```

### PUT scope TENANT on tenant A, which has cost records (409)
```
$ curl -s -X PUT http://127.0.0.1:3015/v1/settings/costing-scope -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"costingScope":"TENANT"}'
{"message":"The costing scope cannot change once cost records exist: a migration of the cost records is required","code":"COSTING_SCOPE_LOCKED"}
HTTP 409```

## 9.5 Suppliers and links (tenant A)

### POST supplier FOODS-B
```
$ curl -s -X POST http://127.0.0.1:3015/v1/suppliers -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"code":"FOODS-B","name":"Foods B"}'
{"data":{"id":"532b5102-b8bc-4660-a118-23aadcb86d7a","code":"FOODS-B","name":"Foods B","externalKey":null,"status":"ACTIVE","retiredAt":null,"rowVersion":7,"createdAt":"2026-12-03T17:21:33.314Z","updatedAt":"2026-12-03T17:21:33.314Z"},"message":"Supplier created successfully"}
HTTP 201```

### POST supplier FOODS-C
```
$ curl -s -X POST http://127.0.0.1:3015/v1/suppliers -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"code":"FOODS-C","name":"Foods C","externalKey":"BP-100"}'
{"data":{"id":"1750ef58-f682-4049-a75b-118187c2bfa1","code":"FOODS-C","name":"Foods C","externalKey":"BP-100","status":"ACTIVE","retiredAt":null,"rowVersion":8,"createdAt":"2026-12-03T17:21:33.410Z","updatedAt":"2026-12-03T17:21:33.410Z"},"message":"Supplier created successfully"}
HTTP 201```

### POST duplicate supplier code (409)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/suppliers -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"code":"FOODS-B","name":"Again"}'
{"message":"a supplier with this code already exists","code":"SUPPLIER_CODE_TAKEN"}
HTTP 409```

### GET suppliers
```
$ curl -s -X GET http://127.0.0.1:3015/v1/suppliers -H 'Authorization: Bearer <A-cost-read.jwt>'
{"data":[{"id":"532b5102-b8bc-4660-a118-23aadcb86d7a","code":"FOODS-B","name":"Foods B","externalKey":null,"status":"ACTIVE","retiredAt":null,"rowVersion":7,"createdAt":"2026-12-03T17:21:33.314Z","updatedAt":"2026-12-03T17:21:33.314Z"},{"id":"1750ef58-f682-4049-a75b-118187c2bfa1","code":"FOODS-C","name":"Foods C","externalKey":"BP-100","status":"ACTIVE","retiredAt":null,"rowVersion":8,"createdAt":"2026-12-03T17:21:33.410Z","updatedAt":"2026-12-03T17:21:33.410Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Suppliers retrieved successfully"}
HTTP 200```

### POST link TOM-D / Foods B / T12 at 7,200, preferred
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000021/suppliers -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"supplierId":"532b5102-b8bc-4660-a118-23aadcb86d7a","purchasePresentationId":"a0000000-0015-4000-8000-000000000023","lastPurchasePrice":"7200","isPreferred":true}'
{"data":{"id":"2797d3b4-e2e2-46ca-b682-4642f94de0a1","variantId":"a0000000-0015-4000-8000-000000000021","supplierId":"532b5102-b8bc-4660-a118-23aadcb86d7a","purchasePresentationId":"a0000000-0015-4000-8000-000000000023","supplierItemCode":null,"lastPurchasePrice":"7200.0000","purchaseCurrency":"CLP","lastPurchaseAt":null,"isPreferred":true,"baseQuantity":"12.000000","computedCostPerBase":"600.000000","status":"ACTIVE","retiredAt":null,"rowVersion":9,"createdAt":"2026-12-03T17:21:33.893Z","updatedAt":"2026-12-03T17:21:33.893Z"},"message":"Supplier link created successfully"}
HTTP 201```

### POST duplicate link (409)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000021/suppliers -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"supplierId":"532b5102-b8bc-4660-a118-23aadcb86d7a","purchasePresentationId":"a0000000-0015-4000-8000-000000000023"}'
{"message":"The variant is already linked to this supplier and presentation","code":"LINK_EXISTS"}
HTTP 409```

### POST link with a presentation of another variant (422)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000021/suppliers -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"supplierId":"1750ef58-f682-4049-a75b-118187c2bfa1","purchasePresentationId":"a0000000-0015-4000-8000-000000000012"}'
{"message":"The purchase presentation is not one of the variant","code":"PRESENTATION_NOT_OF_VARIANT"}
HTTP 422```

### POST link with a negative purchase price (400)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000021/suppliers -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"supplierId":"1750ef58-f682-4049-a75b-118187c2bfa1","purchasePresentationId":"a0000000-0015-4000-8000-000000000022","lastPurchasePrice":"-1"}'
{"message":"lastPurchasePrice must be 0 or more","code":"NEGATIVE_COST"}
HTTP 400```

### POST second link Foods C on the unit presentation at 610
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000021/suppliers -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"supplierId":"1750ef58-f682-4049-a75b-118187c2bfa1","purchasePresentationId":"a0000000-0015-4000-8000-000000000022","lastPurchasePrice":"610"}'
{"data":{"id":"c87ff74e-0fe8-4b63-8f68-517ed347b767","variantId":"a0000000-0015-4000-8000-000000000021","supplierId":"1750ef58-f682-4049-a75b-118187c2bfa1","purchasePresentationId":"a0000000-0015-4000-8000-000000000022","supplierItemCode":null,"lastPurchasePrice":"610.0000","purchaseCurrency":"CLP","lastPurchaseAt":null,"isPreferred":false,"baseQuantity":"1.000000","computedCostPerBase":"610.000000","status":"ACTIVE","retiredAt":null,"rowVersion":10,"createdAt":"2026-12-03T17:21:34.281Z","updatedAt":"2026-12-03T17:21:34.281Z"},"message":"Supplier link created successfully"}
HTTP 201```

### PATCH link C: make it preferred (B stops being preferred)
```
$ curl -s -X PATCH http://127.0.0.1:3015/v1/variant-suppliers/c87ff74e-0fe8-4b63-8f68-517ed347b767 -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"isPreferred":true}'
{"data":{"id":"c87ff74e-0fe8-4b63-8f68-517ed347b767","variantId":"a0000000-0015-4000-8000-000000000021","supplierId":"1750ef58-f682-4049-a75b-118187c2bfa1","purchasePresentationId":"a0000000-0015-4000-8000-000000000022","supplierItemCode":null,"lastPurchasePrice":"610.0000","purchaseCurrency":"CLP","lastPurchaseAt":null,"isPreferred":true,"baseQuantity":"1.000000","computedCostPerBase":"610.000000","status":"ACTIVE","retiredAt":null,"rowVersion":12,"createdAt":"2026-12-03T17:21:34.281Z","updatedAt":"2026-12-03T17:21:34.491Z"},"message":"Supplier link updated successfully"}
HTTP 200```

### GET links of TOM-D (exactly one preferred)
```
$ curl -s -X GET http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000021/suppliers -H 'Authorization: Bearer <A-cost-read.jwt>'
{"data":[{"id":"2797d3b4-e2e2-46ca-b682-4642f94de0a1","variantId":"a0000000-0015-4000-8000-000000000021","supplierId":"532b5102-b8bc-4660-a118-23aadcb86d7a","purchasePresentationId":"a0000000-0015-4000-8000-000000000023","supplierItemCode":null,"lastPurchasePrice":"7200.0000","purchaseCurrency":"CLP","lastPurchaseAt":null,"isPreferred":false,"baseQuantity":"12.000000","computedCostPerBase":"600.000000","status":"ACTIVE","retiredAt":null,"rowVersion":11,"createdAt":"2026-12-03T17:21:33.893Z","updatedAt":"2026-12-03T17:21:34.491Z"},{"id":"c87ff74e-0fe8-4b63-8f68-517ed347b767","variantId":"a0000000-0015-4000-8000-000000000021","supplierId":"1750ef58-f682-4049-a75b-118187c2bfa1","purchasePresentationId":"a0000000-0015-4000-8000-000000000022","supplierItemCode":null,"lastPurchasePrice":"610.0000","purchaseCurrency":"CLP","lastPurchaseAt":null,"isPreferred":true,"baseQuantity":"1.000000","computedCostPerBase":"610.000000","status":"ACTIVE","retiredAt":null,"rowVersion":12,"createdAt":"2026-12-03T17:21:34.281Z","updatedAt":"2026-12-03T17:21:34.491Z"}],"message":"Supplier links retrieved successfully"}
HTTP 200```

### GET costs of TOM-D (the preferred change moved no cost)
```
$ curl -s -X GET http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000021/costs -H 'Authorization: Bearer <A-cost-read.jwt>'
{"data":[{"variantId":"a0000000-0015-4000-8000-000000000021","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b1","currencyCode":"CLP","lastCostPerBase":"600.000000","lastCostAt":"2026-12-03T17:21:32.642Z","averageCostPerBase":null,"averageCostAt":null,"costMethod":"WEIGHTED_AVERAGE","rowVersion":5,"createdAt":"2026-12-03T17:21:32.632Z","updatedAt":"2026-12-03T17:21:32.632Z","presentationCosts":[{"presentationId":"a0000000-0015-4000-8000-000000000023","code":"TOM-D-T12","baseQuantity":"12.000000","basis":"LAST","cost":"7200.0000"},{"presentationId":"a0000000-0015-4000-8000-000000000022","code":"TOM-D-U","baseQuantity":"1.000000","basis":"LAST","cost":"600.0000"}]}],"message":"Costs retrieved successfully"}
HTTP 200```

### POST retire supplier Foods B (links retire with it)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/suppliers/532b5102-b8bc-4660-a118-23aadcb86d7a/retire -H 'Authorization: Bearer <A-cost.jwt>'
{"data":{"id":"532b5102-b8bc-4660-a118-23aadcb86d7a","code":"FOODS-B","name":"Foods B","externalKey":null,"status":"RETIRED","retiredAt":"2026-12-03T17:21:34.776Z","rowVersion":14,"createdAt":"2026-12-03T17:21:33.314Z","updatedAt":"2026-12-03T17:21:34.776Z"},"message":"Supplier retired successfully"}
HTTP 200```

### GET supplier Foods B (still readable, RETIRED)
```
$ curl -s -X GET http://127.0.0.1:3015/v1/suppliers/532b5102-b8bc-4660-a118-23aadcb86d7a -H 'Authorization: Bearer <A-cost-read.jwt>'
{"data":{"id":"532b5102-b8bc-4660-a118-23aadcb86d7a","code":"FOODS-B","name":"Foods B","externalKey":null,"status":"RETIRED","retiredAt":"2026-12-03T17:21:34.776Z","rowVersion":14,"createdAt":"2026-12-03T17:21:33.314Z","updatedAt":"2026-12-03T17:21:34.776Z"},"message":"Supplier retrieved successfully"}
HTTP 200```

### GET links of TOM-D with status ALL
```
$ curl -s -X GET http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000021/suppliers?status=ALL -H 'Authorization: Bearer <A-cost-read.jwt>'
{"data":[{"id":"2797d3b4-e2e2-46ca-b682-4642f94de0a1","variantId":"a0000000-0015-4000-8000-000000000021","supplierId":"532b5102-b8bc-4660-a118-23aadcb86d7a","purchasePresentationId":"a0000000-0015-4000-8000-000000000023","supplierItemCode":null,"lastPurchasePrice":"7200.0000","purchaseCurrency":"CLP","lastPurchaseAt":null,"isPreferred":false,"baseQuantity":"12.000000","computedCostPerBase":"600.000000","status":"RETIRED","retiredAt":"2026-12-03T17:21:34.776Z","rowVersion":13,"createdAt":"2026-12-03T17:21:33.893Z","updatedAt":"2026-12-03T17:21:34.776Z"},{"id":"c87ff74e-0fe8-4b63-8f68-517ed347b767","variantId":"a0000000-0015-4000-8000-000000000021","supplierId":"1750ef58-f682-4049-a75b-118187c2bfa1","purchasePresentationId":"a0000000-0015-4000-8000-000000000022","supplierItemCode":null,"lastPurchasePrice":"610.0000","purchaseCurrency":"CLP","lastPurchaseAt":null,"isPreferred":true,"baseQuantity":"1.000000","computedCostPerBase":"610.000000","status":"ACTIVE","retiredAt":null,"rowVersion":12,"createdAt":"2026-12-03T17:21:34.281Z","updatedAt":"2026-12-03T17:21:34.491Z"}],"message":"Supplier links retrieved successfully"}
HTTP 200```

### POST retire link C
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variant-suppliers/c87ff74e-0fe8-4b63-8f68-517ed347b767/retire -H 'Authorization: Bearer <A-cost.jwt>'
{"data":{"id":"c87ff74e-0fe8-4b63-8f68-517ed347b767","variantId":"a0000000-0015-4000-8000-000000000021","supplierId":"1750ef58-f682-4049-a75b-118187c2bfa1","purchasePresentationId":"a0000000-0015-4000-8000-000000000022","supplierItemCode":null,"lastPurchasePrice":"610.0000","purchaseCurrency":"CLP","lastPurchaseAt":null,"isPreferred":false,"baseQuantity":"1.000000","computedCostPerBase":"610.000000","status":"RETIRED","retiredAt":"2026-12-03T17:21:35.070Z","rowVersion":15,"createdAt":"2026-12-03T17:21:34.281Z","updatedAt":"2026-12-03T17:21:35.070Z"},"message":"Supplier link retired successfully"}
HTTP 200```

## 9.6 Error cases

### Negative cost (400)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeId":"a0000000-0015-4000-8000-0000000000b2","unitCostPerBase":"-1.000000","reason":"negative"}'
{"message":"unitCostPerBase must be 0 or more","code":"NEGATIVE_COST"}
HTTP 400```

### Missing reason (400)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeId":"a0000000-0015-4000-8000-0000000000b2","unitCostPerBase":"5600"}'
{"message":"The request body is not valid","code":"VALIDATION_ERROR","details":{"issues":[{"path":"/reason","message":"Invalid input: expected string, received undefined"}]}}
HTTP 400```

### Empty reason (400)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeId":"a0000000-0015-4000-8000-0000000000b2","unitCostPerBase":"5600","reason":" "}'
{"message":"reason is required for a cost event","code":"VALIDATION_ERROR","details":{"field":"reason"}}
HTTP 400```

### No permission: cost-reader token (403)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost-read.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeId":"a0000000-0015-4000-8000-0000000000b2","unitCostPerBase":"5600","reason":"x"}'
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}
HTTP 403```

### No permission: catalogue manager reads cost (403)
```
$ curl -s -X GET http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/costs -H 'Authorization: Bearer <A-write.jwt>'
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}
HTTP 403```

### No token (401)
```
$ curl -s -X GET http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/costs
{"message":"A valid bearer token is required","code":"UNAUTHORIZED"}
HTTP 401```

### Unknown variant (404)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/00000000-0000-4000-8000-000000000000/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeId":"a0000000-0015-4000-8000-0000000000b2","unitCostPerBase":"5600","reason":"x"}'
{"message":"The variant was not found","code":"NOT_FOUND"}
HTTP 404```

### Cross-tenant variant: tenant B token reads variant of tenant A (404)
```
$ curl -s -X GET http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/costs -H 'Authorization: Bearer <B-cost-read.jwt>'
{"message":"The variant was not found","code":"NOT_FOUND"}
HTTP 404```

### Cross-tenant variant: tenant B token writes variant of tenant A (404)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <B-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","unitCostPerBase":"5600","reason":"x"}'
{"message":"The variant was not found","code":"NOT_FOUND"}
HTTP 404```

### Cost as a JSON number (400 DECIMAL_MUST_BE_STRING)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeId":"a0000000-0015-4000-8000-0000000000b2","unitCostPerBase":5600.000000,"reason":"float"}'
{"message":"Decimals must be sent as strings","code":"DECIMAL_MUST_BE_STRING","details":{"path":"/unitCostPerBase"}}
HTTP 400```

### RECEIPT event (422)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"RECEIPT","scopeId":"a0000000-0015-4000-8000-0000000000b2","unitCostPerBase":"5600","reason":"x"}'
{"message":"RECEIPT events are reserved for the inventory module","code":"RECEIPT_RESERVED"}
HTTP 422```

### FIFO method (400)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeId":"a0000000-0015-4000-8000-0000000000b2","unitCostPerBase":"5600","costMethod":"FIFO","reason":"x"}'
{"message":"The cost method FIFO is not available in Phase 1","code":"COST_METHOD_NOT_AVAILABLE","details":{"field":"costMethod"}}
HTTP 400```

### Unknown store (422)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeId":"00000000-0000-4000-8000-000000000000","unitCostPerBase":"5600","reason":"x"}'
{"message":"The store is not a store of the tenant","code":"STORE_NOT_FOUND","details":{"field":"scopeId"}}
HTTP 422```

### TENANT scope while the setting is STORE (400)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeType":"TENANT","unitCostPerBase":"5600","reason":"x"}'
{"message":"The costing scope of the tenant is STORE: an event with scope type TENANT is refused","code":"COST_SCOPE_MISMATCH","details":{"field":"scopeType"}}
HTTP 400```

### tenantId in the body (400)
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"MANUAL","scopeId":"a0000000-0015-4000-8000-0000000000b2","unitCostPerBase":"5600","reason":"x","tenantId":"bbbbbbbb-0015-4000-8000-00000000000b"}'
{"message":"The request body is not valid","code":"VALIDATION_ERROR","details":{"issues":[{"path":"/","message":"Unrecognized key: \"tenantId\""}]}}
HTTP 400```

### DELETE of a cost event route (405, no DELETE routes)
```
$ curl -s -X DELETE http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>'
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
HTTP 405```

### Purchase order route does not exist (404)
```
$ curl -s -X GET http://127.0.0.1:3015/v1/purchase-orders -H 'Authorization: Bearer <A-cost.jwt>'
{"message":"The resource was not found","code":"NOT_FOUND"}
HTTP 404```

## CORRECTION of the 5,200 event

### POST CORRECTION of the 5,200 event to 5,250
```
$ curl -s -X POST http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost.jwt>' -H 'Content-Type: application/json' -d '{"eventType":"CORRECTION","scopeId":"a0000000-0015-4000-8000-0000000000b2","correctsEventId":"4c9ce979-c2bc-47e0-966b-53320122008f","unitCostPerBase":"5250.000000","reason":"typo in the opening cost"}'
{"data":{"event":{"id":"1f87c974-0208-4cdf-9ace-3c7b60fcb457","variantId":"a0000000-0015-4000-8000-000000000011","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b2","eventType":"CORRECTION","unitCostPerBase":"5250.000000","averageBefore":"5353.846154","averageAfter":"5353.846154","lastAfter":"5600.000000","supplierId":null,"purchasePresentationId":null,"documentRef":null,"correctsEventId":"4c9ce979-c2bc-47e0-966b-53320122008f","occurredAt":"2026-12-03T17:21:32.041Z","createdAt":"2026-12-03T17:21:36.911Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":17},"record":{"variantId":"a0000000-0015-4000-8000-000000000011","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b2","currencyCode":"CLP","lastCostPerBase":"5600.000000","lastCostAt":"2026-12-03T17:21:32.215Z","averageCostPerBase":"5353.846154","averageCostAt":"2026-12-03T17:21:32.215Z","costMethod":"WEIGHTED_AVERAGE","rowVersion":16,"createdAt":"2026-12-03T17:21:32.027Z","updatedAt":"2026-12-03T17:21:36.911Z"}},"message":"Cost event recorded successfully"}
HTTP 201```

### GET history: three rows, the original still 5,200
```
$ curl -s -X GET http://127.0.0.1:3015/v1/variants/a0000000-0015-4000-8000-000000000011/cost-events -H 'Authorization: Bearer <A-cost-read.jwt>'
{"data":[{"id":"34b573a1-dcf6-4f5d-8229-dfb9073b772c","variantId":"a0000000-0015-4000-8000-000000000011","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b2","eventType":"MANUAL","unitCostPerBase":"5600.000000","averageBefore":null,"averageAfter":"5353.846154","lastAfter":"5600.000000","supplierId":null,"purchasePresentationId":null,"documentRef":null,"correctsEventId":null,"occurredAt":"2026-12-03T17:21:32.215Z","createdAt":"2026-12-03T17:21:32.205Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":4},{"id":"4c9ce979-c2bc-47e0-966b-53320122008f","variantId":"a0000000-0015-4000-8000-000000000011","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b2","eventType":"MANUAL","unitCostPerBase":"5200.000000","averageBefore":null,"averageAfter":null,"lastAfter":"5200.000000","supplierId":null,"purchasePresentationId":null,"documentRef":null,"correctsEventId":null,"occurredAt":"2026-12-03T17:21:32.041Z","createdAt":"2026-12-03T17:21:32.027Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":2},{"id":"1f87c974-0208-4cdf-9ace-3c7b60fcb457","variantId":"a0000000-0015-4000-8000-000000000011","scopeType":"STORE","scopeId":"a0000000-0015-4000-8000-0000000000b2","eventType":"CORRECTION","unitCostPerBase":"5250.000000","averageBefore":"5353.846154","averageAfter":"5353.846154","lastAfter":"5600.000000","supplierId":null,"purchasePresentationId":null,"documentRef":null,"correctsEventId":"4c9ce979-c2bc-47e0-966b-53320122008f","occurredAt":"2026-12-03T17:21:32.041Z","createdAt":"2026-12-03T17:21:36.911Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":17}],"pagination":{"limit":50,"nextCursor":null},"message":"Cost events retrieved successfully"}
HTTP 200```

### GET audit of cost actions
```
$ curl -s -X GET http://127.0.0.1:3015/v1/audit?action=cost.event.CORRECTION -H 'Authorization: Bearer <A-audit.jwt>'
{"data":[{"id":"08ce7d96-0de6-4a75-ae06-3c0fe65d560a","occurredAt":"2026-12-03T17:21:36.941507Z","actorType":"USER","actorId":"11111111-1111-4111-8111-111111111111","action":"cost.event.CORRECTION","entityType":"COST_EVENT","entityId":"1f87c974-0208-4cdf-9ace-3c7b60fcb457","before":{},"after":{},"reason":"typo in the opening cost","correlationId":"fb194639-456b-48aa-98b6-b645e5681ed8","source":"API"}],"pagination":{"limit":50,"nextCursor":null},"message":"Audit entries retrieved successfully"}
HTTP 200```

## Cleanup and database state (task 9.7)

Cleanup (`/tmp/cleanup015.sql`, `psql` as `postgres`): delete the two throwaway tenants from `tenant_ref` (the foreign keys cascade, the append-only trigger of `cost_event` allows the cascade), delete the loaded Chile profile rows, stop the server, delete `.local`.

Baseline comparison (`/tmp/baseline.sql`), before the seed and after the cleanup:

| Item | Baseline | After cleanup |
|---|---|---|
| `supplier_ref`, `variant_supplier`, `cost_record`, `cost_event`, `tenant_cost_setting` | 0 each | 0 each |
| `tenant_ref` | 0 | 0 |
| `country_profile`, `tax_rate` | 0, 0 | 0, 0 |
| `databasechangelog` | 31 (5 cost changesets) | 31 (5) |
| `audit_log` rows with `cost.%` actions | 0 | **15** |

State restored: yes, except for the 15 audit entries. `audit_log` is append-only (grants, trigger, no FK to `tenant_ref` on purpose, B14), so the entries of the throwaway tenants cannot be removed and remain by design. They belong to deleted tenants and are not readable by any live tenant. They disappear with `docker compose down -v` (run at the end of the job). The 15 entries are: 4 `cost.event.*` (3 MANUAL, 1 CORRECTION), 2 `cost.scope.change`, and 9 `cost.supplier_ref.change` (2 supplier creations, 2 link creations, the preferred switch as 1 clear plus 1 update, the retire of Foods B as 1 link retire plus 1 supplier retire, and the retire of link C).

## Outcome
- Step 9 status: PASS
- Blocking issues: none
