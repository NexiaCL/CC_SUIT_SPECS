# Step 13 Report - Manual Endpoint Testing with curl

- Date: 2026-12-03
- Change: pos-master-price-engine
- Agent: cc-maestra-agent (factory job 012-pos-master-price-engine)
- Worktree: `.factory-worktrees/012-pos-master-price-engine/CC_SUIT_MAESTRA`, branch `factory/012-pos-master-price-engine`

## Environment

- Docker Compose project `job012-maestra`, PostgreSQL 16.16 on host port 55443, PgBouncer (transaction pooling) on 56443.
- Schema from `npm run db:migrate` (Liquibase 4.29, 19 changesets, contexts `schema,reference-data`).
- Country profiles `CL` v1 and `MX` v1 loaded with the real loader: `npm run profile:load -- --file test/fixtures/country-profiles/<CODE>-v1.json` (role `maestra_loader`).
- API: `npm run dev` with `DB_PORT=56443` (through PgBouncer), `DB_USER=maestra_app`, `PORT=3412`,
  `DEV_TOKEN_TENANTS=A=11111111-1111-4111-8111-111111111111,B=22222222-2222-4222-8222-222222222222,M=33333333-3333-4333-8333-333333333333`.
  Tokens are read from `.local/dev-tokens/<name>.jwt` (git-ignored) and are never printed here.
- Tenants: `A` plays `T-CL-001` (country CL, stores A and B), `B` is the second CL tenant (store `bbbbbbbb-…0a`), `M` is a Mexico tenant (store MX1) for the B9.3 case.

## 13.1 Setup and baseline

Non-price rows were inserted as the bootstrap superuser (test setup only): 3 `tenant_ref` and `tenant_change_counter`
rows, 4 `store_ref` rows, one unit, product, variant, presentation and Chile or Mexico `STANDARD` tax assignment for
`BUT-S-250` (tenant A and M) and `CHE-D-KG` (tenant A, `VARIABLE`, `min_increment` 0.005). Every price row (fixture
B92) was then created through the API, see 13.3.

Row counts before any curl call, then a dump `pg_dump -Fc -f /tmp/before.dump cc_maestra` inside the container:

| Table | Before | After the curl run | After restore |
|---|---|---|---|
| `customer_segment` | 0 | 1 | 0 |
| `price_list` | 0 | 5 | 0 |
| `price_list_assignment` | 0 | 6 | 0 |
| `price_entry` | 0 | 10 | 0 |
| `price_override` | 0 | 3 | 0 |
| `presentation` | 3 | 3 | 3 |
| `store_ref` | 4 | 4 | 4 |
| `tenant_ref` | 3 | 3 | 3 |
| `country_profile` | 2 | 2 | 2 |
| `DATABASECHANGELOG` | 19 | 19 | 19 |

## Summary of results

| Check | Expected | Result |
|---|---|---|
| B92 case 1 (store B, q 1, 2026-12-05T11:00Z) | 1,701 / net 1,429 / tax 272 | 1701.0000, 1701 / 1429 / 272. PASS |
| B92 case 2 (store B, WHOLESALE, q 6, 2026-12-05T11:00Z) | unit 1431.0000, gross 8586, net 7215, tax 1371, list PL-WHOLESALE tier 6, O1 v1, STANDARD 0.190000, CL v1 | identical. PASS |
| B92 case 3 (store A, q 1, 2026-12-05T11:00Z) | 1,500 (O2 wins, no stacking) / 1,261 / 239 | 1500.0000, 1500 / 1261 / 239. PASS |
| B92 case 4 (store B, q 1, 2026-12-09T11:00Z) | 1,890 / 1,588 / 302, no override | identical. PASS |
| B92 case 5 (store B, WHOLESALE, q 3, 2026-12-09T11:00Z) | 1,690 / 5,070 / 4,261 / 809 | identical. PASS |
| Weight label `CHE-D-KG` 1.250 | line 7,488 | exact 7487.5000, gross 7488. PASS |
| Mexico B9.3 (MX profile, 42.90, PERCENT_OFF 10, q 6) | 38.61 / 231.66 / 199.71 / 31.95 | identical. PASS |
| List with currency USD in CL | 422 | 422 `CURRENCY_MISMATCH`. PASS |
| Second CL default list | 409 | 409 `DEFAULT_LIST_EXISTS`. PASS |
| Override without end | 422 | 422 `OVERRIDE_END_REQUIRED`. PASS |
| Publish default list with `CHE-D-KG` unpriced, then complete | 422 then 200 | 422 `PUBLISH_BLOCKED` (missing `CHE-D-KG`), then 200 with `publishedAt`. PASS |
| Price versions: new (v2), correction same `valid_from` (v3), tier as new key, withdrawal | 201 each | 201, versions 2 and 3 on one `entryKey`, tier 12 has its own key, withdrawal v2 `isActive:false`. PASS |
| As-of listing 2026-12-14T23:59:59Z vs 2026-12-15T00:00:00Z | 1,790 v1 then 1,860 v3 | identical. The withdrawn tier is listed as its in-force version with `isActive:false`. PASS |
| Entry history | three rows by `version_no` | v1 1790, v2 1850, v3 1860. PASS |
| Tenant lock then store assignment | 409 `TENANT_LOCK_ACTIVE` | 409. PASS (see note 1) |
| PATCH name with If-Match, frozen `taxMode`, no If-Match, revert | 200, 409, 428, 200 | 200, 409 `LIST_ATTRIBUTE_FROZEN`, 428 `PRECONDITION_REQUIRED`, 200. PASS |
| PUT, PATCH, DELETE on entries and overrides (12 calls) | 405 | 405 each. PASS |
| Retire list in use, retire unused list | 409, 200 | 409 `LIST_IN_USE`, 200 `RETIRED`. PASS |
| No token, cashier token, reader writing | 401, 403, 403 | identical. PASS |
| Tenant B reads A's list, A's entry history, quotes A's presentation | 404 | 404 each (`PRESENTATION_NOT_FOUND` for the quote). PASS |
| Malformed JSON, `campaign` field | 400 | 400 `VALIDATION_ERROR` each. PASS |
| Future-dated price before its start | 1,790 at 2026-12-14T23:59:59Z, 1,860 at 2026-12-15T00:00:00Z | identical. PASS |
| Withdrawn tier 12 at q 12 | tier 1 price 1,790 | 1790.0000, tier 1. PASS |

Notes.

1. The first lock attempt reused `PL-STD`, which already had a tenant assignment from the same date, so it was
   refused 409 `ASSIGNMENT_EXISTS` (correct behaviour), and the following store assignment was then accepted (correct,
   no lock existed). That stray assignment was retired and the check was redone with `PL-STOREB` locked at tenant:
   409 `TENANT_LOCK_ACTIVE`. The lock was retired after the check, and case 3 was re-quoted (1,500) to confirm the
   B92 precedence was intact.
2. `GET /v1/price-overrides` without `as_of` uses the current instant (2026-12-03), before O1 and O2 start, so it
   returned an empty list. With `as_of=2026-12-05T11:00:00Z` it returns O1 and O2.
3. macOS curl printed a harmless `CFPropertyListCreateFromXMLData` warning for the malformed JSON body.

## 13.8 Restore

API stopped, then `pg_restore -U postgres -d cc_maestra --clean --if-exists --single-transaction /tmp/before.dump`.
The counts match the baseline (table above). After the restore the five price tables are still owned by
`maestra_migrator` with `ENABLE` and `FORCE ROW LEVEL SECURITY`, and the triggers `price_entry_append_only` and
`price_override_append_only` exist.

## 14.1 Playwright

N/A: increment 1.4 builds no user interface (the catalogue and price UI is a later task).

## Full log (commands and responses, in execution order)

Response bodies are compacted with `jq -c` and truncated at 1,500 characters.

