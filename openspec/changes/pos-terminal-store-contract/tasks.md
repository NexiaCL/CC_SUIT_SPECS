# Tasks: POS terminal store contract (E4)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane 0A, wave 0, after E3 `pos-terminal-scaffold` is merged into the lane branch.
Reports go to `openspec/changes/pos-terminal-store-contract/reports/` of the specs workspace.
Scenario ids: every conformance test gets a stable id `<block>.<kebab-scenario-title>` (for example `transactions.rollback-leaves-nothing`) and is listed in `CONFORMANCE_TEST_IDS`.
No Docker is needed by this change except the final `verify`, which goes through `scripts/with-docker-slot.sh`. Jest runs with `--maxWorkers=2`. Tests that run `git` drop every `GIT_*` variable.
Run `node scripts/check-lane-ownership.mjs 0A --base <wave base>` before the last commit.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane 0A that the factory worktree provides (E3 is already merged there); outside the factory create `feature/pos-terminal-store-contract` from the E3 branch. Do not create a second branch.
- [x] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm it is green before any change
- [x] 0.3 Confirm `vendor/k4/src/feed/canonical.ts` exists (E3 copied it) and `tsconfig.paths.json` has the aliases `@cc-suit/store-ports`, `@cc-suit/device-ports`, `@cc-suit/store-sqlite`
  - Build note (S4): `tsconfig.paths.json` has no alias for `@cc-suit/store-ports/fakes` (E3 shared file); the fakes entry is `packages/store-ports/src/fakes/index.ts`, imported by relative path until an alias is added.

## 1. device-ports base: types, errors, browser profile (no dependencies)

- [x] 1.1 Write failing tests in `packages/device-ports`: `parseIsoTimestamp` accepts only the UTC millisecond form; `DecimalString` and `Uuid` validators; `DevicePortError` has one of the 10 codes and serialises with the code and no body
  - Build note (S4): value types are plain `string` aliases (not branded) to keep call sites free of casts; the validators return the same text. `parseIsoTimestamp` and the other validators throw `InvalidArgumentError` (code `INVALID_ARGUMENT`), a class of device-ports that is not one of the 10 `DevicePortError` codes.
- [x] 1.2 Implement `src/types.ts`, `src/errors.ts`, `src/index.ts`; add `tsconfig.browser.json` (`lib: ["ES2022"]`, `types: []`); make 1.1 pass and `tsc -p tsconfig.browser.json --noEmit` exit 0
  - Build note (S4): jest does not type-check (`isolatedModules`), so the type-level tests (2.1, 4.1) are enforced by `npm run typecheck` (tsc over `src/**`).
- [x] 1.3 Write failing test for `containsCardData` with the 7 inputs of the guard-table scenario and `ref 4111 1111 1111 1111 ok`; implement (strip spaces and hyphens, digit runs of 13 to 19, Luhn); make pass
- [x] 1.4 Add a lint fixture test: `node:fs` import in `packages/device-ports/src` is rejected (rule in `eslint.boundaries.config.mjs` of E3, extend it for the two packages; this is lane 0A)
  - Build note (S4): the rule is the `browserSafeBlock` of `eslint.boundaries.config.mjs` (node built-ins and `node:*`, `window`, `document`, `process`, `Buffer`, vendor, pos-core; device-ports also bans every `@cc-suit/*`); `*.test.ts` files are exempt.

## 2. device-ports: interfaces, fakes, scripted failures

- [x] 2.1 Write the type-level test for the 9 interfaces (the 8 of the first version and `HttpPort`; `KeyStorePort` has `getPublicKey` and `deleteKey`; global `fetch` is assignable to `HttpPort['fetch']`; export list, `dependencies` empty, no card property names in any exported declaration, `const n: number = weight.value` does not compile)
  - Build note (S4): `AbortSignalLike` repeats the members of the DOM `AbortSignal`, with `onabort` typed `any` under one eslint-disable: only then is `fetch` assignable to `HttpPort['fetch']` and a real `AbortSignal` assignable to `HttpRequestInit.signal`.
