## Why

The Maestra package that `tenant-provisioning-automation` deploys per customer cannot run in AWS. The configuration reader (`loadTenantEnvironment`) and the tenant seed (`bootstrapTenant`) exist and are tested, but nothing calls them: the handlers read `process.env` synchronously, there is no SSM adapter behind the `ParameterReader` port, the customer template carries neither the `database` and `utils` layers nor a VPC, and no function can write `tenant_ref` for a new customer. This is the Maestra half of OQ-14 of `tenant-provisioning-automation`; the tenant admin half follows as its own change. Task 15.1 (a QA customer) stays blocked until both exist.

## What Changes

- **New `SsmParameterReader`** (port `ParameterReader`): reads the parameters under a path with decryption, follows pagination, returns them by relative name. The AWS SDK client for SSM becomes a dependency of `backend/`.
- **Async start of every customer function**: `api`, `profileLoad` and `feedRetention` resolve their environment with `loadTenantEnvironment(process.env, reader, MAESTRA_ENVIRONMENT_SPEC)` once per cold start, before the runtime is composed. A failed start is dropped and retried on the next invocation (the existing `once` behavior). The local composition and `npm run dev` keep reading the environment directly.
- **New function `tenantBootstrap`** that runs `bootstrapTenant` with the consumer role. It is the only function of a customer stack that holds the consumer secret, so the `api` keeps its least-privilege role.
- **Customer template**: the release carries the two layers (`database`, `utils`) and the template references them by two new parameters; functions run outside the VPC (QA has no NAT and a public database), reach it over TLS, and get the SSM read permission on the paths of their customer and of the platform.
- **Release pipeline**: a push to the QA branch builds, runs the unit suite and publishes a complete release (functions, layers, template, changelog) to the release bucket with a version per commit. Nothing is published by hand. Delivers task 9.5.4 of `tenant-provisioning-automation` for Maestra.
- **Versions per unit** (decision of the user, 2026-12-12): each unit publishes under its own version and moves its own pointer `<unit>/latest.json`; ADMIN composes the newest complete version of each unit into a release manifest when a run starts, and the run pins the manifest id as its single release version.
- **Cross-repo (ADMIN)**: the release manifest and per-unit keys, the two layer parameters of the Maestra stack, the invocation of `tenantBootstrap` after the stack is created (step `maestra-services`), and the executor policy (layer read, one invoke, manifest write).
- **Not changed**: ports and behavior of the domain, the K1/K3 event queue (see Non-Goals in design), the tenant admin unit.

## Capabilities

### New Capabilities
- `maestra-tenant-runtime-config`: how a Maestra function of a customer finds its configuration (SSM adapter, once-per-cold-start load, fail-closed start, no value in any message).
- `maestra-tenant-bootstrap`: how a new customer receives its tenant partition (the dedicated function, its role, idempotence, how it is invoked and what its failure does to the run).
- `maestra-customer-release-package`: what the release of Maestra contains, how the QA pipeline produces it on every change, how a run composes the newest version of each unit into one pinned release, and what the customer template needs to run (layers, no VPC, TLS, parameters, permissions).

### Modified Capabilities
<!-- None: the behavior of the existing Maestra capabilities does not change. -->

## Impact

- Code (`CC_SUIT_MAESTRA/backend`): `src/config/` (new `ssm-parameter-reader.ts`), `src/handlers/` (`api.ts`, `profile-load.ts`, `feed-retention.ts`, new `tenant-bootstrap.ts`), `serverless.yml`, `deploy/release/customer-template*.ts`, `scripts/publish-release.ts` (layers in the release), new `deploy/release-pipeline/buildspec.release.yaml` and `template-release.yml` (the pipeline), `deploy/release/maestra-release-publication.ts`, `aws-cli-layers.ts` and `maestra-customer-template.ts`, `package.json` (`@aws-sdk/client-ssm`).
- Code (`CC_SUIT_ADMIN/backend`): `src/provisioning/release-layout.ts`, `release-catalogue.ts`, the stack steps and the changelog source, the step `maestra-services`, and `deploy/provisioning-executor.yml`.
- AWS: one CodeBuild project with its role and a source trigger, created once by hand; one layer version pair per release; one bootstrap invocation per customer; SSM reads at cold start.
- Not in this change: the tenant admin runtime (next change), the K1/K3 event queue of a customer, a VPC and private database for production, removing old layer versions, creating a real customer (task 15.1).
