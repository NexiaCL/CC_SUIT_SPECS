# Step 16 Report - Manual Endpoint Testing with curl

- Date: 2026-12-04
- Change: pos-master-catalogue-web
- Agent: cc-frontend-agent (job 025, phase C)

## Setup (16.1)

- Database: `npm run db:up && npm run db:migrate` under `COMPOSE_PROJECT_NAME=job025-maestra`, ports 55433 and 56433. Baseline of 15.1 captured before.
- Seed (`node e2e/support/teardown.mjs`, then `node e2e/support/seed.mjs`): mode **fake**. The tenant `e2e-catalogue` came from `simulate` and `consume:local`; the Chilean profile was loaded with the categories `IVA` and `EXENTO`; the template units `g`, `kg`, `l`, `ml`, `unit` exist; two stores in `CL`. The identity unit is not wired in this environment, so the real issuer was not used (OQ in design D10).
- Fake issuer: `node e2e/support/fake-issuer.mjs` on `127.0.0.1:3100`. Master: `node e2e/support/api-harness.mjs` on `127.0.0.1:3200`, the real `api` Lambda handler with `K2_JWKS_URL` pointing at the fake issuer. Tokens: `manager` (`catalogue-manager`), `reader` (`catalogue-reader`), `admin` (`tenant_admin` only), `cashier` (`cashier`), minted with `POST /auth/token`. Tokens and the sign-in text never appear below: the log prints `<MGR-masked>` and so on. The only long strings that start with `eyJ` are opaque keyset cursors.
- The commands ran from one script (`/tmp/curl/run.sh`, helpers in `lib.sh`) that prints the command, the status and the body, and checks the expected status and one field. The second run (after a reset and reseed, so that it starts clean) is the one recorded here.

## Summary

- **75 checks, 0 failures** (every `ok` line of the script; the `info` lines record bodies without an expectation). The first run had one failing check, `pres-last-base`, because my command sent `If-Match: 1` instead of the presentation's real row version (409 `VERSION_CONFLICT` instead of 422 `LAST_BASE_PRESENTATION`). The script was corrected and the whole run repeated from a reset database.
- 16.2 units: list with `status`, `limit`, `cursor`, `q`; create 201; duplicate 409 `CODE_CONFLICT`; number instead of string 400 `DECIMAL_MUST_BE_STRING` with `details.path` `/factorToReference`; PATCH with `If-Match` 200, without 428 `PRECONDITION_REQUIRED`, stale 409 `VERSION_CONFLICT`, immutable code 422 `IMMUTABLE_FIELD`; retire 200 and listed under `status=RETIRED`.
- 16.3 categories (child with `defaultTaxCategoryCode`, move into its own child 422 `CATEGORY_CYCLE`), attribute definitions (duplicate 409), products (nested create 201; 422 `NO_DEFAULT_VARIANT`; 422 `NO_BASE_PRESENTATION`; 409 on a repeated code; 400 `DECIMAL_MUST_BE_STRING` with `details.path` `/variants/0/presentations/0/baseQuantity`; `IMMUTABLE_FIELD` on the base unit), variants (axis attribute, 201; 422 `NO_BASE_PRESENTATION`; PATCH 200 and 428), presentations (`PACK6` 201 with `baseQuantity` `6.000000`; 422 `LABEL_MISMATCH`, `NOT_MULTIPLE_OF_RESOLUTION`, `EXCEEDS_STORAGE_SCALE`, `MIN_INCREMENT_REQUIRED`, `MIN_INCREMENT_NOT_MULTIPLE_OF_RESOLUTION`; `LAST_BASE_PRESENTATION` on retire).
- 16.3 base quantity against the library (`dist/packages/domain`, `toBaseQuantity`, `checkLabel`, `checkBaseQuantity` with the live unit rows):

```
PACK6 entered 3: library {"ok":true,"value":"18.000000"} server 18.000000 EQUAL
PACK6 entered 2.5: library {"ok":false,"code":"FIXED_QUANTITY_NOT_WHOLE"} server code FIXED_QUANTITY_NOT_WHOLE
SUELTO3 entered 1.250: library {"ok":true,"value":"1.250000"} server 1.250000
SUELTO3 entered 1.253: library {"ok":false,"code":"NOT_MULTIPLE_OF_INCREMENT"} server code NOT_MULTIPLE_OF_INCREMENT
label 400 g on 0.500 kg: library {"ok":false,"code":"LABEL_MISMATCH"} | server code LABEL_MISMATCH
base 0.0005 kg: library {"ok":false,"code":"NOT_MULTIPLE_OF_RESOLUTION","hint":"CHOOSE_FINER_BASE_UNIT"} | 0.0000005: {"ok":false,"code":"EXCEEDS_STORAGE_SCALE"}
```

- 16.4 tax: assign 201; 422 `TAX_CATEGORY_NOT_FOUND`, `COUNTRY_NOT_FOUND`, `TAX_PERIOD_OVERLAP`, `TAX_CATEGORY_REQUIRED`; a second assignment `EXENTO` from 2026-09-01; list 200 (2 rows); effective tax 200 (`IVA`, rate `0.190000` at 2026-06-01; `EXENTO` at 2026-09-01); 404 `TAX_ASSIGNMENT_NOT_FOUND` at 2025-06-01; `GET /v1/stores` 200; a product created with the category default (`YOG`, default `IVA`) and `taxAssignments: [{countryCode: 'CL'}]` got `IVA`.
- 16.5 roles: reader POST 403 `FORBIDDEN`; reader GET 200; `tenant_admin` list 200 and create 201; `cashier` list 403 `FORBIDDEN` (body below); no token 401. CORS preflight from `Origin: http://localhost:4202` for GET, POST and PATCH (with `if-match`): HTTP 204, `access-control-allow-origin: http://localhost:4202`, `access-control-allow-methods: GET,POST,PATCH,PUT`, `access-control-allow-headers: authorization,content-type,if-match,x-correlation-id`. From another origin: 204 with **no** `access-control-allow-origin`.
- 16.6: every error body has exactly `{ code, message }` (`details` only on 400 with a path); lists answer `{ data, message, pagination: { limit, nextCursor } }`; `DELETE` on products, units, variants, presentations, categories, attribute definitions and tax assignments answers **405** in every case.

## 16.7 Live answers against the TypeScript models and `openapi/master.v1.yaml`

There is no `docs/api.md`; the contract is `openapi/master.v1.yaml`. Keys of one live answer per resource compared with `web/src/app/catalogue/models.ts` and with the schema of the same name (script `/tmp/curl/compare.mjs`, after the fix below):

| Resource | Live keys not in the TS model | Model keys not in the live answer | Live keys not in openapi | openapi keys not in the live answer |
| --- | --- | --- | --- | --- |
| Unit | - | - | - | - |
| Category | - | - | - | - |
| AttributeDefinition | - | - | - | - |
| Product | - | taxAssignments (optional) | - | taxAssignments |
| Variant | - | - | - | - |
| Presentation | - | - | - | - |
| Presentation (with label) | - | - | - | - |
| TaxAssignment | - | - | - | - |
| EffectiveTax | - | - | - | - |
| ServerBaseQuantity | - | - | - | - |
| Store | - | - | - | - |


Decimal fields in the live answers (all must be strings): `Unit.factorToReference`, `Presentation.baseQuantity`, `Presentation.minIncrement`, `Presentation.label.quantity`, `EffectiveTax.rate`, `ServerBaseQuantity.baseQuantity` and `.enteredQuantity` are strings; `Unit.quantityScale` is an integer, as the model says.

Differences found and what was done:

