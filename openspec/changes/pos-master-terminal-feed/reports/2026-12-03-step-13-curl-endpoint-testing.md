# Step 13: manual endpoint testing with curl (pos-master-terminal-feed)

Local master (`node dist/scripts/dev-server.js`, port 3016) against the Docker database of job 016, connecting as
`maestra_app`, with `FEED_PAGE_SIZE=6`, `FEED_TOKEN_KEY` and `FEED_SERVICE_KEY` development placeholders. Tokens come
from the in-memory K2 stub of the dev server (`.local/dev-tokens`, gitignored): `A-terminal` (tenant A, store S-B,
role `terminal`), `AA-terminal` (tenant A, store S-A), `B-terminal` (tenant B, store S-X), `A-write`, `A-price`,
`A-cost`, `B-write`. Bearer tokens are masked in the commands below. Run on 2026-12-03 against commit 5873c7a plus the
test-only commit f59ad55.

```
--- baseline before the curl run (after the full test suite)
change_feed|0
terminal_sync_status|0
tenant_feed_state|0
tenant_ref|0
databasechangelog|35
counter_sum|0
country_profile|0
```

```text
## 13.1 seed of throwaway tenants A and B
tenants and stores: TA=e95ab466-9fe5-4d28-b9ca-a39e51dc4ab2 TB=0a9b6347-1d43-4da9-988b-171db28a5d07 S-A=0d0b2dda-af71-4197-a6ed-26d9973e769e S-B=5e597a8b-efa8-4a12-9827-8c14b6ada64a S-X(tenant B)=63716122-3057-40cd-9d7c-6096b85b5bf5
$ npm run profile:load -- --file test/fixtures/country-profiles/CL-v1.json   (loader role)
checksum: 2058ce148d8c493c9bd728a305ab9d7d00c9d5ec28e249bed15b61d3490fc90f
rows: profiles 1, categories 2, rates 1
$ psql (superuser, stands in for the K1 and K3 consumers): tenant_ref, tenant_change_counter, store_ref
CREATE FUNCTION
INSERT 0 2
INSERT 0 2
INSERT 0 1
INSERT 0 1
INSERT 0 1
master API on http://127.0.0.1:3016 (tokens in /Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/016-pos-master-terminal-feed/CC_SUIT_MAESTRA/.local/dev-tokens)
(server: FEED_PAGE_SIZE=6, FEED_TOKEN_KEY and FEED_SERVICE_KEY development placeholders, port 3016)
$ POST /v1/units -> {"data":{"id":"d3d511a7-27a4-41aa-b9e8-a849a5e31918","code":"kg","name":"Kilogram","dimension":"MASS","factorToReference":"1.000000000","isReference":true,"quan
$ POST /v1/products (butter per kg [not sellable], 250 g, pack of 6, CL STANDARD tax) -> {"data":{"id":"5d8bea22-c83d-4884-ad97-70bb6541ed64","code":"MANT-001","name":"Butter","description":null,"categoryId":null,"baseUnitId":"d3d511a7-27a4-41aa-b9e
$ POST /v1/barcodes (MANT-6 on the pack of 6) -> {"data":{"id":"2b284d90-1609-40fb-81e0-cd0e1b5b8a6a","presentationId":"219ba632-420b-4e8b-9106-9a809d9f2f47","symbology":"INTERNAL","codeNamespace":"INTERNAL","
$ POST /v1/barcodes (MANT-6B on the pack of 6) -> {"data":{"id":"f01b4ae8-a591-4455-8b29-5cdebc0dcecc","presentationId":"219ba632-420b-4e8b-9106-9a809d9f2f47","symbology":"INTERNAL","codeNamespace":"INTERNAL","
$ POST /v1/price-lists (tenant default) -> {"data":{"id":"718f7afa-34c5-46a5-b471-d8b1cec91c61","code":"BASE","name":"Base list","countryCode":"CL","currencyCode":"CLP","taxMode":"INCLUSIVE","isTenantDef
$ POST /v1/price-lists/{id}/entries (1590 CLP) -> {"data":{"id":"80475632-d325-47ea-83ef-85a4b6aaa4cd","entryKey":"bf6a9307-90c2-4d17-9c50-0191d621b5e3","versionNo":1,"priceListId":"718f7afa-34c5-46a5-b471-d8b1cec91c61","presentationId":"90718dd7-d40
$ POST /v1/variants/{id}/cost-events (MANUAL 5600) -> {"data":{"event":{"id":"f10b0801-0585-41aa-820f-ca4c43dcfb2c","variantId":"da876600-cde4-4eb9-9fc4-0415674c0fa8","scopeType":"STORE","scopeId":"5e597a8b-efa8-4a
$ POST /v1/suppliers (FOODS-B) -> {"data":{"id":"f5a3524c-bcd6-4fef-8f65-81918f6e5264","code":"FOODS-B","name":"Foods B","externalKey":null,"status":"ACTI
$ POST /v1/variants/{id}/suppliers (last purchase price 7200, preferred) -> {"data":{"id":"ea066ca7-1770-4e34-bff8-3e4d097c0a2c","variantId":"da876600-cde4-4eb9-9fc4-0415674c0fa8","supplierId":"f5a3524c-bcd6-4fef-8f65-81918f6e5264","pur
feed of tenant A after the seed (cost, supplier and audit rows took versions or wrote rows, and published nothing):
 seq |      entity_type       | operation | scoped |  commit  
-----+------------------------+-----------+--------+----------
   1 | STORE_REF              | UPSERT    | t      | 7e3fba71
   2 | STORE_REF              | UPSERT    | t      | 8de08a5c
   3 | UNIT_OF_MEASURE        | UPSERT    | f      | d20c0c2e
   4 | PRODUCT                | UPSERT    | f      | dee24e42
   5 | VARIANT                | UPSERT    | f      | dee24e42
   6 | PRESENTATION           | UPSERT    | f      | dee24e42
   7 | PRESENTATION           | UPSERT    | f      | dee24e42
   8 | PRESENTATION           | UPSERT    | f      | dee24e42
   9 | PRODUCT_TAX_ASSIGNMENT | UPSERT    | f      | dee24e42
  10 | BARCODE                | UPSERT    | f      | 43795b0b
  11 | BARCODE                | UPSERT    | f      | df208d2e
  12 | PRICE_LIST             | UPSERT    | f      | db93b9ab
  13 | PRICE_ENTRY            | UPSERT    | f      | c44a9871
(13 rows)

tenant_change_counter|17
cost_event rows|1
variant_supplier rows|1
audit_log rows|14
```