- [x] 2.2 Write the interfaces of design D8; make 2.1 pass
- [x] 2.3 Write the shared fake helper test (`failNext(code, count)`, `failOnCall(n, code)`) and implement `src/fakes/scripted-failures.ts`
- [x] 2.4 Printer: write failing contract tests (job recorded, bytes copied, scripted paper out, failure on call 3, status), implement `FakePrinter`
- [x] 2.5 Drawer: failing contract tests (count, scripted failure), implement `FakeDrawer`
- [x] 2.6 Scanner: failing contract tests (order and fan-out, unsubscribe, listener error isolated, dropped without listeners), implement `FakeScanner` with `emit(code)`
- [x] 2.7 Scale: failing contract tests (stable, unstable, timeout of 50 ms, decimal string), implement `FakeScale` with `setReading` and injected timer for the timeout (no real sleep beyond 50 ms)
- [x] 2.8 Payment terminal: failing contract tests (approved, declined, card text rejected, 64-character bound), implement `FakePaymentTerminal`
  - Build note (S4): a `referenceText` of 65 characters rejects with `InvalidArgumentError` (`INVALID_ARGUMENT`); a call with nothing scripted rejects with `INJECTED_FAULT`.
- [x] 2.9 Key store: failing contract tests (secret round trip with copies, signing key not exportable, signature verifies with WebCrypto ES256 and fails for altered data, JWK has exactly the 4 members and the signature is 64 bytes P1363, `jwkThumbprint` equals the RFC 7638 text, unknown alias, store down, `getPublicKey` returns the JWK or `null` for a missing alias and for a secret alias, `deleteKey` removes the signing key and is idempotent and leaves secrets alone, `getPublicKey` and `deleteKey` honour `failNext('KEY_STORE_UNAVAILABLE')`), implement `FakeKeyStore` over `globalThis.crypto.subtle` typed through a minimal local interface (no `any`)
- [x] 2.10 Secure random and clock: failing tests (seeded determinism, UUID v4 pattern, length bounds, clock advance by 1,500 ms), implement the two fakes
- [x] 2.11 HttpPort: failing contract tests (global `fetch` assignable, scripted response with case-insensitive header lookup and `json()`, `text()` and `arrayBuffer()` readers, responses served in order with a 503 resolving, scripted failure `failNext('TIMEOUT')` and `failOnCall(2, 'DEVICE_OFFLINE')`, aborted signal rejects and is not recorded, recorded request is a copy, no header value in error text), implement `FakeHttp` (`script`, `requests`) and the local `HttpRequestInit`, `HttpResponse` types
  - Build note (S4): `FakeHttp` rejects an aborted signal with an `Error` named `AbortError`; a failed or aborted call is not recorded; the fourth call with nothing scripted rejects with `DevicePortError` `INJECTED_FAULT`.
- [x] 2.12 Add `kind = 'FAKE'` to every fake and `isFake()` to the fakes entry point (`@cc-suit/device-ports/fakes`)
- [x] 2.13 Extract the 9 contract suites to `conformance/` (`runPrinterContract` ... `runClockContract`, `runHttpContract`); the fake tests now call them; add the 2 mutants (swallowing printer, always-stable scale) outside `src/` and the test that each fails at least 1 test
  - Build note (S4): the suites are exposed as case lists (`printerContractCases` ...) plus `runXContract`, so the mutant self-test runs them without Jest registration (`runContractCases`). The contract factories return the fake (they need its failure script); adapters of P22 extend the subject interfaces.
- [x] 2.14 Create `packages/device-ports/adapters/README.md` (change P22, lane L18, gates Q7 and PoC-4, contract rule) and the test that the folder holds only that file and no native dependency exists
- [x] 2.15 Refactor: remove duplicated scripted-failure code across fakes; run `typecheck`, `lint`, `test:unit` in the package

## 3. store-ports base: types, errors, areas, canonical JSON

- [x] 3.1 Write failing tests: `STORE_ERROR_CODES` has exactly 18 unique `UPPER_SNAKE_CASE` codes (including `UNSYNCED_DATA`); `StoreError.details` accepts strings and numbers up to 128 characters and rejects objects
  - Build note (S4): `StoreError` throws `TypeError` for a detail value that is not a finite number or a string, or longer than 128 characters.
