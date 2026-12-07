# Capability: local-key-custody

`services/local-instance/src/custody/`. Implements `KeyCustody` of `pos-mfl-scaffold` D3 with the software seal (doc 3 section 9.7, third option). TPM use and managed-key SHA-1 support are UNCONFIRMED; no export operation exists.

## ADDED Requirements

### Requirement: Secrets exist only sealed at rest and in the callback
Certificate and CAF secrets SHALL be stored only as AES-256-GCM ciphertext under the sealing key read from `MFL_SEALING_KEY_FILE`, bound by AAD to purpose, id and fingerprint. `open` SHALL return a handle made by `createKeyHandle`. No method SHALL return key bytes. A missing or wrong-sized sealing key SHALL lock signing and keep reads working.

#### Scenario: Install and sign
- **WHEN** a seeded delivery (certificate and CAF) sealed to the instance key is installed and a receipt is signed through the engine with the Chile plug-in
- **THEN** the signed bytes SHALL verify with the three checks

#### Scenario: At rest
- **WHEN** the `custody_item` table, the sidecar and the identity table are dumped and scanned for the passphrase, `PRIVATE KEY`, `RSASK` and the PKCS#12 bytes
- **THEN** none SHALL be found in clear

#### Scenario: Wrong sealing key
- **WHEN** the sealing key file holds other 32 bytes after a restart
- **THEN** `open` SHALL fail with `CUSTODY_LOCKED`, `getLocalStatus` SHALL list `custody_locked`, and `consult` SHALL still answer

#### Scenario: Moved row
- **WHEN** a ciphertext is copied to another `ref_id` in the database
- **THEN** decryption SHALL fail authentication

#### Scenario: Revoked and expired
- **WHEN** the certificate is `revoked`, or `now` is after `notAfter`
- **THEN** `open` SHALL fail with `KEY_REVOKED` or `KEY_EXPIRED`, and a sign SHALL answer `CERTIFICATE_ERROR`

#### Scenario: CAF by number
- **WHEN** two CAF items exist for type 39 with ranges 1 to 100 and 101 to 200 and number 150 is signed
- **THEN** the second SHALL be used, and a number outside both SHALL answer `CAF_ERROR`

### Requirement: Sealed delivery is opened and checked
`install(SealedPackage)` SHALL decrypt the compact JWE (`ECDH-ES+A256KW` or `RSA-OAEP-256`, `enc` `A256GCM`), SHALL check `kid` against the instance key, the protected `cc-delivery` against `deliveryId`, the plaintext against `delivery-plaintext.v1` and each item against `manifest`, and SHALL install nothing on any mismatch.

#### Scenario: Wrong delivery id or key
- **WHEN** the JWE is bound to another `deliveryId`, or `kid` does not match
- **THEN** nothing SHALL be installed and the error SHALL be `decrypt_failed`

#### Scenario: Fingerprint mismatch
- **WHEN** an item fingerprint differs from the manifest
- **THEN** nothing SHALL be installed and the error SHALL be `unsupported_item` or `decrypt_failed` as the schema decides, with no plaintext in the message

#### Scenario: Rotation keeps both certificates
- **WHEN** a certificate with `effectiveFrom` T+3,600 s is installed beside the active one
- **THEN** `open` before T+3,600 s SHALL sign with the old certificate and after it with the new one, and `describe` SHALL list both

#### Scenario: Lease member required
- **WHEN** a `numbering_authorization` item has no `lease` member
- **THEN** it SHALL be refused and nothing SHALL be installed

#### Scenario: Unknown plaintext field
- **WHEN** the plaintext holds an extra member or a version other than 1
- **THEN** it SHALL be refused

#### Scenario: Both algorithms
- **WHEN** one delivery is sealed with `ECDH-ES+A256KW` and one with `RSA-OAEP-256`
- **THEN** both SHALL install

### Requirement: Instance identity and token client
`InstanceIdentity` SHALL generate an ES256 device key on first start, seal its private key, expose only `publicJwk()` with exactly `kty`, `crv`, `x`, `y`, sign proofs in IEEE P1363, and store the credential sealed. `K2TokenClient` SHALL exchange the credential at `POST /device/v1/tokens`, renew at 80 percent of `expires_in`, never log the credential or token.

#### Scenario: Binding
- **WHEN** `setBinding` is called with the claim data and the process restarts
- **THEN** `binding()` SHALL return the same values and a second `setBinding` with another `instanceId` SHALL be refused

#### Scenario: Public key shape
- **WHEN** `publicJwk()` is read
- **THEN** it SHALL have exactly four members and its thumbprint SHALL be stable across restarts

#### Scenario: Exchange and renewal
- **WHEN** the fake issuer answers `expires_in` 600
- **THEN** the client SHALL renew at 480 seconds and SHALL use the new token for the next relay call

#### Scenario: Failure backoff
- **WHEN** the exchange fails 3 times
- **THEN** the waits SHALL be 5, 10 and 20 seconds with jitter within plus or minus 20 percent, and the relay SHALL pause

#### Scenario: No private bytes
- **WHEN** a test scans the exported members of `InstanceIdentity` and `SealedKeyCustody`
- **THEN** none SHALL return private key bytes, a PEM, a CAF or a passphrase
