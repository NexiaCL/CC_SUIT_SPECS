# Step 7 Report - Manual Endpoint Testing with curl

- Date: 2026-12-03
- Change: pos-master-audit
- Agent: cc-maestra-agent (factory job 013-pos-master-audit)
- Worktree: `.factory-worktrees/013-pos-master-audit/CC_SUIT_MAESTRA`, branch `factory/013-pos-master-audit` (main merged in, so the price engine and the barcodes are present)

## Environment and data (tasks 7.1 and 7.7)

- Node v22.22.3. `MAESTRA_DB_PORT=55453 MAESTRA_PGBOUNCER_PORT=56453 COMPOSE_PROJECT_NAME=job013-maestra`. API: `node dist/scripts/dev-server.js` (`npm run dev` builds it) with `PORT=3013`, connecting as `maestra_app`. 26 changesets applied on a fresh volume (audit changesets are now 0025 and 0026).
- Throwaway tenants created by SQL as the bootstrap role: `11111111-1111-4111-8111-111111111111` (token `A`) and `22222222-2222-4222-8222-222222222222` (token `B`). Chile profile loaded with `npm run profile:load`. Tokens: `A-write` (catalogue-manager), `A-price` (price-manager), `A-audit` and `B-audit` (role `auditor`). `A-audit.jwt` and `B-audit.jwt` come from `scripts/dev-server.ts`.
- Baseline taken before the checks: `pg_dump -Fc` (150,747 bytes). Counts (`audit_log`, `DATABASECHANGELOG`, `tenant_ref`, `price_entry`, `barcode`): 0, 26, 0, 0, 0.
- Counts after the checks, before the restore: 10, 26, 2, 2, 1.
- Restore: API stopped, then `pg_restore --clean --if-exists` of the dump. Counts after the restore: 0, 26, 0, 0, 0. `audit_log` is still owned by `maestra_migrator`, has row security forced and keeps its 3 triggers. State equals the baseline: Yes. `audit_log` rows cannot be deleted by any role, so the restore is by dump.
- `docker compose down -v` is run at the end of the job.

## Findings during the run

- The price writes of main are now audited. The second price version (1590 to 1690, reason `SUPPLIER_INCREASE`) writes exactly one `price.version.add` entry. `before` and `after` hold only changed fields and the decimal keeps the API scale, so the entry says `"1590.0000"` and `"1690.0000"` where the spec example says `"1590"` and `"1690"`.
- A first, partial run (setup, two price versions) was discarded by restoring the baseline dump. The report below is the second, complete run on the restored database.
- Source is `API` for every entry: no route sets `UI` yet (the HTTP layer has no header for it).
- Unit and product setup used base quantity 1 for the presentation, since the product needs a presentation with base quantity 1.

# Curl run, server on 127.0.0.1:3013, database port 55453

## Setup through the real API (tenant A)

#### unit
```
$ curl -s -X POST -H 'Authorization: Bearer <A-write>' -H 'Content-Type: application/json' -d '{"code":"unit","name":"Unit","dimension":"COUNT","factorToReference":"1","isReference":true,"quantityScale":0}' http://127.0.0.1:3013/v1/units
HTTP 201
{"data":{"id":"478cf3ca-fb3d-488a-a292-d5544eae375a","code":"unit","name":"Unit","dimension":"COUNT","factorToReference":"1.000000000","isReference":true,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":1,"createdAt":"2026-12-03T15:51:14.799Z","updatedAt":"2026-12-03T15:51:14.799Z"},"message":"Unit created successfully"}
```

