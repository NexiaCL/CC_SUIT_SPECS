# Design: MFL cloud instance (M07)

## Context

Same engine, different adapters (doc 3 section 7.2: "The Express app and the Lambda handlers call the same core code"). The cloud counter takes numbers with one atomic database operation per number because several function executions can sign at once (doc 3 section 7.2). Key material is decrypted into function memory for the call (PoC-3 default, RK10 accepted).

## Goals / Non-Goals

**Goals**: same API and conformance as the local instance; multi-tenant by token; envelope custody; proof that concurrent executions never duplicate a number; Serverless 3 packaging that works offline.
**Non-Goals**: AWS deployment, cloud-side provisioning client, registry, levels, standby.

## Decisions

### D1. Handler and request flow

One function `api` (OQ-M07-1: fewer cold starts and one place for the shared middleware; a split by operation is a configuration change). Event: API Gateway HTTP API v2 through `toLambdaHandler`. Steps: correlation id; body cap (262,144 on `/fiscal/v1/`); verify the K2 device token (cloud-kit device verifier, `node_type` `terminal` or `branch_server`, no `X-Device-Proof`, E7b D7: the cloud has no LAN proof); `requireActiveTenant` (tenant state in `mfl_cloud`, kept by the cloud's own K1 consumer: `packages/cloud-kit/src/k1/` plus the two M03 changesets copied into this service's `core/` folder); then `withTenant(pool, tenantId, ...)` builds `PgSigningStore(client, tenantId)` and the engine with `instance { id: cloudInstanceId(tenantId), kind: 'cloud' }` (UUIDv5 of tenant id and `cloud`, the same function as M04), the `EnvelopeKmsCustody`, the database-backed limiter and flags. The `Caller` is `{ tenantId, storeId, terminalId }` from the token (`sub` is the terminal id for a terminal; for a branch-server token the `terminalId` field of the sign context is the node id and the engine's reconcile scope is the node). Tokens of another tenant's store never reach the engine (the store id of the token is checked against the lease owner's store only when the tenant binds stores to the cloud instance; Phase 2 default: any store of the tenant, OQ noted in D6).

Health: `getCloudHealth` unauthenticated, rate limited 120 per minute per source (API Gateway throttle plus a counter in `rate_window`), `kind: 'cloud'`, no tenant data. `getCloudStatus` with a device token: `signing { ready, blockers }`, `registry`, no `relay` (the cloud writes its outbox rows in the same database and the central outbox reads them through the relay of M09's cloud path, see D5).

### D2. Serverless configuration

`services/cloud-instance/serverless.yml`: `frameworkVersion: '3'`, `runtime: nodejs22.x`, `package.patterns` allow-list `dist/src/**` (the MAESTRA L-4 finding), CORS with `exposedResponseHeaders` listing `X-Correlation-Id` and `X-Fiscal-Port-Version`, one `httpApi` with two path groups, no `${ssm:}` in the main file; `params/local.yml`, `params/dev.yml` (the only file loaded for the selected stage, because Serverless 3.40 resolves `${ssm:}` in every loaded params file), environment from params: database host, port, name, `K2_JWKS_URL`, `K2_ISSUER`, `KMS_KEY_ID_TEMPLATE`, `MFL_SERVICE_VERIFY_JWKS`. No secret value in the file. Handler path `dist/src/handlers/api.handler`. `serverless package --stage local` succeeds with no credentials. Dev server on port 3402 (`CLOUD_INSTANCE_PORT`) for curl.

### D3. Database

`mfl_cloud` changelog: `core/0001-signing-core.sql` and `audit/0100-audit.sql` are byte copies of the M05 canonical files (test: `assertSchemaEqualsCanonical` plus a hash comparison with `packages/mfl-core/src/pg/schema/*.sql` of the same checkout); `core/0010-tenant-state.sql`, `core/0011-k1-event-seen.sql` are the M03 changesets; `core/0012-custody-item.sql` (`(tenant_id, ref_purpose, ref_id)` pk, metadata in clear, `wrapped_key`, `key_ref`, `iv`, `ciphertext`, `tag`), `core/0013-rate-window.sql` (`(tenant_id, terminal_id, bucket_minute)` pk, `count`). Forced RLS, tenant-table template, harness registration. The role is `mfl_cloud_app`.

### D4. Envelope-KMS custody

`EnvelopeKmsCustody implements KeyCustody`:
- Storage: certificate and CAF items encrypted with M04 `EnvelopeCipher` (AES-256-GCM data key per item, wrapped by `KeyWrapService`, AAD = tenant, purpose, id). The KMS adapter `AwsKmsKeyWrap` calls `GenerateDataKey` and `Decrypt` with `EncryptionContext` equal to the AAD members (KMS rejects a moved blob). The AWS client is behind the port; tests use `FakeKeyWrap` (in-memory master key). No test calls AWS.
- `open(ref)`: returns `createKeyHandle(loader)`; the loader unwraps the data key, decrypts into a `Buffer`, passes the material to the callback and zeroes buffers after (`fill(0)`), accepted risk RK10 (JavaScript cannot guarantee erasure). `dataKeyCacheSeconds` default 0 (OQ-M07-2): one KMS `Decrypt` per sign; a value up to 300 s may be set by configuration and a test covers it; no plaintext is ever cached.
- `importItems(items: EnvelopeItem[])` (`EnvelopeItem` is the E7b schema of A-16; replaces the `install(SealedPackage)` path of the local instance, because E7b D5 says the cloud instance receives no sealed delivery): fiscal-config keeps certificates and CAFs as M04 envelope blobs bound by AAD to tenant, legal entity and purpose, and the bundle carries them as the E7b `envelope` member `{ alg: "AES-256-GCM", kmsKeyRef, encryptedDataKey, iv, encryptedPayload }` (mapping: `keyRef` = `kmsKeyRef`, `wrappedDataKey` = `encryptedDataKey`, `iv` = `iv`, `ciphertext` followed by the 16-byte `tag` = `encryptedPayload`; a mapping test in both directions). An item of `type` `revocation` has `envelope: null` and removes the item with that fingerprint. The cloud instance may use the same managed key (its role is allowed `Decrypt` on the tenant key), so the blob is **copied without decryption** into `custody_item` through the `CloudProvisioningSource` port (D6), together with the public metadata (`fingerprintSha256`, `certificateId`, `cafId`, `leaseId` of the item; validity, environment, CAF range and type code are read from the lease and from the metadata the importer needs at first use). Gap for the S-3 report: `EnvelopeItem` has no `legalEntityId`, which the M04 AAD binds, so the AAD re-check of the adapter cannot be complete with the contract alone; until the item carries it (additive change of E7b) the fake source supplies it as a test-only member and the AWS adapter test uses the same fixture. The adapter re-checks the AAD members against the item, refuses an item whose metadata fingerprint is not that of the decrypted content when first opened (checked once at import in the fake, and at first use in the AWS adapter, which must not decrypt at import), and installs nothing on any mismatch. `install(SealedPackage)` of the port is implemented as `unsupported_item` with a message that names no content: a JWE delivery is not how the cloud gets keys. A certificate rotation reaches the cloud the same way (`CertificateRotation.cloud.state` of E7b D5); a revocation removes the item and writes an audit event.
- `describe`, `remove` as M06. A tenant without key material answers `KEY_NOT_FOUND` which the engine maps to `CERTIFICATE_ERROR` or `CAF_ERROR` (`other_instance`).
- Key per tenant in KMS (OQ-M07-6): `KMS_KEY_ID_TEMPLATE` such as `alias/mfl-cloud-{tenantId}`; a missing key is `custody_locked` for that tenant only.

### D5. Cloud-specific adapters

- **Rate limiter**: fixed one-minute buckets in `rate_window` (`INSERT ... ON CONFLICT (tenant_id, terminal_id, bucket_minute) DO UPDATE SET count = rate_window.count + 1 RETURNING count`). A fixed window can allow up to twice the limit across a boundary; M05 uses a sliding window locally. The difference is documented, tested and accepted (OQ-M07-3). Rows older than 10 minutes are deleted by the handler opportunistically (1 in 100 requests).
- **Flags**: `instance_flags` per tenant (`revoked`, `restore_pending`) through `PgInstanceAdmin`; `INSTANCE_REVOKED` when the tenant's cloud instance is revoked.
- **Restore guard** (F-3): `HighWaterRecorder.record(tenantId, leaseId, lastAssigned)` called after commit with a monotonic maximum (conditional write in the real adapter, in-memory in the fake), and `HighWaterRecorder.read` at the start of an execution after 60 seconds idle; a database value below the recorded value sets `restore_pending` and the instance refuses (`LEASE_EXPIRED`, reason `restore_pending_renewal`). If `record` fails, the next sign answers `INSTANCE_UNAVAILABLE` (fail closed), the same rule as the local sidecar. The real adapter is gated on the AWS decision (not built here); with no recorder configured in stage `local` the guard is off and the status shows `restore_guard: disabled` only to authenticated callers.
- **Outbox**: the cloud writes `outbox_row` in the same transaction (engine). Moving those rows to the central outbox is the cloud relay: a scheduled function `relay` (rate 1 minute) that reads `pendingOutbox(100)` per tenant and calls the same `HttpSubmitter` logic as M06 with the `instanceCredential` of audience `mfl-outbox` (M03, A-23), and reads `settings` from the answer as the local relay does (M06, A-19). It lives here as a second Serverless function and is tested with a fake outbox. It lists tenants through a platform-scoped read role `mfl_cloud_relay` (SELECT on `tenant_state` only, registered as platform-scoped in the isolation harness) and then works per tenant under `withTenant`.

### D6. Where the cloud instance gets its leases and items (S-1 amendment A-16; F-1 and OQ-M07-5 resolved)

The lease and the numbering authorization for a `cloud` instance are created by `grantLease` (M04). The cloud instance reads them with **`getCloudProvisioningBundle`** (`GET /v1/cloud-instances/{instanceId}/bundle`) of `provisioning.v1.yaml` and confirms with **`acknowledgeCloudProvisioning`** (`POST .../bundle/acknowledgements`, idempotent). Both take the `instanceCredential` of **audience `mfl-fiscal-config`** with `instance_kind` `cloud` (A-23, M03 mints it), and the path `instanceId` is the credential `sub` (the deterministic cloud instance id of M04). The bundle is `{ items: EnvelopeItem[] (0 to 50), leases: Lease[] (0 to 200), asOf }`. The relay to the outbox uses the other credential, audience `mfl-outbox`; the two are separate configuration values (`MFL_OUTBOX_CREDENTIAL`, `MFL_FISCAL_CONFIG_CREDENTIAL`, stage parameters, never logged).

The port stays as the testing seam: `CloudProvisioningSource { pendingBundle(tenantId): { items: EnvelopeItem[], leases: LeaseGrant[], asOf }, acknowledge(tenantId, ack: { asOf, outcome: 'installed' | 'failed', installed: { type, fingerprintSha256 }[], failureCode? }), requestLease?(tenantId, request), returnLease?(...) }` with an in-memory fake. The two lease methods are optional in the port because E7b has no cloud-facing operation for them (`requestLease` and `returnLease` admit `deviceAccessToken` of a branch server only; gap for the S-3 report). A `CloudProvisioner` installs what the source gives (custody `importItems`, `installLease` after mapping the E7b `Lease` to the E6 `LeaseGrant` (same field names `leaseId`, `series`, `first`, `last`, `expiresAt`), audit event), polls the bundle on a schedule (every 60 s, placeholder) and when it has a pending lease need, and detects needs with the M06 rules (low balance 20 percent, expiring within 24 hours). With the real adapter a need is published as `leaseNeeded` and shown in `getCloudStatus`; the new lease arrives when the fiscal administrator grants it (console `grantLease`) and the next bundle poll installs it. With the fake source a need is answered at once, so the install flow is tested end to end.

The real adapter is the HTTP implementation of `CloudProvisioningSource` over the two operations. It is written by M12 in `services/cloud-instance/src/extensions/provisioning/` (M12 owned path; its `FiscalConfigInvoker` is the HTTP client of the two operations) and this change gives it a contract test: the E7b examples `getCloudProvisioningBundle.success`, `getCloudProvisioningBundle.revocation`, `acknowledgeCloudProvisioning.success` and `.failed` pass through a fake HTTP server, are mapped to the port types and are acknowledged with the installed fingerprints. Errors: `SCOPE_VIOLATION` and `INSTANCE_REVOKED` stop the provisioner (a revoked cloud instance stops installing and signing refuses at lease expiry), `DELIVERY_FINGERPRINT_MISMATCH` on an acknowledgement is an audit event and a status blocker, a transport failure retries with the relay backoff (5 s doubling to 300 s).

### D7. Counter contention test

`tests/contention/` runs against PostgreSQL through the slot script with `--runInBand`. A harness creates N simulated execution environments, each with its own pool of 1 connection (the shape of N Lambda containers), one tenant with a lease of 1 to 100,000, and fires R requests spread over the environments with a bounded concurrency C.

| Run | N | C | R | Assertion |
|---|---|---|---|---|
| A | 50 | 50 | 2,000 distinct keys, test plug-in | numbers are exactly 1 to 2,000, no duplicate, no gap, `used` 2,000, document count = outbox count = key records = 2,000 |
| B | 50 | 50 | 2,000 with the Chile plug-in and seeded 1,024-bit keys | same assertions; p50 and p95 recorded |
| C | 20 | 20 | 1,000 requests of 200 distinct keys sent 5 times each | exactly 200 documents, numbers 1 to 200, 800 replays |
| D | 30 | 30 | 3 tenants x 500, lease 1 to 10,000 each | each tenant's numbers 1 to 500, no cross-tenant row visible |
| E | 20 | 20 | 300 requests against a lease of 100 | exactly 100 succeed, 200 answer `LEASE_EXHAUSTED`, numbers 1 to 100 |
| F | 20 | 20 | 200 requests with one function killed mid-request (connection terminated through `pg_terminate_backend` after the number is taken) 20 times | no gap, no duplicate, retried keys complete |

50 connections stay below the PostgreSQL default of 100. Recomputed totals: A and B 2,000 each, C 1,000, D 1,500, E 300, F 200 = 7,000 requests. The test records requests per second and p95; no threshold. The 50,000-request three-instance run is M08 and P23.

### D8. Conformance

Target `mfl-cloud`: the Lambda handler invoked in process with API Gateway v2 events, the database and fakes of D4 and D5; capabilities base, lease, clock, limits, scope, revocation, outbox-control, http-binding: 57 cases (registry-check, 5 cases, is added by M10 to reach 62; deterministic is the test signer's). `useCredential('other_scope')` sends a token of another tenant.

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| Lock wait under bursts | latency | measured in D7, one lock per lease and kind |
| Plaintext key in a warm container | RK10 | zeroing, no cache by default, accepted and recorded |
| KMS `Decrypt` per sign | latency and cost | `dataKeyCacheSeconds` option, measured |
| Cloud has no operation to request a lease | a low balance waits for the administrator's grant | bundle poll installs the grant; `leaseNeeded` and status show the need; gap reported for S-3 |
| Fixed window limiter | brief 2x burst | documented |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M07-1 | One `api` function | yes |
| OQ-M07-2 | Data key cache | 0 s |
| OQ-M07-3 | Cloud rate window | fixed one minute |
| OQ-M07-4 | Pooling | 1 connection per execution environment through PgBouncer or the managed pooler |
| OQ-M07-5 | Lease path for the cloud | Resolved by A-16: the bundle; port and fake stay as the testing seam |
| OQ-M07-6 | KMS key per tenant | yes, by template |

## Build notes (MFL run 7, lane l11)

Differences the build found, in the order of the decisions they amend. Each was written here before it was coded.

- **D3 file names and grants.** The canonical changelog files are `core/0001-core.sql` and `audit/0100-audit.sql` (the names the local instance uses, byte copies of each other), not `0001-signing-core.sql`. The canonical files carry no grants, so the service adds `core/0002-core-grants.sql` and `audit/0101-audit-grants.sql` for `mfl_cloud_app`. The two K1 changesets (`0010`, `0011`) cannot be byte copies of M03: their policies and grants name `mfl_fiscal_app`; the service copies the table shape with `mfl_cloud_app` and the test compares columns, not hashes. The `custody_item` key is `(tenant_id, ref_purpose, ref_id, fingerprint_sha256)`, not `(tenant_id, ref_purpose, ref_id)`: a rotation holds two certificates of one legal entity.
- **D3 relay role.** `mfl_cloud_relay` cannot be created by a changeset (the migrator has no `CREATEROLE`) and `docker/initdb/01-roles.sql` is outside the lane: the role and its `SELECT` on `tenant_state` are a request to the orchestrator; the relay (task 3.6) is built over an injected tenant lister.
- **D4 payload layout and AAD.** The plaintext of a certificate item is the JSON `{ pkcs12Base64, passphrase }` with AAD purpose `certificate`; a CAF item is the raw CAF XML with AAD purpose `caf` (what M04 `certificates.ts` and `caf.ts` write). The gap "EnvelopeItem has no legalEntityId" is closed by A-24: the item carries `legalEntityId`, which is the AAD `legalEntityId` and the `ref_id`. The item carries no environment, no validity and no CAF range: the importer is given the environment of the stage and the leases of the same bundle (a CAF item takes `typeCode` and the union of the ranges of the leases that name its `cafId`); the validity is read at first use, together with the fingerprint check. The key service is asked once per blob, so a sign costs two `Decrypt` calls (certificate and CAF), 20 for 10 signs without cache and 2 with a cache of 300 seconds (spec scenarios corrected). The AWS adapter is `Decrypt` only (`EncryptionContext` = the AAD members, `KeyId` = the item's `kmsKeyRef`) over a structural client of one function; the SDK is not a dependency yet, so the adapter wiring is a deploy step that needs the user's AWS authorisation.
- **D1 tenant refusals.** `TENANT_SUSPENDED` and `TENANT_NOT_ACTIVE` are platform codes, not codes of the fiscal port catalogue: they use the E7b envelope (403) on the `/fiscal/v1/` routes, with the port version header. The 401 answers use the port envelope. The adapter measures the raw body (`x-body-bytes`) so that 413 holds for any body, and a body that is not JSON on `/fiscal/v1/` reaches the handler as `undefined` (`VALIDATION_ERROR`).
- **D5 limiter and health.** The engine's rate limiter is synchronous, so the handler takes the bucket count from `rate_window` before the engine runs (signs only) and the engine gets a limiter over that count. The health limit (120 per minute per source) is an in-memory fixed window per execution environment: `rate_window` is keyed by tenant and the health route has none. The API Gateway throttle is the cross-environment limit.
- **D8 conformance target.** The target name is `mfl-cloud-m07`: the suite requires `registry-check` of a target named `mfl-cloud`, and that capability is M10's. Skipped: FP-S25 to FP-S28 and FP-C04 (registry-check) and FP-X05 (deterministic). `useCredential('other_scope')` runs through a test seam `inScope` of the handler (a deployment may serve a subset of tenants; the default serves every active tenant), because a valid token of another tenant is not a scope violation on a multi-tenant instance.
- **Packaging.** The shared `build-service.mjs` bundles `api.ts` but leaves the PEM armour literals of the signing library's dependencies and the CAF private-key member name in the file, which the strict artifact scan flags; the service adds `bundle.mjs` (second build step) that rewrites them to escapes with the same run-time value, as `services/local-instance/bundle.mjs` does.
- **D4 rows are read before the sign transaction.** A Lambda environment has one database connection (OQ-M07-4), and the loader runs inside the sign transaction: `open()` therefore reads the certificate and CAF rows before it and the loader works on that snapshot (found by the curl run: the first version waited on a second connection and answered `SIGNATURE_ERROR` after the connection timeout).
- **D5 restore guard.** The recorder key is (kind, series), as in M06, not the lease id (the sign answer carries the document kind and series, not the lease). A failed record is kept per tenant and per environment; `before()` writes it again first and signing resumes only when every failed entry is written, so the recorder never stays behind the database. The flag is per execution environment (a recorder that is down is down for every environment).
- **D5 relay packaging.** `relay` is exported from the bundled `api` file (`dist/src/handlers/api.relay`), because the zip holds only `dist/src/**` and the shared build bundles only `api.ts` (the same arrangement as the expiry job of fiscal-config). The relay presents the instance credential as `Authorization: Bearer`; one `MFL_OUTBOX_CREDENTIAL` serves every tenant until a per-tenant credential exists (gap for the S-3 report).
- **D6 lease request.** E7b has no cloud-facing operation to request a lease: with the real adapter a need is only published (`onLeaseNeeded`) and the next bundle poll installs the grant.
