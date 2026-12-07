# Capability: sync-conformance-suite

`packages/sync-core/conformance/` (outside `src/`, never bundled): the in-memory sync server, `runSyncConformance`, the chaos transport, the test-only reference driver and the mutants. It runs the scenarios tagged with a bracketed block in the five other capabilities of this change. P12 (cloud ingest on `sync-store-pg`), P15 (branch relay) and P14 (client, through the reference receiver) call it from one test file each. Fixtures are those of `specs/sync-wire-contract`. Risk R-3 of `architecture.md`.

## ADDED Requirements

### Requirement: In-memory sync server
`createInMemorySyncServer(options)` SHALL return a `SyncServerUnderTest { receiver, hooks, dispose }` implementing the 9 operations of `routes.json` as typed methods that take a `CallerContext` and a request and return `SyncReply<T> { status, headers, body }`, with no HTTP, no clock, no randomness of its own. Options: `role` (`BRANCH` or `CLOUD`), `now` (function), `ids` (function returning UUIDs for alerts), `limits` (defaults of `design.md` D10), `bodyValidator` (default accepts), `alertSink` (default collects), `validateResponses` (boolean, default true in tests). Hooks: `alerts()`, `flushAlerts()`, `setNow(iso)`, `failNextCommit()`, `restart()`, `storedCount(kind)`, `storedWriteCount()`, `claimLedger()`, `drainRelay(cloud)` (role `BRANCH` only), and `reopen` is not needed (the server has `restart()`). State SHALL be per tenant.

#### Scenario: Server implements every operation
- **WHEN** the test compares the method names of the receiver with the operation ids of `routes.json`
- **THEN** they SHALL be the same 9 names

#### Scenario: Server is deterministic
- **WHEN** the same scripted request sequence runs against two fresh servers with the same `now` and `ids`
- **THEN** every reply (status, headers, body) SHALL be deeply equal

#### Scenario: Server reads no clock and no randomness
- **WHEN** the test greps `packages/sync-core/conformance/in-memory-server/` for `Date.now`, `new Date(`, `Math.random` and `crypto.randomUUID`
- **THEN** there SHALL be 0 matches

#### Scenario: Responses are validated against the schemas
- **WHEN** `validateResponses` is true and a response does not match its schema
- **THEN** the server SHALL throw `CONTRACT_VIOLATION` naming the operation, so a bad answer fails the scenario that produced it

#### Scenario: Relay drains in order and records the cloud's answers
- **WHEN** the branch holds 5 accepted items and `drainRelay(cloud)` runs with a cloud that accepts 4 and rejects 1 with `VALIDATION_FAILED`
- **THEN** the branch status of the 4 keys SHALL be `KNOWN` at `CLOUD_ACKNOWLEDGED`, the fifth SHALL be `REJECTED` with `rejectedBy` `CLOUD`, and the cloud SHALL have received the items in their original order

#### Scenario: Relay retries after a cloud outage
- **WHEN** the cloud answers 503 on the first `drainRelay` and 200 on the second
- **THEN** after the first call the 5 keys SHALL stay at `BRANCH_ACKNOWLEDGED` and after the second at `CLOUD_ACKNOWLEDGED`, with the cloud holding each key once

### Requirement: One suite for every receiver
`runSyncConformance(name, factory, options)` SHALL register Jest `describe` blocks `wire`, `matrix`, `ack`, `hwm`, `gaps`, `recall`, `isolation`, `alert`, `durability`, `skew` and `chaos`, and SHALL export `CONFORMANCE_TEST_IDS`, one id per bracketed scenario of this change, in the form `<block>.<kebab-case title>`. `factory` SHALL return `SyncServerUnderTest` and SHALL be called once per test. `options.role` SHALL select the role-specific expectations (`BRANCH` runs `recall`; `CLOUD` expects 404 `NOT_SUPPORTED` for the recall routes and skips `recall`). A receiver that cannot provide a hook SHALL fail with a message naming the hook, not skip.

#### Scenario: In-memory server passes in both roles
- **WHEN** `runSyncConformance('in-memory-cloud', ..., {role: 'CLOUD'})` and `runSyncConformance('in-memory-branch', ..., {role: 'BRANCH'})` run
- **THEN** every registered test SHALL pass with 0 failures and 0 skipped

#### Scenario: Every id registered once
- **WHEN** the harness test collects the registered test names for one role
- **THEN** every id of `CONFORMANCE_TEST_IDS` for that role SHALL appear exactly once and no registered test SHALL lack an id

