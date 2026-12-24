# Step 24 Report - Manual Endpoint (curl) Verification

- Date: 2026-12-03
- Change: pos-master-catalog-core
- Agent: cc-maestra-agent (Software Factory job 008-pos-master-catalog-core)
- Repository: CC_SUIT_MAESTRA, branch `factory/008-pos-master-catalog-core`
- Stack: PostgreSQL 16 in Docker (`job008-maestra`, port 55433), Liquibase 4.29.2, local API `npm run dev` (`scripts/dev-server.ts`) on `http://127.0.0.1:3108`, tokens signed by the in-memory K2 stub key set. `$A` and `$B` are `catalogue-reader` tokens of T-A and T-B, `$AW` and `$BW` are `catalogue-manager` tokens. No token value appears in this report.

## 24.1 Setup

Commands (from the worktree root, with the development placeholders of `.env.example` exported):

```bash
npm run db:reset                     # baseline state, see the step 23 report
npm run simulate -- basic --out /tmp/batch.json
npm run consume:local -- /tmp/batch.json
npm run profile:load -- --file test/fixtures/country-profiles/CL-v1.json
npm run profile:load -- --file test/fixtures/country-profiles/MX-v1.json
npm run profile:load -- --file test/fixtures/country-profiles/CL-v1.json   # second run
DEV_TOKEN_TENANTS="A=<T-A>,B=<T-B>" PORT=3108 npm run dev
```

Simulated ids: T-A `fa518dcc-1b68-4072-84fb-867feebecbfb`, T-B `5d0c838c-acae-4765-bbca-5978f3c9147d`.

Consumer output (`tenant-activated` for T-A and T-B, plus the stores of the `basic` scenario):

```text
{"level":"INFO","code":"EVENT_PROCESSED","eventType":"tenant-activated","tenantId":"fa518dcc-1b68-4072-84fb-867feebecbfb","status":"APPLIED"}
{"level":"INFO","code":"EVENT_PROCESSED","eventType":"store-created","tenantId":"fa518dcc-1b68-4072-84fb-867feebecbfb","status":"APPLIED"}
{"level":"INFO","code":"EVENT_PROCESSED","eventType":"store-created","tenantId":"fa518dcc-1b68-4072-84fb-867feebecbfb","status":"APPLIED"}
{"level":"INFO","code":"EVENT_PROCESSED","eventType":"tenant-activated","tenantId":"5d0c838c-acae-4765-bbca-5978f3c9147d","status":"APPLIED"}
{"level":"INFO","code":"EVENT_PROCESSED","eventType":"store-created","tenantId":"5d0c838c-acae-4765-bbca-5978f3c9147d","status":"APPLIED"}
{"batchItemFailures":[]}
```

(event ids omitted)

Loader and database state after setup:

```text
$ npm run profile:load -- --file test/fixtures/country-profiles/CL-v1.json
outcome: LOADED
$ npm run profile:load -- --file test/fixtures/country-profiles/MX-v1.json
outcome: LOADED
$ npm run profile:load -- --file test/fixtures/country-profiles/CL-v1.json
outcome: UNCHANGED
--- database state after setup
5d0c838c-acae-4765-bbca-5978f3c9147d|5
fa518dcc-1b68-4072-84fb-867feebecbfb|5
5d0c838c-acae-4765-bbca-5978f3c9147d|g,kg,l,ml,unit
fa518dcc-1b68-4072-84fb-867feebecbfb|g,kg,l,ml,unit
tenant_ref: 2
store_ref: 3
country_profile: 2
tax_category: 3
tax_rate: 2
product: 0
```

Each loader run exited 0 (`LOADED`, `LOADED`, `UNCHANGED`). Each tenant got the 5 template units in the activation transaction.

## 24.6 Loader dry run and conflicting file

Recorded in the step 23 report run on the empty database (same commands, same fixture files):

```text
$ npm run profile:load -- --file test/fixtures/country-profiles/CL-v1.json --dry-run
outcome: WOULD_LOAD (dry run, nothing written)
file: CL-v1.json
profile: CL version 1
checksum: 2058ce148d8c493c9bd728a305ab9d7d00c9d5ec28e249bed15b61d3490fc90f
rows: profiles 1, categories 2, rates 1
exit=0
country_profile_load rows: 0
$ npm run profile:load -- --file /tmp/CL-v1-conflict.json --dry-run
outcome: REJECTED (dry run, nothing written)
...
finding: PROFILE_VERSION_CONFLICT: version 1 of CL is loaded with different content; a loaded version is immutable
exit=1
$ npm run profile:load -- --file /tmp/CL-v1-conflict.json
outcome: REJECTED
file: CL-v1-conflict.json
profile: CL version 1
checksum: 83290e748655d0fdc48f175f0d2bef22e1330d4b0b1fbc70402bdd63a2dc01bc
rows: profiles 0, categories 0, rates 0
finding: PROFILE_VERSION_CONFLICT: version 1 of CL is loaded with different content; a loaded version is immutable
exit=1
```

The CL `STANDARD` rate "0.190000" used below comes from the test fixture `CL-v1.json` and is **UNCONFIRMED** (no source in `docs/pos-platform/sources.md`).

## Results summary