#### product butter
```
$ curl -s -X POST -H 'Authorization: Bearer <A-write>' -H 'Content-Type: application/json' -d '{"code":"BUT","name":"Butter","baseUnitId":"478cf3ca-fb3d-488a-a292-d5544eae375a","taxAssignments":[{"countryCode":"CL","taxCategoryCode":"STANDARD","validFrom":"2020-01-01T00:00:00Z"}],"variants":[{"code":"BUT-S","name":"Butter salted","isDefault":true,"presentations":[{"code":"BUT-S-250","name":"Butter 250 g","quantityKind":"FIXED","baseQuantity":"1.000000","canSell":true,"isDefaultSale":true}]}]}' http://127.0.0.1:3013/v1/products
HTTP 201
{"data":{"id":"a2719b53-054d-4533-aee6-2714d2a59fd8","code":"BUT","name":"Butter","description":null,"categoryId":null,"baseUnitId":"478cf3ca-fb3d-488a-a292-d5544eae375a","isStocked":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":2,"createdAt":"2026-12-03T15:51:14.996Z","updatedAt":"2026-12-03T15:51:14.996Z","variants":[{"id":"e76e4cd4-3a39-4e57-854e-feba4ca90323","productId":"a2719b53-054d-4533-aee6-2714d2a59fd8","code":"BUT-S","name":"Butter salted","isDefault":true,"variationKey":"","attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":3,"createdAt":"2026-12-03T15:51:14.996Z","updatedAt":"2026-12-03T15:51:14.996Z","presentations":[{"id":"782d695c-bbe7-42b5-bee1-f96d84759758","variantId":"e76e4cd4-3a39-4e57-854e-feba4ca90323","code":"BUT-S-250","name":"Butter 250 g","quantityKind":"FIXED","baseQuantity":"1.000000","label":null,"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":4,"createdAt":"2026-12-03T15:51:14.996Z","updatedAt":"2026-12-03T15:51:14.996Z"}]}],"taxAssignments":[{"id":"9ea65afd-e9e3-4f77-966a-1062e7942e17","productId":"a2719b53-054d-4533-aee6-2714d2a59fd8","countryCode":"CL","taxCategoryCode":"STANDARD","validFrom":"2020-01-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","rowVersion":5}]},"message":"Product created successfully"}
```

## 7.2 Price change then GET /v1/audit filtered by entity

#### price list
```
$ curl -s -X POST -H 'Authorization: Bearer <A-price>' -H 'Content-Type: application/json' -d '{"code":"PL-STD","name":"Standard","countryCode":"CL","isTenantDefault":true}' http://127.0.0.1:3013/v1/price-lists
HTTP 201
{"data":{"id":"b2f1c05d-ed64-4faa-b30a-8c45b930bb0c","code":"PL-STD","name":"Standard","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":true,"validFrom":null,"validTo":null,"publishedAt":null,"status":"ACTIVE","retiredAt":null,"rowVersion":6,"createdAt":"2026-12-03T15:51:15.209Z","updatedAt":"2026-12-03T15:51:15.209Z"},"message":"Price list created successfully"}
```

#### price 1590
```
$ curl -s -X POST -H 'Authorization: Bearer <A-price>' -H 'Content-Type: application/json' -d '{"presentationId":"782d695c-bbe7-42b5-bee1-f96d84759758","unitPrice":"1590"}' http://127.0.0.1:3013/v1/price-lists/b2f1c05d-ed64-4faa-b30a-8c45b930bb0c/entries
HTTP 201
{"data":{"id":"a644d9cb-b20d-4a9d-9a86-653a54367998","entryKey":"b0cb7aff-7b7f-43db-ba40-443a30c42fdf","versionNo":1,"priceListId":"b2f1c05d-ed64-4faa-b30a-8c45b930bb0c","presentationId":"782d695c-bbe7-42b5-bee1-f96d84759758","minQuantity":"1.000000","unitPrice":"1590.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-12-03T15:51:15.383Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T15:51:15.383Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":7},"message":"Price version added successfully"}
```

#### price 1690, reason SUPPLIER_INCREASE
```
$ curl -s -X POST -H 'Authorization: Bearer <A-price>' -H 'Content-Type: application/json' -d '{"presentationId":"782d695c-bbe7-42b5-bee1-f96d84759758","unitPrice":"1690","reasonCode":"SUPPLIER_INCREASE"}' http://127.0.0.1:3013/v1/price-lists/b2f1c05d-ed64-4faa-b30a-8c45b930bb0c/entries
HTTP 201
{"data":{"id":"52ed3a47-6c26-40ae-9012-e250d861a3d3","entryKey":"b0cb7aff-7b7f-43db-ba40-443a30c42fdf","versionNo":2,"priceListId":"b2f1c05d-ed64-4faa-b30a-8c45b930bb0c","presentationId":"782d695c-bbe7-42b5-bee1-f96d84759758","minQuantity":"1.000000","unitPrice":"1690.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-12-03T15:51:15.469Z","validTo":null,"isActive":true,"reasonCode":"SUPPLIER_INCREASE","sourceRef":null,"createdAt":"2026-12-03T15:51:15.469Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":8},"message":"Price version added successfully"}
```

