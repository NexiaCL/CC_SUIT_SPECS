# Capability: device-credential-issuance

Repo `CC_SUIT_ADMIN`. The long-lived device credential: its record, the issue and revoke routes used by service
callers (TENANT_ADMIN for terminals, MFL `fiscal-config` for branch servers), generation rules, audit and tables.
Design D1 to D4.

## ADDED Requirements

### Requirement: Issue a device credential bound to the device key
`POST /k2/v1/device-credentials` SHALL create a credential for a node of an active tenant, bound to the device public
key, and return the credential once. The route SHALL require the `x-service-key` of a configured caller.

#### Scenario: A terminal credential is issued
- **WHEN** the caller `tenant-admin` posts `tenant_id`, `store_id`, `node_id`, `node_type` `terminal` and a P-256 public JWK for an active tenant with no earlier credential for that node
- **THEN** the answer SHALL be 201 with `Cache-Control: no-store`, `generation` 1, `cnf.jkt` equal to the RFC 7638 thumbprint of the key, `credential` of the form `<tenant_id>.<43 base64url characters>`, `issued_at` and `expires_at` 365 days later with the default configuration
- **AND** the table SHALL hold one `active` row whose `secret_hash` is the SHA-256 of the random part and SHALL NOT contain the credential text anywhere

#### Scenario: The credential is shown once
- **WHEN** any later request, log line, audit record or error message of the unit is inspected after the issue
- **THEN** the credential string and the private part of the key SHALL NOT appear (the scan helper of the unit runs over the audit table, the captured logs and the response bodies of the route tests)

#### Scenario: No service key
- **WHEN** the request has no `x-service-key` or a wrong one
- **THEN** the answer SHALL be 401 `UNAUTHENTICATED` and no database connection SHALL be opened

#### Scenario: Private key material is refused
- **WHEN** the posted JWK contains a `d` member, an extra member, `crv` other than `P-256`, or `x` or `y` that is not 43 base64url characters
- **THEN** the answer SHALL be 422 `DEVICE_KEY_REJECTED` and nothing SHALL be stored, logged or audited from the key

#### Scenario: Closed request body
- **WHEN** the body has an unknown member, a missing member or a non-UUID id
- **THEN** the answer SHALL be 422 `VALIDATION_FAILED`

#### Scenario: Tenant state
- **WHEN** the tenant is `suspended`, `pending`, or unknown
- **THEN** the answers SHALL be 403 `TENANT_SUSPENDED`, 403 `TENANT_NOT_ACTIVE` and 404 `TENANT_NOT_FOUND` and no row SHALL be written

### Requirement: Caller limits by node type
Each caller SHALL be allowed one node type: `tenant-admin` may issue and revoke `terminal`, `mfl-fiscal-config` may
issue and revoke `branch_server`. A caller whose key is not configured SHALL NOT be able to authenticate.

#### Scenario: Wrong node type
- **WHEN** `tenant-admin` posts `node_type` `branch_server`
- **THEN** the answer SHALL be 403 `NODE_TYPE_NOT_ALLOWED` and no row SHALL be written

#### Scenario: Branch server credential
- **WHEN** `mfl-fiscal-config` posts `node_type` `branch_server` with the provisioning id as `node_id`
- **THEN** the answer SHALL be 201 and the row SHALL have `node_type` `branch_server` and `issued_by` `mfl-fiscal-config`

#### Scenario: MFL key not configured
- **WHEN** `K2_ISSUE_KEY_MFL` is unset
- **THEN** no key SHALL authenticate as `mfl-fiscal-config` (every request with a key other than the `tenant-admin` key SHALL be 401), the configuration loader SHALL accept the missing value only for `K2_ISSUE_KEY_MFL`, `K2_ISSUE_KEY_TENANT_ADMIN` SHALL be required outside `ADAPTERS=local`, and every configured key SHALL have at least 32 characters

### Requirement: ADMIN assigns the generation and one credential per node is active
The unit SHALL assign `generation` as the greatest generation of the node plus one (1 for a node with no row), and
SHALL revoke every earlier `active` credential of the node with reason `superseded` in the same transaction.

#### Scenario: Second issue supersedes the first
- **WHEN** a credential of generation 1 is active and a second issue for the same `node_id` succeeds
- **THEN** the answer SHALL carry `generation` 2, the first row SHALL be `revoked` with reason `superseded` and `revoked_at` set, and exactly one row of the node SHALL be `active`

