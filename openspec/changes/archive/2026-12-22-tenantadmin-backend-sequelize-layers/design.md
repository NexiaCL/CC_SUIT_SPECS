## Context

Precedent: `admin-backend-sequelize-layers`, `maestra-backend-sequelize-layers` (the template of this change) and
`admin-backend-serverless-deploy`. TENANT_ADMIN is PostgreSQL with RLS, 24 Liquibase changesets (18 tables plus 3 test
probe tables), about 61k lines in 700 tracked files (156 of them the Angular console), Serverless v3, Node 22.

Findings of the analysis (2026-12-12), before any code was touched:

- **`web/` was announced as renamed to `frontend/` but is not.** `git status` shows `web/package-lock.json` modified (the
  package name `cc-suit-tenant-admin-console` and an `engines` block: the lock was behind `package.json`; harmless, kept) and
  `web/cloudformation/template.qa.yml` and `web/codebuild/buildspec.qa.yml` untracked. They are the release pipeline of the
  console (S3 + CloudFront with OAC, optional CodePipeline/CodeBuild; the buildspec reads `$RUTA_WEB`, whose default in the
  template is `web`, and uploads `dist/web/browser`). They are not generated output and are not lost: `git mv` of the folder
  carries untracked files, and the default of `RutaWeb` becomes `frontend`. They stay untracked (adding them to git is a
  commit decision for the owner).
- **Backend at the root**: `src` (255 files), `tests` (61), `test-support` (103), `scripts` (24), `db` (30), `contracts`
  (31), `events`, `docker`, `serverless/` (3), `serverless.yml`, configs, `compose.yaml`, `reports/`.
- **Raw SQL**: `pg` is imported by `src/db/pool.ts`, `src/db/tenant-transaction.db.test.ts` and by the test support
  (`database/clients.ts`, `database/pools.ts`, `db-jest/global-{setup,teardown}.ts`, `tenant-isolation/*`) and two tests.
  Statements run in 35 source files (4,147 lines) through `TenantQueryable.query`: stores, terminals and enrolment, audit,
  K1 tenant events, store and terminal events (outbox), the fleet status and its K9 ingest.
- **Three database roles**: `tadmin_app` (tenant scoped), `tadmin_relay` (outbox, no tenant value) and `tadmin_enrol`
  (PIN exchange, no tenant value) plus the migrator that only Liquibase uses. They become three `ServiceModel` instances.
- **Customer automation** is mixed with the API: `src/release/*` (4 sources, 3 tests), `scripts/publish-release.ts`,
  `scripts/publish-web-release.ts`, `scripts/aws-cli-store.ts`; `build` compiles them with the API (`tsconfig.build.json`
  includes `scripts`).
- **Deviation list against the standard**: no `backend/`; no layers; raw SQL and `pg` instead of Sequelize models; no
  `ServiceModel`/`closeDb()`; pools are built once per container and never closed in a handler (`composeLambdaRuntime`
  memoises); handlers do not set `callbackWaitsForEmptyEventLoop`; `serverless.yml` packages `node_modules/**` with `pg`,
  has no `VpcConfig`, no IAM, and `serverless/params.dev.yml` reads `/cc-suit/tenant-admin/dev/*` (not the `/ccsuite/<env>/`
  convention); no database bootstrap; docs name root paths. Stale folders `.serverless`, `dist`, `.local`,
  `web/playwright-report`, `web/test-results` exist on disk and are already ignored (checked with `git check-ignore`).
- **Duplicated code across units** (flagged, not unified: units are separate repositories): `ServiceModel`, `withTenant`,
  `isUniqueViolation`, `rows.ts`, `unit-helpers.ts`, `tenant-id.ts` (layer `database`, near-identical in ADMIN and MAESTRA);
  `utils` HTTP types (`ApiError`, CORS, body limit); `customer-template*.ts`, `release-publication.ts`, `aws-cli-store.ts` (the
  same files in MAESTRA/ADMIN, differing only in `customer-template-options.ts`); `deploy/database/bootstrap-database*.ts` and
  `provision-database.sh` (parametrised by unit name); `check-secrets.sh`, `check-shared-drift.sh`, `check-commit-msg.mjs`,
  eslint and jest base configs (shared set by design D1). A shared package would be the cure; it is a decision outside this
  phase (recorded in OQ-T5).
