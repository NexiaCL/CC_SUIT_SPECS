# Capability: cloud-instance-api

`services/cloud-instance/` (handlers, Serverless config, database, adapters). Detail in `design.md` D1 to D3, D5, D6, D8. Latency numbers are labelled placeholders and are reported, not required.

## ADDED Requirements

### Requirement: Same API as the local instance, behind a K2 device token
The `api` function SHALL serve the five `/fiscal/v1/` operations with the port envelope and `/instance/v1/health` and `/instance/v1/status` with the E7b envelope. `/fiscal/v1/` routes SHALL require a K2 device access token of `node_type` `terminal` or `branch_server` and SHALL NOT require `X-Device-Proof`. A token of a user, an expired token, or a token of a suspended or unknown tenant SHALL be refused.

#### Scenario: Golden terminal token
- **WHEN** the golden terminal token of `vendor/k2/` signs a receipt through the Lambda handler
- **THEN** the answer SHALL be 200 `signed` with `instance.kind` `cloud` and `nonFiscal` false

#### Scenario: Refusals
- **WHEN** a user token, a device token one second past `exp`, a token of a suspended tenant and a token of a tenant with no state row are each presented
- **THEN** the answers SHALL be 401 `UNAUTHENTICATED`, 401, 403 `TENANT_SUSPENDED` and 403 `TENANT_NOT_ACTIVE` (the 401 answers in the port envelope; the two tenant codes are platform codes outside the port catalogue and use the E7b envelope)

#### Scenario: Unknown operation and body limit
- **WHEN** `POST /fiscal/v1/export-certificate` is called and a 262,145-byte body is posted to `/fiscal/v1/sign`
- **THEN** the answers SHALL be 404 `UNKNOWN_OPERATION` and 413 `PAYLOAD_TOO_LARGE`

#### Scenario: Health
- **WHEN** `GET /instance/v1/health` is called without credentials
- **THEN** it SHALL answer 200 with `instance.kind` `cloud` and no tenant, store or count, and the 121st call in a minute from one source SHALL answer 429

#### Scenario: Another tenant's data
- **WHEN** the token of tenant B asks `consult` for a key signed by tenant A
- **THEN** the answer SHALL be `not_found`

### Requirement: Serverless 3 packaging
`serverless.yml` SHALL use `frameworkVersion: '3'`, `runtime: nodejs22.x`, the `package.patterns` allow-list `dist/src/**`, CORS with `exposedResponseHeaders`, per-stage `params/<stage>.yml` and no `${ssm:}` in the main file.

#### Scenario: Offline package
- **WHEN** `serverless package --stage local` runs with no AWS credentials
- **THEN** it SHALL succeed and the package listing SHALL hold no test file, no `.env`, no key file and no `node_modules` of dev dependencies

#### Scenario: Params loading
- **WHEN** the file `params/dev.yml` contains an `${ssm:}` reference and the stage is `local`
- **THEN** packaging SHALL not try to resolve it

### Requirement: Schema, isolation and parity
The six canonical tables SHALL equal the M05 canonical files, and all tables of the service SHALL have forced RLS, be registered in the isolation harness and use the role `mfl_cloud_app`.

#### Scenario: Canonical parity
- **WHEN** `assertSchemaEqualsCanonical` runs on `mfl_cloud` and the changelog files are hashed against `packages/mfl-core/src/pg/schema/`
- **THEN** both SHALL match

#### Scenario: Harness
- **WHEN** the isolation suite runs on `mfl_cloud`
- **THEN** every table SHALL pass, the audit SHALL find no unregistered table, and `mfl_cloud_relay` SHALL be registered as platform-scoped with SELECT on `tenant_state` only

### Requirement: Restore guard and fail closed
After each commit the handler SHALL record the high-water mark through `HighWaterRecorder`. A database value below the recorded value SHALL set `restore_pending` and every sign SHALL answer `LEASE_EXPIRED` with reason `restore_pending_renewal` until a new lease above the recorded value is installed. A failed record SHALL make the next sign answer `INSTANCE_UNAVAILABLE`.

#### Scenario: Point-in-time restore
- **WHEN** 50 numbers are signed, the tenant's rows are rolled back to before them, and a sign arrives after 61 seconds idle
- **THEN** it SHALL answer `LEASE_EXPIRED` with the reason, and after a new lease starting above 50 is installed the next numbers SHALL all be above 50