- [x] 3.2 Implement `src/errors.ts` and `src/types.ts` (re-export the value types from `device-ports`); make pass
- [x] 3.3 Write failing test for `AREAS` (7 entries, exact ranges, no overlap); implement `src/areas.ts`
- [x] 3.4 Write failing test: `canonicalJson` equals `vendor/k4` `canonicalJson` for 20 sample objects (this test file is the only importer of the vendor copy); implement `src/canonical.ts`
- [x] 3.5 Write failing test for `Sha256Hex` default (known vector: SHA-256 of `abc` is `ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad`); implement `src/hash.ts` over `globalThis.crypto.subtle` with a local minimal interface
- [x] 3.6 Add `tsconfig.browser.json` for `store-ports` and the lint fixture for `node:*` imports; make `tsc` exit 0

## 4. LocalStore interface, in-memory skeleton and the conformance harness

- [x] 4.1 Write the interfaces of design D2 and D3 (types only: `LocalStore`, `Repositories`, the 9 repository interfaces and their record types, `ReplicaCursorState.appliedSeq`, `RoleDefinition`, `FiscalJournalEntry` with `IN_DOUBT`, and `LocalStore.wipe`); write a compile-only test that an object literal typed as `LocalStore` needs all members
- [x] 4.2 Write failing conformance tests of block `transactions` (rollback leaves nothing, sequence not consumed by rollback, writers are serialised with 50 calls, nested transaction, reads see committed state, closed store, restart keeps data); they call `runStoreConformance` with a factory for `createInMemoryStore`
  - Build note (S4): the nested-transaction guard has no async context in a browser-safe package: a `transaction` call made synchronously from inside `work` (before its first await) rejects with `NESTED_TRANSACTION`; calls from other callers queue. The suite makes the nested call as the first statement of `work`.
- [x] 4.3 Implement `createInMemoryStore` with the transaction engine only (copy-on-begin, FIFO queue, nested guard, close); repositories are added in groups 5 to 13; the blocks of repositories not yet implemented are registered but listed in a temporary skip list that group 14 must empty (the task 14.1 test fails while the list is not empty)
  - Build note (S4): `createInMemoryStore` returns `InMemoryStore` (a `LocalStore` plus `reopen()`); sale and till carry only what the `transactions` block needs, the other methods and repositories are placeholders that reject naming the task that implements them (`src/fakes/placeholder.ts`). `PENDING_BLOCKS` is the skip list; `pending-blocks.test.ts` uses `it.failing` and must become `it` in task 14.1. `READ_METHODS` in `src/fakes/registry.ts` must list every read method of each repository.
- [x] 4.4 Implement `FaultPlan` (`failOnWriteNumber`, `failOnCommit`, `reset`) with failing tests of the four fault scenarios first
  - Build note (S4): `StoreHooks` gains `faults: FaultPlan` (additive to D7): the scenarios of the repository blocks need fault injection through the store under test.
- [x] 4.5 Write the failing harness tests: every id of `CONFORMANCE_TEST_IDS` registered exactly once, a deleted id is caught, shuffled order passes (seeds 1 and 2); implement `CONFORMANCE_TEST_IDS` and the id check
  - Build note (S4): `conformance/ids.ts` is a literal list that each later section extends with the ids of its block; the conformance entry references the Jest and Node declarations by path so the E3 alias check (`types: []`) still compiles.

## 5. ReplicaRepository

- [x] 5.1 Write the failing conformance tests: applied sequence stored and survives restart, applied sequence required (missing, -1, 1.5 rejected), fresh store cursor is `null`, newer applies and equal or older is stale, tombstone blocks resurrection, page plus cursor atomic with a fault at write 250 of 500, barcode lookup, paging (120 records, pages 50, 50, 20), clear, limit bounds 0 and 1001
- [x] 5.2 Implement the in-memory `ReplicaRepository`; make 5.1 pass
  - Build note (S5): `count()` counts every held row, tombstones included; a `STALE` result consumes no write number; `list` looks one row ahead so `next` is `null` on an exact last page. Validation: `appliedSeq`, `rowVersion`, `limit` raise `INVALID_ARGUMENT`.
- [x] 5.3 Write the failing test that a K4 `snapshotPage` fixture (`vendor/k4/contracts/k4/fixtures/snapshot-page.json`) maps to `ReplicaRecord` without loss (the mapping function is a test helper only; the real apply rule is P03)
  - Build note (S5): the fixture carries two `PRICE_ENTRY` versions of one id (row versions 8 and 9); the test applies both in order (both `APPLIED`) and expects the replica to hold version 9.

## 6. SaleRepository

