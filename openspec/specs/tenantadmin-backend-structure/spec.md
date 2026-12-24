# tenantadmin-backend-structure Specification

## Purpose
TBD - created by archiving change tenantadmin-backend-sequelize-layers. Update Purpose after archive.
## Requirements
### Requirement: Repository layout
The repository SHALL contain `backend/`, `frontend/` and `docs/`, and no backend source, test, script, database or
deployment file SHALL remain at the root outside those folders (except repository-level files and `.githooks`).

#### Scenario: Old paths are gone
- **WHEN** the tree is searched for the root `src/`, `web/` and for strings naming them in configs, scripts, hooks and docs
- **THEN** no file and no reference remains, except the Angular project id `web` and the release bucket keys `web/<version>/`

#### Scenario: Console release pipeline is kept
- **WHEN** `frontend/cloudformation` and `frontend/codebuild` are listed
- **THEN** both files exist and the folder parameter of the template defaults to `frontend`

### Requirement: Sequelize as the persistence mechanism
All data access SHALL go through Sequelize models behind a `ServiceModel` per database role in the `database` layer, on
PostgreSQL; the `pg` driver SHALL be imported only inside the layer, the test support and the documented administrative
connections; `src` and `scripts` SHALL hold no SQL, and statements a model call cannot express SHALL be named, typed
functions of the layer.

#### Scenario: Model matches the schema
- **WHEN** the DB test compares each model with the migrated schema
- **THEN** names, types, nullability and primary keys are equal and every table of the changelog has a model

#### Scenario: Tenant value is transaction-local
- **WHEN** `withTenant` runs two transactions for different tenants on one pool
- **THEN** each sees only its rows and the setting does not leak after commit or rollback

#### Scenario: Role limits are kept
- **WHEN** the relay role or the enrolment role runs a statement on a table outside its grants
- **THEN** the database refuses it, as before the migration

### Requirement: Connection lifecycle per Lambda invocation
Each Lambda handler SHALL set `context.callbackWaitsForEmptyEventLoop = false`, open its `ServiceModel` instances from
environment configuration only, and call `closeDb()` in a `finally` block, also when the work fails.

#### Scenario: Connections are closed on failure
- **WHEN** the work of an invocation throws
- **THEN** every `ServiceModel` opened for it is closed before the handler returns

### Requirement: Lambda layers
The functions SHALL resolve `database` and `utils` from Lambda layers published by `backend/layers/serverless.yml`, and
their packages SHALL NOT contain `sequelize` or `pg`.

#### Scenario: Package content
- **WHEN** `serverless package` runs
- **THEN** each function zip excludes the layer dependencies and lists the layer ARNs

### Requirement: Declarative stack on ADMIN's database
`backend/serverless.yml` SHALL define the functions, IAM permissions, layers and the unit's own SSM parameter names with
per-stage variables and no secret literal, and SHALL NOT create a database instance, subnet group or VPC. The functions
SHALL reach the instance created by `CC_SUIT_ADMIN` using the host, port, subnet and security group parameters ADMIN
publishes in SSM under `/ccsuite/<env>/admin/`, and the unit's own parameters SHALL live under `/ccsuite/<env>/tenant-admin/`.

#### Scenario: Package resolves
- **WHEN** `serverless package --stage local` runs without deploying
- **THEN** a CloudFormation template is produced, its functions carry `VpcConfig` and the layer list, and no `${ssm:...}` of another stage is read

#### Scenario: No second instance
- **WHEN** the generated template is inspected
- **THEN** it contains no `AWS::RDS::DBInstance`, `AWS::RDS::DBSubnetGroup` or `AWS::EC2::VPC`

#### Scenario: Parameter names agree with ADMIN
- **WHEN** the `/ccsuite/<env>/admin/` names this unit reads are compared with the ones ADMIN's template publishes
- **THEN** every name exists in ADMIN's template

### Requirement: Customer automation location
The customer release automation SHALL live in `backend/deploy/`, separate from API code, documented in
`backend/deploy/README.md`, and run from there on its own.

#### Scenario: Run from the new location
- **WHEN** `npm run release:publish -- --dry-run` runs from `backend/`
- **THEN** it produces the customer template and lists the objects without touching AWS

### Requirement: Docker only for local tests
Docker SHALL be used only for local databases and tests; no packaging or deployment path SHALL require it.

#### Scenario: Package without Docker
- **WHEN** Docker is stopped and `serverless package --stage local` runs
- **THEN** it succeeds

### Requirement: Open adapter blocker is not hidden
The service SHALL keep refusing to start unless `ADAPTERS=local`, and the restructure SHALL NOT claim a deployed function runs.

#### Scenario: Refusal kept
- **WHEN** a handler starts with `ADAPTERS=aws`
- **THEN** it fails closed with the configuration error and no connection is opened