#### audit by entityType PRICE_ENTRY and action price.version.add
```
$ curl -s -X GET -H 'Authorization: Bearer <A-audit>' http://127.0.0.1:3013/v1/audit?entityType=PRICE_ENTRY&action=price.version.add
HTTP 200
{"data":[{"id":"217cbc5f-64db-409d-8348-240082350da4","occurredAt":"2026-12-03T15:51:15.411148Z","actorType":"USER","actorId":"11111111-1111-4111-8111-111111111111","action":"price.version.add","entityType":"PRICE_ENTRY","entityId":"a644d9cb-b20d-4a9d-9a86-653a54367998","before":null,"after":{"isActive":true,"unitPrice":"1590.0000","validFrom":"2026-12-03T15:51:15.383Z","versionNo":1,"minQuantity":"1.000000","priceListId":"b2f1c05d-ed64-4faa-b30a-8c45b930bb0c","presentationId":"782d695c-bbe7-42b5-bee1-f96d84759758"},"reason":"UNSPECIFIED","correlationId":"price-run-1","source":"API"},{"id":"8dfdf10a-227a-45c2-932e-ea93f252b1d5","occurredAt":"2026-12-03T15:51:15.490685Z","actorType":"USER","actorId":"11111111-1111-4111-8111-111111111111","action":"price.version.add","entityType":"PRICE_ENTRY","entityId":"52ed3a47-6c26-40ae-9012-e250d861a3d3","before":{"unitPrice":"1590.0000"},"after":{"isActive":true,"unitPrice":"1690.0000","validFrom":"2026-12-03T15:51:15.469Z","versionNo":2,"minQuantity":"1.000000","priceListId":"b2f1c05d-ed64-4faa-b30a-8c45b930bb0c","presentationId":"782d695c-bbe7-42b5-bee1-f96d84759758"},"reason":"SUPPLIER_INCREASE","correlationId":"price-run-2","source":"API"}],"pagination":{"limit":50,"nextCursor":null},"message":"Audit entries retrieved successfully"}
```

#### audit by entityId (the second version row)
```
$ curl -s -X GET -H 'Authorization: Bearer <A-audit>' http://127.0.0.1:3013/v1/audit?entityId=52ed3a47-6c26-40ae-9012-e250d861a3d3
HTTP 200
{"data":[{"id":"8dfdf10a-227a-45c2-932e-ea93f252b1d5","occurredAt":"2026-12-03T15:51:15.490685Z","actorType":"USER","actorId":"11111111-1111-4111-8111-111111111111","action":"price.version.add","entityType":"PRICE_ENTRY","entityId":"52ed3a47-6c26-40ae-9012-e250d861a3d3","before":{"unitPrice":"1590.0000"},"after":{"isActive":true,"unitPrice":"1690.0000","validFrom":"2026-12-03T15:51:15.469Z","versionNo":2,"minQuantity":"1.000000","priceListId":"b2f1c05d-ed64-4faa-b30a-8c45b930bb0c","presentationId":"782d695c-bbe7-42b5-bee1-f96d84759758"},"reason":"SUPPLIER_INCREASE","correlationId":"price-run-2","source":"API"}],"pagination":{"limit":50,"nextCursor":null},"message":"Audit entries retrieved successfully"}
```

#### audit by correlation id price-run-2
```
$ curl -s -X GET -H 'Authorization: Bearer <A-audit>' http://127.0.0.1:3013/v1/audit?correlationId=price-run-2
HTTP 200
{"data":[{"id":"8dfdf10a-227a-45c2-932e-ea93f252b1d5","occurredAt":"2026-12-03T15:51:15.490685Z","actorType":"USER","actorId":"11111111-1111-4111-8111-111111111111","action":"price.version.add","entityType":"PRICE_ENTRY","entityId":"52ed3a47-6c26-40ae-9012-e250d861a3d3","before":{"unitPrice":"1590.0000"},"after":{"isActive":true,"unitPrice":"1690.0000","validFrom":"2026-12-03T15:51:15.469Z","versionNo":2,"minQuantity":"1.000000","priceListId":"b2f1c05d-ed64-4faa-b30a-8c45b930bb0c","presentationId":"782d695c-bbe7-42b5-bee1-f96d84759758"},"reason":"SUPPLIER_INCREASE","correlationId":"price-run-2","source":"API"}],"pagination":{"limit":50,"nextCursor":null},"message":"Audit entries retrieved successfully"}
```

## Barcode writes are audited