### 13.3 POST: fixture B92 for T-CL-001 through the API, then the rule checks
**Create segment WHOLESALE** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/customer-segments' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"code":"WHOLESALE","name":"Wholesale"}'
```
```json
{"data":{"id":"3b615cb7-ecba-47c7-a2a0-28bd5adaf080","code":"WHOLESALE","name":"Wholesale","status":"ACTIVE","retiredAt":null,"rowVersion":1,"createdAt":"2026-12-03T14:35:12.155Z","updatedAt":"2026-12-03T14:35:12.155Z"},"message":"Customer segment created successfully"}
```

**Create PL-STD (profile defaults, tenant default)** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"code":"PL-STD","name":"Standard","countryCode":"CL","isTenantDefault":true}'
```
```json
{"data":{"id":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","code":"PL-STD","name":"Standard","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":true,"validFrom":null,"validTo":null,"publishedAt":null,"status":"ACTIVE","retiredAt":null,"rowVersion":2,"createdAt":"2026-12-03T14:35:12.278Z","updatedAt":"2026-12-03T14:35:12.278Z"},"message":"Price list created successfully"}
```

**Create PL-STOREB** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"code":"PL-STOREB","name":"Store B","countryCode":"CL"}'
```
```json
{"data":{"id":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","code":"PL-STOREB","name":"Store B","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":false,"validFrom":null,"validTo":null,"publishedAt":null,"status":"ACTIVE","retiredAt":null,"rowVersion":3,"createdAt":"2026-12-03T14:35:12.359Z","updatedAt":"2026-12-03T14:35:12.359Z"},"message":"Price list created successfully"}
```

**Create PL-WHOLESALE** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"code":"PL-WHOLESALE","name":"Wholesale","countryCode":"CL"}'
```
```json
{"data":{"id":"1c154b22-b322-437c-a9d8-f6ae156651e2","code":"PL-WHOLESALE","name":"Wholesale","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":false,"validFrom":null,"validTo":null,"publishedAt":null,"status":"ACTIVE","retiredAt":null,"rowVersion":4,"createdAt":"2026-12-03T14:35:12.437Z","updatedAt":"2026-12-03T14:35:12.437Z"},"message":"Price list created successfully"}
```

**List with wrong currency (expect 422)** → HTTP 422
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"code":"PL-USD","name":"Dollar","countryCode":"CL","currencyCode":"USD"}'
```
```json
{"message":"the currency must be the currency of the country profile","code":"CURRENCY_MISMATCH","details":{"profileCurrency":"CLP"}}
```

**Second default for CL (expect 409)** → HTTP 409
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"code":"PL-STD2","name":"Std 2","countryCode":"CL","isTenantDefault":true}'
```
```json
{"message":"the country already has an active default price list","code":"DEFAULT_LIST_EXISTS"}
```

**Assign PL-STD to tenant** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-list-assignments' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","scopeType":"TENANT","priority":100,"validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"data":{"id":"118aeb2c-9b22-4c73-af27-40c3dc759cf1","priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","scopeType":"TENANT","scopeId":"11111111-1111-4111-8111-111111111111","priority":100,"isLocked":false,"validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":5,"createdAt":"2026-12-03T14:35:12.637Z"},"message":"Price list assignment created successfully"}
```

**Assign PL-STOREB to store B** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-list-assignments' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"priceListId":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","scopeType":"STORE","scopeId":"aaaaaaaa-0000-4000-8000-00000000000b","priority":100,"validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"data":{"id":"73104f15-ef78-4984-b57d-2e8e39a17083","priceListId":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","scopeType":"STORE","scopeId":"aaaaaaaa-0000-4000-8000-00000000000b","priority":100,"isLocked":false,"validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":6,"createdAt":"2026-12-03T14:35:12.705Z"},"message":"Price list assignment created successfully"}
```

**Assign PL-WHOLESALE to segment** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-list-assignments' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"priceListId":"1c154b22-b322-437c-a9d8-f6ae156651e2","scopeType":"CUSTOMER_SEGMENT","scopeId":"3b615cb7-ecba-47c7-a2a0-28bd5adaf080","priority":100,"validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"data":{"id":"2fe679cd-e98f-45a8-ba19-474584d7b3db","priceListId":"1c154b22-b322-437c-a9d8-f6ae156651e2","scopeType":"CUSTOMER_SEGMENT","scopeId":"3b615cb7-ecba-47c7-a2a0-28bd5adaf080","priority":100,"isLocked":false,"validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":7,"createdAt":"2026-12-03T14:35:12.778Z"},"message":"Price list assignment created successfully"}
```

**PL-STD BUT-S-250 1790 (first version)** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"10000000-0000-4000-8000-000000000012","unitPrice":"1790","validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"data":{"id":"bdad2971-190c-47a5-8312-3852cfacb337","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","versionNo":1,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"1.000000","unitPrice":"1790.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T14:35:12.847Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":8},"message":"Price version added successfully"}
```

**PL-STOREB BUT-S-250 1890** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/9b60e55b-0fce-4abb-89dd-205fc69f9b6c/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"10000000-0000-4000-8000-000000000012","unitPrice":"1890","validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"data":{"id":"01235642-da7d-4b42-90c3-d1405c6b5d09","entryKey":"e804de2e-3e56-4f2a-9558-7056e560bcdf","versionNo":1,"priceListId":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"1.000000","unitPrice":"1890.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T14:35:12.943Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":9},"message":"Price version added successfully"}
```

**PL-WHOLESALE BUT-S-250 1690 min 1** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/1c154b22-b322-437c-a9d8-f6ae156651e2/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"10000000-0000-4000-8000-000000000012","unitPrice":"1690","validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"data":{"id":"dc329b97-38b4-4350-93f7-83d33b3303b3","entryKey":"6d5fc850-4048-4218-b014-55b4bb9f7631","versionNo":1,"priceListId":"1c154b22-b322-437c-a9d8-f6ae156651e2","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"1.000000","unitPrice":"1690.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T14:35:13.021Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":10},"message":"Price version added successfully"}
```

**PL-WHOLESALE BUT-S-250 1590 min 6 (tier)** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/1c154b22-b322-437c-a9d8-f6ae156651e2/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"10000000-0000-4000-8000-000000000012","unitPrice":"1590","minQuantity":"6","validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"data":{"id":"9d1c17a3-4d9a-4ec3-9887-b6bbb4c4f884","entryKey":"240dd917-c31c-4d56-98d2-81c086d8774f","versionNo":1,"priceListId":"1c154b22-b322-437c-a9d8-f6ae156651e2","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"6.000000","unitPrice":"1590.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T14:35:13.093Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":11},"message":"Price version added successfully"}
```

**Override O1 tenant PERCENT_OFF 10** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-overrides' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"scopeType":"TENANT","presentationId":"10000000-0000-4000-8000-000000000012","overrideType":"PERCENT_OFF","value":"10","priority":50,"reasonCode":"WEEKEND","validFrom":"2026-12-05T00:00:00Z","validTo":"2026-12-07T00:00:00Z"}'
```
```json
{"data":{"id":"0bc77024-1f65-4a15-ac4a-c502f4ee1eb0","overrideKey":"68714b51-a2bd-4405-b41c-dab480e1de97","versionNo":1,"scopeType":"TENANT","scopeId":"11111111-1111-4111-8111-111111111111","priceListId":null,"presentationId":"10000000-0000-4000-8000-000000000012","overrideType":"PERCENT_OFF","value":"10.0000","minQuantity":"1.000000","validFrom":"2026-12-05T00:00:00.000Z","validTo":"2026-12-07T00:00:00.000Z","priority":50,"reasonCode":"WEEKEND","sourceRef":null,"isActive":true,"createdAt":"2026-12-03T14:35:13.162Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":12},"message":"Price override version added successfully"}
```

