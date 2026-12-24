# admin-backend-data-layer Specification

## Purpose
TBD - created by archiving change admin-backend-sequelize-layers. Update Purpose after archive.
## Requirements
### Requirement: Shared code lives in two layers

The backend SHALL provide the layers `database` and `utils` under `backend/layers/<name>/nodejs/node_modules/<name>/`,
and `backend/layers/serverless.yml` SHALL publish them as `cc-suit-admin-layers-${stage}-database` and `-utils`.

#### Scenario: Application code imports a layer by name

- **WHEN** a handler imports from `database` or `utils`
- **THEN** it resolves to the layer package in tests and in Lambda, with no relative path into `layers/`

#### Scenario: Layers build

- **WHEN** `npm run build:layers` runs
- **THEN** each layer package has a `dist/index.js` and `dist/index.d.ts`

### Requirement: Sequelize on PostgreSQL through a ServiceModel

The `database` layer SHALL expose a `ServiceModel` that builds a Sequelize instance with `dialect: 'postgres'` for one
database role and registers a model for every table of the changelog.

#### Scenario: Two roles, two connections

- **WHEN** a tenant `ServiceModel` and a platform `ServiceModel` are created
- **THEN** each connects with its own role and neither can run the statements of the other role

#### Scenario: Close on exit

- **WHEN** `closeDb()` is called
- **THEN** the pool is closed and a later query fails

#### Scenario: Models follow the changelog

- **WHEN** the database is migrated by Liquibase
- **THEN** every attribute of every model exists as a column of the same name and compatible type, and no model calls
  `sync`

### Requirement: Tenant isolation is unchanged

`withTenant` and `withPlatform` SHALL run the work in one Sequelize transaction; `withTenant` SHALL set `app.tenant_id`
for that transaction only, after validating the tenant id.

#### Scenario: Tenant value is local to the transaction

- **WHEN** a tenant transaction commits
- **THEN** `current_setting('app.tenant_id', true)` is empty on the next transaction of the same connection

#### Scenario: Invalid tenant id is refused

- **WHEN** `withTenant` receives a value that is not a tenant id
- **THEN** it throws `InvalidTenantIdError` and opens no transaction

#### Scenario: Failure rolls back

- **WHEN** the work function throws
- **THEN** the transaction is rolled back and the error is rethrown unchanged

### Requirement: Database driver boundary

Only `layers/database`, its tests and `test-support` SHALL import `sequelize`. The same places and `src/db` (the
administrative connections to other instances) SHALL be the only ones to import `pg`.

#### Scenario: Lint rejects a driver import elsewhere

- **WHEN** a file under `backend/src`, outside `src/db`, imports `pg`, or any file outside the places above imports
  `sequelize`
- **THEN** `npm run lint` fails

### Requirement: Functions get the layers

The zip functions of `backend/serverless.yml` SHALL attach the layers through the `layerArns` parameter, and the image
of the provisioning worker SHALL carry the same two packages inside `node_modules`.

#### Scenario: Local stage needs no AWS

- **WHEN** `serverless package --stage local` resolves `layerArns`
- **THEN** it is an empty list and no CloudFormation lookup runs

#### Scenario: Other stages read the layers stack

- **WHEN** the stage is `dev` or `qa`
- **THEN** `layerArns` holds the `DatabaseLambdaLayerQualifiedArn` and `UtilsLambdaLayerQualifiedArn` outputs of the stack
  `cc-suit-admin-layers-<stage>`