- [x] 6.1 Write the failing conformance tests: 1,000 sequential drafts, terminals independent, cancelled number not reused, duplicate UUID, completing twice, completed sale immutable (4 methods), suspend and resume, counter recovery (40 then 57 then 10), unknown sale, crash between sequence and sale
- [x] 6.2 Implement the in-memory `SaleRepository`; make 6.1 pass
  - Build note (S5): the spec fixes only the completed case; an operation that does not fit the state of a not-completed sale (for example `suspend` of a `CANCELLED` sale, `complete` of a `SUSPENDED` one) throws `INVALID_ARGUMENT` with details `{field: 'status', status}`. `updateDraft` and `suspend` need `DRAFT`, `resume` needs `SUSPENDED`, `cancel` accepts `DRAFT` or `SUSPENDED`, `complete` needs `DRAFT`. One extra scenario id, `sale.update-draft-replaces-the-body`.
- [x] 6.3 Refactor: extract the shared "unique key plus counter" helper only if it is used by two repositories (pattern detection); otherwise leave
  - Build note (S5): not extracted. The only 'unique key plus counter' user is the sale repository; the event log counter is `entries.length + 1` and the queue and journal have no counter. The pattern that did repeat (same key and same canonical body returns the existing row, a different body throws `KEY_REUSED_DIFFERENT_PAYLOAD`) is two lines in each of tender, event log, queue and journal and differs in what is compared; left inline.

## 7. TillRepository and TenderRepository

- [x] 7.1 Write the failing conformance tests for till (one open till per terminal, movements after close, ordered movement list with unreformatted decimals)
- [x] 7.2 Write the failing conformance tests for tender (reference text accepted, card number refused with details free of the text, 16-digit non-Luhn accepted, 65 characters refused, no update or delete member)
- [x] 7.3 Implement both in-memory repositories; make pass
  - Build note (S5): the autocommit repositories of `store.repositories` are now plain objects with exactly the members of the real repository (the E4 section 4 `Proxy` answered to any name, so the 'no update or delete member' scenarios could not be checked). `TenderRepository.record` with a known `tenderId` returns the stored record for equal content and throws `KEY_REUSED_DIFFERENT_PAYLOAD` otherwise (an extra scenario). `CARD_DATA_REJECTED` carries no details at all.

## 8. EventLogRepository

- [x] 8.1 Write the failing conformance tests: sequence and chain over 5 entries (chained true, false, true, true, false), first chained hash computed independently, tamper detection through `hooks.corruptEventPayload(3)`, ordered paging over 250 entries, no mutation members, duplicate event id (same content returns the first, different content throws)
- [x] 8.2 Implement the in-memory `EventLogRepository` with `sha256` from the options; make pass
  - Build note (S5): `append` counts one write; a replay of a known `eventId` compares `type` and canonical `payload` only (as the spec says). `hooks.corruptEventPayload` of the in-memory factory calls `InMemoryStore.corruptEventPayload`, a fake-only member. `readFrom` requires `seq >= 1` and a limit of 1 to 1000.

## 9. UploadQueueRepository

- [x] 9.1 Write the failing conformance tests: purge keeps unacknowledged entries (3, 1, 2, 1 setup), claim skips level-1 entries, branch ack rests the entry, quarantine keeps the level, list filters by level, retry time at level 1, retry returns an in-flight entry to pending (A-26), release keeps the retry time (A-26), retention respected, ack level cannot fall, claim order and retry time, release after crash, list order with exclusive `afterEnqueuedAt` and `entryId` ties, claim uses the list order, list limit, same key same body, same key different body, oldest pending, only `purgeAcknowledged` removes
- [x] 9.2 Implement the in-memory `UploadQueueRepository`; make pass
  - Build note (S5): decisions where the spec is silent. `claimBatch` and `list` limits are 1 to 1000. `markAcknowledged` at the same level is accepted and sets `acknowledgedAt` again. `scheduleRetry` on a `QUARANTINED` entry stores the values and keeps the state; on any `IN_FLIGHT` entry it returns it to `PENDING`. `quarantine` of an already quarantined entry is a no-op; the reason is 1 to 128 characters. `list` with `afterEntryId` but no `afterEnqueuedAt` is `INVALID_ARGUMENT`. An `entryId` already used under another `idempotencyKey` is `INVALID_ARGUMENT`. `inFlight` counts `IN_FLIGHT` at any level; `acknowledged` counts level 2 entries that are not quarantined.