**Override O2 store A FIXED_PRICE 1500** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-overrides' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"scopeType":"STORE","scopeId":"aaaaaaaa-0000-4000-8000-00000000000a","presentationId":"10000000-0000-4000-8000-000000000012","overrideType":"FIXED_PRICE","value":"1500","priority":10,"reasonCode":"STORE_A_PROMO","validFrom":"2026-12-05T00:00:00Z","validTo":"2026-12-07T00:00:00Z"}'
```
```json
{"data":{"id":"4b98ffca-aaa4-42cb-8ebb-edcc75e22a66","overrideKey":"59c74afd-f499-4351-a437-5fcedf7dcff6","versionNo":1,"scopeType":"STORE","scopeId":"aaaaaaaa-0000-4000-8000-00000000000a","priceListId":null,"presentationId":"10000000-0000-4000-8000-000000000012","overrideType":"FIXED_PRICE","value":"1500.0000","minQuantity":"1.000000","validFrom":"2026-12-05T00:00:00.000Z","validTo":"2026-12-07T00:00:00.000Z","priority":10,"reasonCode":"STORE_A_PROMO","sourceRef":null,"isActive":true,"createdAt":"2026-12-03T14:35:13.242Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":13},"message":"Price override version added successfully"}
```

**Override without end (expect 422)** → HTTP 422
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-overrides' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"scopeType":"TENANT","presentationId":"10000000-0000-4000-8000-000000000012","overrideType":"PERCENT_OFF","value":"5","priority":60,"reasonCode":"OPEN","validFrom":"2026-12-10T00:00:00Z"}'
```
```json
{"message":"an override always ends: validTo is required","code":"OVERRIDE_END_REQUIRED"}
```

**Publish PL-STD with CHE-D-KG unpriced (expect 422)** → HTTP 422
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/publish' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)"
```
```json
{"message":"the default list lacks a price for sellable presentations","code":"PUBLISH_BLOCKED","details":{"missing":["CHE-D-KG"]}}
```

**PL-STD CHE-D-KG 5990 min 0.005** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"10000000-0000-4000-8000-000000000022","unitPrice":"5990","minQuantity":"0.005","validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"data":{"id":"51adca2b-2229-461c-ac73-bb3f690127cc","entryKey":"46e27f40-5ea4-4950-910b-cdac7ece48d1","versionNo":1,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000022","minQuantity":"0.005000","unitPrice":"5990.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T14:35:13.428Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":14},"message":"Price version added successfully"}
```

