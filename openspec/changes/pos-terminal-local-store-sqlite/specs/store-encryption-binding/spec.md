# Capability: store-encryption-binding

`openSqliteStore` and the encryption port of E4. Design D6. Gate row PoC-8.

## ADDED Requirements

### Requirement: Key request and policy
`openSqliteStore` SHALL call `StoreEncryption.keyFor('terminal')` only when the driver `supportsKey()`, SHALL pass the key to the driver once, and SHALL call `assertEncryptionPolicy(store.encryptionStatus(), policy)`. A failing policy SHALL close the store and throw `ENCRYPTION_REQUIRED`.

#### Scenario: Node adapter with the production policy
- **WHEN** `openSqliteStore` runs with the Node adapter and `{requireEncryption: true}`
- **THEN** it SHALL throw `ENCRYPTION_REQUIRED` and the store SHALL be closed

#### Scenario: Node adapter with the development policy
- **WHEN** the policy is `{requireEncryption: false}`
- **THEN** the store SHALL open and `encryptionStatus()` SHALL be `{enabled: false, cipher: null, keyId: null, hardwareBacked: false}`

#### Scenario: Capacitor adapter with the fake plugin
- **WHEN** it opens with `createKeyStoreBackedEncryption` over `FakeKeyStore`
- **THEN** `keyFor` SHALL be called once, the fake plugin SHALL receive the key once, the status SHALL be `enabled: true` with the 16-character `keyId`, and the policy SHALL pass

#### Scenario: Key store down
- **WHEN** the key store throws `KEY_STORE_UNAVAILABLE`
- **THEN** `openSqliteStore` SHALL reject with that code and SHALL create no database file

### Requirement: No key at rest, in logs or in errors
The key bytes, their hex text and their base64 text SHALL not appear in any file of the store directory, in any `StoreError` or `DevicePortError` serialisation, or in any log line of the test run.

#### Scenario: File scan
- **WHEN** the store directory of a run with the fake plugin is scanned for the three encodings of the key
- **THEN** none SHALL be found in any file

#### Scenario: Error scan
- **WHEN** a migration fails during an encrypted open
- **THEN** the serialised error SHALL contain none of the three encodings

### Requirement: Status is reported
`LocalStore.encryptionStatus()` SHALL return the driver's status and `LocalStore.schemaInfo()` SHALL return the runner's result.

#### Scenario: Schema info
- **WHEN** a fresh store is opened
- **THEN** `schemaInfo()` SHALL be replica 102, sale 202, till 0, log 401, queue 501, identity 0, fiscal 0 (the numbers of the files of this change; the base after the till lane L8 and the identity lanes L1 and L9 reports till 320 and identity 651 over 16 files, and `tests/store/sqlite-store.test.ts` pins those: the scenario is the property "each area reports the highest applied number")