## 10. Identity repositories

- [x] 10.1 Write the failing conformance tests for `DeviceCredentialRepository` (single record, E1 shape: generation at least 1, 43-character `deviceKeyJkt`, no private key or access token member, survives restart, secrets absent from errors)
- [x] 10.2 Write the failing conformance tests for `OperatorRepository` (atomic snapshot replacement with a failing 5th write, revocation list, attempt state, verifier absent from errors, role definitions stored and returned after restart, empty when none, replaced with the snapshot, atomic with a failing 5th write, invalid limit name or value rejected)
- [x] 10.3 Implement both in-memory repositories; make pass
  - Build note (S5): `replaceSnapshot` counts one write per operator, per revoked id, per role definition and one for the meta, so a fault at write 5 interrupts it half way (the scenarios use 12 to 8 operators and 4 operators plus 2 roles). `put` refuses any member outside the 12 of the E1 shape (`d`, `accessToken`, ...). Errors name the field only. Attempt state survives `replaceSnapshot`.

## 11. FiscalJournalRepository

- [x] 11.1 Write the failing conformance tests: create then existing (key order ignored), different payload under the same key, response once, unanswered list, found by sale, request exists before the response after reopen (state `REQUESTED`, `inDoubtAt` and `inDoubtReason` `null`), `markInDoubt` (marked, twice is a no-op, answered throws `RESPONSE_ALREADY_RECORDED`, unknown key throws `ENTRY_NOT_FOUND`, reason bounds 0 and 65, response recorded from `IN_DOUBT`, unanswered list holds both states in `requestedAt` order, survives restart)
  - Spec bug found (S5): the interface said `findBySale(saleId): Promise<FiscalJournalEntry | null>` while the scenario `Found by sale` expects 2 entries. Design table D3 edited first (`findBySale` returns an array, oldest `requestedAt` first), then `FiscalJournalRepository.findBySale` returns `readonly FiscalJournalEntry[]`. Extra scenario id `fiscal-journal.entries-are-copies`.
- [x] 11.2 Implement the in-memory `FiscalJournalRepository` using `canonicalJson` string equality, with `markInDoubt`; make pass
- [x] 11.3 Write the failing conformance tests of `LocalStore.wipe` (block `transactions`): wipe of a synced store empties the 9 repositories and keeps `schemaInfo()`, an entry at level 0 or 1 blocks with `UNSYNCED_DATA`, a quarantined entry blocks, `allowUnsynced: true` wipes anyway, error details hold numbers only, closed store rejects with `STORE_CLOSED`, fake wipe is rolled back by a fault at write 2
- [x] 11.4 Implement `wipe` in the in-memory store; make 11.3 pass
  - Build note (S5): `wipe` runs through the writer queue as one transaction; each of the 9 aggregates counts one write (a fault at write 2 rolls it back). `UNSYNCED_DATA` details are `{blocking, quarantined}`: the entries not at level 2 or quarantined, and the quarantined ones. The sale sequence counters are reset with the sales. The in-memory store has no `reopen` after `close`, as before.

## 12. Mutants and self-test

- [x] 12.1 Write the failing self-test: for each of the 7 mutants the suite reports at least 1 failure and the failed ids contain the ids of the mutant's manifest
- [x] 12.2 Implement the 7 mutants in `conformance/mutants/` as decorators of the fake, each with a manifest of expected failing ids; make 12.1 pass
  - Build note (S5): the mutants decorate the fake through `InMemoryStoreOptions.decorate(repositories, data)`, a seam that sees the data of each transaction (the other 6 mutants need to alter data); `NON_ATOMIC_TRANSACTION` wraps the store instead. `conformance/mutants/index.ts` holds the 7 definitions with their manifests; `createInMemoryUnderTestWith(options)` is the factory.
