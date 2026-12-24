# Step 14 Report - Manual Endpoint Testing with curl

- Date: 2026-12-03
- Change: pos-master-barcodes
- Agent: cc-maestra-agent (factory job 011-pos-master-barcodes)
- Worktree: `.factory-worktrees/011-pos-master-barcodes/CC_SUIT_MAESTRA`, branch `factory/011-pos-master-barcodes`

## Environment and data (tasks 14.1 and 14.8)

- Node v22.22.3. `MAESTRA_DB_PORT=55433 MAESTRA_PGBOUNCER_PORT=56433 COMPOSE_PROJECT_NAME=job011-maestra`. API: `npm run dev` with `PORT=3011`, connecting as `maestra_app`.
- Tenants created by SQL as the bootstrap role: `T-CL-001` = `11111111-1111-4111-8111-111111111111` (token `A`), second tenant `22222222-2222-4222-8222-222222222222` (token `B`). Template units seeded with `npm run seed:units`. Country profile CL loaded with `npm run profile:load`. Stores `S-A` and `S-B` (`b0000000-0000-4000-8000-00000000000b`) inserted into `store_ref`.
- Products, price list, price entries, barcodes and patterns are created through the API in the Setup section below.
- Tokens: `A.jwt` (catalogue-reader), `A-write.jwt` (catalogue-manager: barcode read and write), `A-owner.jwt` (tenant-owner: also `barcode.reassign`), `A-price.jwt` (price-manager), `A-no-scope.jwt` (cashier). `A-owner.jwt` is new in `scripts/dev-server.ts`.
- Dump taken before the checks: `pg_dump -Fc` (144,574 bytes) of `cc_maestra`.
- Counts before the checks (`barcode`, `barcode_scale_pattern`, `tenant_barcode_setting`, `barcode_prefix_rule`, `presentation`, `product`, `price_entry`, `DATABASECHANGELOG`): 0, 0, 0, 18, 0, 0, 0, 24.
- Counts after the checks, before the restore: 8, 3, 1, 18, 4, 2, 2, 24.
- Restore (14.8): the API process was stopped, then `pg_restore --clean --if-exists` of the dump. Counts after the restore: 0, 0, 0, 18, 0, 0, 0, 24. Table owner after the restore is still `maestra_migrator`. State restored: Yes.
- Barcodes cannot be deleted through the application (no DELETE grant, DELETE answers 405), so the restore is by dump as the task says.

## Findings during the run

- First attempt: `create butter` answered 422 `NO_BASE_PRESENTATION` (the product needs a presentation with base quantity 1, my request lacked it). The request was corrected and the whole run repeated on a restored database. The report below is the last, complete run.
- A first reassignment attempt without `barcode.reassign` answered 409, not 403, because the cooling-off check comes first while 180 days are in force. The 403 is therefore shown with the cooling-off set back to 0 days.
- `2000123099996` as `EAN_13` answers 422 `RESTRICTED_PREFIX` (prefix 20 is restricted circulation in GS1 Table 1-4). The overlap example is registered as an `INTERNAL` code, as the spec describes (an exact code that starts with the scale prefix).
- The weight label `2000123012506` returns line amount 7488 and the price label `2100123029907` returns quantity 0.499 with total 2990 and engine amount 2989: both through the real price port of the price engine.
- The eight-digit UPC-E `01234505` is refused (422): the UNCONFIRMED rule flag is off by default.

## Task 15: E2E with Playwright MCP

N/A for this change: no user interface is built in increment 1.3 (the catalogue UI is a later task).

Server: `npm run dev` on port 3011 against the Dockerized PostgreSQL (port 55433), tenants T-CL-001 (A) and T-B (B).

## Setup (catalogue and price data, through the real API)

