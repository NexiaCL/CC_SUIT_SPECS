## Context

- `POST /platform/tenants` (`CC_SUIT_ADMIN/src/tenants/create-tenant.ts`) creates a `pending` tenant and an `activate`
  change request. A second staff member approves it (`lifecycle.ts`), the status becomes `active` and the event
  `tenant-activated` goes to the outbox. Nothing else happens.
- ADR-001 in `docs/pos-platform/02-technical-architecture.md` recommends one shared database per unit with `tenant_id`
  and forced row-level security (RLS), with a hybrid option for silos on demand.
- Each unit has its own database today (`cc_admin`, tenant admin, Maestra) and runs Liquibase locally only.
- The consoles now carry `web/cloudformation/template.qa.yml` and `web/codebuild/buildspec.qa.yml` (GitHub through
  CodeConnections). They deploy one site per stack and take `config.json` and the CSP origins as parameters.
- Business decision (user, 2026-12-09): isolated PostgreSQL database per customer, named by alias; the instance is a
  configuration choice so a database can move by changing host credentials; a schema named by alias keeps data apart
  and allows per-customer encryption; each customer has its own front URL and serverless services under its own
  subdomain with its own Route53 zone (`comercialcastro.nexia.cl`, `lan.nexia.cl`, later `pos.comercialcastro.nexia.cl`);
  database configuration lives in SSM.

## Goals / Non-Goals

**Goals:**
- One staff action (create and activate) produces a working customer environment with no manual AWS work.
- Every step is visible, idempotent and retryable; a failure never leaves the tenant `active`.
- A tenant database can move to another instance by changing SSM parameters only.
- Each customer's DNS, certificate, stacks and database configuration are independent of other customers.

**Non-Goals:**
- Migrating data of existing pooled tenants (confirmed: there are none).
- Encrypting data with the per-tenant key. Only the key and its reference are provisioned.
- POS and MFL deployment. Their DNS names are reserved only.
- De-provisioning (delete customer) beyond marking the run and leaving resources. Decommission is a later change.

## Decisions

### D1. Database per tenant, schema named by alias, RLS kept inside

One database per customer, named `t_<alias>` with `-` replaced by `_`. Inside it, one schema per service that stores data
(the tenant admin and Maestra), named `<alias>_tenantadmin` and `<alias>_maestra` (alias with `_`), so the data of each
customer is told apart by the alias in the database and in every schema name. The alias is already restricted to
`[a-z0-9-]`, 3 to 40 characters, and is immutable once a run exists, so the mapping is injective. Each service has its
own roles limited to its own schema (see D10: `migrator` and `app`, plus the roles its own functions need), so the two
services stay separate inside the customer database. Tables keep `tenant_id` and forced RLS: the code of the services does not change and a connection bug still
cannot cross tenants. Alternatives: shared database with RLS (rejected by the business decision); one database per
customer and service (rejected by the business decision: one database per customer); schema-per-tenant in one shared
database (rejected: migration cost of a silo with the credential separation of a pool).

### D2. Tenant registry and SSM as the connection source

ADMIN keeps a `tenant_database` record per tenant and unit: instance key, database name, schema, SSM path prefix and
KMS key alias. Credentials are never stored in the record. Services read host, port, name, schema and the credentials
from SSM at cold start:

`/ccsuite/<env>/tenants/<alias>/<unit>/db/{host,port,name,schema}` (String) and `.../<role>-secret` for every role of the unit (D10; SecureString,
or a Secrets Manager ARN). Moving a database is: copy the data, change `host`, restart or wait for the cold start. An
instance catalogue (`/ccsuite/<env>/db-instances/<instance-key>/...`) lets the provisioning choose the instance by
configuration (default instance plus per-tenant override at creation).

### D10. Roles of each service and parameters of its changelog (found while building group 9)

The changelogs of the units were written for one shared database: they grant to roles with fixed names (`tadmin_app`,
`tadmin_relay`, `tadmin_enrol`; `maestra_app`, `maestra_consumer`, `maestra_retention`, `maestra_loader`) and to the schema `public`. Role names are global to a
PostgreSQL instance, so two customers on one instance cannot both own `tadmin_app`, and the grants of a changeset would
point at a role that does not exist in the new database. Decided: (1) each unit lists the roles it needs, and the step
`database` creates all of them per customer, named `<alias>_<unit>_<kind>` (alias with `_`), with a secret per role in SSM:

