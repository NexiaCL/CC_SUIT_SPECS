## Why

The POS terminal of a customer cannot sign in an operator or upload a sale: both go to the cloud sync service (`CC_SUIT_POS/services/sync`: the sync-v1 receiver of P12 and the operator directory of P05, including `GET /pos/v1/stores/{storeId}/operator-snapshot`), and that service exists only for the stages `local` and `dev`. No customer stack, release, pipeline or provisioning step deploys it. On 2026-12-21 the terminal of `dealer` enrolled against QA and then showed "Aún no hay operadores" because the address of the cloud sync service had no service behind it.

## What Changes

- **Customer runtime of the sync service.** Every function of a customer stack reads its configuration from SSM once per cold start (database host, port, name, app role and its secret, the K2 issuer and JWKS URL), the same way the tenant admin and the master do. `ADAPTERS=aws` is accepted; a missing or invalid value stops the start and names the parameter, never the value. The connection to the customer database uses TLS.
- **Database of the customer.** The sync service becomes a data unit (`possync`) of the customer database: its own schema and roles (migrator, app) created by the run, and its Liquibase changelog applied by the run. The changelog takes the schema and the role names as properties; their defaults are today's names, so the local stack and the branch server copy keep working unchanged.
- **Release unit `pos-sync`.** A pipeline on the `qa` branch of `CC_SUIT_POS` builds the bundle, runs the unit suite and publishes a complete release (package, customer template, changelog) under its own version and pointer `pos-sync/latest.json`. A red suite publishes nothing. **New branch**: `qa` in `CC_SUIT_POS`, created from the integration branch `factory/027-phase2-pos-and-signing`.
- **Customer template.** The API answers at `pos.<alias>.<base domain>` (a name the run already reserves), allows the origins of the terminal and of the tenant admin console, and keeps the schedule of the K5 relay disabled (it has no broker adapter yet and fails safe).
- **Cross-repo (`CC_SUIT_ADMIN`).** `pos-sync` is an optional unit of a release manifest, so the id of a manifest without it does not change and the pin of `dealer` stays valid. The run creates the `possync` schema and roles, runs its changelog, deploys the stack in a new step `pos-sync` (after `catalogue-web`, before `smoke-checks`) and checks `https://pos.<alias>.<base domain>/health`. The executor policy covers the new stack.
- **Existing customer.** `dealer` gets the service by pinning a manifest that names the unit and running the affected steps once, each AWS write authorized by the user.
- **Not changed**: the routes and behavior of the sync service and of the operator directory, the terminal code, the master (its own 401 on device tokens is a separate change), entering operators into the directory (a separate change), a VPC and a private database for production, the K5 broker.

## Capabilities

### New Capabilities
- `pos-sync-customer-runtime-config`: how a sync function of a customer finds its configuration (SSM, once per cold start, fail-closed start, no value in any message), the `aws` adapter set, TLS to the database, and the changelog properties that place its tables in the schema and roles of the customer.
- `pos-sync-customer-release-package`: what the `pos-sync` release contains, its version and pointer, the pipeline that produces it on the `qa` branch, and what the customer template provides (host, CORS origins, relay schedule disabled, permissions).
- `pos-sync-customer-provisioning`: how the provisioning run of ADMIN gives a customer the sync service (optional manifest unit, data unit, step order, smoke check, failure codes) and the one-time procedure for an active customer.

### Modified Capabilities
<!-- None in openspec/specs: tenant-provisioning-run and customer-catalogue-console-deployment are still change deltas that are not archived. The tasks of this change update the ADMIN side in place, as maestra-catalogue-console-customer-deploy did. -->

## Impact

- Code (`CC_SUIT_POS`): `services/sync/src/config/` (SSM reader and environment specification), `services/sync/src/handlers/` (async start), `services/sync/serverless.yml` and `params/` (stage of the release build), `services/sync/db/changelog/**` (schema and role properties), `packages/cloud-kit/src/db/` (TLS option of the pool), new `services/sync/deploy/release/` (customer template, publication) and `services/sync/deploy/release-pipeline/` (buildspec and pipeline template), `services/sync/README.md`.
- Code (`CC_SUIT_ADMIN/backend`): `database-naming.ts` (unit `possync`), `service-secrets.ts`, `release-layout.ts` and `release-catalogue.ts` (optional service unit), `endpoint-names.ts` (`pos` host), `stack-names.ts`, `steps.ts` and `steps/stack-steps.ts` (step `pos-sync`), `steps/smoke-checks-step.ts`, `platform-parameters.ts`, `deploy/provisioning-executor.yml`.
- AWS (`qa`, account 077081954375): one CodePipeline and CodeBuild project with its role, created once by hand; per customer one API stack, one custom domain and one DNS record; one schema and two roles in the customer database; SSM parameters under `/ccsuite/qa/platform/possync/` and `/ccsuite/qa/tenants/<alias>/possync/`.
- Terminal configuration: "Sincronización en la nube" of an enrolled terminal becomes `https://pos.<alias>.<base domain>`, and the terminal build must allow that origin in its CSP.
- Depends on: `pos-cloud-operator-directory` (P05) verified (its groups 5 to 7), the provisioning run of `tenant-provisioning-automation`, the release manifest of `maestra-aws-runtime-adapters`.