#### register barcode
```
$ curl -s -X POST -H 'Authorization: Bearer <A-write>' -H 'Content-Type: application/json' -d '{"presentationId":"782d695c-bbe7-42b5-bee1-f96d84759758","symbology":"EAN_13","rawCode":"9000000000018"}' http://127.0.0.1:3013/v1/barcodes
HTTP 201
{"data":{"id":"d96cf163-ac6e-4d36-b4fe-a878187f93a9","presentationId":"782d695c-bbe7-42b5-bee1-f96d84759758","symbology":"EAN_13","codeNamespace":"GTIN","rawCode":"9000000000018","normalizedCode":"09000000000018","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":true,"status":"ACTIVE","validFrom":"2026-12-03T15:51:15.921Z","retiredAt":null,"retireReason":null,"activeSlot":1,"rowVersion":9},"warnings":[],"message":"Barcode registered successfully"}
```

#### retire barcode with reason
```
$ curl -s -X POST -H 'Authorization: Bearer <A-write>' -H 'Content-Type: application/json' -d '{"reason":"LABEL_CHANGE"}' http://127.0.0.1:3013/v1/barcodes/d96cf163-ac6e-4d36-b4fe-a878187f93a9/retire
HTTP 200
{"data":{"id":"d96cf163-ac6e-4d36-b4fe-a878187f93a9","presentationId":"782d695c-bbe7-42b5-bee1-f96d84759758","symbology":"EAN_13","codeNamespace":"GTIN","rawCode":"9000000000018","normalizedCode":"09000000000018","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":false,"status":"RETIRED","validFrom":"2026-12-03T15:51:15.921Z","retiredAt":"2026-12-03T15:51:16.185Z","retireReason":"LABEL_CHANGE","activeSlot":null,"rowVersion":10},"message":"Barcode retired successfully"}
```

#### audit by correlation id bc-run-1
```
$ curl -s -X GET -H 'Authorization: Bearer <A-audit>' http://127.0.0.1:3013/v1/audit?correlationId=bc-run-1
HTTP 200
{"data":[{"id":"24e78b35-a27a-4209-abfa-aaee6196c550","occurredAt":"2026-12-03T15:51:15.938365Z","actorType":"USER","actorId":"11111111-1111-4111-8111-111111111111","action":"barcode.create","entityType":"BARCODE","entityId":"d96cf163-ac6e-4d36-b4fe-a878187f93a9","before":null,"after":{"id":"d96cf163-ac6e-4d36-b4fe-a878187f93a9","source":"MANUAL","status":"ACTIVE","rawCode":"9000000000018","isPrimary":true,"retiredAt":null,"symbology":"EAN_13","validFrom":"2026-12-03T15:51:15.921Z","activeSlot":1,"rowVersion":9,"retireReason":null,"scopeStoreId":null,"codeNamespace":"GTIN","normalizedCode":"09000000000018","presentationId":"782d695c-bbe7-42b5-bee1-f96d84759758","checkDigitValid":true},"reason":null,"correlationId":"bc-run-1","source":"API"},{"id":"0e73db47-14f0-42a5-85e5-a6e8b7cd155d","occurredAt":"2026-12-03T15:51:16.213966Z","actorType":"USER","actorId":"11111111-1111-4111-8111-111111111111","action":"barcode.retire","entityType":"BARCODE","entityId":"d96cf163-ac6e-4d36-b4fe-a878187f93a9","before":{"status":"ACTIVE","isPrimary":true,"retiredAt":null,"activeSlot":1,"rowVersion":9,"retireReason":null},"after":{"status":"RETIRED","isPrimary":false,"retiredAt":"2026-12-03T15:51:16.185Z","activeSlot":null,"rowVersion":10,"retireReason":"LABEL_CHANGE"},"reason":"LABEL_CHANGE","correlationId":"bc-run-1","source":"API"}],"pagination":{"limit":50,"nextCursor":null},"message":"Audit entries retrieved successfully"}
```

## 7.3 Paging with limit=2