#### Scenario: A generation is never reused
- **WHEN** generation 2 was issued and then revoked, and a third issue is made for the node
- **THEN** the answer SHALL carry `generation` 3

#### Scenario: Two issues at once
- **WHEN** two issue requests for the same node run in parallel
- **THEN** the advisory lock SHALL serialise them, both SHALL answer 201 with generations N+1 and N+2 in some order, and at the end exactly one row of the node SHALL be `active`, the one with the greater generation

#### Scenario: Node identity cannot change
- **WHEN** a node already has a row with `store_id` S1 and `node_type` `terminal` and an issue names another store or type
- **THEN** the answer SHALL be 409 `NODE_IDENTITY_CONFLICT` and nothing SHALL change

### Requirement: Revoke by node and generation
`POST /k2/v1/device-credentials/revoke` with `tenant_id`, `node_id` and `generation` SHALL set the matching `active` row
to `revoked` with reason `revoked`, and SHALL answer 204 whether or not a row changed.

#### Scenario: Revoke stops the credential
- **WHEN** the active credential of generation 3 is revoked
- **THEN** the answer SHALL be 204, the row SHALL be `revoked` with `revoked_at` equal to the clock, and one audit record `device_credential.revoked` SHALL exist

#### Scenario: Idempotent and silent
- **WHEN** the same revoke is sent twice, or names a node or generation that does not exist, or a node of another tenant
- **THEN** every answer SHALL be 204 with no body, no row of another tenant SHALL change, and no audit record SHALL be written for a call that changed nothing

#### Scenario: A caller cannot revoke the other type
- **WHEN** `tenant-admin` revokes the credential of a `branch_server` node
- **THEN** the answer SHALL be 204 and the row SHALL stay `active`

### Requirement: Audit of issue, supersede and revoke
Each issue, each superseded row and each revoke that changed a row SHALL write a platform audit record in the tenant
transaction with `actorType` `system`, a null `actorId` (the column is a uuid and a service caller has none) and the
caller id in `reason`.

#### Scenario: Audit content
- **WHEN** an issue supersedes one credential
- **THEN** the audit table SHALL hold `device_credential.issued` (changes: `node_id`, `node_type`, `generation`) and `device_credential.superseded` (changes: `node_id`, `generation`), and no record SHALL contain a key named `credential`, `token`, `password`, `private_key` or a JWK member

### Requirement: Tables with tenant isolation
`device_credential` and `device_proof_seen` SHALL be tenant tables created by two Liquibase changesets, the next two numbers after the last one (`0024` and `0025` on the deployed line)
from the tenant-table template (forced row level security, policies for `admin_app_tenant` and `admin_migrator`), SHALL
be registered in the isolation harness, and SHALL give the application role only the grants of design D2.

#### Scenario: Migration and rollback
- **WHEN** the changesets are applied to an empty database, rolled back and applied again
- **THEN** both succeed and `npm run check:changelog` reports gapless numbering (`0024`, `0025` follow `0018`)

#### Scenario: Tenant isolation
- **WHEN** the isolation harness runs with a credential and a proof row of tenant A
- **THEN** a session of tenant B SHALL see zero rows, an insert for tenant A from tenant B SHALL fail with 42501, and the harness audit SHALL list both tables as registered

#### Scenario: Grants
- **WHEN** the role-grant test inspects the two tables
- **THEN** `admin_app_tenant` SHALL have `SELECT`, `INSERT` and column `UPDATE (status, revoked_at, revoke_reason)` on `device_credential` and no `DELETE`, `SELECT`, `INSERT` and `DELETE` on `device_proof_seen`, and `admin_app_platform` SHALL have no privilege on either

#### Scenario: One active credential per node
- **WHEN** a second `active` row for the same `(tenant_id, node_id)` is inserted directly
- **THEN** the partial unique index SHALL refuse it, and a duplicate `(tenant_id, node_id, generation)` SHALL also be refused

### Requirement: Routes are declared and wired
The three new routes SHALL be in `ALL_ROUTES` with the right `databaseRole` and have `httpApi` events in
`serverless.yml`.

#### Scenario: Parity
- **WHEN** `src/handlers/serverless-config.test.ts` compares the router table and the `httpApi` events
- **THEN** `POST /k2/v1/device-credentials`, `POST /k2/v1/device-credentials/revoke` and `POST /device/v1/tokens` SHALL be present on both sides and the wiring guard test SHALL accept their `databaseRole` `tenant`