| Unit | Roles |
|---|---|
| `tenantadmin` | `migrator`, `app`, `relay`, `enrol` |
| `maestra` | `migrator`, `app`, `consumer`, `retention`, `loader` |

(2) The changelogs read the names of those roles and of the schema as Liquibase properties (`migratorRole`, `appRole`,
`relayRole`, `enrolRole`, `consumerRole`, `retentionRole`, `loaderRole`, `schemaName`) whose default values are the names of the shared database, so a database that
already applied them keeps the same checksums and the repositories still migrate their own local database unchanged. (3) The
runner passes the properties of the customer. (4) Each service reads the secret of every role it uses from SSM at cold
start and sets `search_path` to its schema. A role keeps the limits of the `app` role (no ownership, no superuser, no RLS
bypass); the other roles keep the narrow grants their changesets give them. The step `database` gives no default privilege
on tables: a new table is closed to every role but its owner until a changeset grants it, as in the shared database. The
migrator is named too, because the policies of a table with forced row-level security bind its owner. Alternatives: group roles with the fixed names
shared by an instance (rejected: privileges inherited by membership weaken the isolation between customers that this change
exists to give); stopping at the two roles of the first design (rejected: the services need the others).

### D3. Orchestrator in ADMIN, state in its database, executor behind a port

A `provisioning_run` (one per tenant attempt) with ordered `provisioning_step` rows lives in the ADMIN database, so the
web console reads progress from the system that owns the tenant. A worker (SQS-triggered Lambda) advances the run one
step at a time. Each step calls AWS through an `AwsProvisioner` port with a local fake adapter for tests; the real
adapter uses the AWS SDK. The worker records status before and after each call and every step is idempotent (checks for
the existing resource first). Alternative: AWS Step Functions (rejected for now: progress would live in AWS and the
console would need a second read path; may be adopted later behind the same port).

### D4. Step order

1. `reserve-names`: validate alias against reserved words, record planned names.
2. `dns-zone`: Route53 hosted zone `<alias>.nexia.cl`; NS delegation in the parent zone `nexia.cl`.
3. `certificates`: ACM wildcard `*.<alias>.nexia.cl` plus apex, DNS-validated, in `us-east-1` (CloudFront) and in the
   stack region (API Gateway).
4. `kms-key`: customer key with alias `alias/ccsuite/<alias>`.
5. `database`: create the database and schema, roles `migrator` and `app`, write SSM parameters.
6. `migrations`: Liquibase per unit against the tenant database (`schema,reference-data` contexts only).
7. `tenant-admin-api`: serverless stage `<alias>` of the tenant admin API with its API Gateway custom domain.
8. `tenant-admin-web`: web stack (`template.qa.yml`) served at `admin.<alias>.nexia.cl`.
9. `maestra-services`: serverless stage `<alias>` of the Maestra services with custom domain.
10. `smoke-checks`: HTTP checks of each endpoint and a database connectivity check.
11. `activate`: status to `active`, `tenant-activated` event, first administrator invitation (existing flow).

Steps 7 to 9 run after step 6. Steps 7 and 9 may run in parallel in a later version; the first version is sequential.

### D5. Activation gating and the `provisioning` state

Status becomes `pending` -> `provisioning` -> `active` (and `provisioning_failed` is not a status: the tenant stays
`provisioning` and the run is `failed`). The run starts when the activation request is approved. Reason: infrastructure
cost is spent only for approved customers. The invitation and the `tenant-activated` event move to the final step.

### D6. Endpoint naming

Front (tenant admin console): `admin.<alias>.nexia.cl` (decided; alias record to CloudFront). Tenant admin API:
`api.<alias>.nexia.cl`. Maestra: `maestra.<alias>.nexia.cl`. The zone apex `<alias>.nexia.cl` is left free for a future
customer-facing site. Reserved for later: `pos.<alias>.nexia.cl`, `mfl.<alias>.nexia.cl`. Reserved aliases that cannot be customers: `www`, `api`, `admin`, `pos`, `mfl`, `maestra`,
`status`, `mail`. The parent zone and domain are configuration (`nexia.cl` default).

