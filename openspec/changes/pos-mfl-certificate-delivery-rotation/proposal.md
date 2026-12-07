# MFL certificate delivery and rotation (M12): provisioning code, sealed delivery, rotation, revocation, environment guard

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M12 of `architecture.md`. Roadmap increment 2S.10 (size M). Doc 3 section 7.10 (provisioning a branch server and delivering the certificate). Rule: **no operation exports a certificate or a key**; the only exit is a delivery sealed to the registered key of one instance. A document issued in certification mode is never marked production (2G criterion 5): the switch is a dated, audited action by a named person.

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S.10; acceptance criteria 9 (a lease lost to a connectivity gap is recovered without reusing a number: the request and return flows) and the guards of Phase 2G.
- **Wave**: 5, lane L16, second change (order M11, M12). Database lane (`mfl_fiscal`, `provisioning/` range 0200 to 0299).
- **Depends on**: M04 (certificates, CAFs, leases, instance table, `DeliveryScheduler` port, envelope cipher), M06 (custody `install`, `delivery-plaintext.v1`, host superset, token client, lease installer and needs), M07 (cloud custody, `CloudProvisioningSource` port), M03 (verifiers, service credentials with the audience `mfl-fiscal-config`, S-1 amendment A-23), E1 (issuer routes for `branch_server`), E7b (`provisioning.v1.yaml`).
- **Depended on by**: M13 (console provisioning screens), P23 (acceptance), the pilot gate G0-C.
- **Frozen inputs** (read only):
  - `openspec/changes/pos-mfl-admin-api-contracts/` (E7b): `services/fiscal-config/openapi/provisioning.v1.yaml` (19 of its 20 operations are this change's: the 17 of the earlier draft plus the two cloud operations of S-1 amendment A-16; `applyLedgerEvents` (A-17) is served by M04), `design.md` D5 (codes: 16 characters, 79.3 bits, life 3,600 s range 300 to 86,400, lock after 5; claim checks in order; `SealedDelivery` with `alg`, `enc`, `kid`, `cc-delivery`, `manifestSha256`; delivery life 72 hours; rotation and environment rules; `revokeInstance` effects), D8 (no-export rules R1 to R5), D9 (codes), D11 (numbers).
  - `openspec/changes/pos-device-credential-k2-extension/` (E1): `design.md` D4 (`POST /k2/v1/device-credentials` and `/revoke` as caller `mfl-fiscal-config`, node type `branch_server`, `x-service-key` from `ADMIN_DEVICE_ISSUE_KEY` / `K2_ISSUE_KEY_MFL`), D3 (device key), D6 (exchange).
  - `openspec/changes/pos-mfl-local-instance/` (M06): `design.md` D4 (custody, `delivery-plaintext.v1` including `effectiveFrom` and `lease`, `InstanceIdentity.setBinding`), D5 (installer, needs), D8 and D8a (host superset, backends).
  - `openspec/changes/pos-mfl-cloud-instance/` (M07): D4 (`importItems`), D6 (`CloudProvisioningSource`).
  - `openspec/changes/pos-mfl-numbering-and-leases/` (M04): `DeliveryScheduler`, `requestLease` and `returnLease` domain functions (D5), alerts.
  - `docs/pos-platform/02-technical-architecture.md` sections 7.9, 7.10, 8.1; `architecture.md` "Gates and defaults" (PoC-3, OQ-6) and "Notes for the spec writer" item 4.
- **Owned paths** (lane L16, restricted to this change): `services/fiscal-config/src/provisioning/**`, `services/fiscal-config/db/changelog/provisioning/**` (range 0200 to 0299), `services/local-instance/src/extensions/provisioning/**`, `services/cloud-instance/src/extensions/provisioning/**`.

## Why

A branch server becomes an instance only through a one-time code, and a certificate reaches it only inside a delivery that its own key can open. Rotation, revocation and the production switch are the three moments when a mistake costs money: an old certificate kept after a compromise, a rotation that leaves one server behind, a certification document sent as production. This change makes each of them a recorded, ordered, tested procedure, and it keeps the answer to "can anyone get the key out" at no.

## What Changes

- **fiscal-config provisioning module**: the 19 operations of `provisioning.v1.yaml` of this change (11 console, 8 instance-facing: the 6 of branch servers and, from S-1 amendment A-16, `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning`); the twentieth, `applyLedgerEvents` (A-17), is the ledger consumer of M04 and is not registered here.
- **Tables** (`provisioning/` 0200 to 0299): `provisioning_code`, `instance_claim`, `delivery`, `delivery_item`, `certificate_rotation`, `rotation_target`, `environment_change`.
- **Sealed delivery builder**: decrypts the envelope blobs of M04 inside a callback, builds `delivery-plaintext.v1`, encrypts a compact JWE (`ECDH-ES+A256KW` or `RSA-OAEP-256`, `A256GCM`) to the instance's registered key, stores only the ciphertext until acknowledged or expired (72 hours), then discards it.
- **Issuer client**: `DeviceCredentialIssuer` port with an HTTP adapter for the E1 routes and a fake.
- **`DeliveryScheduler`** (the port of M04) implemented: lease delivery, revocation delivery, rotation delivery, cloud item sync.
- **Rotation and revocation**: scheduled rotation with both certificates kept until `effectiveFrom`, completion rule, expiry handling; certificate revocation deliveries; instance revocation effects.
- **Environment guard**: the production switch rules, the platform flag `PRODUCTION_ISSUANCE_ENABLED` (off), prerequisite checks, history, and a static test that the environment is written by one module only.
- **Local instance extension**: operator CLI `provisioning:claim`, delivery poller, lease needs to `requestLease`, `returnLease`, revocation and rotation handling, environment binding.
- **Cloud side** (S-1 amendment A-16): the fiscal-config handlers of `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning` under `src/provisioning/cloud/` (credential `instanceCredential`, audience `mfl-fiscal-config`, `instance_kind` `cloud`, A-23), and, in the cloud instance extension, the real `CloudProvisioningSource` adapter whose `FiscalConfigInvoker` is the HTTP client of those two operations. The `FiscalConfigInvoker` port with its fake stays as the testing seam.

Not built: any route that returns a key, the certificate issuer's revocation (a separate act, doc 3 section 7.10 last paragraph), hardware attestation verification (stored, not verified, UNCONFIRMED), the console screens (M13).

## Capabilities

### New Capabilities

- `provisioning-claim-and-instances`: codes, claim, issuer call, instances, revocation of an instance, lease request and return.
- `sealed-delivery`: the builder, the JWE, listing, content, acknowledgement, expiry, no-export tests, instance-side install.
- `certificate-rotation-and-revocation`: rotation, completion, certificate revocation deliveries, cloud update.
- `signing-environment-guard`: environment switch, flag, history, binding, single writer.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written. The E1 issuer is reached through a port with a fake; no test calls ADMIN or AWS.
- Resolved by S-1 amendment A-16: the former finding F-1 (no E7b route for the cloud instance, credential audience `mfl-outbox` only) is closed by `getCloudProvisioningBundle` and `acknowledgeCloudProvisioning` and by the second audience of A-23. No Lambda-to-Lambda invoke contract is needed.
- Findings for the S-3 reviewer (not added here): F-2 the plaintext of a sealed delivery is fixed by M06 (`delivery-plaintext.v1`) and produced here; F-3 the claim needs the store id and legal entity of the code: `createProvisioningCode` binds them from the store binding of M04 (`STORE_NOT_BOUND` otherwise); F-4 the instance learns the numbers of a console-granted lease only from its `numbering_authorization` delivery (no `getLease` route for instances).
- Tax and SII statements: none asserted. Whether the issuer of the certificate allows copies on several servers is UNCONFIRMED (OQ-6, round 3: the customer supplies the certificate); the design delivers copies to branch servers and the cloud (D8) and the fallback is a different custody design. CAF splitting stays the user statement of round 3.

## Open questions (defaults taken, see `design.md`)

OQ-M12-1 rotation failure rule; OQ-M12-2 poller interval; OQ-M12-3 attestation not verified; OQ-M12-4 environment writer; OQ-M12-5 issuer credential configuration; OQ-M12-6 cloud transport (resolved by A-16: the two E7b operations).