```text
## 13.2 snapshot of store S-B (page size 6)

$ curl -s -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'X-Feed-Max-Schema-Version: 1' http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/snapshot | short 900
{"schemaVersion": 1, "mode": "SNAPSHOT", "storeId": "5e597a8b-efa8-4a12-9827-8c14b6ada64a", "label": 13, "cursor": "eyJrIjoiY3Vyc29yIiwidCI6ImU5NWFiNDY2LTlmZTUtNGQyOC1iOWNhLWEzOWU1MWRjNGFiMiIsInMiOjEzfQ.hPdYZXsxuPWPgw1grG1UHA2oIF-Q5nqbUpVajRT5JYU", "pageNumber": 1, "records": [{"entityType": "COUNTRY_PROFILE", "entityId": "CL:1", "rowVersion": 1, "data": {"countryCode": "CL", "profileVersion": 1, "validFrom": "2020-01-01T00:00:00.000Z", "currencyCode": "CLP", "currencyMinorDigits": 0, "priceTaxModeDefault": "INCLUSIVE", "taxDisplayRule": "SEPARATE_LINE", "roundingPoint": "LINE", "roundingMethod": "HALF_UP", "cashRoundingStep": null, "cashRoundingMethod": null, "lockedKeys": null}}, {"entityType": "TAX_CATEGORY", "entityId": "CL:EXEMPT", "rowVersion": 1, "data": {"countryCode": "CL", "code": "EXEMPT", "name": "Exempt", "kind": "EXEMPT", "profileVersion": 1}}, {"entityType": "TAX_CATEGORY"

label=13 hasMore=True contentHash=d0614d94cb84423013f10a142634fb8311760e86aab4eadea13293a0c3b5fb95 records=6
types page 1: ['COUNTRY_PROFILE', 'TAX_CATEGORY', 'TAX_CATEGORY', 'TAX_RATE', 'UNIT_OF_MEASURE', 'STORE_REF']
recomputed hash equals contentHash: True
page 2: label=13 records=['PRODUCT', 'VARIANT', 'PRODUCT_TAX_ASSIGNMENT', 'PRESENTATION', 'BARCODE', 'BARCODE', 'PRESENTATION'] hasMore=True
page 3: label=13 records=['PRICE_LIST', 'PRICE_ENTRY'] hasMore=False
cost/supplier/purchase/audit keys in any snapshot page: 0
value 7200 or 5600 anywhere: 0

## 13.3 changes through the master API, then the delta from the label (13)

$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'content-type: application/json' -d '{"presentationId":"90718dd7-d40f-4fae-b5c5-82570b6d21f1","symbology":"INTERNAL","rawCode":"MANT-NEW"}' http://127.0.0.1:3016/v1/barcodes | short 300
{"data": {"id": "acef45ee-d6c5-4a91-9301-7f4fa89c7d19", "presentationId": "90718dd7-d40f-4fae-b5c5-82570b6d21f1", "symbology": "INTERNAL", "codeNamespace": "INTERNAL", "rawCode": "MANT-NEW", "normalizedCode": "MANT-NEW", "checkDigitValid": true, "scopeStoreId": null, "source": "MANUAL", "isPrimary":


$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'content-type: application/json' -H 'if-match: 7' -d '{}' http://127.0.0.1:3016/v1/presentations/90718dd7-d40f-4fae-b5c5-82570b6d21f1/retire | short 300
{"data": {"id": "90718dd7-d40f-4fae-b5c5-82570b6d21f1", "variantId": "da876600-cde4-4eb9-9fc4-0415674c0fa8", "code": "MANT-250", "name": "Butter 250 g", "quantityKind": "FIXED", "baseQuantity": "0.250000", "label": null, "minIncrement": null, "canSell": true, "canBuy": false, "canCount": false, "isD


$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" -H 'content-type: application/json' -d '{"presentationId":"90718dd7-d40f-4fae-b5c5-82570b6d21f1","symbology":"SCALE_ITEM","rawCode":"2012345","scopeStoreId":"0d0b2dda-af71-4197-a6ed-26d9973e769e"}' http://127.0.0.1:3016/v1/barcodes | short 300
{"data": {"id": "34369d16-6a6c-40e0-a3d3-37643acfbc03", "presentationId": "90718dd7-d40f-4fae-b5c5-82570b6d21f1", "symbology": "SCALE_ITEM", "codeNamespace": "SCALE_ITEM", "rawCode": "2012345", "normalizedCode": "2012345", "checkDigitValid": true, "scopeStoreId": "0d0b2dda-af71-4197-a6ed-26d9973e769


$ curl -s -G -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'X-Feed-Max-Schema-Version: 1' --data-urlencode cursor=eyJrIjoiY3Vyc29yIiwidCI6ImU5NWFiNDY2LTlmZTUtNGQyOC1iOWNhLWEzOWU1MWRjNGFiMiIsInMiOjEzfQ.hPdYZXsxuPWPgw1grG1UHA2oIF-Q5nqbUpVajRT5JYU http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/changes | j "{'mode':b['mode'],'hasMore':b['hasMore'],'entries':[(e['seq'],e['entityType'],e['operation'],e['rowVersion'],e['data'].get('status')) for e in b['entries']]}"
{'mode': 'DELTA', 'hasMore': False, 'entries': [(18, 'BARCODE', 'UPSERT', 18, 'ACTIVE'), (19, 'PRESENTATION', 'RETIRE', 19, 'RETIRED')]}

S-A sees the store-scoped barcode:

$ curl -s -G -H "Authorization: Bearer $(cat .local/dev-tokens/AA-terminal.jwt)" -H 'X-Feed-Max-Schema-Version: 1' --data-urlencode cursor=eyJrIjoiY3Vyc29yIiwidCI6ImU5NWFiNDY2LTlmZTUtNGQyOC1iOWNhLWEzOWU1MWRjNGFiMiIsInMiOjEzfQ.hPdYZXsxuPWPgw1grG1UHA2oIF-Q5nqbUpVajRT5JYU http://127.0.0.1:3016/v1/stores/0d0b2dda-af71-4197-a6ed-26d9973e769e/changes | j "[(e['seq'],e['entityType'],e['operation']) for e in b['entries']]"
[(18, 'BARCODE', 'UPSERT'), (19, 'PRESENTATION', 'RETIRE'), (20, 'BARCODE', 'UPSERT')]

replay of the same delta gives the same hash:
149cca9d7b92072d1d7b2bcd1bb757a53d995d1dd8875871690af44af635b9fb == 149cca9d7b92072d1d7b2bcd1bb757a53d995d1dd8875871690af44af635b9fb : true

## 13.3b latest seq (store token and service key) and commit time

$ curl -s -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/feed/head
{"latestSeq":19,"committedAt":"2026-12-03T19:59:18.183Z"}

$ curl -s -H "Authorization: Bearer $(cat .local/dev-tokens/AA-terminal.jwt)" http://127.0.0.1:3016/v1/stores/0d0b2dda-af71-4197-a6ed-26d9973e769e/feed/head
{"latestSeq":20,"committedAt":"2026-12-03T19:59:18.263Z"}

$ curl -s -H 'X-Service-Key: feed_service_key_dev_only_01' http://127.0.0.1:3016/feed/v1/tenants/e95ab466-9fe5-4d28-b9ca-a39e51dc4ab2/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/head
{"latestSeq":19,"committedAt":"2026-12-03T19:59:18.183Z"}

$ curl -s -H 'X-Service-Key: feed_service_key_dev_only_01' 'http://127.0.0.1:3016/feed/v1/tenants/e95ab466-9fe5-4d28-b9ca-a39e51dc4ab2/commit-time?seq=13'
{"seq":13,"committedAt":"2026-12-03T19:59:11.013Z"}

$ docker exec -e PGPASSWORD=postgres_dev_only job016-maestra-db-1 psql -U postgres -d cc_maestra -At -c "select seq, entity_type, to_char(committed_at AT TIME ZONE 'UTC','YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"') from change_feed where tenant_id='e95ab466-9fe5-4d28-b9ca-a39e51dc4ab2' and seq=13"
13|PRICE_ENTRY|2026-12-03T19:59:11.013Z


$ curl -s -H 'X-Service-Key: feed_service_key_dev_only_01' 'http://127.0.0.1:3016/feed/v1/tenants/e95ab466-9fe5-4d28-b9ca-a39e51dc4ab2/commit-time?seq=99999'
{"message":"No feed entry has that seq","code":"SEQ_NOT_FOUND"}

$ curl -s -H 'X-Service-Key: feed_service_key_dev_only_01' 'http://127.0.0.1:3016/feed/v1/tenants/0a9b6347-1d43-4da9-988b-171db28a5d07/commit-time?seq=13'
{"message":"No feed entry has that seq","code":"SEQ_NOT_FOUND"}

$ curl -s -H 'X-Service-Key: feed_service_key_dev_only_01' http://127.0.0.1:3016/feed/v1/tenants/e95ab466-9fe5-4d28-b9ca-a39e51dc4ab2/stores/63716122-3057-40cd-9d7c-6096b85b5bf5/head
{"message":"The store is not known to the master","code":"STORE_NOT_FOUND"}

$ curl -s -o /dev/null -w '%{http_code}\n' -H 'X-Service-Key: wrong_wrong_wrong_wrong_' http://127.0.0.1:3016/feed/v1/tenants/e95ab466-9fe5-4d28-b9ca-a39e51dc4ab2/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/head
401


## 13.4 heartbeats and the operator query

$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'content-type: application/json' -d '{"cursor":13,"schemaVersion":1,"reportedAt":"2026-12-03T10:00:00Z"}' http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/terminals/45859d07-d9a6-44d7-9f44-1f85d5a72863/heartbeat
{"terminalId":"45859d07-d9a6-44d7-9f44-1f85d5a72863","storeId":"5e597a8b-efa8-4a12-9827-8c14b6ada64a","cursor":13,"schemaVersion":1,"reportedAt":"2026-12-03T10:00:00.000Z"}

$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'content-type: application/json' -d '{"cursor":20,"schemaVersion":1,"reportedAt":"2026-12-03T10:01:00Z"}' http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/terminals/45859d07-d9a6-44d7-9f44-1f85d5a72863/heartbeat
{"terminalId":"45859d07-d9a6-44d7-9f44-1f85d5a72863","storeId":"5e597a8b-efa8-4a12-9827-8c14b6ada64a","cursor":20,"schemaVersion":1,"reportedAt":"2026-12-03T10:01:00.000Z"}

$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'content-type: application/json' -d '{"cursor":1,"schemaVersion":1,"reportedAt":"2026-12-03T10:02:00Z"}' http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/terminals/45859d07-d9a6-44d7-9f44-1f85d5a72863/heartbeat
{"terminalId":"45859d07-d9a6-44d7-9f44-1f85d5a72863","storeId":"5e597a8b-efa8-4a12-9827-8c14b6ada64a","cursor":20,"schemaVersion":1,"reportedAt":"2026-12-03T10:02:00.000Z"}

$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'content-type: application/json' -d '{"cursor":2,"schemaVersion":1,"reportedAt":"2026-12-03T10:00:00Z"}' http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/terminals/0e93412c-d428-463e-a1c1-a209b59483f7/heartbeat
{"terminalId":"0e93412c-d428-463e-a1c1-a209b59483f7","storeId":"5e597a8b-efa8-4a12-9827-8c14b6ada64a","cursor":2,"schemaVersion":1,"reportedAt":"2026-12-03T10:00:00.000Z"}

$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'content-type: application/json' -d '{"cursor":99999,"schemaVersion":1,"reportedAt":"2026-12-03T10:00:00Z"}' http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/terminals/0e93412c-d428-463e-a1c1-a209b59483f7/heartbeat
{"message":"The cursor is above the head of the feed","code":"VALIDATION_ERROR"}

$ curl -s -X POST -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'content-type: application/json' -d '{"cursor":2,"schemaVersion":1,"reportedAt":"2026-12-03T10:00:00Z","sales":3}' http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/terminals/0e93412c-d428-463e-a1c1-a209b59483f7/heartbeat
{"message":"Invalid heartbeat: Unrecognized key: \"sales\"","code":"VALIDATION_ERROR"}

$ curl -s -H "Authorization: Bearer $(cat .local/dev-tokens/A-write.jwt)" 'http://127.0.0.1:3016/v1/terminal-sync-status?schemaVersion=1'
{"schemaVersion":1,"terminals":[{"terminalId":"0e93412c-d428-463e-a1c1-a209b59483f7","storeId":"5e597a8b-efa8-4a12-9827-8c14b6ada64a","cursor":2,"schemaVersion":1,"reportedAt":"2026-12-03T10:00:00.000Z"},{"terminalId":"45859d07-d9a6-44d7-9f44-1f85d5a72863","storeId":"5e597a8b-efa8-4a12-9827-8c14b6ada64a","cursor":20,"schemaVersion":1,"reportedAt":"2026-12-03T10:02:00.000Z"}]}

$ curl -s -H "Authorization: Bearer $(cat .local/dev-tokens/B-write.jwt)" 'http://127.0.0.1:3016/v1/terminal-sync-status?schemaVersion=1'
{"schemaVersion":1,"terminals":[]}

## 13.5 error cases

$ curl -s -w ' HTTP %{http_code}\n' -H 'X-Feed-Max-Schema-Version: 1' http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/snapshot
{"message":"A valid bearer token is required","code":"UNAUTHORIZED"} HTTP 401


$ curl -s -w ' HTTP %{http_code}\n' -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'X-Feed-Max-Schema-Version: 1' http://127.0.0.1:3016/v1/stores/0d0b2dda-af71-4197-a6ed-26d9973e769e/snapshot
{"message":"The caller is not allowed to do this","code":"FORBIDDEN"} HTTP 403


$ curl -s -w ' HTTP %{http_code}\n' -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/snapshot
{"message":"The header X-Feed-Max-Schema-Version must hold a positive integer","code":"VALIDATION_ERROR"} HTTP 400


$ curl -s -w ' HTTP %{http_code}\n' -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'X-Feed-Max-Schema-Version: 0' http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/snapshot
{"message":"The header X-Feed-Max-Schema-Version must hold a positive integer","code":"VALIDATION_ERROR"} HTTP 400

(426 needs a served range above the client: covered by src/feed/versions.test.ts with a test-only version 2; Phase 1 serves version 1 only, so a running server never answers 426 to a valid header)

$ curl -s -w ' HTTP %{http_code}\n' -H "Authorization: Bearer $(cat .local/dev-tokens/B-terminal.jwt)" -H 'X-Feed-Max-Schema-Version: 1' --data-urlencode cursor=eyJrIjoiY3Vyc29yIiwidCI6ImU5NWFiNDY2LTlmZTUtNGQyOC1iOWNhLWEzOWU1MWRjNGFiMiIsInMiOjEzfQ.hPdYZXsxuPWPgw1grG1UHA2oIF-Q5nqbUpVajRT5JYU -G http://127.0.0.1:3016/v1/stores/63716122-3057-40cd-9d7c-6096b85b5bf5/changes
{"message":"The cursor is not valid","code":"INVALID_CURSOR"} HTTP 400


$ curl -s -w ' HTTP %{http_code}\n' -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'X-Feed-Max-Schema-Version: 1' -G --data-urlencode cursor=5 http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/changes
{"message":"The cursor is not valid","code":"INVALID_CURSOR"} HTTP 400

cursor too old: raise oldest_retained_seq of tenant A to 20, then ask from cursor 1
INSERT 0 1

$ curl -s -G -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'X-Feed-Max-Schema-Version: 1' --data-urlencode cursor=eyJrIjoiY3Vyc29yIiwidCI6ImU5NWFiNDY2LTlmZTUtNGQyOC1iOWNhLWEzOWU1MWRjNGFiMiIsInMiOjF9.P97khYcYLRG29QlVzSBf1jQdakVaef6LhxB8tYUHY9Y http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/changes | j "{'mode':b['mode'],'reason':b.get('reason'),'snapshotLabel':b['snapshot']['label']}"
{'mode': 'SNAPSHOT', 'reason': 'CURSOR_TOO_OLD', 'snapshotLabel': 20}


$ curl -s -G -H "Authorization: Bearer $(cat .local/dev-tokens/A-terminal.jwt)" -H 'X-Feed-Max-Schema-Version: 1' --data-urlencode cursor=eyJrIjoiY3Vyc29yIiwidCI6ImU5NWFiNDY2LTlmZTUtNGQyOC1iOWNhLWEzOWU1MWRjNGFiMiIsInMiOjUwMDB9.ROGuqYzLoUvpn1ai2QYl9NuaYqew6S2nUplUEUpOFLQ http://127.0.0.1:3016/v1/stores/5e597a8b-efa8-4a12-9827-8c14b6ada64a/changes | j "{'mode':b['mode'],'reason':b.get('reason')}"
{'mode': 'SNAPSHOT', 'reason': 'CURSOR_AHEAD'}

DELETE 1
```

