## Why

The tenant admin API that `tenant-provisioning-automation` deploys for each customer cannot start in AWS: `assertLocalAdapters` (`src/handlers/runtime.ts`) refuses every start unless `ADAPTERS=local`, and the customer template sets `ADAPTERS=aws`. The first real run (customer `dealer`, 2026-12-14) built every stack and then failed its smoke check, because `/health` answers 500 (`ConfigurationError` in the log). It is the tenant admin half of OQ-14 of `tenant-provisioning-automation` (the Maestra half is `maestra-aws-runtime-adapters`) and the last thing between a run and an active customer (tasks 10.5, 12.2 and 15.1 of that change).

## What Changes

- **Customer start from SSM**: the `api` and `enrolmentCleanup` functions resolve their environment with `loadTenantEnvironment(process.env, reader, TENANT_ADMIN_ENVIRONMENT_SPEC)` once per cold start, before the container is composed. The loader and the specification already exist and are tested; what is missing is the SSM adapter behind the `ParameterReader` port (`SsmParameterReader`, the same shape as Maestra's) and the call.
- **`ADAPTERS=aws` accepted**: `assertLocalAdapters` becomes a selection of the adapter set. With `aws` the container is built from adapters that read no file and write no file; with `local` nothing changes; any other value is refused as today.
- **No silent fallback to a local fake in AWS**: `masterFeedOf` falls back to a JSON file when `MASTER_FEED_URL` is unset, and the device credential and issuer adapters are development ones keyed by `DEVICE_CREDENTIAL_DEV_KEY`, which a customer does not receive. In AWS each of them is either a real adapter or a closed one that refuses with a defined error; none reads a file or uses a development key (design D3 to D5).
- **K3 relay held back**: the relay publishes to a JSON lines file, which a Lambda cannot use. Until the delivery of K3 events is decided (OQ-1), the customer template keeps its schedule rule disabled instead of enabling a function that fails every minute.
- **Customer template and release**: the template keeps its contract; the schedule rule of the relay is the one edit. The tenant admin gets `@aws-sdk/client-ssm` as a dependency of `backend/` (it ships in the package, not in a layer).
- **Cross-repo**: none required in ADMIN for the first tranche: the SSM paths, the role permissions and the parameters are already written by the run. The smoke check and the activation are exercised by repeating the `dealer` run.
- **Not changed**: ports and behavior of the domain, the routes, the K1 bootstrap function (`bootstrapTenant` is called by the run, task 9.11.2, and is wired separately), the Maestra unit.

## Capabilities

### New Capabilities
- `tenantadmin-tenant-runtime-config`: how a tenant admin function of a customer finds its configuration (SSM adapter, once-per-cold-start load, fail-closed start, no value in any message) and which adapters `ADAPTERS=aws` selects.
- `tenantadmin-customer-runtime-health`: what a customer API must answer after the run deploys it (`/health` 200, the endpoints that need an adapter that does not exist yet fail closed, the relay is off), as the smoke check and activation of `tenant-provisioning-automation` need.

### Modified Capabilities
<!-- None: no requirement of an existing tenant admin capability changes; the AWS adapter set is new behavior. -->

## Impact

- Code (`CC_SUIT_TENANT_ADMIN/backend`): `src/config/` (new `ssm-parameter-reader.ts`), `src/handlers/` (`runtime.ts`, `api.ts`, `enrolment-cleanup.ts`, new `tenant-start.ts`), `src/app/compose.ts` (adapter selection), `src/adapters/` (closed device credential, issuer and master feed adapters), `deploy/release/customer-template.ts` (relay rule), `package.json` (`@aws-sdk/client-ssm`).
- AWS: none created by hand; SSM reads at cold start through the role the customer template already has.
- Not in this change: the delivery of K3 events to a consumer, the real device credential and issuer (K2 extension, OQ-K2 and OQ-T2), the K1 consumer in a customer stack, a VPC for production, creating more customers.
