# Capability: store-encryption-port

The encryption port of the terminal local store (doc 3 section 8.4: encrypted local database, key in the device key store where one exists; PoC-8). The SQLCipher adapter on Android and the desktop adapter are not built here: the port, its status reporting and the key handling are.

## ADDED Requirements

### Requirement: Encryption is a port with a truthful status
`@cc-suit/store-ports` SHALL export `StoreEncryption { keyFor(storeName) }`, `StoreKey`, `EncryptionStatus { enabled, cipher, keyId, hardwareBacked }` and `LocalStore.encryptionStatus()`. An adapter SHALL report `enabled: true` only when the database file is encrypted with a key obtained through `StoreEncryption`. The in-memory fake and the Node development adapter SHALL report `enabled: false`.

#### Scenario: Status shape
- **WHEN** `encryptionStatus()` is read on the in-memory fake built with `encryption: {enabled: true, cipher: 'test-cipher', keyId: 'abcd1234abcd1234', hardwareBacked: false}`
- **THEN** it SHALL return exactly that object

#### Scenario: Status is stable across restart
- **WHEN** `hooks.reopen()` returns a new store over the same backing data
- **THEN** its `encryptionStatus()` SHALL equal the first store's

#### Scenario: Conformance block
- **WHEN** the `encryption-status` block of the conformance suite runs on the fake
- **THEN** it SHALL assert the four fields are present with the types boolean, string or null, string or null, boolean

### Requirement: Policy helper refuses an unencrypted store when encryption is required
`assertEncryptionPolicy(status, {requireEncryption})` SHALL throw `StoreError('ENCRYPTION_REQUIRED')` when `requireEncryption` is true and `status.enabled` is false, and SHALL return normally in the other three combinations.

#### Scenario: Required and absent
- **WHEN** `assertEncryptionPolicy({enabled: false, cipher: null, keyId: null, hardwareBacked: false}, {requireEncryption: true})` runs
- **THEN** it SHALL throw `ENCRYPTION_REQUIRED`

#### Scenario: Other combinations
- **WHEN** it runs with (`enabled` true, `requireEncryption` true), (`enabled` true, false) and (`enabled` false, false)
- **THEN** it SHALL not throw in any of the three

### Requirement: StoreKey never leaves through a string or a serialisation
`StoreKey` SHALL expose `keyId` and `reveal()` only; `toString()` and `toJSON()` SHALL return `[REDACTED]`; `util.inspect`-style output SHALL NOT show the bytes. `keyId` SHALL be the first 16 hex characters of the SHA-256 of the key bytes.

#### Scenario: Redaction
- **WHEN** the test calls `String(key)`, `JSON.stringify({key})` and `` `${key}` `` for a key of 32 bytes
- **THEN** all three SHALL contain `[REDACTED]` and none SHALL contain the hexadecimal or base64 form of the key

#### Scenario: Key id is derived
- **WHEN** the key bytes are 32 bytes of `0x01`
- **THEN** `keyId` SHALL equal the first 16 hex characters of SHA-256 of those bytes, computed independently in the test

#### Scenario: Reveal returns a copy
- **WHEN** the caller mutates the array returned by `reveal()`
- **THEN** a second `reveal()` SHALL return the original bytes

### Requirement: Key-store-backed encryption creates the key once and never falls back
`createKeyStoreBackedEncryption({keyStore, random, sha256, alias})` SHALL, on the first `keyFor(storeName)`, generate 32 bytes with `random.bytes(32)`, store them with `keyStore.putSecret('<alias>:<storeName>', bytes)` (default alias `pos-store-key`) and return the key; later calls SHALL return the same bytes without generating again. When the key store rejects with `KEY_STORE_UNAVAILABLE` the helper SHALL propagate it and SHALL NOT create a key anywhere else, write a file, or log.

#### Scenario: Created once
- **WHEN** `keyFor('pos.db')` is called twice with the fake key store and a scripted random source
- **THEN** `random.bytes` SHALL have been called once with 32, `putSecret` once with alias `pos-store-key:pos.db`, and both keys SHALL have equal bytes and equal `keyId`

#### Scenario: Existing key is reused after restart
- **WHEN** a new helper instance is created over the same key store and `keyFor('pos.db')` is called
- **THEN** it SHALL return the stored bytes and call `random.bytes` 0 times

#### Scenario: Different stores, different keys
- **WHEN** `keyFor('pos.db')` and `keyFor('journal.db')` are called
- **THEN** the two keys SHALL have different aliases in the key store and different `keyId`

#### Scenario: Key store unavailable
- **WHEN** the key store is scripted `failNext('KEY_STORE_UNAVAILABLE')`
- **THEN** `keyFor` SHALL reject with that code, `random.bytes` SHALL not be called, and no secret SHALL exist in the key store afterwards

#### Scenario: Wrong stored length
- **WHEN** the key store holds 16 bytes under the alias
- **THEN** `keyFor` SHALL reject with `INVALID_ARGUMENT` and SHALL NOT overwrite the stored value

#### Scenario: No file and no log
- **WHEN** the test runs the helper with `process.stdout`, `process.stderr` and the file system watched (Node test only) during 3 `keyFor` calls
- **THEN** it SHALL observe 0 bytes written to either stream and 0 files created in the working directory

### Requirement: A key must not appear in logs, errors or the terminal bundle
No `StoreError`, `DevicePortError` or log line produced by the encryption helper SHALL contain key bytes. The scan test SHALL run the helper with the key bytes `AA`-repeated and search every captured error, log and JSON dump for the hexadecimal, base64 and base64url forms.

#### Scenario: Scan finds nothing
- **WHEN** the scan runs over the outputs of the success path and of the 3 failure paths above
- **THEN** it SHALL find 0 occurrences of the three encodings

#### Scenario: Scan can fail
- **WHEN** the test adds a deliberately leaking logger in a temporary copy
- **THEN** the scan SHALL report the leak, proving it can fail

### Requirement: Terminal bindings use fakes by default and the real adapters replace them later
`apps/terminal/src/app/core/ports.tokens.ts` SHALL export 10 `InjectionToken`s: `LOCAL_STORE`, `PRINTER_PORT`, `DRAWER_PORT`, `SCANNER_PORT`, `SCALE_PORT`, `PAYMENT_TERMINAL_PORT`, `KEY_STORE_PORT`, `SECURE_RANDOM_PORT`, `CLOCK_PORT`, `STORE_ENCRYPTION`. `core/ports.providers.ts` SHALL bind every token to a fake. A feature SHALL replace a binding by providing the same token in its own `features/<name>/<name>.providers.ts`, without editing `ports.providers.ts`.

#### Scenario: Every token is bound
- **WHEN** the terminal test injects each of the 10 tokens from the root injector
- **THEN** each SHALL resolve to a non-null object

#### Scenario: Feature override
- **WHEN** a test adds a provider for `PRINTER_PORT` in a temporary copy of `features/receipt/receipt.providers.ts`
- **THEN** injecting `PRINTER_PORT` SHALL return the feature's object and `ports.providers.ts` SHALL be byte-identical to the original

#### Scenario: Fakes are visible as fakes
- **WHEN** the terminal test passes each of the 10 bound objects to `isFake()` (exported by the fakes entry points of `store-ports` and `device-ports`; it checks the member `kind === 'FAKE'` that every fake carries)
- **THEN** all 10 SHALL return true, so a later adapter binding is detectable by the same check and the Phase 2 acceptance run can assert which bindings are still fakes
