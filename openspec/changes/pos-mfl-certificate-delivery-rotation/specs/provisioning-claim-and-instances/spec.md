# Capability: provisioning-claim-and-instances

`services/fiscal-config/src/provisioning/{codes,claim,instances,leases}/`, changelog `provisioning/0200` to `0203`. Operations `createProvisioningCode`, `listProvisioningCodes`, `revokeProvisioningCode`, `claimProvisioning`, `listInstances`, `getInstance`, `revokeInstance`, `requestLease`, `returnLease`. Detail in `design.md` D1, D2, D4, D5. Hardware attestation is stored and not verified (UNCONFIRMED).

## ADDED Requirements

### Requirement: Codes are strong, single-use and uniform in refusal
A provisioning code SHALL have 16 characters from the 31-symbol alphabet in four groups, SHALL be stored only as SHA-256 and a lookup tag, SHALL live `ttlSeconds` (default 3,600; 300 to 86,400), SHALL lock after 5 failed attempts, and SHALL be returned once.

#### Scenario: Create and list
- **WHEN** an administrator creates a code for a bound store
- **THEN** the answer SHALL be 201 with the code once and `Cache-Control: no-store`, and `listProvisioningCodes` SHALL show state and expiry and never the text

#### Scenario: Entropy recomputed
- **WHEN** a test computes 16 * log2(31) and generates 10,000 codes
- **THEN** the value SHALL be between 79.2 and 79.3, all codes SHALL be distinct and only use the alphabet

#### Scenario: Store not bound
- **WHEN** the store has no active legal entity
- **THEN** the answer SHALL be 409 `STORE_NOT_BOUND`

#### Scenario: Uniform refusal
- **WHEN** a claim uses an unknown code, an expired code, a used code, a revoked code and a locked code
- **THEN** all five SHALL answer 401 `PROVISIONING_CODE_INVALID` with the same message

#### Scenario: Lock and rate limit
- **WHEN** 5 wrong attempts target one code, and 11 claims arrive in a minute from one source address
- **THEN** the right code SHALL then answer `PROVISIONING_CODE_INVALID` and the 11th claim SHALL answer 429 `RATE_LIMITED`

#### Scenario: Revoke is idempotent
- **WHEN** `revokeProvisioningCode` is called twice
- **THEN** both SHALL answer the same and a later claim SHALL be refused

### Requirement: The claim binds, issues a credential and creates deliveries atomically
`claimProvisioning` SHALL check shape, code, then keys, SHALL require `deviceKey` exactly P-256 `{ kty, crv, x, y }` and `encryptionKey` EC P-256 or RSA of at least 3,072 bits without private members and with a thumbprint different from the device key, and SHALL in one transaction create the instance, call the issuer, mark the code used and create the initial deliveries. A failed issuer call SHALL leave the code `active` and no instance.

#### Scenario: Happy path with the fake issuer
- **WHEN** a valid claim arrives
- **THEN** the answer SHALL be 201 `Claim` with `instanceId`, tenant, store, entity, `instanceKind` of the code, `environment`, a credential shown once, `attestationVerified` false and `leaseRequired` true, and the issuer fake SHALL have received `node_type` `branch_server` with that `instanceId` and the device key

#### Scenario: Key refusals
- **WHEN** the device key has a `d` member, is not P-256, the encryption key is RSA 2,048 bits, has a private member, or equals the device key
- **THEN** the answers SHALL be `DEVICE_KEY_REJECTED` or `ENCRYPTION_KEY_REJECTED` (422) and the code SHALL stay unused

#### Scenario: Issuer down
- **WHEN** the issuer fake answers 503
- **THEN** the answer SHALL be 503 `CREDENTIAL_ISSUER_UNAVAILABLE`, the code SHALL stay `active` and no instance row SHALL exist

#### Scenario: Initial deliveries
- **WHEN** the entity has an active certificate for its environment
- **THEN** one `certificate_install` delivery SHALL exist for the instance with the certificate's fingerprint in its manifest and no plaintext in the database

#### Scenario: Claim response is the only place the credential appears
- **WHEN** all responses and logs of a run are scanned for the credential string
- **THEN** it SHALL appear only in the claim response

### Requirement: Instances can be read and revoked
`listInstances` and `getInstance` SHALL return the instance state with `ETag`. `revokeInstance` SHALL be idempotent and SHALL revoke the K2 credential, cancel pending deliveries (deleting ciphertext), move active leases to `revoked`, and open a critical alert for `suspected_compromise`.

#### Scenario: Revoke effects
- **WHEN** an instance with one pending delivery and one active lease is revoked as `suspected_compromise`
- **THEN** the issuer fake SHALL receive one revoke with the tenant, node and generation, the delivery SHALL be `cancelled` with null ciphertext, the lease SHALL be `revoked` and keep its held range, a critical alert SHALL be open and a second call SHALL change nothing

#### Scenario: Revoked instance calls
- **WHEN** a revoked instance calls `requestLease`
- **THEN** the answer SHALL be 403 `INSTANCE_REVOKED`

### Requirement: Lease request and return
`requestLease` SHALL apply the report in `consumption` first, then allocate with the M04 rules, and SHALL answer 201 with the lease and a `numbering_authorization` delivery. `returnLease` SHALL be idempotent and answer the unused range and whether annulment is pending.

#### Scenario: Replenishment with consumption
- **WHEN** an instance with a lease 1 to 10,800 and `lastNumberUsed` 8,700 requests a new lease with that consumption
- **THEN** the answer SHALL contain a lease that overlaps nothing and a delivery whose manifest names the lease id

#### Scenario: Return after a gap
- **WHEN** `returnLease` reports `lastNumberUsed` 100, `usedCount` 98 and `skippedNumbers` `[40, 77]`
- **THEN** numbers 40 and 77 SHALL be listed as `skipped` in the ledger and `unusedRange` SHALL start at 101

#### Scenario: Another instance's lease
- **WHEN** a token whose `sub` is instance A calls a path of instance B
- **THEN** the answer SHALL be 403 `SCOPE_VIOLATION`

### Requirement: Tables and isolation
The tables of this capability SHALL follow the tenant-table template with forced RLS, be registered in the harness, and use the range 0200 to 0299.

#### Scenario: Harness and ranges
- **WHEN** the isolation suite and `check:service-changelogs` run
- **THEN** every probe SHALL pass and every changeset of this change SHALL be inside `provisioning/` 0200 to 0299