1. `Store` (`GET /v1/stores`): the answer also carries `legalEntityRef` (`null`), `rowVersion`, `createdAt`, `updatedAt`. The openapi schema already has them. **Fixed the TypeScript model** (`Store` gets the four fields as optional, not used by the console).
2. `Product.taxAssignments`: present in the answer of `POST /v1/products` when the body carried `taxAssignments`, absent in `GET /v1/products/{id}`. The schema lists it as optional and the model too. No change.
3. No difference between `openapi/master.v1.yaml` and the live behaviour was found: status codes, error codes, nullable fields (`legalEntityRef`, `label`, `minIncrement`, `attributes`) and envelopes agree. **Task 18.4 therefore changes no document.**

Backend gaps noted (not fixed, reported in the step 18 report): there is still no endpoint to list tax categories or countries (OQ-CW2); the console takes countries from `GET /v1/stores` and the category code is typed.

## 16.8 Restore

All servers were stopped (`lsof` shows nothing on 3100, 3200 and 4202), then `node e2e/support/teardown.mjs` (= `npm run db:reset`). The table counts equal the baseline of 15.1 (`diff` empty): `barcode_prefix_rule` 18, `databasechangelog` 35, `databasechangeloglock` 1, `unit_of_measure_template` 5, every other table 0, the same six roles. The rows created here (products, variants, presentations, units, categories, attribute definitions, tax assignments, audit and change-feed rows) are gone with the database drop.

## 16.9 Commands and responses

Tokens are masked. `HTTP n` is the status curl returned; the next line is the body as one JSON line. Bodies are printed whole.


## 16.2 Units

### units-list
```
$ curl -X GET 'http://127.0.0.1:3200/v1/units' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":[{"id":"3d84a133-b0ac-4bec-ba8d-5b0d4b926d2b","code":"g","name":"Gram","dimension":"MASS","factorToReference":"1.000000000","isReference":true,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":1,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"},{"id":"fde960bf-fdc5-4cd1-90d5-ab7efc26cd9c","code":"kg","name":"Kilogram","dimension":"MASS","factorToReference":"1000.000000000","isReference":false,"quantityScale":3,"status":"ACTIVE","retiredAt":null,"rowVersion":2,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"},{"id":"1c2570e6-d623-42f5-ac72-a50b53db76c4","code":"l","name":"Litre","dimension":"VOLUME","factorToReference":"1000.000000000","isReference":false,"quantityScale":3,"status":"ACTIVE","retiredAt":null,"rowVersion":3,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"},{"id":"b1619f67-0296-48da-baed-b9394090bfb4","code":"ml","name":"Millilitre","dimension":"VOLUME","factorToReference":"1.000000000","isReference":true,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":4,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"},{"id":"5761c5c9-6982-4909-8171-14090abc255e","code":"unit","name":"Unit","dimension":"COUNT","factorToReference":"1.000000000","isReference":true,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":5,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Units retrieved successfully"}

```

### units-page1
```
$ curl -X GET 'http://127.0.0.1:3200/v1/units?status=ALL&limit=2' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":[{"id":"3d84a133-b0ac-4bec-ba8d-5b0d4b926d2b","code":"g","name":"Gram","dimension":"MASS","factorToReference":"1.000000000","isReference":true,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":1,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"},{"id":"fde960bf-fdc5-4cd1-90d5-ab7efc26cd9c","code":"kg","name":"Kilogram","dimension":"MASS","factorToReference":"1000.000000000","isReference":false,"quantityScale":3,"status":"ACTIVE","retiredAt":null,"rowVersion":2,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"}],"pagination":{"limit":2,"nextCursor":"eyJ0IjoiZGEwOTQ4Y2MtYTk3Ny00NGU1LWJlMGEtNzk5ODk1ZmRjYjY0IiwiYyI6ImtnIiwiaSI6ImZkZTk2MGJmLWZkYzUtNGNkMS05MGQ1LWFiN2VmYzI2Y2Q5YyJ9"},"message":"Units retrieved successfully"}

```

### units-page2
```
$ curl -X GET 'http://127.0.0.1:3200/v1/units?status=ALL&limit=2&cursor=eyJ0IjoiZGEwOTQ4Y2MtYTk3Ny00NGU1LWJlMGEtNzk5ODk1ZmRjYjY0IiwiYyI6ImtnIiwiaSI6ImZkZTk2MGJmLWZkYzUtNGNkMS05MGQ1LWFiN2VmYzI2Y2Q5YyJ9' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":[{"id":"1c2570e6-d623-42f5-ac72-a50b53db76c4","code":"l","name":"Litre","dimension":"VOLUME","factorToReference":"1000.000000000","isReference":false,"quantityScale":3,"status":"ACTIVE","retiredAt":null,"rowVersion":3,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"},{"id":"b1619f67-0296-48da-baed-b9394090bfb4","code":"ml","name":"Millilitre","dimension":"VOLUME","factorToReference":"1.000000000","isReference":true,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":4,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"}],"pagination":{"limit":2,"nextCursor":"eyJ0IjoiZGEwOTQ4Y2MtYTk3Ny00NGU1LWJlMGEtNzk5ODk1ZmRjYjY0IiwiYyI6Im1sIiwiaSI6ImIxNjE5ZjY3LTAyOTYtNDhkYS1iYWVkLWI5Mzk0MDkwYmZiNCJ9"},"message":"Units retrieved successfully"}

```

### units-search
```
$ curl -X GET 'http://127.0.0.1:3200/v1/units?q=kg' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":[{"id":"fde960bf-fdc5-4cd1-90d5-ab7efc26cd9c","code":"kg","name":"Kilogram","dimension":"MASS","factorToReference":"1000.000000000","isReference":false,"quantityScale":3,"status":"ACTIVE","retiredAt":null,"rowVersion":2,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Units retrieved successfully"}

```

### units-retired-empty
```
$ curl -X GET 'http://127.0.0.1:3200/v1/units?status=RETIRED' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":[],"pagination":{"limit":50,"nextCursor":null},"message":"Units retrieved successfully"}

```

### unit-create
```
$ curl -X POST 'http://127.0.0.1:3200/v1/units' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"UN","name":"Unidad","dimension":"COUNT","factorToReference":"1","quantityScale":0}'
HTTP 201
{"data":{"id":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","code":"UN","name":"Unidad","dimension":"COUNT","factorToReference":"1.000000000","isReference":false,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":8,"createdAt":"2026-12-04T03:37:42.914Z","updatedAt":"2026-12-04T03:37:42.914Z"},"message":"Unit created successfully"}

```

### unit-create-dup
```
$ curl -X POST 'http://127.0.0.1:3200/v1/units' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"UN","name":"Otra","dimension":"COUNT","factorToReference":"1","quantityScale":0}'
HTTP 409
{"message":"a unit with this code already exists","code":"CODE_CONFLICT"}

```

### unit-create-number
```
$ curl -X POST 'http://127.0.0.1:3200/v1/units' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"NUM","name":"Numero","dimension":"COUNT","factorToReference":1,"quantityScale":0}'
HTTP 400
{"message":"Decimals must be sent as strings","code":"DECIMAL_MUST_BE_STRING","details":{"path":"/factorToReference"}}

```

### unit-patch
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/units/5e9f1f30-d3b9-41e2-bae6-86216de83dff' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"name":"Unidad (curl)"}' -H 'If-Match: 8'
HTTP 200
{"data":{"id":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","code":"UN","name":"Unidad (curl)","dimension":"COUNT","factorToReference":"1.000000000","isReference":false,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":9,"createdAt":"2026-12-04T03:37:42.914Z","updatedAt":"2026-12-04T03:37:43.092Z"},"message":"Unit updated successfully"}

```

### unit-patch-428
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/units/5e9f1f30-d3b9-41e2-bae6-86216de83dff' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"name":"Sin version"}'
HTTP 428
{"message":"The If-Match header with the rowVersion is required","code":"PRECONDITION_REQUIRED"}

```

