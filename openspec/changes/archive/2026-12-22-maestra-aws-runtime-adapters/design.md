## Context

`tenant-provisioning-automation` deploys, per customer, a stack of Maestra built from one release package (`backend/deploy/release/customer-template.ts` turns the `serverless package` template into the customer one). The pieces that let a function find its configuration were built and tested in isolation: `loadTenantEnvironment` and `MAESTRA_ENVIRONMENT_SPEC` (`src/config/`), and `bootstrapTenant` (`src/tenants/`). What was left to this change (OQ-14 of that design) is wiring them to AWS.

State found on 2026-12-12 in `CC_SUIT_MAESTRA/backend`:

- Nothing outside tests calls `loadTenantEnvironment` or `bootstrapTenant`, and `@aws-sdk/client-ssm` is not a dependency: there is no adapter for the `ParameterReader` port.
- `composeApi(env)` and `composeConsumer(env)` are synchronous over an `env` they receive as a parameter, so they do not need to change: the handler can hand them the resolved environment. `createApiHandler(startRuntime, log)` already takes an async start, memoized with `once` and dropped when it rejects, which is the retry behavior the spec asks for.
- The customer template already sets `TENANT_ALIAS` and `ENVIRONMENT` on every function (`customer-template.ts`), and removes `EventConsumer`, so a customer stack has no K1/K3 queue consumer.
- The template is packaged with the `local` stage, whose `layerArns` is `[]`. The handlers import `database` and `utils` as layers, so a packaged function fails at import (OQ-M4).
- The QA stage of ADMIN has no NAT and a publicly reachable PostgreSQL instance with TLS (`BDPublica=true`, its decision D13); its builds run outside the VPC. The bucket of the releases is published at `/ccsuite/<env>/admin/provisioning-release-bucket`. ADMIN already has a pipeline pattern (CodeBuild projects from `backend/codebuild/*.yaml`, created by `cloudformation/template-qa.yml`); Maestra has none yet.
- The consumer role is optional in the environment spec. The only code that writes `tenant_ref` is the consumer (`applyEvent` through `PgUnitOfWork`), and the `api` function has the app role only.

Reference: `admin-api-aws-adapters` did the same job for the ADMIN API (two compositions, a guard per mode). Maestra has no `ADAPTERS` guard (its only guard is `assertLocalStage`, for the development server), so this change does not need a second composition.

No AWS credentials are valid in this workspace (`aws sts get-caller-identity` fails). Nothing here is deployed or run against AWS; adapters are tested with fake clients, and the template with its generated JSON.

## Goals / Non-Goals

**Goals:**
- A Maestra function of a customer starts in a Lambda with only its own code, the two layers and the SSM parameters the run wrote.
- A new customer receives its tenant partition without a second source of truth for how it is created.
- Least privilege: the `api` never holds the consumer secret.
- The contract between the run and the template stays exact (no undeclared parameter).
- Every change of the QA branch yields a new complete release (functions, layers, template, changelog) with no manual step (task 9.5.4 of `tenant-provisioning-automation` is delivered here for Maestra).

**Non-Goals:**
- Delivery of K1 and K3 events into a customer stack (a queue, a subscription, `eventConsumer` back in the template). K1 `tenant-activated` is covered by the bootstrap; store events (K3) come from the tenant admin and are decided in the tenant admin change (D6).
- The tenant admin unit (next change).
- A VPC for the functions of a customer and a private database: QA has no NAT (decision of the user, 2026-12-12), so the functions run outside the VPC and reach the public instance over TLS. A private network for production is a later change.
- Creating real resources for a customer (tasks 15.1, 15.2).

## Decisions

### D1. One shared start for the three functions, built from the existing pieces
A small module `src/handlers/tenant-start.ts` exports `resolveEnvironment(env, reader?)`: with no `TENANT_ALIAS` it returns `env` untouched and creates no client; otherwise it calls `loadTenantEnvironment(env, reader ?? new SsmParameterReader(...), MAESTRA_ENVIRONMENT_SPEC)`. `api`, `profileLoad`, `feedRetention` and `tenantBootstrap` call it inside their memoized start. Rejected: calling SSM from `composeApi`, because the composition would become async and every test and `npm run dev` would change for no gain.

Each function passes its own specification (`MAESTRA_API_SPEC`, `maestraJobSpec('consumer' | 'retention' | 'loader')`), because `loadTenantEnvironment` loads every role whose secret exists: with the whole specification the `api` would hold the consumer credentials in its process. The specifications are subsets, and a test shows that together they cover the whole one.

### D2. `SsmParameterReader` is a thin adapter over `GetParametersByPath`
Recursive, `WithDecryption: true`, paginated with `NextToken`, names returned relative to the requested path (the contract the tests of `loadTenantEnvironment` already use). It takes the SSM client as a constructor parameter, like the ADMIN adapters, so tests pass a fake. Errors are rewrapped with the path and without the SDK message (an SDK message may quote a name or a value). `src/config/` holds it, beside the port.