| Task | Check | Expected | Actual |
| ---- | ----- | -------- | ------ |
| 24.2 | GET `/v1/units` as T-A | 5 template units | 200, `g, kg, l, ml, unit` |
| 24.3 | POST BUT (kg) with BUT-S-KG, BUT-S-250 (label 250 g), BUT-S-BLK10; GET it | 201, 200 | 201, 200 |
| 24.3 | `base-quantity?quantity=3` on BUT-S-250 | "0.750000" | "0.750000" |
| 24.3 | `quantity=12` on BUT-S-250; `quantity=1` on BUT-S-BLK10 | "3.000000"; "10.000000" | "3.000000"; "10.000000" |
| 24.4 | box of 12 (TOM-D-12) quantity 2 | "24.000000" | "24.000000" |
| 24.4 | pack of 6 (TOM-D-6) quantity 3 | "18.000000" | "18.000000" |
| 24.5 | PATCH with current `If-Match` | 200 | 200 |
| 24.5 | PATCH with stale `If-Match` | 409 `VERSION_CONFLICT` | 409 `VERSION_CONFLICT` |
| 24.5 | PATCH without `If-Match` | 428 | 428 `PRECONDITION_REQUIRED` |
| 24.5 | PATCH `baseUomId` | 422 `IMMUTABLE_FIELD` | 422 `IMMUTABLE_FIELD` |
| 24.5 | POST presentation "0.2505" on kg | 422 with hint | 422 `NOT_MULTIPLE_OF_RESOLUTION`, `details.hint` `CHOOSE_FINER_BASE_UNIT` |
| 24.5 | POST presentation with JSON number `0.25` | 400 | 400 `DECIMAL_MUST_BE_STRING`, `details.path` `/baseQuantity` |
| 24.6 | POST CL `STANDARD` tax assignment, GET tax at 2026-12-01 | `STANDARD`, "0.190000" | 201; 200 `STANDARD`, `TAXABLE`, "0.190000" (UNCONFIRMED) |
| 24.7 | T-B token on T-A product, presentation, base-quantity, unit; T-B PATCH and retire on T-A ids | 404 | 404 `NOT_FOUND` on all six; T-A product unchanged |
| 24.7 | T-B creates a product with T-A's unit id | rejected | 422 `BASE_UNIT_NOT_FOUND` |
| 24.7 | T-B creates its own BUT (same code as T-A) and lists | only T-B rows | 201; list `['BUT']` for T-B, `['BUT', 'TOM']` for T-A |
| 24.8 | Retire TOM-D-12 and read it back | 200, `RETIRED` | retire 200; GET 200 `RETIRED`; base-quantity 2 still "24.000000" with `presentationStatus` `RETIRED` |

## 24.9 Restore

Database state after the checks:

```text
attribute_definition: 0
country_profile: 2
country_profile_load: 3
databasechangelog: 14
presentation: 7
processed_event: 5
product: 3
product_category: 0
product_tax_assignment: 1
rejected_event: 0
store_ref: 3
tax_category: 3
tax_rate: 2
tenant_change_counter: 2
tenant_ref: 2
unit_of_measure: 10
unit_of_measure_template: 5
variant: 3
roles: maestra_app(bypassrls=false,super=false) maestra_consumer(bypassrls=false,super=false) maestra_loader(bypassrls=false,super=false) maestra_migrator(bypassrls=false,super=false)
```

Restoration: `npm run db:reset` (drop and recreate `cc_maestra`, re-apply 14 changesets), then the state script again. Result: identical to the step 23 baseline (`diff` empty). The task text says "delete test tenants as the owner role"; a reset was used because the country profile tables and `country_profile_load` are append-only (no role holds `DELETE`), so deleting tenants would not return the profile rows to the baseline of zero. The dev tokens under `.local/dev-tokens/` were deleted.

## 25.1 User interface

N/A. This change has no user interface. The admin UI for the catalogue is a separate later change (design open question OQ-C9).

## Observations

- The 422 body for "0.2505" has `message` equal to the code (`"NOT_MULTIPLE_OF_RESOLUTION"`) instead of a sentence. The code and hint are correct; the message text is a cosmetic gap, not covered by a scenario.
- Row versions come from the per-tenant counter, so BUT moved from `rowVersion` 8 to 18 after one PATCH (other rows of the tenant took the versions in between). This is the specified behaviour of `nextRowVersion`.

## Full command log (real output)

