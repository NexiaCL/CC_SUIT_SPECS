# Capability: mfl-instance-ports

`packages/mfl-core/src/ports/` of `../CC_SUIT_MFL`: the six instance ports, the extension host, the transport-neutral handler type, in-memory fakes and the `SigningStore` conformance suite. Normative types are in `design.md` D3 and D4. Package `@cc-suit/mfl-core`. The folder is owned by lane 0B and is in `forbiddenForLanes` after wave 0.

## ADDED Requirements

### Requirement: Six ports, no member that returns key material
The package SHALL export the interfaces `SigningStore`, `KeyCustody`, `Clock`, `Signer`, `Submitter` and `RegistryClient`, the types of design D3, an in-memory fake for each, and the conformance runner `runSigningStoreConformance`. No member of any port SHALL return a certificate, a private key, a numbering authorization file or their bytes; `KeyCustody.open` SHALL return the opaque `KeyHandle` only.

#### Scenario: No exporting member
- **WHEN** the test lists the member names of the six port interfaces (from the TypeScript compiler API)
- **THEN** none SHALL match `/export|private|secret|raw|pem|pkcs|bytesOf|material/i`, with the single exception `SignedOutput.bytes` and `StoredDocument.signedBytes`, which carry signed documents and are listed by name in the test

#### Scenario: Handle is opaque
- **WHEN** a test tries to read a property of a `KeyHandle` returned by the fake custody, other than by passing it to `Signer.sign`
- **THEN** compilation SHALL fail (the type has no readable member) and the runtime object SHALL expose no own enumerable property

#### Scenario: Fake custody holds no key
- **WHEN** the fake custody is given a `SealedPackage` whose manifest lists one certificate
- **THEN** `install` SHALL return one `KeyDescription` built from the manifest fingerprint, and a scan of the fake's source and of its heap snapshot serialisation SHALL contain no PEM header

### Requirement: SigningStore transaction semantics
`SigningStore.transaction` SHALL commit when the work resolves and roll back every effect of `SigningTransaction` (counter, key record, document, outbox row, audit entry) when it rejects. `takeNextNumber` SHALL be atomic with the other writes of the same transaction. `saveSigned` SHALL reject with `KeyExistsError` when the signing key already has a record. `installLease` SHALL reject with `LeaseOverlapError` when the new range overlaps an existing range of the same kind and series, or when its first number is not greater than the last number ever assigned in a lease it overlaps. Reads (`consult`, `folio`, `pendingOutbox`, `auditChain`) SHALL see committed data only.

#### Scenario: Commit
- **WHEN** a transaction takes a number, saves a document with its key record, enqueues an outbox row and appends an audit entry, then resolves
- **THEN** `consult(key)` SHALL return the record, `pendingOutbox(10)` SHALL list the row and `auditChain(1, 10)` SHALL list one entry

#### Scenario: Rollback
- **WHEN** the same work rejects after `takeNextNumber`
- **THEN** `folio` SHALL show the counter unchanged, `consult(key)` SHALL be `null`, `pendingOutbox` SHALL be empty and `auditChain` SHALL be empty

### Requirement: Audit chain
Each `appendAudit` SHALL return an entry with `seq` (1 for the first, then without gaps), `previousHash` (64 zeros for the first) and `hash`, where `hash` is the SHA-256 hex of the nine fields of design D3 joined by a line feed in the order given there. The package SHALL export `verifyAuditChain(entries)` returning the `seq` of the first entry whose `previousHash` or `hash` is wrong, or `null`.

#### Scenario: Known vector
- **WHEN** the test appends the entry `{ at: "2030-01-01T00:00:00.000Z", event: "sign", kind: "receipt", number: 1, documentHash: "a"*64, terminalRef: "t-1", result: "ok" }` to an empty chain
- **THEN** `hash` SHALL equal the committed value of `examples/audit-vector.json` (recomputed from the formula by the test, and equal in Node and in a bare `vm` context)

#### Scenario: Tampering is detected
- **WHEN** the test changes the `number` of entry 2 in a chain of 3 entries
- **THEN** `verifyAuditChain` SHALL return 2