### D3. The bootstrap is its own function with the consumer role (accepted by the user, 2026-12-12)
`bootstrapTenant` needs `ConsumerDeps`, which means a connection with the consumer role. Putting it in the `api` start would hand the consumer secret to the function that takes every internet request, and the consumer role can write the catalogue partition. A function `tenantBootstrap` (no HTTP event) holds that role and nothing else, and has the VPC and SSM read permission. It is idempotent by design (`applyEvent` remembers the event), so a retry is safe.

Rejected: seeding at the first start of the `api` (what OQ-16 first described), for the privilege reason above; and a lazy fallback in `profileLoad` (it would couple a country-profile loader to the customer lifecycle).

### D4. The run invokes the bootstrap, and a failure fails the step
The executor already creates the Maestra stack in step `maestra-services` and reads its outputs. After the stack is `CREATE_COMPLETE` it invokes `tenantBootstrap` (`RequestResponse`), reads the outcome, and treats `absent` or a function error as a failure of the step: activating a customer whose Maestra has no `tenant_ref` would make every request fail later and far from the cause. The function name is derived from the naming contract of the customer template, `<alias>-<env>-tenantBootstrap`, so no stack output is read. The role of the executor gets one statement for `lambda:InvokeFunction` on `*-<env>-tenantBootstrap` only, and one to write `release-manifests/*` in the release bucket (D9).

### D5. Layers travel with the release; the template takes ARNs as parameters
A layer is a version-pinned resource that must exist before the stack, and its ARN changes with each publication. The release therefore uploads `maestra/<version>/layers/{database,utils}.zip` (D7 of `tenant-provisioning-automation` already pins the version per run). The same publication publishes a layer version for each (`aws lambda publish-layer-version`) and writes the two ARNs to `maestra/<version>/layers.json`; the run reads that file and passes `DatabaseLayerArn` and `UtilsLayerArn`. Rejected: building the layers into the function package (breaks the layer standard of `backend-standards_v2`), and one global layer ARN in SSM (a release published during a run would split it, which the pin exists to prevent).

### D8. A pipeline publishes every release (decision of the user, 2026-12-12)
Nobody runs `release:publish` by hand. A push to the QA branch of `CC_SUIT_MAESTRA` starts a CodeBuild project (outside the VPC, as the ADMIN builds do) whose buildspec `backend/deploy/release-pipeline/buildspec.release.yaml` installs with `npm ci`, runs the unit suite, then runs `release:publish` with the bucket read from `/ccsuite/<env>/admin/provisioning-release-bucket`. The project and its role live in `backend/deploy/release-pipeline/template-release.yml`, created once by hand like ADMIN's stack, and later runs are pipeline runs.

The version is `<UTC yyyymmddThhmmss>-<sha7>`: it sorts by time, names the commit and never repeats. It is the version of the Maestra unit alone (D9). The pointer of the unit, `maestra/latest.json`, is the last write, so a failed build never moves it, and a customer created while a build runs gets the previous complete release of the unit. The role may write only under `maestra/` in the bucket, publish versions of layers named `ccsuite-<env>-maestra-*` and read that one SSM parameter. Layer versions accumulate with every release; removing old ones is a separate housekeeping task, not part of this change.

Rejected: a CodePipeline with an approval stage (the QA branch is the approval; production gets one in its own change); publishing from the ADMIN stack (couples the release of Maestra to the deploy of ADMIN).

### D9. Versions per unit, composed into a release by a manifest (decision of the user, 2026-12-12)
Today ADMIN needs one version that exists at once in `tenant-admin-api`, `maestra` and `web`, and moves one `latest.json` only when all three are complete. With one pipeline per repository that shared version cannot be produced. The user chose a version per unit:

- Each pipeline publishes its unit under its own version and moves `<unit>/latest.json` (`{ "version": "<v>" }`) after the unit's own objects are complete. One writer per key, so no race between repositories.
- When a run starts (`reserve-names`), ADMIN reads the pointer of every unit, checks that each unit is complete, and writes `release-manifests/<id>.json` with the three versions. The id is `m-` plus the first 16 hex characters of a hash of the three versions, so the same combination always gets the same id and writing it twice is harmless. The id is a valid release version, so the pinned `release/version` and the column `release_version` stay one token and the audit, the fleet migration and the progress screen do not change.
- The places that build an object key of a unit (`releaseKeys(unit, release)` in the stack steps and in the changelog source) ask the manifest for the version of that unit. An id that is not a manifest is read as one version for every unit, so a run pinned by hand to a concrete version, and the existing tests, keep working.
- A retry keeps the pin and so the manifest: a release published during a run cannot split the stacks of one customer, the property the pin exists for.

Rejected: one orchestrator pipeline that builds the three repositories under a shared version (a new moving part triggered by every repository); and storing three versions in `release_version` (changes the column, the audit and the fleet migration). The tenant admin publication moves to the same per-unit layout in its own change; until then ADMIN reads its unit from the pointer it writes.

