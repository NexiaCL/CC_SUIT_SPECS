# AWS deployment of the web consoles and database migrations with Liquibase

Applies to `CC_SUIT_ADMIN` and `CC_SUIT_TENANT_ADMIN` (the two Angular consoles that exist today). Each repo carries
its own copy of the deployment files under `web/`.

| File                                 | Purpose                                                              |
| ------------------------------------ | -------------------------------------------------------------------- |
| `web/cloudformation/template.qa.yml` | Stack: private S3 bucket, CloudFront with OAC, pipeline, CodeBuild   |
| `web/codebuild/buildspec.qa.yml`     | Build the console, write `config.json`, sync to S3, invalidate cache |

Status: the templates are written but have not been deployed or linted yet. Run the lint in section 2 before the first
deploy.

## 1. How the pieces fit

```
GitHub (branch develop, via CodeConnections) -> CodePipeline -> CodeBuild (npm run build, aws s3 sync) -> S3 (private) -> CloudFront -> users
```

- The Angular build is environment free. The only per-environment file is `config.json` (API URLs), which the
  buildspec writes from the stack parameter `ConfigJson` before the build.
- The CSP comes from two places that must agree: the `connect-src` origins in the stack parameter
  `OrigenesConnectCsp` (CloudFront response header) and the policy that `apply-csp` writes into `index.html`.
- The database is not part of the front stack. Schema changes travel through Liquibase (section 6).

### Order of a release that changes the schema

1. Apply the Liquibase changesets (section 6).
2. Deploy the backend (Serverless) that uses them.
3. Deploy the front (push to the pipeline branch).

Changesets must stay backward compatible with the previous backend version (add columns as nullable, drop only after
the release that stopped using them), because step 1 runs before step 2.

## 2. Prerequisites

- AWS CLI v2 with a profile for the target account (`aws sts get-caller-identity` shows the right account).
- An ACM certificate in `us-east-1` that covers the alias, for example `admin-qa.nexia.cl`. The template default is the
  certificate already used by the Castro QA front; override `CertificadoAcmArn` if it does not cover your alias.
- The GitHub repo with the console source on the branch given in `RamaFrontend` (default `develop`), and the
  CodeConnections connection to GitHub in status `Available` (the template default is
  `arn:aws:codeconnections:us-east-1:077081954375:connection/676c383e-7753-46f2-9201-f60c2cb95e34`). The connection
  lives in `us-east-1`, so deploy the stack in `us-east-1` and make sure the GitHub app has access to the repo.
- Control of the DNS zone to create one `CNAME` record.
- The real API origins of the environment (identity, API). Nothing in the repo invents them.

Lint the template before deploying:

```bash
cd CC_SUIT_ADMIN/frontend     # or CC_SUIT_TENANT_ADMIN/frontend
aws cloudformation validate-template --template-body file://cloudformation/template.qa.yml
# optional, stricter: pip install cfn-lint && cfn-lint cloudformation/template.qa.yml
```

## 3. First deployment of a console (once per environment)

Parameters:

| Parameter             | Example (ADMIN)                                                          | Notes                                                      |
| --------------------- | ------------------------------------------------------------------------ | ---------------------------------------------------------- |
| `NombreSistema`       | `ccadmin`                                                                | Max 30 chars. Prefix of bucket and role names (lowercase). |
| `Ambiente`            | `qa`                                                                     | `local`, `dev`, `qa`, `prod`                               |
| `RepositorioFrontend` | `<github-owner>/cc-suit-admin`                                           | GitHub `owner/repo`                                        |
| `ConexionGithubArn`   | (default: the CodeConnections ARN above)                                 | Override only for another connection                       |
| `RamaFrontend`        | `develop`                                                                |                                                            |
| `RutaWeb`             | `web`                                                                    | Folder with `package.json`                                 |
| `SubDominioFrontend`  | `admin-qa`                                                               | Alias becomes `admin-qa.nexia.cl`                          |
| `ConfigJson`          | `{"apiBaseUrl":"https://api-admin-qa.nexia.cl","defaultLocale":"es-CL"}` | One line. ADMIN keys: `apiBaseUrl`, `defaultLocale`.       |
| `OrigenesConnectCsp`  | `https://api-admin-qa.nexia.cl`                                          | Space-separated https origins                              |

