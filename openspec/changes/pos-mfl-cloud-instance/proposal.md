# MFL cloud instance (M07): Serverless Lambda handlers, scoped credentials, envelope-encryption custody, counter contention test

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M07 of `architecture.md`. Roadmap increment 2S.5. Round 7: every cloud service is Serverless Framework `^3.40.0` (`frameworkVersion: '3'`, `nodejs22.x`). Risk R-1 (cloud counter), RK10 (keys in function memory), R-15.

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S.5, acceptance criteria 1 (uniqueness, cloud part) and 4 (failover target latency, measured).
- **Wave**: 3, lane L11. Database lane (`mfl_cloud`).
- **Depends on**: M05 (engine, canonical schema, `PgSigningStore`, `assertSchemaEqualsCanonical`), M03 (cloud-kit: router, verifiers, K1 logic, service credentials with the two audiences `mfl-outbox` and `mfl-fiscal-config`, S-1 amendment A-23), M04 (envelope cipher, lease defaults), M06 (`createKeyHandle` usage, the relay rules the cloud relay copies).
- **Depended on by**: M08 (cloud as fallback in the 50,000 run), M10 (registry check extension), M11 (levels), M12 (cloud provisioning extension), P24 and P25 (POS failover clients).
- **Frozen inputs** (read only):
  - `openspec/changes/pos-mfl-fiscal-port/` (E7): D4 to D7, D10 (`mfl-cloud` target: the same capabilities as `mfl-local` plus registry-check).
  - `openspec/changes/pos-mfl-admin-api-contracts/` (E7b): `services/cloud-instance/openapi/instance.v1.yaml` (`getCloudHealth`, `getCloudStatus`), D2 (schemes: `deviceAccessToken`, no `lanDeviceKey` on the cloud), D5 ("the cloud instance receives no delivery; it uses envelope encryption by the managed key service, M07"), D11; `services/fiscal-config/openapi/provisioning.v1.yaml` operations `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning` with `CloudProvisioningBundle` and `EnvelopeItem` (S-1 amendment A-16; credential `instanceCredential` audience `mfl-fiscal-config`, `instance_kind` `cloud`, A-23); `relayDocuments` and its `settings` member (A-19).
  - `openspec/changes/pos-mfl-scaffold/` (E6): D6 (Serverless stub rules), D3, D4, D8.
  - `openspec/changes/pos-mfl-instance-core/` (M05), `pos-mfl-tenancy-and-auth/` (M03), `pos-mfl-numbering-and-leases/` (M04), `pos-mfl-local-instance/` (M06, `delivery-plaintext.v1`).
  - `docs/pos-platform/02-technical-architecture.md` sections 7.2 (cloud counter, scoped credentials), 7.9 (envelope encryption), 9.5; `architecture.md` "Gates and defaults" PoC-3 row.
- **Owned paths** (lane L11, restricted to this change): `services/cloud-instance/**` except `src/extensions/**` and `openapi/**`.

## Why

The cloud instance is the fallback of the terminal when the store server is down (N1) and the only signer of a store without a branch server. It runs the same engine as the local instance with different adapters, so the only new risk is in the adapters: several Lambda executions taking numbers at once, and key material living in managed-service ciphertext that is decrypted into function memory. Both are tested here.

## What Changes

- **Lambda handlers** (`src/handlers/api.ts`): one `api` function behind an HTTP API (`/fiscal/v1/*`, `/instance/v1/{health,status}`) through `toLambdaHandler`; K2 device token verification (terminal and branch-server nodes) with no LAN proof; tenant state check; per-tenant engine built per request.
- **Serverless config** (`serverless.yml`, `params/<stage>.yml`): `^3.40.0`, `nodejs22.x`, per-stage params, `exposedResponseHeaders`, `package.patterns` `dist/src/**`, `serverless package` without credentials.
- **Database** (`mfl_cloud`): the M05 canonical schema copied byte-for-byte (parity test), the two K1 tables, `custody_item`, `rate_window`; forced RLS; harness registration.
- **Envelope-KMS custody** (`src/custody/`): `EnvelopeKmsCustody implements KeyCustody` over the M04 `EnvelopeCipher` and a `KeyWrapService` with an AWS KMS adapter (SDK client behind the port, local fake for tests); import of envelope items that fiscal-config encrypted under the same managed key (E7b D5: the cloud instance receives no sealed delivery), through the `CloudProvisioningSource` port, whose real adapter calls `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning` (A-16; the adapter code is M12's extension under `src/extensions/provisioning`, this change fixes the port, the mapping and the contract test).
- **Cloud-specific adapters**: database-backed rate limiter (fixed one-minute buckets), per-tenant flags, `HighWaterRecorder` port (restore guard, fake and gated real adapter), K1 consumer wiring.
- **Counter contention test**: 2,000 signs at concurrency 50 for one tenant, plus a mixed 3-tenant run, zero duplicates, numbers contiguous.
- **Conformance** `mfl-cloud` through the Lambda handler: 57 cases.

Not built: the real AWS deployment (adapters are ports with local fakes), the HTTP adapter of `CloudProvisioningSource` and the fiscal-config handlers of the two cloud operations (M12), registry check (M10), levels (M11).

## Capabilities

### New Capabilities

- `cloud-instance-api`: handlers, Serverless config, auth, tenant state, conformance, restore guard.
- `cloud-envelope-custody`: the envelope-KMS custody, sealed install, memory rules.
- `cloud-counter-contention`: the counter under concurrent executions and the database adapters.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written. No AWS call is made by any test.
- Tables (`mfl_cloud`, `core/` and `audit/`): the six canonical tables, `tenant_state`, `k1_event_seen` (copies of the M03 changesets), `custody_item`, `rate_window`.
- Resolved by S-1 amendment A-16: the former finding F-1 (no E7b path for the cloud instance to get its envelope items and leases) is closed by `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning`; the port `CloudProvisioningSource` and its in-memory fake stay as the testing seam.
- Resolved by S-1 amendment A-23: the former finding F-2 (the credential had audience `mfl-outbox` only) is closed; the cloud instance holds two credentials, one per audience.
- Findings for the S-3 reviewer (not added here): F-3 a point-in-time restore of the cloud database moves the counter back exactly as a local restore does, and the sidecar of M06 has no cloud equivalent without an external store: the `HighWaterRecorder` port covers it and its real adapter (a conditional-write store) is gated on the AWS choice.
- Tax and SII statements: none asserted. Latency targets (1,500 ms p95 cloud) are labelled placeholders (`architecture.md` OQ-16), measured and reported, not required.

## Open questions (defaults taken, see `design.md`)

OQ-M07-1 one `api` function against one function per operation; OQ-M07-2 data key caching (default 0 s); OQ-M07-3 cloud rate window; OQ-M07-4 connection pooling; OQ-M07-5 how the cloud receives leases (resolved by A-16: the bundle); OQ-M07-6 key per tenant in KMS.