#### Scenario: Recorder down
- **WHEN** the recorder fake fails after a commit
- **THEN** the next sign SHALL answer `INSTANCE_UNAVAILABLE` and the status SHALL list a blocker

### Requirement: Provisioning source is a port over the cloud bundle (S-1 amendment A-16)
`CloudProvisioner` SHALL install the leases and envelope items given by `CloudProvisioningSource`, SHALL detect needs with the same thresholds as the local instance, and SHALL be testable with the in-memory source. The real adapter SHALL call `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning` with the `instanceCredential` of audience `mfl-fiscal-config` (A-23) and SHALL pass the contract test over the E7b examples.

#### Scenario: Install through the source
- **WHEN** the fake source offers envelope items (a certificate and a CAF) and a lease 1 to 10,800
- **THEN** a receipt SHALL be signed with a number in that range and the items SHALL be acknowledged with their fingerprints and the bundle `asOf`

#### Scenario: Bundle example through the real adapter
- **WHEN** a fake HTTP server serves the E7b examples `getCloudProvisioningBundle.success` and the adapter maps them
- **THEN** the items SHALL reach `importItems` unchanged (the `envelope` members copied, no `Decrypt` call), the `Lease` values SHALL become `LeaseGrant` values with equal `leaseId`, `series`, `first`, `last` and `expiresAt`, and the request SHALL carry `Authorization: Bearer` with the credential of audience `mfl-fiscal-config` and not the outbox one

#### Scenario: Revocation item
- **WHEN** the bundle holds an item of `type` `revocation` (`envelope` null)
- **THEN** the item with that fingerprint SHALL be removed from custody, an audit event SHALL be written and the acknowledgement SHALL list the fingerprint

#### Scenario: Acknowledgement is repeatable
- **WHEN** the same acknowledgement (same `asOf` and `outcome`) is sent twice, and a mismatching fingerprint is sent once
- **THEN** the repeat SHALL answer 200 with the same body, and the mismatch (422 `DELIVERY_FINGERPRINT_MISMATCH`) SHALL write an audit event and a status blocker and install nothing

#### Scenario: Revoked instance
- **WHEN** the bundle call answers 403 `INSTANCE_REVOKED`
- **THEN** the provisioner SHALL stop polling, status SHALL show the blocker and no item SHALL be installed

#### Scenario: Low balance
- **WHEN** 2,160 of 10,800 remain
- **THEN** the provisioner SHALL publish `leaseNeeded` once and not repeat it while one is pending; with the fake source the lease SHALL be installed at once, and with the real adapter the lease SHALL be installed by the next bundle poll after the administrator grants it

### Requirement: Cloud relay to the central outbox
The scheduled `relay` function SHALL send each tenant's `pendingOutbox(100)` with the `instanceCredential` and the same batch rules and backoff as the local relay.

#### Scenario: Three tenants
- **WHEN** three tenants have 120, 0 and 30 pending rows
- **THEN** the fake outbox SHALL receive batches of 100, 20 and 30 in commit order per tenant, and no batch SHALL mix tenants

### Requirement: The relay reads settings from the answer (S-1 amendment A-19)
The cloud relay SHALL keep the `settings` member of the 200 answer of `relayDocuments` with the greatest `version` and SHALL return it from `settings()`, with the stage parameters `FAIL_CLOSED_ON_INDOUBT` and `HOLD_WINDOW_SECONDS` as the fallback before the first answer, as the local relay does (M06).

#### Scenario: Settings cached per tenant
- **WHEN** the fake outbox answers tenant A with `version` 2 and tenant B with `version` 5
- **THEN** each tenant SHALL see its own value and an answer with a lower `version` SHALL not replace it

### Requirement: Port conformance
The `mfl-cloud` target SHALL pass the 57 cases of the capabilities base, lease, clock, limits, scope, revocation, outbox-control and http-binding through the Lambda handler.

#### Scenario: Suite
- **WHEN** `registerConformance` runs with the PostgreSQL store, the fake KMS and a test tenant
- **THEN** 57 cases SHALL pass and 6 SHALL be skipped with reasons (5 registry-check: FP-S25 to FP-S28 and FP-C04; 1 deterministic: FP-X05)

#### Scenario: Other scope
- **WHEN** `useCredential('other_scope')` is used
- **THEN** every operation SHALL answer `SCOPE_VIOLATION` or 401 with a message naming no tenant, store or terminal
