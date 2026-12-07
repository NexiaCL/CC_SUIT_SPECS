# MFL tenancy and auth (M03): K1 consumer, K2 verifier, RLS harness, scoped service credentials

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M03 of `architecture.md`. Roadmap increment 2S base (tenancy, authentication and authorization of every MFL cloud service).

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S base.
- **Wave**: 1, lane L4, first change of the lane (order M03, M04). First long database lane.
- **Depends on**: E6 `pos-mfl-scaffold` (stubs `packages/cloud-kit`, `services/fiscal-config`, isolation harness copy, compose, roles `mfl_fiscal_app` and `mfl_migrator`, Liquibase master with ranges `core/` 0001 to 0099), E1 `pos-device-credential-k2-extension` (fixtures only: golden device tokens, JWKS example), E2 (hardening of the sibling verifier it copies from, merged in wave 0).
- **Depended on by**: M04 (handlers, tables), M05 to M07 (verifier, `withTenant`), M09, M10, M12.
- **Frozen inputs** (read only):
  - `openspec/changes/pos-device-credential-k2-extension/` (E1): `design.md` D3 (ES256, P-256, `jkt`), D5 (device access token claims `node_type`, `store_id`, `generation`, `cnf.jkt`, roles `terminal` and `branch-relay`), D8 (token confusion: a user token has no `node_type`), D13 (LAN model; the LAN verifier itself is M06). Fixtures under `vendor/k2/` (E6 creates the folder and the drift entry; the orchestrator copy commit lands at the end of wave 0, after E1 merges; S-1 amendment A-20).
  - `openspec/changes/pos-mfl-admin-api-contracts/` (E7b): `design.md` D2 (security schemes, 13 permissions, 3 roles, error envelope, uniform refusal), D9 (error codes `UNAUTHENTICATED`, `FORBIDDEN`, `TENANT_SUSPENDED`, `TENANT_NOT_ACTIVE`, `SCOPE_VIOLATION`), OQ-AP-5 (the format of the instance credential is fixed here), S-1 amendment A-23 (`instanceCredential` audiences `mfl-outbox` and `mfl-fiscal-config`) and the operations that use them (A-16 `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning`, A-17 `applyLedgerEvents`).
  - `openspec/changes/pos-mfl-scaffold/` (E6): D8 (databases, roles, ranges), D10 (import boundaries), D12 (scripts).
  - Siblings read as source of the copy (after E2): `../CC_SUIT_TENANT_ADMIN/src/http/{router,body,correlation-id,cors,request-context,types,validation}.ts`, `src/db/{tenant-transaction,pool,tenant-id,errors}.ts`, `src/auth/{verify-tenant-token,principal,rsa}.ts`, `src/config/{index,defaults}.ts`, `src/handlers/api.ts`, `src/k1/{parse-k1-envelope,decide-tenant-event,apply-tenant-event,handle-k1-batch}.ts`, `db/templates/tenant-table.sql`, `test-support/tenant-isolation/**` (shared set); `../CC_SUIT_ADMIN/contracts/k1/**` and `contracts/k2/**`, `docs/contracts.md` K1 and K2 sections.
