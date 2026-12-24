# tenantadmin-tenant-runtime-config Specification

## Purpose
TBD - created by archiving change tenantadmin-aws-runtime-adapters. Update Purpose after archive.
## Requirements
### Requirement: The parameters of a customer are read from SSM through the ParameterReader port
`SsmParameterReader` SHALL implement `ParameterReader.getByPath(path)` over AWS Systems Manager: it SHALL request the parameters under the path recursively with decryption, SHALL follow the pagination token until it is exhausted, and SHALL return them keyed by their name relative to the path. A path with no parameter SHALL return an empty record, not an error. An SSM failure SHALL surface as an error that names the path and carries no parameter value.

#### Scenario: More parameters than one page
- **WHEN** the path holds more parameters than one SSM response returns
- **THEN** every parameter is returned, keyed by the part of its name after the path

#### Scenario: A secret parameter
- **WHEN** a parameter is a SecureString
- **THEN** its decrypted value is returned and the request asked for decryption

#### Scenario: SSM refuses the read
- **WHEN** SSM answers with an access error for a path
- **THEN** the error names the path and contains no value

### Requirement: A customer function resolves its environment once per cold start, before it builds anything
The functions `api` and `enrolmentCleanup` SHALL call `loadTenantEnvironment` with `process.env`, the SSM reader and the specification of their unit before the database pool, the token verifier or any other collaborator is created, and SHALL reuse the result for every later invocation of the same container. When `TENANT_ALIAS` is unset the environment SHALL be used unchanged, so the local stage and the tests keep working without SSM.

#### Scenario: Warm invocation
- **WHEN** a container that already started receives a second request
- **THEN** SSM is not read again

#### Scenario: Local stage
- **WHEN** a function starts without `TENANT_ALIAS`
- **THEN** no SSM client is created and the variables of the process are used

### Requirement: A start that cannot read its configuration fails closed and retries
When `loadTenantEnvironment` rejects, the `api` SHALL answer the invocation with the standard 500 error body and the other functions SHALL fail the invocation; the log SHALL hold only the error type and the name of the missing parameter. The failed start SHALL NOT be kept: the next invocation SHALL try again. No pool SHALL be created from a partial environment.

#### Scenario: A required parameter is missing
- **WHEN** the parameter `app-secret` of the customer database is absent at start
- **THEN** the request ends with `INTERNAL_ERROR`, the log names `app-secret`, and no database connection is opened

#### Scenario: SSM recovers
- **WHEN** a start failed because SSM was unavailable and SSM answers on the next invocation
- **THEN** the next invocation starts normally

### Requirement: Each function reads only the roles it needs
The specification passed to `loadTenantEnvironment` SHALL be the subset of `TENANT_ADMIN_ENVIRONMENT_SPEC` that the function uses: the `api` the `app` and `enrol` roles, the secrets and the platform values; `enrolmentCleanup` the `enrol` role only; `k3Relay` the `relay` role only. The configuration requires one default connection (`DB_USER`, `DB_PASSWORD`), so a function without the `app` role SHALL receive the credentials of its own role there, and SHALL NOT receive those of another role. The subsets together SHALL cover the whole specification.

#### Scenario: The cleanup holds no application secret
- **WHEN** `enrolmentCleanup` starts for a customer
- **THEN** its environment has the enrolment role, `DB_USER` and `DB_PASSWORD` hold that same role (never the `app` one), and there is no `PIN_HASH_KEY`, `SOURCE_KEY_SECRET` or `K3_SERVICE_KEY`

### Requirement: ADAPTERS selects the adapter set and never falls back to a file in AWS
`ADAPTERS=local` SHALL build the adapters that exist today. `ADAPTERS=aws` SHALL build adapters that read and write no local file and use no development key. Any other value, or none, SHALL fail the start with a `ConfigurationError` that names the setting and no value. With `aws`, a missing `MASTER_FEED_URL` or `KEYSET_URL` SHALL fail the start instead of selecting the file fake.

#### Scenario: The AWS set is selected
- **WHEN** a function starts with `ADAPTERS=aws` and a complete environment
- **THEN** the container is built, the key set comes from `KEYSET_URL` over https, and no adapter reads `.local/`

#### Scenario: No file fake in AWS
- **WHEN** a function starts with `ADAPTERS=aws` and no `MASTER_FEED_URL`
- **THEN** the start fails with a `ConfigurationError` that names `MASTER_FEED_URL`

#### Scenario: Unknown adapter set
- **WHEN** `ADAPTERS` is `ec2`
- **THEN** the start fails with a `ConfigurationError` and builds nothing

### Requirement: No value of a parameter leaves the process in a message
No log line, error message, thrown error or response of the start SHALL contain the value of a parameter or a connection string; they MAY contain the name of a parameter and the type of an error.

#### Scenario: A malformed secret
- **WHEN** a role secret is not the JSON of a username and a password
- **THEN** the message names the parameter and the text of the secret appears nowhere