### unit-patch-stale
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/units/5e9f1f30-d3b9-41e2-bae6-86216de83dff' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"name":"Version vieja"}' -H 'If-Match: 8'
HTTP 409
{"message":"The row was changed by someone else; reload and retry","code":"VERSION_CONFLICT"}

```

### unit-patch-immutable
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/units/5e9f1f30-d3b9-41e2-bae6-86216de83dff' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"OTRO"}' -H 'If-Match: 9'
HTTP 422
{"message":"code cannot be changed after creation","code":"IMMUTABLE_FIELD","details":{"field":"code"}}

```

### unit-tmp
```
$ curl -X POST 'http://127.0.0.1:3200/v1/units' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"TMP","name":"Temporal","dimension":"COUNT","factorToReference":"12","quantityScale":0}'
HTTP 201
{"data":{"id":"cc7c2922-e529-48ff-9ee0-996fe0fa561e","code":"TMP","name":"Temporal","dimension":"COUNT","factorToReference":"12.000000000","isReference":false,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":10,"createdAt":"2026-12-04T03:37:43.279Z","updatedAt":"2026-12-04T03:37:43.279Z"},"message":"Unit created successfully"}

```

### unit-retire
```
$ curl -X POST 'http://127.0.0.1:3200/v1/units/cc7c2922-e529-48ff-9ee0-996fe0fa561e/retire' -H 'Authorization: Bearer <MGR-masked>' -H 'If-Match: 10'
HTTP 200
{"data":{"id":"cc7c2922-e529-48ff-9ee0-996fe0fa561e","code":"TMP","name":"Temporal","dimension":"COUNT","factorToReference":"12.000000000","isReference":false,"quantityScale":0,"status":"RETIRED","retiredAt":"2026-12-04T03:37:43.355Z","rowVersion":11,"createdAt":"2026-12-04T03:37:43.279Z","updatedAt":"2026-12-04T03:37:43.355Z"},"message":"Unit retired successfully"}

```

### unit-retire-428
```
$ curl -X POST 'http://127.0.0.1:3200/v1/units/cc7c2922-e529-48ff-9ee0-996fe0fa561e/retire' -H 'Authorization: Bearer <MGR-masked>'
HTTP 428
{"message":"The If-Match header with the rowVersion is required","code":"PRECONDITION_REQUIRED"}

```

### units-retired
```
$ curl -X GET 'http://127.0.0.1:3200/v1/units?status=RETIRED' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":[{"id":"cc7c2922-e529-48ff-9ee0-996fe0fa561e","code":"TMP","name":"Temporal","dimension":"COUNT","factorToReference":"12.000000000","isReference":false,"quantityScale":0,"status":"RETIRED","retiredAt":"2026-12-04T03:37:43.355Z","rowVersion":11,"createdAt":"2026-12-04T03:37:43.279Z","updatedAt":"2026-12-04T03:37:43.355Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Units retrieved successfully"}

```

## 16.3 Categories, attribute definitions, products

### cat-create
```
$ curl -X POST 'http://127.0.0.1:3200/v1/categories' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"LACT","name":"Lácteos"}'
HTTP 201
{"data":{"id":"b2682931-a601-448f-b91e-054d94ff1cdd","parentId":null,"code":"LACT","name":"Lácteos","defaultTaxCategoryCode":null,"status":"ACTIVE","retiredAt":null,"rowVersion":12,"createdAt":"2026-12-04T03:37:43.542Z","updatedAt":"2026-12-04T03:37:43.542Z"},"message":"Category created successfully"}

```

### cat-child
```
$ curl -X POST 'http://127.0.0.1:3200/v1/categories' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"YOG","name":"Yogures","parentId":"b2682931-a601-448f-b91e-054d94ff1cdd","defaultTaxCategoryCode":"IVA"}'
HTTP 201
{"data":{"id":"60e2a1e0-18ca-4697-b1e5-cae12395391c","parentId":"b2682931-a601-448f-b91e-054d94ff1cdd","code":"YOG","name":"Yogures","defaultTaxCategoryCode":"IVA","status":"ACTIVE","retiredAt":null,"rowVersion":13,"createdAt":"2026-12-04T03:37:43.614Z","updatedAt":"2026-12-04T03:37:43.614Z"},"message":"Category created successfully"}

```

### cat-patch
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/categories/b2682931-a601-448f-b91e-054d94ff1cdd' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"name":"Lácteos y derivados"}' -H 'If-Match: 12'
HTTP 200
{"data":{"id":"b2682931-a601-448f-b91e-054d94ff1cdd","parentId":null,"code":"LACT","name":"Lácteos y derivados","defaultTaxCategoryCode":null,"status":"ACTIVE","retiredAt":null,"rowVersion":14,"createdAt":"2026-12-04T03:37:43.542Z","updatedAt":"2026-12-04T03:37:43.679Z"},"message":"Category updated successfully"}

```

### cat-cycle
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/categories/b2682931-a601-448f-b91e-054d94ff1cdd' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"parentId":"60e2a1e0-18ca-4697-b1e5-cae12395391c"}' -H 'If-Match: 14'
HTTP 422
{"message":"a category cannot sit under itself","code":"CATEGORY_CYCLE"}

```

### attr-marca
```
$ curl -X POST 'http://127.0.0.1:3200/v1/attribute-definitions' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"marca","name":"Marca","appliesTo":"PRODUCT","dataType":"TEXT","requirement":"OPTIONAL"}'
HTTP 201
{"data":{"id":"8ee14156-7915-4cf6-bd30-80b46ed1a426","code":"marca","name":"Marca","appliesTo":"PRODUCT","dataType":"TEXT","options":null,"numberUomId":null,"requirement":"OPTIONAL","isVariationAxis":false,"posVisible":false,"displayOrder":0,"status":"ACTIVE","retiredAt":null,"rowVersion":15,"createdAt":"2026-12-04T03:37:43.798Z","updatedAt":"2026-12-04T03:37:43.798Z"},"message":"Attribute definition created successfully"}

```

### attr-patch
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/attribute-definitions/8ee14156-7915-4cf6-bd30-80b46ed1a426' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"name":"Marca comercial"}' -H 'If-Match: 15'
HTTP 200
{"data":{"id":"8ee14156-7915-4cf6-bd30-80b46ed1a426","code":"marca","name":"Marca comercial","appliesTo":"PRODUCT","dataType":"TEXT","options":null,"numberUomId":null,"requirement":"OPTIONAL","isVariationAxis":false,"posVisible":false,"displayOrder":0,"status":"ACTIVE","retiredAt":null,"rowVersion":16,"createdAt":"2026-12-04T03:37:43.798Z","updatedAt":"2026-12-04T03:37:43.871Z"},"message":"Attribute definition updated successfully"}

```

### attr-dup
```
$ curl -X POST 'http://127.0.0.1:3200/v1/attribute-definitions' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"marca","name":"Otra","appliesTo":"PRODUCT","dataType":"TEXT","requirement":"OPTIONAL"}'
HTTP 409
{"message":"an attribute with this code exists for this level","code":"CODE_CONFLICT"}

