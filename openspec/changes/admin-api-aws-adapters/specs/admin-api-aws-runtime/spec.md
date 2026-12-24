## ADDED Requirements

### Requirement: The Lambda entry points run only with the AWS adapters
`composeLambdaRuntime` and `composeRelayRuntime` SHALL build the AWS composition when `ADAPTERS` is `aws` and SHALL fail with a `ConfigurationError` that names the
variable and never its value for any other value, `local` included. `createRuntime` and `createRelayRuntime` (local adapters) SHALL stay reachable only from
`npm run dev`, `npm run relay:once` and the tests.

#### Scenario: Deployed stage
- **WHEN** the `api` function starts with `ADAPTERS=aws`
- **THEN** the router is built with the AWS adapters and no file is read or written

#### Scenario: A file adapter in a Lambda
- **WHEN** a Lambda starts with `ADAPTERS=local`
- **THEN** it fails with `ADAPTERS must be "aws"` and builds no adapter

### Requirement: The AWS composition needs no file path and names its AWS settings
In `aws` mode the API SHALL NOT need `ISSUER_KEY_PATH`, `MAILBOX_PATH` or `EVENTS_FILE_PATH`, and SHALL require `ADMIN_STAGE` (name of the stage, used in the alias and the tags of the issuer
keys), `PROVISIONING_QUEUE_URL` and the region of the Lambda (`AWS_REGION`). The relay SHALL require `K1_EVENTS_TOPIC_ARN` (an ARN of a FIFO topic) and `AWS_REGION`, and no tenant
password, service key or sign-in key. `INVITATION_FROM_ADDRESS` stays optional: without it invitations are refused (`UnconfiguredInvitationSender`), never written to a file. An invalid
value SHALL fail the start with the name of the variable and never its value.

#### Scenario: Missing topic
- **WHEN** the relay starts in `aws` mode without `K1_EVENTS_TOPIC_ARN`
- **THEN** it fails naming `K1_EVENTS_TOPIC_ARN`

#### Scenario: The API without file paths
- **WHEN** the API configuration of `aws` mode is loaded without the three path variables
- **THEN** it loads, and the three paths are not part of what the AWS composition uses

### Requirement: Each function has the permissions it uses and no other
`api` SHALL be allowed to create, alias, describe, read the public key of and sign with the KMS keys of the issuer of its stage, to read the SSM parameters of the
database catalogue, to send to the provisioning queue and to send e-mail from the configured sender. `k1Relay` SHALL be allowed to publish to the topic of its stage
and nothing else outside the logs. Neither SHALL receive the roles of the provisioning worker.

#### Scenario: Relay role
- **WHEN** the role of `k1Relay` is read from `serverless.yml`
- **THEN** it has `sns:Publish` on the topic ARN of the stage and no `kms:*`, `ses:*`, `sqs:*` or `ssm:*` action

#### Scenario: Functions outside the VPC
- **WHEN** a stage has a public database instance (`BDPublica` true)
- **THEN** both functions reach KMS, SNS, SQS, SES and SSM without a NAT gateway, because they run outside the VPC

### Requirement: Deployed functions reach the database over verified TLS
RDS for PostgreSQL 16 refuses a connection without encryption (`rds.force_ssl` is 1). Every function that opens the database (`api`, `k1Relay`, `provisioningWorker`,
`provisioningRequeue`) SHALL get `PGSSLMODE` from the stage param `dbSslMode` (`require` in `params.default.yml`, empty in `params.local.yml`): node-postgres reads it when the
code sets no `ssl` option, so the shared `database` layer stays untouched and keeps verifying the server certificate. The functions packaged as a zip SHALL set
`NODE_EXTRA_CA_CERTS=/var/runtime/ca-cert.pem`, because the Node.js 20 and later runtimes of Lambda do not load their certificate bundle by default. The image of the
provisioning worker SHALL carry the RDS global bundle and set `NODE_EXTRA_CA_CERTS` to it, because an image gets no bundle from the runtime. The local stage SHALL set none of them.

#### Scenario: Zip function of a deployed stage
- **WHEN** `serverless.yml` is read
- **THEN** `api`, `k1Relay` and `provisioningRequeue` have `PGSSLMODE: ${param:dbSslMode}` and `NODE_EXTRA_CA_CERTS: /var/runtime/ca-cert.pem`

#### Scenario: Worker image
- **WHEN** the Dockerfile of the worker is read
- **THEN** it copies the RDS global bundle into the image and sets `NODE_EXTRA_CA_CERTS` to that file, and the function has `PGSSLMODE: ${param:dbSslMode}`

#### Scenario: The pool honors the variable
- **WHEN** `PGSSLMODE=require` is set and the pool of the database layer connects to a server that does not offer TLS
- **THEN** the connection fails with a connection error that mentions SSL, so the variable reaches the driver

#### Scenario: Local stage
- **WHEN** `params.local.yml` is read
- **THEN** `dbSslMode` is empty, so the local database without TLS keeps working

### Requirement: A failed invocation names the kind and the driver code
When the API fails to start or to answer, the log line SHALL name the kind of the error and, when the error or its `parent` has a `code` (`28000`, `ECONNREFUSED`,
`SELF_SIGNED_CERT_IN_CHAIN`), that code, and never the message of the error. The answer to the caller stays `INTERNAL_ERROR` without detail.

#### Scenario: Connection refused by the server
- **WHEN** the pool fails with a `SequelizeConnectionError` whose parent has the code `28000`
- **THEN** the log shows `api: invocation failed (SequelizeConnectionError, code 28000)` and the response body has no detail