#### units
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" http://127.0.0.1:3011/v1/units
HTTP 200
{"data":[{"id":"47ce4bf3-fe1d-472a-a25c-ba466302a3a8","code":"g","name":"Gram","dimension":"MASS","factorToReference":"1.000000000","isReference":true,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":1,"createdAt":"2026-12-03T15:10:14.552Z","updatedAt":"2026-12-03T15:10:14.552Z"},{"id":"85ffe8ce-4c9f-4744-b5ca-61c76236c453","code":"kg","name":"Kilogram","dimension":"MASS","factorToReference":"1000.000000000","isReference":false,"quantityScale":3,"status":"ACTIVE","retiredAt":null,"rowVersion":2,"createdAt":"2026-12-03T15:10:14.552Z","updatedAt":"2026-12-03T15:10:14.552Z"},{"id":"afc3b3a4-11bf-4b2a-b3db-dc872a600654","code":"l","name":"Litre","dimension":"VOLUME","factorToReference":"1000.000000000","isReference":false,"quantityScale":3,"status":"ACTIVE","retiredAt":null,"rowVersion":3,"createdAt":"2026-12-03T15:10:14.552Z","updatedAt":"2026-12-03T15:10:14.552Z"},{"id":"6b7094fc-5779-47e6-a3ce-09eaba8abe65","code":"ml","name":"Millilitre","dimension":"VOLUME","factorToReference":"1.000000000","isReference":true,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":4,"createdAt":"2026-12-03T15:10:14.552Z","updatedAt":"2026-12-03T15:10:14.552Z"},{"id":"bda5eb64-109f-4580-9358-9f1f287442ea","code":"unit","name":"Unit","dimension":"COUNT","factorToReference":"1.000000000","isReference":true,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":5,"createdAt":"2026-12-03T15:10:14.552Z","updatedAt":"2026-12-03T15:10:14.552Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Units retrieved successfully"}
```

#### create butter BUT
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"code":"BUT","name":"Butter","baseUnitId":"85ffe8ce-4c9f-4744-b5ca-61c76236c453","taxAssignments":[{"countryCode":"CL","taxCategoryCode":"STANDARD","validFrom":"2020-01-01T00:00:00Z"}],"variants":[{"code":"BUT-S","name":"Butter salted","isDefault":true,"presentations":[{"code":"BUT-S-KG","name":"Butter per kg","quantityKind":"FIXED","baseQuantity":"1.000000","canBuy":true},{"code":"BUT-S-250","name":"Butter 250 g","quantityKind":"FIXED","baseQuantity":"0.250000","canSell":true,"isDefaultSale":true},{"code":"BUT-S-250X6","name":"Butter pack of 6","quantityKind":"FIXED","baseQuantity":"1.500000","canSell":true}]}]}' http://127.0.0.1:3011/v1/products
HTTP 201
{"data":{"id":"1ddb40ff-0295-4482-9bd9-74da653aef1a","code":"BUT","name":"Butter","description":null,"categoryId":null,"baseUnitId":"85ffe8ce-4c9f-4744-b5ca-61c76236c453","isStocked":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":6,"createdAt":"2026-12-03T15:13:51.891Z","updatedAt":"2026-12-03T15:13:51.891Z","variants":[{"id":"6c5d0d05-101c-435e-835f-174761485383","productId":"1ddb40ff-0295-4482-9bd9-74da653aef1a","code":"BUT-S","name":"Butter salted","isDefault":true,"variationKey":"","attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":7,"createdAt":"2026-12-03T15:13:51.891Z","updatedAt":"2026-12-03T15:13:51.891Z","presentations":[{"id":"274f7501-d6ea-4132-9fcb-6ce49d78edf0","variantId":"6c5d0d05-101c-435e-835f-174761485383","code":"BUT-S-KG","name":"Butter per kg","quantityKind":"FIXED","baseQuantity":"1.000000","label":null,"minIncrement":null,"canSell":false,"canBuy":true,"canCount":false,"isDefaultSale":false,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":8,"createdAt":"2026-12-03T15:13:51.891Z","updatedAt":"2026-12-03T15:13:51.891Z"},{"id":"a3faa087-fa31-4762-ab27-0816e7f1865c","variantId":"6c5d0d05-101c-435e-835f-174761485383","code":"BUT-S-250","name":"Butter 250 g","quantityKind":"FIXED","baseQuantity":"0.250000","label":null,"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":9,"createdAt":"2026-12-03T15:13:51.891Z","updatedAt":"2026-12-03T15:13:51.891Z"},{"id":"8043f253-a217-42b8-bd94-3997dc3a8b33","variantId":"6c5d0d05-101c-435e-835f-174761485383","code":"BUT-S-250X6","name":"Butter pack of 6","quantityKind":"FIXED","baseQuantity":"1.500000","label":null,"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":false,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":10,"createdAt":"2026-12-03T15:13:51.891Z","updatedAt":"2026-12-03T15:13:51.891Z"}]}],"taxAssignments":[{"id":"234eba32-d78b-4090-9167-bd35b2fc8eb0","productId":"1ddb40ff-0295-4482-9bd9-74da653aef1a","countryCode":"CL","taxCategoryCode":"STANDARD","validFrom":"2020-01-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","rowVersion":11}]},"message":"Product created successfully"}
```

#### create cheese CHE (sold by weight)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"code":"CHE","name":"Cheese","baseUnitId":"85ffe8ce-4c9f-4744-b5ca-61c76236c453","taxAssignments":[{"countryCode":"CL","taxCategoryCode":"STANDARD","validFrom":"2020-01-01T00:00:00Z"}],"variants":[{"code":"CHE-D","name":"Cheese","isDefault":true,"presentations":[{"code":"CHE-D-KG","name":"Cheese per kg","quantityKind":"VARIABLE","baseQuantity":"1.000000","minIncrement":"0.005","canSell":true}]}]}' http://127.0.0.1:3011/v1/products
HTTP 201
{"data":{"id":"70920fcf-f0db-4c53-a106-18b52605611c","code":"CHE","name":"Cheese","description":null,"categoryId":null,"baseUnitId":"85ffe8ce-4c9f-4744-b5ca-61c76236c453","isStocked":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":12,"createdAt":"2026-12-03T15:13:52.162Z","updatedAt":"2026-12-03T15:13:52.162Z","variants":[{"id":"08840c47-e554-4c25-bddd-5a83efe5391d","productId":"70920fcf-f0db-4c53-a106-18b52605611c","code":"CHE-D","name":"Cheese","isDefault":true,"variationKey":"","attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":13,"createdAt":"2026-12-03T15:13:52.162Z","updatedAt":"2026-12-03T15:13:52.162Z","presentations":[{"id":"9b245e61-8066-4c08-9775-71c63703e570","variantId":"08840c47-e554-4c25-bddd-5a83efe5391d","code":"CHE-D-KG","name":"Cheese per kg","quantityKind":"VARIABLE","baseQuantity":"1.000000","label":null,"minIncrement":"0.005000","canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":false,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":14,"createdAt":"2026-12-03T15:13:52.162Z","updatedAt":"2026-12-03T15:13:52.162Z"}]}],"taxAssignments":[{"id":"65848c24-6acb-4b47-93f9-d1297722203d","productId":"70920fcf-f0db-4c53-a106-18b52605611c","countryCode":"CL","taxCategoryCode":"STANDARD","validFrom":"2020-01-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","rowVersion":15}]},"message":"Product created successfully"}
```

#### price list
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"code":"PL-STD","name":"Standard","countryCode":"CL","isTenantDefault":true}' http://127.0.0.1:3011/v1/price-lists
HTTP 201
{"data":{"id":"146f59c3-9995-4de8-9075-1b80fbaf9301","code":"PL-STD","name":"Standard","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":true,"validFrom":null,"validTo":null,"publishedAt":null,"status":"ACTIVE","retiredAt":null,"rowVersion":16,"createdAt":"2026-12-03T15:13:52.411Z","updatedAt":"2026-12-03T15:13:52.411Z"},"message":"Price list created successfully"}
```

