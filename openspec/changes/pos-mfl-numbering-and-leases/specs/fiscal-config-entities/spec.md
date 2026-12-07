# Capability: fiscal-config-entities

`services/fiscal-config/` (legal entities, store binding, conventions) and `packages/cloud-kit/src/envelope/`. Detail in `design.md` D2, D3, D4. Operations: `listLegalEntities`, `createLegalEntity`, `getLegalEntity`, `updateLegalEntity`, `getStoreLegalEntity`, `bindStoreToLegalEntity`, `listStoreLegalEntityHistory` of `fiscal-config.v1.yaml`.

## ADDED Requirements

### Requirement: Legal entities and store binding follow the contract
Each operation SHALL validate against its schema in `fiscal-config.v1.yaml`, take the tenant from the token, require the permission of the contract, answer `ETag` on reads and `PUT` and `PATCH` writes, require `If-Match` on `updateLegalEntity` and `bindStoreToLegalEntity` (428 and 412), and accept `Idempotency-Key` on `createLegalEntity` (replay header on a repeat, 409 `IDEMPOTENCY_KEY_REUSED` for another body).

#### Scenario: Create and read
- **WHEN** a fiscal administrator creates a legal entity with a valid tax id and country `CL`
- **THEN** the answer SHALL be 201 with `version` 1, `status` `active`, `environment` `certification`, and `GET` SHALL return the same body and `ETag: "1"`

#### Scenario: Unsupported country
- **WHEN** `countryCode` is `MX`
- **THEN** the answer SHALL be 422 `COUNTRY_PROFILE_UNSUPPORTED` and nothing SHALL be written

#### Scenario: Duplicate tax id
- **WHEN** a second entity of the same tenant uses the same tax id
- **THEN** the answer SHALL be 409 `LEGAL_ENTITY_TAX_ID_EXISTS`, and the same tax id in another tenant SHALL succeed

#### Scenario: Stale update
- **WHEN** `updateLegalEntity` carries `If-Match: "1"` after another update made the version 2
- **THEN** the answer SHALL be 412 `PRECONDITION_FAILED` with `details.currentVersion` 2

#### Scenario: Binding is dated and history is kept
- **WHEN** a store is bound to entity A effective T1 and then to entity B effective T2 after T1
- **THEN** `getStoreLegalEntity` SHALL return B, the history SHALL list B then A, and a binding with `effectiveFrom` before T2 SHALL give `STORE_BINDING_CONFLICT`

#### Scenario: Issuer fields round trip (A-18)
- **WHEN** a legal entity is created with `giro` "Supermercado", `acteco` ["471100"], `comuna` "Providencia", `branchCode` "1234", `resolutionNumber` 80 and `resolutionDate` "2014-08-22", and then read, and updated with `giro` null
- **THEN** the create answer and the read SHALL carry the six values, the update SHALL set only `giro` to null and leave the other five, and an entity created without them SHALL answer `giro`, `comuna`, `branchCode`, `resolutionNumber` and `resolutionDate` null and `acteco` `[]`

#### Scenario: Issuer field bounds
- **WHEN** `acteco` has 5 items or an item "47110", or `branchCode` has 10 characters, or `resolutionNumber` is -1
- **THEN** the answer SHALL be 422 `VALIDATION_FAILED` with a pointer to the member and nothing SHALL be written

#### Scenario: Bind refused without issuer data (A-18)
- **WHEN** a store is bound to an entity whose `comuna` and `resolutionDate` are null
- **THEN** the answer SHALL be 422 `VALIDATION_FAILED` with `details.missing` equal to `["comuna", "resolutionDate"]`, no binding row SHALL be written and the store SHALL stay unbound

#### Scenario: Bind accepted with issuer data
- **WHEN** the entity has `giro`, `comuna`, `resolutionNumber` and `resolutionDate` set and `branchCode` null
- **THEN** the bind SHALL succeed

#### Scenario: Unbound store
- **WHEN** a store has no binding
- **THEN** `getStoreLegalEntity` SHALL answer `legalEntityId: null` and `version: 0`

#### Scenario: Another tenant
- **WHEN** a token of tenant B reads an entity of tenant A
- **THEN** the answer SHALL be 404 `NOT_FOUND`, identical to an unknown id

### Requirement: Every write is audited and no secret is logged
Every state-changing operation SHALL append one `fiscal_audit` entry in the same transaction with actor, operation id, resource id and outcome, hash-chained per tenant. The table SHALL grant no `UPDATE` or `DELETE`.

#### Scenario: Chain
- **WHEN** 50 operations run and the chain is verified from `seq` 1
- **THEN** it SHALL verify, and changing one entry (as migrator, in the test) SHALL make verification report that `seq`

#### Scenario: Refused operation
- **WHEN** an operation is refused for lack of permission
- **THEN** no write audit entry SHALL exist for it

### Requirement: Envelope encryption binds ciphertext to its owner
`EnvelopeCipher` SHALL encrypt with AES-256-GCM using a fresh data key and IV per object, wrap the data key through `KeyWrapService`, and bind tenant, legal entity and purpose as additional authenticated data. Decryption SHALL happen only inside `withPlaintext`.

#### Scenario: Round trip
- **WHEN** a 10,000-byte payload is encrypted and decrypted with the same context
- **THEN** the bytes SHALL be equal and two encryptions of the same payload SHALL differ in IV and ciphertext

#### Scenario: Moved blob
- **WHEN** the blob is decrypted with another tenant id, another entity id or another purpose
- **THEN** each SHALL fail authentication

#### Scenario: Tamper
- **WHEN** one byte of ciphertext, tag or wrapped key is changed
- **THEN** decryption SHALL fail

#### Scenario: No plaintext out
- **WHEN** a test scans the exports of `envelope/` for a function that returns a plaintext buffer
- **THEN** it SHALL find none outside `withPlaintext`
