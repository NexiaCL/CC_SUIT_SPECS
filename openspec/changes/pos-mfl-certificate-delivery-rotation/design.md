# Design: MFL certificate delivery and rotation (M12)

## Context

Doc 3 section 7.10: an administrator registers the server for a store and receives a one-time code with expiry; the new server generates its own key pair, presents the code and the public key, fiscal-config binds the server to store and legal entity, unwraps the certificate and numbering authorization for the entity, and returns them **encrypted to the server's public key** with lease and sub-range; the server decrypts, imports into protected storage, never to files or environment variables; revocation marks the server revoked, and the certificate is revoked with the issuer separately if compromise is suspected. E7b D5 fixed the HTTP surface; M04 holds the secrets as envelope blobs; M06 and M07 hold the receiving custody.

## Goals / Non-Goals

**Goals**: the only exit of key material is a sealed delivery; ordered, recoverable rotation; a production switch that cannot happen by accident; the instance-side flows that make a claimed server sign.
**Non-Goals**: verifying hardware attestation, revoking at the certificate issuer, console screens, a cloud transport decision (settled by S-1 amendment A-16: the two E7b cloud operations).

## Decisions

### D1. Tables (`mfl_fiscal`, `provisioning/` 0200 to 0299, tenant-table template, forced RLS, harness registration)

| File | Table | Columns and constraints |
|---|---|---|
| `0200` | `provisioning_code` | `code_id pk`, `store_id`, `legal_entity_id`, `kind` (`local`, `standby`), `label`, `code_sha256`, `lookup_tag` (first 8 hex of HMAC-SHA256 of the code under a service pepper), `state` (`active`, `used`, `revoked`, `expired`, `locked`), `failed_attempts`, `expires_at`, `created_by`, `used_by_instance_id`, `version`; unique `(tenant_id, lookup_tag, code_sha256)` |
| `0201` | `instance_claim` | `instance_id pk` (the M04 `instance` row), `device_key_jkt`, `encryption_key jsonb` (public JWK), `encryption_alg`, `software_version`, `attestation jsonb` (format and statement), `attestation_verified` false, `credential_id`, `generation`, `claimed_at` |
| `0202` | `delivery` | `delivery_id pk`, `instance_id`, `kind` (4 values of E7b), `state` (`pending`, `acknowledged`, `cancelled`, `expired`, `failed`), `created_at`, `expires_at` (+72 h), `manifest jsonb` (items without secrets), `manifest_sha256`, `sealed_ciphertext bytea` (null after acknowledgement, cancellation or expiry), `failure_code` |
| `0203` | `delivery_item` | `(delivery_id, position)`, `type`, `fingerprint_sha256`, `certificate_id`, `caf_id`, `lease_id` |
| `0204` | `certificate_rotation` | per E7b `CertificateRotation`; unique open rotation per `legal_entity_id` (partial unique where state in `scheduled`, `in_progress`); `cloud_state` |
| `0205` | `rotation_target` | `(rotation_id, instance_id)`, `delivery_id`, `state` |
| `0206` | `environment_change` | append-only history `(legal_entity_id, at, previous, environment, changed_by, reason)` |

The ciphertext column holds a JWE (ciphertext, not key material in the clear); it is the only place a sealed delivery exists, it is deleted at acknowledgement, cancellation or expiry, and a nightly job (`provisioning:expire`) discards any past `expires_at`.

### D2. Provisioning codes and the claim

Console: `createProvisioningCode` needs `fiscal.provisioning.manage` and a bound store (`STORE_NOT_BOUND`) with an `active` entity (`LEGAL_ENTITY_INACTIVE`); generates 16 characters from `ABCDEFGHJKMNPQRSTUVWXYZ23456789` (31 symbols; entropy 16 x log2(31) = 16 x 4.954 = 79.3 bits) with `randomInt`, stores only SHA-256 and the lookup tag, returns the code once (`Cache-Control: no-store`, listed in `x-secret-response`), life `ttlSeconds` default 3,600 (range 300 to 86,400). `listProvisioningCodes` never returns the text. `revokeProvisioningCode` is idempotent.

