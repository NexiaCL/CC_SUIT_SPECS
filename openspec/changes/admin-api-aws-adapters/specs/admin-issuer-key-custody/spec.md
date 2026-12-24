## ADDED Requirements

### Requirement: The issuer private key never leaves KMS
`KmsKeyStore.createKeyPair(kid)` SHALL create an asymmetric KMS key (`RSA_2048`, usage `SIGN_VERIFY`), give it the alias `alias/ccsuite-<environment>-admin-issuer-<kid>` and the tags
`Sistema` and `Ambiente`, and return the public JWK (`kty RSA`, `alg RS256`, `use sig`, `kid`) derived from `GetPublicKey` and a `privateKeyRef` of the form `kms:<KeyId>`. No
call SHALL export private key material, and the database SHALL store the reference only.

#### Scenario: First key
- **WHEN** `createKeyPair('k1')` runs and the alias does not exist
- **THEN** one key and one alias are created and the JWK carries the modulus and exponent of the KMS public key

#### Scenario: Retry after a failed transaction
- **WHEN** `createKeyPair('k1')` runs and the alias already points to a key (the previous attempt created it and the database write failed)
- **THEN** that key is reused and no second key is created

### Requirement: Tokens are signed by KMS with RS256
`KmsKeyStore.sign(ref, input)` SHALL call KMS `Sign` with `RSASSA_PKCS1_V1_5_SHA_256` and message type `RAW` and return the signature as base64url, so a token verifies against the
published JWK with a standard RS256 library. A reference that is not `kms:<KeyId>` or a KMS error SHALL fail with an error that carries no key id.

#### Scenario: Round trip
- **WHEN** a token is signed through the adapter and verified with the JWK that `createKeyPair` returned
- **THEN** the verification succeeds

#### Scenario: Foreign reference
- **WHEN** `sign` receives `file:k1`
- **THEN** it fails with `Invalid key reference` and calls KMS zero times

### Requirement: Rotation keeps the old keys
Rotating the keys SHALL create the next key with the same adapter and leave the previous KMS key enabled while it is `retiring`, so tokens already issued still verify. No code in this
change SHALL schedule the deletion of a KMS key.

#### Scenario: Rotation
- **WHEN** `rotateKeys` runs in `aws` mode
- **THEN** the JWKS lists both public keys and the new key signs
