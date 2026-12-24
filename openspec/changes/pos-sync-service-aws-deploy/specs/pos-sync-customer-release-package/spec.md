## ADDED Requirements

### Requirement: Content and version of a pos-sync release
A `pos-sync` release SHALL hold, under `pos-sync/<version>/` of the release bucket, the bundle `package.zip` (only `dist/src/**` and `package.json`), the customer template `template.json` and the changelog under `changelog/` with its root file. The version SHALL be `<UTC yyyymmddThhmmss>-<sha7>` of the commit. The pointer `pos-sync/latest.json` SHALL be written last, only after every object of the version exists. The release SHALL hold no layer and no `layers.json`.

#### Scenario: A complete release
- **WHEN** the publication finishes for commit `abc1234` at 2026-12-22T10:00:00Z
- **THEN** `pos-sync/20261222T100000-abc1234/package.zip`, `template.json` and `changelog/db.changelog-root.yaml` exist (the master file under the name the run reads), and `pos-sync/latest.json` names that version

#### Scenario: A failed upload moves no pointer
- **WHEN** the upload of the template fails
- **THEN** `pos-sync/latest.json` still names the previous version

### Requirement: The pipeline publishes on every push to qa and only when green
A CodePipeline with one CodeBuild project SHALL run on every push to the `qa` branch of `CC_SUIT_POS`: install, run the unit suites of `services/sync`, `packages/cloud-kit` and `packages/sync-store-pg`, build the bundle, package the service with the stage `release`, build the customer template and publish. A failed suite or build SHALL publish nothing and move no pointer. The pipeline role SHALL be able to write only under `pos-sync/` of the release bucket. Nobody SHALL publish a release by hand.

#### Scenario: Red suite
- **WHEN** a unit test fails in the build
- **THEN** no object is written under `pos-sync/` and the pointer is unchanged

#### Scenario: Packaging needs no credentials of a customer
- **WHEN** `serverless package --stage release` runs in the build
- **THEN** it reads no SSM parameter and no customer value

### Requirement: The customer template
The customer template SHALL take the parameters `Stage`, `Environment`, `CodeBucket`, `CodeKey`, `DomainName`, `CertificateArn`, `HostedZoneId`, `CorsAllowedOrigin` (list) and `PermissionsBoundaryArn`; it SHALL set `ENVIRONMENT`, `TENANT_ALIAS`, `ADAPTERS=aws`, `PGSSLMODE=require` and `NODE_EXTRA_CA_CERTS=/var/runtime/ca-cert.pem` on every function and SHALL carry no `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `K2_JWKS_URL` or `K2_ISSUER` variable. The functions SHALL run outside a VPC, read only the SSM paths `/ccsuite/<env>/tenants/<alias>/possync/*` and `/ccsuite/<env>/platform/possync/*` (and decrypt through SSM), and be named with the prefix `<alias>-<env>-pos-sync`. The API SHALL answer at `DomainName` with a record in the hosted zone.

#### Scenario: No secret in the template
- **WHEN** the customer template is generated
- **THEN** no function environment holds a database or token variable, and every function has `ADAPTERS=aws`

#### Scenario: Least-privilege SSM read
- **WHEN** the role policy of the template is inspected
- **THEN** `ssm:GetParametersByPath` and `ssm:GetParameter` are allowed on the two `possync` paths of the customer and the platform only

### Requirement: CORS of the customer API
The API SHALL allow exactly the origins of `CorsAllowedOrigin`, SHALL refuse a wildcard, and SHALL allow the headers `authorization`, `content-type`, `x-sync-api-version`, `x-correlation-id`, `if-match`, `if-none-match` and expose the `x-sync-*`, `retry-after`, `x-correlation-id` and `etag` headers, as the `dev` stage does.

#### Scenario: Preflight from a listed origin
- **WHEN** a preflight comes from an origin in `CorsAllowedOrigin`
- **THEN** the answer allows that origin and the `authorization` header

#### Scenario: Wildcard refused
- **WHEN** the packaged origins of the stage `release` hold `*`
- **THEN** the template build fails and names the setting

### Requirement: The K5 relay schedule is disabled
The customer template SHALL keep the schedule rule of `k5Relay` with `State: DISABLED`.

#### Scenario: Relay off
- **WHEN** the customer template is generated
- **THEN** the `AWS::Events::Rule` of `k5Relay` has `State: DISABLED`

### Requirement: The names of the unit do not collide with the other units of the customer
Every function, role, log group, HTTP API and export of the customer template SHALL carry the unit name `possync` after `<Stage>-<Environment>-`, so that the stack can coexist with the stacks of `tenant-admin-api` and `maestra` of the same customer, which already use `<Stage>-<Environment>-api`, `-lambda-role`, `-http-api` and the exports `<Stage>-<Environment>-HttpApiId`.

#### Scenario: Names carry the unit
- **WHEN** the customer template is generated
- **THEN** the functions are named `<Stage>-<Environment>-possync-api`, `-possync-health` and `-possync-k5Relay`, the role `<Stage>-<Environment>-possync-lambda-role`, the HTTP API `<Stage>-<Environment>-possync-http-api`, and every export `<Stage>-<Environment>-possync-<Output>`

#### Scenario: Deployed next to another unit
- **WHEN** the stack `dealer-qa-pos-sync` is created in the account that holds `dealer-qa-tenant-admin-api`
- **THEN** no name of the stack equals a name of that stack

