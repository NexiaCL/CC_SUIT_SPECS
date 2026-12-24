## Why

The price engine of the product master (`pos-master-price-engine`: price lists, append-only entries, assignments to scopes, customer segments, time-boxed overrides and the quote dry run) is built and complete, but the catalogue console shows Prices as a disabled "coming later" section, so nobody can set a price, publish a list or see which price a store will charge without curl. As with barcodes, the first administrator of a customer (`tenant_admin`) holds no price permission in the master, so every price route answers 403 for the user who is meant to use the console. The user asked for the barcode and price master to be finished in the console (2026-12-15); barcodes shipped as `pos-master-barcodes-web`.

## What Changes

- **A Prices section** (`/prices`) replacing the placeholder, with five tabs: **Price lists**, **Assignments**, **Segments**, **Overrides** and **Test a price** (the quote dry run).
- **Price lists**: list with filters (status, country), create (code, name, country, currency, tax mode, default flag, validity), edit (name, country, currency, tax mode, validity; `If-Match`), publish (`price.publish`), retire. A list opens its own page (`/prices/lists/:id`).
- **Entries of a list** (append-only): the versions in force at a chosen instant, filtered by presentation; add a price (presentation, minimum quantity tier, unit price, validity, reason); the version history of an entry. A change of price is a new version, never an edit.
- **Assignments** of a list to a scope (tenant, store, terminal, customer segment) with priority and lock: list, create, retire with a reason.
- **Customer segments**: list, create, retire.
- **Overrides** (always time-boxed): the versions in force at an instant by presentation and scope, add one (fixed price, percent off or amount off, with reason and end date), and the history of an override.
- **Test a price**: the quote dry run, showing the chosen list, entry and override, the tax and the rounded result, with the decimals as the API returned them.
- **Presentation picker** shared by entries, overrides and the quote test (product search, then one of its presentations).
- **Navigation and placeholders**: Prices leaves the deferred list; the "later" page and the placeholder of the product detail are removed (the detail gets a link to the prices of the product instead).
- **Permissions in the master (small API change)**: `price.read`, `price.write` and `price.publish` are also granted to `tenant_admin`. Cost and audit stay out.
- **i18n** `es-CL` and `en`, and the rule that every amount, quantity and percentage travels as a string.
- **Release**: the console ships through the `catalogue-web` unit and the permission through `maestra`; `dealer` needs the repin procedure already used for barcodes.
- **A country profile in the release (found at rollout)**: creating a list in `qa` answered `COUNTRY_PROFILE_NOT_FOUND` because no profile was loaded in the database of `dealer` and the loader function reads its file from the package, which carried none. The master now ships the Chile profile (`CL` version 1, from the fixture values: CLP, no decimals, tax included, 19% VAT, line rounding half up) in a versioned file outside the test fixtures, and it is loaded into `dealer` with the loader function, first as a dry run.
- **Not changed**: the price API contract (`openapi/price.v1.yaml`), the price function, costs, the audit view, the terminal feed.

## Capabilities

### New Capabilities
- `console-price-lists`: list, create, edit, publish and retire price lists, and the page of one list.
- `console-price-entries`: the entries in force, adding a price version and the version history.
- `console-price-assignments-and-segments`: assignments of lists to scopes and customer segments.
- `console-price-overrides`: time-boxed overrides, their creation and history.
- `console-price-quote-test`: the quote dry run and the presentation picker it shares.
- `price-console-access`: which roles may read, write and publish prices, including the first administrator of a customer, and how the console and the navigation reflect it.
- `country-profile-availability`: the country profile ships in the release package and the loader function of a customer can load it.

### Modified Capabilities
<!-- None in openspec/specs: the capabilities this builds on (price-lists, price-entries, price-overrides, price-quote of pos-master-price-engine) are still change deltas that are not archived and keep their requirements. -->

## Impact

- `CC_SUIT_MAESTRA/frontend`: `src/app/features/prices/` (new), a presentation picker, `app.routes.ts`, the shell (`sections`, `deferred` becomes empty), the product detail (placeholder replaced by a link), `later/` removed, `catalogue/models.ts`, i18n catalogues, unit and e2e tests, `check-sources` (the price client rule goes).
- `CC_SUIT_MAESTRA/backend`: `src/auth/permissions.ts` and its test (the mapping of `tenant_admin`), and one API test.
- AWS (`qa`): none new. Two releases (`catalogue-web` and `maestra`) and the repin of `dealer`.
- Customers: users with only `tenant_admin` gain price read, write and publish in the master.
- `CC_SUIT_MAESTRA/backend`: a `profiles/` folder with `CL-v1.json`, the serverless package patterns, a test that validates every shipped profile, and the docs. `dealer` receives the profile with one loader invocation (append-only: a wrong value is corrected with a new version).