```text
## 24.2 units of T-A

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/units'
HTTP 200
{
  "data": [
    {
      "id": "69df6474-ff96-4215-8449-437f615a52ca",
      "code": "g",
      "name": "Gram",
      "dimension": "MASS",
      "factorToReference": "1.000000000",
      "isReference": true,
      "quantityScale": 0,
      "status": "ACTIVE",
      "retiredAt": null,
      "rowVersion": 1,
      "createdAt": "2026-12-03T10:53:10.334Z",
      "updatedAt": "2026-12-03T10:53:10.334Z"
    },
    {
      "id": "4cde326e-1c36-4466-99b7-9cb1fcfa869e",
      "code": "kg",
      "name": "Kilogram",
      "dimension": "MASS",
      "factorToReference": "1000.000000000",
      "isReference": false,
      "quantityScale": 3,
      "status": "ACTIVE",
      "retiredAt": null,
      "rowVersion": 2,
      "createdAt": "2026-12-03T10:53:10.334Z",
      "updatedAt": "2026-12-03T10:53:10.334Z"
    },
    {
      "id": "a9613d5d-df6e-4ad1-bdc5-582f9336e40c",
      "code": "l",
      "name": "Litre",
      "dimension": "VOLUME",
      "factorToReference": "1000.000000000",
      "isReference": false,
      "quantityScale": 3,
      "status": "ACTIVE",
      "retiredAt": null,
      "rowVersion": 3,
      "createdAt": "2026-12-03T10:53:10.334Z",
      "updatedAt": "2026-12-03T10:53:10.334Z"
    },
    {
      "id": "131d8eaf-e2b1-4745-9499-963084e00a6e",
      "code": "ml",
      "name": "Millilitre",
      "dimension": "VOLUME",
      "factorToReference": "1.000000000",
      "isReference": true,
      "quantityScale": 0,
      "status": "ACTIVE",
      "retiredAt": null,
      "rowVersion": 4,
      "createdAt": "2026-12-03T10:53:10.334Z",
      "updatedAt": "2026-12-03T10:53:10.334Z"
    },
    {
      "id": "25b5f6a6-3bb5-42c0-b417-c1742cd17c1d",
      "code": "unit",
      "name": "Unit",
      "dimension": "COUNT",
      "factorToReference": "1.000000000",
      "isReference": true,
      "quantityScale": 0,
      "status": "ACTIVE",
      "retiredAt": null,
      "rowVersion": 5,
      "createdAt": "2026-12-03T10:53:10.334Z",
      "updatedAt": "2026-12-03T10:53:10.334Z"
    }
  ],
  "pagination": {
    "limit": 50,
    "nextCursor": null
  },
  "message": "Units retrieved successfully"
}
unit codes: g,kg,l,ml,unit
## 24.3 butter BUT

$ curl -s -X POST -H 'Authorization: Bearer $AW' -H 'Content-Type: application/json' -d '{"code":"BUT","name":"Butter","baseUnitId":"4cde326e-1c36-4466-99b7-9cb1fcfa869e","variants":[{"code":"BUT-S","name":"Butter salted","isDefault":true,"presentations":[{"code":"BUT-S-KG","name":"Butter salted, per kg","quantityKind":"FIXED","baseQuantity":"1.000000","canBuy":true,"canCount":true},{"code":"BUT-S-250","name":"Butter salted 250 g","quantityKind":"FIXED","baseQuantity":"0.250000","label":{"unitId":"69df6474-ff96-4215-8449-437f615a52ca","quantity":"250"},"canSell":true,"isDefaultSale":true},{"code":"BUT-S-BLK10","name":"Butter block 10 kg","quantityKind":"FIXED","baseQuantity":"10.000000","canBuy":true}]}]}' 'http://127.0.0.1:3108/v1/products'
HTTP 201
{
  "data": {
    "id": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
    "code": "BUT",
    "name": "Butter",
    "description": null,
    "categoryId": null,
    "baseUnitId": "4cde326e-1c36-4466-99b7-9cb1fcfa869e",
    "isStocked": true,
    "attributes": null,
    "status": "ACTIVE",
    "retiredAt": null,
    "rowVersion": 8,
    "createdAt": "2026-12-03T10:57:19.454Z",
    "updatedAt": "2026-12-03T10:57:19.454Z",
    "variants": [
      {
        "id": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
        "productId": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
        "code": "BUT-S",
        "name": "Butter salted",
        "isDefault": true,
        "variationKey": "",
        "attributes": null,
        "status": "ACTIVE",
        "retiredAt": null,
        "rowVersion": 9,
        "createdAt": "2026-12-03T10:57:19.454Z",
        "updatedAt": "2026-12-03T10:57:19.454Z",
        "presentations": [
          {
            "id": "5ea4b889-bfb3-4a69-bdc4-68f24dd6393e",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-KG",
            "name": "Butter salted, per kg",
            "quantityKind": "FIXED",
            "baseQuantity": "1.000000",
            "label": null,
            "minIncrement": null,
            "canSell": false,
            "canBuy": true,
            "canCount": true,
            "isDefaultSale": false,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 10,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          },
          {
            "id": "9ebada14-fc60-402a-925b-47ec1e33b880",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-250",
            "name": "Butter salted 250 g",
            "quantityKind": "FIXED",
            "baseQuantity": "0.250000",
            "label": {
              "unitId": "69df6474-ff96-4215-8449-437f615a52ca",
              "quantity": "250.000000"
            },
            "minIncrement": null,
            "canSell": true,
            "canBuy": false,
            "canCount": false,
            "isDefaultSale": true,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 11,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          },
          {
            "id": "803f6f50-a4c8-4c66-b801-ae8e87efa64d",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-BLK10",
            "name": "Butter block 10 kg",
            "quantityKind": "FIXED",
            "baseQuantity": "10.000000",
            "label": null,
            "minIncrement": null,
            "canSell": false,
            "canBuy": true,
            "canCount": false,
            "isDefaultSale": false,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 12,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          }
        ]
      }
    ],
    "taxAssignments": []
  },
  "message": "Product created successfully"
}

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8'
HTTP 200
{
  "data": {
    "id": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
    "code": "BUT",
    "name": "Butter",
    "description": null,
    "categoryId": null,
    "baseUnitId": "4cde326e-1c36-4466-99b7-9cb1fcfa869e",
    "isStocked": true,
    "attributes": null,
    "status": "ACTIVE",
    "retiredAt": null,
    "rowVersion": 8,
    "createdAt": "2026-12-03T10:57:19.454Z",
    "updatedAt": "2026-12-03T10:57:19.454Z",
    "variants": [
      {
        "id": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
        "productId": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
        "code": "BUT-S",
        "name": "Butter salted",
        "isDefault": true,
        "variationKey": "",
        "attributes": null,
        "status": "ACTIVE",
        "retiredAt": null,
        "rowVersion": 9,
        "createdAt": "2026-12-03T10:57:19.454Z",
        "updatedAt": "2026-12-03T10:57:19.454Z",
        "presentations": [
          {
            "id": "9ebada14-fc60-402a-925b-47ec1e33b880",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-250",
            "name": "Butter salted 250 g",
            "quantityKind": "FIXED",
            "baseQuantity": "0.250000",
            "label": {
              "unitId": "69df6474-ff96-4215-8449-437f615a52ca",
              "quantity": "250.000000"
            },
            "minIncrement": null,
            "canSell": true,
            "canBuy": false,
            "canCount": false,
            "isDefaultSale": true,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 11,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          },
          {
            "id": "803f6f50-a4c8-4c66-b801-ae8e87efa64d",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-BLK10",
            "name": "Butter block 10 kg",
            "quantityKind": "FIXED",
            "baseQuantity": "10.000000",
            "label": null,
            "minIncrement": null,
            "canSell": false,
            "canBuy": true,
            "canCount": false,
            "isDefaultSale": false,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 12,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          },
          {
            "id": "5ea4b889-bfb3-4a69-bdc4-68f24dd6393e",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-KG",
            "name": "Butter salted, per kg",
            "quantityKind": "FIXED",
            "baseQuantity": "1.000000",
            "label": null,
            "minIncrement": null,
            "canSell": false,
            "canBuy": true,
            "canCount": true,
            "isDefaultSale": false,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 10,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          }
        ]
      }
    ]
  },
  "message": "Product retrieved successfully"
}

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/presentations/9ebada14-fc60-402a-925b-47ec1e33b880/base-quantity?quantity=3'
HTTP 200
{
  "data": {
    "presentationId": "9ebada14-fc60-402a-925b-47ec1e33b880",
    "presentationStatus": "ACTIVE",
    "enteredQuantity": "3",
    "baseQuantity": "0.750000",
    "baseUnit": {
      "id": "4cde326e-1c36-4466-99b7-9cb1fcfa869e",
      "code": "kg"
    }
  },
  "message": "Base quantity calculated successfully"
}

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/presentations/9ebada14-fc60-402a-925b-47ec1e33b880/base-quantity?quantity=12'
HTTP 200
{
  "data": {
    "presentationId": "9ebada14-fc60-402a-925b-47ec1e33b880",
    "presentationStatus": "ACTIVE",
    "enteredQuantity": "12",
    "baseQuantity": "3.000000",
    "baseUnit": {
      "id": "4cde326e-1c36-4466-99b7-9cb1fcfa869e",
      "code": "kg"
    }
  },
  "message": "Base quantity calculated successfully"
}

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/presentations/803f6f50-a4c8-4c66-b801-ae8e87efa64d/base-quantity?quantity=1'
HTTP 200
{
  "data": {
    "presentationId": "803f6f50-a4c8-4c66-b801-ae8e87efa64d",
    "presentationStatus": "ACTIVE",
    "enteredQuantity": "1",
    "baseQuantity": "10.000000",
    "baseUnit": {
      "id": "4cde326e-1c36-4466-99b7-9cb1fcfa869e",
      "code": "kg"
    }
  },
  "message": "Base quantity calculated successfully"
}
## 24.4 box of 12 and pack of 6 (TOM, base unit)

$ curl -s -X POST -H 'Authorization: Bearer $AW' -H 'Content-Type: application/json' -d '{"code":"TOM","name":"Canned tomatoes 400 g","baseUnitId":"25b5f6a6-3bb5-42c0-b417-c1742cd17c1d","variants":[{"code":"TOM-D","name":"Canned tomatoes","isDefault":true,"presentations":[{"code":"TOM-D-1","name":"Tomatoes x1","quantityKind":"FIXED","baseQuantity":"1","canSell":true,"isDefaultSale":true},{"code":"TOM-D-6","name":"Tomatoes x6","quantityKind":"FIXED","baseQuantity":"6","canSell":true},{"code":"TOM-D-12","name":"Tomatoes x12","quantityKind":"FIXED","baseQuantity":"12","canSell":true}]}]}' 'http://127.0.0.1:3108/v1/products'
HTTP 201
{
  "data": {
    "id": "f907ac44-1b8d-493f-844c-f8e339f6ff1a",
    "code": "TOM",
    "name": "Canned tomatoes 400 g",
    "description": null,
    "categoryId": null,
    "baseUnitId": "25b5f6a6-3bb5-42c0-b417-c1742cd17c1d",
    "isStocked": true,
    "attributes": null,
    "status": "ACTIVE",
    "retiredAt": null,
    "rowVersion": 13,
    "createdAt": "2026-12-03T10:57:22.050Z",
    "updatedAt": "2026-12-03T10:57:22.050Z",
    "variants": [
      {
        "id": "23c2f34a-3dc7-4941-a216-8ffb0a1e017f",
        "productId": "f907ac44-1b8d-493f-844c-f8e339f6ff1a",
        "code": "TOM-D",
        "name": "Canned tomatoes",
        "isDefault": true,
        "variationKey": "",
        "attributes": null,
        "status": "ACTIVE",
        "retiredAt": null,
        "rowVersion": 14,
        "createdAt": "2026-12-03T10:57:22.050Z",
        "updatedAt": "2026-12-03T10:57:22.050Z",
        "presentations": [
          {
            "id": "3fe8df15-bcc3-46e9-879a-fce6911c0244",
            "variantId": "23c2f34a-3dc7-4941-a216-8ffb0a1e017f",
            "code": "TOM-D-1",
            "name": "Tomatoes x1",
            "quantityKind": "FIXED",
            "baseQuantity": "1.000000",
            "label": null,
            "minIncrement": null,
            "canSell": true,
            "canBuy": false,
            "canCount": false,
            "isDefaultSale": true,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 15,
            "createdAt": "2026-12-03T10:57:22.050Z",
            "updatedAt": "2026-12-03T10:57:22.050Z"
          },
          {
            "id": "86a1b5dc-83b6-4f90-8d7e-2749e083f008",
            "variantId": "23c2f34a-3dc7-4941-a216-8ffb0a1e017f",
            "code": "TOM-D-6",
            "name": "Tomatoes x6",
            "quantityKind": "FIXED",
            "baseQuantity": "6.000000",
            "label": null,
            "minIncrement": null,
            "canSell": true,
            "canBuy": false,
            "canCount": false,
            "isDefaultSale": false,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 16,
            "createdAt": "2026-12-03T10:57:22.050Z",
            "updatedAt": "2026-12-03T10:57:22.050Z"
          },
          {
            "id": "1a4d6cbe-3ab1-4945-9b9c-45fac7298bd9",
            "variantId": "23c2f34a-3dc7-4941-a216-8ffb0a1e017f",
            "code": "TOM-D-12",
            "name": "Tomatoes x12",
            "quantityKind": "FIXED",
            "baseQuantity": "12.000000",
            "label": null,
            "minIncrement": null,
            "canSell": true,
            "canBuy": false,
            "canCount": false,
            "isDefaultSale": false,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 17,
            "createdAt": "2026-12-03T10:57:22.050Z",
            "updatedAt": "2026-12-03T10:57:22.050Z"
          }
        ]
      }
    ],
    "taxAssignments": []
  },
  "message": "Product created successfully"
}

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/presentations/1a4d6cbe-3ab1-4945-9b9c-45fac7298bd9/base-quantity?quantity=2'
HTTP 200
{
  "data": {
    "presentationId": "1a4d6cbe-3ab1-4945-9b9c-45fac7298bd9",
    "presentationStatus": "ACTIVE",
    "enteredQuantity": "2",
    "baseQuantity": "24.000000",
    "baseUnit": {
      "id": "25b5f6a6-3bb5-42c0-b417-c1742cd17c1d",
      "code": "unit"
    }
  },
  "message": "Base quantity calculated successfully"
}

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/presentations/86a1b5dc-83b6-4f90-8d7e-2749e083f008/base-quantity?quantity=3'
HTTP 200
{
  "data": {
    "presentationId": "86a1b5dc-83b6-4f90-8d7e-2749e083f008",
    "presentationStatus": "ACTIVE",
    "enteredQuantity": "3",
    "baseQuantity": "18.000000",
    "baseUnit": {
      "id": "25b5f6a6-3bb5-42c0-b417-c1742cd17c1d",
      "code": "unit"
    }
  },
  "message": "Base quantity calculated successfully"
}
## 24.5 concurrency and validation errors

$ curl -s -X PATCH -H 'Authorization: Bearer $AW' -H 'If-Match: 8' -H 'Content-Type: application/json' -d '{"name":"Butter (renamed)"}' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8'
HTTP 200
{
  "data": {
    "id": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
    "code": "BUT",
    "name": "Butter (renamed)",
    "description": null,
    "categoryId": null,
    "baseUnitId": "4cde326e-1c36-4466-99b7-9cb1fcfa869e",
    "isStocked": true,
    "attributes": null,
    "status": "ACTIVE",
    "retiredAt": null,
    "rowVersion": 18,
    "createdAt": "2026-12-03T10:57:19.454Z",
    "updatedAt": "2026-12-03T10:57:22.891Z"
  },
  "message": "Product updated successfully"
}

$ curl -s -X PATCH -H 'Authorization: Bearer $AW' -H 'If-Match: 8' -H 'Content-Type: application/json' -d '{"name":"Butter stale"}' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8'
HTTP 409
{
  "message": "The row was changed by someone else; reload and retry",
  "code": "VERSION_CONFLICT"
}

$ curl -s -X PATCH -H 'Authorization: Bearer $AW' -H 'Content-Type: application/json' -d '{"name":"Butter no precondition"}' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8'
HTTP 428
{
  "message": "The If-Match header with the rowVersion is required",
  "code": "PRECONDITION_REQUIRED"
}

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8'
HTTP 200
{
  "data": {
    "id": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
    "code": "BUT",
    "name": "Butter (renamed)",
    "description": null,
    "categoryId": null,
    "baseUnitId": "4cde326e-1c36-4466-99b7-9cb1fcfa869e",
    "isStocked": true,
    "attributes": null,
    "status": "ACTIVE",
    "retiredAt": null,
    "rowVersion": 18,
    "createdAt": "2026-12-03T10:57:19.454Z",
    "updatedAt": "2026-12-03T10:57:22.891Z",
    "variants": [
      {
        "id": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
        "productId": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
        "code": "BUT-S",
        "name": "Butter salted",
        "isDefault": true,
        "variationKey": "",
        "attributes": null,
        "status": "ACTIVE",
        "retiredAt": null,
        "rowVersion": 9,
        "createdAt": "2026-12-03T10:57:19.454Z",
        "updatedAt": "2026-12-03T10:57:19.454Z",
        "presentations": [
          {
            "id": "9ebada14-fc60-402a-925b-47ec1e33b880",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-250",
            "name": "Butter salted 250 g",
            "quantityKind": "FIXED",
            "baseQuantity": "0.250000",
            "label": {
              "unitId": "69df6474-ff96-4215-8449-437f615a52ca",
              "quantity": "250.000000"
            },
            "minIncrement": null,
            "canSell": true,
            "canBuy": false,
            "canCount": false,
            "isDefaultSale": true,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 11,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          },
          {
            "id": "803f6f50-a4c8-4c66-b801-ae8e87efa64d",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-BLK10",
            "name": "Butter block 10 kg",
            "quantityKind": "FIXED",
            "baseQuantity": "10.000000",
            "label": null,
            "minIncrement": null,
            "canSell": false,
            "canBuy": true,
            "canCount": false,
            "isDefaultSale": false,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 12,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          },
          {
            "id": "5ea4b889-bfb3-4a69-bdc4-68f24dd6393e",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-KG",
            "name": "Butter salted, per kg",
            "quantityKind": "FIXED",
            "baseQuantity": "1.000000",
            "label": null,
            "minIncrement": null,
            "canSell": false,
            "canBuy": true,
            "canCount": true,
            "isDefaultSale": false,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 10,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          }
        ]
      }
    ]
  },
  "message": "Product retrieved successfully"
}

$ curl -s -X PATCH -H 'Authorization: Bearer $AW' -H 'If-Match: 18' -H 'Content-Type: application/json' -d '{"baseUomId":"69df6474-ff96-4215-8449-437f615a52ca"}' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8'
HTTP 422
{
  "message": "baseUomId cannot be changed after creation",
  "code": "IMMUTABLE_FIELD",
  "details": {
    "field": "baseUomId"
  }
}

$ curl -s -X POST -H 'Authorization: Bearer $AW' -H 'Content-Type: application/json' -d '{"code":"BUT-S-2505","name":"Bad 250.5 g","quantityKind":"FIXED","baseQuantity":"0.2505"}' 'http://127.0.0.1:3108/v1/variants/ed2285d8-490f-4a0c-91ee-09e881b375c4/presentations'
HTTP 422
{
  "message": "NOT_MULTIPLE_OF_RESOLUTION",
  "code": "NOT_MULTIPLE_OF_RESOLUTION",
  "details": {
    "hint": "CHOOSE_FINER_BASE_UNIT"
  }
}

$ curl -s -X POST -H 'Authorization: Bearer $AW' -H 'Content-Type: application/json' -d '{"code":"BUT-S-NUM","name":"Number quantity","quantityKind":"FIXED","baseQuantity":0.25}' 'http://127.0.0.1:3108/v1/variants/ed2285d8-490f-4a0c-91ee-09e881b375c4/presentations'
HTTP 400
{
  "message": "Decimals must be sent as strings",
  "code": "DECIMAL_MUST_BE_STRING",
  "details": {
    "path": "/baseQuantity"
  }
}

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8'
HTTP 200
{
  "data": {
    "id": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
    "code": "BUT",
    "name": "Butter (renamed)",
    "description": null,
    "categoryId": null,
    "baseUnitId": "4cde326e-1c36-4466-99b7-9cb1fcfa869e",
    "isStocked": true,
    "attributes": null,
    "status": "ACTIVE",
    "retiredAt": null,
    "rowVersion": 18,
    "createdAt": "2026-12-03T10:57:19.454Z",
    "updatedAt": "2026-12-03T10:57:22.891Z",
    "variants": [
      {
        "id": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
        "productId": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
        "code": "BUT-S",
        "name": "Butter salted",
        "isDefault": true,
        "variationKey": "",
        "attributes": null,
        "status": "ACTIVE",
        "retiredAt": null,
        "rowVersion": 9,
        "createdAt": "2026-12-03T10:57:19.454Z",
        "updatedAt": "2026-12-03T10:57:19.454Z",
        "presentations": [
          {
            "id": "9ebada14-fc60-402a-925b-47ec1e33b880",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-250",
            "name": "Butter salted 250 g",
            "quantityKind": "FIXED",
            "baseQuantity": "0.250000",
            "label": {
              "unitId": "69df6474-ff96-4215-8449-437f615a52ca",
              "quantity": "250.000000"
            },
            "minIncrement": null,
            "canSell": true,
            "canBuy": false,
            "canCount": false,
            "isDefaultSale": true,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 11,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          },
          {
            "id": "803f6f50-a4c8-4c66-b801-ae8e87efa64d",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-BLK10",
            "name": "Butter block 10 kg",
            "quantityKind": "FIXED",
            "baseQuantity": "10.000000",
            "label": null,
            "minIncrement": null,
            "canSell": false,
            "canBuy": true,
            "canCount": false,
            "isDefaultSale": false,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 12,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          },
          {
            "id": "5ea4b889-bfb3-4a69-bdc4-68f24dd6393e",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-KG",
            "name": "Butter salted, per kg",
            "quantityKind": "FIXED",
            "baseQuantity": "1.000000",
            "label": null,
            "minIncrement": null,
            "canSell": false,
            "canBuy": true,
            "canCount": true,
            "isDefaultSale": false,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 10,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          }
        ]
      }
    ]
  },
  "message": "Product retrieved successfully"
}
presentations of BUT after the rejected posts: ['BUT-S-250', 'BUT-S-BLK10', 'BUT-S-KG']
## 24.6 tax assignment and query (CL STANDARD, fixture rate UNCONFIRMED)

$ curl -s -X POST -H 'Authorization: Bearer $AW' -H 'Content-Type: application/json' -d '{"countryCode":"CL","taxCategoryCode":"STANDARD","validFrom":"2026-11-01T00:00:00Z"}' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8/tax-assignments'
HTTP 201
{
  "data": {
    "id": "fc018979-9764-40f6-bda2-eab584ff78ec",
    "productId": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
    "countryCode": "CL",
    "taxCategoryCode": "STANDARD",
    "validFrom": "2026-11-01T00:00:00.000Z",
    "validTo": null,
    "status": "ACTIVE",
    "rowVersion": 19
  },
  "message": "Tax assignment created successfully"
}

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8/tax?country=CL&at=2026-12-01T00:00:00Z'
HTTP 200
{
  "data": {
    "productId": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
    "countryCode": "CL",
    "at": "2026-12-01T00:00:00.000Z",
    "taxCategoryCode": "STANDARD",
    "kind": "TAXABLE",
    "rate": "0.190000"
  },
  "message": "Tax category retrieved successfully"
}

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8/tax-assignments'
HTTP 200
{
  "data": [
    {
      "id": "fc018979-9764-40f6-bda2-eab584ff78ec",
      "productId": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
      "countryCode": "CL",
      "taxCategoryCode": "STANDARD",
      "validFrom": "2026-11-01T00:00:00.000Z",
      "validTo": null,
      "status": "ACTIVE",
      "rowVersion": 19
    }
  ],
  "message": "Tax assignments retrieved successfully"
}
## 24.7 cross-tenant

$ curl -s -X GET -H 'Authorization: Bearer $B' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8'
HTTP 404
{
  "message": "The product was not found",
  "code": "NOT_FOUND"
}

$ curl -s -X GET -H 'Authorization: Bearer $B' 'http://127.0.0.1:3108/v1/presentations/9ebada14-fc60-402a-925b-47ec1e33b880'
HTTP 404
{
  "message": "The presentation was not found",
  "code": "NOT_FOUND"
}

$ curl -s -X GET -H 'Authorization: Bearer $B' 'http://127.0.0.1:3108/v1/presentations/9ebada14-fc60-402a-925b-47ec1e33b880/base-quantity?quantity=3'
HTTP 404
{
  "message": "The presentation was not found",
  "code": "NOT_FOUND"
}

$ curl -s -X PATCH -H 'Authorization: Bearer $BW' -H 'If-Match: 18' -H 'Content-Type: application/json' -d '{"name":"hijack"}' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8'
HTTP 404
{
  "message": "The product was not found",
  "code": "NOT_FOUND"
}

$ curl -s -X POST -H 'Authorization: Bearer $BW' -H 'If-Match: 1' 'http://127.0.0.1:3108/v1/presentations/1a4d6cbe-3ab1-4945-9b9c-45fac7298bd9/retire'
HTTP 404
{
  "message": "The presentation was not found",
  "code": "NOT_FOUND"
}

$ curl -s -X GET -H 'Authorization: Bearer $B' 'http://127.0.0.1:3108/v1/units/4cde326e-1c36-4466-99b7-9cb1fcfa869e'
HTTP 404
{
  "message": "The unit was not found",
  "code": "NOT_FOUND"
}

$ curl -s -X POST -H 'Authorization: Bearer $BW' -H 'Content-Type: application/json' -d '{"code":"BUT","name":"Butter of B","baseUnitId":"dbb8e6cc-0dad-4362-bd50-df94e9ab911e","variants":[{"code":"BUT-S","name":"Butter of B","isDefault":true,"presentations":[{"code":"BUT-S-KG","name":"per kg","quantityKind":"FIXED","baseQuantity":"1.000000","canSell":true,"isDefaultSale":true}]}]}' 'http://127.0.0.1:3108/v1/products'
HTTP 201
{
  "data": {
    "id": "afbdd41f-233d-4194-87d3-770150db9ca5",
    "code": "BUT",
    "name": "Butter of B",
    "description": null,
    "categoryId": null,
    "baseUnitId": "dbb8e6cc-0dad-4362-bd50-df94e9ab911e",
    "isStocked": true,
    "attributes": null,
    "status": "ACTIVE",
    "retiredAt": null,
    "rowVersion": 7,
    "createdAt": "2026-12-03T10:57:25.879Z",
    "updatedAt": "2026-12-03T10:57:25.879Z",
    "variants": [
      {
        "id": "9db4908b-a3a6-4c82-bc6f-3a6628e4f23e",
        "productId": "afbdd41f-233d-4194-87d3-770150db9ca5",
        "code": "BUT-S",
        "name": "Butter of B",
        "isDefault": true,
        "variationKey": "",
        "attributes": null,
        "status": "ACTIVE",
        "retiredAt": null,
        "rowVersion": 8,
        "createdAt": "2026-12-03T10:57:25.879Z",
        "updatedAt": "2026-12-03T10:57:25.879Z",
        "presentations": [
          {
            "id": "ce2341c0-ddb4-45dc-b57a-6e9a34f3c287",
            "variantId": "9db4908b-a3a6-4c82-bc6f-3a6628e4f23e",
            "code": "BUT-S-KG",
            "name": "per kg",
            "quantityKind": "FIXED",
            "baseQuantity": "1.000000",
            "label": null,
            "minIncrement": null,
            "canSell": true,
            "canBuy": false,
            "canCount": false,
            "isDefaultSale": true,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 9,
            "createdAt": "2026-12-03T10:57:25.879Z",
            "updatedAt": "2026-12-03T10:57:25.879Z"
          }
        ]
      }
    ],
    "taxAssignments": []
  },
  "message": "Product created successfully"
}

$ curl -s -X POST -H 'Authorization: Bearer $BW' -H 'Content-Type: application/json' -d '{"code":"XB","name":"B with A unit","baseUnitId":"4cde326e-1c36-4466-99b7-9cb1fcfa869e","variants":[{"code":"XB-S","name":"x","isDefault":true,"presentations":[{"code":"XB-S-KG","name":"per kg","quantityKind":"FIXED","baseQuantity":"1.000000"}]}]}' 'http://127.0.0.1:3108/v1/products'
HTTP 422
{
  "message": "the base unit was not found",
  "code": "BASE_UNIT_NOT_FOUND"
}

$ curl -s -X GET -H 'Authorization: Bearer $B' 'http://127.0.0.1:3108/v1/products'
HTTP 200
{
  "data": [
    {
      "id": "afbdd41f-233d-4194-87d3-770150db9ca5",
      "code": "BUT",
      "name": "Butter of B",
      "description": null,
      "categoryId": null,
      "baseUnitId": "dbb8e6cc-0dad-4362-bd50-df94e9ab911e",
      "isStocked": true,
      "attributes": null,
      "status": "ACTIVE",
      "retiredAt": null,
      "rowVersion": 7,
      "createdAt": "2026-12-03T10:57:25.879Z",
      "updatedAt": "2026-12-03T10:57:25.879Z"
    }
  ],
  "pagination": {
    "limit": 50,
    "nextCursor": null
  },
  "message": "Products retrieved successfully"
}
T-B product codes: ['BUT']

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/products'
HTTP 200
{
  "data": [
    {
      "id": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
      "code": "BUT",
      "name": "Butter (renamed)",
      "description": null,
      "categoryId": null,
      "baseUnitId": "4cde326e-1c36-4466-99b7-9cb1fcfa869e",
      "isStocked": true,
      "attributes": null,
      "status": "ACTIVE",
      "retiredAt": null,
      "rowVersion": 18,
      "createdAt": "2026-12-03T10:57:19.454Z",
      "updatedAt": "2026-12-03T10:57:22.891Z"
    },
    {
      "id": "f907ac44-1b8d-493f-844c-f8e339f6ff1a",
      "code": "TOM",
      "name": "Canned tomatoes 400 g",
      "description": null,
      "categoryId": null,
      "baseUnitId": "25b5f6a6-3bb5-42c0-b417-c1742cd17c1d",
      "isStocked": true,
      "attributes": null,
      "status": "ACTIVE",
      "retiredAt": null,
      "rowVersion": 13,
      "createdAt": "2026-12-03T10:57:22.050Z",
      "updatedAt": "2026-12-03T10:57:22.050Z"
    }
  ],
  "pagination": {
    "limit": 50,
    "nextCursor": null
  },
  "message": "Products retrieved successfully"
}
T-A product codes: ['BUT', 'TOM']

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/products/ae19f295-c09f-41f0-bb1d-797210c7c9b8'
HTTP 200
{
  "data": {
    "id": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
    "code": "BUT",
    "name": "Butter (renamed)",
    "description": null,
    "categoryId": null,
    "baseUnitId": "4cde326e-1c36-4466-99b7-9cb1fcfa869e",
    "isStocked": true,
    "attributes": null,
    "status": "ACTIVE",
    "retiredAt": null,
    "rowVersion": 18,
    "createdAt": "2026-12-03T10:57:19.454Z",
    "updatedAt": "2026-12-03T10:57:22.891Z",
    "variants": [
      {
        "id": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
        "productId": "ae19f295-c09f-41f0-bb1d-797210c7c9b8",
        "code": "BUT-S",
        "name": "Butter salted",
        "isDefault": true,
        "variationKey": "",
        "attributes": null,
        "status": "ACTIVE",
        "retiredAt": null,
        "rowVersion": 9,
        "createdAt": "2026-12-03T10:57:19.454Z",
        "updatedAt": "2026-12-03T10:57:19.454Z",
        "presentations": [
          {
            "id": "9ebada14-fc60-402a-925b-47ec1e33b880",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-250",
            "name": "Butter salted 250 g",
            "quantityKind": "FIXED",
            "baseQuantity": "0.250000",
            "label": {
              "unitId": "69df6474-ff96-4215-8449-437f615a52ca",
              "quantity": "250.000000"
            },
            "minIncrement": null,
            "canSell": true,
            "canBuy": false,
            "canCount": false,
            "isDefaultSale": true,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 11,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          },
          {
            "id": "803f6f50-a4c8-4c66-b801-ae8e87efa64d",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-BLK10",
            "name": "Butter block 10 kg",
            "quantityKind": "FIXED",
            "baseQuantity": "10.000000",
            "label": null,
            "minIncrement": null,
            "canSell": false,
            "canBuy": true,
            "canCount": false,
            "isDefaultSale": false,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 12,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          },
          {
            "id": "5ea4b889-bfb3-4a69-bdc4-68f24dd6393e",
            "variantId": "ed2285d8-490f-4a0c-91ee-09e881b375c4",
            "code": "BUT-S-KG",
            "name": "Butter salted, per kg",
            "quantityKind": "FIXED",
            "baseQuantity": "1.000000",
            "label": null,
            "minIncrement": null,
            "canSell": false,
            "canBuy": true,
            "canCount": true,
            "isDefaultSale": false,
            "attributes": null,
            "status": "ACTIVE",
            "retiredAt": null,
            "rowVersion": 10,
            "createdAt": "2026-12-03T10:57:19.454Z",
            "updatedAt": "2026-12-03T10:57:19.454Z"
          }
        ]
      }
    ]
  },
  "message": "Product retrieved successfully"
}
T-A BUT name after the T-B PATCH attempt: Butter (renamed)
## 24.8 retire a presentation and read it back

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/presentations/1a4d6cbe-3ab1-4945-9b9c-45fac7298bd9'
HTTP 200
{
  "data": {
    "id": "1a4d6cbe-3ab1-4945-9b9c-45fac7298bd9",
    "variantId": "23c2f34a-3dc7-4941-a216-8ffb0a1e017f",
    "code": "TOM-D-12",
    "name": "Tomatoes x12",
    "quantityKind": "FIXED",
    "baseQuantity": "12.000000",
    "label": null,
    "minIncrement": null,
    "canSell": true,
    "canBuy": false,
    "canCount": false,
    "isDefaultSale": false,
    "attributes": null,
    "status": "ACTIVE",
    "retiredAt": null,
    "rowVersion": 17,
    "createdAt": "2026-12-03T10:57:22.050Z",
    "updatedAt": "2026-12-03T10:57:22.050Z"
  },
  "message": "Presentation retrieved successfully"
}

$ curl -s -X POST -H 'Authorization: Bearer $AW' -H 'If-Match: 17' 'http://127.0.0.1:3108/v1/presentations/1a4d6cbe-3ab1-4945-9b9c-45fac7298bd9/retire'
HTTP 200
{
  "data": {
    "id": "1a4d6cbe-3ab1-4945-9b9c-45fac7298bd9",
    "variantId": "23c2f34a-3dc7-4941-a216-8ffb0a1e017f",
    "code": "TOM-D-12",
    "name": "Tomatoes x12",
    "quantityKind": "FIXED",
    "baseQuantity": "12.000000",
    "label": null,
    "minIncrement": null,
    "canSell": true,
    "canBuy": false,
    "canCount": false,
    "isDefaultSale": false,
    "attributes": null,
    "status": "RETIRED",
    "retiredAt": "2026-12-03T10:57:27.113Z",
    "rowVersion": 20,
    "createdAt": "2026-12-03T10:57:22.050Z",
    "updatedAt": "2026-12-03T10:57:27.113Z"
  },
  "message": "Presentation retired successfully"
}

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/presentations/1a4d6cbe-3ab1-4945-9b9c-45fac7298bd9'
HTTP 200
{
  "data": {
    "id": "1a4d6cbe-3ab1-4945-9b9c-45fac7298bd9",
    "variantId": "23c2f34a-3dc7-4941-a216-8ffb0a1e017f",
    "code": "TOM-D-12",
    "name": "Tomatoes x12",
    "quantityKind": "FIXED",
    "baseQuantity": "12.000000",
    "label": null,
    "minIncrement": null,
    "canSell": true,
    "canBuy": false,
    "canCount": false,
    "isDefaultSale": false,
    "attributes": null,
    "status": "RETIRED",
    "retiredAt": "2026-12-03T10:57:27.113Z",
    "rowVersion": 20,
    "createdAt": "2026-12-03T10:57:22.050Z",
    "updatedAt": "2026-12-03T10:57:27.113Z"
  },
  "message": "Presentation retrieved successfully"
}

$ curl -s -X GET -H 'Authorization: Bearer $A' 'http://127.0.0.1:3108/v1/presentations/1a4d6cbe-3ab1-4945-9b9c-45fac7298bd9/base-quantity?quantity=2'
HTTP 200
{
  "data": {
    "presentationId": "1a4d6cbe-3ab1-4945-9b9c-45fac7298bd9",
    "presentationStatus": "RETIRED",
    "enteredQuantity": "2",
    "baseQuantity": "24.000000",
    "baseUnit": {
      "id": "25b5f6a6-3bb5-42c0-b417-c1742cd17c1d",
      "code": "unit"
    }
  },
  "message": "Base quantity calculated successfully"
}
```

## Outcome

- Step 24 status: PASS
- Blocking issues: none