`claimProvisioning` (no bearer, `security: []`, code in the body), order of checks (E7b D5): shape (422); source-address rate limit 10 per minute and 5 failed attempts per code (`locked`) with one uniform answer `PROVISIONING_CODE_INVALID` for unknown, expired, used, revoked or locked; keys (422): `deviceKey` exactly `{ kty: EC, crv: P-256, x, y }` (`DEVICE_KEY_REJECTED`), `encryptionKey` EC P-256 or RSA of at least 3,072 bits with no private member (`ENCRYPTION_KEY_REJECTED`); the two keys must differ (same thumbprint refused). Then one transaction: create the instance in `provisioning` state bound to the code's store and entity (M04 table), call the issuer `POST /k2/v1/device-credentials` as `mfl-fiscal-config` with `node_type: branch_server`, `node_id` the new `instance_id` and the device key (a failure gives 503 `CREDENTIAL_ISSUER_UNAVAILABLE`, the instance row rolls back and the code stays `active`), mark the code `used`, set the instance `active`, create the initial deliveries: `certificate_install` (the entity's active certificate for the entity's environment, if any) and, if a CAF with room exists, no lease yet (`leaseRequired: true`: the instance asks, D5). The 201 `Claim` returns the credential once. Attestation is stored and **not verified** (`attestationVerified: false`, OQ-M12-3, UNCONFIRMED).

### D3. The sealed delivery

`buildSealedDelivery(delivery, instance)`: (1) load the items: the certificate blob and CAF blob from M04 tables; (2) inside one `EnvelopeCipher.withPlaintext` scope per item, compose `delivery-plaintext.v1` of M06 (`version` 1, `environment`, items with `effectiveFrom` for a rotation and `lease` for a numbering authorization, `revocation` items with the fingerprint only); (3) encrypt a compact JWE with `jose`: `alg` `ECDH-ES+A256KW` for a P-256 key or `RSA-OAEP-256` for an RSA key, `enc` `A256GCM`, protected header `kid` = Jkt of the registered key and `cc-delivery` = `deliveryId`; (4) store only the JWE and the manifest (fingerprints, ids); the plaintext object is dropped and its buffers zeroed. `manifestSha256` is the SHA-256 of the canonical JSON of the item list (E7 D5 rule). `getDeliveryContent` returns the `SealedDelivery` of E7b with `Cache-Control: no-store`; it needs a token of `node_type: branch_server` whose `sub` equals the delivery's `instanceId` (else `SCOPE_VIOLATION`), answers `DELIVERY_ALREADY_ACKNOWLEDGED` or `DELIVERY_CANCELLED` as applicable, and is available until acknowledgement or `expires_at`. `acknowledgeDelivery` with `installed` checks each fingerprint against the manifest (`DELIVERY_FINGERPRINT_MISMATCH`), deletes the ciphertext and marks `acknowledged`; with `failed` records the failure code and the delivery is final (`failed`, ciphertext deleted); the administrator re-issues through a new rotation or lease request.

No-export tests (E7b D8 and doc 3 section 7.2): across every operation of the file, no response carries a certificate, a key, a CAF or a passphrase except the `ciphertext` member of `SealedDelivery` returned by `getDeliveryContent` alone; a scan of database dumps finds the certificate only inside envelope blobs and JWE ciphertext, never in clear.

### D4. Rotation, revocation, instance revocation