- **OQ-14 stays open**: `assertLocalAdapters` makes every function refuse to start unless `ADAPTERS=local` (JSONL adapters).
  No AWS adapter is invented here; the deployed functions can package but cannot run. Stated as a blocker in the report.

## Decisions

- **D1 Engine**: PostgreSQL with Sequelize (`dialect: 'postgres'`), owner decision. `docs/backend-standards_v2.md` adds
  TENANT_ADMIN to the exception that already names ADMIN and MAESTRA.
- **D2 Layout**: as in MAESTRA: `backend/` holds sources, tests, `layers/`, `deploy/`, `db/`, `docker/`, `contracts/`,
  `events/`, `serverless*`, scripts and configs; `frontend/` the Angular console; the root keeps `docs/`, `README.md`,
  `CLAUDE.md`, `.githooks`, `.gitignore`, `.nvmrc`, `.prettier*`. Moves use `git mv`. The Angular project id `web` and
  `dist/web/browser` stay (renaming them would change the bucket layout `web/<version>/` shared with the other units).
- **D3 Layers**: `database` (Sequelize, `pg`, `pg-hstore`, `ServiceModel`, models, helpers, queries) and `utils` (HTTP
  types, `ApiError`, CORS, body limit, correlation id). Resolution in tests and type checks by `tsconfig` `paths` and Jest
  `moduleNameMapper`; at deploy by the layers. `zod` stays in the function package (not in a layer): the layers carry only
  what the standard names.
- **D4 Roles and isolation kept**: `withTenant` sets `app.tenant_id` per transaction; `withRelay` and `withEnrol` open a
  transaction without a tenant value on the instance of that role; RLS and grants do not change. Calls on tables a role
  cannot read use `returning: false`. A model is registered on every instance (like MAESTRA); the role decides what its
  database user can touch.
- **D5 Models checked against the migrated schema**: a DB test compares every model with `information_schema.columns`
  (names, types, nullability, primary keys) and checks that every table of the changelog has a model.
- **D6 Stack (owner decision)**: TENANT_ADMIN creates **no** database instance, VPC, subnet group or database security group.
  It uses the PostgreSQL instance of `CC_SUIT_ADMIN` and reads `db-host`, `db-port`, `provisioning-subnet-ids` and
  `provisioning-security-group-ids` from `/ccsuite/<env>/admin/` (these are the parameters ADMIN's
  `backend/cloudformation/template-qa.yml` publishes; verified by reading it, not by deploying). Its functions declare `vpc`
  from them and `layers: ${param:layerArns}`. IAM lets the functions read `/ccsuite/<env>/admin/db-*` and
  `/ccsuite/<env>/tenant-admin/*`. Its own parameters under `/ccsuite/<env>/tenant-admin/`: `db-app-password`,
  `db-relay-password`, `db-enrol-password`, `pin-hash-key-id`, `pin-hash-key`, `source-key-secret`, `k3-service-key`,
  `keyset-url`, `device-credential-dev-key`, `k1-queue-arn`. Sensitive values are SecureString references, never literals.
  Validation is `serverless package` plus static tests, no deployment (owner restriction).
- **D6a Database inside the shared instance**: tables live in their own database (`cc_suit_tenant_admin`) on ADMIN's
  instance with its own roles (`tadmin_migrator`, `tadmin_app`, `tadmin_relay`, `tadmin_enrol`), created by a bootstrap step
  that uses the master secret; Liquibase and RLS do not change. Same default assumption as MAESTRA D6a.
- **D6b Network access**: ADMIN's database security group only admits ADMIN's function security group. Default: the
  functions reuse `provisioning-security-group-ids`, which works without touching ADMIN but couples the network identity of
  the units. Alternative (cleaner, needs a change in ADMIN, outside this phase): ADMIN publishes `db-security-group-id` and
  this stack adds its own ingress rule. Same as MAESTRA D6b.
- **D7 Shared drift**: `check-shared-drift.sh` fails against ADMIN and MAESTRA for the moved shared files until they are
  re-aligned; accepted as in ADMIN D7 and MAESTRA D7, with ADMIN's script (comparison at the `backend/` paths and an
  accepted-drift list).