### Requirement: Conformance suite of 16 cases
`runSigningStoreConformance(createStore)` SHALL register the cases of the table below as Jest tests named `SS-<n>`. Cases SHALL use only the port, the fault hooks `failAfter(step)` (`takeNextNumber`, `saveSigned`, `enqueueOutbox`, `appendAudit`) and a fake `Clock`. SS-3 and SS-11 SHALL start their transactions in the same tick.

| Id | Case | Expected |
|---|---|---|
| SS-1 | Lease `[1, 100]` installed, first take | number 1, `leaseId` of the lease |
| SS-2 | 100 sequential takes in one lease | numbers 1 to 100, each exactly one above the previous |
| SS-3 | 50 concurrent transactions each taking one number from `[1, 100]` | 50 distinct numbers, all inside `[1, 100]`, `folio.used` 50 |
| SS-4 | Work takes a number, then rejects | `folio` equals the state before; the next take returns the same number |
| SS-5 | `failAfter('saveSigned')`, `failAfter('enqueueOutbox')`, `failAfter('appendAudit')` in turn | after each, no number consumed, `consult` null, `pendingOutbox` empty, `auditChain` empty |
| SS-6 | Lease `[1, 3]`, four takes | numbers 1, 2, 3 then `lease_exhausted`; counter stays at 3; `folio.leaseState` `exhausted` |
| SS-7 | Clock moved past `expiresAt` | take returns `lease_expired` and consumes nothing; `consult` and `folio` still answer |
| SS-8 | No lease installed | take returns `no_lease`; `folio.leaseState` `none`, `lease` null, `available` 0 |
| SS-9 | Leases for `receipt` and `invoice` | counters are independent: one take of each gives each kind's `first` |
| SS-10 | `consult` before and after commit | `null`, then the record and the document |
| SS-11 | Two concurrent transactions save the same `signingKey` | exactly one commits, the other rejects with `KeyExistsError`, one number consumed in total |
| SS-12 | Lease `[1, 100]` with `lastAssigned` 40, install `[30, 200]` of the same kind and series | `LeaseOverlapError`; counter still 40 |
| SS-13 | Install `[50, 150]` over an existing `[1, 100]`, same kind and series | `LeaseOverlapError`; install `[101, 200]` succeeds |
| SS-14 | Three committed signs and one rolled back; `pendingOutbox`, then `markRelayed` of the first two | rows in commit order (3), rolled-back row absent, after `markRelayed` one row remains |
| SS-15 | Four committed audit entries | `seq` 1 to 4, `previousHash` of each equals the `hash` of the one before, first `previousHash` 64 zeros, `verifyAuditChain` null |
| SS-16 | A transaction writes, and before it ends another reader calls `consult` and `folio` | the reader sees none of the uncommitted writes; the transaction sees its own via `findKeyRecord` |

#### Scenario: The in-memory fake passes
- **WHEN** `runSigningStoreConformance` runs against `createInMemorySigningStore`
- **THEN** all 16 cases SHALL pass and the run SHALL take under 5 seconds

#### Scenario: Cases are numbered and complete
- **WHEN** the suite is listed
- **THEN** it SHALL have exactly the ids `SS-1` to `SS-16`, each once

### Requirement: Mutants prove the suite fails
`mutants.ts` SHALL export five broken variants of the in-memory store and the suite SHALL fail at least the named case for each.

| Mutant | Fault | Case that must fail |
|---|---|---|
| `noRollback` | counter is not restored when the work rejects | SS-4 |
| `overrun` | a take after `last` returns `last + 1` | SS-6 |
| `dupKeys` | `saveSigned` accepts an existing key | SS-11 |
| `unlinkedAudit` | `previousHash` is always 64 zeros | SS-15 |
| `racyCounter` | counter read and written with a yield between them and no mutex | SS-3 |

#### Scenario: Each mutant is caught
- **WHEN** the suite runs against each of the five mutants
- **THEN** the named case SHALL fail for each (checked by running Jest programmatically and reading the failed test names), and no mutant SHALL pass all 16 cases

