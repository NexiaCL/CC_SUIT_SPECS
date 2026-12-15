## ADDED Requirements

### Requirement: Isolated database per customer
The system SHALL create one PostgreSQL database per tenant named `t_<alias>` (hyphens in the alias replaced by
underscores), containing one schema per service that stores data, named `<alias>_tenantadmin` and `<alias>_maestra`
(alias with underscores). Two tenants SHALL never share a database.

#### Scenario: Database and schema names
- **WHEN** the tenant `comercial-castro` is provisioned
- **THEN** the database `t_comercial_castro` exists with the schemas `comercial_castro_tenantadmin` and `comercial_castro_maestra`

#### Scenario: Two customers on one instance
- **WHEN** `comercialcastro` and `lan` are provisioned on the same instance
- **THEN** each has its own database and no role of one can connect to the database of the other

### Requirement: Instance chosen by configuration
The instance that hosts a tenant database SHALL be selected by an instance key taken from configuration (a default key
and an optional per-tenant override at creation). Host, port and credentials of each instance SHALL be read from SSM.

#### Scenario: Default instance
- **WHEN** a tenant is created without an instance override
- **THEN** the database is created on the instance named by the default key

#### Scenario: Unknown instance key
- **WHEN** a tenant is created with an instance key that has no SSM parameters
- **THEN** creation is rejected with a validation error and nothing is provisioned

### Requirement: Connection configuration in SSM
For each tenant and unit the system SHALL write `host`, `port`, `name` and `schema` as String parameters and the
migrator and application credentials as SecureString (or Secrets Manager) under
`/ccsuite/<env>/tenants/<alias>/<unit>/db/`. Services SHALL read them from there and the platform database SHALL NOT
store credentials.

#### Scenario: Parameters written
- **WHEN** the step `database` succeeds
- **THEN** all six parameters exist under the tenant prefix and the credentials are SecureString

#### Scenario: Secrets are not recorded
- **WHEN** the run, the audit or the progress API are read
- **THEN** none contains a password or a connection string with credentials

### Requirement: Roles per database
Each service SHALL have in the tenant database its own `migrator` role that owns its schema, its own `app` role used by
that service and every other role its changelog grants to (the tenant admin: `relay` and `enrol`; Maestra: `consumer`, `retention` and `loader`),
all named after the alias and the unit. A role of one service SHALL have no privilege on the schema of the other. The
`app` role SHALL NOT own objects, be a superuser or bypass row-level security.

#### Scenario: App role cannot change schema
- **WHEN** the app role tries `CREATE TABLE` in its schema
- **THEN** the statement is refused

#### Scenario: Services stay separate
- **WHEN** the Maestra `app` role reads a table of the `<alias>_tenantadmin` schema
- **THEN** the statement is refused

#### Scenario: Every role the unit needs exists
- **WHEN** the step `database` succeeds for a customer
- **THEN** the roles `<alias>_tenantadmin_{migrator,app,relay,enrol}` and `<alias>_maestra_{migrator,app,consumer,retention,loader}` exist, each with its own secret in SSM

#### Scenario: Roles of two customers on one instance do not collide
- **WHEN** two customers are provisioned on the same instance
- **THEN** each has its own roles and neither role can connect to the database of the other customer

### Requirement: Service secrets of a customer
The step `database` SHALL generate, for each unit, the secrets that the service of one customer must not share with
another, and store them under `/ccsuite/<env>/tenants/<alias>/<unit>/secrets/`: for the tenant admin `pin-hash-key` and
`source-key-secret` (SecureString) and `pin-hash-key-id` (String, value `v1`); for Maestra `feed-token-key`
(SecureString). A value SHALL be random (32 bytes, base64url) and SHALL be created only when the parameter does not
exist. The values every customer shares (`KEYSET_URL`, `K3_SERVICE_KEY`, `DEVICE_CREDENTIAL_DEV_KEY` of the tenant
admin; `K2_JWKS_URL`, `K2_ISSUER`, `FEED_SERVICE_KEY` of Maestra) SHALL be kept by the platform under
`/ccsuite/<env>/platform/<unit>/`, and the tenant runtime permission boundary SHALL let a customer role read that path
and nothing else outside `/ccsuite/<env>/tenants/`. The platform SHALL create those shared values with a versioned
command of `CC_SUIT_ADMIN` (`npm run deploy:platform-parameters`) that is idempotent, never replaces a value that exists,
generates the shared keys (32 bytes, base64url), derives the key set URL from the API domain ADMIN publishes in SSM, and
without `--yes` only prints the plan.