- **D8 Docker**: `compose.yaml` and `docker/` only for tests; `package` and release scripts never invoke Docker.
- **D9 Customer automation**: `backend/deploy/release` holds the template post-processing and both publications (service and
  console), `backend/deploy/database` the bootstrap, with `backend/deploy/README.md`; nothing in `src` imports from
  `deploy`, and `deploy` imports only types from nothing of `src`.
- **D10 Named statements**: statements a model call cannot express are named, typed functions of the layer
  (`queries/*.queries.ts`), listed with their reason in the report; `src` and `scripts` hold no SQL.
- **D11 Connection lifecycle**: the unit of work is one Lambda invocation. A handler sets
  `context.callbackWaitsForEmptyEventLoop = false`, opens the `ServiceModel` instances it needs, and calls `closeDb()` in a
  `finally` (standard v2 handler pattern; ADMIN and MAESTRA keep a container-wide runtime, this unit follows the standard
  to the letter as the owner asked). What does not touch the database (verifier of tokens and its key-set cache, hashers,
  clocks) stays container-wide so a warm container keeps its caches. Pools are small (`max` 2 by default per role in a
  Lambda) because each invocation owns them. The dev server keeps one long-lived runtime and closes it on shutdown.
- **D12 Database configuration** comes only from environment variables set by the stack from SSM (`DB_HOST`, `DB_PORT`,
  `DB_NAME`, `DB_USER`, `DB_PASSWORD`, and the `ENROL_`/`RELAY_` pairs); no default password exists outside
  `.env.example`/`params.local.yml`.

## Open items

- OQ-T1 (blocker, = OQ-14): AWS adapters of the services. Not built; the report says so and no function is claimed to run.
- OQ-T2: the customer template is built from the `local` package, which has no layers, and the zip no longer carries `pg`.
  A customer stack needs the layer packages published with the release and referenced by the template (and the matching
  permission in ADMIN's provisioning executor). Same as MAESTRA OQ-M4; not done here. Closed on 2026-12-13 by the change
  `tenantadmin-release-pipeline`: the API release carries both layers and `layers.json`, the template references them by
  parameter, and ADMIN reads them (the executor policy already covered `ccsuite-<env>-*`).
- OQ-T3: the AWS wiring of `deploy/database` (AWS CLI, Secrets Manager, TLS to RDS) needs ADMIN's stack and a pipeline in
  its VPC; plan, SQL and idempotency are exercised against a throwaway PostgreSQL only.
- OQ-T4: the function `K1Consumer` and the schedules read an SQS ARN (`k1-queue-arn`) that no stack publishes yet.
- OQ-T5: shared code (see "Duplicated code") should become one package; owner decision.
- Cross-stack ordering: ADMIN's stack must exist before `serverless package` of a non-local stage can resolve `${ssm:...}`;
  `local` stays credential free.

## Findings during the build (2026-12-12)

- **Sequelize validates NOT NULL before the insert**, so every column with a database default needs `defaultValue: literal(...)`
  in its model; found by the first full DB run (470 failures, one cause). The generated models now carry them.
- **Named statements (D10), each with its reason**: `tenantStoreState` and `tenantTerminalState` (the tenant state as ONE
  statement so the rows and `last_event_seq` share a snapshot under READ COMMITTED); `lockKeyForTransaction`
  (`pg_advisory_xact_lock` belongs to no table); `chargeCapCounter` (an upsert that increments and returns the stored value, which
  `Model.upsert` cannot do without losing a concurrent increment). `insertIfAbsent` (a layer helper, not a statement) builds
  `ON CONFLICT ... DO NOTHING` from a model and works with no conflict target, which `terminal_pin_lookup` needs because its role
  cannot read `pin_hash`.
- **The transaction unit carries `tenantId`**, so the enrolment code no longer reads `current_setting('app.tenant_id')`.
- **`spyOnDb`/`failingCopyOf`** had to wrap `Query.run`: a `beforeQuery` hook sees no SQL. The first version recorded nothing and
  the "no PIN lookup" assertions passed vacuously; fixed and proven by the unchanged timing-oracle test now seeing the statements.
- **Reference defects found, not fixed there**: MAESTRA's own `check-secrets.sh` fails on its `deploy/database/provision-database.sh`
  (`password=%s` in a `printf`); fixed here by writing the properties as key/value pairs. The sibling console `web/` lookup in the
  shared `check-core-drift.mjs` still names `web/` (warning only).
