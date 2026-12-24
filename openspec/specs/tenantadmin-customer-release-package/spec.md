# tenantadmin-customer-release-package Specification

## Purpose
TBD - created by archiving change tenantadmin-release-pipeline. Update Purpose after archive.
## Requirements
### Requirement: A release of the tenant admin API is complete only with its own objects
The publication of the unit `tenant-admin-api` SHALL upload `tenant-admin-api/<version>/package.zip`, `template.json`, the folder `changelog/` (its root file `db.changelog-root.yaml` last), `layers/database.zip`, `layers/utils.zip` and `layers.json`, and SHALL write `tenant-admin-api/latest.json` as `{ "version": "<version>" }` last, only when every one of those objects is in the bucket. It SHALL NOT write a pointer shared with another unit.

#### Scenario: Complete release
- **WHEN** the package, the template, the changelog, both layer packages and `layers.json` are uploaded
- **THEN** `tenant-admin-api/latest.json` names the version

#### Scenario: An upload fails
- **WHEN** an upload or the publication of a layer fails
- **THEN** `tenant-admin-api/latest.json` is not written and the previous release of the unit stays the newest

#### Scenario: Other units are not awaited
- **WHEN** `maestra` or `web` have no release at that version
- **THEN** the pointer of `tenant-admin-api` still moves and no `latest.json` outside the unit folder is written

### Requirement: The version names its time and its commit
A release version SHALL be `<UTC yyyymmddThhmmss>-<first 7 characters of the commit>`, built from a clock and the commit the build resolved. A commit identifier that is not 7 to 40 hexadecimal characters SHALL be rejected, and `latest` SHALL NOT be accepted as a version.

#### Scenario: Two builds
- **WHEN** two commits are built one after the other
- **THEN** their versions differ and the later one sorts after the earlier

#### Scenario: Bad commit
- **WHEN** the commit identifier holds a character that is not hexadecimal
- **THEN** the version is not built and nothing is published

### Requirement: The API release carries its layers
The build SHALL package the layers `database` and `utils` with `nodejs/node_modules/<name>` at the root of each zip, SHALL publish a layer version for each under the names `ccsuite-<env>-tenantadmin-database` and `ccsuite-<env>-tenantadmin-utils`, and SHALL write their ARNs to `layers.json` as `{ "databaseLayerArn": "...", "utilsLayerArn": "..." }`. The arguments of the layer command SHALL be validated and never interpolated into a shell.

#### Scenario: Layers published
- **WHEN** the release is built
- **THEN** both layer versions exist, `layers.json` holds their ARNs and the template references them by parameter, not by those ARNs

#### Scenario: Invalid name
- **WHEN** the environment or a layer name has a character outside the allowed shape
- **THEN** the command is not run and the build fails

### Requirement: The customer template wires the layers and runs outside the VPC
The template of a customer SHALL declare the parameters `DatabaseLayerArn` and `UtilsLayerArn`, SHALL set both layers on every function by `Ref`, SHALL remove any `VpcConfig` the packaged template carries, SHALL give every function that connects to the database `PGSSLMODE=require` and `NODE_EXTRA_CA_CERTS=/var/runtime/ca-cert.pem`, and SHALL declare no network parameter and contain no literal ARN, subnet or security group.

#### Scenario: Generated template
- **WHEN** the customer template is generated from the packaged one
- **THEN** every function lists both layers by `Ref`, no function has `VpcConfig`, and the declared parameters are the contract of the run plus the two layer parameters

#### Scenario: Packaged template with a VPC
- **WHEN** the packaged template carries a `VpcConfig` on a function
- **THEN** the customer template has none on that function

### Requirement: ADMIN reads the layers of the tenant admin release
A unit `tenant-admin-api` SHALL be complete in ADMIN only with `layers.json`, and the step that deploys its stack SHALL pass the two ARNs it holds as `DatabaseLayerArn` and `UtilsLayerArn`. A `layers.json` that is missing, is not JSON or lacks an ARN SHALL stop the step before any deployment with `release_layers_invalid`.

#### Scenario: Complete unit
- **WHEN** ADMIN resolves a release whose `tenant-admin-api` version holds `layers.json`
- **THEN** the parameters of the stack equal the declared parameters of the template and include both ARNs

#### Scenario: Missing layers file
- **WHEN** the version named by the pointer has no `layers.json`
- **THEN** the release is reported incomplete naming that object and nothing is deployed

#### Scenario: Broken layers file
- **WHEN** `layers.json` lacks `utilsLayerArn`
- **THEN** the step fails with `release_layers_invalid` before the stack is created