- **Fixture copies (E6's mechanism, S-1 amendment A-20)**: `vendor/k1/` (ADMIN `contracts/k1/**`) and `vendor/k2/` (ADMIN `contracts/k2/**` at tag `k2-device-v1.0.0`) with `VENDOR_MANIFEST.sha256` and the drift-script entry belong to `pos-mfl-scaffold` (E6, `mfl-drift-and-key-guard`); the orchestrator performs the copy commit at the end of wave 0, after E1 merges (gate W0). This change creates no vendor folder and no drift script; it only reads `vendor/k1/` and `vendor/k2/`.
- **Owned paths** (lane L4, restricted to this change): `packages/cloud-kit/**`, `services/fiscal-config/**` except `src/provisioning/**` and `db/changelog/provisioning/**` and `openapi/**`, `db/` role grants for `mfl_fiscal`.

## Why

Five services and two instance kinds need the same four things before they can hold a fiscal table: a tenant partition that appears on activation and stops signing on suspension (K1), a verifier for the two kinds of token that reach them (K2 user and device), row-level isolation proven by the harness, and a credential for the one caller that is neither a user nor a device (the cloud instance toward the outbox). Writing them once in `cloud-kit` is the reason `architecture.md` "Placement decisions" copies the plumbing from TENANT_ADMIN after E2 and does not publish a package (risk R-12: five copies, follow-up after Phase 2).

## What Changes

- **`packages/cloud-kit`** (`@cc-suit/cloud-kit`): router, body reader with size cap, correlation id, CORS (`exposedResponseHeaders`), request context, validation helper, `withTenant`/`tenantTransaction`, config loader, Lambda wrapper (`toLambdaHandler`), error envelope of E7b D2, and a provenance file listing the source files, their sibling hashes and the commit. Each copied file has a header naming its source.
- **K2 verification** (`src/auth/`): user-token and device-token verifiers, JWKS client with https only, timeout, size cap and refetch limit; permission map of the 13 permissions and 3 roles; `requirePermission`, `requireDeviceNode`; token confusion refusals.
- **K1 consumer**: pure `decideTenantEvent`, batch handler over a `TenantStateStore` port and `requireActiveTenant` in `packages/cloud-kit/src/k1/` (reused by M07 and M09); the PostgreSQL store, the hooks and the `tenant_state` and `k1_event_seen` tables in `services/fiscal-config`.
- **Service credentials**: ES256 signed token `instanceCredential` (claims fixed in design D5), minted by fiscal-config, verified statelessly by `cloud-kit`.
- **RLS harness registration**: the two tables, the role grants, the audit test that fails on an unregistered table, the leaky-runner self-test.
- **Fiscal-config service skeleton**: `GET /health`, the dev server on port 3400, the Serverless config with per-stage params and `package.patterns` `dist/src/**`.

Not built: any fiscal-config business route (M04), instance routes (M06, M07), outbox (M09). The LAN device-proof verifier (E1 D13) is M06.

## Capabilities

### New Capabilities

- `mfl-cloud-kit`: the copied plumbing, provenance, error envelope, Lambda wrapper, tenant transaction.
- `mfl-token-verification`: K2 user and device verifiers, JWKS client, permission map, confusion rules.
- `mfl-k1-tenant-state`: the K1 consumer, tenant state, partition on activation, suspension rule, the isolation harness registration.
- `mfl-service-credentials`: the `instanceCredential` format with its two audiences `mfl-outbox` and `mfl-fiscal-config`, minting, verification by audience and `instance_kind`, rotation.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written. Siblings are read.
- Tables added (database `mfl_fiscal`, folder `core/`, range 0001 to 0099): `tenant_state`, `k1_event_seen`. Both are registered in the isolation harness.
- Tax statements: none (this change holds no fiscal rule).
- Resolved by S-1 amendment A-20: the former finding F-1 (who creates `vendor/k1/`, `vendor/k2/` and the drift script) is closed; the mechanism is E6's.
- Resolved by S-1 amendment A-23: `instanceCredential` carries one audience per target (`mfl-outbox`, `mfl-fiscal-config`); `cloud-kit` verifies audience and `instance_kind`.
- Accepted, no contract change: F-2 E7b names no operation that creates the `cloud` instance record and its credential. M04 creates the `instance` table because leases reference it; the cloud row and its credentials are created by an internal function (M04 `ensureCloudInstance`, then `mintInstanceCredential` through the CLI, design D5.3). Fallback if the S-3 reviewer wants an HTTP operation: add it to E7b in a later amendment; nothing here changes because the function is the handler body.
- Accepted: F-3 role names of K2 user tokens are working names (OQ-AP-1); the permission map is data (`permissions.json`) so a rename is a data change.

## Open questions (defaults taken, see `design.md`)

OQ-M03-1 JWKS limits; OQ-M03-2 how K1 events reach MFL before real messaging (JSONL source and catch-up by `GET /k1/tenants`, as TENANT_ADMIN); OQ-M03-3 `instanceCredential` lifetime and revocation (per audience, A-23); OQ-M03-4 whether `tenant-suspended` revokes leases (default: no, it blocks new leases and deliveries, and instances stop at lease expiry); OQ-M03-5 per-tenant partition meaning.
