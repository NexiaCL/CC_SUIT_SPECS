## ADDED Requirements

### Requirement: Configuration of a customer function comes from SSM once per cold start
When `ADAPTERS` is `aws`, the `api` and `k5Relay` functions of the sync service SHALL resolve their configuration from SSM Parameter Store before the runtime is composed: `host`, `port`, `name` and `app-secret` (a JSON with `username` and `password`) under `/ccsuite/<ENVIRONMENT>/tenants/<TENANT_ALIAS>/possync/db/`, and `k2-jwks-url` and `k2-issuer` under `/ccsuite/<ENVIRONMENT>/platform/possync/`. The values SHALL be read with decryption, once per cold start, and kept for the life of the container. `ENVIRONMENT` and `TENANT_ALIAS` SHALL come from the environment of the function.

#### Scenario: A cold start reads SSM once
- **WHEN** a customer function with `ADAPTERS=aws` receives two requests in the same container
- **THEN** the parameters are read from SSM once, before the first request is handled, and the second request reads nothing from SSM

#### Scenario: The values reach the runtime
- **WHEN** the SSM parameters of `possync` for the customer hold a host, port, name, user, password, JWKS URL and issuer
- **THEN** the pool connects with those values and the device token verifier uses that JWKS URL and issuer

### Requirement: A start without a valid configuration fails closed and reveals no value
A missing or invalid parameter SHALL stop the start: the request SHALL be answered 500 with a body that holds no parameter name and no value, the log line SHALL name the parameter (never its value), and the failed start SHALL NOT be cached, so the next invocation tries again. No log line, error message or response SHALL hold a secret value.

#### Scenario: A parameter is missing
- **WHEN** `/ccsuite/qa/tenants/dealer/possync/db/app-secret` does not exist and a request arrives
- **THEN** the answer is 500, the log names `app-secret`, and the next request starts the resolution again

#### Scenario: A value never appears in a message
- **WHEN** the port parameter holds `abc` (not a number)
- **THEN** the log names `DB_PORT` and the text `abc` appears in no log line and no response

### Requirement: The aws adapter set
`loadSyncConfig` SHALL accept `ADAPTERS=aws` in addition to `local`, `dev` and `prod`, and refuse any other value without echoing it. With `aws` the JWKS URL SHALL be https; the service SHALL use no file, no fake and no development key.

#### Scenario: aws is accepted
- **WHEN** the function starts with `ADAPTERS=aws` and a complete configuration
- **THEN** the runtime is composed and `/sync/v1/*` and `/pos/v1/*` are routed

#### Scenario: A non-https JWKS URL is refused
- **WHEN** `ADAPTERS=aws` and `k2-jwks-url` is `http://admin.example.test/jwks`
- **THEN** the start fails closed and the log names `K2_JWKS_URL`

### Requirement: The local and dev stages are unchanged
With `ADAPTERS` `local` or `dev` the service SHALL read its configuration from the environment as before, synchronously, with no SSM call.

#### Scenario: Local start reads no SSM
- **WHEN** the local server starts with `ADAPTERS=local` and the `DB_*` and `K2_*` variables set
- **THEN** no SSM client is created and the service answers as before

### Requirement: TLS to the customer database
The customer functions SHALL connect to the database with TLS and server certificate verification, selected by the environment (`PGSSLMODE=require` and `NODE_EXTRA_CA_CERTS` pointing to the CA bundle of the Lambda runtime). The pool SHALL set no TLS option of its own, so a pool created without those variables (the local stack) connects without TLS.

#### Scenario: Customer stack uses TLS
- **WHEN** the customer template is generated
- **THEN** every function has `PGSSLMODE=require` and `NODE_EXTRA_CA_CERTS=/var/runtime/ca-cert.pem`

#### Scenario: Local default has no TLS
- **WHEN** the pool is created from the local configuration
- **THEN** the pool options hold no `ssl` key

### Requirement: The changelog takes its schema and role names as properties
Every role name in `services/sync/db/changelog/**` SHALL be written as `${appRole}` or `${migratorRole}`, and the root changelog SHALL declare `appRole=pos_sync_app`, `migratorRole=pos_migrator` and `schemaName` as defaults. Applying the changelog with no property SHALL produce the same roles, grants and policies as before this change; applying it with the properties of a customer SHALL grant to that customer's roles only.

#### Scenario: Default properties give today's database
- **WHEN** the local migration runs with no property
- **THEN** every policy and grant names `pos_sync_app` or `pos_migrator`, as before

#### Scenario: Customer properties
- **WHEN** the changelog runs with `appRole=dealer_possync_app` and `migratorRole=dealer_possync_migrator`
- **THEN** every grant and policy names those roles and none names `pos_sync_app`

#### Scenario: Shared files keep their header
- **WHEN** the shared-file test of `sync-store-pg` runs
- **THEN** each of the four `core` files still starts with `--liquibase formatted sql` and `-- shared: sync-store-pg` and names no role literally

#### Scenario: A function of the changelog follows the schema property
- **WHEN** the changelog runs with `schemaName=possync` in a database whose `public` schema holds none of its tables
- **THEN** the function `k5_tenants_with_pending` SHALL have `search_path` set to `possync` followed by `pg_temp`, the app role SHALL be able to call it, and no changelog file other than the root file SHALL name the schema `public`

