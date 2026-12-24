## Context

The catalogue console (`CC_SUIT_MAESTRA/frontend`, Angular 21, signals, Tailwind) has sections for units, categories, attributes, products and tax, each a lazy feature with an API service that extends `ResourceApi`, a page, dialogs and specs. Barcodes and Prices are placeholders served by `LaterPage`, and the shell lists them as deferred. The barcode API is complete (`openapi/barcodes.v1.yaml`): a barcode is registered against a presentation, there is no search by code (only `GET /v1/barcodes/{id}` and the list of one presentation), scale patterns have their own CRUD and overlap view, settings are one document, and the resolution test is a dry run.

The master maps roles to permissions in `src/auth/permissions.ts`. The first administrator of a customer arrives with the role `tenant_admin`, mapped only to `catalogue:*` (OQ-CW1), so today `barcode.*` answers 403 for the user of `dealer`. The console already mirrors the catalogue roles in `catalogue-access.ts` (display only, the API decides).

## Goals / Non-Goals

**Goals:**
- A customer administrator registers, lists and retires barcodes, manages scale patterns and settings, and tests a scan, all from the console in `qa`.
- Reuse the existing feature patterns, so the new code reads like the old.
- Quantities, tolerances and codes are strings end to end (the console rule that `check-sources` enforces).

**Non-Goals:**
- Prices, costs, audit view and the change feed.
- A search by code across presentations (the API has none; it would be a new endpoint).
- Changing the API contract or the resolution algorithm.
- A role editor: the roles stay working names (OQ-D4-23).

## Decisions

**D1. Barcodes live in the product detail; the section holds what is not per presentation.** A barcode belongs to a presentation and the API lists by presentation, so the natural place is a panel in each presentation of the product detail. `/barcodes` holds the three things that are tenant-wide: scale patterns, settings and the scan test. Alternative rejected: a global barcode list (no endpoint for it, it would need a new API and an index).

**D2. One feature folder, three tabs by child route.** `features/barcodes/` with routes `patterns` (default), `settings` and `test` under `/barcodes`, so each tab is a deep link and loads on its own. Alternative rejected: one page with a tab signal (no deep link, one large component).

**D3. API services follow `ResourceApi`.** `BarcodesApi` (register, retire, list by presentation), `ScalePatternsApi` (CRUD, retire, overlaps), `BarcodeSettingsApi` (get, put) and `BarcodeResolutionApi` (test). The envelope `{ data, message }` and the error shape are the ones of the other sections; a `warnings` array is read where the API returns it. Unlike the catalogue, the barcode lists are not paginated and the writes take no `If-Match` (the last write wins), so these services do not extend `ResourceApi`. Models are added to `catalogue/models.ts` next to the others, with decimals as `string`.

**D4. The pattern form validates positions before sending.** Item code and value ranges must fit in the total length and not overlap; the API validates too, but the layout of 13 digits is easier to correct on the form (a small pure function `pattern-layout.ts` with its table tests, and the same rule shown as a digit ruler). The prefix length counts as part of the total.

**D5. Write controls by role, reusing `CatalogueAccess`.** `canWrite` already lists `tenant_admin`, `tenant-owner` and `catalogue-manager`, which are exactly the roles that will map to `barcode.write` after D6, so the same signal serves. A 403 from the API is shown as "your role does not allow this" and never retried (design W4 of `pos-master-catalogue-web`).

**D6. Grant `barcode.read` and `barcode.write` to `tenant_admin`.** One line each in `GRANTED_BY` and one test. `barcode.reassign` stays with `tenant-owner`: moving a retired code between presentations is the sensitive act. Price and cost mappings are not touched here (prices have their own change). Alternative rejected: a new role that the issuer would have to grant (the issuer has no role editor yet).

**D7. The store scope uses the store replica list.** `GET /v1/stores` is already a read API of the master; a small lookup (like `catalogue-lookups.service.ts`) feeds the select of the form and the label of a scoped barcode or pattern.

**D8. The scan test shows the answer, not an explanation of the algorithm.** The status and its events are rendered as the API returns them with a text per status; the algorithm is not reimplemented in the console. Free text from the user (scanner prefix and suffix) is sent as typed and never interpreted as a URL or HTML.

**D9. Delivery.** The console ships through the pipeline of `catalogue-web` and the permission through the one of `maestra`; `dealer` needs the repin of `maestra-catalogue-console-customer-deploy` D7 (a manifest with both new versions, the step rows of `maestra-services` and `catalogue-web` set to pending, one message to the queue).

## Risks / Trade-offs

- [The roles of `tenant_admin` in the master and in `catalogue-access.ts` drift] → a test in each repo pins the list, and the design names the other side.
- [A scan test with a real code exposes catalogue data to a reader] → it needs `barcode.read` like the list, and it writes and publishes nothing (API contract).
- [`tenant_admin` gains barcode write across tenants] → no: the token is the tenant's and every query runs inside `withTenant`.
- [Pattern form rejects a layout the API accepts] → the form only blocks what the API also rejects; the table test lists both sides.
- [No search by code makes a code hard to find] → the product list already searches by name and code of the product; a code search needs an API and is a candidate for a later change.

## Migration Plan

1. Merge the master change (permission) and the console change to `qa` of `CC_SUIT_MAESTRA`; both pipelines publish.
2. Repin `dealer` and run the two steps (D9), then check the section in `https://catalogue.dealer.nexia.cl`.
3. Rollback: repin to the previous manifest and rerun the same two steps; no data migration.

## Open Questions

- **OQ-BW1**: should `tenant_admin` also reassign retired codes? The design says no (D6); the owner role is the one that can.
- **OQ-BW2**: the label of the roles in the UI note ("a catalogue manager") for barcodes: reuse the catalogue wording or name the barcode permission. Reuse by default.
