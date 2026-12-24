# admin-deploy-flow Specification

## Purpose
TBD - created by archiving change admin-backend-serverless-deploy. Update Purpose after archive.
## Requirements
### Requirement: The pipeline deploys in a fixed order
The pipeline created by `template-<stage>.yml` SHALL take the source from GitHub through CodeConnections and run, in order: the executor stack,
the database bootstrap, the layers, the functions. Each build SHALL have a role limited to what its stage needs.

#### Scenario: Stage order
- **WHEN** the pipeline resource is read
- **THEN** its stages are Source, Executor, Bootstrap, Layers, Functions in that order

#### Scenario: Builds that touch the database run in the VPC
- **WHEN** the bootstrap project is read
- **THEN** it has the VPC, subnets and security group of the stage

### Requirement: Every SSM reference of a stage has an owner
Each `${ssm:/ccsuite/<stage>/admin/<name>}` read by `serverless/params.<stage>.yml` SHALL be created by a template or by the bootstrap script, and a test
SHALL fail when one has no owner.

#### Scenario: A parameter is read but nobody creates it
- **WHEN** a params file reads a name that no template and no bootstrap secret creates
- **THEN** the contract test fails and names the parameter

### Requirement: The bootstrap is idempotent
The bootstrap SHALL create the roles `admin_migrator`, `admin_app_platform` and `admin_app_tenant`, store their passwords and the service keys, and apply
the Liquibase changelog; running it again SHALL change nothing that already exists.

#### Scenario: First run
- **WHEN** the instance is empty and the secrets are absent
- **THEN** the roles exist without superuser and without BYPASSRLS, the SecureString parameters exist and the schema is migrated

#### Scenario: Second run
- **WHEN** the same stage is bootstrapped again
- **THEN** passwords and keys keep their value and the migration applies no changeset

### Requirement: The functions that use the database run in the VPC only when the instance is private
`api`, `k1Relay`, `provisioningWorker` and `provisioningRequeue` SHALL declare `vpc` from the stage params `provisioningSecurityGroupIds` and
`provisioningSubnetIds`. A stage whose instance is public (`BDPublica` true) SHALL set both to empty lists, so the functions stay outside the VPC and
keep their access to the AWS services without a NAT gateway; a stage with a private instance SHALL read them from SSM.

#### Scenario: Config test
- **WHEN** `serverless.yml` is parsed
- **THEN** every function with `DB_HOST` has `vpc.securityGroupIds` and `vpc.subnetIds` taken from those params

#### Scenario: Public QA instance
- **WHEN** `params.qa.yml` is read
- **THEN** both params are empty lists and a comment names `BDPublica` as the reason

### Requirement: The bootstrap build is in the VPC only when the instance is private
`BootstrapBuild` SHALL carry `VpcConfig` only under the condition that `BDPublica` is `false`. With a public instance it runs outside the VPC, where
it reaches the internet (npm, Liquibase, the RDS certificate bundle) and the AWS APIs.

#### Scenario: Template test
- **WHEN** the template is read
- **THEN** the `VpcConfig` of the bootstrap build is wrapped in `Fn::If` on the condition of `BDPublica`

### Requirement: Local stage stays free of AWS
The `local` stage SHALL resolve its parameters without reading AWS: no `${ssm:}` reference is evaluated and no credentials are needed.

#### Scenario: Package for local
- **WHEN** `serverless package --stage local` evaluates the params
- **THEN** it resolves no `${ssm:}` and needs no credentials

### Requirement: The push gate accepts only recorded deviations
`check-shared-drift.sh` SHALL fail on any difference of a shared file against a sibling unit except the paths listed, with a reason, in `scripts/shared-drift-accepted.txt`.

#### Scenario: A listed difference
- **WHEN** a shared file that differs from a sibling is listed as accepted
- **THEN** the script names it as an accepted deviation and exits 0

#### Scenario: An unlisted difference
- **WHEN** any other shared file differs
- **THEN** the script lists it and exits 1

#### Scenario: A listed pattern for files that only the sibling has
- **WHEN** the sibling has hooks at its root that this unit keeps at the repository root and the list has `.githooks/*`
- **THEN** those entries are accepted

### Requirement: Every buildspec locates the backend directory from the source root
Each buildspec SHALL enter the backend directory with `cd $CODEBUILD_SRC_DIR/$DIRECTORIO` in every phase that changes directory, because CodeBuild runs the
commands of all phases in one shell, so a relative `cd $DIRECTORIO` in a later phase resolves against the directory an earlier phase already entered. A test
SHALL fail when a buildspec uses a relative `cd $DIRECTORIO` outside `install`'s first command.