### Requirement: Registry client and submitter never throw for an unreachable peer
`RegistryClient.lookup` SHALL answer `{ status: 'unreachable' }` and `publish` SHALL answer `'unreachable'` when the peer cannot be asked. `Submitter.relay` SHALL return one `RelayAck` per item in order. The fakes SHALL support scripted answers (`unknown`, `known`, `unreachable`; `stored`, `duplicate`, `rejected`). Both ports SHALL expose `settings(): InstanceRegistrySettings | null` (S-1 amendment A-19), the last value of the `settings` member of the relay or publish answer, `null` before the first answer; the fakes SHALL script it.

#### Scenario: Unreachable registry
- **WHEN** the fake registry is scripted `unreachable` and `lookup('k')` is called
- **THEN** the call SHALL resolve with `{ status: 'unreachable' }` and SHALL NOT reject

#### Scenario: Known elsewhere
- **WHEN** the fake registry is scripted with a known key for instance `cloud-1`, kind `cloud`
- **THEN** `lookup` SHALL return `status: 'known'` with `instanceId: 'cloud-1'`, the document kind, series and number

#### Scenario: Relay acknowledgements keep order
- **WHEN** the fake submitter relays 3 items and is scripted `stored`, `duplicate`, `rejected`
- **THEN** it SHALL return 3 acks in that order with the `outboxId` of each item

#### Scenario: Instance registry settings are cached
- **WHEN** the fake submitter is scripted with `settings` `{ failClosedOnInDoubt: true, holdWindowSeconds: 600, version: 3 }` and `relay` is called once
- **THEN** `settings()` SHALL be `null` before the call and the scripted value after it, and the same SHALL hold for the fake registry client after `publish`

#### Scenario: Settings do not change the method results
- **WHEN** the type test compares `Submitter.relay` and `RegistryClient.publish` with their previous signatures
- **THEN** their parameter and result types SHALL be unchanged and `InstanceRegistrySettings` SHALL have exactly 3 properties

### Requirement: Extension host and neutral handler
`ExtensionHost` SHALL offer `capabilities`, `routes.add`, `provide` (only for `RegistryClient` and `Submitter`) and `lifecycle.onStart` and `onStop`. `NeutralRequest`, `NeutralResponse` and `NeutralHandler` SHALL be exported by `http-neutral.ts`. The fake host SHALL record what was registered and SHALL fail a registration of a route that is already registered.

#### Scenario: Registrar adds a route and a capability
- **WHEN** a probe registrar calls `host.routes.add('GET', '/probe', handler)` and `host.capabilities.add('registry-check')` on the fake host
- **THEN** the fake SHALL list one route and the capability

#### Scenario: Duplicate route
- **WHEN** two registrars add `GET /probe`
- **THEN** the second registration SHALL throw an error naming the route

#### Scenario: Port provided once
- **WHEN** two registrars call `provide('RegistryClient', impl)`
- **THEN** the second call SHALL throw an error naming `RegistryClient`

### Requirement: Parity with the fiscal port is pending until E7
The parity test of design D3.1 SHALL exist, skipped with the reason `fiscal-port types not yet released (E7)` and the marker `UNSKIP-IN: pos-mfl-fiscal-port`. A scaffold test SHALL fail if a skipped test has no such marker. After E7 releases `@cc-suit/fiscal-port`, the test SHALL be un-skipped and pass.

#### Scenario: Skipped with a marker
- **WHEN** the scaffold test scans test files for `it.skip`, `describe.skip` and `test.skip`
- **THEN** every hit SHALL carry an `UNSKIP-IN:` marker naming a change

#### Scenario: Types agree after E7
- **WHEN** the parity test is un-skipped at the Phase A gate
- **THEN** `LeaseGrant`, `DocumentKind` and `Environment` of `@cc-suit/mfl-core` SHALL be mutually assignable with the `Lease`, `DocumentKind` and `Environment` types of `@cc-suit/fiscal-port` (compile-time check)
