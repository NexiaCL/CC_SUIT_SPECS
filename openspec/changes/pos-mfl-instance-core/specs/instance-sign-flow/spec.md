# Capability: instance-sign-flow

`packages/mfl-core/src/engine/`. The five operations of `pos-mfl-fiscal-port` D4 with the guarantees of D6. Detail in `design.md` D1, D2, D6. Tax statements: none.

## ADDED Requirements

### Requirement: One transaction makes the document or nothing
A successful `sign` SHALL have written, in one `SigningStore` transaction, the number, the key record, the stored document, the outbox row and the audit entry. Any failure inside the transaction SHALL roll back all of them, and the response SHALL be sent only after commit.

#### Scenario: Success
- **WHEN** a valid receipt is signed with the Chile plug-in or the test plug-in
- **THEN** the answer SHALL be `signed`, and `consult(key)`, `pendingOutbox(10)` and `auditChain(1, 10)` SHALL each show one record

#### Scenario: Failure after the number
- **WHEN** the signer throws after `takeNextNumber`
- **THEN** the counter SHALL be unchanged, no document, key record, outbox row or `document.signed` entry SHALL exist, and the error SHALL be `SIGNATURE_ERROR`

#### Scenario: Failed verification
- **WHEN** `documentSigner.verify` returns `valid: false`
- **THEN** the answer SHALL be `SIGNATURE_ERROR` and nothing SHALL be stored

#### Scenario: Kill points
- **WHEN** the child process (`packages/mfl-core/src/pg/kill-tests/child.ts`) is killed with `SIGKILL` at 100 seeded random times (seeds 1 to 100)
- **THEN** after each restart `count(signed_document) = count(signing_key_record) = count(outbox_row) = count(document.signed audit entries) = last_assigned - first + 1`, no number is missing, and the audit chain verifies

#### Scenario: Fault after each step
- **WHEN** a fault is injected after `takeNextNumber`, `saveSigned`, `enqueueOutbox`, `appendAudit`, before commit, and after commit before the response, in turn, and the same key is then resent
- **THEN** the first five SHALL leave no trace and the resend SHALL create exactly one document, and the sixth SHALL leave one document and the resend SHALL be `replayed` with the same number

### Requirement: Key idempotency
The same signing key with the same payload hash SHALL return `replayed` with the stored document and consume nothing. The same key with another hash SHALL return `KEY_REUSED_DIFFERENT_PAYLOAD` with both hashes and consume nothing. Concurrent requests with one key SHALL produce one number.

#### Scenario: Replay
- **WHEN** one key is signed twice with equal payloads
- **THEN** the second answer SHALL have `result: "replayed"`, equal `document` bytes, equal `number`, and the next new key SHALL get `number + 1`

#### Scenario: Reuse with another payload
- **WHEN** the second payload differs in one line
- **THEN** the answer SHALL be 409 `KEY_REUSED_DIFFERENT_PAYLOAD` and the next new key SHALL get the number after the first

#### Scenario: Concurrency
- **WHEN** 20 concurrent requests with one key run against the PostgreSQL store, and separately 50 concurrent requests with distinct keys
- **THEN** the first set SHALL yield one number and 19 `replayed`, and the second SHALL yield 50 distinct numbers inside the lease

### Requirement: Registry check by capability
With the capability `registry-check` the engine SHALL ask `RegistryClient.lookup` before assigning a number. `known` SHALL answer `KEY_SIGNED_ELSEWHERE` with the instance and number and consume nothing. `unreachable` SHALL sign with `registryCheck: "unchecked"`, except `inDoubt: true` with fail-closed on, which SHALL answer `REGISTRY_UNREACHABLE`. Without the capability the field SHALL be `not_applicable`.

#### Scenario: Four paths
- **WHEN** the registry fake answers known, unknown, unreachable with `inDoubt` false, and unreachable with `inDoubt` true and fail-closed on
- **THEN** the results SHALL be `KEY_SIGNED_ELSEWHERE`, `checked`, `unchecked` and `REGISTRY_UNREACHABLE` and only the middle two SHALL consume a number

#### Scenario: No capability
- **WHEN** the engine has no registry client
- **THEN** the field SHALL be `not_applicable` and `consult` SHALL never return `known_elsewhere`

### Requirement: Read operations
`consult` SHALL answer `signed` or `not_found` (and `known_elsewhere` with the capability) and SHALL write nothing, also with an expired lease. `folioStatus` SHALL report the lease fields of E7 D4.5 and `lowBalance`. `reconcile` SHALL answer the five outcomes of E7 D4.6, SHALL list in `instanceOnly` only documents of the caller's own terminal and only when `complete` is true, and SHALL write nothing. `submissionStatus` SHALL answer from the outbox row.

#### Scenario: Fresh instance
- **WHEN** `folioStatus` is read on a fresh instance with a lease 1 to 10,800
- **THEN** `leaseState` SHALL be `active`, `used` 0, `available` 10,800, `nextNumber` 1

#### Scenario: Another terminal
- **WHEN** a document of terminal B exists in the window and terminal A reconciles with `complete: true`
- **THEN** `instanceOnly` of A SHALL not list it

#### Scenario: Reads do not write
- **WHEN** `consult` and `reconcile` run and the store counts are compared before and after
- **THEN** the counts, the counter and the audit chain length SHALL be unchanged

### Requirement: Port conformance
The engine target `mfl-core-engine` SHALL pass the 59 cases of the capabilities base, lease, clock, limits, scope, revocation, registry-check and outbox-control, with the three http-binding cases and the deterministic case skipped for a stated reason, and none skipped otherwise.

#### Scenario: Suite
- **WHEN** `registerConformance` runs on the target with the PostgreSQL store and the test plug-in
- **THEN** 59 cases SHALL pass and 4 SHALL be reported skipped with reasons

#### Scenario: Chile plug-in swap
- **WHEN** the same suite runs with the Chile plug-in, the seeded test custody and the fake issuer directory (in `services/local-instance/tests/engine-swap/`)
- **THEN** the cases whose assertions do not depend on test-signer bytes SHALL pass, and a signed receipt SHALL pass `documentSigner.verify` with the three checks

### Requirement: No key material in any output
No response, error message, log line or audit entry of the engine SHALL contain a PEM block, `RSASK`, a CAF text, a passphrase, or the receiver name or tax id of a request in an error.

#### Scenario: Log and error scan
- **WHEN** the conformance run and the kill test run with a recording logger
- **THEN** no recorded string SHALL contain the markers, and no error message SHALL contain the receiver text
