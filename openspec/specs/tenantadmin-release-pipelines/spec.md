# tenantadmin-release-pipelines Specification

## Purpose
TBD - created by archiving change tenantadmin-release-pipeline. Update Purpose after archive.
## Requirements
### Requirement: Every change of the QA branch publishes the API release without a manual step
A push to the QA branch of `CC_SUIT_TENANT_ADMIN` SHALL start a build outside the VPC that installs `backend` from its lockfile, packages the layers, runs the unit suite and, only when it passes, publishes the `tenant-admin-api` release with the bucket name read from `/ccsuite/<env>/admin/provisioning-release-bucket`. The buildspec SHALL NOT contain a bucket name, an account identifier or a secret.

#### Scenario: Green push
- **WHEN** a commit is pushed to the QA branch and the unit suite passes
- **THEN** a complete release with that commit in its version is in the bucket and `tenant-admin-api/latest.json` names it

#### Scenario: Red push
- **WHEN** the unit suite fails
- **THEN** nothing is published and `tenant-admin-api/latest.json` is unchanged

#### Scenario: Buildspec contents
- **WHEN** the buildspec is read
- **THEN** it runs `npm ci` before the tests, the tests before the publication, and holds no literal bucket, account or secret

### Requirement: Every change of the QA branch publishes the web release without a manual step
The same push SHALL start a second build that installs `frontend` and `backend` from their lockfiles, runs the console unit suite and, only when it passes, builds the console with `build:release` and publishes the `web` release.

#### Scenario: Green push
- **WHEN** the console suite passes
- **THEN** a complete web release is in the bucket and `web/latest.json` names it

#### Scenario: Red console
- **WHEN** the console suite or its build fails
- **THEN** nothing of `web/` is written and the API release is unaffected

### Requirement: Each build can do only what its unit needs
The role of the API build SHALL write only under `tenant-admin-api/` of the release bucket, SHALL publish only layers named `ccsuite-<env>-tenantadmin-*` and SHALL read only the SSM parameter of the bucket name. The role of the web build SHALL write only under `web/`, SHALL have no Lambda permission and SHALL read only that parameter. Neither role SHALL create or change a stack, a role or a database.

#### Scenario: API role
- **WHEN** the template of the API pipeline is parsed
- **THEN** its build role has no write permission outside `tenant-admin-api/`, no layer permission on another name and no SSM permission other than the bucket parameter

#### Scenario: Web role
- **WHEN** the template of the web pipeline is parsed
- **THEN** its build role has no write permission outside `web/` and no `lambda:*` action

### Requirement: The pipelines are separate stacks and leave the site stack alone
The two pipelines SHALL be defined in `backend/deploy/release-pipeline/template-release-api.yml` and `template-release-web.yml`, each with one artifact bucket whose objects expire, one CodeBuild project outside the VPC and one CodePipeline whose source is the QA branch with change detection. `frontend/cloudformation/template.qa.yml` SHALL NOT be modified.

#### Scenario: Pipeline shape
- **WHEN** a template is parsed
- **THEN** it holds one pipeline with a source stage on the branch parameter and a build stage with its project, and the project has no VPC configuration

#### Scenario: Site template
- **WHEN** this change is complete
- **THEN** `frontend/cloudformation/template.qa.yml` is identical to its state before the change

#### Scenario: Creation needs approval
- **WHEN** a stack of these templates would be created in AWS
- **THEN** it is done once, by hand, with the user's explicit approval, and never by a build