TENANT_ADMIN keys for `ConfigJson`: `issuerBaseUrl`, `apiBaseUrl`, `defaultLocale`, `fleetRefreshSeconds`; list both
origins in `OrigenesConnectCsp`. The build rejects a `config.json` that points to `localhost`.

Create the stack (the stack name becomes part of the pipeline and project names):

```bash
aws cloudformation deploy \
  --stack-name ccadmin-qa-web \
  --template-file cloudformation/template.qa.yml \
  --capabilities CAPABILITY_NAMED_IAM \
  --parameter-overrides \
      NombreSistema=ccadmin Ambiente=qa RepositorioFrontend=<github-owner>/cc-suit-admin \
      SubDominioFrontend=admin-qa \
      ConfigJson='{"apiBaseUrl":"https://api-admin-qa.nexia.cl","defaultLocale":"es-CL"}' \
      OrigenesConnectCsp='https://api-admin-qa.nexia.cl'
```

`CAPABILITY_NAMED_IAM` is required because the template names its IAM roles.

Then:

1. Read the outputs: `aws cloudformation describe-stacks --stack-name ccadmin-qa-web --query "Stacks[0].Outputs"`.
2. Create the DNS record `admin-qa.nexia.cl CNAME <CloudFrontDomain output>`.
3. The pipeline starts by itself on the first commit it sees. Open CodePipeline (`ccadmin-qa-web-qa-pipe-frontend`) and
   confirm the stages `Fuentes` and `Deploy` are green. A failure in `Deploy` shows its log in the CodeBuild project.
4. Verify (section 4).

## 4. Verification after a deploy

```bash
curl -sI https://admin-qa.nexia.cl/ | grep -i "content-security-policy\|x-frame-options\|strict-transport"
curl -sI https://admin-qa.nexia.cl/config.json | grep -i "cache-control"      # no-cache
curl -s  https://admin-qa.nexia.cl/config.json                                # the environment values
curl -sI https://admin-qa.nexia.cl/stores/any-id | head -1                    # 200: deep link falls back to index.html
```

Open the console in a browser: the network tab must show requests to the configured API origin, with no CSP
violations in the console.

## 5. Day-to-day front deploy

Push to the pipeline branch. CodeBuild runs `npm ci` (or `npm install` when there is no lock file; ADMIN has none
today), writes `config.json`, runs `npm run build`, syncs the hashed bundles with a one-year immutable cache, uploads
`config.json` and `index.html` last with `no-cache`, and invalidates `/index.html` and `/config.json`.

To change only an API URL: update the stack parameters (`aws cloudformation deploy` with the new `ConfigJson` and
`OrigenesConnectCsp`) and re-run the pipeline (`aws codepipeline start-pipeline-execution --name <pipeline>`).

Front rollback: revert the commit on the branch and let the pipeline run again. The previous bundles are replaced by
`sync --delete`, so there is no copy to restore from S3.

Known limit: CloudFront error responses are global, so a missing bundle also answers `200 index.html` instead of 404.
The consoles' README asks to keep assets as 404; CloudFront cannot do that with one distribution.

## 6. Database changes with Liquibase

### 6.1 What exists today

| Unit                            | Database   | Changelog                             | Run                                       |
| ------------------------------- | ---------- | ------------------------------------- | ----------------------------------------- |
| `CC_SUIT_ADMIN`                 | PostgreSQL | `db/changelog/db.changelog-root.yaml` | `npm run db:migrate` (Docker, local only) |
| `CC_SUIT_TENANT_ADMIN`          | PostgreSQL | `db/changelog/...` (same layout)      | same                                      |
| `16-CC_SUITE_SERVICES` (legacy) | MySQL      | `*.script.sql` per database           | `codebuild/buildspec.liquibase.yml`       |

The two PostgreSQL units only have a local runner today. No AWS pipeline applies their changesets yet, and the repos
do not define the PostgreSQL instance (RDS or other). Section 6.4 is therefore a proposal that follows the legacy
pattern, not something already deployed. Confirm the target instance before adopting it.

### 6.2 Author a change (always the same, local first)

1. Create `db/changelog/changes/NNNN-slug.sql`, with gapless numbering (the root changelog uses `includeAll`,
   alphabetical).
2. A changeset with a `$$` function body needs `splitStatements:false`; avoid JDBC placeholders in the SQL.
3. Never edit a changeset that already ran anywhere: Liquibase stores a checksum and will fail. Fix forward with a
   new changeset. No manual DDL in any environment.