### D7. Per-customer stacks

Stack names carry the alias (`<alias>-<env>-tenant-admin-web`, etc.). The existing web template takes the certificate
ARN created in step 3 and the alias `admin.<alias>.nexia.cl`. Services deploy with a serverless stage equal to the alias;
the stage resolves the SSM prefix of D2. Decided: the executor calls CloudFormation directly with the SDK (create or
update stack, wait, read outputs) and does not start CodeBuild projects. The services are packaged once per release by
their build and the package location is a parameter; the executor deploys the generated CloudFormation of that package
(Serverless `package` output) per customer. The web assets are published by the executor to the customer bucket after the
stack exists. The CodeBuild and CodePipeline files of the consoles stay for manual deployments.

Release bucket layout (task 7.0): `<unit>/<version>/package.zip` and `<unit>/<version>/template.json` (the template that
`serverless package` generates) for `tenant-admin-api` and `maestra`; `web/<version>/template.yml` (the repository file,
unchanged) and `web/<version>/site/` (the built console); `latest.json` at the root names the newest concrete version.
The version of a run (config `PROVISIONING_RELEASE_VERSION`, default `latest`) is resolved once, by `reserve-names`, and
pinned in SSM `release/version`; every later step reads the pin, so a release published during a run cannot split the
stacks of one customer across two versions. A version is complete only when every object above exists, and the build
updates `latest.json` last. A retry resumes from the failed step and keeps the pin; a new run resolves again.

Update (2026-12-13, change maestra-aws-runtime-adapters, design D9): the release is no longer one version shared by the three units, because each unit is built by the pipeline of its own repository. Each unit publishes under its own version and moves its own pointer `<unit>/latest.json`. When a run starts, `reserve-names` reads the three pointers, checks that each unit is complete and writes `release-manifests/m-<16 hex of a hash of the three versions>.json` (`{ "versions": { ... } }`); the id of the manifest is the single `release/version` that is pinned, and every key of a unit is built from the version the manifest names for it. A release version that is not a manifest id still means one version for every unit. Maestra also publishes `maestra/<version>/layers/{database,utils}.zip` and `maestra/<version>/layers.json` (`{ databaseLayerArn, utilsLayerArn }`), which the run passes to its stack as the parameters `DatabaseLayerArn` and `UtilsLayerArn`. The global `latest.json` of this paragraph is read by nothing any more; the publication of the tenant admin moves to the per-unit layout in its own change.

The changelog of a service is published with its release (task 7.5): `<unit>/<version>/changelog/` holds the folder
`db/changelog` of the repository (root file `db.changelog-root.yaml` and `changes/`), and a release without that root
file is incomplete. The database units `tenantadmin` and `maestra` map to the release units `tenant-admin-api` and
`maestra`. The runner downloads the folder, runs `liquibase update` with the password in the environment (never in the
arguments), keeps `DATABASECHANGELOG` in the schema of the service and maps a checksum validation failure to its own
error code. Where the binary comes from in the deployed stage is task 7.6 (OQ-8).

Liquibase versions (found while building task 7.5): the repository uses the image `liquibase/liquibase:4.29.2`, which
reads the credentials and the search path from `LIQUIBASE_*` environment variables, and the runner relies on that to keep
the password out of the arguments of the process. Older Community builds, such as the 4.10.0 a developer may have
installed with a package manager, ignore those variables, so the proof of task 7.5 runs the image
(`test-support/liquibase/liquibase-docker.sh`) and not the program of the machine.

Contract between the run and the templates (CloudFormation rejects a parameter the template does not declare, so the
lists are exact): a service stack receives `Stage` (the alias), `Environment`, `CodeBucket`, `CodeKey`, `DomainName`,
`CertificateArn` (regional), `HostedZoneId` and `CorsAllowedOrigin`; the web stack receives `NombreSistema` (the alias),
`Ambiente`, `SubDominioFrontend` (`admin.<alias>`), `Dominio`, `CertificadoAcmArn` (CloudFront), `ZonaHospedadaId`,
`CrearPipeline` (`false`), `ConfigJson` and `OrigenesConnectCsp`, and reports `SiteBucketName` and `DistributionId`. Every
stack is tagged `ccsuite:tenant`, `ccsuite:environment` and `ccsuite:unit`, which the executor policy (D9) conditions on.
`config.json` of the console is written by the run for the customer and is never taken from the release.

