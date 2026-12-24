## ADDED Requirements

### Requirement: pos-sync is an optional unit of a release manifest
A release manifest SHALL name `pos-sync` only when a version of the unit exists. The manifest id SHALL hash the required units and append `pos-sync=<version>` only when named, so a manifest without the unit keeps its id. A run that asks for the newest release SHALL include the unit when `pos-sync/latest.json` exists. `layers.json` SHALL NOT be required for `pos-sync`.

#### Scenario: Existing pin keeps its id
- **WHEN** the id of the manifest of `dealer` (`m-44fbb06ec14b7735`, no `pos-sync`) is computed after this change
- **THEN** it is `m-44fbb06ec14b7735`

#### Scenario: New run includes the unit
- **WHEN** a run starts and `pos-sync/latest.json` exists
- **THEN** the pinned manifest names `pos-sync` with that version

### Requirement: The run creates the possync data unit of the customer
When the pinned manifest names `pos-sync`, the `database` step SHALL create the schema of `possync` and its roles `migrator` and `app` in the customer database, set the `search_path` of each role to that schema, and write `/ccsuite/<env>/tenants/<alias>/possync/db/` (`host`, `port`, `name`, `app/user`, `app/password`). The `migrations` step SHALL apply the `pos-sync` changelog with `schemaName`, `appRole` and `migratorRole` of the customer. Both steps SHALL be idempotent. When the manifest does not name `pos-sync`, both steps SHALL leave `possync` untouched.

#### Scenario: Schema and roles created
- **WHEN** the run of `dealer` with a manifest naming `pos-sync` finishes `database` and `migrations`
- **THEN** the schema of `possync` holds the sync and operator tables, the app role can use them through row-level security, and the SSM connection parameters exist

#### Scenario: Second run changes nothing
- **WHEN** `database` and `migrations` run again for the same customer
- **THEN** they succeed and create no object

### Requirement: The pos-sync step deploys the customer stack
A step `pos-sync` SHALL run after `catalogue-web` and before `smoke-checks`. It SHALL deploy the stack `<alias>-<env>-pos-sync` from the pinned `pos-sync` release with `DomainName` = `pos.<alias>.<base domain>`, the wildcard certificate and the hosted zone of the customer, and `CorsAllowedOrigin` = `https://admin.<alias>.<base domain>` plus the values of `/ccsuite/<env>/platform/possync/terminal-origins`. It SHALL fail with `pos_sync_not_released` when the pinned manifest does not name the unit, and stay retryable.

#### Scenario: Stack deployed
- **WHEN** the step runs for `dealer` in `qa` with a pinned `pos-sync` version
- **THEN** the stack `dealer-qa-pos-sync` exists and `https://pos.dealer.nexia.cl/health` answers 200

#### Scenario: Not released
- **WHEN** the pinned manifest has no `pos-sync`
- **THEN** the step fails with `pos_sync_not_released` and no stack is created

#### Scenario: Wildcard origin refused
- **WHEN** the value of `/ccsuite/<env>/platform/possync/terminal-origins` holds `*`
- **THEN** the step fails naming the parameter and creates no stack

### Requirement: Smoke check and platform parameters
`smoke-checks` SHALL check `GET https://pos.<alias>.<base domain>/health` = 200 when the manifest names `pos-sync`. The platform parameters SHALL include `possync` `k2-jwks-url` (the JWKS of the ADMIN API domain) and `k2-issuer` (the issuer name of ADMIN), written by the same plan-then-apply script as the other units.

#### Scenario: Smoke check fails
- **WHEN** the health check of `pos.<zone>` answers 502
- **THEN** `smoke-checks` fails naming the host and the run is not activated

#### Scenario: Platform parameters planned
- **WHEN** the platform parameter script runs without apply for `qa`
- **THEN** it lists `/ccsuite/qa/platform/possync/k2-jwks-url` = `https://admin-api-qa.nexia.cl/.well-known/jwks.json` and `/ccsuite/qa/platform/possync/k2-issuer` and writes nothing

### Requirement: An active customer receives the unit through a release update
A release update that pins a manifest naming `pos-sync` SHALL create the data unit, apply its changelog, deploy the `pos-sync` stack and run the smoke checks for an active customer, without changing the other stacks, and every AWS write SHALL be previewed first.

#### Scenario: Update of dealer
- **WHEN** a release update of `dealer` pins a manifest that adds `pos-sync`
- **THEN** after it succeeds the operator snapshot of a store of `dealer` answers 200 at `https://pos.dealer.nexia.cl/pos/v1/stores/<storeId>/operator-snapshot` with a valid device token, and the stacks of the other units are unchanged

### Requirement: The administrator API can read the release objects of the unit
The role of the administrator API SHALL be allowed to read the objects under `pos-sync/` of the release bucket, and to list that prefix, like the other release units, so that the release of a customer and the preview of an update can be shown. The role SHALL NOT be allowed to write there.

#### Scenario: The panel reads the release
- **WHEN** the console asks for the release of a customer and the preview of an update that adds `pos-sync`
- **THEN** the API answers with the versions and the plan, and not `RELEASE_UNAVAILABLE`