4. Verify locally: `npm run db:up && npm run db:migrate && npm run verify`. `check:changelog` runs inside `verify`.
5. Commit the changeset together with the code that needs it.

### 6.3 Rules for AWS

- Run as the migrator role (`admin_migrator` for ADMIN), which owns the schema. The application role must never run
  migrations, and the test that proves it is refused already exists.
- Contexts: `schema,reference-data` only. `test-seed` must never reach a deployed database.
- Connect to the database directly, not through PgBouncer: DDL over a transaction-mode pooler is not reliable.
- Credentials come from SSM Parameter Store (`SecureString`) or Secrets Manager. Never in the repo or in a buildspec.
- Before applying, preview with `liquibase status --verbose` and `liquibase update-sql`. Keep the output with the
  release.
- Rollback is forward-only: a new changeset that reverses the change. Take an RDS snapshot before any release that
  drops or rewrites data.

### 6.4 Proposed CodeBuild step (not yet created)

Modelled on `16-CC_SUITE_SERVICES/codebuild/buildspec.liquibase.yml`, adapted to PostgreSQL and to the Liquibase
version the repos already use (4.29.2). The CodeBuild project must run inside the VPC that can reach the database.

```yaml
version: 0.2
env:
  parameter-store:
    DB_HOST: /$NOMBRE_SISTEMA/$AMBIENTE/db/host
    DB_USER: /$NOMBRE_SISTEMA/$AMBIENTE/db/migrator-user
    LIQUIBASE_COMMAND_PASSWORD: /$NOMBRE_SISTEMA/$AMBIENTE/db/migrator-password
phases:
  install:
    commands:
      - mkdir -p /opt/liquibase
      - curl -sSL https://github.com/liquibase/liquibase/releases/download/v4.29.2/liquibase-4.29.2.tar.gz | tar -xz -C /opt/liquibase
  build:
    commands:
      - cd db
      - export LIQUIBASE_COMMAND_URL="jdbc:postgresql://$DB_HOST:5432/$DB_NAME"
      - export LIQUIBASE_COMMAND_USERNAME="$DB_USER"
      - export LIQUIBASE_COMMAND_CHANGELOG_FILE=changelog/db.changelog-root.yaml
      - export LIQUIBASE_SEARCH_PATH="$PWD"
      - /opt/liquibase/liquibase status --verbose --contexts="schema,reference-data"
      - /opt/liquibase/liquibase update --contexts="schema,reference-data"
```

Wire it as its own pipeline stage placed before the backend deploy stage, with a manual approval in `prod`. Open
points to decide with the team: where the PostgreSQL instance lives, the SSM parameter names, and who owns the
migrator credentials.

### 6.5 Manual run from a workstation (emergency only)

```bash
cd CC_SUIT_ADMIN/db
export LIQUIBASE_COMMAND_URL=jdbc:postgresql://<host>:5432/cc_admin
export LIQUIBASE_COMMAND_USERNAME=admin_migrator
export LIQUIBASE_COMMAND_PASSWORD=$(aws ssm get-parameter --name <path> --with-decryption --query Parameter.Value --output text)
liquibase --changelog-file=changelog/db.changelog-root.yaml status --verbose
liquibase --changelog-file=changelog/db.changelog-root.yaml update --contexts="schema,reference-data"
```

Record who ran it and why in the release notes; the pipeline path remains the standard.

## 7. Checklist per release

- [ ] Changesets reviewed, applied locally, `npm run verify` green.
- [ ] Snapshot taken when data is dropped or rewritten.
- [ ] `status` and `update-sql` reviewed, then `update` applied with contexts `schema,reference-data`.
- [ ] Backend deployed and healthy.
- [ ] Front pipeline green; section 4 checks pass.

## 8. Provisioning of a customer (change `tenant-provisioning-automation`)

Section 3 deploys a console by hand, once per environment. The platform now deploys a whole customer by itself: when the
activation of a tenant is approved, `CC_SUIT_ADMIN` runs twelve ordered steps and the tenant becomes `active` only when
they all succeed. This section is what an operator needs to prepare the platform side, read a run and clean up after a
failure. The decisions are in `openspec/changes/tenant-provisioning-automation/design.md`.

### 8.1 The steps of a run

