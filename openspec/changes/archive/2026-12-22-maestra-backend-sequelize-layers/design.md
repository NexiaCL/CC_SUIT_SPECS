## Context

Precedent: `admin-backend-sequelize-layers` and `admin-backend-serverless-deploy`. MAESTRA is PostgreSQL with RLS, 35
Liquibase changesets, ~42k lines of TypeScript, Serverless v3, Node 22. Findings of the analysis (2026-12-12):

- `web/` was announced as renamed to `frontend/` but is still `web/`; the working tree is clean on
  `feature/tenant-provisioning-automation`, so the move is safe.
- `pg` is imported by 12 files (`src/db/pool.ts`, test-support clients, isolation harness, Jest global setup, two static
  tests). `src/db` is 444 lines: pool, `withTenant`, transaction helper.
- `serverless.yml` has one `api` function plus consumer and retention functions, reads `${param:...}` from
  `serverless/params.<stage>.yml`, packages `node_modules/**` into every function and defines no database instance,
  network, SSM resource or layer.
- Customer automation: `src/release/{customer-template,customer-template-options,release-publication}.ts`,
  `scripts/publish-release.ts`, `tsconfig.release.json`, `dist-release/`, plus `src/tenants/bootstrap-tenant.ts` and
  `src/config/tenant-environment*.ts` (runtime side, stays with the API).

## Decisions

- **D1 Engine**: PostgreSQL with Sequelize (`dialect: 'postgres'`), owner decision 2026-12-12. Standard v2 documents it
  as the ADMIN exception; MAESTRA is added to that exception in `docs/backend-standards_v2.md`.
- **D2 Layout**: as in ADMIN: `backend/` holds sources, tests, `layers/`, `deploy/`, `db/`, `docker/`, `serverless*`;
  `frontend/` holds the Angular console; root keeps `docs/`, `README.md`, `CLAUDE.md`, `.githooks`, `.gitignore`.
  Moves use `git mv` to keep history.
- **D3 Layers**: `database` (Sequelize, `pg`, `pg-hstore`, `ServiceModel`, models, helpers) and `utils` (HTTP errors,
  body, CORS, correlation id). The pure `packages/domain` library stays in `backend/packages/domain` (no I/O, no
  Sequelize); shared dependencies are resolved by the layers, not copied into each function.
- **D4 Isolation kept**: `withTenant` sets `app.tenant_id` per transaction on `sequelize.transaction`; roles
  (application, migrator, retention) become one `ServiceModel` each; RLS and grants do not change. Calls on tables a
  role cannot read use `returning: false`.
- **D5 Models checked against the migrated schema**: a DB test compares every model with `information_schema.columns`.
- **D6 Stack (owner decision 2026-12-12)**: MAESTRA creates **no** database instance, VPC, subnet group or database
  security group. It uses the PostgreSQL instance that `CC_SUIT_ADMIN` creates and reads the connection data from the
  SSM parameters ADMIN publishes under `/ccsuite/<env>/admin/`: `db-host`, `db-port`, `provisioning-subnet-ids`,
  `provisioning-security-group-ids` (and `db-master-secret-arn`, readable by the bootstrap step only). MAESTRA's
  `serverless.yml` declares its functions (`VpcConfig` from those parameters), IAM (read `/ccsuite/<env>/admin/db-*`
  and its own `/ccsuite/<env>/maestra/*`), layers and its own SSM parameters (database name, role passwords, K2/feed
  keys). Sensitive values are SSM `SecureString` or Secrets Manager references, never literals. Validation is
  `serverless package` plus static tests; no deployment (owner restriction).
- **D6a Database inside the shared instance**: MAESTRA tables live in their own database (`cc_suit_maestra`) on ADMIN's
  instance with its own roles (application, migrator, retention), created by a bootstrap step using the master secret;
  Liquibase and RLS do not change. Default assumption, to confirm.
- **D6b Network access**: ADMIN's database security group only admits ADMIN's function security group. Default: MAESTRA's
  functions reuse the security group ids ADMIN publishes (`provisioning-security-group-ids`), which works without
  touching ADMIN but couples the two units' network identity. Alternative: ADMIN also publishes `db-security-group-id`
  and MAESTRA adds an own ingress rule (cleaner, needs a change in ADMIN, outside this phase).
- **D10 Named statements**: statements a model call cannot express are named, typed functions of the layer (`queries/`): two recursive CTEs, the database clock, microsecond keysets of the cost history and the feed. `src` holds no SQL.
- **D11 Event queue declared in the stack (owner decision 2026-12-13)**: `serverless.yml` declares the FIFO queue
  `cc-suit-maestra-${stage}-events.fifo` with its dead-letter queue, the queue policy that lets the K1 events topic send
  to it, and the SNS subscription with raw message delivery (the consumer parses the body as the envelope). The topic ARN
  is read from `/ccsuite/<env>/admin/k1-events-topic-arn`, published by ADMIN; the function `eventConsumer` reads the
  queue declared in the same stack, so `/ccsuite/<env>/maestra/event-queue-arn` is no longer needed. Only the K1 topic is
  subscribed: the source of the K3 store events is not defined yet (open item OQ-M6).
- **D7 Shared drift**: `check-shared-drift.sh` will fail against ADMIN and TENANT_ADMIN for the moved shared files;
  accepted as in ADMIN, recorded, and the script is adapted to compare by content at the new paths.
- **D8 Docker**: `compose.yaml` and `docker/` only for tests; `package` and release scripts never invoke Docker.
- **D9 Customer automation**: `backend/deploy/` holds the template post-processing and publication, with its own
  README (inputs, dependencies, behaviour) and `npm run release:publish`; it imports nothing from the handlers.

## Open items

- OQ-M1 (resolved 2026-12-12): VPC and subnets come from ADMIN's instance through its SSM parameters (D6).
- OQ-M2 (resolved 2026-12-12): D6a confirmed by the owner; ADMIN's instance and database already exist.
- OQ-M3 (resolved 2026-12-12): D6b confirmed, MAESTRA reuses the security group ids ADMIN publishes.
- OQ-M4: the customer template is built from the `local` package, which has no layers, and the zip no longer carries
  `sequelize` or `pg`. A customer stack needs the layer packages published with the release and referenced by the template
  (plus the matching permission in ADMIN's provisioning executor). Not done: it crosses the release publication and the
  other repository, and the customer stacks cannot run until the AWS adapters (OQ-14) exist.
- OQ-M5: the AWS wiring of `deploy/database` (AWS CLI, Secrets Manager, TLS to RDS) needs ADMIN's stack and a pipeline in
  its VPC; the plan, the SQL and the idempotency were run against a throwaway PostgreSQL.
- OQ-M6: the K3 store events have no known publisher in the account; only the K1 topic of ADMIN feeds the queue.
- Cross-stack ordering: ADMIN's stack must exist before MAESTRA's `serverless package` can resolve `${ssm:...}` in
  non-local stages; `local` stays credential free.