#### Scenario: Shared values created once per environment
- **WHEN** the command runs for an environment and some of the five shared parameters (`maestra/k2-jwks-url`, `maestra/k2-issuer`, `maestra/feed-service-key`, `tenantadmin/keyset-url`, `tenantadmin/k3-service-key`) are missing
- **THEN** only the missing ones are created, a parameter that exists keeps its value, and no secret value appears in the output

#### Scenario: Secrets generated once
- **WHEN** the step `database` runs for a customer for the first time
- **THEN** each parameter under `<unit>/secrets/` exists, is random, and no secret value appears in the run, its steps or the audit

#### Scenario: A retry keeps the secrets
- **WHEN** the step runs again for the same customer
- **THEN** the parameters that exist keep their value, so the data hashed or signed with them stays valid

#### Scenario: A retry works with an administrator that is not a superuser
- **WHEN** the step runs again and the roles of the customer already exist, with an administrator role that has `CREATEROLE` but not `SUPERUSER` (as on RDS)
- **THEN** the step only sets the password of each existing role, never restating its attributes, and completes; a role found with `SUPERUSER`, `CREATEDB`, `CREATEROLE`, `REPLICATION` or `BYPASSRLS` fails the step with a safe code instead of being rewritten

#### Scenario: Two customers do not share a secret
- **WHEN** two customers are provisioned
- **THEN** their `pin-hash-key`, `source-key-secret` and `feed-token-key` differ

#### Scenario: A customer reads the platform values but cannot write them
- **WHEN** a role of a customer stack reads `/ccsuite/<env>/platform/<unit>/` and tries to write there
- **THEN** the read is allowed by the boundary and the write is not

### Requirement: Move a database to another instance
A tenant database SHALL be movable to another instance by copying the data and changing only the `host` (and, if
different, `port` and credentials) parameters, with no change to code, stacks or the tenant registry.

#### Scenario: Host change
- **WHEN** the `host` parameter of a tenant changes to the new instance and the service restarts
- **THEN** the service connects to the new instance and no stack update is needed

### Requirement: Per-customer key reserved
The system SHALL create a KMS key with alias `alias/ccsuite/<alias>` for each tenant and record its alias in the tenant
registry. Encrypting data with it is out of scope.

#### Scenario: Key exists
- **WHEN** the step `kms-key` succeeds
- **THEN** the alias exists and is recorded for the tenant

### Requirement: Liquibase applied per tenant database
The step `migrations` SHALL apply the changelog of each unit to its tenant database as the migrator role with contexts
`schema,reference-data` only. The context `test-seed` SHALL never be applied. A changeset checksum mismatch SHALL fail the
step.

#### Scenario: Changelog takes the names of the customer
- **WHEN** the step `migrations` runs
- **THEN** the changelog is applied with the names of the roles and of the schema of that customer as properties, and the grants of its changesets go to those roles in that schema and not to the roles or the schema of the shared database

#### Scenario: Migrations applied
- **WHEN** the step `migrations` runs on an empty tenant database
- **THEN** every changeset of the unit is recorded in `DATABASECHANGELOG` of that database

#### Scenario: The changelog is the one of the pinned release
- **WHEN** a run was started with the release `latest` and the step `reserve-names` pinned a concrete release
- **THEN** the step `migrations` reads the changelog of that pinned release, the same one the stacks deploy, and never looks for a release called `latest`

#### Scenario: Migrations before the release is pinned
- **WHEN** the step `migrations` runs and no pinned release was recorded for the customer
- **THEN** the step fails with the code `release_not_pinned` before running Liquibase

#### Scenario: Test seed refused
- **WHEN** the contexts passed include `test-seed`
- **THEN** the step fails before running Liquibase

### Requirement: Fleet migration rollout
A release that adds changesets SHALL be applied to every active tenant database by a fleet run that records one result per
tenant and unit, continues past a failing tenant and reports the failures. Changesets SHALL remain compatible with the
previous service version.

#### Scenario: One tenant fails
- **WHEN** a fleet run migrates 10 tenants and one fails
- **THEN** nine are recorded `succeeded`, one `failed` with its error, and the run ends as `partial`