### D8. Progress and retry

The console polls `GET /platform/tenants/{id}/provisioning` every 5 seconds while the run is not terminal. A failed step
shows a sanitized error code and message, never a stack trace or secret. Staff with the permission can retry from the
failed step; completed steps are not repeated.

### D9. Executor permissions

The executor role is the most privileged principal of the platform. It is limited by a permission boundary and
resource-name conditions (`ccsuite-*`, `<alias>` prefixes), runs in its own Lambda, and every action is audited
(`platform_audit`) with the run and step ids.

Built in task 7.3 (`deploy/provisioning-executor.yml` of ADMIN): two roles and two boundaries. `ExecutorRole` (the worker
Lambda) reads the queue, keeps the run in SSM, creates keys, certificates and the customer zone, and asks CloudFormation
to do everything else; it may create, update or delete a stack only by passing `StackDeploymentRole`, and it holds no
right to create a Lambda, bucket, distribution or role. `StackDeploymentRole` (assumed by CloudFormation) creates the
customer resources, scoped to the names `*-<env>-*` and `*-<env>-site`, and may create a role only with the
`TenantRuntimeBoundary` (logs, `ssm` read of the tenants prefix, network interfaces). `ExecutorBoundary` caps both roles
and denies users, access keys, organization actions, changes to the boundaries and roles created without the runtime
boundary. Limits accepted and recorded: API Gateway, CloudFront and hosted-zone creation cannot be scoped by name in
IAM; a runtime role can read the parameters of every tenant of its environment (the template scopes it to its own
alias, the boundary cannot); the test checks the invariants of the document, not what AWS evaluates, so the deployed
roles are run through the policy simulator in task 15.1.

## Risks / Trade-offs

- [One database and two stacks per customer raise cost and the number of things to patch] -> fleet migration run with
  per-tenant results (see `tenant-database-isolation`), shared instances for small customers, instance catalogue.
- [Half-built environment after a failure] -> idempotent steps, retry from the failed step, tenant never `active`
  until `smoke-checks` pass, no automatic rollback of created resources in version 1.
- [Executor with broad IAM] -> permission boundary, naming conditions, separate role per step group, audit.
- [DNS delegation and certificate validation are slow (minutes)] -> steps wait with polling and a timeout; the screen
  shows `running` with elapsed time.
- [Services and web depend on SSM at cold start] -> cache for the container lifetime; a failed read fails fast with a
  clear error.
- [Alias is both customer identity and DNS label] -> immutable alias, reserved list, uniqueness already enforced.
- [Existing pooled design in other documents and code] -> ADR-001 amendment, shared-drift check unaffected because the
  data-access module keeps `tenant_id` and RLS.

## Migration Plan

1. Land the tables and the run engine behind a feature flag (`PROVISIONING_ENABLED`); with the flag off, activation
   behaves as today.
2. Provision one customer in QA end to end, review the progress screen, then enable the flag.
3. Rollback: turn the flag off; resources created by a run remain and are removed by hand (documented). Changesets are
   forward-only.

## Open Questions

- OQ-8 (found while building group 5): where does Liquibase run in the deployed stage? The executor is a Lambda and
  Liquibase needs a JVM. Candidates: a Lambda container image with a JRE and the Liquibase CLI that reads the unit
  changelog from the release bucket (keeps D7: no CodeBuild), or a CodeBuild project used only for migrations (reuses
  the buildspec of `docs/aws-deployment-and-liquibase.md`, adds one more AWS service to the executor). The code is
  behind the `MigrationRunner` port, so the choice does not change the step or its tests; it is task 7.5. Recommended:
  the Lambda container image, to keep one executor and one permission boundary.

- OQ-9 (resolved 2026-12-10): how is the invitation of the first administrator delivered from the deployed worker?
  Decided: by email through SES. `SesInvitationSender` sends a plain-text message in es-CL from the address
  `INVITATION_FROM_ADDRESS` (a verified SES identity) with a link `https://admin.<alias>.<base domain>/accept-invitation?token=...`
  and the expiry date, and nothing else; the executor policy allows `ses:SendEmail` from that address only. Without the
  address the worker keeps a sender that refuses (`UnconfiguredInvitationSender`), so no token is written anywhere and
  `invitation.send_failed` is audited. Still open outside the code: the verified identity and the exit of the SES
  sandbox (task 10.1), and the page `/accept-invitation` of the tenant console (task 9.7), which does not exist yet.

