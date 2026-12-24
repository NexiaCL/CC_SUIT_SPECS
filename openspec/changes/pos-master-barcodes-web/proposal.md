## Why

The barcode API of the product master (`pos-master-barcodes`: barcodes per presentation, scale patterns, settings and the resolution dry run) is built and complete, but the catalogue console shows Barcodes as a disabled "coming later" section, so nobody can register a code, define a scale pattern or test a scan without curl. A second gap hides behind it: the first administrator of a customer (`tenant_admin`) holds only catalogue permissions in the master, so every barcode route answers 403 for the user who is supposed to use the console. The user needs to review and operate barcodes in `qa` (2026-12-15); prices follow in `pos-master-prices-web`.

## What Changes

- **Barcodes of a presentation** inside the product detail: list (active, retired, all), register (symbology, raw code, optional store scope, primary, reason when it reassigns a retired code), retire (with reason), and the warnings the API returns (check digit, overlap).
- **A Barcodes section** (`/barcodes`) replacing the placeholder, with three tabs: **Scale patterns** (list by priority, create, edit, retire, overlaps), **Settings** (check digit policy, reuse cooling days, retired sale policy) and **Test a scan** (the resolution dry run with its result and events).
- **Navigation**: Barcodes leaves the deferred list of the shell; Prices stays deferred until its change.
- **Permissions in the master (small API change)**: `barcode.read` and `barcode.write` are also granted to `tenant_admin`; `barcode.reassign` stays with `tenant-owner`. The console shows write controls by role as it does for the catalogue and still handles a 403.
- **i18n** `es-CL` and `en`, with the existing key parity check; every code, quantity and tolerance travels as a string.
- **Release**: the console is a release unit already (`catalogue-web`); a push to `qa` of `CC_SUIT_MAESTRA` publishes it and a repin gives it to a customer. The permission change ships in the `maestra` unit.
- **Not changed**: the barcode API contract (`openapi/barcodes.v1.yaml`), the resolution algorithm, prices, costs, audit view, the terminal feed.

## Capabilities

### New Capabilities
- `console-barcodes`: list, register and retire the barcodes of a presentation from the product detail.
- `console-scale-patterns`: list, create, edit, retire and inspect the overlaps of the scale patterns.
- `console-barcode-settings-and-test`: read and change the barcode settings and run the resolution dry run.
- `barcode-console-access`: which roles may read and write barcodes, including the first administrator of a customer, and how the console reflects it.

### Modified Capabilities
<!-- None in openspec/specs: the capabilities this builds on (barcode-registry, barcode-scale-patterns, barcode-resolution of pos-master-barcodes) are still change deltas that are not archived and keep their requirements. -->

## Impact

- `CC_SUIT_MAESTRA/frontend`: `src/app/features/barcodes/` (new), the product detail (a Barcodes button per presentation that opens a dialog), `app.routes.ts`, the shell (`sections` and `deferred`), `catalogue/models.ts`, i18n catalogues, unit and e2e tests, `later` page only for prices.
- `CC_SUIT_MAESTRA/backend`: `src/auth/permissions.ts` and its test (the mapping of `tenant_admin`).
- AWS (`qa`): none new. Two releases: the console (`catalogue-web`) and the service (`maestra`); `dealer` needs the repin procedure of `maestra-catalogue-console-customer-deploy` (D7) to receive both.
- Customers: users with only `tenant_admin` gain barcode read and write in the master.
