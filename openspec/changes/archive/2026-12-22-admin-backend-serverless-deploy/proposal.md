## Why

`CC_SUIT_ADMIN/backend/serverless.yml` only packages the functions: it declares no AWS resource, and nothing deploys it.
`backend/cloudformation/template-qa.yml` is a copy of another system's stack ("Facturacion Virtual": MySQL, six pipelines of
other services, a GitHub token and a database password as parameter defaults, SSM names such as `BDHost-<system>-<env>`). The
SSM parameters the stages read are named `/cc-suit/admin/<stage>/…` while the rest of the platform uses `/ccsuite/<env>/…`, and
no template creates them. A new environment cannot be built from the repository.

## What Changes

- `backend/cloudformation/template-<stage>.yml` is the stack of one environment of the admin backend: the PostgreSQL
  instance, the SSM parameters and the deployment pipeline. QA is deployed first, so `template-qa.yml` is rewritten; other stages get
  their own `template-<stage>.yml` when they are deployed (same contract, checked by a test over every `template-*.yml`).
- The pipeline (GitHub through CodeConnections, as in `frontend/cloudformation/template.qa.yml`) runs in this order: executor
  stack (`deploy/provisioning-executor.yml`), bootstrap of the database (roles, secrets, Liquibase), layers, functions.
- The stack gives the admin API its own address: an ACM certificate validated by DNS, an API Gateway custom domain (regional) and the Route 53
  alias record in the zone of the stage. `serverless.yml` maps the HTTP API of the functions to that domain.
- One SSM naming for every parameter of the unit: `/ccsuite/<stage>/admin/<name>`. `cc-suit` and `cc-suite` disappear from SSM
  names, `params.*.yml`, tests and docs (`cc-suite` stays as the JWT audience, which is not an SSM name).
- Literal credentials leave the template: the master password is managed by Secrets Manager, the GitHub token is replaced
  by a CodeConnections ARN, secrets of the unit are SecureString parameters written by the bootstrap.
- `deploy/provisioning-executor.yml` publishes its outputs and network inputs as SSM parameters under the same prefix.
- `backend/codebuild/` holds the buildspecs of the pipeline (`buildspec.yaml` for the functions, `buildspec.layer.yaml` for the layers, `buildspec.bootstrap.yaml`); `bootstrap-environment` script creates roles and secrets idempotently.
- `api` and `k1Relay` join the VPC. Contract tests read the templates and `params.*.yml`.

## Capabilities

### New Capabilities
- `admin-platform-data-tier`: the stack template of a stage declares the database instance and the parameters of the admin unit.
- `admin-deploy-flow`: one ordered, repeatable deploy of a stage by pipeline, with the bootstrap of roles, secrets and schema.

### Modified Capabilities

None. No requirement of an existing capability changes.

## Impact

- `CC_SUIT_ADMIN/backend/{cloudformation,codebuild,deploy,scripts,serverless,serverless.yml,package.json,src}` and the docs.
- Nothing runs against AWS in this change: no credentials here. Templates are checked by tests and `cfn-lint` when installed;
  the first stack creation is a manual step, recorded in the verification report.
- Not touched: application behaviour, the Liquibase changelog, `frontend/cloudformation/template.qa.yml` (customer console
  template, covered by `web-template-contract.test.ts`).