- OQ-10 (found while building task 9.5; resolved 2026-12-10, see Decisions below): the services have secrets besides the database. The tenant admin reads
  `PIN_HASH_KEY` and its id, `SOURCE_KEY_SECRET`, `K3_SERVICE_KEY` and `DEVICE_CREDENTIAL_DEV_KEY`, and `KEYSET_URL`;
  today they are resolved with `${ssm:}` when the stage is packaged and baked into the environment of the Lambda. A
  release is packaged once and deployed per customer, so they cannot be baked in. Which of them are per customer (the pin
  hash key should be, so a leak of one customer does not weaken another) and which are shared by the platform
  (`KEYSET_URL`, the service keys)? A per-customer value needs a step that generates it into SSM, like the database
  passwords; a shared one a path outside `/tenants/<alias>/`.
- OQ-11 (resolved 2026-12-10, see Decisions below): `tenant_ref`. The services of a customer work on rows that refer to `tenant_ref`, which today a K1 consumer
  creates from the event `tenant-activated`. In the database of a customer nobody creates it. Either the step `database`
  or `migrations` seeds the row of the customer, or the event reaches the consumer of that customer. The second needs
  the K1 transport: the relay of the platform has only the local publisher (`ADAPTERS=local`), and the tenant admin
  declares one SQS queue per stage (`k1QueueArn`) as the trigger of its consumer. Decide the transport first.
- OQ-12 (resolved 2026-12-10, see Decisions below): the shape of the template of a service. `serverless package` writes a template that cannot be deployed by
  the executor as it is: the execution role is named `<service>-<stage>-<region>-lambdaRole` and has no permission
  boundary (the executor policy only lets `*-<env>-*` roles with the tenant runtime boundary be created), it creates a
  deployment bucket the policy does not allow, its code location is a key that changes on each package, and the secrets
  of the stage are in its environment. Either the build post-processes the template (parameters for the code location, the
  role name and boundary, no deployment bucket, no secret), or each unit keeps a CloudFormation template written by hand.
- OQ-13 (resolved 2026-12-10 with OQ-12): the roles of the executor assume the units name their roles `<Stage>-<Environment>-...`; no unit does
  today, and the roles of `serverless.yml` are generated.

Decisions (2026-12-10):
- OQ-10: `PIN_HASH_KEY` and `SOURCE_KEY_SECRET` are per customer: a step of the run generates them into SSM under
  `/ccsuite/<env>/tenants/<alias>/<unit>/`, like the database passwords. `KEYSET_URL`, `K3_SERVICE_KEY` and
  `DEVICE_CREDENTIAL_DEV_KEY` are shared by the platform, in a path outside `/tenants/`. The services read both at cold start.
- OQ-11: `tenant_ref` is seeded as a row of the customer by the step `migrations` when it migrates the customer database.
  No per-customer K1 transport is needed for this; the relay stays local.
  Consequence found while building 9.12: the packaged template of the tenant admin has the function `k1Consumer` and an
  event source mapping to the queue `local-k1-events`, which does not exist in a customer account, so the template of
  a customer leaves both out.
- OQ-12 and OQ-13: the build runs `serverless package` and post-processes the template: parameters for the code
  location, role names `<Stage>-<Environment>-...` with the permission boundary, no deployment bucket, no secret in the
  environment. `serverless.yml` stays the single source; the result is checked against the executor policy.
  Found while proving it against the policy: the deployed stage runs with `ADAPTERS=aws` and enabled schedules (the
  local stage packages `local` and disabled), so the template of a customer sets both; and the two schedules of the
  tenant admin (K3 relay every minute, enrolment cleanup daily) are EventBridge rules, which the deployment role did
  not allow. Decided: `StackDeploymentRole` gets `events:PutRule`, `DeleteRule`, `DescribeRule`, `PutTargets`,
  `RemoveTargets` and `TagResource` on `rule/*-<Environment>-*` only (the rules keep the name CloudFormation generates,
  which starts with the stack name `<alias>-<env>-...`).


