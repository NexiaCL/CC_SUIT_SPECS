## Why

Creating a customer today only inserts a `pending` tenant and an activation request in `CC_SUIT_ADMIN`. Nothing creates
the customer's database, DNS, web console or services, and staff cannot see how far an AWS deployment got. Each new
customer therefore needs manual infrastructure work, and the customer model chosen for the business is isolation per
customer: its own database with an alias, its own subdomain, its own front and its own serverless services.

## What Changes

- **Provisioning run**: activating a tenant starts an ordered, idempotent, retryable run that builds the customer's
  environment in AWS. The tenant becomes `active` only when the run succeeds.
- **Database per customer**: one isolated PostgreSQL database per tenant, with a schema named after the tenant alias.
  The instance that hosts it is chosen by configuration (SSM), so several customers can share an instance and one
  database can later move to another instance by changing the host parameter only. A KMS key per tenant is reserved
  for per-customer encryption. Each unit's Liquibase changelog is applied to each tenant database.
- **DNS and endpoints per customer**: a Route53 hosted zone for `<alias>.nexia.cl`, delegated from the parent zone,
  with a wildcard certificate. Front, API Gateway custom domains and future names such as `pos.<alias>.nexia.cl` live
  under that zone, so each customer's DNS configuration is independent.
- **Per-customer stacks**: the tenant admin (web and API) and the Maestra services are deployed as independent stacks
  for each customer, from the CloudFormation and CodeBuild files already added to the consoles, with the tenant
  database parameters injected from SSM.
- **Progress visibility**: an API and a screen in the ADMIN web console show each step of the run (stage, status,
  times, error) so staff can follow the AWS deployment, and retry a failed step.
- **ADR-001 amended**: the default of one shared database with row-level security becomes database per tenant. Row-level
  security stays inside each tenant database as defence in depth. This is recorded in `design.md` and, at archive time,
  in `docs/pos-platform/02-technical-architecture.md`.
- **BREAKING**: tenant status gains `provisioning`; activation no longer completes in the same transaction.
  `tenant-activated` is emitted when the run succeeds.

Out of scope: moving existing shared-database data to tenant databases, encrypting data with the per-tenant key (only
the key is created and recorded), billing, the POS and MFL services (names are reserved only), multi-region.

## Capabilities

### New Capabilities

- `tenant-provisioning-run`: the run and its steps, trigger, idempotency, retry, activation gating, failure handling.
- `tenant-database-isolation`: database and schema per tenant, SSM configuration, roles, key, per-tenant migrations,
  fleet migration rollout, moving a database to another instance.
- `tenant-dns-and-endpoints`: hosted zone, delegation, certificates, endpoint naming, API custom domains.
- `tenant-stack-deployment`: per-customer deployment of the tenant admin and the Maestra services.
- `tenant-provisioning-progress`: progress API, retry action and the console screen.

### Modified Capabilities

None. `tenant-lifecycle`, `platform-events-k1` and `platform-audit` are still delta specs of the unarchived change
`pos-admin-tenant-lifecycle`, not main specs. The behaviour added to them here is stated in `tenant-provisioning-run`
and must be merged after that change is archived.

## Impact

- `CC_SUIT_ADMIN`: orchestrator, run tables (Liquibase), progress API, activation flow, ADMIN web console screen, IAM
  for the executor.
- `CC_SUIT_TENANT_ADMIN` and `CC_SUIT_MAESTRA`: per-tenant stage, configuration read from SSM, per-tenant deploy
  artifacts, migration entry point per tenant.
- `CC_INFRA`: parent hosted zone permissions and shared roles (to confirm).
- AWS: Route53, ACM, CloudFormation, CodeBuild, SSM, KMS, API Gateway, Lambda, RDS (instances assumed to exist).
- Documents: `docs/aws-deployment-and-liquibase.md`, `docs/pos-platform/02-technical-architecture.md` (ADR-001).
- Cost and operations: one stack and one database per customer; migrations run once per tenant database.