#### tenant assignment
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"priceListId":"146f59c3-9995-4de8-9075-1b80fbaf9301","scopeType":"TENANT","priority":100,"validFrom":"2026-11-01T00:00:00Z"}' http://127.0.0.1:3011/v1/price-list-assignments
HTTP 201
{"data":{"id":"8588f0f5-887d-415e-8024-e0f1fd4dee11","priceListId":"146f59c3-9995-4de8-9075-1b80fbaf9301","scopeType":"TENANT","scopeId":"11111111-1111-4111-8111-111111111111","priority":100,"isLocked":false,"validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":17,"createdAt":"2026-12-03T15:13:52.559Z"},"message":"Price list assignment created successfully"}
```

#### price cheese 5990 per kg
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"9b245e61-8066-4c08-9775-71c63703e570","unitPrice":"5990","minQuantity":"0.005","validFrom":"2026-11-01T00:00:00Z"}' http://127.0.0.1:3011/v1/price-lists/146f59c3-9995-4de8-9075-1b80fbaf9301/entries
HTTP 201
{"data":{"id":"77a81012-2224-4a56-94c9-cce10a0108e0","entryKey":"ca88184c-5c12-4a41-90b8-5c31ae141eed","versionNo":1,"priceListId":"146f59c3-9995-4de8-9075-1b80fbaf9301","presentationId":"9b245e61-8066-4c08-9775-71c63703e570","minQuantity":"0.005000","unitPrice":"5990.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T15:13:52.682Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":18},"message":"Price version added successfully"}
```

#### price butter 1790
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","unitPrice":"1790","validFrom":"2026-11-01T00:00:00Z"}' http://127.0.0.1:3011/v1/price-lists/146f59c3-9995-4de8-9075-1b80fbaf9301/entries
HTTP 201
{"data":{"id":"72209498-c527-48a3-8625-47cd7e177f68","entryKey":"152bb68f-a4c5-49f9-8871-7b1317988423","versionNo":1,"priceListId":"146f59c3-9995-4de8-9075-1b80fbaf9301","presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","minQuantity":"1.000000","unitPrice":"1790.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T15:13:52.828Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":19},"message":"Price version added successfully"}
```

## 14.2 GET

#### register the first barcode (needed to read)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","rawCode":"9000000000018"}' http://127.0.0.1:3011/v1/barcodes
HTTP 201
{"data":{"id":"310fd1a5-b687-4b4f-a839-c5eec1577e1f","presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","codeNamespace":"GTIN","rawCode":"9000000000018","normalizedCode":"09000000000018","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":true,"status":"ACTIVE","validFrom":"2026-12-03T15:13:53.012Z","retiredAt":null,"retireReason":null,"activeSlot":1,"rowVersion":20},"warnings":[],"message":"Barcode registered successfully"}
```

#### list barcodes of BUT-S-250
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" http://127.0.0.1:3011/v1/presentations/a3faa087-fa31-4762-ab27-0816e7f1865c/barcodes
HTTP 200
{"data":[{"id":"310fd1a5-b687-4b4f-a839-c5eec1577e1f","presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","codeNamespace":"GTIN","rawCode":"9000000000018","normalizedCode":"09000000000018","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":true,"status":"ACTIVE","validFrom":"2026-12-03T15:13:53.012Z","retiredAt":null,"retireReason":null,"activeSlot":1,"rowVersion":20}],"message":"Barcodes retrieved successfully"}
```

#### fetch one by id
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" http://127.0.0.1:3011/v1/barcodes/310fd1a5-b687-4b4f-a839-c5eec1577e1f
HTTP 200
{"data":{"id":"310fd1a5-b687-4b4f-a839-c5eec1577e1f","presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","codeNamespace":"GTIN","rawCode":"9000000000018","normalizedCode":"09000000000018","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":true,"status":"ACTIVE","validFrom":"2026-12-03T15:13:53.012Z","retiredAt":null,"retireReason":null,"activeSlot":1,"rowVersion":20},"message":"Barcode retrieved successfully"}
```

#### read settings (defaults)
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" http://127.0.0.1:3011/v1/barcode-settings
HTTP 200
{"data":{"checkDigitPolicy":"STRICT","reuseCoolingDays":0,"retiredSalePolicy":"BLOCK"},"message":"Barcode settings retrieved successfully"}
```

#### list patterns (none yet)
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" http://127.0.0.1:3011/v1/barcode-scale-patterns
HTTP 200
{"data":[],"message":"Scale patterns retrieved successfully"}
```

## 14.3 POST