## 13.6 hash corruption against the mock terminal client

```text
$ npx tsc tests/support/mock-terminal-client.ts --outDir /tmp/job016-mtc ... && node /tmp/job016-mtc/run.js   (HTTP transport to the running master, store S-B; the transport alters records[0].data.name of a snapshot page after it left the server)
corrupted once: rejected pages = 1 , rows held = 16 , cursor = 20
corrupted every time: FeedSyncError HASH_MISMATCH - rejected pages = 3 , rows held = 0 , cursor = 0
after delta: cursor = 20 , heartbeat = {"cursor":20,"schemaVersion":1,"reportedAt":"2026-12-03T10:05:00.000Z"}
held entity types = ["COUNTRY_PROFILE","TAX_CATEGORY","TAX_RATE","UNIT_OF_MEASURE","STORE_REF","PRODUCT","VARIANT","PRODUCT_TAX_ASSIGNMENT","PRESENTATION","BARCODE","PRICE_LIST","PRICE_ENTRY"]
held rows with cost/supplier/audit keys = []
pageNumber of the first page: 1
```

```text
## 13.7 cleanup: drop the throwaway tenants and the loaded CL profile, compare with the baseline
$ DELETE FROM tenant_ref WHERE tenant_id IN (TA, TB)   -- cascades to every tenant table, including change_feed and terminal_sync_status
DELETE 2
$ DELETE the CL rows of tax_rate, tax_category, country_profile, country_profile_load (as removeLoadedProfiles of the tests)
DELETE 1
DELETE 2
DELETE 1
DELETE 1
--- after cleanup
change_feed|0
terminal_sync_status|0
tenant_feed_state|0
tenant_ref|0
databasechangelog|35
counter_sum|0
country_profile|0
--- baseline before the curl run (after the full test suite)
change_feed|0
terminal_sync_status|0
tenant_feed_state|0
tenant_ref|0
databasechangelog|35
counter_sum|0
country_profile|0
```

