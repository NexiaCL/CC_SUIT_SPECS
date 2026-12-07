# Product Master Catalogue Console (Angular): Units, Categories, Products, Presentations, Tax, Attributes

## Why

`pos-master-catalog-core` built the catalogue API of `CC_SUIT_MAESTRA` (units, categories, products, variants,
presentations, tax assignment, attribute definitions) with the pure domain library `@cc-suit/pos-domain`, and
closed its UI task as N/A ("the admin UI for the catalogue is a separate later change", OQ-C9). Decisions round 6
(2026-12-03) make every front end Angular 21 with Tailwind v4 and Vitest. Without a console a customer cannot
build a catalogue, and the base-quantity rules (V1 to V5) that protect the price engine are only visible through
curl errors. This change adds the catalogue console.

## What Changes

A new Angular 21 app in `CC_SUIT_MAESTRA/web/` (location justified in `design.md` W1), static build for S3 and
CloudFront later, API base URLs from a runtime `config.json`:

- **Sign-in** with K2 tenant tokens (alias, email, password), refresh, sign-out, guards.
- **Units of measure**: list, create (dimension, factor to reference, quantity scale), rename, retire; immutable fields shown read-only.
- **Categories**: tree view, create with parent and default tax category, rename, move, retire.
- **Products**: list with search and status filter, a guided create (product, default variant, base presentation of quantity 1), detail, edit, retire.
- **Variants**: add a variant with variation-axis attributes, edit, default variant rule.
- **Presentations**: add, edit, retire, with a **base quantity preview computed by the domain library** in the browser (the same function the master and terminals run), and the server's `GET /v1/presentations/{id}/base-quantity` for saved presentations; V2, V3, V4 explained in the form before the request.
- **Tax assignment**: assign a tax category per country with a start date, list assignments and see the effective tax at a date.
- **Attribute definitions** and the attribute values editor on product, variant and presentation.
- **Barcodes and Prices** appear as navigation sections marked "coming later", disabled, with no request, because their APIs (`pos-master-barcodes`, `pos-master-price-engine`) are being built now.
- Foundation (runtime config, i18n with Spanish es-CL by default and English keys, error mapping, loading, errors and disabled buttons per `uxRules`, accessibility), Vitest first, Playwright E2E for the main flow against the local backend, mandatory steps executed by the agent.

Out of scope: barcodes, prices, costs, audit view, the change feed, import, SAP adapter, store registry
administration (that is the tenant console; the master only reads its replica), user and role administration,
a change to the backend other than the `tenant_admin` role mapping of OQ-CW1 (other gaps are reported), infrastructure for S3 and CloudFront.

## Capabilities

### New Capabilities

- `console-foundation`: the `web/` app, runtime config, i18n, UX rules, accessibility, static build, isolation (same requirements as the other consoles, restated for this app).
- `catalogue-session`: tenant sign-in, refresh, guards, role-aware controls.
- `units-and-categories-ui`: units of measure and categories.
- `products-variants-presentations-ui`: products, variants, presentations, base quantity preview with the domain library.
- `tax-assignment-ui`: tax assignment and effective tax.
- `attribute-definitions-ui`: attribute definitions and the attribute values editor.
- `catalogue-navigation`: sections, deferred sections (barcodes, prices), deep links.

### Modified Capabilities

None.

## Impact

- **Target repo**: `../CC_SUIT_MAESTRA` (agent `cc-maestra-agent`), folder `web/`, branch `main`, feature branch `feature/pos-master-catalogue-web`.
- **Depends on**: `pos-master-catalog-core` (all routes below are on `main`), `pos-serverless-v3-alignment` (CORS; until then the local harness must allow `http://localhost:4202`), `pos-admin-tenant-lifecycle` (sign-in), and `pos-tenant-admin-console-web` for the canonical `core/` and `shared/ui/` copied in group 2. **Prerequisite for the E2E**: group M of `pos-serverless-v3-alignment` (today's dev server uses an in-memory stub key set, D10). **Blocking gap, resolved here**: the master did not grant the K2 role `tenant_admin` of the first administrator any catalogue permission (OQ-CW1). This change maps `tenant_admin` to `catalogue:read` and `catalogue:write` only, in `src/auth/permissions.ts` (task 3.0); the E2E uses a local fake issuer because the identity unit is not run.
- **Depended on by**: later console sections for barcodes and prices.
- **Contracts consumed**: K2 tenant token; the catalogue API (`openapi/master.v1.yaml`); the pure library `packages/domain`. None published.
- **Data**: none. E2E data is created through the API and removed with `db:reset`.
- **Shared files**: none of the byte-identical shared files of `scripts/check-shared-drift.sh` is edited. `packages/domain` is not edited.