#### register 9000000000018 again, same presentation (200, same id)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","rawCode":"9000000000018"}' http://127.0.0.1:3011/v1/barcodes
HTTP 200
{"data":{"id":"310fd1a5-b687-4b4f-a839-c5eec1577e1f","presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","codeNamespace":"GTIN","rawCode":"9000000000018","normalizedCode":"09000000000018","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":true,"status":"ACTIVE","validFrom":"2026-12-03T15:13:53.012Z","retiredAt":null,"retireReason":null,"activeSlot":1,"rowVersion":20},"warnings":[],"message":"Barcode already registered"}
```

#### same code for another presentation (409)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"EAN_13","rawCode":"9000000000018"}' http://127.0.0.1:3011/v1/barcodes
HTTP 409
{"message":"The code is active on another presentation","code":"BARCODE_CONFLICT","details":{"presentationCode":"BUT-S-250"}}
```

#### 9000000000019 under STRICT (422, bad check digit)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","rawCode":"9000000000019"}' http://127.0.0.1:3011/v1/barcodes
HTTP 422
{"message":"The check digit of the code is wrong","code":"BAD_CHECK_DIGIT"}
```

#### 2070000000001 (422 RESTRICTED_PREFIX)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","rawCode":"2070000000001"}' http://127.0.0.1:3011/v1/barcodes
HTTP 422
{"message":"A restricted-circulation code is not a GTIN","code":"RESTRICTED_PREFIX","details":{"hint":"Register it as INTERNAL or SCALE_ITEM"}}
```

#### 9900000000004 (422 NOT_A_PRODUCT)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","rawCode":"9900000000004"}' http://127.0.0.1:3011/v1/barcodes
HTTP 422
{"message":"The code is in a range that is not a product","code":"NOT_A_PRODUCT"}
```

#### GS1-128 string with a lot (BC-6: only AI 01 kept)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"GS1_128","rawCode":"010900000000002510LOT42"}' http://127.0.0.1:3011/v1/barcodes
HTTP 201
{"data":{"id":"5f6f20af-e03b-4452-ad6a-26526576b8de","presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"GS1_128","codeNamespace":"GTIN","rawCode":"0109000000000025","normalizedCode":"09000000000025","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":true,"status":"ACTIVE","validFrom":"2026-12-03T15:13:54.000Z","retiredAt":null,"retireReason":null,"activeSlot":1,"rowVersion":21},"warnings":[],"message":"Barcode registered successfully"}
```