| #   | Step               | What it does                                                                                       | Writes to SSM under `/ccsuite/<env>/tenants/<alias>/`           |
| --- | ------------------ | -------------------------------------------------------------------------------------------------- | --------------------------------------------------------------- |
| 1   | `reserve-names`    | Refuses reserved aliases, resolves `latest` to one release and pins it, records the three names    | `release/version`, `names/{admin,api,maestra}`                  |
| 2   | `dns-zone`         | Creates the zone `<alias>.nexia.cl` and delegates it from the parent zone                          | `dns/zone-id`                                                   |
| 3   | `certificates`     | Requests the ACM certificates (us-east-1 for CloudFront, the stack region for the API), validates them by DNS | `certificates/{cloudfront,regional}-arn`               |
| 4   | `kms-key`          | Creates the key `alias/ccsuite/<alias>`                                                            | (alias recorded in `tenant_database`)                           |
| 5   | `database`         | Creates `t_<alias>`, a schema and the roles of each service, their secrets, and the keys no other customer shares | `<unit>/db/{host,port,name,schema}`, `<unit>/db/<role>-secret` and `<unit>/secrets/*` |
| 6   | `migrations`       | Runs the changelog of each service as its migrator, contexts `schema,reference-data`, then leaves each service the K1 event `tenant-activated` it seeds its partition from at its first start | `<unit>/tenant/bootstrap`                                       |
| 7   | `tenant-admin-api` | Deploys the stack `<alias>-<env>-tenant-admin-api` of the pinned release, then invokes `tenantAdminBootstrap`, which gives the customer its `tenant_ref` row |                                                                 |
| 8   | `tenant-admin-web` | Deploys `<alias>-<env>-tenant-admin-web`, publishes the console and its `config.json`             |                                                                 |
| 9   | `maestra-services` | Deploys `<alias>-<env>-maestra` (with its event queue and consumer), records the queue URL, then invokes `tenantBootstrap`, which seeds its tenant partition |                                                                 |
| 10  | `catalogue-web`    | Deploys `<alias>-<env>-catalogue-web` at `catalogue.<alias>.<base domain>`, publishes the catalogue console of the product master and its `config.json` (needs the unit `catalogue-web` in the pinned release, else `catalogue_web_not_released`) |                                                                 |
| 11  | `smoke-checks`     | Both consoles (and `catalogue.<alias>/config.json`) and `/health` of both APIs answer 200; each service opens its database as its app role |                                                                 |
| 12  | `activate`         | The tenant becomes `active` and the first invitation is sent                                       |                                                                 |

Every step can run again after a partial success. A retry resumes at the failed step; completed steps are not repeated.
A run works with one release: the version asked for (`latest` by default) is resolved once, in step 1.

### 8.2 Preparing the platform (once per environment)

Do these in order. Nothing here is created by the run itself.

1. **Parent zone.** The zone `nexia.cl` must exist in the same AWS account as the platform. `pos.`, `mfl.` and the apex of
   a customer are never assigned.
2. **Release bucket.** A private bucket for the releases (section 8.3). Its name is `PROVISIONING_RELEASE_BUCKET`.
3. **Executor stack.** Deploy `CC_SUIT_ADMIN/deploy/provisioning-executor.yml` with the parameters `Environment`,
   `BaseDomain`, `ReleaseBucketName` and `InvitationFromAddress`. It creates the provisioning queue and its dead-letter
   queue, the role of the worker, the role CloudFormation uses to build a customer, and the two permission boundaries.
   Publish its outputs to SSM as `/cc-suit/admin/<stage>/provisioning-{queue-arn,queue-url,role-arn,stack-role-arn,
   release-bucket,security-group-ids,subnet-ids}` (the stage file `serverless/params.<stage>.yml` reads them).
4. **Email.** In SES, verify the sender identity and the domain, and request the exit from the sandbox: without it only
   verified addresses receive the invitation. The address goes in `INVITATION_FROM_ADDRESS`
   (`/cc-suit/admin/<stage>/invitation-from-address`). Without it the worker sends no invitation: `activate` succeeds,
   the invitation stays pending and `invitation.send_failed` is audited; staff reissue it later.
5. **Database instances.** For each instance of the catalogue create `/ccsuite/<env>/db-instances/<key>/host`, `.../port`
   and `.../admin-secret` (a `SecureString` `{"username": "...", "password": "..."}` of a role that can create databases
   and roles). The worker must reach the instances over the network of its VPC. Moving a customer to another instance is
   a copy of its data and a change of its `host` parameters.
