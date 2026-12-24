# admin-platform-data-tier Specification

## Purpose
TBD - created by archiving change admin-backend-serverless-deploy. Update Purpose after archive.
## Requirements
### Requirement: The stack of a stage is a template per stage
The admin backend SHALL be created from `backend/cloudformation/template-<stage>.yml`, which declares the PostgreSQL instance, its
security group, the SSM parameters and the deployment pipeline of that stage. QA uses `template-qa.yml`.

#### Scenario: Template exists for a deployed stage
- **WHEN** a stage is deployed
- **THEN** `backend/cloudformation/template-<stage>.yml` exists and has the same contract as the others (a test covers every `template-*.yml`)

#### Scenario: Nothing of another system remains
- **WHEN** a template is read
- **THEN** it has no MySQL engine, no resource of another service and no literal token, password or account-specific secret

### Requirement: The database instance is encrypted and recoverable, and its reachability is a parameter
The instance SHALL have encrypted storage, retained backups and deletion protection, and its master password SHALL be managed by Secrets Manager.
Whether it is publicly accessible SHALL be the parameter `BDPublica`: `false` (production) makes it private, `true` (QA, development stage without a NAT
gateway, design D13) makes it reachable from the internet through the addresses of the parameter `CidrAccesoBD` only. The password of every database role
SHALL stay out of the template either way.

#### Scenario: Private instance
- **WHEN** `BDPublica` is `false`
- **THEN** the instance is not publicly accessible and the security group has no CIDR rule

#### Scenario: Public instance of a development stage
- **WHEN** `BDPublica` is `true`
- **THEN** the instance is publicly accessible and the security group adds one rule for port 5432 whose source is `CidrAccesoBD`, besides the one for the function group

#### Scenario: The engine version is explicit
- **WHEN** the template is read
- **THEN** the engine version is a parameter whose default names a minor version (for example `16.13`), never the major alone

#### Scenario: Instance survives a stack deletion
- **WHEN** the stack is deleted or the instance replaced
- **THEN** a final snapshot is taken (`DeletionPolicy` and `UpdateReplacePolicy` are `Snapshot`)

#### Scenario: Without the public switch only the application reaches the port
- **WHEN** the security group is read
- **THEN** it allows 5432 from the security group of the functions and of the bootstrap build, and a CIDR source appears only under the condition of `BDPublica`

### Requirement: SSM names use one prefix
Every SSM parameter of the unit SHALL be named `/ccsuite/<stage>/admin/<name>`. No name SHALL start with `/cc-suit` or `/cc-suite`.

#### Scenario: Params files and templates agree
- **WHEN** `serverless/params.<stage>.yml` reads `${ssm:/ccsuite/<stage>/admin/<name>}`
- **THEN** the template of that stage, the executor template or the bootstrap secret list creates `<name>`

#### Scenario: Old spelling is rejected
- **WHEN** any file of `backend/` (templates, params, source, docs) contains an SSM path starting with `/cc-suit`
- **THEN** a test fails and names the file

### Requirement: Secrets are never in a template
No template, parameter file or script default SHALL hold a password, key or token.

#### Scenario: Secret parameters are created out of band
- **WHEN** the bootstrap runs
- **THEN** each secret is stored as a SecureString parameter and its value appears in no log or output

### Requirement: The admin API has its own address
The stack template of a stage SHALL create the ACM certificate, the API Gateway custom domain and the Route 53 record of the admin API, and the functions stack SHALL map its HTTP API to that domain.

#### Scenario: Certificate is validated by DNS in the stage zone
- **WHEN** the template is read
- **THEN** it declares one certificate for `<SubDominioApi>.<Dominio>` with `ValidationMethod` DNS and the hosted zone of the stage in `DomainValidationOptions`

#### Scenario: Domain and record point at each other
- **WHEN** the template is read
- **THEN** the custom domain is regional with TLS 1.2 and uses that certificate, and an alias A record of the same name targets the regional domain name and hosted zone id of the custom domain

#### Scenario: The API is mapped to the domain
- **WHEN** `serverless.yml` is parsed
- **THEN** it declares an API mapping from the HTTP API (`$default` stage) to the domain read from `${param:apiDomainName}`, and `params.dev.yml` and `params.qa.yml` read it from `/ccsuite/<stage>/admin/api-domain-name`

#### Scenario: Local stage needs no domain
- **WHEN** `serverless package --stage local` evaluates the params
- **THEN** no mapping is created and no AWS lookup is needed

