# Capability: cloud-envelope-custody

`services/cloud-instance/src/custody/`. Implements `KeyCustody` with envelope encryption (PoC-3 default). RK10 (keys in function memory) is an accepted risk. A managed-key signer adapter is added only if PoC-3 passes; that is outside this change.

## ADDED Requirements

### Requirement: Items are envelope-encrypted and bound to tenant, purpose and id
Certificate and CAF items SHALL be stored as AES-256-GCM ciphertext with a per-item data key wrapped by the `KeyWrapService`, with additional authenticated data of tenant, purpose and id. The AWS adapter SHALL pass the same members as the KMS encryption context.

#### Scenario: Round trip and signing
- **WHEN** a seeded certificate and CAF are installed for a tenant and a receipt is signed with the Chile plug-in
- **THEN** the document SHALL verify with the three checks

#### Scenario: Moved blob
- **WHEN** the ciphertext row is copied to another tenant or another id and opened
- **THEN** decryption SHALL fail authentication (fake) and the adapter test SHALL assert that the encryption context passed to the KMS client differs

#### Scenario: At rest and in logs
- **WHEN** `custody_item` is dumped and every log line of a signing run is scanned for the passphrase, `PRIVATE KEY`, `RSASK` and the PKCS#12 bytes
- **THEN** none SHALL be found

#### Scenario: Tenant without key material
- **WHEN** a tenant has no item
- **THEN** a sign SHALL answer `CERTIFICATE_ERROR` or `CAF_ERROR` (`other_instance`) and `consult` SHALL still answer

### Requirement: Memory rules
The loader SHALL decrypt only inside the callback of `useSigningMaterial`, SHALL zero its buffers afterwards, SHALL cache nothing by default, and SHALL cache the unwrapped data key (never the plaintext) for at most `dataKeyCacheSeconds` when configured.

#### Scenario: No cache by default
- **WHEN** 10 signs run with `dataKeyCacheSeconds` 0
- **THEN** the KMS fake SHALL record 20 unwrap calls (two per sign: the certificate and the CAF are two blobs with two data keys)

#### Scenario: Data key cache
- **WHEN** 10 signs run within 5 seconds with `dataKeyCacheSeconds` 300, and one more after 301 seconds
- **THEN** the fake SHALL record 2 unwraps for the first 10 and 4 in total

#### Scenario: Zeroing
- **WHEN** a test holds a reference to the buffer passed to the loader and the callback returns
- **THEN** every byte of that buffer SHALL be zero

#### Scenario: No exporting member
- **WHEN** the exported members of `EnvelopeKmsCustody` are scanned
- **THEN** none SHALL return key bytes, a PEM, a CAF or a passphrase

### Requirement: Items arrive as envelope blobs copied from fiscal-config
`importItems` SHALL copy the envelope blob and the public metadata of each certificate or CAF item into `custody_item` without decrypting it, SHALL verify that the AAD members equal the item's tenant, legal entity and purpose, and SHALL install nothing on any mismatch. `install(SealedPackage)` SHALL answer `unsupported_item`.

#### Scenario: Import and sign
- **WHEN** fiscal-config's M04 cipher encrypts a seeded certificate and CAF for a tenant and the items are imported through the in-memory provisioning source
- **THEN** a receipt SHALL be signed with the Chile plug-in and the document SHALL verify with the three checks, and the import SHALL have made no `Decrypt` call (the KMS fake counts zero before the first sign)

#### Scenario: Refusals
- **WHEN** an item has another tenant in its AAD, another purpose, an altered `wrappedDataKey`, or a fingerprint that differs from the decrypted content at first use
- **THEN** nothing SHALL be installed or used in each case and no message SHALL contain plaintext

#### Scenario: JWE delivery refused
- **WHEN** a compact JWE sealed delivery is passed to `install`
- **THEN** the answer SHALL be `unsupported_item`

#### Scenario: Revocation and rotation
- **WHEN** a revocation item and then a rotation item arrive
- **THEN** the old item SHALL be removed with an audit event and the new item SHALL be used for numbers after the effective time, and `describe` SHALL show both states correctly in between