```

### prod-create
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"E2E-LECHE","name":"Leche entera","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","categoryId":"b2682931-a601-448f-b91e-054d94ff1cdd","attributes":{"marca":"Soprole"},"variants":[{"code":"DEF","name":"Estándar","isDefault":true,"presentations":[{"code":"UNIDAD","name":"Unidad","quantityKind":"FIXED","baseQuantity":"1","canSell":true,"isDefaultSale":true}]}]}'
HTTP 201
{"data":{"id":"62abbb29-9aeb-4b87-91c6-507d49634342","code":"E2E-LECHE","name":"Leche entera","description":null,"categoryId":"b2682931-a601-448f-b91e-054d94ff1cdd","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","isStocked":true,"attributes":{"marca":"Soprole"},"status":"ACTIVE","retiredAt":null,"rowVersion":17,"createdAt":"2026-12-04T03:37:43.976Z","updatedAt":"2026-12-04T03:37:43.976Z","variants":[{"id":"f2c6c0bf-1ad4-4b1f-8424-203f7cca7ec4","productId":"62abbb29-9aeb-4b87-91c6-507d49634342","code":"DEF","name":"Estándar","isDefault":true,"variationKey":"","attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":18,"createdAt":"2026-12-04T03:37:43.976Z","updatedAt":"2026-12-04T03:37:43.976Z","presentations":[{"id":"3c330016-a940-41d3-8037-92b699493229","variantId":"f2c6c0bf-1ad4-4b1f-8424-203f7cca7ec4","code":"UNIDAD","name":"Unidad","quantityKind":"FIXED","baseQuantity":"1.000000","label":null,"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":19,"createdAt":"2026-12-04T03:37:43.976Z","updatedAt":"2026-12-04T03:37:43.976Z"}]}],"taxAssignments":[]},"message":"Product created successfully"}

```

### prod-no-default
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"ND-355462","name":"Sin predeterminada","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","variants":[{"code":"ND-V-355462","name":"V","isDefault":false,"presentations":[{"code":"ND-P-355462","name":"P","quantityKind":"FIXED","baseQuantity":"1","canSell":true}]}]}'
HTTP 422
{"message":"NO_DEFAULT_VARIANT","code":"NO_DEFAULT_VARIANT"}

```

### prod-no-base
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"NB-355462","name":"Sin base","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","variants":[{"code":"NB-V-355462","name":"V","isDefault":true,"presentations":[{"code":"NB-P-355462","name":"P","quantityKind":"FIXED","baseQuantity":"2","canSell":true}]}]}'
HTTP 422
{"message":"NO_BASE_PRESENTATION","code":"NO_BASE_PRESENTATION"}

```

### prod-dup
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"E2E-LECHE","name":"Leche entera","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","categoryId":"b2682931-a601-448f-b91e-054d94ff1cdd","attributes":{"marca":"Soprole"},"variants":[{"code":"DEF","name":"Estándar","isDefault":true,"presentations":[{"code":"UNIDAD","name":"Unidad","quantityKind":"FIXED","baseQuantity":"1","canSell":true,"isDefaultSale":true}]}]}'
HTTP 409
{"message":"a product with this code already exists","code":"CODE_CONFLICT"}

```

### prod-number
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"NUMQ-355462","name":"Cantidad numerica","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","variants":[{"code":"NQ-V-355462","name":"V","isDefault":true,"presentations":[{"code":"NQ-P-355462","name":"P","quantityKind":"FIXED","baseQuantity":1,"canSell":true}]}]}'
HTTP 400
{"message":"Decimals must be sent as strings","code":"DECIMAL_MUST_BE_STRING","details":{"path":"/variants/0/presentations/0/baseQuantity"}}

```

### prod-get
```
$ curl -X GET 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":{"id":"62abbb29-9aeb-4b87-91c6-507d49634342","code":"E2E-LECHE","name":"Leche entera","description":null,"categoryId":"b2682931-a601-448f-b91e-054d94ff1cdd","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","isStocked":true,"attributes":{"marca":"Soprole"},"status":"ACTIVE","retiredAt":null,"rowVersion":17,"createdAt":"2026-12-04T03:37:43.976Z","updatedAt":"2026-12-04T03:37:43.976Z","variants":[{"id":"f2c6c0bf-1ad4-4b1f-8424-203f7cca7ec4","productId":"62abbb29-9aeb-4b87-91c6-507d49634342","code":"DEF","name":"Estándar","isDefault":true,"variationKey":"","attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":18,"createdAt":"2026-12-04T03:37:43.976Z","updatedAt":"2026-12-04T03:37:43.976Z","presentations":[{"id":"3c330016-a940-41d3-8037-92b699493229","variantId":"f2c6c0bf-1ad4-4b1f-8424-203f7cca7ec4","code":"UNIDAD","name":"Unidad","quantityKind":"FIXED","baseQuantity":"1.000000","label":null,"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":19,"createdAt":"2026-12-04T03:37:43.976Z","updatedAt":"2026-12-04T03:37:43.976Z"}]}]},"message":"Product retrieved successfully"}

```

### prod-patch
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"name":"Leche entera 1 L"}' -H 'If-Match: 17'
HTTP 200
{"data":{"id":"62abbb29-9aeb-4b87-91c6-507d49634342","code":"E2E-LECHE","name":"Leche entera 1 L","description":null,"categoryId":"b2682931-a601-448f-b91e-054d94ff1cdd","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","isStocked":true,"attributes":{"marca":"Soprole"},"status":"ACTIVE","retiredAt":null,"rowVersion":20,"createdAt":"2026-12-04T03:37:43.976Z","updatedAt":"2026-12-04T03:37:44.344Z"},"message":"Product updated successfully"}

```

### prod-patch-immutable
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"baseUnitId":"fde960bf-fdc5-4cd1-90d5-ab7efc26cd9c"}' -H 'If-Match: 20'
HTTP 422
{"message":"baseUnitId cannot be changed after creation","code":"IMMUTABLE_FIELD","details":{"field":"baseUnitId"}}

```

### prod-list
```
$ curl -X GET 'http://127.0.0.1:3200/v1/products?q=leche' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":[{"id":"62abbb29-9aeb-4b87-91c6-507d49634342","code":"E2E-LECHE","name":"Leche entera 1 L","description":null,"categoryId":"b2682931-a601-448f-b91e-054d94ff1cdd","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","isStocked":true,"attributes":{"marca":"Soprole"},"status":"ACTIVE","retiredAt":null,"rowVersion":20,"createdAt":"2026-12-04T03:37:43.976Z","updatedAt":"2026-12-04T03:37:44.344Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Products retrieved successfully"}

```

### attr-axis
```
$ curl -X POST 'http://127.0.0.1:3200/v1/attribute-definitions' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"sabor","name":"Sabor","appliesTo":"VARIANT","dataType":"OPTION","options":["light","normal"],"requirement":"OPTIONAL","isVariationAxis":true}'
HTTP 201
{"data":{"id":"7b36c56a-6004-40e5-98e0-bb03cb06a364","code":"sabor","name":"Sabor","appliesTo":"VARIANT","dataType":"OPTION","options":["light","normal"],"numberUomId":null,"requirement":"OPTIONAL","isVariationAxis":true,"posVisible":false,"displayOrder":0,"status":"ACTIVE","retiredAt":null,"rowVersion":21,"createdAt":"2026-12-04T03:37:44.501Z","updatedAt":"2026-12-04T03:37:44.501Z"},"message":"Attribute definition created successfully"}

```