#### Scenario: Build phase after install
- **WHEN** `install` ran `cd $DIRECTORIO && npm ci` and the `build` phase enters the backend directory again
- **THEN** the build phase resolves it from `$CODEBUILD_SRC_DIR`, so the second `cd` does not fail with "can't cd to backend"

### Requirement: A failed bootstrap says what failed without printing a secret
The bootstrap SHALL print, on failure, the error kind, its `code` when it has one (for example `ECONNREFUSED`, `ETIMEDOUT`, `28P01`), its message and, for
the Liquibase child process, the tail of its standard error. Every secret value the run has read or generated SHALL be replaced by `***` in that text.

#### Scenario: The database cannot be reached
- **WHEN** the connection fails with a driver error that has a `code`
- **THEN** the log shows the kind, the code and the message, so the cause (network, TLS, credentials) can be told apart

#### Scenario: A secret appears in the text of an error
- **WHEN** the message or the child's standard error contains the master or the migrator password
- **THEN** the printed text shows `***` in its place

### Requirement: The bootstrap reports whether the database port is reachable before it logs in
Before opening the administrator connection the bootstrap SHALL resolve the host and try a TCP connection to its port, and print the address it resolved
and the result (reachable, or the error code). A timeout of the login that follows can then be told apart: network path (DNS, security group, subnets)
when the TCP step failed, TLS or credentials when it succeeded.

#### Scenario: The port is reachable
- **WHEN** the host resolves and accepts a TCP connection
- **THEN** the log shows the resolved address and `tcp reachable`

#### Scenario: The port is not reachable
- **WHEN** the connection is refused, times out or the host does not resolve
- **THEN** the log shows `tcp failed` with the error code, and the bootstrap goes on to its own failure message

### Requirement: The bootstrap re-runs against roles that already exist, with the role of a managed instance
For a role that already exists the bootstrap SHALL change only its login and password, and SHALL read its attributes instead, because the administrator of a
managed instance is not a superuser and PostgreSQL 16 refuses it an `ALTER ROLE` that names `SUPERUSER` or `BYPASSRLS`, even to deny them: when the role
is a superuser or has `BYPASSRLS`, `CREATEROLE` or `CREATEDB` the bootstrap SHALL stop with an error that names the role and the attribute and leaves the
repair to a person. A role that does not exist SHALL be created with the safe attributes as before. A failure that carries the `detail` or `hint` of the
database SHALL print them, after the secrets are hidden.

#### Scenario: Second run
- **WHEN** the three roles exist with the safe attributes
- **THEN** each one receives `ALTER ROLE ... LOGIN PASSWORD ...` with no `SUPERUSER`, `BYPASSRLS`, `CREATEROLE` or `CREATEDB` keyword

#### Scenario: A role drifted
- **WHEN** an existing role has `BYPASSRLS`
- **THEN** the bootstrap fails before changing it, and the message names the role and `BYPASSRLS`

#### Scenario: Detail of a database error
- **WHEN** the driver error has a `detail`
- **THEN** the log shows it after the message

### Requirement: The API of a deployed stage accepts the origin of its console
A stage with a console SHALL list its public origin in `corsAllowedOrigins` of `serverless/params.<stage>.yml`, as an `https` origin without a path and never
`*`. For QA that origin is `https://cc-admin-qa.nexia.cl`.

#### Scenario: QA console
- **WHEN** `params.qa.yml` is read
- **THEN** `corsAllowedOrigins` is exactly `["https://cc-admin-qa.nexia.cl"]`

### Requirement: The slow git gates can be switched off without being removed
While `.githooks/DISABLED` exists, `pre-commit` and `pre-push` SHALL skip their checks with a visible notice; `commit-msg` SHALL keep checking.

#### Scenario: Switch present
- **WHEN** `.githooks/DISABLED` exists and a commit stages a failing unit test, or a push follows a failing `verify`
- **THEN** the commit and the push succeed and the hook prints that it was skipped

#### Scenario: Switch absent
- **WHEN** the file is deleted
- **THEN** both hooks run their full checks as before

#### Scenario: Message format stays enforced
- **WHEN** the switch is present and a commit message is not a Conventional Commit
- **THEN** the commit is rejected