#### Scenario: Ids match the specifications
- **WHEN** the spec-check script reads the six `specs/*/spec.md` of this change (from the specs workspace path in `SPEC_ROOT`, skipped with a warning when the variable is not set)
- **THEN** the set of kebab-cased bracketed titles SHALL equal `CONFORMANCE_TEST_IDS` with the block prefixes removed

#### Scenario: Deleting a test is caught
- **WHEN** a test removes one registered id from a temporary copy of the suite
- **THEN** the harness test SHALL fail naming the missing id

#### Scenario: Tests do not share state
- **WHEN** the suite runs with the order shuffled (seed 1 and seed 2)
- **THEN** both runs SHALL pass

#### Scenario: Missing hook is a failure
- **WHEN** a factory returns a server without `failNextCommit`
- **THEN** the tests that need it SHALL fail with a message containing `failNextCommit`

#### Scenario: Adapter lanes call it from one file
- **WHEN** the repository is scanned for calls to `runSyncConformance`
- **THEN** the calls in this change SHALL be in `packages/sync-core/conformance/in-memory.conformance.test.ts` only, and the README SHALL state that a receiver `cannot ship` while it fails the suite

### Requirement: Chaos transport and exactly-once over a hostile link
`createChaosTransport(receiver, plan)` SHALL wrap a receiver with scripted faults chosen by a seeded generator (`seed` integer): `DROP_REQUEST` (receiver never sees it), `DROP_RESPONSE` (receiver processes, client sees a network failure), `DUPLICATE_REQUEST` (receiver sees it twice, in a row or later), `REORDER_ITEMS` (items of one batch in another order), and `KILL_AFTER_SEND` (the driver stops after the response and before it marks acknowledgements). The test-only reference driver SHALL use `createInMemoryStore` of `@cc-suit/store-ports` (the real `UploadQueueRepository` names: `enqueue`, `claimBatch`, `markAcknowledged`, `scheduleRetry`, `quarantine`, `releaseInFlight`) and SHALL NOT be exported from the package barrel.

#### Scenario: [chaos] Two hundred offline sales over a clean link
- **WHEN** the driver creates 200 completed sales for `T1` (sequences 1 to 200) and uploads them in batches of 100 to a cloud receiver
- **THEN** the cloud SHALL hold exactly 200 `SALE` items, the mark SHALL be 200, `openGapCount` 0, no alert, and all 200 queue entries SHALL be at level 2

#### Scenario: [chaos] Two hundred sales over a chaotic link
- **WHEN** the driver uploads 200 sales through a chaos transport with a drop-request probability of 20 percent, a drop-response probability of 20 percent, a duplicate probability of 20 percent and reordering of every batch, for each of the seeds 1 to 20, retrying with `releaseInFlight` and `scheduleRetry` until the queue is empty
- **THEN** for every seed the receiver SHALL hold exactly 200 `SALE` items, the mark SHALL be 200, no alert SHALL exist, no entry SHALL be quarantined, and no duplicate SHALL be stored

#### Scenario: [chaos] Kill at every await
- **WHEN** the driver uploads 20 sales, and the run is repeated once for each await point of the driver counted in a dry run, killing the driver at that point and building a new driver over the same `createInMemoryStore` data (`hooks.reopen`) and the same receiver
- **THEN** every run SHALL end with exactly 20 `SALE` items at the receiver, the mark 20, and all entries at level 2 or 1 as the role gives, with no alert

#### Scenario: [chaos] Two hops
- **WHEN** the driver uploads 200 sales to a `BRANCH` receiver, `drainRelay(cloud)` runs between random batches of the upload, and the driver then polls `queryUploadStatus` until every key is `CLOUD_ACKNOWLEDGED`
- **THEN** the branch SHALL hold 200, the cloud SHALL hold 200 with the same canonical bodies, and all 200 queue entries SHALL be at level 2

#### Scenario: [chaos] Restored terminal during a run
- **WHEN** halfway through 40 sales the terminal's store is replaced by a copy taken after sale 25 (a restore), the driver asks the mark with its local counter, recovers the counter and continues with 15 more sales
- **THEN** the alert list SHALL hold one `COUNTER_ROLLBACK`, every new sale SHALL have a sequence above the mark, and the receiver SHALL hold no `UUID_MISMATCH` alert

#### Scenario: [chaos] A restore without the counter rule is caught
- **WHEN** the same restore is run with a driver that skips `recoverCounter`
- **THEN** the receiver SHALL raise `UUID_MISMATCH` alerts for the repeated sequences (this scenario proves that the matrix catches a restored terminal, R-3)

