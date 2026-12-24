# maestra-customer-release-package Specification

## Purpose
TBD - created by archiving change maestra-aws-runtime-adapters. Update Purpose after archive.
## Requirements
### Requirement: A release of Maestra carries its layers
The publication of a Maestra release SHALL upload the packages of the layers `database` and `utils` under `maestra/<version>/layers/<name>.zip`, SHALL publish a layer version for each and SHALL write their ARNs to `maestra/<version>/layers.json`, from which the run reads them. A release of the unit without both zips and `layers.json` SHALL be incomplete: the pointer `maestra/latest.json` SHALL NOT be updated for it. The layers SHALL be the ones the handlers import by name (`database`, `utils`), built from the same sources as the package of the functions.

#### Scenario: Complete release
- **WHEN** the package of the functions, the template, the changelog, both layers and `layers.json` are uploaded
- **THEN** `maestra/latest.json` names the version

#### Scenario: A layer is missing
- **WHEN** the upload or the publication of one layer fails
- **THEN** `maestra/latest.json` is not written and the previous release of the unit stays the newest

### Requirement: Every change of the QA branch produces a complete release without a manual step
A push to the QA branch of the Maestra repository SHALL start a build outside the VPC that installs from the lockfile, runs the unit suite, and only when it passes runs the publication of the release. The version SHALL be `<UTC yyyymmddThhmmss>-<sha7 of the commit>`, so two builds never share a version and the versions sort by time. The bucket name SHALL be read from `/ccsuite/<env>/admin/provisioning-release-bucket` and SHALL NOT be written in the repository. The role of the build SHALL write only under `maestra/` of that bucket, publish versions only of layers named `ccsuite-<env>-maestra-*`, and read only that one SSM parameter.

#### Scenario: Green push
- **WHEN** a commit is pushed to the QA branch and the unit suite passes
- **THEN** a release with that commit in its version appears complete in the bucket and `maestra/latest.json` names it

#### Scenario: Red push
- **WHEN** the unit suite fails
- **THEN** nothing is published and `maestra/latest.json` is unchanged

#### Scenario: Two pushes in a row
- **WHEN** two commits are built one after the other
- **THEN** each has its own version and `maestra/latest.json` names the one whose publication finished last

#### Scenario: The role cannot do more
- **WHEN** the template of the build is generated
- **THEN** its role has no write permission outside `maestra/`, no permission on layers of another name and no SSM permission other than reading the bucket parameter

### Requirement: The customer template wires the layers and runs outside the VPC
The template of a customer SHALL declare the parameters `DatabaseLayerArn` and `UtilsLayerArn`, SHALL set both layers on every function by `Ref`, and SHALL NOT contain a `VpcConfig`, a subnet, a security group or a layer ARN as a literal. It SHALL NOT declare any network parameter.

#### Scenario: Generated template
- **WHEN** the customer template is generated from the packaged one
- **THEN** every function lists both layers by `Ref`, no function has `VpcConfig`, and the declared parameters are exactly the contract of the run plus the two layer parameters

#### Scenario: Handler import
- **WHEN** a function of the package starts with only its own code and the two layers
- **THEN** the imports of `database` and `utils` resolve

### Requirement: The functions reach the database over TLS
Every function of the customer template SHALL have `PGSSLMODE=require` and `NODE_EXTRA_CA_CERTS=/var/runtime/ca-cert.pem` in its environment, as the functions of the ADMIN unit do (every function of Maestra connects to the database), and SHALL have no database credential in its configured environment: those are read from SSM when the function starts.

#### Scenario: Every function
- **WHEN** the customer template is generated
- **THEN** each function has both TLS variables and no variable whose name starts with `DB_`

### Requirement: Each function can read the SSM paths it needs and no others
The execution role of each function SHALL allow `ssm:GetParametersByPath` (and the single-parameter reads) and the decryption through SSM only on `/ccsuite/<env>/tenants/<alias>/*` and `/ccsuite/<env>/platform/*`, and SHALL NOT allow writing any parameter. Narrowing the paths to the unit (`.../maestra/*`) needs a change of the generic customer template that both units share, and is left to a change that touches both. The roles SHALL keep the names `<Stage>-<Environment>-<suffix>` and the permission boundary of the tenant runtime.

#### Scenario: Role of the API
- **WHEN** the template is generated
- **THEN** the role of `api` has the two read paths, no write action on SSM, and the boundary

### Requirement: A run pins the newest complete version of each unit as one release
When a run asks for the newest release, ADMIN SHALL read the pointer of each unit (`tenant-admin-api`, `maestra`, `web`), SHALL check that each unit is complete at its pointed version, and SHALL write the manifest `release-manifests/<id>.json` with the three versions, where `<id>` is `m-` followed by the first 16 hex characters of a hash of the three versions. The id SHALL be the single pinned release version of the run. Every key of a unit SHALL be built from the version the manifest names for that unit. A release version that is not a manifest id SHALL mean that one version for every unit. A unit that is not complete SHALL fail the run with `release_incomplete`, naming the missing objects of that unit.

#### Scenario: Three units, three versions
- **WHEN** the pointers name `a1` for the tenant admin, `b2` for Maestra and `c3` for the web
- **THEN** the pinned release is a manifest id, and the package of Maestra is read from `maestra/b2/package.zip` and that of the tenant admin from `tenant-admin-api/a1/package.zip`

#### Scenario: The same combination twice
- **WHEN** two runs start while the pointers are unchanged
- **THEN** both pin the same manifest id and the second write changes nothing

#### Scenario: A newer version is published during a run
- **WHEN** `maestra/latest.json` moves after the run pinned its release
- **THEN** every later step of that run, and its retries, still read the pinned versions

#### Scenario: A concrete version
- **WHEN** a run is pinned to a concrete version that is not a manifest id
- **THEN** every unit is read at that version, as before

#### Scenario: A unit without a complete release
- **WHEN** `maestra/latest.json` names a version whose layers file is missing
- **THEN** the run fails with `release_incomplete` naming that file, and no manifest is written

### Requirement: The template contract stays exact
The parameters the executor passes SHALL equal the parameters the template declares: the executor SHALL pass `DatabaseLayerArn` and `UtilsLayerArn` from the `layers.json` of the Maestra version the manifest names, and CloudFormation SHALL receive no parameter the template does not declare.

#### Scenario: Executor and template agree
- **WHEN** the unit test of the executor builds the parameters for the Maestra stack
- **THEN** the set equals the declared parameters of the generated template

### Requirement: The deployment role can read the layer versions the functions reference
The policy of the role CloudFormation assumes to deploy a customer stack (`deploy/provisioning-executor.yml` of the ADMIN unit) SHALL allow `lambda:GetLayerVersion` on the layer versions of its environment (`layer:ccsuite-<env>-*:*`) and on no other layer.

#### Scenario: Policy and template agree
- **WHEN** the contract test reads the template of a customer and the policy
- **THEN** the template references layers and the policy holds that single read statement, with no wildcard resource

