## Context

The price API (`openapi/price.v1.yaml`) is complete. Price lists and customer segments are paged like the catalogue (`limit`, `cursor`, `status`, `q`) and change with `If-Match`; entries and overrides are append-only (a change is a new version of the same key, no PUT, PATCH or DELETE); assignments and the quote are plain calls. Entries are read per list (`presentation_id`, `as_of`), overrides across the tenant, and there is no call that finds the prices of a presentation across lists. The master maps roles to permissions in `src/auth/permissions.ts`: price permissions go to `tenant-owner`, `price-manager` and `price-reader`, and `tenant_admin` (the first administrator of a customer) has none, so every price route answers 403 for the user of `dealer`.

The console (`CC_SUIT_MAESTRA/frontend`) has the machinery this needs: `ResourceApi` (list, create, `If-Match` update and retire), `ListController`, `FormSubmit` (single flight, version conflict), `RetireDialogComponent`, `ReasonDialogComponent` (change `pos-master-barcodes-web`), `CatalogueAccess`, and a child-route frame for the tabs of Barcodes. Prices and the `LaterPage` are still placeholders, and the product detail has a "Prices" placeholder block.

## Goals / Non-Goals

**Goals:**
- A customer administrator manages price lists, adds prices, assigns lists, creates segments and overrides, publishes, and checks the price a store will charge, all from the console in `qa`.
- Reuse the patterns of the existing sections so the new code reads like the old.
- Every amount, quantity, percentage and tolerance is a string end to end.

**Non-Goals:**
- Costs, margins, the audit view and the terminal feed.
- A bulk import or a spreadsheet editor of prices (a later change).
- A search of the prices of a presentation across lists (the API has none; it would be a new endpoint).
- Changing the API contract or the price function.

## Decisions

**D1. Routes: a frame with five tabs and a page per list.** `/prices` is a frame (as `/barcodes`) with child routes `lists`, `assignments`, `segments`, `overrides` and `test`; `/prices/lists/:id` is the page of one list with its entries. Each tab is a deep link and loads on its own.

**D2. API services.** `PriceListsApi` and `SegmentsApi` extend `ResourceApi` (paged, `If-Match`); `PriceListsApi` adds `publish`. `PriceEntriesApi` (list by instant and presentation, add, versions), `AssignmentsApi`, `OverridesApi` (list, add, versions) and `PriceQuoteApi` are plain services over the same base URL rule. The envelope is `{ data, message }` and lists carry the pagination of the master; models go to `catalogue/models.ts` with decimals as `string`.

**D3. Append-only is shown as such.** An entry has no edit dialog. "Add price" opens one form; the form says that a price for the same presentation and tier becomes a new version, and the row shows `v<n>` with a link to its history (`/versions`). The same holds for overrides. Retiring does not exist for these; an entry ends by a validity end or `isActive: false` in a new version.

**D4. Presentation picker.** Entries, overrides and the quote need a presentation id. A shared component searches products (`GET /v1/products?q=`, on a Search button so a request is a decision, not a keystroke), lists the matches, and then offers the presentations of the chosen product (`GET /v1/products/{id}`). It returns the id and shows code and name. Alternative rejected: a free text id (unusable) or a call that does not exist.

**D5. Price access separate from catalogue access.** `CatalogueAccess.canWrite` maps to catalogue roles. A `PriceAccess` service reads the same token and exposes `canRead`, `canWrite` and `canPublish` from the role lists of the master (`tenant-owner`, `price-manager`, `price-reader`, `tenant_admin`). The console shows controls by it and a 403 is still handled (display only).

**D6. `tenant_admin` gets `price.read`, `price.write` and `price.publish`.** One line each in `GRANTED_BY` and tests. Publishing changes what terminals charge, so it is the sensitive grant; the first administrator of a customer is its owner in practice, and withholding it would leave a new customer unable to price anything until roles exist (the issuer has no role editor yet). Costs, audit and feed stay out. Alternative rejected: a new `price-manager` role the issuer cannot grant yet.

**D7. Publishing is a confirmation, not a form.** The dialog states what publishing does, names the list and its entry count, and calls `publish` with `If-Match`. A 422 shows the master's rule in the dialog.

**D8. Money fields.** The unit price and the override value are text fields with `inputMode="decimal"`, checked with the shape `^\d{1,12}(\.\d{1,6})?$` (percent off up to 100) before sending; the master decides the rest (currency digits, rounding). Display shows the strings as returned. `check-sources` already forbids `parseFloat`, `Number(` and unary plus on these.

**D9. Removing the placeholders.** `LaterPage`, its route and `DEFERRED_SECTIONS` go; the product detail block "Prices" is replaced by a link to `/prices` (the picker there is not needed). Specs that pinned the placeholder are updated, and the `check-sources` rule against price clients is removed in the same change.

**D10. Delivery.** The console ships through `catalogue-web` and the permission through `maestra`; `dealer` is repinned with a manifest that names both and the steps `maestra-services`, `catalogue-web` and `smoke-checks` are re-run, as for barcodes.

**D11. The country profile ships with the release.** The loader function (`profileLoad`) reads `event.file` from the file system of the Lambda, and the package held no profile: the Chile and Mexico files existed only as test fixtures, so no price list could be created in AWS (`COUNTRY_PROFILE_NOT_FOUND`). The reviewed profile moves to `backend/profiles/CL-v1.json` (the values of the fixture, whose source note keeps saying they are to be confirmed), the package patterns include it, a test validates every shipped file with the schema of the loader, and the loader is invoked per customer with `{ file, dryRun }`. Alternative rejected: the text of the profile in the event (the data would not be versioned in the repo). The load is append-only: a wrong value is fixed by a new profile version, never by editing a row.

## Risks / Trade-offs

- [The roles of `tenant_admin` drift between the master and `PriceAccess`] → a test in each repo pins the list and the design names the other side.
- [`tenant_admin` can publish a wrong price to every terminal] → the confirmation names the list and its entry count, publishing is audited by the master, and the quote test lets the user check a price before and after.
- [No cross-list search of a presentation's prices makes a price hard to find] → the picker plus the filter by presentation inside a list, and the quote test; a search call is a candidate for a later change.
- [A large list of entries] → the entries call returns the versions in force; the page shows them in a table with the presentation filter first, and paging by the cursor if the API pages them (verify at task 3.2).
- [The presentation picker costs two requests per choice] → a Search button, a small result cap, and the product detail is read once per chosen product.

## Migration Plan

1. Merge the master permission change and the console change to `qa` of `CC_SUIT_MAESTRA`; both pipelines publish.
2. Repin `dealer` with a manifest naming both versions and re-run the three steps (D10), then check the section in `https://catalogue.dealer.nexia.cl`.
3. Rollback: repin to the previous manifest and re-run the same steps; no data migration.

## Open Questions

- **OQ-PW1**: should `tenant_admin` publish, or only read and write until a `price-manager` role can be granted? The design says publish (D6); the cheap alternative is to remove one line.
- **OQ-PW2 (closed)**: entries, overrides and assignments are not paged; only price lists and segments are (OpenAPI, `ListPage` of the master). The table of entries resolves the code of each presentation with one read each, capped at 60 (`presentation-labels.ts`).
- **OQ-PW3**: the number of decimals a price may have per currency (the quote returns `currencyMinorDigits`); the form allows up to 6 and the master rounds.
