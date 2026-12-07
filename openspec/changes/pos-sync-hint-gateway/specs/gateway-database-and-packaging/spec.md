# Capability: gateway-database-and-packaging

Tables, platform-scoped functions, configuration, serverless packaging and the local server of `services/gateway`. Design D2 and D6.

## ADDED Requirements

### Requirement: Tables with forced row-level security
`services/gateway/db/changelog/core/` SHALL create `gateway_connection` and `gateway_store_hint` from the tenant-table template (forced RLS, policies for `pos_gateway_app` and `pos_migrator`, rollback, harness registration) and `gateway_poller_lease` as a platform singleton registered in the harness as such. File numbers SHALL stay in 0001 to 0099.

#### Scenario: Cross-tenant read
- **WHEN** the harness inserts one connection row for `TEN_A` and reads as `TEN_B`
- **THEN** 0 rows SHALL be returned and the harness SHALL report 2 tenant tables isolated and 1 platform table registered

#### Scenario: Changelog hygiene
- **WHEN** `npm run check:service-changelogs` runs and `db:migrate` runs twice
- **THEN** the check SHALL pass with the files in range and the second migrate SHALL apply 0 changesets

#### Scenario: Uniqueness
- **WHEN** two inserts use the same `connection_id` under two tenants
- **THEN** the second SHALL fail on the global unique index

### Requirement: Platform-scoped functions return identifiers only
`gateway_open_stores`, `gateway_connection_tenant` and `gateway_expired_connections` SHALL be `SECURITY DEFINER` functions owned by the migrator with a fixed `search_path`, no `PUBLIC` execute, `EXECUTE` for `pos_gateway_app` only, and SHALL return only tenant, store and connection identifiers. A direct `SELECT` on `gateway_connection` without a tenant value SHALL return 0 rows.

#### Scenario: Open stores
- **WHEN** 3 tenants hold connections in 5 stores and the function runs with limit 500
- **THEN** it SHALL return 5 pairs of identifiers and no other column

#### Scenario: Limit
- **WHEN** the function runs with limit 2
- **THEN** it SHALL return 2 pairs, the least recently polled first

#### Scenario: Privileges
- **WHEN** a role other than the two named roles calls a function, and `pos_gateway_app` runs `SELECT * FROM gateway_connection` with no tenant set
- **THEN** the first SHALL be denied and the second SHALL return 0 rows

#### Scenario: Search path is fixed
- **WHEN** a test creates a function `public.now()` shadow in a schema first on the caller's search path
- **THEN** the definer functions SHALL not use it (they reference `pg_catalog` first)

### Requirement: Configuration
The config loader SHALL read `GATEWAY_ALLOWED_ORIGINS`, `MAX_CONNECTIONS_PER_NODE` (default 2), `MAX_CONNECTIONS_PER_STORE` (default 100), `MASTER_FEED_URL`, `FEED_SERVICE_KEY`, `K9_INGEST_URL`, `GATEWAY_TOKEN_SEAL_KEY`, `K2_JWKS_URL`, `K2_ISSUER`, `GATEWAY_MANAGEMENT_URL`, `ADAPTERS`, `DB_*`, SHALL require https URLs except loopback http with `ADAPTERS=local`, SHALL fail fast with an error that names the variable and never prints a value, and SHALL freeze the result.

#### Scenario: Secrets never printed
- **WHEN** `FEED_SERVICE_KEY` is shorter than 16 characters or `GATEWAY_TOKEN_SEAL_KEY` is not 32 bytes of base64
- **THEN** the error SHALL name the variable and SHALL NOT contain the value

#### Scenario: Plain http outside local
- **WHEN** `K9_INGEST_URL` is `http://10.0.0.5/` with `ADAPTERS=dev`
- **THEN** the loader SHALL fail naming `K9_INGEST_URL`

### Requirement: Serverless packaging
`services/gateway/serverless.yml` SHALL declare `frameworkVersion: '3'`, runtime `nodejs22.x`, the functions `connect` (`websocket: $connect`), `disconnect` (`websocket: $disconnect`), `frame` (`websocket: $default`) and `hintPoller` (`schedule: rate(1 minute)`, `timeout: 75`, `reservedConcurrency: 2`), per-stage params files with no `${ssm:}` reference in files loaded by the `local` stage, and `package.patterns` allowing only `dist/src/**`. `serverless package` SHALL succeed without AWS credentials.

#### Scenario: Function list
- **WHEN** a test parses the printed configuration
- **THEN** it SHALL find exactly the 4 functions with the stated events, timeout and concurrency

#### Scenario: Package content
- **WHEN** the zip listing is read
- **THEN** it SHALL contain no `.ts` source, no test, no `.env`, no `vendor` folder content outside the compiled output, and no file outside `dist/src/**` and `node_modules`

#### Scenario: Local stage resolves no SSM value
- **WHEN** `serverless print --stage local` runs with no credentials
- **THEN** it SHALL succeed

### Requirement: Local development server
`src/local/server.ts` SHALL serve the `ws` protocol on `127.0.0.1:${GATEWAY_PORT:-3301}` at path `/k9/v1/socket`, run the same handler functions and the poller in one process, refuse to start when the port is taken (message names `GATEWAY_PORT`) and refuse `ADAPTERS` other than `local`.

#### Scenario: End to end in process
- **WHEN** a `ws` client connects with a test token, the fake master head moves from 123 to 124, and the client then sends the golden heartbeat
- **THEN** the client SHALL receive the hint frame within 2,000 ms of the head change and the ack frame within 500 ms of the heartbeat

#### Scenario: Port conflict and loopback
- **WHEN** port 3301 is taken, then free
- **THEN** the first start SHALL exit naming `GATEWAY_PORT` and the second SHALL bind on `127.0.0.1` only

### Requirement: API Gateway adapter
The `ConnectionSender` adapter over the management API SHALL implement `send(connectionId, text)` and `close(connectionId)`, map an HTTP 410 to a `GONE` result and any other error to a failure that carries no frame text, and SHALL use the endpoint `GATEWAY_MANAGEMENT_URL`.

#### Scenario: Stub client
- **WHEN** the stub client answers 410, 200 and a 500
- **THEN** the adapter SHALL return `GONE`, success and failure respectively, and the failure message SHALL not contain the frame text