- OQ-14 (Maestra half resolved 2026-12-13 by the change `maestra-aws-runtime-adapters`: SSM adapter, per-function start, the function `tenantBootstrap`, layers in the release and a pipeline that publishes it; the tenant admin half: its release, layers and pipelines are delivered by `tenantadmin-release-pipeline` (2026-12-13); its AWS adapters were resolved 2026-12-15 by the change `tenantadmin-aws-runtime-adapters`: SSM start per function, the `aws` adapter set, the device credential closed with a 501 and the K3 relay off; the first customer, `dealer`, activated) (found while starting 9.2; resolved 2026-12-10: the AWS adapters are a separate change, not part of this spec): the services of a customer cannot run in a Lambda yet. The tenant admin
  refuses to start unless `ADAPTERS=local` (`assertLocalAdapters` in `src/handlers/runtime.ts`: "the AWS adapters are not
  built yet, no fallback to files"), and its local adapters write the K3 events and read the K1 events as JSON lines
  files (`jsonl-event-publisher.ts`, `jsonl-k1-event-source.ts`); the unit marks the AWS adapters as a later change
  (OQ-S9). Maestra guards on `STAGE=local` for its development server only. The template of a customer sets
  `ADAPTERS=aws`, so the tenant admin stops at start (fail closed) until those adapters exist. The reads from SSM of
  9.2 are necessary but do not make the service run by themselves.

Decision (2026-12-10, task 9.10): the secrets of each customer are generated by the step `database`, not by a new step:
a new step key touches the fixed list of steps, the tables, the progress screen and its translations, and the step
`database` already writes the parameters of the customer and is idempotent. The paths are `<unit>/secrets/` for the
customer and `/ccsuite/<env>/platform/<unit>/` for the shared values; the tenant runtime boundary only read `tenants/*`,
so it also gets read access to `platform/*` (read only, the executor boundary still denies writes outside its own
prefix).

- OQ-15 (found while giving the role its SSM permissions; closed for Maestra by decision of the user on 2026-12-12: QA has no NAT and a public database, so the customer functions run outside the VPC and reach it over TLS, see `maestra-aws-runtime-adapters` D7; a private network for production is a later change): the services reach their database inside a VPC (the
  boundary allows `ec2:*NetworkInterface` for a Lambda in a VPC), but the run passes no subnets or security groups, so
  the functions of the template of a customer have no `VpcConfig`. Either the template gets two more parameters the run
  fills from the platform configuration, or the instances are reachable without a VPC. To be decided with the change
  that builds the AWS adapters, since neither service can start before it.

- OQ-16 (found while starting 9.11; resolved 2026-12-10: candidate (a), a changeset of each unit in the context `tenant-seed`): seeding `tenant_ref` is not one insert. The two tables differ (tenant admin:
- OQ-17 (found 2026-12-15, when the first invitation of `dealer` could not be accepted): how the identity API learns the console origin of each customer. The CORS of the ADMIN API is a fixed list in API Gateway (`corsAllowedOrigins` of `params.<stage>.yml`) and HTTP API CORS documents no wildcard in the host part, so every new customer needs its origin added by hand and a pipeline run of ADMIN. Interim (task 10.19): list the origin of each customer in the stage params. Candidates for the real fix: CORS in the application over the console hosts of the active customers, or a same-origin route of the console of the customer to the identity API (no CORS). To decide in its own change before the second customer.
  `status`, `max_stores`, `entitlements_version`, `last_k1_version`, `event_seq`; Maestra: `entitlements` as jsonb,
  `activated_at`, `source_event_id`, and `tenant_change_counter` that references it), both have row-level security forced
  (the owner is bound too, so the tenant context must be set), and today each unit's K1 consumer decides what else an
  activation creates. Candidates: (a) an idempotent changeset in a context `tenant-seed` of each unit, which reads the
  tenant data as Liquibase properties the step `migrations` passes (the SQL stays in the unit that owns the tables; the
  coupling is the property names); (b) the step `migrations` inserts through the app role of each unit (ADMIN then knows
  both schemas). Recommended: (a). Needs the Compose database to prove, which was not running when this was found.
  Consequence found in the review of 9.4: Maestra also creates, per tenant, the units of measure from
  `unit_of_measure_template` (`seedUnitsForTenant`) and runs the partition hooks of its registry; the changeset of
  `tenant-seed` must give a new customer the same result, or the step must call that code, and a DB test must compare
  both.

  Changed 2026-12-11, after the first build: candidate (a) cannot reproduce the code of Maestra (the hooks of its
  `PartitionHookRegistry` are TypeScript and the registry is meant to grow), and the country profile version is pinned
  at activation, after the migrations. Decided: (c) the service seeds itself at its first start with its own K1 code.
  The run writes, under `/ccsuite/<env>/tenants/<alias>/<unit>/tenant/bootstrap`, a K1 envelope `tenant-activated`
  (the payload `activateTenant` builds: alias, country code, pinned profile version, entitlements and their version);
  at start the service feeds it to its existing consumer, which creates `tenant_ref` and runs its hooks, and does nothing
  when the row exists. Nothing new to maintain in two places, and a later K1 transport finds the row already there. The
  call from the start of each handler belongs to the change that builds the AWS adapters (OQ-14), like the SSM reads.

Decision (2026-12-10, task 9.5.3): the site of a release carries no `<meta http-equiv="Content-Security-Policy">`. The
console is built once for every customer, and its `index.html` has a policy with `connect-src` to `localhost`; the web
stack also sends the policy of the customer as a CloudFront response header, and a browser applies both, so the
customer API and the identity unit would be blocked by the meta. The release build removes the meta (`apply-csp.mjs
--strip`), the header stays the only policy, and the publication refuses an `index.html` that still has one.

Assumptions to confirm (2026-12-10, found while applying OQ-10 to MAESTRA): the rule of OQ-10 is applied to
Maestra by analogy. `FEED_TOKEN_KEY` is per customer; `K2_JWKS_URL`, `K2_ISSUER` and `FEED_SERVICE_KEY` are shared by the
platform. `EventConsumer` is left out of the template of a customer for the same reason as `K1Consumer` (its queue
`maestra-events` does not exist in a customer account). Repeated code: `customer-template.ts` is the same file in
two repositories; if a third unit needs it, add it to the shared set of `scripts/check-shared-drift.sh` (design D1).

Resolved (2026-12-09): OQ-4 the parent zone `nexia.cl` is in AWS account `077081954375`, the same account as the
platform and the GitHub connection, so the executor writes the delegation records with its own role and needs no
cross-account role (Route53 is global; `us-east-1` is the region of the certificates and the connection); OQ-7 a release
artifact bucket receives the service packages and the web assets from each unit's build, and the version is a parameter
of the run (bucket name and layout are detailed in group 7); OQ-1 one database per customer, schema per service named with the alias (D1); OQ-2 the executor
calls CloudFormation directly (D7); OQ-3 front at `admin.<alias>` (D6); OQ-5 no existing customer to migrate; OQ-6 the
run starts when the activation is approved (D5).

- **D-FLAG** (found 2026-12-14 when an accepted customer was activated without a run) `PROVISIONING_ENABLED` defaults to `false` and the API function of the deployed stage did not receive it, so approval activated the tenant directly: no run, no database, no stacks. Decision: the flag is the stage value `provisioningEnabled` (`false` in the defaults, `true` in `qa`) wired to the API function; a stage that does not provision keeps it off. A customer accepted before the flag was on stays `active` without a run: create a new one.
- **D-ENV** (found 2026-12-14 while checking the shared parameters) The environment ADMIN passes to its adapters (`PROVISIONING_ENVIRONMENT`) names the SSM prefix of everything a customer uses: `/ccsuite/<env>/tenants/<alias>/`, `/ccsuite/<env>/platform/<unit>/`, `/ccsuite/<env>/db-instances/<key>/`, and the `Environment` parameter of the customer stacks. `serverless/params.qa.yml` set it to `dev`, a copy of `params.dev.yml`, so a customer of the QA stage would have read `/ccsuite/dev/...`, where nothing exists. Decision: the value is the stage name for every AWS stage (`qa` in QA), so one stage has one prefix; the shared parameters created by `deploy:platform-parameters --stage qa` and the instance catalogue live under `/ccsuite/qa/`.
