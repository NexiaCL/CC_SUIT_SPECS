## Context

State on 2026-12-11: `backend/serverless.yml` packages four functions and declares no resource. `params.<stage>.yml` reads
fifteen `${ssm:/cc-suit/admin/<stage>/…}` names, while the provisioning code uses `/ccsuite/<env>/…`. `backend/cloudformation/template-qa.yml`
is a copy of another system's stack (MySQL, literal GitHub token and password). Only the queues and roles of `deploy/provisioning-executor.yml` exist as code,
and that template only has Outputs. The database host, the passwords and the keys are created by hand. `api` and `k1Relay`
declare no VPC, so a private instance would be unreachable for them. No AWS credentials are available in this workspace.

## Decisions

- **D1 One template per stage, ordered by the pipeline.** `backend/cloudformation/template-<stage>.yml` creates the instance, the
  non-secret SSM parameters, the roles and the pipeline. Serverless v3 resolves `${ssm:}` while packaging, so a secret cannot be
  created and read in the same deploy; the pipeline stages solve it by order: Source, Executor (CloudFormation action on
  `deploy/provisioning-executor.yml`), Bootstrap (CodeBuild in the VPC), Layers, Functions. The stack is created once by hand; later
  deploys are pipeline runs. A test covers every `template-*.yml`, QA first.
- **D2 Instance.** `AWS::RDS::DBInstance`, PostgreSQL 16 with an explicit minor version in a parameter (`VersionPostgres`; RDS no longer creates instances from the major alone, found by `cfn-lint` W3691), `db.t4g.micro` (parameter), encrypted, not public, `DeletionProtection`,
  backups 7 days, `MultiAZ` a parameter, `ManageMasterUserPassword: true`, `DeletionPolicy`/`UpdateReplacePolicy: Snapshot`. The
  template creates the instance security group (5432 from the function and bootstrap security groups only) and a DB subnet group
  from the subnet parameters.
- **D3 One SSM prefix.** `/ccsuite/<stage>/admin/<name>`, homologated with `/ccsuite/<env>/tenants|db-instances|platform` of the
  provisioning code. It is not under `platform/`, which customer roles may read. Non-secret values are `AWS::SSM::Parameter`
  (String) in the template that owns them; secrets are SecureString written only by the bootstrap. Names:
  `db-host`, `db-port`, `db-name` (data tier); `db-migrator-password`, `db-app-password`, `db-platform-password`, `k1-service-key`, `signin-throttle-key`
  (bootstrap); `provisioning-queue-arn`, `provisioning-queue-url`, `provisioning-role-arn`, `provisioning-stack-role-arn`,
  `provisioning-release-bucket`, `invitation-from-address`, `provisioning-security-group-ids`, `provisioning-subnet-ids` (executor
  and network inputs). `params.dev.yml`, `params.qa.yml`, the config test and the docs follow. `cc-suite` stays as the token audience.
- **D4 Source and credentials.** GitHub through a CodeConnections ARN parameter, as `frontend/cloudformation/template.qa.yml`. The
  `GitHubOAuthToken`, `BDPassword` and every other literal of the old template are deleted.
- **D5 Roles.** One CodeBuild role per stage of the pipeline (bootstrap, layers, functions), each with the services it needs
  instead of `Action: "*"`; the functions build may pass roles and manage CloudFormation, Lambda, API Gateway, SQS, Events, logs,
  ECR and the artifact bucket. The pipeline role may only start those builds, run the executor stack action and use the connection.
- **D6 Bootstrap.** `scripts/bootstrap-environment.ts` (CodeBuild, VPC) reads the master secret and `db-host`, creates `admin_migrator`,
  `admin_app_platform` and `admin_app_tenant` with the attributes of `docker/initdb/01-roles.sql`, writes the SecureString parameters only when absent, then
  applies the database setup of `docker/initdb/02-database.sql` (owner, grants) and runs Liquibase as the migrator. A secret that exists is never regenerated; a role that exists gets its stored password again. The script prints names, never values. Its logic is one function over ports (`src/deploy/bootstrap.ts`); the script only wires AWS, `pg` and the Liquibase CLI. Role SQL is shared with `src/db/instance-admin.ts`, not copied.