6. **Tags.** The executor policy only lets the worker create keys and certificates tagged `ccsuite:managed=true`, and the
   adapters add the tag. Do not create customer keys or certificates by hand without it.
7. **Worker.** `serverless deploy --stage <stage>` of `CC_SUIT_ADMIN` creates `provisioningWorker` (one SQS message is one
   step, 15 minutes at most) and `provisioningRequeue` (every five minutes, it wakes runs left `pending` by a queue
   outage). The worker needs the Liquibase CLI and a JRE next to it (open task 7.6); until they are packaged the step
   `migrations` fails with `migration_failed`.
8. **Values every customer shares.** The services read, at start, what the platform keeps under
   `/ccsuite/<env>/platform/<unit>/` (create them once per environment with `npm run deploy:platform-parameters -- --stage <env> --yes` in `CC_SUIT_ADMIN/backend`: idempotent, never replaces a value, prints names only; without `--yes` it prints the plan; a customer role can read the path and never write it):
   for `tenantadmin` `keyset-url` (the key set of the admin unit) and `k3-service-key` (at least 32 characters); for `maestra`
   `k2-jwks-url`, `k2-issuer` and `feed-service-key`. The keys that are not shared (`pin-hash-key`, `pin-hash-key-id`,
   `source-key-secret` of the tenant admin, `feed-token-key` of Maestra) are generated by the step `database` under
   `<unit>/secrets/` the first time and are never replaced: a re-run or a retry keeps them, because what was hashed or
   signed with them has to keep verifying.
9. **Switch.** Set `PROVISIONING_ENABLED=true` for the API. With it off, approving an activation activates the tenant
   directly, as before.

### 8.3 Publishing a release

Each unit is built by the pipeline of its own repository and publishes under its own version, so there is one pointer
per unit and no shared one (change `maestra-aws-runtime-adapters`, D9). The pointer of a unit moves last, so a release of
a unit is never visible half published:

```
<unit>/<version>/package.zip            tenant-admin-api, maestra
<unit>/<version>/template.json          the CloudFormation template that `serverless package` generated
<unit>/<version>/changelog/             the folder db/changelog of the repository, with db.changelog-root.yaml
<unit>/<version>/layers/*.zip          the layers `database` and `utils`, tenant-admin-api and maestra
<unit>/<version>/layers.json            { "databaseLayerArn", "utilsLayerArn" }, published by the build, tenant-admin-api and maestra
web/<version>/template.yml              web/cloudformation/template.qa.yml, unchanged
web/<version>/site/                     the built console (its config.json is ignored: the run writes the customer's)
<unit>/latest.json                      { "version": "<concrete version of the unit>" }
release-manifests/m-<hash>.json         { "versions": { unit: version } }, written by the run (see below)
```

A version is a word of letters, digits, `.`, `_` and `-` (at most 64 characters, no `..`). The builds of Maestra, of the
tenant admin API and of the tenant admin console name it `<UTC yyyymmddThhmmss>-<sha7>`, so every push to the QA branch
is a new version of each unit. The pipeline of Maestra is described in `CC_SUIT_MAESTRA/docs/aws-runtime.md`; the two of
the tenant admin (`tenant-admin-api` and `web`, change `tenantadmin-release-pipeline`) in
`CC_SUIT_TENANT_ADMIN/backend/deploy/README.md`. A service unit is complete only with its `layers.json`, and the stack of
each service receives its two layer ARNs as the parameters `DatabaseLayerArn` and `UtilsLayerArn`.

When a run asks for `latest`, `reserve-names` reads the pointer of each unit, checks that each is complete, writes the
manifest with the three versions and pins its id (`m-` and 16 hex characters of a hash of the versions) as the release of
the run. Every key of a unit is then read at the version the manifest names for it, so a unit that publishes during the
run changes nothing for that customer. A concrete version that is not a manifest id still means that version for every
unit. `reserve-names` fails with `release_not_found` (it names the unit with no pointer), `release_incomplete` (it names
the missing object) or `release_invalid` before creating anything.

### 8.4 Roles and the changelogs

Each service has its own roles in the database of each customer, named `<alias>_<unit>_<kind>` (alias with `_`):

| Unit          | Roles                                                  |
| ------------- | ------------------------------------------------------ |
| `tenantadmin` | `migrator`, `app`, `relay`, `enrol`                    |
| `maestra`     | `migrator`, `app`, `consumer`, `retention`, `loader`   |