- [x] 12.3 Write the test that no file under `packages/store-ports/src` is in a `mutants` folder and that the terminal build output (E3 `terminal:build`) has no `NON_ATOMIC_TRANSACTION` string; wire the build part into `check:terminal-build` through a test-only argument (no edit of E3 scripts: add a separate `scripts/check-no-mutants-in-bundle.mjs` owned by this lane)
  - Build note (S5): `scripts/check-no-mutants-in-bundle.mjs [--dir <build output>]` scans every emitted file for the 7 mutant names and fails on a missing folder. NOT wired into the root scripts: E3 pins the root scripts (`tests/scaffold/scripts.test.ts`: 27 fixed names, `tests/docs/verify-chain.test.ts`: 17 verify steps, `tests/terminal/build-script.test.ts`: `check:terminal-build` is one command) and the task forbids editing E3 scripts, so a new script name, a `verify` step or a second command all break E3 tests. Instead `packages/store-ports/src/mutants-outside-src.test.ts` runs the script on the real `apps/terminal/dist/terminal/browser` whenever it exists, and the lane gate session runs `node scripts/check-no-mutants-in-bundle.mjs` once after `terminal:build`. Open for the orchestrator: if a hard `verify` gate is wanted, one import of `findMutantMarkers` in E3's `check-terminal-build.mjs` is the smallest change.
  - Decision (S6, orchestrator): the guard IS wired: `scripts/check-terminal-build.mjs` imports `findMutantMarkers` and runs it, so `check:terminal-build` fails on a mutant name in the bundle. Root script names (27), verify steps (17) and the command string are unchanged. E3 text amended (task 8.10 note); `tests/terminal/check-terminal-build.test.ts` has 2 new cases; the guard test `mutants-outside-src.test.ts` stays.

## 13. Encryption port

- [x] 13.1 Write failing tests for `StoreKey` redaction (`String`, `JSON.stringify`, template literal, `util.inspect`), `keyId` derivation (32 bytes of `0x01`), and `reveal()` copies
- [x] 13.2 Implement `StoreKey` with the bytes in a private field; make pass
- [x] 13.3 Write failing tests for `assertEncryptionPolicy` (4 combinations) and for the status block of the conformance suite; implement
- [x] 13.4 Write failing tests for `createKeyStoreBackedEncryption` (created once, reused after restart, different stores, key store unavailable, wrong stored length, no file and no log); implement
- [x] 13.5 Write the failing scan test (hex, base64, base64url of 32 bytes of `0xAA` over every captured output of the success path and 3 failure paths) and its mutation case (a leaking logger is detected); make pass
  - Build note (S6): `StoreKey` has a private constructor; build it with `await StoreKey.fromBytes(bytes, sha256?)`. Default taken: the hash dependency is `Sha256BytesHex = (bytes: Uint8Array) => Promise<string>` (design D9 wrote `Sha256Hex`, which hashes text; the keyId must be the SHA-256 of the key bytes), optional, default over WebCrypto. A rejected `keyFor` is not cached. The wrong-length error is `INVALID_ARGUMENT` with details `{reason, length}` (a count, never bytes). The `encryption-status` block has 2 cases (types and truthful status; stable across restart).

## 14. Close the conformance suite

- [x] 14.1 Empty the temporary skip list of task 4.3; run `runStoreConformance('in-memory', ...)`: 0 skipped, 0 failed
- [x] 14.2 Write the failing test that the suite run against the SQLite stub factory fails at least 1 test (kept out of `verify`, run by its own npm script `test:stub-fails`)
  - Build note (S6): `packages/store-sqlite/stub-fails/stub-fails.check.ts` with `jest.stub-fails.config.cjs` (outside the unit `testMatch`, so `verify` never runs it); a case that never settles counts as failed after 2 s (`transactions.reads-see-committed-state-only` waits for a write the stub never does). Result: 3 passed (the suite fails, the control on the in-memory fake is green).
- [x] 14.3 Write `packages/store-ports/README.md` (how an adapter owner uses the suite, hooks, the sentence `cannot ship an adapter that fails`) and the docs test
  - Build note (S6): `PENDING_BLOCKS` is empty and the placeholder test became `it`; the README says the stub-fails script is `npm run test:stub-fails --workspace @cc-suit/store-sqlite` (root script names stay 27). `jest.setTimeout(60_000)` added to the mutant self-test (flaky 5 s default under load).

## 15. SQLite stubs and migration ranges