### var-create
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/variants' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"LIGHT","name":"Light","isDefault":false,"attributes":{"sabor":"light"},"presentations":[{"code":"LIGHT-U","name":"Unidad light","quantityKind":"FIXED","baseQuantity":"1","canSell":true}]}'
HTTP 201
{"data":{"id":"ca4a3cc2-e7c6-4944-a4ed-3dddc406db56","productId":"62abbb29-9aeb-4b87-91c6-507d49634342","code":"LIGHT","name":"Light","isDefault":false,"variationKey":"sabor=light","attributes":{"sabor":"light"},"status":"ACTIVE","retiredAt":null,"rowVersion":22,"createdAt":"2026-12-04T03:37:44.552Z","updatedAt":"2026-12-04T03:37:44.552Z","presentations":[{"id":"1c281d26-86d1-4a38-9173-8b54389a5474","variantId":"ca4a3cc2-e7c6-4944-a4ed-3dddc406db56","code":"LIGHT-U","name":"Unidad light","quantityKind":"FIXED","baseQuantity":"1.000000","label":null,"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":false,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":23,"createdAt":"2026-12-04T03:37:44.552Z","updatedAt":"2026-12-04T03:37:44.552Z"}]},"message":"Variant created successfully"}

```

### var-no-base
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/variants' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"NOBASE","name":"Sin base","isDefault":false,"attributes":{"sabor":"normal"},"presentations":[{"code":"NOBASE-P","name":"Pack","quantityKind":"FIXED","baseQuantity":"6","canSell":true}]}'
HTTP 422
{"message":"NO_BASE_PRESENTATION","code":"NO_BASE_PRESENTATION"}

```

### var-list
```
$ curl -X GET 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/variants' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":[{"id":"f2c6c0bf-1ad4-4b1f-8424-203f7cca7ec4","productId":"62abbb29-9aeb-4b87-91c6-507d49634342","code":"DEF","name":"Estándar","isDefault":true,"variationKey":"","attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":18,"createdAt":"2026-12-04T03:37:43.976Z","updatedAt":"2026-12-04T03:37:43.976Z"},{"id":"ca4a3cc2-e7c6-4944-a4ed-3dddc406db56","productId":"62abbb29-9aeb-4b87-91c6-507d49634342","code":"LIGHT","name":"Light","isDefault":false,"variationKey":"sabor=light","attributes":{"sabor":"light"},"status":"ACTIVE","retiredAt":null,"rowVersion":22,"createdAt":"2026-12-04T03:37:44.552Z","updatedAt":"2026-12-04T03:37:44.552Z"}],"message":"Variants retrieved successfully"}

```

### var-patch
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/variants/ca4a3cc2-e7c6-4944-a4ed-3dddc406db56' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"name":"Light renombrada"}' -H 'If-Match: 22'
HTTP 200
{"data":{"id":"ca4a3cc2-e7c6-4944-a4ed-3dddc406db56","productId":"62abbb29-9aeb-4b87-91c6-507d49634342","code":"LIGHT","name":"Light renombrada","isDefault":false,"variationKey":"sabor=light","attributes":{"sabor":"light"},"status":"ACTIVE","retiredAt":null,"rowVersion":24,"createdAt":"2026-12-04T03:37:44.552Z","updatedAt":"2026-12-04T03:37:44.727Z"},"message":"Variant updated successfully"}

```

### var-patch-428
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/variants/ca4a3cc2-e7c6-4944-a4ed-3dddc406db56' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"name":"x"}'
HTTP 428
{"message":"The If-Match header with the rowVersion is required","code":"PRECONDITION_REQUIRED"}

```

### pres-pack6
```
$ curl -X POST 'http://127.0.0.1:3200/v1/variants/f2c6c0bf-1ad4-4b1f-8424-203f7cca7ec4/presentations' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"PACK6","name":"Pack de 6","quantityKind":"FIXED","baseQuantity":"6","canSell":true}'
HTTP 201
{"data":{"id":"21189446-40e6-4043-b07d-f4ee964c7061","variantId":"f2c6c0bf-1ad4-4b1f-8424-203f7cca7ec4","code":"PACK6","name":"Pack de 6","quantityKind":"FIXED","baseQuantity":"6.000000","label":null,"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":false,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":25,"createdAt":"2026-12-04T03:37:44.822Z","updatedAt":"2026-12-04T03:37:44.822Z"},"message":"Presentation created successfully"}

```

### pres-bq
```
$ curl -X GET 'http://127.0.0.1:3200/v1/presentations/21189446-40e6-4043-b07d-f4ee964c7061/base-quantity?quantity=3' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":{"presentationId":"21189446-40e6-4043-b07d-f4ee964c7061","presentationStatus":"ACTIVE","enteredQuantity":"3","baseQuantity":"18.000000","baseUnit":{"id":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","code":"UN"}},"message":"Base quantity calculated successfully"}

```

### pres-bq-frac
```
$ curl -X GET 'http://127.0.0.1:3200/v1/presentations/21189446-40e6-4043-b07d-f4ee964c7061/base-quantity?quantity=2.5' -H 'Authorization: Bearer <MGR-masked>'
HTTP 422
{"message":"FIXED_QUANTITY_NOT_WHOLE","code":"FIXED_QUANTITY_NOT_WHOLE"}

```

### pres-get
```
$ curl -X GET 'http://127.0.0.1:3200/v1/presentations/21189446-40e6-4043-b07d-f4ee964c7061' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":{"id":"21189446-40e6-4043-b07d-f4ee964c7061","variantId":"f2c6c0bf-1ad4-4b1f-8424-203f7cca7ec4","code":"PACK6","name":"Pack de 6","quantityKind":"FIXED","baseQuantity":"6.000000","label":null,"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":false,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":25,"createdAt":"2026-12-04T03:37:44.822Z","updatedAt":"2026-12-04T03:37:44.822Z"},"message":"Presentation retrieved successfully"}

```

### pres-patch
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/presentations/21189446-40e6-4043-b07d-f4ee964c7061' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"name":"Pack 6 unidades","canBuy":false}' -H 'If-Match: 25'
HTTP 200
{"data":{"id":"21189446-40e6-4043-b07d-f4ee964c7061","variantId":"f2c6c0bf-1ad4-4b1f-8424-203f7cca7ec4","code":"PACK6","name":"Pack 6 unidades","quantityKind":"FIXED","baseQuantity":"6.000000","label":null,"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":false,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":26,"createdAt":"2026-12-04T03:37:44.822Z","updatedAt":"2026-12-04T03:37:45.041Z"},"message":"Presentation updated successfully"}

```

### pres-patch-immutable
```
$ curl -X PATCH 'http://127.0.0.1:3200/v1/presentations/21189446-40e6-4043-b07d-f4ee964c7061' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"baseQuantity":"7"}' -H 'If-Match: 26'
HTTP 422
{"message":"baseQuantity cannot be changed after creation","code":"IMMUTABLE_FIELD","details":{"field":"baseQuantity"}}

```

### pres-last-base
```
$ curl -X POST 'http://127.0.0.1:3200/v1/presentations/3c330016-a940-41d3-8037-92b699493229/retire' -H 'Authorization: Bearer <MGR-masked>' -H 'If-Match: 19'
HTTP 422
{"message":"a variant keeps at least one active presentation of base quantity 1","code":"LAST_BASE_PRESENTATION"}

```

### prodkg-create
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"P-KG-355462","name":"Arroz","baseUnitId":"fde960bf-fdc5-4cd1-90d5-ab7efc26cd9c","variants":[{"code":"K-DEF-355462","name":"Estándar","isDefault":true,"presentations":[{"code":"K-UNI-355462","name":"Kilo","quantityKind":"FIXED","baseQuantity":"1","canSell":true,"isDefaultSale":true}]}]}'
HTTP 201
{"data":{"id":"ea955d86-95e1-4f36-a407-8959b567cb1c","code":"P-KG-355462","name":"Arroz","description":null,"categoryId":null,"baseUnitId":"fde960bf-fdc5-4cd1-90d5-ab7efc26cd9c","isStocked":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":27,"createdAt":"2026-12-04T03:37:45.210Z","updatedAt":"2026-12-04T03:37:45.210Z","variants":[{"id":"21b69ee9-0b17-4395-943d-94a05269e97f","productId":"ea955d86-95e1-4f36-a407-8959b567cb1c","code":"K-DEF-355462","name":"Estándar","isDefault":true,"variationKey":"","attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":28,"createdAt":"2026-12-04T03:37:45.210Z","updatedAt":"2026-12-04T03:37:45.210Z","presentations":[{"id":"e10b3bd7-adb5-471d-a3cc-6b6f3eb6cf86","variantId":"21b69ee9-0b17-4395-943d-94a05269e97f","code":"K-UNI-355462","name":"Kilo","quantityKind":"FIXED","baseQuantity":"1.000000","label":null,"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":29,"createdAt":"2026-12-04T03:37:45.210Z","updatedAt":"2026-12-04T03:37:45.210Z"}]}],"taxAssignments":[]},"message":"Product created successfully"}

```

### prodkg-get
```
$ curl -X GET 'http://127.0.0.1:3200/v1/products/ea955d86-95e1-4f36-a407-8959b567cb1c' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":{"id":"ea955d86-95e1-4f36-a407-8959b567cb1c","code":"P-KG-355462","name":"Arroz","description":null,"categoryId":null,"baseUnitId":"fde960bf-fdc5-4cd1-90d5-ab7efc26cd9c","isStocked":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":27,"createdAt":"2026-12-04T03:37:45.210Z","updatedAt":"2026-12-04T03:37:45.210Z","variants":[{"id":"21b69ee9-0b17-4395-943d-94a05269e97f","productId":"ea955d86-95e1-4f36-a407-8959b567cb1c","code":"K-DEF-355462","name":"Estándar","isDefault":true,"variationKey":"","attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":28,"createdAt":"2026-12-04T03:37:45.210Z","updatedAt":"2026-12-04T03:37:45.210Z","presentations":[{"id":"e10b3bd7-adb5-471d-a3cc-6b6f3eb6cf86","variantId":"21b69ee9-0b17-4395-943d-94a05269e97f","code":"K-UNI-355462","name":"Kilo","quantityKind":"FIXED","baseQuantity":"1.000000","label":null,"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":29,"createdAt":"2026-12-04T03:37:45.210Z","updatedAt":"2026-12-04T03:37:45.210Z"}]}]},"message":"Product retrieved successfully"}

```

### pres-label-mismatch
```
$ curl -X POST 'http://127.0.0.1:3200/v1/variants/21b69ee9-0b17-4395-943d-94a05269e97f/presentations' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"BOLSA400-355462","name":"BOLSA400","quantityKind":"FIXED","baseQuantity":"0.500","canSell":true,"label":{"unitId":"3d84a133-b0ac-4bec-ba8d-5b0d4b926d2b","quantity":"400"}}'
HTTP 422
{"message":"LABEL_MISMATCH","code":"LABEL_MISMATCH"}

```

### pres-label-ok
```
$ curl -X POST 'http://127.0.0.1:3200/v1/variants/21b69ee9-0b17-4395-943d-94a05269e97f/presentations' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"BOLSA500-355462","name":"BOLSA500","quantityKind":"FIXED","baseQuantity":"0.500","canSell":true,"label":{"unitId":"3d84a133-b0ac-4bec-ba8d-5b0d4b926d2b","quantity":"500"}}'
HTTP 201
{"data":{"id":"83d8fd9f-0889-4ce4-b383-d77a7dbeae73","variantId":"21b69ee9-0b17-4395-943d-94a05269e97f","code":"BOLSA500-355462","name":"BOLSA500","quantityKind":"FIXED","baseQuantity":"0.500000","label":{"unitId":"3d84a133-b0ac-4bec-ba8d-5b0d4b926d2b","quantity":"500.000000"},"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":false,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":30,"createdAt":"2026-12-04T03:37:45.383Z","updatedAt":"2026-12-04T03:37:45.383Z"},"message":"Presentation created successfully"}

```

### pres-resolution
```
$ curl -X POST 'http://127.0.0.1:3200/v1/variants/21b69ee9-0b17-4395-943d-94a05269e97f/presentations' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"BAD1-355462","name":"BAD1","quantityKind":"FIXED","baseQuantity":"0.0005","canSell":true}'
HTTP 422
{"message":"NOT_MULTIPLE_OF_RESOLUTION","code":"NOT_MULTIPLE_OF_RESOLUTION","details":{"hint":"CHOOSE_FINER_BASE_UNIT"}}

```

### pres-scale
```
$ curl -X POST 'http://127.0.0.1:3200/v1/variants/21b69ee9-0b17-4395-943d-94a05269e97f/presentations' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"BAD2-355462","name":"BAD2","quantityKind":"FIXED","baseQuantity":"0.0000005","canSell":true}'
HTTP 422
{"message":"EXCEEDS_STORAGE_SCALE","code":"EXCEEDS_STORAGE_SCALE"}

```

### pres-no-incr
```
$ curl -X POST 'http://127.0.0.1:3200/v1/variants/21b69ee9-0b17-4395-943d-94a05269e97f/presentations' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"SUELTO-355462","name":"SUELTO","quantityKind":"VARIABLE","baseQuantity":"1","canSell":true}'
HTTP 422
{"message":"a VARIABLE presentation needs minIncrement","code":"MIN_INCREMENT_REQUIRED"}

```

### pres-incr-res
```
$ curl -X POST 'http://127.0.0.1:3200/v1/variants/21b69ee9-0b17-4395-943d-94a05269e97f/presentations' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"SUELTO2-355462","name":"SUELTO2","quantityKind":"VARIABLE","baseQuantity":"1","canSell":true,"minIncrement":"0.0005"}'
HTTP 422
{"message":"MIN_INCREMENT_NOT_MULTIPLE_OF_RESOLUTION","code":"MIN_INCREMENT_NOT_MULTIPLE_OF_RESOLUTION"}

```

### pres-variable
```
$ curl -X POST 'http://127.0.0.1:3200/v1/variants/21b69ee9-0b17-4395-943d-94a05269e97f/presentations' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"SUELTO3-355462","name":"SUELTO3","quantityKind":"VARIABLE","baseQuantity":"1","canSell":true,"minIncrement":"0.050"}'
HTTP 201
{"data":{"id":"48175655-9f55-4d68-bdef-035eb04ed3ff","variantId":"21b69ee9-0b17-4395-943d-94a05269e97f","code":"SUELTO3-355462","name":"SUELTO3","quantityKind":"VARIABLE","baseQuantity":"1.000000","label":null,"minIncrement":"0.050000","canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":false,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":31,"createdAt":"2026-12-04T03:37:45.621Z","updatedAt":"2026-12-04T03:37:45.621Z"},"message":"Presentation created successfully"}

```

### pres-bq-var
```
$ curl -X GET 'http://127.0.0.1:3200/v1/presentations/48175655-9f55-4d68-bdef-035eb04ed3ff/base-quantity?quantity=1.250' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":{"presentationId":"48175655-9f55-4d68-bdef-035eb04ed3ff","presentationStatus":"ACTIVE","enteredQuantity":"1.250","baseQuantity":"1.250000","baseUnit":{"id":"fde960bf-fdc5-4cd1-90d5-ab7efc26cd9c","code":"kg"}},"message":"Base quantity calculated successfully"}

```

### pres-bq-var-bad
```
$ curl -X GET 'http://127.0.0.1:3200/v1/presentations/48175655-9f55-4d68-bdef-035eb04ed3ff/base-quantity?quantity=1.253' -H 'Authorization: Bearer <MGR-masked>'
HTTP 422
{"message":"NOT_MULTIPLE_OF_INCREMENT","code":"NOT_MULTIPLE_OF_INCREMENT"}

```

## 16.4 Tax

### tax-assign
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/tax-assignments' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"countryCode":"CL","taxCategoryCode":"IVA","validFrom":"2026-01-01T00:00:00.000Z"}'
HTTP 201
{"data":{"id":"aa23596b-1fc6-4fe4-b0fb-7f5836c73e37","productId":"62abbb29-9aeb-4b87-91c6-507d49634342","countryCode":"CL","taxCategoryCode":"IVA","validFrom":"2026-01-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","rowVersion":32},"message":"Tax assignment created successfully"}

```

### tax-unknown-cat
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/tax-assignments' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"countryCode":"CL","taxCategoryCode":"ZZZ","validFrom":"2026-02-01T00:00:00.000Z"}'
HTTP 422
{"message":"the tax category does not exist for the country","code":"TAX_CATEGORY_NOT_FOUND"}

```

### tax-unknown-country
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/tax-assignments' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"countryCode":"ZZ","taxCategoryCode":"IVA","validFrom":"2026-02-01T00:00:00.000Z"}'
HTTP 422
{"message":"the country has no loaded profile","code":"COUNTRY_NOT_FOUND"}

```

### tax-overlap
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/tax-assignments' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"countryCode":"CL","taxCategoryCode":"EXENTO","validFrom":"2025-06-01T00:00:00.000Z"}'
HTTP 422
{"message":"the assignment starts before an existing assignment of the country","code":"TAX_PERIOD_OVERLAP"}

```

### tax-required
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products/ea955d86-95e1-4f36-a407-8959b567cb1c/tax-assignments' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"countryCode":"CL"}'
HTTP 422
{"message":"a tax category code is required","code":"TAX_CATEGORY_REQUIRED"}

```

### tax-default
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/tax-assignments' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"countryCode":"CL","taxCategoryCode":"EXENTO","validFrom":"2026-09-01T00:00:00.000Z"}'
HTTP 201
{"data":{"id":"c66502cf-24af-457b-8e24-55f71671ad14","productId":"62abbb29-9aeb-4b87-91c6-507d49634342","countryCode":"CL","taxCategoryCode":"EXENTO","validFrom":"2026-09-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","rowVersion":34},"message":"Tax assignment created successfully"}

```

### tax-list
```
$ curl -X GET 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/tax-assignments' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":[{"id":"aa23596b-1fc6-4fe4-b0fb-7f5836c73e37","productId":"62abbb29-9aeb-4b87-91c6-507d49634342","countryCode":"CL","taxCategoryCode":"IVA","validFrom":"2026-01-01T00:00:00.000Z","validTo":"2026-09-01T00:00:00.000Z","status":"ACTIVE","rowVersion":33},{"id":"c66502cf-24af-457b-8e24-55f71671ad14","productId":"62abbb29-9aeb-4b87-91c6-507d49634342","countryCode":"CL","taxCategoryCode":"EXENTO","validFrom":"2026-09-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","rowVersion":34}],"message":"Tax assignments retrieved successfully"}

```

### tax-at
```
$ curl -X GET 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/tax?country=CL&at=2026-06-01T00:00:00.000Z' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":{"productId":"62abbb29-9aeb-4b87-91c6-507d49634342","countryCode":"CL","at":"2026-06-01T00:00:00.000Z","taxCategoryCode":"IVA","kind":"TAXABLE","rate":"0.190000"},"message":"Tax category retrieved successfully"}

```

### tax-at-after
```
$ curl -X GET 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/tax?country=CL&at=2026-09-01T00:00:00.000Z' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":{"productId":"62abbb29-9aeb-4b87-91c6-507d49634342","countryCode":"CL","at":"2026-09-01T00:00:00.000Z","taxCategoryCode":"EXENTO","kind":"EXEMPT","rate":null},"message":"Tax category retrieved successfully"}

```

### tax-at-none
```
$ curl -X GET 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/tax?country=CL&at=2025-06-01T00:00:00.000Z' -H 'Authorization: Bearer <MGR-masked>'
HTTP 404
{"message":"no tax assignment for the country and instant","code":"TAX_ASSIGNMENT_NOT_FOUND"}

```

### stores
```
$ curl -X GET 'http://127.0.0.1:3200/v1/stores' -H 'Authorization: Bearer <MGR-masked>'
HTTP 200
{"data":[{"storeId":"893593db-f9ff-491f-9385-9fac79556b6e","code":"S01","name":"Store One","countryCode":"CL","legalEntityRef":null,"status":"ACTIVE","rowVersion":6,"createdAt":"2026-12-04T03:37:29.703Z","updatedAt":"2026-12-04T03:37:29.703Z"},{"storeId":"921023c9-6f8e-42fc-a169-5605683655f7","code":"S02","name":"Store Two","countryCode":"CL","legalEntityRef":null,"status":"ACTIVE","rowVersion":7,"createdAt":"2026-12-04T03:37:29.726Z","updatedAt":"2026-12-04T03:37:29.726Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Stores retrieved successfully"}

```

### tax-default-cat
```
$ curl -X POST 'http://127.0.0.1:3200/v1/products' -H 'Authorization: Bearer <MGR-masked>' -H 'content-type: application/json' -d '{"code":"YOG-355462","name":"Yogur","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","categoryId":"60e2a1e0-18ca-4697-b1e5-cae12395391c","taxAssignments":[{"countryCode":"CL"}],"variants":[{"code":"YOG-V-355462","name":"V","isDefault":true,"presentations":[{"code":"YOG-P-355462","name":"P","quantityKind":"FIXED","baseQuantity":"1","canSell":true}]}]}'
HTTP 201
{"data":{"id":"1d90d490-20ea-4d19-9931-a88409b7562b","code":"YOG-355462","name":"Yogur","description":null,"categoryId":"60e2a1e0-18ca-4697-b1e5-cae12395391c","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","isStocked":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":35,"createdAt":"2026-12-04T03:37:46.348Z","updatedAt":"2026-12-04T03:37:46.348Z","variants":[{"id":"1d7998a3-2a09-4b0d-8063-185e9f8dac5d","productId":"1d90d490-20ea-4d19-9931-a88409b7562b","code":"YOG-V-355462","name":"V","isDefault":true,"variationKey":"","attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":36,"createdAt":"2026-12-04T03:37:46.348Z","updatedAt":"2026-12-04T03:37:46.348Z","presentations":[{"id":"2ae73641-d69e-450b-b88b-5e06b8bb733f","variantId":"1d7998a3-2a09-4b0d-8063-185e9f8dac5d","code":"YOG-P-355462","name":"P","quantityKind":"FIXED","baseQuantity":"1.000000","label":null,"minIncrement":null,"canSell":true,"canBuy":false,"canCount":false,"isDefaultSale":false,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":37,"createdAt":"2026-12-04T03:37:46.348Z","updatedAt":"2026-12-04T03:37:46.348Z"}]}],"taxAssignments":[{"id":"552ce574-e9c1-4d35-a2d9-dc55dfe9fbca","productId":"1d90d490-20ea-4d19-9931-a88409b7562b","countryCode":"CL","taxCategoryCode":"IVA","validFrom":"2026-12-04T03:37:46.372Z","validTo":null,"status":"ACTIVE","rowVersion":38}]},"message":"Product created successfully"}

```

## 16.5 Roles and CORS

### role-reader-write
```
$ curl -X POST 'http://127.0.0.1:3200/v1/units' -H 'Authorization: Bearer <RDR-masked>' -H 'content-type: application/json' -d '{"code":"RDR","name":"x","dimension":"COUNT","factorToReference":"1","quantityScale":0}'
HTTP 403
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}

```

### role-reader-read
```
$ curl -X GET 'http://127.0.0.1:3200/v1/units' -H 'Authorization: Bearer <RDR-masked>'
HTTP 200
{"data":[{"id":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","code":"UN","name":"Unidad (curl)","dimension":"COUNT","factorToReference":"1.000000000","isReference":false,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":9,"createdAt":"2026-12-04T03:37:42.914Z","updatedAt":"2026-12-04T03:37:43.092Z"},{"id":"3d84a133-b0ac-4bec-ba8d-5b0d4b926d2b","code":"g","name":"Gram","dimension":"MASS","factorToReference":"1.000000000","isReference":true,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":1,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"},{"id":"fde960bf-fdc5-4cd1-90d5-ab7efc26cd9c","code":"kg","name":"Kilogram","dimension":"MASS","factorToReference":"1000.000000000","isReference":false,"quantityScale":3,"status":"ACTIVE","retiredAt":null,"rowVersion":2,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"},{"id":"1c2570e6-d623-42f5-ac72-a50b53db76c4","code":"l","name":"Litre","dimension":"VOLUME","factorToReference":"1000.000000000","isReference":false,"quantityScale":3,"status":"ACTIVE","retiredAt":null,"rowVersion":3,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"},{"id":"b1619f67-0296-48da-baed-b9394090bfb4","code":"ml","name":"Millilitre","dimension":"VOLUME","factorToReference":"1.000000000","isReference":true,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":4,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"},{"id":"5761c5c9-6982-4909-8171-14090abc255e","code":"unit","name":"Unit","dimension":"COUNT","factorToReference":"1.000000000","isReference":true,"quantityScale":0,"status":"ACTIVE","retiredAt":null,"rowVersion":5,"createdAt":"2026-12-04T03:37:29.640Z","updatedAt":"2026-12-04T03:37:29.640Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Units retrieved successfully"}

```

### role-admin-list
```
$ curl -X GET 'http://127.0.0.1:3200/v1/products' -H 'Authorization: Bearer <ADM-masked>'
HTTP 200
{"data":[{"id":"62abbb29-9aeb-4b87-91c6-507d49634342","code":"E2E-LECHE","name":"Leche entera 1 L","description":null,"categoryId":"b2682931-a601-448f-b91e-054d94ff1cdd","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","isStocked":true,"attributes":{"marca":"Soprole"},"status":"ACTIVE","retiredAt":null,"rowVersion":20,"createdAt":"2026-12-04T03:37:43.976Z","updatedAt":"2026-12-04T03:37:44.344Z"},{"id":"ea955d86-95e1-4f36-a407-8959b567cb1c","code":"P-KG-355462","name":"Arroz","description":null,"categoryId":null,"baseUnitId":"fde960bf-fdc5-4cd1-90d5-ab7efc26cd9c","isStocked":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":27,"createdAt":"2026-12-04T03:37:45.210Z","updatedAt":"2026-12-04T03:37:45.210Z"},{"id":"1d90d490-20ea-4d19-9931-a88409b7562b","code":"YOG-355462","name":"Yogur","description":null,"categoryId":"60e2a1e0-18ca-4697-b1e5-cae12395391c","baseUnitId":"5e9f1f30-d3b9-41e2-bae6-86216de83dff","isStocked":true,"attributes":null,"status":"ACTIVE","retiredAt":null,"rowVersion":35,"createdAt":"2026-12-04T03:37:46.348Z","updatedAt":"2026-12-04T03:37:46.348Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Products retrieved successfully"}

```

### role-admin-write
```
$ curl -X POST 'http://127.0.0.1:3200/v1/categories' -H 'Authorization: Bearer <ADM-masked>' -H 'content-type: application/json' -d '{"code":"ADM-355462","name":"Creada por tenant_admin"}'
HTTP 201
{"data":{"id":"16a26f0d-aee7-46ed-8c70-541bd78d3b9e","parentId":null,"code":"ADM-355462","name":"Creada por tenant_admin","defaultTaxCategoryCode":null,"status":"ACTIVE","retiredAt":null,"rowVersion":39,"createdAt":"2026-12-04T03:37:46.535Z","updatedAt":"2026-12-04T03:37:46.535Z"},"message":"Category created successfully"}

```

### role-cashier-list
```
$ curl -X GET 'http://127.0.0.1:3200/v1/units' -H 'Authorization: Bearer <CSH-masked>'
HTTP 403
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}

```

### role-no-token
```
$ curl -X GET 'http://127.0.0.1:3200/v1/units'
HTTP 401
{"message":"A valid bearer token is required","code":"UNAUTHORIZED"}

```

### cors-preflight-GET
```
$ curl -X OPTIONS 'http://127.0.0.1:3200/v1/products' -H 'Origin: http://localhost:4202' -H 'Access-Control-Request-Method: GET' -H 'Access-Control-Request-Headers: authorization,content-type'
HTTP 204

```

Response headers of cors-preflight-GET:
```
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4202
access-control-allow-methods: GET,POST,PATCH,PUT
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
vary: origin
```

### cors-preflight-POST
```
$ curl -X OPTIONS 'http://127.0.0.1:3200/v1/products' -H 'Origin: http://localhost:4202' -H 'Access-Control-Request-Method: POST' -H 'Access-Control-Request-Headers: authorization,content-type'
HTTP 204

```

Response headers of cors-preflight-POST:
```
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4202
access-control-allow-methods: GET,POST,PATCH,PUT
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
vary: origin
```

### cors-preflight-PATCH
```
$ curl -X OPTIONS 'http://127.0.0.1:3200/v1/products' -H 'Origin: http://localhost:4202' -H 'Access-Control-Request-Method: PATCH' -H 'Access-Control-Request-Headers: authorization,content-type,if-match'
HTTP 204

```

Response headers of cors-preflight-PATCH:
```
HTTP/1.1 204 No Content
access-control-allow-origin: http://localhost:4202
access-control-allow-methods: GET,POST,PATCH,PUT
access-control-allow-headers: authorization,content-type,if-match,x-correlation-id
access-control-max-age: 600
vary: origin
```

### cors-get-other-origin
```
$ curl -X OPTIONS 'http://127.0.0.1:3200/v1/products' -H 'Origin: http://evil.example.test' -H 'Access-Control-Request-Method: GET'
HTTP 204

```

## 16.6 Error shape, envelope, DELETE

### delete-_v1_products_62abbb29-9aeb-4b87-91c6-507d49634342
```
$ curl -X DELETE 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342' -H 'Authorization: Bearer <MGR-masked>'
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}

```

### delete-_v1_units_5e9f1f30-d3b9-41e2-bae6-86216de83dff
```
$ curl -X DELETE 'http://127.0.0.1:3200/v1/units/5e9f1f30-d3b9-41e2-bae6-86216de83dff' -H 'Authorization: Bearer <MGR-masked>'
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}

```

### delete-_v1_variants_f2c6c0bf-1ad4-4b1f-8424-203f7cca7ec4
```
$ curl -X DELETE 'http://127.0.0.1:3200/v1/variants/f2c6c0bf-1ad4-4b1f-8424-203f7cca7ec4' -H 'Authorization: Bearer <MGR-masked>'
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}

```

### delete-_v1_presentations_21189446-40e6-4043-b07d-f4ee964c7061
```
$ curl -X DELETE 'http://127.0.0.1:3200/v1/presentations/21189446-40e6-4043-b07d-f4ee964c7061' -H 'Authorization: Bearer <MGR-masked>'
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}

```

### delete-_v1_categories_b2682931-a601-448f-b91e-054d94ff1cdd
```
$ curl -X DELETE 'http://127.0.0.1:3200/v1/categories/b2682931-a601-448f-b91e-054d94ff1cdd' -H 'Authorization: Bearer <MGR-masked>'
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}

```

### delete-_v1_attribute-definitions_x
```
$ curl -X DELETE 'http://127.0.0.1:3200/v1/attribute-definitions/x' -H 'Authorization: Bearer <MGR-masked>'
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}

```

### delete-_v1_products_62abbb29-9aeb-4b87-91c6-507d49634342_tax-assignments
```
$ curl -X DELETE 'http://127.0.0.1:3200/v1/products/62abbb29-9aeb-4b87-91c6-507d49634342/tax-assignments' -H 'Authorization: Bearer <MGR-masked>'
HTTP 405
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}

```
