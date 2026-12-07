# Capability: sealed-delivery

`services/fiscal-config/src/provisioning/delivery/`, `services/local-instance/src/extensions/provisioning/`. Operations `listInstanceDeliveries`, `getDeliveryContent`, `acknowledgeDelivery`. Detail in `design.md` D3, D5. **No operation exports a certificate or a key**; the one exit is the `ciphertext` of a `SealedDelivery`.

## ADDED Requirements

### Requirement: A delivery is a JWE to the registered key of one instance
The builder SHALL produce a compact JWE with `alg` `ECDH-ES+A256KW` (P-256 key) or `RSA-OAEP-256` (RSA key), `enc` `A256GCM`, protected header `kid` equal to the thumbprint of the registered key and `cc-delivery` equal to `deliveryId`, over the plaintext `delivery-plaintext.v1`. It SHALL decrypt the envelope blobs only inside `withPlaintext` and SHALL store only the JWE and the manifest.

#### Scenario: Both algorithms
- **WHEN** one instance registered an EC key and another an RSA 3,072-bit key and each gets a delivery
- **THEN** each JWE SHALL decrypt with its own private key (test-side, run-time keys) to a plaintext that validates against `delivery-plaintext.v1.schema.json` and whose items match the manifest fingerprints

#### Scenario: Bound to one delivery and one key
- **WHEN** the JWE of delivery A is presented to the instance as delivery B, or decrypted with another instance's key
- **THEN** the header check and the decryption SHALL fail

#### Scenario: Manifest
- **WHEN** `manifestSha256` is recomputed by the test from the canonical item list
- **THEN** it SHALL equal the stored value

#### Scenario: Plaintext never stored or logged
- **WHEN** the database, the logs and the heap strings of a run are scanned for the passphrase, `PRIVATE KEY`, `RSASK` and the PKCS#12 bytes
- **THEN** none SHALL be found in clear

### Requirement: Only the owner reads, only once it is pending, and the ciphertext does not outlive its use
`getDeliveryContent` SHALL require a branch-server token whose `sub` equals the delivery's `instanceId`. The ciphertext SHALL be deleted at acknowledgement, cancellation or after 72 hours (259,200 seconds).

#### Scenario: Scope
- **WHEN** another instance, a terminal token, a user token, or no token calls `getDeliveryContent`
- **THEN** the answers SHALL be 403 `SCOPE_VIOLATION`, 403, 401 and 401

#### Scenario: States
- **WHEN** content is read after acknowledgement, after cancellation, and after expiry
- **THEN** the answers SHALL be `DELIVERY_ALREADY_ACKNOWLEDGED`, `DELIVERY_CANCELLED` and a not-found style refusal, and the column SHALL be null in each case

#### Scenario: Life
- **WHEN** a test computes 72 * 3600
- **THEN** it SHALL equal 259,200 and a delivery SHALL expire at `created_at` plus that many seconds with a fake clock

#### Scenario: Acknowledge
- **WHEN** the instance acknowledges with the manifest fingerprints, then with a changed fingerprint on a second delivery, then `failed` with `decrypt_failed`
- **THEN** the first SHALL mark `acknowledged` and delete the ciphertext, the second SHALL answer `DELIVERY_FINGERPRINT_MISMATCH` and change nothing, and the third SHALL mark `failed` and delete the ciphertext

#### Scenario: List
- **WHEN** `listInstanceDeliveries` is called with the default filter
- **THEN** it SHALL return only `pending` deliveries of that instance, newest first, and `contentAvailable` true

### Requirement: No operation of the service exports key material
Across every operation of `provisioning.v1.yaml` and `fiscal-config.v1.yaml`, no response SHALL contain a certificate, key, CAF or passphrase except `SealedDelivery.ciphertext` of `getDeliveryContent` and, for the cloud instance, the KMS ciphertext `EnvelopeItem.envelope.encryptedPayload` of `getCloudProvisioningBundle` (S-1 amendment A-16; never plaintext).

#### Scenario: Inventory
- **WHEN** the E7b inventory test of `x-secret-response` operations runs against the implementation
- **THEN** the set SHALL be exactly `createProvisioningCode`, `issueRegistrationCode` (M06) and `claimProvisioning`, and the only response schema with `ciphertext` SHALL be used by one operation and the only response schema with `encryptedPayload` by one other operation (`getCloudProvisioningBundle`)

#### Scenario: Response scan
- **WHEN** every operation is called with valid input and each response is scanned for PEM markers and `RSASK`
- **THEN** none SHALL be found

### Requirement: The instance installs, acknowledges and removes
The local extension poller SHALL install each pending delivery through custody, install the lease of a `numbering_authorization` item through the lease installer, acknowledge with the installed fingerprints or the failure code, and remove an item named by a `certificate_revocation` delivery.

#### Scenario: Claim to signing (with fakes of the cloud side)
- **WHEN** the CLI claims with a code, the poller installs a certificate delivery and a lease delivery
- **THEN** a receipt SHALL be signed with a number in the lease range and verify with the three checks

#### Scenario: Wrong environment
- **WHEN** a delivery carries a CAF of `production` while the binding is `certification`
- **THEN** nothing SHALL be installed, the acknowledgement SHALL be `failed` with `unsupported_item` and signing SHALL be unchanged

#### Scenario: Revocation delivery
- **WHEN** a `certificate_revocation` delivery names the active certificate
- **THEN** the item SHALL be removed, `open` SHALL fail with `KEY_REVOKED` or `KEY_NOT_FOUND`, and a sign SHALL answer `CERTIFICATE_ERROR`

#### Scenario: Claim CLI secrecy
- **WHEN** the CLI runs with the code as an argument
- **THEN** logs and the process listing of the test SHALL not contain the code beyond the invocation line, and it SHALL print only the instance id