- [x] 15.1 Write failing tests for `createNotImplemented`: every method of the 9 stubs rejects with code `NOT_IMPLEMENTED`
- [x] 15.2 Implement `createNotImplemented` and the 9 `src/repositories/<aggregate>.sqlite.ts` stub files (not the adapters)
- [x] 15.3 Write the failing test for the wiring file (A-10): `packages/store-sqlite/src/adapter/repositories.ts` exists, has exactly 9 import lines, one per stub file, `tsc --noEmit` of the package exits 0, and a method of each wired factory rejects with `NOT_IMPLEMENTED`; then create the file, never to be edited again (P02 builds the adapter around it); record it in the README of `store-sqlite`
  - Build note (S6): `AGGREGATE_FACTORIES` is a plain `as const` object (a type import would be a 10th import line); the contract type `{ [A in AggregateName]: (db: SqliteDatabase) => Repositories[A] }` is checked by assignment in `repositories.test.ts`. `SqliteDatabase` lives in `src/adapter/sqlite-database.ts` (P02 widens it).
- [x] 15.4 Write failing tests for `scripts/check-store-migrations.mjs` (inside range, outside range, duplicate across areas, bad file name, empty folders); implement; add the 7 migration folders with `README.md` (range and owner lane)
  - Build note (S6): the script is `packages/store-sqlite/scripts/check-store-migrations.mjs` (design D5 path; the task text said `scripts/`); its range table is compared with `AREAS` by a test; tests live in `packages/store-sqlite/tests/` (the unit `testMatch` does not cover `scripts/`).
- [x] 15.5 Wire `check:store-migrations` into the workspace `test:unit`
  - Amendment (skeleton review 2026-12-09, D5): migrations are `NNN-lower-kebab.ts` modules exporting `{ id, sql }` (type `Migration`), one manifest `src/migrations/<area>/index.ts` per area (identity: `devices.index.ts` for L1 and `operators.index.ts` for L9), and one central `src/migrations/index.ts` created by 0A and never edited again; a test checks that it imports every manifest and that ids are unique and in range. `check-store-migrations.mjs` accepts `.ts` modules; the range guard and `stub-fails/**` stay 0A-only.
  - Build note (S6): `ownership.json` (lane 0A) gained 2 include globs for the files this section creates in `packages/store-sqlite` (stubs, wiring, migrations folders, scripts, tests, stub-fails); `check-lane-ownership 0A` printed 27 files not owned before, 0 after. The workspace `test:stub-fails` carries `--maxWorkers=2` (E3 `jest-scripts.test.ts`). The E3 `paths.test.ts` fixture now imports every subpath alias of its list instead of a fixed four.

## 16. Terminal wiring

- [x] 16.1 Write failing terminal tests (Vitest): the 10 tokens of `ports.tokens.ts` resolve from the root injector to objects for which `isFake()` is true; a feature provider overrides `PRINTER_PORT` while `ports.providers.ts` stays byte-identical
- [x] 16.2 Implement `ports.tokens.ts` and fill `ports.providers.ts` (E3 left an empty array); make pass
  - Build note (S6): spec bug found, artifacts first: `mergeProviders` put ports last, so a feature could not override a fake (Angular takes the last provider). Order is now ports first, features after; recorded in E3 task 8.5 and `terminal-app-shell` spec. Also added `@cc-suit/store-ports/fakes` alias (root `tsconfig.paths.json`, E3 `paths.test.ts` list) and `paths` in `apps/terminal/tsconfig.json` for the 4 aliases; `isFake`, `kind: 'FAKE'` on the in-memory store and `createFakeStoreEncryption` added to the store fakes entry. The byte-identical check is by identity of the exported array and its entries.
- [x] 16.3 Run `terminal:build` and `check:terminal-build`; confirm the cost and mutant checks still pass
  - Result (S6): `npm run terminal:build` exit 0; `check:terminal-build` prints `ok (policy present, no cost markers, no conformance mutants)`.

## 17. Review and Update Existing Unit Tests (MANDATORY)

- [x] 17.1 Confirm the E3 tests still pass (`workspaces`, `scripts`, `stubs`, `paths`, `ownership`); update the workspace and alias tests only where this change legitimately adds files (new packages: none) (lane gate: reports/lane-0A-gate.md)
- [x] 17.2 Map every scenario id of `specs/*/spec.md` to a test in the report (table: scenario, test file, test name); add the missing ones (lane gate: reports/lane-0A-gate.md)
- [x] 17.3 Mutation spot check by hand: remove the rollback in the fake, change `>` to `>=` in `putIfNewer`, make purge delete level 1; the suite fails each time; restore (lane gate: reports/lane-0A-gate.md)