#### Scenario: [chaos] Level one entries are polled, not re-uploaded
- **WHEN** a `BRANCH` receiver acknowledged 10 entries at level 1 and the driver runs 3 more cycles
- **THEN** the receiver's `storedWriteCount()` SHALL not grow, and `queryUploadStatus` SHALL be called instead of `uploadBatch` for those 10 keys

### Requirement: The suite proves it can fail
`packages/sync-core/conformance/mutants/` SHALL hold 8 deliberately broken in-memory servers built by decorating the real one. A self-test SHALL run the suite against each mutant and require every id of the mutant's manifest to fail.

| Mutant | Defect | Ids that must fail |
|---|---|---|
| `ACCEPTS_UUID_MISMATCH` | Row 3 answers `ALREADY_KNOWN` | `matrix.uuid-mismatch-is-rejected`, `matrix.restored-terminal-replays-old-numbers-with-new-uuids`, `chaos.a-restore-without-the-counter-rule-is-caught` |
| `ACCEPTS_REUSED_UUID` | Row 4 stores the second key | `matrix.uuid-reused-with-another-sequence`, `matrix.uuid-reused-with-another-terminal`, `matrix.uuid-reused-across-kinds` |
| `STORES_DUPLICATE_KEY` | Row 2 stores the replay again | `matrix.replayed-key-is-already-known`, `matrix.replayed-batch-of-fifty`, `chaos.two-hundred-sales-over-a-chaotic-link` |
| `ACKS_BEFORE_COMMIT` | Answers before the write and keeps nothing on a commit failure | `ack.not-acknowledged-before-the-commit`, `durability.a-failed-commit-stores-no-part-of-the-batch` |
| `MARK_NOT_UPDATED` | Mark stays 0 | `hwm.mark-follows-accepted-sales`, `hwm.rollback-raises-the-alert` |
| `GAP_NOT_RECORDED` | Row 5 answers `ACCEPTED` and records nothing | `matrix.sequence-jump-is-accepted-with-a-gap`, `gaps.gap-on-a-jump` |
| `IGNORES_TENANT` | State shared across tenants | `isolation.same-key-in-two-tenants`, `isolation.marks-and-status-are-per-tenant` |
| `DROPS_REJECTED_ANSWERS` | Omits the answer of a rejected item | `wire.one-answer-per-item-in-order`, `wire.rejections-do-not-fail-the-request` |

#### Scenario: Each mutant is caught
- **WHEN** the self-test runs the suite against each of the 8 mutants
- **THEN** every id in the third column SHALL be among the failed tests of that mutant

#### Scenario: Mutants are not bundled
- **WHEN** the terminal production build is analysed
- **THEN** no emitted file SHALL contain `ACCEPTS_UUID_MISMATCH`, and no file under `packages/sync-core/src` SHALL import from `conformance/`

#### Scenario: Mutants live outside src
- **WHEN** the test lists files under `packages/sync-core/src`
- **THEN** none SHALL be under a `mutants` folder or contain the in-memory server

### Requirement: Adapter contract for the real receivers
`packages/sync-core/README.md` SHALL state how P12 and P15 call `runSyncConformance` (one test file, the factory, the hooks they must implement, the role option), SHALL list the 11 blocks, and SHALL state that a receiver cannot ship while it fails the suite. The hooks `failNextCommit`, `restart` and `storedCount` SHALL be implementable against PostgreSQL (the README names the SQL-level meaning of each: a failing transaction, a new connection pool over the same database, a count by kind and tenant).

#### Scenario: README states the rule
- **WHEN** the docs test reads `packages/sync-core/README.md`
- **THEN** it SHALL contain `runSyncConformance`, the 11 block names and the words `cannot ship`

#### Scenario: Hooks list matches the server
- **WHEN** the docs test compares the hook names in the README with the keys of `hooks` of the in-memory server
- **THEN** the two sets SHALL be equal

### Requirement: Suite speed and environment
The suite SHALL need no Docker and no network, SHALL run with `--maxWorkers=2`, and the in-memory run (both roles, all blocks, the 20 chaos seeds, the kill sweep) SHALL finish in less than 60 seconds on the reference developer machine of the scaffold.

#### Scenario: No IO
- **WHEN** `npm run test:unit --workspace @cc-suit/sync-core` runs with Docker stopped and the network disabled
- **THEN** it SHALL pass

#### Scenario: Time budget
- **WHEN** the conformance run is timed
- **THEN** the report SHALL record the time and the test SHALL fail above 60 seconds
