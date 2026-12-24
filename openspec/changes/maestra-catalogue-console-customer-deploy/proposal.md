## Why

The catalogue console of the product master (`CC_SUIT_MAESTRA/frontend`: units, categories, attributes, products, presentations, tax assignment) is built and tested, but no customer gets it. The provisioning run deploys only the API of the master and the console of the tenant admin (`admin.<alias>.<base domain>`, stores and terminals), so in `qa` the master can be reached only through its API. The user needs to review the master in `qa` (2026-12-15) and a customer's catalogue must be managed from a browser, not with curl. Doing it per customer from the run keeps one rule: unit pipelines leave versions, ADMIN deploys them for each customer.

## What Changes

- **New release unit `catalogue-web`.** The pipeline of `CC_SUIT_MAESTRA` builds `frontend/` and publishes it to the release bucket (`catalogue-web/<version>/`: the site and the template) and moves its own `latest.json`, like the other units.
- **New provisioning step `catalogue-web`**, after `maestra-services` and before `smoke-checks`. It deploys one web stack per customer (`<alias>-<env>-catalogue-web`) at `catalogue.<alias>.<base domain>`, publishes the site, and writes the `config.json` of the customer (`apiBaseUrl` = `https://maestra.<alias>.<base domain>`, `issuerBaseUrl` = the identity origin).
- **Manifest compatibility.** A manifest names `catalogue-web` as an optional unit. The id of a manifest without it does not change, so the pins already written (for example the one of `dealer`) stay valid; the step fails with `catalogue_web_not_released` when the pinned release does not name the unit.
- **CORS follows the new origin.** The master API of the customer allows `https://admin.<alias>...` and `https://catalogue.<alias>...`, and the identity API of ADMIN (change `admin-dynamic-cors-for-customer-consoles`) allows both console hosts of an active customer.
- **Smoke check.** `smoke-checks` also checks that the catalogue console and its `config.json` answer 200.
- **Existing customers.** An active customer (`dealer`) gets the console by pinning a manifest that names the unit and running the new step once (procedure of the design, each write authorized by the user).
- **Not changed**: the console itself (no screen changes), the roles a user needs inside the catalogue (see Open Questions of the design), the tenant admin console and its release.

## Capabilities

### New Capabilities
- `customer-catalogue-console-deployment`: the release unit, the provisioning step, the host, the `config.json`, the CORS origins and the smoke check that give each customer its catalogue console.

### Modified Capabilities
<!-- None in openspec/specs: the capabilities this touches (tenant-provisioning-run, admin-customer-console-cors) are still change deltas that are not archived. The tasks of this change update them in place. -->

## Impact

- `CC_SUIT_ADMIN/backend`: `release-layout.ts` (optional unit, keys, required keys), `release-catalogue.ts` (manifest read), `stack-names.ts`, `endpoint-names.ts` (`catalogue` host), a new step in `steps/stack-steps.ts` and `steps.ts`, `steps/smoke-checks-step.ts`, the executor policy (`deploy/provisioning-executor.yml`, resources of the new stack), the CORS policy of `admin-dynamic-cors-for-customer-consoles`.
- `CC_SUIT_MAESTRA`: `backend/deploy/release-pipeline/*` (build and publish the console), `backend/deploy/release/*` (customer template with a second allowed origin), `frontend/` (a build that carries no URL already exists; the publish uses its `dist/web/browser`).
- AWS (`qa`): per customer one CloudFront distribution, one S3 bucket and one DNS alias. The wildcard certificate of the customer already covers the host. The identity API and the master API change their allowed origins.
- Customers: new ones get the console from the run; `dealer` needs the one-time procedure.