`startCertificateRotation` (Idem, 202): `toCertificateId` must be `pending` for the same entity and environment (`CERTIFICATE_STATE_CONFLICT`), not expired (`CERTIFICATE_EXPIRED`); `fromCertificateId` active or null; `effectiveFrom` not in the past; one open rotation per entity (`ROTATION_CONFLICT`). In one transaction: create the rotation `scheduled`, a `certificate_rotation` delivery per `active` `local` and `standby` instance of the entity (with the new certificate and `effectiveFrom`), and the cloud item through the scheduler (`cloud_state` `pending`). The rotation is `in_progress` when the first delivery is created. **Completion**: every target `acknowledged` and `cloud_state` `updated`, then in one transaction the new certificate becomes `active` and the old `retired`, the rotation `completed`. Instances keep both certificates and sign with the new one from `effectiveFrom` (M06 `open` rule). Failure rule (OQ-M12-1, placeholder): a rotation not complete at `effectiveFrom + 72 hours` becomes `failed`, outstanding deliveries expire, a critical alert is opened with the list of instances, and the old certificate stays `active` (no change is made); the administrator starts a new rotation. A `failed` acknowledgement of one instance leaves the rotation `in_progress` with `counts.failed` greater than 0.
`revokeCertificate` (M04) calls `DeliveryScheduler.scheduleRevocation(certificateId)`: one `certificate_revocation` delivery per instance holding the certificate (fingerprint only); instances remove the item at acknowledgement; the cloud item is removed through the source. Revocation does not contact the certificate issuer (separate act).
`revokeInstance`: idempotent; revokes the K2 credential through the issuer `.../revoke` (tenant, node, generation), cancels pending deliveries (deleting ciphertext), moves the instance's active leases to `revoked` (held range stays held, M04), opens a `critical` alert for `suspected_compromise` and records the audit event; the instance stops signing at its lease expiry (R-15).

### D5. Instance-side flows (local extension; cloud extension in D6)

Using `asLocalHost` (M06) and the K2 token provider:
1. **Claim CLI** `npm run provisioning:claim -- --code ABCD-EFGH-JKMN-PQRS --url https://...`: reads `identity.publicJwk()` (device key) and generates the encryption key through the identity, sends `claimProvisioning`, stores the credential (`identity.setCredential`) and the binding (`identity.setBinding`: instance id, tenant, store, entity, kind, environment), prints only the instance id. The code is read from the argument or standard input and never logged.
2. **Delivery poller** every 60 seconds (OQ-M12-2): `listInstanceDeliveries(state=pending)`, for each `getDeliveryContent`, `custody.install`, and for a `numbering_authorization` delivery the lease from the plaintext through `leaseInstaller.install`; then `acknowledgeDelivery` `installed` with the installed fingerprints, or `failed` with the failure code (`custody_locked`, `decrypt_failed`, `unsupported_item`, `other`). A `certificate_revocation` delivery removes the item whose fingerprint it names. A `certificate_rotation` delivery installs with `effectiveFrom`.
3. **Lease flows**: subscribe to `leaseNeeds`: `requestLease` with `typeCode`, `series`, `desiredSize` null and `consumption` from the store (`leaseId`, `lastNumberUsed`, `usedCount`); the answer's delivery is picked up by the poller. On expiry, decommission or replacement: `returnLease` with `lastNumberUsed`, `usedCount`, `skippedNumbers` (numbers of the lease with no stored document, at most 1,000) and the reason. A lost link never reuses a number: the unused tail is reclaimed only through the return (M04 D5).
4. **Environment binding**: items of an environment other than the binding's are refused (`unsupported_item`); the status blocker `environment_unset` shows until the binding exists.

### D6. Cloud side (S-1 amendment A-16; F-1 and OQ-M12-6 resolved)

Two operations of `provisioning.v1.yaml`, both `instanceCredential` of **audience `mfl-fiscal-config`**, `instance_kind` `cloud`, `sub` equal to the path `instanceId` (A-23, verified by M03 `verifyInstanceCredential` with the scopes `fiscal.bundle.read` and `fiscal.bundle.acknowledge`; another audience is 401 `UNAUTHENTICATED`, another kind or instance 403 `SCOPE_VIOLATION`, a revoked instance 403 `INSTANCE_REVOKED`).

