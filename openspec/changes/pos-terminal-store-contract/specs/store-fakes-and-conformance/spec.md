# Capability: store-fakes-and-conformance

In-memory fakes, fault injection and the repository conformance suite of `@cc-suit/store-ports`. The behaviour the suite checks is specified in `specs/local-store-ports`; this capability specifies the fakes, the suite harness and its self-test.

## ADDED Requirements

### Requirement: In-memory LocalStore with copy-on-begin transactions
`createInMemoryStore(options?)` SHALL return a `LocalStore` implementing every repository of the port. A transaction SHALL work on a structural clone of the data and swap it in on commit, so rollback discards the clone. Options SHALL include `sha256`, `faults` and `encryption`. Every timestamp is supplied by the caller; the store reads no clock. The default encryption status SHALL be `{enabled: false, cipher: null, keyId: null, hardwareBacked: false}`.

#### Scenario: Isolation between transactions
- **WHEN** transaction 1 creates a draft and has not finished, and transaction 2 is queued
- **THEN** transaction 2 SHALL start after transaction 1 commits and SHALL see its draft

#### Scenario: Clone does not alias
- **WHEN** a body object returned by `sale.get` is mutated by the caller
- **THEN** a second `sale.get` SHALL return the original body (the store returns copies)

#### Scenario: Default encryption status
- **WHEN** `encryptionStatus()` is read on a default fake
- **THEN** it SHALL equal the default above

#### Scenario: Wipe is rolled back by a fault
- **WHEN** `failOnWriteNumber(2)` is set and `wipe({allowUnsynced: true})` runs on a store holding data in 3 repositories
- **THEN** it SHALL reject with `INJECTED_FAULT` and no aggregate SHALL have lost data

#### Scenario: Fake cursor, snapshot and journal members
- **WHEN** the fake is driven through `setCursorState` with `appliedSeq`, `replaceSnapshot` with `roleDefinitions`, and `markInDoubt` on the fiscal journal
- **THEN** each value SHALL come back as a copy (mutating a returned `roleDefinitions` array or `permissions` array SHALL NOT change the stored value)

### Requirement: Fault injection makes partial writes testable
`FaultPlan` SHALL provide `failOnWriteNumber(n, error?)`, which makes the n-th write call (counted across repositories, starting at 1) of the next transaction throw `StoreError('INJECTED_FAULT')` or the given error; `failOnCommit(error?)`, which fails at commit and discards the clone; and `reset()`. A fault SHALL apply to one transaction only.

#### Scenario: Nth write fails
- **WHEN** `failOnWriteNumber(3)` is set and a transaction performs 5 writes
- **THEN** the third SHALL throw `INJECTED_FAULT`, writes 1 and 2 SHALL be rolled back, and the next transaction SHALL run without a fault

#### Scenario: Commit fails
- **WHEN** `failOnCommit()` is set and a transaction performs 2 writes
- **THEN** the transaction SHALL reject with `INJECTED_FAULT` and no write SHALL be visible

#### Scenario: Reset
- **WHEN** `failOnWriteNumber(1)` is set and `reset()` is called before the transaction
- **THEN** the transaction SHALL succeed

#### Scenario: Faults are test-only
- **WHEN** the test inspects the production barrel `@cc-suit/store-ports` exports
- **THEN** `INJECTED_FAULT` SHALL appear only as a member of the error code list, and `createInMemoryStore` SHALL be exported from the `fakes` entry point

### Requirement: One conformance suite for every adapter
`@cc-suit/store-ports/conformance` SHALL export `runStoreConformance(name, factory)`, which registers Jest `describe` blocks `transactions` (including the `wipe` scenarios), the 9 repositories (`replica`, `sale`, `till`, `tender`, `event-log`, `upload-queue`, `device-credential`, `operator`, `fiscal-journal`) and `encryption-status`, and `CONFORMANCE_TEST_IDS`, one stable id per scenario of `specs/local-store-ports`. `factory` SHALL return `StoreUnderTest { store, hooks: { reopen, corruptEventPayload }, dispose }` and SHALL be called once per test so tests do not share state.

#### Scenario: Fake passes the whole suite
- **WHEN** `runStoreConformance('in-memory', createInMemoryUnderTest)` runs
- **THEN** every registered test SHALL pass with 0 failures and 0 skipped

#### Scenario: Every id registered
- **WHEN** the harness test collects the test names registered by one run
- **THEN** every id of `CONFORMANCE_TEST_IDS` SHALL appear exactly once and no registered test SHALL lack an id

#### Scenario: Deleting a test is caught
- **WHEN** a test removes one registered id from a temporary copy of the suite
- **THEN** the harness test SHALL fail naming the missing id

#### Scenario: Tests do not share state
- **WHEN** the suite runs with the test order shuffled (`--randomize` seed 1 and seed 2)
- **THEN** both runs SHALL pass

#### Scenario: Adapter lanes call it from one file
- **WHEN** the repository is scanned for calls to `runStoreConformance`
- **THEN** the only call in this change SHALL be in `packages/store-ports/src/fakes/in-memory.conformance.test.ts`

### Requirement: The suite proves it can fail
`conformance/mutants/` SHALL contain 7 deliberately broken stores built by decorating the in-memory fake: `NON_ATOMIC_TRANSACTION` (no rollback), `SEQUENCE_REUSE_AFTER_CANCEL`, `STALE_RECORD_APPLIED`, `COMPLETED_SALE_UPDATABLE`, `PURGE_DELETES_UNACKNOWLEDGED`, `CHAIN_NOT_VERIFIED` (`verifyChain` always ok), `JOURNAL_OVERWRITES_DIFFERENT_PAYLOAD`. A self-test SHALL run the suite against each mutant and require at least one failing test per mutant, naming the failing ids.

#### Scenario: Each mutant is caught
- **WHEN** the self-test runs the suite against each of the 7 mutants
- **THEN** each run SHALL report at least 1 failed test, and the failed ids of each mutant SHALL include the ids listed in the mutant's manifest (for example `NON_ATOMIC_TRANSACTION` fails `transactions.rollback-leaves-nothing`)

#### Scenario: Mutants are not bundled
- **WHEN** the terminal production build is analysed
- **THEN** no emitted file SHALL contain the string `NON_ATOMIC_TRANSACTION`

#### Scenario: Mutants live outside src
- **WHEN** the test lists the files under `packages/store-ports/src`
- **THEN** none SHALL be under a `mutants` folder

### Requirement: Adapter contract for later lanes
`packages/store-ports/README.md` SHALL state how an adapter owner uses the suite (one test file, the factory, hooks) and SHALL state that a lane cannot ship an adapter that fails it. The SQLite stubs of this change SHALL NOT be run against the suite (they are `NOT_IMPLEMENTED`); the conformance test of the SQLite adapter is added by change P02.

#### Scenario: README states the rule
- **WHEN** the docs test reads `packages/store-ports/README.md`
- **THEN** it SHALL contain the sentence naming `runStoreConformance` and the words `cannot ship an adapter that fails`

#### Scenario: Stubs fail the suite until implemented
- **WHEN** the harness test runs the suite against the SQLite stub factory in a temporary copy
- **THEN** at least 1 test SHALL fail (proves the suite does not pass on a stub), and this run SHALL NOT be part of `npm run verify`