## Result

- 13.2: snapshot labelled 13 (the head), 3 pages at page size 6, page 2 holds the pack of 6 with both of its barcodes
  (the page grows to 7 records), the recomputed SHA-256 of the canonical body equals `contentHash`, no cost, supplier,
  purchase or audit key and no 7200 or 5600 value in any page. The per-kg presentation (`canSell` false) is not sent.
- 13.3: a barcode creation (seq 18), a presentation retirement (seq 19, `RETIRE`, status `RETIRED`) and a barcode scoped
  to S-A (seq 20). S-B gets 18 and 19 only, S-A gets 18, 19 and 20. The same delta read twice has the same hash. The
  cost event and the supplier link of the seed took no feed entry (counter values 14 to 17 went to the cost record, cost
  event, supplier reference and supplier link rows, none of which is in the feed).
- 13.3b: head for S-B 19, for S-A 20, the same through the service key; commit time of seq 13 (the 1590 CLP price
  entry, `seq` = its `row_version`) equals the stored `committed_at`; unknown seq and the seq of another tenant give 404
  `SEQ_NOT_FOUND`; a store of another tenant gives 404 `STORE_NOT_FOUND`; a wrong service key gives 401.
- 13.4: heartbeat stored, replaced, a lower cursor kept the stored 20 with the new `reportedAt`, a cursor above the
  head and an extra property are 400; the operator query lists the 2 terminals of tenant A on version 1 and none for B.
- 13.5: 401 without token, 403 for the other store, 400 without or with a zero version header, 400 for a cursor of
  tenant A used by tenant B and for a bare number; `CURSOR_TOO_OLD` and `CURSOR_AHEAD` snapshot replies. 426 is not
  reachable on a running Phase 1 server (only version 1 is served, and a header below 1 is a validation error); it
  is covered by `src/feed/versions.test.ts` with a test-only version 2 and a window.
- 13.6: a page altered in transit is rejected and fetched again (1 rejected, then applied); altered every time, the
  client stops after the bound with `HASH_MISMATCH`, 0 rows and cursor 0.
- 13.7: the throwaway tenants and the loaded CL profile were removed; the state equals the baseline.