- **Server side (fiscal-config, this change, `src/provisioning/cloud/`)**: `getCloudProvisioningBundle` answers `CloudProvisioningBundle` `{ items, leases, asOf }` for the one `cloud` instance of the tenant (the M04 `instance` row): `items` are `EnvelopeItem` values built by `buildCloudBundle(tenantId)` (certificate and numbering authorization blobs of M04 converted to the E7b `envelope` member `{ alg, kmsKeyRef, encryptedDataKey, iv, encryptedPayload }` without decryption when the blob is already under the managed key, mapping in M07 D4; a `revocation` item with `envelope` null for each revoked or retired fingerprint the cloud still holds; at most 50), `leases` are the active leases of that instance through the M04 repository (at most 200), `asOf` is the cut time. `acknowledgeCloudProvisioning` runs `applyCloudAck(tenantId, request)`: idempotent on the same `asOf` and `outcome` (no `Idempotency-Key`), 422 `DELIVERY_FINGERPRINT_MISMATCH` when an `installed` entry is not in the bundle of that `asOf`, and it moves `CertificateRotation.cloud.state` to `updated` or `failed` and returns that rotation in `rotation`, or null. No route returns plaintext, so the E7b rules R1 to R5 hold with exactly two sealed exits (`SealedDelivery` and `EnvelopeItem`). The two handlers are registered by this change; `applyLedgerEvents` is not (M04).
- **Cloud side (cloud instance, `src/extensions/provisioning/`)**: `FiscalConfigInvoker` port `{ getCloudBundle(tenantId), acknowledgeCloud(tenantId, ack) }` with an in-memory fake (testing seam) and the real adapter `HttpFiscalConfigInvoker` that calls the two operations with the credential of audience `mfl-fiscal-config` (`MFL_FISCAL_CONFIG_CREDENTIAL`, never logged). The extension implements `CloudProvisioningSource` (M07 D6) over the invoker: bundle to `importItems` and `installLease`, acknowledgement with the installed fingerprints and `asOf`, no re-pull of acknowledged ids (the acknowledgement is what stops fiscal-config from offering the same item again), and the retry and error rules of M07 D6.
- The earlier draft's gap, a cloud request or return of a lease, stays open: E7b has no cloud-facing `requestLease` or `returnLease` (see the report); a cloud low balance waits for the console grant and the next bundle poll.

### D7. Environment guard

`switchSigningEnvironment` (`fiscal.environment.switch`, `If-Match`): body `environment`, `reason` (10 to 200), `acknowledgeLegalEffect` (true for production). Rules in order (E7b D5): flag `PRODUCTION_ISSUANCE_ENABLED` off gives 409 `PRODUCTION_BLOCKED` (`details.reason: gate_not_open`; the flag is a per-stage parameter, default off, OQ-AP-9); an `active` certificate and a non-exhausted CAF of the target environment (`PRODUCTION_PREREQUISITE_MISSING`, `details.missing`); no `active` lease of the other environment (`ENVIRONMENT_HAS_ACTIVE_LEASES`, at most 20 ids). Switching back to certification has the last rule only. The change records actor (`sub`), time, reason and previous value in `environment_change` and the audit chain. **Single writer**: `legal_entity.environment` is written only by `src/provisioning/environment/set-environment.ts` (a static test greps the service for writes). Engine side: every signing call and every dispatch carries the environment explicitly with no default (E7 D3, bridge rule); a document's environment is the one of the custody items it was signed with (M06), and certificate and CAF of different environments never combine (M06 refusal, tested here at delivery time).

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| Claim code guessed | rogue instance | 79.3 bits, 5 failures lock, rate limit, uniform answer |
| Rotation leaves one server behind | that server signs with a revoked certificate | completion rule, expiry rule, alert, two certificates kept |
| Sealed ciphertext kept too long | exposure | deleted at ack, cancel and expiry, nightly job, 72 h life |
| Production switch by mistake | legal effect | flag off, prerequisites, no active leases, reason, named actor |
| Cloud bundle and a cloud lease request | the cloud cannot ask for a lease | D6: the bundle carries granted leases; the request gap is reported |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M12-1 | Rotation failure rule | failed at `effectiveFrom` + 72 h, old certificate stays |
| OQ-M12-2 | Poller interval | 60 s |
| OQ-M12-3 | Attestation | stored, not verified |
| OQ-M12-4 | Environment writer | single module |
| OQ-M12-5 | Issuer credential | `K2_ISSUE_KEY_MFL` per stage |
| OQ-M12-6 | Cloud transport | Resolved by A-16: the two E7b operations with the audience `mfl-fiscal-config` credential |