Role names are global to an instance, so the changelogs must not write them. They read the properties `migratorRole`,
`appRole`, `relayRole`, `enrolRole`, `consumerRole`, `retentionRole`, `loaderRole` and `schemaName`, whose defaults in the
root file of each changelog are the names of the shared database, and every `GRANT`, policy role and schema reference
uses them. When you write a changeset: use `${appRole}` and the others, never the literal name; policy names stay free.
The tests `tests/db/changelog-parameters.db.test.ts` of both repositories apply the real changelog with the Liquibase
image of `compose.yaml` and fail if a changeset grants to a role of the shared database or changes a checksum.

The step `database` gives no default privilege on tables: a new table is closed to every role but its migrator until a
changeset grants it.

### 8.5 Reading a failed run

The screen of the tenant detail shows each step with its status, the time it took and, for a failed step, a code and a
message that are safe to show. Retry (permission `tenant.provisioning.retry`) resumes at the failed step.

| Code                                                                                  | Meaning and what to do                                                                                      |
| ------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------- |
| `alias_reserved`, `alias_unsupported`                                                 | The alias cannot be a customer (reserved word, or it starts with a digit). Create the tenant with another alias. |
| `release_not_found`, `release_incomplete`, `release_invalid`, `release_unavailable`   | The release is not (fully) in the bucket, or the version is malformed, or the bucket cannot be read. Publish it, then retry. |
| `release_not_pinned`, `dns_zone_missing`, `certificate_missing`, `database_config_missing`, `migration_connection_missing` | A previous step did not leave its value in SSM. Retry from the earlier step by looking at its status. |
| `dns_parent_zone_missing`, `dns_failed`                                               | The parent zone is missing, or Route53 refused. Check the zone and the role of the worker.               |
| `certificate_validation_timeout`, `certificate_validation_failed`, `certificate_failed` | ACM did not validate in time or gave up. Check that the customer zone is delegated, then retry.        |
| `kms_key_failed`                                                                      | KMS refused. Check the policy of the worker (tag `ccsuite:managed`).                                    |
| `database_unreachable`, `database_instance_unknown`, `database_failed`                | The instance did not answer, is not in the catalogue, or creation failed. Check the instance parameters and the network. |
| `migration_failed`, `migration_checksum_mismatch`, `migration_context_refused`       | Liquibase failed; a changeset of the release differs from the one applied (fix forward, never edit an applied changeset); a context other than `schema,reference-data` was asked. |
| `stack_rolled_back`                                                                   | CloudFormation rolled the stack back; the message names the stack and the first resource that failed.    |
| `stack_timeout`, `stack_failed`, `stack_outputs_missing`, `site_publish_failed`       | The stack did not complete in time, could not be deployed, did not report its outputs, or the console could not be copied. |
| `smoke_check_failed`                                                                  | Names the endpoint or the unit that still fails. A name that has not propagated resolves by itself; retry. |
| `step_timeout`, `step_failed`, `step_not_wired`                                       | The step ran past its limit, failed with an error that is not shown, or is not wired in this stage.     |

#### A run that stays `running`

If the ADMIN database is down at the moment a step ends, the worker cannot record the result: the message uses its three
receives and lands in `ccsuite-<env>-provisioning-dlq`, and the step stays `running`, which disables retry (seen on
2026-12-15). Nothing alerts on that queue, so look at it when a run does not move. To recover, with the authorization of the
owner of the environment: set the stuck step to `pending` in `provisioning_step` (one row, in a transaction), then
`aws sqs start-message-move-task` from the DLQ to `ccsuite-<env>-provisioning`. The engine reclaims a `running` step on its own
once its lease has expired, so when the step itself was fine, moving the message is enough.

#### Updating the versions of a customer that is already active

The tenant detail of the ADMIN console has a "Versiones" panel for an active customer (change `admin-customer-release-update`).
It lists the version each unit runs (`tenant-admin-api`, `maestra`, `web` and `catalogue-web`) and the one each `latest`
pointer names. Support and security staff choose per unit "Mantener", "Última publicada" (the default) or "Versión
específica" and press "Revisar cambios": the preview shows what changes, the steps that will run and the warnings, and changes
nothing. "Confirmar actualización" creates the update with the release the preview showed; if `latest` moved in between the
answer is `PREVIEW_STALE` and the console shows a new preview.

