# maestra-backend-structure Specification

## Purpose
TBD - created by archiving change maestra-backend-sequelize-layers. Update Purpose after archive.
## Requirements
### Requirement: Repository layout
The repository SHALL contain `backend/`, `frontend/` and `docs/`, and no backend source, test, script, database or
deployment file SHALL remain at the root outside those folders (except repository-level files).

#### Scenario: Old paths are gone
- **WHEN** the tree is searched for the root `src/`, `web/` and for strings naming them in configs, scripts, hooks and docs
- **THEN** no file and no reference remains

### Requirement: Sequelize as the persistence mechanism
All data access SHALL go through Sequelize models behind a `ServiceModel` per database role in the `database` layer, on
PostgreSQL, with one connection per Lambda container closed by `closeDb()`; the `pg` driver SHALL be imported only inside the layer and the documented administrative connections.

#### Scenario: Model matches the schema
- **WHEN** the DB test compares each model with the migrated schema
- **THEN** names, types, nullability and primary keys are equal

#### Scenario: Tenant value is transaction-local
- **WHEN** `withTenant` runs two transactions for different tenants on one pool
- **THEN** each sees only its rows and the setting does not leak after commit or rollback

### Requirement: Lambda layers
The functions SHALL resolve `database` and `utils` from Lambda layers published by `backend/layers/serverless.yml`, and
their packages SHALL NOT contain `sequelize` or `pg`.

#### Scenario: Package content
- **WHEN** `serverless package` runs
- **THEN** each function zip excludes the layer dependencies and lists the layer ARNs

### Requirement: Declarative stack on ADMIN's database
`backend/serverless.yml` SHALL define the functions, IAM permissions, layers and MAESTRA's own SSM parameters and
secrets with per-stage variables and no secret literal, and SHALL NOT create a database instance, subnet group or VPC.
The functions SHALL reach the instance created by `CC_SUIT_ADMIN` using the host, port, subnet and security group
parameters ADMIN publishes in SSM.

#### Scenario: Package resolves
- **WHEN** `serverless package --stage <stage>` runs without deploying
- **THEN** a CloudFormation template is produced, its functions carry `VpcConfig` from the ADMIN parameters, and every `${ssm:…}`/`${param:…}` reference resolves or is documented as a blocker

#### Scenario: Event queue in the stack
- **WHEN** the generated template is inspected
- **THEN** it holds a FIFO queue with a dead-letter queue, a queue policy limited to the K1 events topic ARN read from ADMIN's SSM parameter, and an SNS subscription with raw message delivery, and `eventConsumer` reads that queue

#### Scenario: No second instance
- **WHEN** the generated template is inspected
- **THEN** it contains no `AWS::RDS::DBInstance`, `AWS::RDS::DBSubnetGroup` or `AWS::EC2::VPC`

### Requirement: Customer automation location
The customer release automation SHALL live in `backend/deploy/`, separate from API code, and run from there on its own.

#### Scenario: Run from the new location
- **WHEN** `npm run release:publish -- --dry-run` runs from `backend/`
- **THEN** it produces the customer template without touching AWS

### Requirement: Docker only for local tests
Docker SHALL be used only for local databases and tests; no packaging or deployment path SHALL require it.

#### Scenario: Package without Docker
- **WHEN** Docker is stopped and `serverless package` runs
- **THEN** it succeeds