#### page 1
```
$ curl -s -X GET -H 'Authorization: Bearer <A-audit>' http://127.0.0.1:3013/v1/audit?limit=2
HTTP 200
{"data":[{"id":"7896b148-ea13-4864-a8f1-9836f0d02daf","occurredAt":"2026-12-03T15:51:14.845521Z","actorType":"USER","actorId":"11111111-1111-4111-8111-111111111111","action":"catalogue.unit.create","entityType":"UNIT_OF_MEASURE","entityId":"478cf3ca-fb3d-488a-a292-d5544eae375a","before":null,"after":{"id":"478cf3ca-fb3d-488a-a292-d5544eae375a","code":"unit","name":"Unit","status":"ACTIVE","createdAt":"2026-12-03T15:51:14.799Z","dimension":"COUNT","retiredAt":null,"updatedAt":"2026-12-03T15:51:14.799Z","rowVersion":1,"isReference":true,"quantityScale":0,"factorToReference":"1.000000000"},"reason":null,"correlationId":"curl-29416","source":"API"},{"id":"ca5a2214-6903-40c7-9241-2d1ce2c87d71","occurredAt":"2026-12-03T15:51:15.021098Z","actorType":"USER","actorId":"11111111-1111-4111-8111-111111111111","action":"catalogue.product.create","entityType":"PRODUCT","entityId":"a2719b53-054d-4533-aee6-2714d2a59fd8","before":null,"after":{"id":"a2719b53-054d-4533-aee6-2714d2a59fd8","code":"BUT","name":"Butter","status":"ACTIVE","createdAt":"2026-12-03T15:51:14.996Z","isStocked":true,"retiredAt":null,"updatedAt":"2026-12-03T15:51:14.996Z","attributes":null,"baseUnitId":"478cf3ca-fb3d-488a-a292-d5544eae375a","categoryId":null,"rowVersion":2,"description":null},"reason":null,"correlationId":"curl-3009","source":"API"}],"pagination":{"limit":2,"nextCursor":"eyJ0IjoiMTExMTExMTEtMTExMS00MTExLTgxMTEtMTExMTExMTExMTExIiwibyI6IjIwMjYtMTItMDNUMTU6NTE6MTUuMDIxMDk4WiIsImkiOiJjYTVhMjIxNC02OTAzLTQwYzctOTI0MS0yZDFjZTJjODdkNzEifQ"},"message":"Audit entries retrieved successfully"}
```

#### page 2
```
$ curl -s -X GET -H 'Authorization: Bearer <A-audit>' http://127.0.0.1:3013/v1/audit?limit=2&cursor=eyJ0IjoiMTExMTExMTEtMTExMS00MTExLTgxMTEtMTExMTExMTExMTExIiwibyI6IjIwMjYtMTItMDNUMTU6NTE6MTUuMDIxMDk4WiIsImkiOiJjYTVhMjIxNC02OTAzLTQwYzctOTI0MS0yZDFjZTJjODdkNzEifQ
HTTP 200
{"data":[{"id":"9054dfb7-d8c1-41a3-93d6-a6a4b6c95717","occurredAt":"2026-12-03T15:51:15.032963Z","actorType":"USER","actorId":"11111111-1111-4111-8111-111111111111","action":"catalogue.variant.create","entityType":"VARIANT","entityId":"e76e4cd4-3a39-4e57-854e-feba4ca90323","before":null,"after":{"id":"e76e4cd4-3a39-4e57-854e-feba4ca90323","code":"BUT-S","name":"Butter salted","status":"ACTIVE","createdAt":"2026-12-03T15:51:14.996Z","isDefault":true,"productId":"a2719b53-054d-4533-aee6-2714d2a59fd8","retiredAt":null,"updatedAt":"2026-12-03T15:51:14.996Z","attributes":null,"rowVersion":3,"variationKey":""},"reason":null,"correlationId":"curl-3009","source":"API"},{"id":"a696ca45-029b-469a-9551-e5cb27f33dcb","occurredAt":"2026-12-03T15:51:15.048537Z","actorType":"USER","actorId":"11111111-1111-4111-8111-111111111111","action":"catalogue.presentation.create","entityType":"PRESENTATION","entityId":"782d695c-bbe7-42b5-bee1-f96d84759758","before":null,"after":{"id":"782d695c-bbe7-42b5-bee1-f96d84759758","code":"BUT-S-250","name":"Butter 250 g","label":null,"canBuy":false,"status":"ACTIVE","canSell":true,"canCount":false,"createdAt":"2026-12-03T15:51:14.996Z","retiredAt":null,"updatedAt":"2026-12-03T15:51:14.996Z","variantId":"e76e4cd4-3a39-4e57-854e-feba4ca90323","attributes":null,"rowVersion":4,"baseQuantity":"1.000000","minIncrement":null,"quantityKind":"FIXED","isDefaultSale":true},"reason":null,"correlationId":"curl-3009","source":"API"}],"pagination":{"limit":2,"nextCursor":"eyJ0IjoiMTExMTExMTEtMTExMS00MTExLTgxMTEtMTExMTExMTExMTExIiwibyI6IjIwMjYtMTItMDNUMTU6NTE6MTUuMDQ4NTM3WiIsImkiOiJhNjk2Y2E0NS0wMjliLTQ2OWEtOTU1MS1lNWNiMjdmMzNkY2IifQ"},"message":"Audit entries retrieved successfully"}
```