An update is its own record (`release_update` and its steps), executed by the same worker as a run: `pin-release` first, then
only the steps of the units that changed (`migrations` and the stack of a service, the stack of a web console), then
`smoke-checks`. It never reopens the provisioning run and never runs `activate`, so a customer is not invited twice. Only the
step `pin-release` writes `release/version`, after it checked that the release is complete, and only if nobody moved the pin
since the request (`release_pin_moved` otherwise). An update left `pending` or with a step `running` past its lease is woken by the
sweep, so a lost message or a dead-lettered one needs no SQL for an update (a run still does, see above).

When an update fails the panel shows the step, its code and message, and the pin already names the target, so the customer
may run mixed versions. "Reintentar" resumes at the failed step; "Volver a las versiones anteriores" prepares a new update
that sends the changed units back to their previous versions. A rollback does not undo database changes: `migrations` applies
only changesets that are not applied yet, so write them expand-then-contract.

Codes of an update that are not in the table above: `release_pin_moved` (the pin was changed by hand while the update waited:
read it, decide, and request the update again), and the `release_*` codes of the table, which now also come from `pin-release`
when the bucket lost an object since the request.

**The manual procedure is the emergency path** for when ADMIN itself is down or the panel cannot be used. A retry repeats only the
failed step, and a step reads the release pinned in `release/version` when it runs. Publish a manifest with the new versions
(`release-manifests/m-<hash>.json`, the id is the first 16 hex of the sha256 of `tenant-admin-api=<v>`, `maestra=<v>` and
`web=<v>` (and `catalogue-web=<v>` when named) joined by newlines), write its id to `release/version`, and set the step of that
unit to `pending`. For a customer that is already `active` the run is `succeeded` and the engine ignores it: set the run to
`pending` too, send `{"tenant_id":"<id>"}` to the provisioning queue, and when the worker finishes put the run back to
`succeeded` with its original `finished_at`. Take a copy of the rows first. Do not reset `activate`: it requires the tenant in
`provisioning` and would send a second invitation.

#### The console of a customer cannot sign in or accept an invitation

The console of a customer is served from its own origin (`https://admin.<alias>.nexia.cl`) and signs in at the identity API of
ADMIN, which is another origin. The browser blocks the call, and the screen reads "No hay conexión con el servidor", unless that
origin is in the CORS list of the API of ADMIN. Until the origin follows the customers (OQ-17 of `tenant-provisioning-automation`),
add `https://admin.<alias>.nexia.cl` to `corsAllowedOrigins` in `serverless/params.<stage>.yml` of `CC_SUIT_ADMIN`, update the
test that pins the list, and let the pipeline of ADMIN deploy it. Check with the preflight:
`curl -si -X OPTIONS <identity>/auth/invitations/accept -H 'Origin: https://admin.<alias>.nexia.cl' -H 'Access-Control-Request-Method: POST'`
must answer with `access-control-allow-origin`.

### 8.6 Cleaning a half-built customer

A retry does not need a clean-up: every step reuses what exists. Remove a customer by hand only to abandon it, in this
order, with the alias in every name:

1. Delete the stacks `<alias>-<env>-maestra`, `<alias>-<env>-catalogue-web`, `<alias>-<env>-tenant-admin-web` and `<alias>-<env>-tenant-admin-api`
   (empty the bucket `<alias>-<env>-site` first).
2. Delete the ACM certificates of the customer in both regions.
3. Delete the records of the customer zone, then the zone, then the `NS` record `<alias>.nexia.cl` of the parent zone.
4. Schedule the deletion of the key `alias/ccsuite/<alias>` and delete the alias.
5. Drop the database `t_<alias>` and the roles `<alias>_<unit>_<kind>`.
6. Delete the parameters under `/ccsuite/<env>/tenants/<alias>/`.

The tenant stays `provisioning` in the platform database: there is no route to cancel it yet.

### 8.7 Switching the feature off

- `PROVISIONING_ENABLED=false` on the API: new approvals activate the tenant directly. Runs already started are not
  stopped by it.
- To stop the worker, disable the SQS trigger of `provisioningWorker` (or set its reserved concurrency to 0). Messages wait
  in the queue. Enable it to continue; a step interrupted halfway is taken over after its lease expires.
- A tenant left in `provisioning` keeps its run: it resumes when the worker runs again.