#### UPC-E 123450 (six digits, number system 0)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"UPC_E","rawCode":"123450"}' http://127.0.0.1:3011/v1/barcodes
HTTP 201
{"data":{"id":"6bd9913e-2585-4a3e-a1bd-530bbe64bd37","presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"UPC_E","codeNamespace":"GTIN","rawCode":"123450","normalizedCode":"00012000003455","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":false,"status":"ACTIVE","validFrom":"2026-12-03T15:13:54.087Z","retiredAt":null,"retireReason":null,"activeSlot":1,"rowVersion":22},"warnings":[],"message":"Barcode registered successfully"}
```

#### UPC-E eight-digit 01234505 (UNCONFIRMED rule flag off by default: 422)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"UPC_E","rawCode":"01234505"}' http://127.0.0.1:3011/v1/barcodes
HTTP 422
{"message":"The code does not match the symbology","code":"INVALID_CODE_FORMAT","details":{"hint":"INVALID_LENGTH"}}
```

#### SCALE_ITEM 00123 for the cheese
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"9b245e61-8066-4c08-9775-71c63703e570","symbology":"SCALE_ITEM","rawCode":"00123"}' http://127.0.0.1:3011/v1/barcodes
HTTP 201
{"data":{"id":"ccdab540-9a87-4b22-b720-54285d5c704b","presentationId":"9b245e61-8066-4c08-9775-71c63703e570","symbology":"SCALE_ITEM","codeNamespace":"SCALE_ITEM","rawCode":"00123","normalizedCode":"00123","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":true,"status":"ACTIVE","validFrom":"2026-12-03T15:13:54.283Z","retiredAt":null,"retireReason":null,"activeSlot":1,"rowVersion":23},"warnings":[],"message":"Barcode registered successfully"}
```

#### create pattern TEN-20-W
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"name":"TEN-20-W","appliesToSymbology":"EAN_13","totalLength":13,"prefix":"20","itemCodeStart":3,"itemCodeLength":5,"valueStart":8,"valueLength":5,"valueKind":"WEIGHT","valueDecimals":0,"valueUomId":"47ce4bf3-fe1d-472a-a25c-ba466302a3a8","priority":10}' http://127.0.0.1:3011/v1/barcode-scale-patterns
HTTP 201
{"data":{"id":"73944710-ed80-48be-b001-42a96a10bcc1","name":"TEN-20-W","scopeStoreId":null,"appliesToSymbology":"EAN_13","totalLength":13,"prefix":"20","itemCodeStart":3,"itemCodeLength":5,"valueStart":8,"valueLength":5,"valueKind":"WEIGHT","valueDecimals":0,"valueUomId":"47ce4bf3-fe1d-472a-a25c-ba466302a3a8","valueCheckDigit":"NONE","priceMismatchTolerance":null,"priority":10,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":24},"warnings":[],"message":"Scale pattern created successfully"}
```

#### create pattern TEN-21-P
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"name":"TEN-21-P","appliesToSymbology":"EAN_13","totalLength":13,"prefix":"21","itemCodeStart":3,"itemCodeLength":5,"valueStart":8,"valueLength":5,"valueKind":"PRICE","valueDecimals":0,"priceMismatchTolerance":"5","priority":20}' http://127.0.0.1:3011/v1/barcode-scale-patterns
HTTP 201
{"data":{"id":"c8cb1328-bb19-4255-943f-5810a1657258","name":"TEN-21-P","scopeStoreId":null,"appliesToSymbology":"EAN_13","totalLength":13,"prefix":"21","itemCodeStart":3,"itemCodeLength":5,"valueStart":8,"valueLength":5,"valueKind":"PRICE","valueDecimals":0,"valueUomId":null,"valueCheckDigit":"NONE","priceMismatchTolerance":"5","priority":20,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":25},"warnings":[],"message":"Scale pattern created successfully"}
```

#### register exact EAN-13 2000123099996 (422 RESTRICTED_PREFIX, prefix 20 is restricted circulation)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"EAN_13","rawCode":"2000123099996"}' http://127.0.0.1:3011/v1/barcodes
HTTP 422
{"message":"A restricted-circulation code is not a GTIN","code":"RESTRICTED_PREFIX","details":{"hint":"Register it as INTERNAL or SCALE_ITEM"}}
```

#### register exact internal code 2000123099996 (overlaps TEN-20-W)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"INTERNAL","rawCode":"2000123099996"}' http://127.0.0.1:3011/v1/barcodes
HTTP 201
{"data":{"id":"90a5e53a-9f8e-43bd-aafe-8065102a5845","presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"INTERNAL","codeNamespace":"INTERNAL","rawCode":"2000123099996","normalizedCode":"2000123099996","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":false,"status":"ACTIVE","validFrom":"2026-12-03T15:13:54.725Z","retiredAt":null,"retireReason":null,"activeSlot":1,"rowVersion":26},"warnings":[],"message":"Barcode registered successfully"}
```

## 14.2 GET after the patterns exist

#### list patterns
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" http://127.0.0.1:3011/v1/barcode-scale-patterns
HTTP 200
{"data":[{"id":"73944710-ed80-48be-b001-42a96a10bcc1","name":"TEN-20-W","scopeStoreId":null,"appliesToSymbology":"EAN_13","totalLength":13,"prefix":"20","itemCodeStart":3,"itemCodeLength":5,"valueStart":8,"valueLength":5,"valueKind":"WEIGHT","valueDecimals":0,"valueUomId":"47ce4bf3-fe1d-472a-a25c-ba466302a3a8","valueCheckDigit":"NONE","priceMismatchTolerance":null,"priority":10,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":24},{"id":"c8cb1328-bb19-4255-943f-5810a1657258","name":"TEN-21-P","scopeStoreId":null,"appliesToSymbology":"EAN_13","totalLength":13,"prefix":"21","itemCodeStart":3,"itemCodeLength":5,"valueStart":8,"valueLength":5,"valueKind":"PRICE","valueDecimals":0,"valueUomId":null,"valueCheckDigit":"NONE","priceMismatchTolerance":"5","priority":20,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":25}],"message":"Scale patterns retrieved successfully"}
```

#### get pattern TEN-20-W
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" http://127.0.0.1:3011/v1/barcode-scale-patterns/73944710-ed80-48be-b001-42a96a10bcc1
HTTP 200
{"data":{"id":"73944710-ed80-48be-b001-42a96a10bcc1","name":"TEN-20-W","scopeStoreId":null,"appliesToSymbology":"EAN_13","totalLength":13,"prefix":"20","itemCodeStart":3,"itemCodeLength":5,"valueStart":8,"valueLength":5,"valueKind":"WEIGHT","valueDecimals":0,"valueUomId":"47ce4bf3-fe1d-472a-a25c-ba466302a3a8","valueCheckDigit":"NONE","priceMismatchTolerance":null,"priority":10,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":24},"message":"Scale pattern retrieved successfully"}
```

#### overlaps of TEN-20-W
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" http://127.0.0.1:3011/v1/barcode-scale-patterns/73944710-ed80-48be-b001-42a96a10bcc1/overlaps
HTTP 200
{"data":[{"code":"2000123099996","barcodeId":"90a5e53a-9f8e-43bd-aafe-8065102a5845","reason":"EXACT_CODE_OVERLAPS_PATTERN_PREFIX"}],"message":"Overlaps retrieved successfully"}
```

#### overlaps of TEN-21-P (none)
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" http://127.0.0.1:3011/v1/barcode-scale-patterns/c8cb1328-bb19-4255-943f-5810a1657258/overlaps
HTTP 200
{"data":[],"message":"Overlaps retrieved successfully"}
```

## 14.4 PUT (change, then revert)

#### settings to WARN and cooling-off 180
```
$ curl -s -X PUT -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"checkDigitPolicy":"WARN","reuseCoolingDays":180}' http://127.0.0.1:3011/v1/barcode-settings
HTTP 200
{"data":{"checkDigitPolicy":"WARN","reuseCoolingDays":180,"retiredSalePolicy":"BLOCK"},"message":"Barcode settings updated successfully"}
```

#### update pattern TEN-21-P priority 25
```
$ curl -s -X PUT -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"name":"TEN-21-P","appliesToSymbology":"EAN_13","totalLength":13,"prefix":"21","itemCodeStart":3,"itemCodeLength":5,"valueStart":8,"valueLength":5,"valueKind":"PRICE","valueDecimals":0,"priceMismatchTolerance":"5","priority":25}' http://127.0.0.1:3011/v1/barcode-scale-patterns/c8cb1328-bb19-4255-943f-5810a1657258
HTTP 200
{"data":{"id":"c8cb1328-bb19-4255-943f-5810a1657258","name":"TEN-21-P","scopeStoreId":null,"appliesToSymbology":"EAN_13","totalLength":13,"prefix":"21","itemCodeStart":3,"itemCodeLength":5,"valueStart":8,"valueLength":5,"valueKind":"PRICE","valueDecimals":0,"valueUomId":null,"valueCheckDigit":"NONE","priceMismatchTolerance":"5","priority":25,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":28},"warnings":[],"message":"Scale pattern updated successfully"}
```

#### bad check digit 9000000000019 under WARN (201 with a warning)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"EAN_13","rawCode":"9000000000019"}' http://127.0.0.1:3011/v1/barcodes
HTTP 201
{"data":{"id":"cfb3a3c9-4671-45a0-8527-5efb0e4d2124","presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"EAN_13","codeNamespace":"GTIN","rawCode":"9000000000019","normalizedCode":"09000000000019","checkDigitValid":false,"scopeStoreId":null,"source":"MANUAL","isPrimary":false,"status":"ACTIVE","validFrom":"2026-12-03T15:13:55.583Z","retiredAt":null,"retireReason":null,"activeSlot":1,"rowVersion":29},"warnings":["CHECK_DIGIT_INVALID"],"message":"Barcode registered successfully"}
```

#### invalid setting value (422)
```
$ curl -s -X PUT -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"checkDigitPolicy":"LAX"}' http://127.0.0.1:3011/v1/barcode-settings
HTTP 422
{"message":"checkDigitPolicy has an invalid value","code":"INVALID_SETTING","details":{"field":"checkDigitPolicy"}}
```

## 14.5 Retire, cooling-off, 403, 405

#### retire a barcode (reason required: without a reason 4xx)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{}' http://127.0.0.1:3011/v1/barcodes/cfb3a3c9-4671-45a0-8527-5efb0e4d2124/retire
HTTP 422
{"message":"A reason is required","code":"REASON_REQUIRED"}
```

#### retire a barcode with a reason
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"reason":"LABEL_CHANGE"}' http://127.0.0.1:3011/v1/barcodes/cfb3a3c9-4671-45a0-8527-5efb0e4d2124/retire
HTTP 200
{"data":{"id":"cfb3a3c9-4671-45a0-8527-5efb0e4d2124","presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"EAN_13","codeNamespace":"GTIN","rawCode":"9000000000019","normalizedCode":"09000000000019","checkDigitValid":false,"scopeStoreId":null,"source":"MANUAL","isPrimary":false,"status":"RETIRED","validFrom":"2026-12-03T15:13:55.583Z","retiredAt":"2026-12-03T15:13:55.826Z","retireReason":"LABEL_CHANGE","activeSlot":null,"rowVersion":30},"message":"Barcode retired successfully"}
```

#### register valid 9000000000117 for the pack of 6
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"EAN_13","rawCode":"9000000000117"}' http://127.0.0.1:3011/v1/barcodes
HTTP 201
{"data":{"id":"5b0a649e-3ed1-44b1-bf40-e690527e472a","presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"EAN_13","codeNamespace":"GTIN","rawCode":"9000000000117","normalizedCode":"09000000000117","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":false,"status":"ACTIVE","validFrom":"2026-12-03T15:13:55.915Z","retiredAt":null,"retireReason":null,"activeSlot":1,"rowVersion":31},"warnings":[],"message":"Barcode registered successfully"}
```

#### retire it
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"reason":"LABEL_CHANGE"}' http://127.0.0.1:3011/v1/barcodes/5b0a649e-3ed1-44b1-bf40-e690527e472a/retire
HTTP 200
{"data":{"id":"5b0a649e-3ed1-44b1-bf40-e690527e472a","presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","symbology":"EAN_13","codeNamespace":"GTIN","rawCode":"9000000000117","normalizedCode":"09000000000117","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":false,"status":"RETIRED","validFrom":"2026-12-03T15:13:55.915Z","retiredAt":"2026-12-03T15:13:56.027Z","retireReason":"LABEL_CHANGE","activeSlot":null,"rowVersion":32},"message":"Barcode retired successfully"}
```

#### reassign 9000000000117 to BUT-S-250 inside the 180-day cooling-off (owner token, 409)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-owner.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","rawCode":"9000000000117","reason":"PACK_REPLACES_SINGLE"}' http://127.0.0.1:3011/v1/barcodes
HTTP 409
{"message":"The retired code is still cooling off","code":"COOLING_OFF_ACTIVE","details":{"availableFrom":"2027-06-01T15:13:56.027Z"}}
```

#### retire pattern TEN-21-P
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"reason":"REPLACED"}' http://127.0.0.1:3011/v1/barcode-scale-patterns/c8cb1328-bb19-4255-943f-5810a1657258/retire
HTTP 200
{"data":{"id":"c8cb1328-bb19-4255-943f-5810a1657258","name":"TEN-21-P","scopeStoreId":null,"appliesToSymbology":"EAN_13","totalLength":13,"prefix":"21","itemCodeStart":3,"itemCodeLength":5,"valueStart":8,"valueLength":5,"valueKind":"PRICE","valueDecimals":0,"valueUomId":null,"valueCheckDigit":"NONE","priceMismatchTolerance":"5","priority":25,"status":"RETIRED","retiredAt":"2026-12-03T15:13:56.200Z","retireReason":"REPLACED","rowVersion":33},"message":"Scale pattern retired successfully"}
```

#### DELETE barcode (405)
```
$ curl -s -X DELETE -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" http://127.0.0.1:3011/v1/barcodes/310fd1a5-b687-4b4f-a839-c5eec1577e1f
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

#### DELETE pattern (405)
```
$ curl -s -X DELETE -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" http://127.0.0.1:3011/v1/barcode-scale-patterns/73944710-ed80-48be-b001-42a96a10bcc1
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

Revert: settings back to STRICT and 0 days, pattern TEN-21-P is retired so a new one is created for the diagnostic.

#### settings back to STRICT, 0 days
```
$ curl -s -X PUT -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"checkDigitPolicy":"STRICT","reuseCoolingDays":0}' http://127.0.0.1:3011/v1/barcode-settings
HTTP 200
{"data":{"checkDigitPolicy":"STRICT","reuseCoolingDays":0,"retiredSalePolicy":"BLOCK"},"message":"Barcode settings updated successfully"}
```

#### reassign without barcode.reassign (manager token, 0 days: 403)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","rawCode":"9000000000117","reason":"PACK_REPLACES_SINGLE"}' http://127.0.0.1:3011/v1/barcodes
HTTP 403
{"message":"barcode.reassign is required","code":"PERMISSION_DENIED"}
```

#### reassign with the owner token and a reason (201)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-owner.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","rawCode":"9000000000117","reason":"PACK_REPLACES_SINGLE"}' http://127.0.0.1:3011/v1/barcodes
HTTP 201
{"data":{"id":"1dc16af3-7bc9-4e2d-929f-68610abc42fd","presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","codeNamespace":"GTIN","rawCode":"9000000000117","normalizedCode":"09000000000117","checkDigitValid":true,"scopeStoreId":null,"source":"MANUAL","isPrimary":false,"status":"ACTIVE","validFrom":"2026-12-03T15:13:56.578Z","retiredAt":null,"retireReason":null,"activeSlot":1,"rowVersion":35},"warnings":[],"message":"Barcode registered successfully"}
```

#### re-create price pattern TEN-21-P
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"name":"TEN-21-PB","appliesToSymbology":"EAN_13","totalLength":13,"prefix":"21","itemCodeStart":3,"itemCodeLength":5,"valueStart":8,"valueLength":5,"valueKind":"PRICE","valueDecimals":0,"priceMismatchTolerance":"5","priority":20}' http://127.0.0.1:3011/v1/barcode-scale-patterns
HTTP 201
{"data":{"id":"8c356e06-dcbb-4e41-91ad-6cb6e7acee79","name":"TEN-21-PB","scopeStoreId":null,"appliesToSymbology":"EAN_13","totalLength":13,"prefix":"21","itemCodeStart":3,"itemCodeLength":5,"valueStart":8,"valueLength":5,"valueKind":"PRICE","valueDecimals":0,"valueUomId":null,"valueCheckDigit":"NONE","priceMismatchTolerance":"5","priority":20,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":36},"warnings":[],"message":"Scale pattern created successfully"}
```

## 14.6 Diagnostic endpoint (real price port, store B)

#### diagnostic 2000123012506
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"code":"2000123012506","storeId":"b0000000-0000-4000-8000-00000000000b"}' http://127.0.0.1:3011/v1/barcode-resolution/test
HTTP 200
{"data":{"status":"RESOLVED","presentationId":"9b245e61-8066-4c08-9775-71c63703e570","barcodeId":"ccdab540-9a87-4b22-b720-54285d5c704b","quantity":"1.250","quantityRequired":false,"baseQuantity":"1.250","lineAmount":"7488","flags":[],"scanData":null,"scale":{"patternName":"TEN-20-W","valueKind":"WEIGHT","itemCode":"00123","embeddedValue":"1250"},"presentationStatus":"ACTIVE","variantStatus":"ACTIVE","productStatus":"ACTIVE","events":[]},"message":"Resolution dry-run completed"}
```

#### diagnostic 2100123029907
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"code":"2100123029907","storeId":"b0000000-0000-4000-8000-00000000000b"}' http://127.0.0.1:3011/v1/barcode-resolution/test
HTTP 200
{"data":{"status":"RESOLVED","presentationId":"9b245e61-8066-4c08-9775-71c63703e570","barcodeId":"ccdab540-9a87-4b22-b720-54285d5c704b","quantity":"0.499","quantityRequired":false,"baseQuantity":"0.499","lineAmount":"2990","flags":[],"scanData":null,"scale":{"patternName":"TEN-21-PB","valueKind":"PRICE","itemCode":"00123","embeddedValue":"2990","engineAmount":"2989","difference":"1"},"presentationStatus":"ACTIVE","variantStatus":"ACTIVE","productStatus":"ACTIVE","events":[]},"message":"Resolution dry-run completed"}
```

#### diagnostic 2000123099996
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"code":"2000123099996","storeId":"b0000000-0000-4000-8000-00000000000b"}' http://127.0.0.1:3011/v1/barcode-resolution/test
HTTP 200
{"data":{"status":"NO_PRICE","presentationId":"8043f253-a217-42b8-bd94-3997dc3a8b33","events":[]},"message":"Resolution dry-run completed"}
```

#### diagnostic 2000999912344
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"code":"2000999912344","storeId":"b0000000-0000-4000-8000-00000000000b"}' http://127.0.0.1:3011/v1/barcode-resolution/test
HTTP 200
{"data":{"status":"UNKNOWN_SCALE_ITEM","normalizedCode":"02000999912344","events":[{"type":"UNKNOWN_CODE_SCANNED","tenantId":"11111111-1111-4111-8111-111111111111","storeId":"b0000000-0000-4000-8000-00000000000b","terminalId":"DIAGNOSTIC","rawCode":"2000999912344","normalizedCode":"02000999912344","reason":"UNKNOWN_SCALE_ITEM"}]},"message":"Resolution dry-run completed"}
```

#### diagnostic 9000000000056
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"code":"9000000000056","storeId":"b0000000-0000-4000-8000-00000000000b"}' http://127.0.0.1:3011/v1/barcode-resolution/test
HTTP 200
{"data":{"status":"UNKNOWN_CODE","normalizedCode":"09000000000056","events":[{"type":"UNKNOWN_CODE_SCANNED","tenantId":"11111111-1111-4111-8111-111111111111","storeId":"b0000000-0000-4000-8000-00000000000b","terminalId":"DIAGNOSTIC","rawCode":"9000000000056","normalizedCode":"09000000000056","reason":"UNKNOWN_CODE"}]},"message":"Resolution dry-run completed"}
```

#### diagnostic 2000123012506 without a store (price check skipped)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"code":"2000123012506"}' http://127.0.0.1:3011/v1/barcode-resolution/test
HTTP 200
{"data":{"status":"RESOLVED","presentationId":"9b245e61-8066-4c08-9775-71c63703e570","barcodeId":"ccdab540-9a87-4b22-b720-54285d5c704b","quantity":"1.250","quantityRequired":false,"baseQuantity":"1.250","lineAmount":null,"flags":[],"scanData":null,"scale":{"patternName":"TEN-20-W","valueKind":"WEIGHT","itemCode":"00123","embeddedValue":"1250"},"presentationStatus":"ACTIVE","variantStatus":"ACTIVE","productStatus":"ACTIVE","events":[]},"message":"Resolution dry-run completed"}
```

#### price engine quote of the same cheese for 1.250 kg (cross-check 7488)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"b0000000-0000-4000-8000-00000000000b","presentationId":"9b245e61-8066-4c08-9775-71c63703e570","quantity":"1.250"}' http://127.0.0.1:3011/v1/price-quotes/test
HTTP 200
{"data":{"status":"RESOLVED","quote":{"countryCode":"CL","profileVersion":1,"currencyCode":"CLP","currencyMinorDigits":0,"roundingPoint":"LINE","roundingMethod":"HALF_UP","candidateListIds":["146f59c3-9995-4de8-9075-1b80fbaf9301"],"priceListId":"146f59c3-9995-4de8-9075-1b80fbaf9301","entryRowId":"77a81012-2224-4a56-94c9-cce10a0108e0","entryKey":"ca88184c-5c12-4a41-90b8-5c31ae141eed","entryVersionNo":1,"tierMinQuantity":"0.005000","override":null,"taxCategoryCode":"STANDARD","taxRate":"0.190000","taxMode":"INCLUSIVE","masterVersion":"diagnostic","quantity":"1.25","basePrice":"5990.0000","unitPrice":"5990.0000","lineAmount":"7487.5000","exactGross":"7487.5000","exactNet":"6292.0168067227","exactTax":"1195.4831932773","rounded":{"gross":"7488","net":"6292","tax":"1196"}}},"message":"Price quote calculated successfully"}
```

## 14.7 Error cases



#### no token (401)
```
$ curl -s -X GET http://127.0.0.1:3011/v1/barcode-settings
HTTP 401
{"message":"A valid bearer token is required","code":"UNAUTHORIZED"}
```

#### wrong scope (403)
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/A-no-scope.jwt)" http://127.0.0.1:3011/v1/barcode-settings
HTTP 403
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}
```

#### reader writes (403)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","rawCode":"9000000000018"}' http://127.0.0.1:3011/v1/barcodes
HTTP 403
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}
```

#### other tenant reads a barcode of tenant A (404)
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/B-write.jwt)" http://127.0.0.1:3011/v1/barcodes/310fd1a5-b687-4b4f-a839-c5eec1577e1f
HTTP 404
{"message":"The barcode was not found","code":"NOT_FOUND"}
```

#### other tenant reads a pattern of tenant A (404)
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/B-write.jwt)" http://127.0.0.1:3011/v1/barcode-scale-patterns/73944710-ed80-48be-b001-42a96a10bcc1
HTTP 404
{"message":"The scale pattern was not found","code":"NOT_FOUND"}
```

#### other tenant lists barcodes of a presentation of tenant A (404 or empty)
```
$ curl -s -X GET -H "Authorization: Bearer $(cat .local/dev-tokens/B-write.jwt)" http://127.0.0.1:3011/v1/presentations/a3faa087-fa31-4762-ab27-0816e7f1865c/barcodes
HTTP 404
{"message":"The presentation was not found","code":"NOT_FOUND"}
```

#### other tenant diagnostic of a code of tenant A (UNKNOWN_CODE)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/B-write.jwt)" -H 'Content-Type: application/json' -d '{"code":"9000000000018"}' http://127.0.0.1:3011/v1/barcode-resolution/test
HTTP 200
{"data":{"status":"UNKNOWN_CODE","normalizedCode":"09000000000018","events":[{"type":"UNKNOWN_CODE_SCANNED","tenantId":"22222222-2222-4222-8222-222222222222","storeId":"","terminalId":"DIAGNOSTIC","rawCode":"9000000000018","normalizedCode":"09000000000018","reason":"UNKNOWN_CODE"}]},"message":"Resolution dry-run completed"}
```

#### malformed JSON (400)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":' http://127.0.0.1:3011/v1/barcodes
HTTP 400
{"message":"The body is not valid JSON","code":"VALIDATION_ERROR"}
```

#### tenant id in the body (400)
```
$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'Content-Type: application/json' -d '{"tenantId":"22222222-2222-4222-8222-222222222222","presentationId":"a3faa087-fa31-4762-ab27-0816e7f1865c","symbology":"EAN_13","rawCode":"9000000000018"}' http://127.0.0.1:3011/v1/barcodes
HTTP 400
{"message":"The request body is not valid","code":"VALIDATION_ERROR","details":{"issues":[{"path":"/","message":"Unrecognized key: \"tenantId\""}]}}
```
