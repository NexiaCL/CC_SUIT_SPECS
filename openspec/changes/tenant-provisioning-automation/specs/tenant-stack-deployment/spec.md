## ADDED Requirements

### Requirement: Independent stacks per customer
The system SHALL deploy, for each customer, a tenant admin API stack, a tenant admin web stack and a Maestra services
stack, each named with the alias and the environment. A stack of one customer SHALL NOT reference resources of another.

#### Scenario: Stack names
- **WHEN** `comercialcastro` is provisioned in `qa`
- **THEN** the stacks `comercialcastro-qa-tenant-admin-api`, `comercialcastro-qa-tenant-admin-web` and `comercialcastro-qa-maestra` exist

#### Scenario: Customers do not share stacks
- **WHEN** a stack of `lan` is updated or deleted
- **THEN** the stacks of `comercialcastro` are unchanged

### Requirement: Configuration injected per customer
Each service stage SHALL receive its customer through the stage name and read database configuration from the SSM prefix
of that customer. The web stack SHALL receive its `config.json` (API base URLs of the customer) and the CSP origins as
parameters.

#### Scenario: Service connects to its own database
- **WHEN** the Maestra service of `lan` starts
- **THEN** it reads `/ccsuite/<env>/tenants/lan/maestra/db/*` and connects only to `t_lan`

#### Scenario: Web points to the customer API
- **WHEN** the web stack of `lan` is deployed
- **THEN** its `config.json` has `apiBaseUrl` `https://api.lan.nexia.cl` and `issuerBaseUrl` the identity origin (the console signs in and accepts invitations there), and the CSP allows only those two origins

#### Scenario: The worker of a deployed stage knows the identity origin
- **WHEN** the worker of the stage `qa` or `dev` starts
- **THEN** it receives `PROVISIONING_IDENTITY_ORIGIN` as `https://` plus the API domain ADMIN publishes in SSM (`/ccsuite/<env>/admin/api-domain-name`), the same domain that serves the key set of the issuer

#### Scenario: No identity origin configured
- **WHEN** the web stack of a customer is about to be deployed and the worker has no identity origin
- **THEN** the step fails with `identity_origin_missing` before deploying anything, because a console without `issuerBaseUrl` cannot load

### Requirement: Web stack serves the customer front
The web stack SHALL serve the console at the customer zone name using the certificate recorded by the run and SHALL keep
the existing private bucket, origin access control, security headers and cache rules.

#### Scenario: Front reachable
- **WHEN** the step `tenant-admin-web` succeeds
- **THEN** `https://admin.<alias>.nexia.cl/` returns the console and `https://admin.<alias>.nexia.cl/config.json` has `Cache-Control: no-cache`

### Requirement: Smoke checks before activation
The step `smoke-checks` SHALL verify, for the new customer, that the front returns 200, each API health route returns 200,
and each service can open a connection to its tenant database with the application role.

#### Scenario: One endpoint down
- **WHEN** the Maestra health route returns 503
- **THEN** the step is `failed` naming the endpoint and the tenant is not activated

### Requirement: Deploy by CloudFormation, reusing repository templates
The run SHALL deploy each stack by calling CloudFormation directly (create or update, wait for completion, read outputs)
and SHALL NOT depend on a CodeBuild project. It SHALL use the template kept in each repository, passing only parameters,
so that the same file deploys a customer by hand and by the run.

#### Scenario: Same template
- **WHEN** the web step runs
- **THEN** it deploys `web/cloudformation/template.qa.yml` of the tenant admin repository with the customer parameters through CloudFormation

#### Scenario: The roles of a customer carry the runtime boundary
- **WHEN** the step of a service stack runs
- **THEN** it passes `PermissionsBoundaryArn`, the ARN of the tenant runtime boundary of the environment that the executor stack publishes to SSM (`/ccsuite/<env>/admin/tenant-runtime-boundary-arn`) and the worker receives as `PROVISIONING_PERMISSIONS_BOUNDARY_ARN`, since the deployment role may create a role only with that boundary

#### Scenario: The role of a customer holds only valid statements
- **WHEN** the release of the tenant admin API or of Maestra is turned into the template of a customer
- **THEN** the role keeps no statement that the packaged stage left for operator tools (SSM reads under the stage `local` whose ARN holds the unresolved text `#{AWS::Region}`), since IAM rejects it as unparsable, and holds only the log statement and the two configuration statements of the customer

#### Scenario: A stack left rolled back is deleted with the deployment role
- **WHEN** a stack of a customer is found in `ROLLBACK_COMPLETE` and the step runs again
- **THEN** the worker deletes it passing the deployment role (`RoleARN`), as for create and update, since the executor policy allows `DeleteStack` only under that role, and then creates it again

#### Scenario: The deployment role can publish and list function versions
- **WHEN** a customer template holds `AWS::Lambda::Version` resources and scheduled rules
- **THEN** the deployment role, limited to the functions and rules of the environment, may list the versions of a function (`lambda:ListVersionsByFunction`) and the targets of a rule (`events:ListTargetsByRule`), which CloudFormation calls to create those resources

#### Scenario: The stacks of a customer export no names
- **WHEN** the release of Maestra is turned into the template of a customer
- **THEN** its outputs carry no `Export`, since export names are unique per account and region and the template of the tenant admin API already takes `<alias>-<env>-HttpApiId` and the other names for the same customer; nothing imports them and the run reads the outputs of each stack by name

#### Scenario: The stacks of a customer name no resource alike
- **WHEN** the release of Maestra is turned into the template of a customer
- **THEN** the physical names that the template of the tenant admin API of the same customer also takes are different: the function and the log group of the API are called `<alias>-<env>-maestraApi` and the role `<alias>-<env>-maestra-lambda-role`; the other functions keep their names (`tenantBootstrap`, which the run invokes by name, `profileLoad`, `feedRetention`) because only Maestra has them, and every name still matches the patterns the deployment role and the executor allow (`*-<env>-*`)

#### Scenario: Stack failure
- **WHEN** CloudFormation rolls a stack back
- **THEN** the step is `failed` with the failing resource and its reason, without secrets
