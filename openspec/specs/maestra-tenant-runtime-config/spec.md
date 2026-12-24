# maestra-tenant-runtime-config Specification

## Purpose
TBD - created by archiving change maestra-aws-runtime-adapters. Update Purpose after archive.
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
The functions `api`, `profileLoad` and `feedRetention` SHALL call `loadTenantEnvironment` with `process.env`, the SSM reader and `MAESTRA_ENVIRONMENT_SPEC` before the database pool, the verifier or any other collaborator is created, and SHALL reuse the result for every later invocation of the same container. When `TENANT_ALIAS` is unset the environment SHALL be used unchanged, so the local stage and the tests keep working without SSM.

#### Scenario: Warm invocation
- **WHEN** a container that already started receives a second request
- **THEN** SSM is not read again

#### Scenario: Local stage
- **WHEN** a function starts without `TENANT_ALIAS`
- **THEN** no SSM client is created and the variables of the process are used

### Requirement: A start that cannot read its configuration fails closed and retries
When `loadTenantEnvironment` rejects, the function SHALL answer the invocation with the standard 500 error body (the `api`) or fail the invocation (the other functions), SHALL log only the error type and the name of the missing parameter, and SHALL NOT keep the failed start: the next invocation SHALL try again. No pool SHALL be created from a partial environment.

#### Scenario: A required parameter is missing
- **WHEN** the parameter `app-secret` of the customer database is absent at start
- **THEN** the request ends with `INTERNAL_ERROR`, the log names `app-secret`, and no database connection is opened

#### Scenario: SSM recovers
- **WHEN** a start failed because SSM was unavailable and SSM answers on the next invocation
- **THEN** the next invocation starts normally

### Requirement: No value of a parameter leaves the process in a message
Errors, logs and responses of the configuration start SHALL contain parameter names and error types and SHALL NOT contain a parameter value, a secret, a connection string or the text of an underlying SDK error that may hold one.

#### Scenario: A secret that is not valid JSON
- **WHEN** a role secret is not the JSON `{ "username", "password" }`
- **THEN** the error names the parameter and does not repeat its text

### Requirement: A function loads only the credentials of its own role
The loader of the environment reads every role whose secret exists, so each function SHALL be given its own specification: the `api` loads the app role, the feed key and the platform values; `tenantBootstrap`, `feedRetention` and `profileLoad` load the connection data and the secret of their own role (consumer, retention, loader), which is then required, and no key and no platform value. No function SHALL load the secret of a role it does not use, and the union of the specifications SHALL equal the whole specification of the unit.

#### Scenario: The API with every secret present
- **WHEN** the `api` starts for a customer whose consumer, retention and loader secrets exist in SSM
- **THEN** its environment holds `DB_USER` and `DB_PASSWORD` and none of the variables of the other roles

#### Scenario: A job with its own secret missing
- **WHEN** `feedRetention` starts and the retention secret does not exist
- **THEN** the start fails naming `retention-secret`, since for that function the role is required