**Publish PL-STD complete (expect 200)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/publish' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)"
```
```json
{"data":{"id":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","code":"PL-STD","name":"Standard","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":true,"validFrom":null,"validTo":null,"publishedAt":"2026-12-03T14:35:13.523Z","status":"ACTIVE","retiredAt":null,"rowVersion":15,"createdAt":"2026-12-03T14:35:12.278Z","updatedAt":"2026-12-03T14:35:13.523Z"},"message":"Price list published successfully"}
```

### 13.6 Diagnostic quotes, fixture B92 cases 1 to 5 and Mexico B9.3
**Case 1: store B, q 1, 2026-12-05T11:00Z (expect 1701/1429/272)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-quotes/test' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"aaaaaaaa-0000-4000-8000-00000000000b","presentationId":"10000000-0000-4000-8000-000000000012","quantity":"1","at":"2026-12-05T11:00:00Z"}'
```
```json
{"data":{"status":"RESOLVED","quote":{"countryCode":"CL","profileVersion":1,"currencyCode":"CLP","currencyMinorDigits":0,"roundingPoint":"LINE","roundingMethod":"HALF_UP","candidateListIds":["9b60e55b-0fce-4abb-89dd-205fc69f9b6c","cf2f29f3-5949-4b18-bc61-f0d2cd5b9630"],"priceListId":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","entryRowId":"01235642-da7d-4b42-90c3-d1405c6b5d09","entryKey":"e804de2e-3e56-4f2a-9558-7056e560bcdf","entryVersionNo":1,"tierMinQuantity":"1.000000","override":{"id":"0bc77024-1f65-4a15-ac4a-c502f4ee1eb0","key":"68714b51-a2bd-4405-b41c-dab480e1de97","versionNo":1,"overrideType":"PERCENT_OFF","value":"10.0000"},"taxCategoryCode":"STANDARD","taxRate":"0.190000","taxMode":"INCLUSIVE","masterVersion":"diagnostic","quantity":"1","basePrice":"1890.0000","unitPrice":"1701.0000","lineAmount":"1701.0000","exactGross":"1701.0000","exactNet":"1429.4117647059","exactTax":"271.5882352941","rounded":{"gross":"1701","net":"1429","tax":"272"}}},"message":"Price quote calculated successfully"}
```

**Case 2: store B, WHOLESALE, q 6, 2026-12-05T11:00Z (expect 1431.0000/8586/7215/1371)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-quotes/test' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"aaaaaaaa-0000-4000-8000-00000000000b","customerSegmentId":"3b615cb7-ecba-47c7-a2a0-28bd5adaf080","presentationId":"10000000-0000-4000-8000-000000000012","quantity":"6","at":"2026-12-05T11:00:00Z"}'
```
```json
{"data":{"status":"RESOLVED","quote":{"countryCode":"CL","profileVersion":1,"currencyCode":"CLP","currencyMinorDigits":0,"roundingPoint":"LINE","roundingMethod":"HALF_UP","candidateListIds":["1c154b22-b322-437c-a9d8-f6ae156651e2","9b60e55b-0fce-4abb-89dd-205fc69f9b6c","cf2f29f3-5949-4b18-bc61-f0d2cd5b9630"],"priceListId":"1c154b22-b322-437c-a9d8-f6ae156651e2","entryRowId":"9d1c17a3-4d9a-4ec3-9887-b6bbb4c4f884","entryKey":"240dd917-c31c-4d56-98d2-81c086d8774f","entryVersionNo":1,"tierMinQuantity":"6.000000","override":{"id":"0bc77024-1f65-4a15-ac4a-c502f4ee1eb0","key":"68714b51-a2bd-4405-b41c-dab480e1de97","versionNo":1,"overrideType":"PERCENT_OFF","value":"10.0000"},"taxCategoryCode":"STANDARD","taxRate":"0.190000","taxMode":"INCLUSIVE","masterVersion":"diagnostic","quantity":"6","basePrice":"1590.0000","unitPrice":"1431.0000","lineAmount":"8586.0000","exactGross":"8586.0000","exactNet":"7215.1260504202","exactTax":"1370.8739495798","rounded":{"gross":"8586","net":"7215","tax":"1371"}}},"message":"Price quote calculated successfully"}
```

**Case 3: store A, q 1, 2026-12-05T11:00Z (expect 1500/1261/239)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-quotes/test' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"aaaaaaaa-0000-4000-8000-00000000000a","presentationId":"10000000-0000-4000-8000-000000000012","quantity":"1","at":"2026-12-05T11:00:00Z"}'
```
```json
{"data":{"status":"RESOLVED","quote":{"countryCode":"CL","profileVersion":1,"currencyCode":"CLP","currencyMinorDigits":0,"roundingPoint":"LINE","roundingMethod":"HALF_UP","candidateListIds":["cf2f29f3-5949-4b18-bc61-f0d2cd5b9630"],"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","entryRowId":"bdad2971-190c-47a5-8312-3852cfacb337","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","entryVersionNo":1,"tierMinQuantity":"1.000000","override":{"id":"4b98ffca-aaa4-42cb-8ebb-edcc75e22a66","key":"59c74afd-f499-4351-a437-5fcedf7dcff6","versionNo":1,"overrideType":"FIXED_PRICE","value":"1500.0000"},"taxCategoryCode":"STANDARD","taxRate":"0.190000","taxMode":"INCLUSIVE","masterVersion":"diagnostic","quantity":"1","basePrice":"1790.0000","unitPrice":"1500.0000","lineAmount":"1500.0000","exactGross":"1500.0000","exactNet":"1260.5042016807","exactTax":"239.4957983193","rounded":{"gross":"1500","net":"1261","tax":"239"}}},"message":"Price quote calculated successfully"}
```

**Case 4: store B, q 1, 2026-12-09T11:00Z (expect 1890/1588/302)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-quotes/test' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"aaaaaaaa-0000-4000-8000-00000000000b","presentationId":"10000000-0000-4000-8000-000000000012","quantity":"1","at":"2026-12-09T11:00:00Z"}'
```
```json
{"data":{"status":"RESOLVED","quote":{"countryCode":"CL","profileVersion":1,"currencyCode":"CLP","currencyMinorDigits":0,"roundingPoint":"LINE","roundingMethod":"HALF_UP","candidateListIds":["9b60e55b-0fce-4abb-89dd-205fc69f9b6c","cf2f29f3-5949-4b18-bc61-f0d2cd5b9630"],"priceListId":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","entryRowId":"01235642-da7d-4b42-90c3-d1405c6b5d09","entryKey":"e804de2e-3e56-4f2a-9558-7056e560bcdf","entryVersionNo":1,"tierMinQuantity":"1.000000","override":null,"taxCategoryCode":"STANDARD","taxRate":"0.190000","taxMode":"INCLUSIVE","masterVersion":"diagnostic","quantity":"1","basePrice":"1890.0000","unitPrice":"1890.0000","lineAmount":"1890.0000","exactGross":"1890.0000","exactNet":"1588.2352941176","exactTax":"301.7647058824","rounded":{"gross":"1890","net":"1588","tax":"302"}}},"message":"Price quote calculated successfully"}
```

**Case 5: store B, WHOLESALE, q 3, 2026-12-09T11:00Z (expect 1690/5070/4261/809)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-quotes/test' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"aaaaaaaa-0000-4000-8000-00000000000b","customerSegmentId":"3b615cb7-ecba-47c7-a2a0-28bd5adaf080","presentationId":"10000000-0000-4000-8000-000000000012","quantity":"3","at":"2026-12-09T11:00:00Z"}'
```
```json
{"data":{"status":"RESOLVED","quote":{"countryCode":"CL","profileVersion":1,"currencyCode":"CLP","currencyMinorDigits":0,"roundingPoint":"LINE","roundingMethod":"HALF_UP","candidateListIds":["1c154b22-b322-437c-a9d8-f6ae156651e2","9b60e55b-0fce-4abb-89dd-205fc69f9b6c","cf2f29f3-5949-4b18-bc61-f0d2cd5b9630"],"priceListId":"1c154b22-b322-437c-a9d8-f6ae156651e2","entryRowId":"dc329b97-38b4-4350-93f7-83d33b3303b3","entryKey":"6d5fc850-4048-4218-b014-55b4bb9f7631","entryVersionNo":1,"tierMinQuantity":"1.000000","override":null,"taxCategoryCode":"STANDARD","taxRate":"0.190000","taxMode":"INCLUSIVE","masterVersion":"diagnostic","quantity":"3","basePrice":"1690.0000","unitPrice":"1690.0000","lineAmount":"5070.0000","exactGross":"5070.0000","exactNet":"4260.5042016807","exactTax":"809.4957983193","rounded":{"gross":"5070","net":"4261","tax":"809"}}},"message":"Price quote calculated successfully"}
```

**Weight label CHE-D-KG 1.250 store A (expect line 7488)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-quotes/test' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"aaaaaaaa-0000-4000-8000-00000000000a","presentationId":"10000000-0000-4000-8000-000000000022","quantity":"1.250","at":"2026-12-09T11:00:00Z"}'
```
```json
{"data":{"status":"RESOLVED","quote":{"countryCode":"CL","profileVersion":1,"currencyCode":"CLP","currencyMinorDigits":0,"roundingPoint":"LINE","roundingMethod":"HALF_UP","candidateListIds":["cf2f29f3-5949-4b18-bc61-f0d2cd5b9630"],"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","entryRowId":"51adca2b-2229-461c-ac73-bb3f690127cc","entryKey":"46e27f40-5ea4-4950-910b-cdac7ece48d1","entryVersionNo":1,"tierMinQuantity":"0.005000","override":null,"taxCategoryCode":"STANDARD","taxRate":"0.190000","taxMode":"INCLUSIVE","masterVersion":"diagnostic","quantity":"1.25","basePrice":"5990.0000","unitPrice":"5990.0000","lineAmount":"7487.5000","exactGross":"7487.5000","exactNet":"6292.0168067227","exactTax":"1195.4831932773","rounded":{"gross":"7488","net":"6292","tax":"1196"}}},"message":"Price quote calculated successfully"}
```

**MX: create list PL-MX (profile defaults MXN, INCLUSIVE)** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists' -H "Authorization: Bearer $(cat .local/dev-tokens/M-price.jwt)" -H 'Content-Type: application/json' -d '{"code":"PL-MX","name":"Mexico","countryCode":"MX","isTenantDefault":true}'
```
```json
{"data":{"id":"a7e5ccc7-3282-4c34-810d-9a804fa099c8","code":"PL-MX","name":"Mexico","countryCode":"MX","currencyCode":"MXN","taxMode":"INCLUSIVE","isTenantDefault":true,"validFrom":null,"validTo":null,"publishedAt":null,"status":"ACTIVE","retiredAt":null,"rowVersion":1,"createdAt":"2026-12-03T14:35:37.422Z","updatedAt":"2026-12-03T14:35:37.422Z"},"message":"Price list created successfully"}
```

**MX: assign to tenant** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-list-assignments' -H "Authorization: Bearer $(cat .local/dev-tokens/M-price.jwt)" -H 'Content-Type: application/json' -d '{"priceListId":"a7e5ccc7-3282-4c34-810d-9a804fa099c8","scopeType":"TENANT","priority":100,"validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"data":{"id":"3fd7da77-088b-4dcc-b4f7-4433845ea8cb","priceListId":"a7e5ccc7-3282-4c34-810d-9a804fa099c8","scopeType":"TENANT","scopeId":"33333333-3333-4333-8333-333333333333","priority":100,"isLocked":false,"validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":2,"createdAt":"2026-12-03T14:35:37.497Z"},"message":"Price list assignment created successfully"}
```

**MX: BUT-S-250 42.90** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/a7e5ccc7-3282-4c34-810d-9a804fa099c8/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/M-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"30000000-0000-4000-8000-000000000012","unitPrice":"42.90","validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"data":{"id":"b93119be-5a8f-4bfe-8503-11d0699ae14a","entryKey":"08ed229a-f8f6-45df-bfd6-b61422810058","versionNo":1,"priceListId":"a7e5ccc7-3282-4c34-810d-9a804fa099c8","presentationId":"30000000-0000-4000-8000-000000000012","minQuantity":"1.000000","unitPrice":"42.9000","currencyCode":"MXN","taxMode":"INCLUSIVE","validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T14:35:37.576Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":3},"message":"Price version added successfully"}
```

**MX: tenant override PERCENT_OFF 10** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-overrides' -H "Authorization: Bearer $(cat .local/dev-tokens/M-price.jwt)" -H 'Content-Type: application/json' -d '{"scopeType":"TENANT","presentationId":"30000000-0000-4000-8000-000000000012","overrideType":"PERCENT_OFF","value":"10","priority":50,"reasonCode":"PROMO","validFrom":"2026-12-05T00:00:00Z","validTo":"2026-12-07T00:00:00Z"}'
```
```json
{"data":{"id":"5af1daaa-d48f-4a19-be0e-cdd375c5e8fa","overrideKey":"48704c7f-2d23-4dba-b860-a1ae9d9aae4b","versionNo":1,"scopeType":"TENANT","scopeId":"33333333-3333-4333-8333-333333333333","priceListId":null,"presentationId":"30000000-0000-4000-8000-000000000012","overrideType":"PERCENT_OFF","value":"10.0000","minQuantity":"1.000000","validFrom":"2026-12-05T00:00:00.000Z","validTo":"2026-12-07T00:00:00.000Z","priority":50,"reasonCode":"PROMO","sourceRef":null,"isActive":true,"createdAt":"2026-12-03T14:35:37.702Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":4},"message":"Price override version added successfully"}
```

**MX B9.3: q 6 (expect 38.61/231.66/199.71/31.95)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-quotes/test' -H "Authorization: Bearer $(cat .local/dev-tokens/M-price-read.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"cccccccc-0000-4000-8000-00000000000a","presentationId":"30000000-0000-4000-8000-000000000012","quantity":"6","at":"2026-12-05T11:00:00Z"}'
```
```json
{"data":{"status":"RESOLVED","quote":{"countryCode":"MX","profileVersion":1,"currencyCode":"MXN","currencyMinorDigits":2,"roundingPoint":"LINE","roundingMethod":"HALF_UP","candidateListIds":["a7e5ccc7-3282-4c34-810d-9a804fa099c8"],"priceListId":"a7e5ccc7-3282-4c34-810d-9a804fa099c8","entryRowId":"b93119be-5a8f-4bfe-8503-11d0699ae14a","entryKey":"08ed229a-f8f6-45df-bfd6-b61422810058","entryVersionNo":1,"tierMinQuantity":"1.000000","override":{"id":"5af1daaa-d48f-4a19-be0e-cdd375c5e8fa","key":"48704c7f-2d23-4dba-b860-a1ae9d9aae4b","versionNo":1,"overrideType":"PERCENT_OFF","value":"10.0000"},"taxCategoryCode":"STANDARD","taxRate":"0.160000","taxMode":"INCLUSIVE","masterVersion":"diagnostic","quantity":"6","basePrice":"42.9000","unitPrice":"38.6100","lineAmount":"231.6600","exactGross":"231.6600","exactNet":"199.7068965517","exactTax":"31.9531034483","rounded":{"gross":"231.66","net":"199.71","tax":"31.95"}}},"message":"Price quote calculated successfully"}
```

### 13.3 POST (continued): price versions on PL-STD (new version, correction, withdrawal on a tier), tenant lock
**New version: PL-STD BUT-S-250 1850 from 2026-12-15 (future-dated)** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"10000000-0000-4000-8000-000000000012","unitPrice":"1850","validFrom":"2026-12-15T00:00:00Z"}'
```
```json
{"data":{"id":"fa0a66ba-621e-40f0-a5f4-b3857ceef34f","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","versionNo":2,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"1.000000","unitPrice":"1850.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-12-15T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T14:35:57.632Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":16},"message":"Price version added successfully"}
```

**Correction: same valid_from 2026-12-15, 1860** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"10000000-0000-4000-8000-000000000012","unitPrice":"1860","validFrom":"2026-12-15T00:00:00Z","reasonCode":"TYPO"}'
```
```json
{"data":{"id":"e73930a7-d265-4541-896b-916e0d70a029","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","versionNo":3,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"1.000000","unitPrice":"1860.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-12-15T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":"TYPO","sourceRef":null,"createdAt":"2026-12-03T14:35:57.711Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":17},"message":"Price version added successfully"}
```

**Tier 12 on PL-STD (separate entry key)** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"10000000-0000-4000-8000-000000000012","unitPrice":"1700","minQuantity":"12","validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"data":{"id":"3f74f8fc-eb1b-41dd-bff0-821ee95575ba","entryKey":"09c324d8-5678-47c2-90f0-c0a1224ec8f7","versionNo":1,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"12.000000","unitPrice":"1700.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T14:35:57.796Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":18},"message":"Price version added successfully"}
```

**Withdrawal of the tier 12 entry from 2026-11-20** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"10000000-0000-4000-8000-000000000012","unitPrice":"1700","minQuantity":"12","validFrom":"2026-11-20T00:00:00Z","isActive":false,"reasonCode":"WITHDRAWN"}'
```
```json
{"data":{"id":"3b5a5377-5257-4f04-ab74-ce67a0fdb6b6","entryKey":"09c324d8-5678-47c2-90f0-c0a1224ec8f7","versionNo":2,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"12.000000","unitPrice":"1700.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-20T00:00:00.000Z","validTo":null,"isActive":false,"reasonCode":"WITHDRAWN","sourceRef":null,"createdAt":"2026-12-03T14:35:57.893Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":19},"message":"Price version added successfully"}
```

**Tenant lock: PL-STD locked at tenant** → HTTP 409
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-list-assignments' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","scopeType":"TENANT","priority":10,"isLocked":true,"validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"message":"the list is already assigned to this scope from this date","code":"ASSIGNMENT_EXISTS"}
```

**Store assignment while locked (expect 409 TENANT_LOCK_ACTIVE)** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-list-assignments' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"priceListId":"1c154b22-b322-437c-a9d8-f6ae156651e2","scopeType":"STORE","scopeId":"aaaaaaaa-0000-4000-8000-00000000000a","priority":100}'
```
```json
{"data":{"id":"10b6b18c-d45c-4c5c-93b6-304bfcbb2675","priceListId":"1c154b22-b322-437c-a9d8-f6ae156651e2","scopeType":"STORE","scopeId":"aaaaaaaa-0000-4000-8000-00000000000a","priority":100,"isLocked":false,"validFrom":"2026-12-03T14:35:58.053Z","validTo":null,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":20,"createdAt":"2026-12-03T14:35:58.053Z"},"message":"Price list assignment created successfully"}
```

**Retire the lock again (restores B92 precedence)** → HTTP 404
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-list-assignments/null/retire' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"reason":"curl check cleanup"}'
```
```json
{"message":"The resource was not found","code":"NOT_FOUND"}
```

### 13.2 GET
**List price lists** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-lists' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":[{"id":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","code":"PL-STD","name":"Standard","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":true,"validFrom":null,"validTo":null,"publishedAt":"2026-12-03T14:35:13.523Z","status":"ACTIVE","retiredAt":null,"rowVersion":15,"createdAt":"2026-12-03T14:35:12.278Z","updatedAt":"2026-12-03T14:35:13.523Z"},{"id":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","code":"PL-STOREB","name":"Store B","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":false,"validFrom":null,"validTo":null,"publishedAt":null,"status":"ACTIVE","retiredAt":null,"rowVersion":3,"createdAt":"2026-12-03T14:35:12.359Z","updatedAt":"2026-12-03T14:35:12.359Z"},{"id":"1c154b22-b322-437c-a9d8-f6ae156651e2","code":"PL-WHOLESALE","name":"Wholesale","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":false,"validFrom":null,"validTo":null,"publishedAt":null,"status":"ACTIVE","retiredAt":null,"rowVersion":4,"createdAt":"2026-12-03T14:35:12.437Z","updatedAt":"2026-12-03T14:35:12.437Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Price lists retrieved successfully"}
```

**Get PL-STD** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":{"id":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","code":"PL-STD","name":"Standard","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":true,"validFrom":null,"validTo":null,"publishedAt":"2026-12-03T14:35:13.523Z","status":"ACTIVE","retiredAt":null,"rowVersion":15,"createdAt":"2026-12-03T14:35:12.278Z","updatedAt":"2026-12-03T14:35:13.523Z"},"message":"Price list retrieved successfully"}
```

**Assignments of store B** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-list-assignments?scopeType=STORE&scopeId=aaaaaaaa-0000-4000-8000-00000000000b' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":[{"id":"73104f15-ef78-4984-b57d-2e8e39a17083","priceListId":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","scopeType":"STORE","scopeId":"aaaaaaaa-0000-4000-8000-00000000000b","priority":100,"isLocked":false,"validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":6,"createdAt":"2026-12-03T14:35:12.705Z"}],"message":"Price list assignments retrieved successfully"}
```

**Assignments at tenant scope** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-list-assignments?scopeType=TENANT' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":[{"id":"118aeb2c-9b22-4c73-af27-40c3dc759cf1","priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","scopeType":"TENANT","scopeId":"11111111-1111-4111-8111-111111111111","priority":100,"isLocked":false,"validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":5,"createdAt":"2026-12-03T14:35:12.637Z"}],"message":"Price list assignments retrieved successfully"}
```

**Segments** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/customer-segments' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":[{"id":"3b615cb7-ecba-47c7-a2a0-28bd5adaf080","code":"WHOLESALE","name":"Wholesale","status":"ACTIVE","retiredAt":null,"rowVersion":1,"createdAt":"2026-12-03T14:35:12.155Z","updatedAt":"2026-12-03T14:35:12.155Z"}],"pagination":{"limit":50,"nextCursor":null},"message":"Customer segments retrieved successfully"}
```

**Entries of PL-STD as of 2026-12-14T23:59:59Z** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/entries?presentation_id=10000000-0000-4000-8000-000000000012&as_of=2026-12-14T23:59:59Z' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":[{"id":"bdad2971-190c-47a5-8312-3852cfacb337","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","versionNo":1,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"1.000000","unitPrice":"1790.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T14:35:12.847Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":8},{"id":"3b5a5377-5257-4f04-ab74-ce67a0fdb6b6","entryKey":"09c324d8-5678-47c2-90f0-c0a1224ec8f7","versionNo":2,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"12.000000","unitPrice":"1700.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-20T00:00:00.000Z","validTo":null,"isActive":false,"reasonCode":"WITHDRAWN","sourceRef":null,"createdAt":"2026-12-03T14:35:57.893Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":19}],"message":"Price entries retrieved successfully"}
```

**Entries of PL-STD as of 2026-12-15T00:00:00Z** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/entries?presentation_id=10000000-0000-4000-8000-000000000012&as_of=2026-12-15T00:00:00Z' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":[{"id":"e73930a7-d265-4541-896b-916e0d70a029","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","versionNo":3,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"1.000000","unitPrice":"1860.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-12-15T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":"TYPO","sourceRef":null,"createdAt":"2026-12-03T14:35:57.711Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":17},{"id":"3b5a5377-5257-4f04-ab74-ce67a0fdb6b6","entryKey":"09c324d8-5678-47c2-90f0-c0a1224ec8f7","versionNo":2,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"12.000000","unitPrice":"1700.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-20T00:00:00.000Z","validTo":null,"isActive":false,"reasonCode":"WITHDRAWN","sourceRef":null,"createdAt":"2026-12-03T14:35:57.893Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":19}],"message":"Price entries retrieved successfully"}
```

**Entry history** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-entries/67d29e4f-4026-4017-bc51-9b9ce18b1dda/versions' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":[{"id":"bdad2971-190c-47a5-8312-3852cfacb337","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","versionNo":1,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"1.000000","unitPrice":"1790.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T14:35:12.847Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":8},{"id":"fa0a66ba-621e-40f0-a5f4-b3857ceef34f","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","versionNo":2,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"1.000000","unitPrice":"1850.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-12-15T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":null,"sourceRef":null,"createdAt":"2026-12-03T14:35:57.632Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":16},{"id":"e73930a7-d265-4541-896b-916e0d70a029","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","versionNo":3,"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","presentationId":"10000000-0000-4000-8000-000000000012","minQuantity":"1.000000","unitPrice":"1860.0000","currencyCode":"CLP","taxMode":"INCLUSIVE","validFrom":"2026-12-15T00:00:00.000Z","validTo":null,"isActive":true,"reasonCode":"TYPO","sourceRef":null,"createdAt":"2026-12-03T14:35:5
```

**Overrides** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-overrides' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":[],"message":"Price overrides retrieved successfully"}
```

**Override O1 versions** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-overrides/68714b51-a2bd-4405-b41c-dab480e1de97/versions' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":[{"id":"0bc77024-1f65-4a15-ac4a-c502f4ee1eb0","overrideKey":"68714b51-a2bd-4405-b41c-dab480e1de97","versionNo":1,"scopeType":"TENANT","scopeId":"11111111-1111-4111-8111-111111111111","priceListId":null,"presentationId":"10000000-0000-4000-8000-000000000012","overrideType":"PERCENT_OFF","value":"10.0000","minQuantity":"1.000000","validFrom":"2026-12-05T00:00:00.000Z","validTo":"2026-12-07T00:00:00.000Z","priority":50,"reasonCode":"WEEKEND","sourceRef":null,"isActive":true,"createdAt":"2026-12-03T14:35:13.162Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":12}],"message":"Price override history retrieved successfully"}
```

### 13.3 (redo of the tenant lock): the first lock attempt reused PL-STD, which is already assigned at tenant scope (409 ASSIGNMENT_EXISTS), so the store assignment above was accepted. It is retired here and the lock is redone with PL-STOREB
**Store A assignments** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-list-assignments?scopeType=STORE&scopeId=aaaaaaaa-0000-4000-8000-00000000000a' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":[{"id":"10b6b18c-d45c-4c5c-93b6-304bfcbb2675","priceListId":"1c154b22-b322-437c-a9d8-f6ae156651e2","scopeType":"STORE","scopeId":"aaaaaaaa-0000-4000-8000-00000000000a","priority":100,"isLocked":false,"validFrom":"2026-12-03T14:35:58.053Z","validTo":null,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":20,"createdAt":"2026-12-03T14:35:58.053Z"}],"message":"Price list assignments retrieved successfully"}
```

**Retire the stray store A assignment** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-list-assignments/10b6b18c-d45c-4c5c-93b6-304bfcbb2675/retire' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"reason":"curl check: created while the lock attempt failed"}'
```
```json
{"data":{"id":"10b6b18c-d45c-4c5c-93b6-304bfcbb2675","priceListId":"1c154b22-b322-437c-a9d8-f6ae156651e2","scopeType":"STORE","scopeId":"aaaaaaaa-0000-4000-8000-00000000000a","priority":100,"isLocked":false,"validFrom":"2026-12-03T14:35:58.053Z","validTo":null,"status":"RETIRED","retiredAt":"2026-12-03T14:36:29.945Z","retireReason":"curl check: created while the lock attempt failed","rowVersion":21,"createdAt":"2026-12-03T14:35:58.053Z"},"message":"Price list assignment retired successfully"}
```

**Tenant lock: PL-STOREB locked at tenant** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-list-assignments' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"priceListId":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","scopeType":"TENANT","priority":10,"isLocked":true,"validFrom":"2026-11-01T00:00:00Z"}'
```
```json
{"data":{"id":"71578ad6-2862-4461-b12d-6823e5e4c57c","priceListId":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","scopeType":"TENANT","scopeId":"11111111-1111-4111-8111-111111111111","priority":10,"isLocked":true,"validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"status":"ACTIVE","retiredAt":null,"retireReason":null,"rowVersion":22,"createdAt":"2026-12-03T14:36:30.005Z"},"message":"Price list assignment created successfully"}
```

**Store assignment while locked (expect 409 TENANT_LOCK_ACTIVE)** → HTTP 409
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-list-assignments' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"priceListId":"1c154b22-b322-437c-a9d8-f6ae156651e2","scopeType":"STORE","scopeId":"aaaaaaaa-0000-4000-8000-00000000000a","priority":100}'
```
```json
{"message":"a locked tenant assignment is in force: lower scopes are refused","code":"TENANT_LOCK_ACTIVE"}
```

**Retire the lock (restores B92 precedence)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-list-assignments/71578ad6-2862-4461-b12d-6823e5e4c57c/retire' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"reason":"curl check cleanup"}'
```
```json
{"data":{"id":"71578ad6-2862-4461-b12d-6823e5e4c57c","priceListId":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","scopeType":"TENANT","scopeId":"11111111-1111-4111-8111-111111111111","priority":10,"isLocked":true,"validFrom":"2026-11-01T00:00:00.000Z","validTo":null,"status":"RETIRED","retiredAt":"2026-12-03T14:36:30.144Z","retireReason":"curl check cleanup","rowVersion":23,"createdAt":"2026-12-03T14:36:30.005Z"},"message":"Price list assignment retired successfully"}
```

**Overrides as of 2026-12-05T11:00:00Z** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-overrides?presentation_id=10000000-0000-4000-8000-000000000012&as_of=2026-12-05T11:00:00Z' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":[{"id":"0bc77024-1f65-4a15-ac4a-c502f4ee1eb0","overrideKey":"68714b51-a2bd-4405-b41c-dab480e1de97","versionNo":1,"scopeType":"TENANT","scopeId":"11111111-1111-4111-8111-111111111111","priceListId":null,"presentationId":"10000000-0000-4000-8000-000000000012","overrideType":"PERCENT_OFF","value":"10.0000","minQuantity":"1.000000","validFrom":"2026-12-05T00:00:00.000Z","validTo":"2026-12-07T00:00:00.000Z","priority":50,"reasonCode":"WEEKEND","sourceRef":null,"isActive":true,"createdAt":"2026-12-03T14:35:13.162Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":12},{"id":"4b98ffca-aaa4-42cb-8ebb-edcc75e22a66","overrideKey":"59c74afd-f499-4351-a437-5fcedf7dcff6","versionNo":1,"scopeType":"STORE","scopeId":"aaaaaaaa-0000-4000-8000-00000000000a","priceListId":null,"presentationId":"10000000-0000-4000-8000-000000000012","overrideType":"FIXED_PRICE","value":"1500.0000","minQuantity":"1.000000","validFrom":"2026-12-05T00:00:00.000Z","validTo":"2026-12-07T00:00:00.000Z","priority":10,"reasonCode":"STORE_A_PROMO","sourceRef":null,"isActive":true,"createdAt":"2026-12-03T14:35:13.242Z","createdBy":"11111111-1111-4111-8111-111111111111","rowVersion":13}],"message":"Price overrides retrieved successfully"}
```

### 13.4 PATCH
**Get PL-STOREB rowVersion** → HTTP 200
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-lists/9b60e55b-0fce-4abb-89dd-205fc69f9b6c' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)"
```
```json
{"data":{"id":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","code":"PL-STOREB","name":"Store B","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":false,"validFrom":null,"validTo":null,"publishedAt":null,"status":"ACTIVE","retiredAt":null,"rowVersion":3,"createdAt":"2026-12-03T14:35:12.359Z","updatedAt":"2026-12-03T14:35:12.359Z"},"message":"Price list retrieved successfully"}
```

**PATCH name** → HTTP 200
```bash
curl -s -X PATCH 'http://127.0.0.1:3412/v1/price-lists/9b60e55b-0fce-4abb-89dd-205fc69f9b6c' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"name":"Store B renamed"}' -H 'If-Match: 3'
```
```json
{"data":{"id":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","code":"PL-STOREB","name":"Store B renamed","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":false,"validFrom":null,"validTo":null,"publishedAt":null,"status":"ACTIVE","retiredAt":null,"rowVersion":24,"createdAt":"2026-12-03T14:35:12.359Z","updatedAt":"2026-12-03T14:36:30.343Z"},"message":"Price list updated successfully"}
```

**PATCH frozen taxMode (expect 409)** → HTTP 409
```bash
curl -s -X PATCH 'http://127.0.0.1:3412/v1/price-lists/9b60e55b-0fce-4abb-89dd-205fc69f9b6c' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"taxMode":"EXCLUSIVE"}' -H 'If-Match: 24'
```
```json
{"message":"country, currency and tax mode cannot change once the list has an entry","code":"LIST_ATTRIBUTE_FROZEN"}
```

**PATCH without If-Match** → HTTP 428
```bash
curl -s -X PATCH 'http://127.0.0.1:3412/v1/price-lists/9b60e55b-0fce-4abb-89dd-205fc69f9b6c' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"name":"x"}'
```
```json
{"message":"The If-Match header with the rowVersion is required","code":"PRECONDITION_REQUIRED"}
```

**Revert name** → HTTP 200
```bash
curl -s -X PATCH 'http://127.0.0.1:3412/v1/price-lists/9b60e55b-0fce-4abb-89dd-205fc69f9b6c' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"name":"Store B"}' -H 'If-Match: 24'
```
```json
{"data":{"id":"9b60e55b-0fce-4abb-89dd-205fc69f9b6c","code":"PL-STOREB","name":"Store B","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":false,"validFrom":null,"validTo":null,"publishedAt":null,"status":"ACTIVE","retiredAt":null,"rowVersion":25,"createdAt":"2026-12-03T14:35:12.359Z","updatedAt":"2026-12-03T14:36:30.539Z"},"message":"Price list updated successfully"}
```

### 13.5 Append-only and retire
**PUT entry versions (expect 405)** → HTTP 405
```bash
curl -s -X PUT 'http://127.0.0.1:3412/v1/price-entries/67d29e4f-4026-4017-bc51-9b9ce18b1dda/versions' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{}'
```
```json
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

**PUT entries of list (expect 405)** → HTTP 405
```bash
curl -s -X PUT 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{}'
```
```json
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

**PUT override versions (expect 405)** → HTTP 405
```bash
curl -s -X PUT 'http://127.0.0.1:3412/v1/price-overrides/68714b51-a2bd-4405-b41c-dab480e1de97/versions' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{}'
```
```json
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

**PUT overrides (expect 405)** → HTTP 405
```bash
curl -s -X PUT 'http://127.0.0.1:3412/v1/price-overrides' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{}'
```
```json
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

**PATCH entry versions (expect 405)** → HTTP 405
```bash
curl -s -X PATCH 'http://127.0.0.1:3412/v1/price-entries/67d29e4f-4026-4017-bc51-9b9ce18b1dda/versions' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{}'
```
```json
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

**PATCH entries of list (expect 405)** → HTTP 405
```bash
curl -s -X PATCH 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{}'
```
```json
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

**PATCH override versions (expect 405)** → HTTP 405
```bash
curl -s -X PATCH 'http://127.0.0.1:3412/v1/price-overrides/68714b51-a2bd-4405-b41c-dab480e1de97/versions' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{}'
```
```json
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

**PATCH overrides (expect 405)** → HTTP 405
```bash
curl -s -X PATCH 'http://127.0.0.1:3412/v1/price-overrides' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{}'
```
```json
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

**DELETE entry versions (expect 405)** → HTTP 405
```bash
curl -s -X DELETE 'http://127.0.0.1:3412/v1/price-entries/67d29e4f-4026-4017-bc51-9b9ce18b1dda/versions' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{}'
```
```json
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

**DELETE entries of list (expect 405)** → HTTP 405
```bash
curl -s -X DELETE 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{}'
```
```json
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

**DELETE override versions (expect 405)** → HTTP 405
```bash
curl -s -X DELETE 'http://127.0.0.1:3412/v1/price-overrides/68714b51-a2bd-4405-b41c-dab480e1de97/versions' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{}'
```
```json
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

**DELETE overrides (expect 405)** → HTTP 405
```bash
curl -s -X DELETE 'http://127.0.0.1:3412/v1/price-overrides' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{}'
```
```json
{"message":"The method is not allowed on this path","code":"METHOD_NOT_ALLOWED"}
```

**Retire PL-STD in use (expect 409)** → HTTP 409
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/retire' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)"
```
```json
{"message":"the price list has active assignments","code":"LIST_IN_USE","details":{"assignmentIds":["118aeb2c-9b22-4c73-af27-40c3dc759cf1"]}}
```

**Create unused list PL-SPARE** → HTTP 201
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"code":"PL-SPARE","name":"Spare","countryCode":"CL"}'
```
```json
{"data":{"id":"51985de3-bae6-4d1d-aa3a-3479adf67d90","code":"PL-SPARE","name":"Spare","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":false,"validFrom":null,"validTo":null,"publishedAt":null,"status":"ACTIVE","retiredAt":null,"rowVersion":26,"createdAt":"2026-12-03T14:36:31.273Z","updatedAt":"2026-12-03T14:36:31.273Z"},"message":"Price list created successfully"}
```

**Retire unused PL-SPARE (expect 200)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/51985de3-bae6-4d1d-aa3a-3479adf67d90/retire' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)"
```
```json
{"data":{"id":"51985de3-bae6-4d1d-aa3a-3479adf67d90","code":"PL-SPARE","name":"Spare","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDefault":false,"validFrom":null,"validTo":null,"publishedAt":null,"status":"RETIRED","retiredAt":"2026-12-03T14:36:31.343Z","rowVersion":27,"createdAt":"2026-12-03T14:36:31.273Z","updatedAt":"2026-12-03T14:36:31.343Z"},"message":"Price list retired successfully"}
```

### 13.7 Error cases
**No token (expect 401)** → HTTP 401
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-lists'
```
```json
{"message":"A valid bearer token is required","code":"UNAUTHORIZED"}
```

**Cashier token (expect 403)** → HTTP 403
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-lists' -H "Authorization: Bearer $(cat .local/dev-tokens/A-no-scope.jwt)"
```
```json
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}
```

**Reader writes (expect 403)** → HTTP 403
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/customer-segments' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)" -H 'Content-Type: application/json' -d '{"code":"RO","name":"RO"}'
```
```json
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"}
```

**Tenant B reads tenant A list (expect 404)** → HTTP 404
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630' -H "Authorization: Bearer $(cat .local/dev-tokens/B-price-read.jwt)"
```
```json
{"message":"The price list was not found","code":"PRICE_LIST_NOT_FOUND"}
```

**Tenant B entry history of tenant A (expect 404)** → HTTP 404
```bash
curl -s -X GET 'http://127.0.0.1:3412/v1/price-entries/67d29e4f-4026-4017-bc51-9b9ce18b1dda/versions' -H "Authorization: Bearer $(cat .local/dev-tokens/B-price-read.jwt)"
```
```json
{"message":"The price entry was not found","code":"NOT_FOUND"}
```

**Tenant B quotes tenant A presentation (expect 404)** → HTTP 404
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-quotes/test' -H "Authorization: Bearer $(cat .local/dev-tokens/B-price-read.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"bbbbbbbb-0000-4000-8000-00000000000a","presentationId":"10000000-0000-4000-8000-000000000012","quantity":"1"}'
```
```json
{"message":"The presentation was not found","code":"PRESENTATION_NOT_FOUND"}
```

**Malformed JSON (expect 400)** → HTTP 400
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/customer-segments' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{nope'
```
```json
{"message":"The body is not valid JSON","code":"VALIDATION_ERROR"}
```

**Campaign field (expect 400)** → HTTP 400
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-lists/cf2f29f3-5949-4b18-bc61-f0d2cd5b9630/entries' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price.jwt)" -H 'Content-Type: application/json' -d '{"presentationId":"10000000-0000-4000-8000-000000000012","unitPrice":"1","campaign":"X"}'
```
```json
{"message":"The request body is not valid","code":"VALIDATION_ERROR","details":{"issues":[{"path":"/","message":"Unrecognized key: \"campaign\""}]}}
```

**Future-dated: store A q 1 at 2026-12-14T23:59:59Z (expect 1790, not 1860)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-quotes/test' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"aaaaaaaa-0000-4000-8000-00000000000a","presentationId":"10000000-0000-4000-8000-000000000012","quantity":"1","at":"2026-12-14T23:59:59Z"}'
```
```json
{"data":{"status":"RESOLVED","quote":{"countryCode":"CL","profileVersion":1,"currencyCode":"CLP","currencyMinorDigits":0,"roundingPoint":"LINE","roundingMethod":"HALF_UP","candidateListIds":["cf2f29f3-5949-4b18-bc61-f0d2cd5b9630"],"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","entryRowId":"bdad2971-190c-47a5-8312-3852cfacb337","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","entryVersionNo":1,"tierMinQuantity":"1.000000","override":null,"taxCategoryCode":"STANDARD","taxRate":"0.190000","taxMode":"INCLUSIVE","masterVersion":"diagnostic","quantity":"1","basePrice":"1790.0000","unitPrice":"1790.0000","lineAmount":"1790.0000","exactGross":"1790.0000","exactNet":"1504.2016806723","exactTax":"285.7983193277","rounded":{"gross":"1790","net":"1504","tax":"286"}}},"message":"Price quote calculated successfully"}
```

**Future-dated: store A q 1 at 2026-12-15T00:00:00Z (expect 1860, version 3)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-quotes/test' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"aaaaaaaa-0000-4000-8000-00000000000a","presentationId":"10000000-0000-4000-8000-000000000012","quantity":"1","at":"2026-12-15T00:00:00Z"}'
```
```json
{"data":{"status":"RESOLVED","quote":{"countryCode":"CL","profileVersion":1,"currencyCode":"CLP","currencyMinorDigits":0,"roundingPoint":"LINE","roundingMethod":"HALF_UP","candidateListIds":["cf2f29f3-5949-4b18-bc61-f0d2cd5b9630"],"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","entryRowId":"e73930a7-d265-4541-896b-916e0d70a029","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","entryVersionNo":3,"tierMinQuantity":"1.000000","override":null,"taxCategoryCode":"STANDARD","taxRate":"0.190000","taxMode":"INCLUSIVE","masterVersion":"diagnostic","quantity":"1","basePrice":"1860.0000","unitPrice":"1860.0000","lineAmount":"1860.0000","exactGross":"1860.0000","exactNet":"1563.025210084","exactTax":"296.974789916","rounded":{"gross":"1860","net":"1563","tax":"297"}}},"message":"Price quote calculated successfully"}
```

**Withdrawn tier: store A q 12 at 2026-12-09 (expect tier 1 price 1790)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-quotes/test' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"aaaaaaaa-0000-4000-8000-00000000000a","presentationId":"10000000-0000-4000-8000-000000000012","quantity":"12","at":"2026-12-09T11:00:00Z"}'
```
```json
{"data":{"status":"RESOLVED","quote":{"countryCode":"CL","profileVersion":1,"currencyCode":"CLP","currencyMinorDigits":0,"roundingPoint":"LINE","roundingMethod":"HALF_UP","candidateListIds":["cf2f29f3-5949-4b18-bc61-f0d2cd5b9630"],"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","entryRowId":"bdad2971-190c-47a5-8312-3852cfacb337","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","entryVersionNo":1,"tierMinQuantity":"1.000000","override":null,"taxCategoryCode":"STANDARD","taxRate":"0.190000","taxMode":"INCLUSIVE","masterVersion":"diagnostic","quantity":"12","basePrice":"1790.0000","unitPrice":"1790.0000","lineAmount":"21480.0000","exactGross":"21480.0000","exactNet":"18050.4201680672","exactTax":"3429.5798319328","rounded":{"gross":"21480","net":"18050","tax":"3430"}}},"message":"Price quote calculated successfully"}
```

**Case 3 again after the checks (expect 1500)** → HTTP 200
```bash
curl -s -X POST 'http://127.0.0.1:3412/v1/price-quotes/test' -H "Authorization: Bearer $(cat .local/dev-tokens/A-price-read.jwt)" -H 'Content-Type: application/json' -d '{"storeId":"aaaaaaaa-0000-4000-8000-00000000000a","presentationId":"10000000-0000-4000-8000-000000000012","quantity":"1","at":"2026-12-05T11:00:00Z"}'
```
```json
{"data":{"status":"RESOLVED","quote":{"countryCode":"CL","profileVersion":1,"currencyCode":"CLP","currencyMinorDigits":0,"roundingPoint":"LINE","roundingMethod":"HALF_UP","candidateListIds":["cf2f29f3-5949-4b18-bc61-f0d2cd5b9630"],"priceListId":"cf2f29f3-5949-4b18-bc61-f0d2cd5b9630","entryRowId":"bdad2971-190c-47a5-8312-3852cfacb337","entryKey":"67d29e4f-4026-4017-bc51-9b9ce18b1dda","entryVersionNo":1,"tierMinQuantity":"1.000000","override":{"id":"4b98ffca-aaa4-42cb-8ebb-edcc75e22a66","key":"59c74afd-f499-4351-a437-5fcedf7dcff6","versionNo":1,"overrideType":"FIXED_PRICE","value":"1500.0000"},"taxCategoryCode":"STANDARD","taxRate":"0.190000","taxMode":"INCLUSIVE","masterVersion":"diagnostic","quantity":"1","basePrice":"1790.0000","unitPrice":"1500.0000","lineAmount":"1500.0000","exactGross":"1500.0000","exactNet":"1260.5042016807","exactTax":"239.4957983193","rounded":{"gross":"1500","net":"1261","tax":"239"}}},"message":"Price quote calculated successfully"}
```