### D6. Store events: out of this change, decided with the tenant admin
In ADMIN, K1 events go to an SNS FIFO topic. A customer's Maestra needs two kinds of events: `tenant-activated` (K1, covered by the bootstrap and the activation) and store changes from the tenant admin (K3). Both could reach a per-customer SQS queue subscribed to a topic, but the K3 side is produced by the tenant admin, whose adapters are the next change, and the shape of the transport should be one decision for both. Until then a customer's Maestra has its partition and serves its API, and the store registry stays empty. This is recorded as the one thing the first QA customer will not do.

### D7. Layers, TLS and permissions in the template post-processor
`customer-template.ts` already rewrites names, removes functions and adds environment variables. It gains: the two layer parameters; `Layers` on every function; the variables `PGSSLMODE=require` and `NODE_EXTRA_CA_CERTS=/var/runtime/ca-cert.pem` that ADMIN already sets for its own functions (the `pg` driver reads them, RDS refuses a connection without TLS); removal of any `VpcConfig` the packaged template carries, since the customer functions run outside the VPC (QA has no NAT and the database is public: a function inside the VPC would reach neither SSM nor the internet); and, the SSM read permission already exists in the generic template (`tenants/<alias>/*` and `platform/*`, plus decryption through SSM), so it is only checked here. These Maestra-only changes live in `deploy/release/maestra-customer-template.ts`, which wraps `toCustomerTemplate`, so the file shared with the tenant admin does not change. Creating a function that references a layer also needs `lambda:GetLayerVersion` in the policy of the deployment role (ADMIN, statement `LayersOfTheRelease`, layers named `ccsuite-<env>-*`). Tests assert the generated JSON, not what AWS evaluates (the same limit the executor policy tests accepted in D9).

The source `serverless.yml` keeps its `vpc:` blocks for the stage that deploys Maestra's own stack on ADMIN's instance; only the customer template drops them. A customer function outside the VPC has no fixed egress address, so the security group of the instance cannot allow only the functions: it relies on the TLS and the role passwords until a private network exists.

## Risks / Trade-offs

- [Cold start gets slower: three SSM reads in parallel before the pool is created] → one read per container, reused; measured in the QA customer (task 15.1), not guessed.
- [The database is reachable from the internet in QA and the functions have no fixed address] → accepted by ADMIN's D13; mitigated by TLS (`PGSSLMODE=require`), per-role passwords generated per customer, and RLS inside the database. A production network is a later change.
- [A release is built on every push, even a broken one] → the build runs the unit suite before publishing and `latest.json` moves last, so only a complete, green release becomes the newest.
- [Layer versions pile up, one pair per release] → noted, handled by a housekeeping task outside this change.
- [The bootstrap is a second entry point that writes to the catalogue partition] → it is the consumer code path (`applyEvent`) with the consumer role, idempotent, invoked only by the executor boundary statement.
- [The executor change is outside the repo of this unit] → kept to two edits (parameters and one invoke), each with its own test and its own task, done in `CC_SUIT_ADMIN` by `cc-admin-agent`.
- [Nothing can be verified against AWS today] → every adapter and the template are proved with fakes and generated JSON; the real check is task 15.1.

## Migration Plan

1. Land the adapter, the shared start and `tenantBootstrap` (no template change): the local stage and all tests keep passing.
2. Land the release (layers), the template changes and the pipeline definition (`template-release.yml`, `buildspec.release.yaml`).
3. Land the executor changes in ADMIN.
4. Create the release pipeline stack in QA once by hand (needs the user: it creates AWS resources), push, and check that a complete release appears in the bucket.
5. Create the QA customer (task 15.1), with explicit approval, since it creates real AWS resources.

Rollback: nothing is deployed by this change; reverting the commits restores the previous behavior. The pipeline stack, once created, is deleted like any stack.

## Decisions taken by the user (2026-12-12)

- **OQ-MA1** accepted: the dedicated `tenantBootstrap` function, invoked by the executor (D3, D4).
- **OQ-MA2** a pipeline publishes layers and the package to the bucket on every change of the QA branch, so each change yields a new version of the platform (D8).
- **OQ-MA3** the QA VPC has no NAT, so the customer functions run without a VPC for now (D7, Non-Goals).

## Open Questions

- **OQ-MA5** `ssm:GetParametersByPath` is authorized on the path, not on each parameter, so the IAM role of a function can read every role secret under `<alias>/maestra/db/` even though its process only loads its own. Separating them at IAM level needs the role secrets under one path per role, which is written by the step `database` of ADMIN. Recommended: a follow-up change in ADMIN; this change relies on the database roles themselves (each credential can only do what its role can) and on the in-process specification.
- **OQ-MA4** Which branch name triggers the pipeline in `CC_SUIT_MAESTRA` (ADMIN uses `qa`)? The default is `qa`; confirm before task 5.5.