## 7.4 Error cases

#### no token
```
$ curl -s -X GET -H 'Authorization: Bearer <none>' http://127.0.0.1:3013/v1/audit
HTTP 401
{"message":"A valid bearer token is required","code":"UNAUTHORIZED"}
```

#### token without audit.read (catalogue-manager)
```
$ curl -s -X GET -H 'Authorization: Bearer <A-write>' http://127.0.0.1:3013/v1/audit
HTTP 403
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}
```

#### unknown tenantId parameter
```
$ curl -s -X GET -H 'Authorization: Bearer <A-audit>' http://127.0.0.1:3013/v1/audit?tenantId=22222222-2222-4222-8222-222222222222
HTTP 400
{"message":"unknown parameter tenantId","code":"VALIDATION_ERROR"}
```

#### limit above 200
```
$ curl -s -X GET -H 'Authorization: Bearer <A-audit>' http://127.0.0.1:3013/v1/audit?limit=500
HTTP 400
{"message":"limit must be between 1 and 200","code":"VALIDATION_ERROR"}
```

## 7.5 Tenant isolation (tenant B token asks for tenant A entity)

#### tenant B, entityId of tenant A
```
$ curl -s -X GET -H 'Authorization: Bearer <B-audit>' http://127.0.0.1:3013/v1/audit?entityId=52ed3a47-6c26-40ae-9012-e250d861a3d3
HTTP 200
{"data":[],"pagination":{"limit":50,"nextCursor":null},"message":"Audit entries retrieved successfully"}
```

#### tenant B, everything
```
$ curl -s -X GET -H 'Authorization: Bearer <B-audit>' http://127.0.0.1:3013/v1/audit
HTTP 200
{"data":[],"pagination":{"limit":50,"nextCursor":null},"message":"Audit entries retrieved successfully"}
```

## 7.6 No write route

#### PUT /v1/audit
```
$ curl -s -X PUT -H 'Authorization: Bearer <A-audit>' -H 'Content-Type: application/json' -d '{}' http://127.0.0.1:3013/v1/audit
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

#### PATCH /v1/audit
```
$ curl -s -X PATCH -H 'Authorization: Bearer <A-audit>' -H 'Content-Type: application/json' -d '{}' http://127.0.0.1:3013/v1/audit
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

#### DELETE /v1/audit
```
$ curl -s -X DELETE -H 'Authorization: Bearer <A-audit>' -H 'Content-Type: application/json' -d '{}' http://127.0.0.1:3013/v1/audit
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

#### POST /v1/audit
```
$ curl -s -X POST -H 'Authorization: Bearer <A-audit>' -H 'Content-Type: application/json' -d '{}' http://127.0.0.1:3013/v1/audit
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

#### DELETE /v1/audit/52ed3a47-6c26-40ae-9012-e250d861a3d3
```
$ curl -s -X DELETE -H 'Authorization: Bearer <A-audit>' http://127.0.0.1:3013/v1/audit/52ed3a47-6c26-40ae-9012-e250d861a3d3
HTTP 404
{"message":"The resource was not found","code":"NOT_FOUND"}
```

## SQL checks on audit_log (task 7.6)

Run through `docker exec ... psql` against the Dockerized database, each statement inside `BEGIN ... ROLLBACK` with the tenant setting `app.tenant_id` set.

| Role | UPDATE | DELETE | TRUNCATE |
| --- | --- | --- | --- |
| `maestra_app` | `ERROR: permission denied for table audit_log` | `ERROR: permission denied for table audit_log` | `ERROR: permission denied for table audit_log` |
| `maestra_migrator` (owner) | `ERROR: audit_log is append-only (UPDATE rejected)` | `ERROR: audit_log is append-only (DELETE rejected)` | `ERROR: audit_log is append-only (TRUNCATE rejected)` |

The owner errors come from the PL/pgSQL function `audit_log_reject_change()`.