## 18. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 18.1 Prepare: `npm run db:up` through the slot script; capture the baseline of the 3 application databases (0 user tables, 4 roles). This change creates no table; the check proves it (lane gate: reports/lane-0A-gate.md)
- [x] 18.2 Run targeted tests: `npm run test:unit --workspace @cc-suit/device-ports`, `--workspace @cc-suit/store-ports`, `--workspace @cc-suit/store-sqlite`, `npm run terminal:test`; record passed, failed, skipped (0 skipped expected) (lane gate: reports/lane-0A-gate.md)
- [x] 18.3 Run the broader suite `npm run verify` (Docker steps through the slot script, `--maxWorkers=2`, `--runInBand` for db); record totals and runtime (lane gate: reports/lane-0A-gate.md)
- [x] 18.4 Verify the post-test database state equals the baseline; restore if not (lane gate: reports/lane-0A-gate.md)
- [x] 18.5 `npm run db:destroy`; confirm no container, volume or image of the project remains (lane gate: reports/lane-0A-gate.md)
- [x] 18.6 Create `openspec/changes/pos-terminal-store-contract/reports/YYYY-MM-DD-step-18-unit-test-and-db-verification.md` (template of `docs/openspec-tasks-mandatory-steps.md`) with the counts: conformance tests registered, mutants caught (7 of 7), device mutants caught (2 of 2); the device contract suites run: 9 (lane gate: reports/lane-0A-gate.md)
- [x] 18.7 Mark this step complete only after tests pass and the report exists (lane gate: reports/lane-0A-gate.md)

## 19. Manual Endpoint Testing with curl (N/A with reason, AGENT MUST DOCUMENT)

- [x] 19.1 Record N/A in the report: this change adds no HTTP endpoint, handler or server. The ports are in-process interfaces. The only HTTP surface of the repository (`GET /healthz` of the branch server) is E3's and is not touched; run `curl -i http://127.0.0.1:3303/healthz` once after the build to prove it still answers 200 (start it through `scripts/compose.sh --profile branch`, slot script, stop it afterwards) (lane gate: reports/lane-0A-gate.md)

## 20. E2E Testing with Playwright MCP (N/A with reason, AGENT MUST DOCUMENT)

- [x] 20.1 Record N/A in the report: the terminal has no user workflow yet, and no lane runs Playwright before wave 6 (`parallel-plan.md` section 1). The Vitest injection test of task 16.1 covers the only terminal change. Playwright specs that use these ports are written by P07 and P10 and run in P23. Playwright traces must not hold credentials. (lane gate: reports/lane-0A-gate.md)

## 21. Update Technical Documentation (MANDATORY)

- [x] 21.1 Write `packages/store-ports/README.md` (ports, areas and ranges, suite usage), `packages/device-ports/README.md` (ports, Q7 default, adapters gate), `packages/store-sqlite/README.md` (stub rule, ranges, who owns which area) (lane gate: reports/lane-0A-gate.md)
- [x] 21.2 Add to `CLAUDE.md` of the repository (lane 0A owns it) one paragraph: "Persistence goes through `@cc-suit/store-ports`; an adapter passes `runStoreConformance`; devices go through `@cc-suit/device-ports`", and run the CLAUDE.md test of E3 (lane gate: reports/lane-0A-gate.md)
- [x] 21.3 Update `design.md` of this change if the build found a difference (a method signature, a code), documents first (AGENTS.md section 7) (lane gate: reports/lane-0A-gate.md)
- [x] 21.4 In the report, list the contracts or ports this change needed that no S-1 contract provides: the `KeyStorePort` signing operations and algorithm (aligned with E1 D3, OQ-E4-2 closed) and the device credential field list (aligned with E1, OQ-E4-4 closed). Record the items resolved by S-1 amendments A-3 to A-10 (see the design section "Needed but not in an S-1 contract"). Record that the build order is E3, E4, E5 (OQ-E4-7 closed) (lane gate: reports/lane-0A-gate.md)

## 22. Phase A gate input

- [ ] 22.1 `node scripts/check-lane-ownership.mjs 0A --base <wave base>` exits 0
- [ ] 22.2 E4 conformance green on the in-memory fakes (gate item of `parallel-plan.md` section 3.1); hand over to the reviewer of the skeleton