- **D7 Functions in the VPC.** `api`, `k1Relay`, `provisioningWorker` and `provisioningRequeue` get the stage security groups and subnets.
- **D8 Contract tests.** Jest reads the YAML (intrinsic tags kept as nodes) and asserts: private/encrypted instance, snapshot policies, no CIDR
  ingress, no default on a password-like parameter, pipeline stage order, every SSM name under `/ccsuite/<stage>/admin/`, every `${ssm:}` of
  the params files owned, and no `/cc-suit` SSM path anywhere in `backend/`.
- **D9 Address of the API.** `template-<stage>.yml` creates `AWS::CertificateManager::Certificate` (DNS validation in the hosted zone given
  as parameter), `AWS::ApiGatewayV2::DomainName` (REGIONAL, TLS 1.2) and an `AWS::Route53::RecordSet` alias A in that zone for
  `<SubDominioApi>.<Dominio>`. The HTTP API is created by the functions stack, so the mapping lives in `serverless.yml`
  (`resources`: `AWS::ApiGatewayV2::ApiMapping` to the domain, `$default` stage); the domain name is read from SSM `api-domain-name`, a parameter
  of the stack. The certificate is regional, in the region of the stack (an HTTP API custom domain does not use us-east-1 certificates
  unless the region is us-east-1). The Route 53 zone must exist: it is a required parameter.
- **D10 Recorded deviations of the push gate.** This unit differs from MAESTRA and TENANT_ADMIN in `eslint.config.mjs` (driver boundary),
  `scripts/check-secrets.sh` (the `backend/` layout, layers, buildspec `cd` lines) and the hooks (they live at the repository root and run
  in `backend/`). `scripts/shared-drift-accepted.txt` lists each accepted path with its reason; `check-shared-drift.sh` reports those as
  accepted and still fails for any other difference. Nothing is skipped by a flag and the hook is not bypassed. The list is removed when the
  sibling units adopt the same files.
- **D11 Slow git gates have an off switch.** `pre-commit` (typecheck, lint, secrets, unit tests) and `pre-push` (`verify`, with the database
  suites) take minutes. While the file `.githooks/DISABLED` exists both hooks print that they were skipped and exit 0; deleting the file
  enables them again, and nothing else changes. The hooks stay as they are, `commit-msg` (Conventional Commits, instant) stays on, and
  `npm run verify` still runs by hand and in the pipeline. The file says why it exists. A hook that is edited or commented out instead
  is caught by `tests/scaffold/pre-push-database-down.test.ts`.
- **D12 Not deployed here.** No credentials: the first stack creation is manual. `cfn-lint` runs when installed.

- **D13 Public instance in QA, no NAT (decided 2026-12-12).** A CodeBuild project or a function inside a VPC has no route to the internet unless the
  subnets go through a NAT gateway, which the owner does not want to pay for in a development stage. A private instance would then make the install
  phase of the Bootstrap build time out (npm, Liquibase, certificate bundle) and cut the functions off from SQS and the other AWS APIs. So `template-qa.yml`
  has `BDPublica` (default `true`) and `CidrAccesoBD` (default `0.0.0.0/0`, because the addresses of a CodeBuild outside a VPC are not fixed): the
  instance is public, the bootstrap build has no `VpcConfig`, and `params.qa.yml` gives the functions empty `vpc` lists. Protection that remains: TLS is
  verified by the client, the master password lives in Secrets Manager, the role passwords are random and generated by the bootstrap. Production sets
  `BDPublica` to `false`, which restores the private instance, the VPC build and the `vpc` params read from SSM (needs a NAT or VPC endpoints plus a
  way to download the dependencies). Switching a stage from public to private is an update of the stack plus the two params; the private path is
  covered by template tests, not run here.

## Risks

- The old template has literal credentials in its history; they must be rotated by their owners (reported, not fixable here).
- A wrong security group or subnet in the data-tier parameters leaves the functions without a route. Mitigation: smoke check
  after bootstrap (`SELECT 1` as each role) and the ordered deploy fails before the functions are published.
- `api` in a VPC adds cold-start time and an ENI quota. Accepted for stages with a private instance; QA keeps the functions outside the VPC (D13).
- A public instance open to `0.0.0.0/0` is reachable by anyone who has a valid role and password; it is accepted for QA only and must be narrowed
  (`CidrAccesoBD`) when the addresses are known, and replaced by a private instance in production.
- Replacing the instance by a parameter change loses nothing (final snapshot) but changes the host; the SSM parameter updates
  with the stack and the next function deploy picks it up.

## Open Questions

None blocking. The VPC, subnets and function security group of each stage are inputs the owner supplies at the first deploy.
