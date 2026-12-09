# Design: POS terminal store contract (E4)

Target repo `../CC_SUIT_POS` (agent `cc-pos-agent`). Sources: `architecture.md` (D-1 `store-ports`, `device-ports`; D-3 rule 4; "Gates and defaults" rows Q7, PoC-4, PoC-8; R-3, R-5, R-9, R-10),
`parallel-plan.md` section 3.1 (rows "Local store", "Repository conformance suite", "Device ports"), section 3.3 row 3, section 6 (lanes L1, L2, L8, L9, L15),
`docs/pos-platform/02-technical-architecture.md` sections 6.1 to 6.3, 6.7, 6.8, 8.4, 8.5, and the K4 schema `../CC_SUIT_MAESTRA/contracts/k4/feed.v1.schema.json`
(record shape; BARCODE data has `normalizedCode`, `scopeStoreId`, `status`).

## Context

`docs/pos-platform/02-technical-architecture.md` 6.2 fixes six logical stores (replica, sales, journal, till, event log, upload queue) behind one port, with SQLite as the recommended adapter and an encrypted
embedded store as the fallback (PoC-8). Section 6.3 fixes the sale key `(terminal id, sequence, UUID)`, an acceptance table, and the counter recovery rule. Section 8.4 fixes the encrypted terminal database with a key in the device key store.
`architecture.md` Q7 fixes the hardware default (ESC/POS thermal printer, keyboard-wedge scanner, drawer through the printer, a scale port, card payment as a tender with reference text only) behind fakes. This change turns those rules into types and tests.

## Goals / Non-Goals

**Goals**
- Ports small enough to implement twice (in-memory and SQLite) and strong enough that the conformance suite catches a wrong adapter.
- Every rule of 6.3 and 6.7 that is a storage rule is a conformance test: atomic sequence plus sale, completed sale immutable, append-only logs, entries deleted only after acknowledgement.
- Device ports that the checkout and tender lanes use with fakes today and real adapters later, with no spec rewrite (Q7 gate).

**Non-Goals**
- The sale state machine, totals, permission evaluation (P01, `pos-core`), the K4 apply rule beyond the per-record version rule (P03), the upload protocol and ack names (E5), the fiscal port fields (E7), credential claims (E1), operator verifier hashing and lockout policy (P06).
- A SQLite adapter, SQLCipher, a desktop shell adapter, real peripherals.

## Decisions

### D1. Package boundaries and browser-safe profile

`packages/store-ports` depends only on `@cc-suit/device-ports` (types and `containsCardData`). `packages/device-ports` depends on nothing. Neither imports `@cc-suit/pos-core`, `vendor/**` (outside tests), `node:*`,
`window` or `document`. Both compile with `tsconfig.browser.json` (`lib: ["ES2022"]`, `types: []`) for `src/`, because the terminal bundles them. `conformance/` folders may use Jest and Node.
Hashing needs SHA-256 (event chain): `src/hash.ts` declares `type Sha256Hex = (text: string) => Promise<string>` and a default built on `globalThis.crypto.subtle` typed through a local minimal interface (no `any`), so the browser, Capacitor and Node 22 all work with no import.

Shared value types (`src/types.ts`): `IsoTimestamp` (`YYYY-MM-DDTHH:mm:ss.sssZ`, UTC, milliseconds, validated by `parseIsoTimestamp`), `DecimalString` (`^-?\d+(\.\d+)?$`, no exponent, no thousands separator; money and quantities are decimal strings, as the vendored library),
`Uuid` (lowercase v4), `JsonValue`. `canonicalJson(value)` (sorted keys, no whitespace, `undefined` skipped) is a pure function of this package; a test asserts it returns the same text as `canonicalJson` of `vendor/k4/src/feed/canonical.ts` for 20 sample objects (the test is the only place that imports the vendor copy).

### D2. `LocalStore` and transactions

```ts
interface LocalStore {
  readonly repositories: Repositories;                       // each call outside a transaction is its own committed operation
  transaction<T>(work: (tx: Repositories) => Promise<T>): Promise<T>;
  encryptionStatus(): EncryptionStatus;
  schemaInfo(): Promise<Readonly<Record<AreaName, number>>>; // highest applied migration number per area, 0 when none
  wipe(options: { allowUnsynced: boolean }): Promise<void>;  // A-9: deletes every aggregate, leaves the schema
  close(): Promise<void>;
}
interface Repositories { replica; sale; till; tender; eventLog; uploadQueue; deviceCredential; operator; fiscalJournal }
```
Rules: one writer. `transaction` calls are serialised first-in first-out. A rejection of `work` rolls back every write of the transaction and rethrows the same error object. `transaction` called inside `work` rejects with `NESTED_TRANSACTION`.
Reads outside a transaction during a running transaction see the last committed state. After `close`, every call rejects with `STORE_CLOSED`. `wipe` (A-9) deletes every aggregate and leaves the schema; with `allowUnsynced` false it throws `UNSYNCED_DATA` when the upload queue holds any entry that is not at `ackLevel` 2 or any quarantined entry, and deletes nothing. The key store aliases are removed by the caller (P04) through `deleteKey` and `deleteSecret`; `wipe` never touches the key store. Cross-aggregate atomicity is the reason the port exists: the sequence and the sale record (L2 of `architecture.md`), the page and the cursor (K4 apply rule), the journal request and the event-log record.

### D3. The nine repositories

All methods are asynchronous. A method that violates a rule throws `StoreError` with a `code` of D4. Bodies are opaque `JsonValue` owned by the lane that writes them; the store keeps the indexed fields only.

| Repository | Area | Methods |
|---|---|---|
| `ReplicaRepository` | replica 100-199 | `getCursorState()` (`null` on a fresh store), `setCursorState(state)` (requires `appliedSeq`), `putIfNewer(record)` returns `APPLIED` or `STALE`, `get(entityType, entityId)`, `list(entityType, {afterId?, limit, includeRetired?})`, `findBarcodes(normalizedCode)`, `count(entityType?)`, `clear()` |
| `SaleRepository` | sale 200-299 | `createDraft(input)`, `get(saleId)`, `findByKey(terminalId, sequence)`, `updateDraft(saleId, patch)`, `suspend(saleId, at)`, `resume(saleId, at)`, `complete(saleId, input)`, `cancel(saleId, at)`, `listByStatus(status, {afterSequence?, limit})`, `getSequenceState(terminalId)`, `raiseSequenceFloor(terminalId, highWaterMark)` |
| `TillRepository` | till 300-399 | `openTill(input)`, `getOpenTill(terminalId)`, `getTill(tillId)`, `appendMovement(tillId, movement)`, `listMovements(tillId)`, `closeTill(tillId, input)` |
| `TenderRepository` | till 300-399 | `record(tender)`, `listBySale(saleId)` |
| `EventLogRepository` | log 400-499 | `append(event)`, `readFrom(seq, limit)`, `lastSeq()`, `verifyChain()` (no update and no delete member exists) |
| `UploadQueueRepository` | queue 500-599 | `enqueue(entry)`, `claimBatch({now, limit})`, `markAcknowledged(entryId, level, at)`, `scheduleRetry(entryId, {attempts, nextRetryAt})`, `quarantine(entryId, reason, at)`, `releaseInFlight()`, `purgeAcknowledged({olderThan})`, `list(state, {afterEnqueuedAt?, limit, ackLevel?})` (order `enqueuedAt` ascending, ties `entryId` ascending, `afterEnqueuedAt` exclusive; `claimBatch` uses the same order), `counts()` returns `{pending, inFlight, awaitingCloud, quarantined, acknowledged}`, `oldestPendingAt()` |
| `DeviceCredentialRepository` | identity 600-699 | `get()`, `put(record)`, `clear()` |
| `OperatorRepository` | identity 600-699 | `replaceSnapshot(snapshot)`, `getSnapshotMeta()`, `getOperator(operatorId)`, `listOperators()`, `getRoleDefinitions()`, `isRevoked(operatorId)`, `getAttemptState(operatorId)`, `recordFailedAttempt(operatorId, {at, lockedUntil})`, `clearAttempts(operatorId)` |
| `FiscalJournalRepository` | fiscal 700-799 | `appendRequest(input)`, `markInDoubt(idempotencyKey, {at, reason})`, `recordResponse(idempotencyKey, input)`, `get(idempotencyKey)`, `findBySale(saleId)` (every entry of the sale, an array, oldest `requestedAt` first: the spec scenario "Found by sale" expects 2), `listUnanswered()` (`REQUESTED` and `IN_DOUBT`, oldest `requestedAt` first) |

Key shapes (fields beyond these belong to the lane that writes the body):

- `ReplicaRecord { entityType: string; entityId: string; rowVersion: number (integer >= 1); data: JsonValue (object); retired: boolean }`. `putIfNewer` applies a record only when no row is held or `rowVersion` is strictly above the held one; an equal or lower version returns `STALE` and changes nothing (the K4 mock client's rule: idempotent re-apply). A K4 `RETIRE` entry is `retired: true` with the new `rowVersion`, kept as a tombstone so an older UPSERT cannot resurrect it.
  `ReplicaCursorState { cursor: string; schemaVersion: string; mode: 'SNAPSHOT' | 'DELTA'; appliedAt: IsoTimestamp; appliedSeq: number (integer >= 0, the greatest K4 feed sequence applied; A-3); snapshot: null | { label: number; nextPageToken: string | null } }`. `setCursorState` requires `appliedSeq`. A fresh store has `getCursorState() === null` and a reader that needs a number uses 0. `findBarcodes` returns the non-retired `BARCODE` records whose `data.normalizedCode` equals the argument (all scopes: scope resolution is domain logic).
- `SaleRecord { saleId: Uuid; terminalId: string; sequence: number; status: 'DRAFT' | 'SUSPENDED' | 'COMPLETED' | 'CANCELLED'; createdAt; updatedAt; completedAt: IsoTimestamp | null; body: JsonValue }`.
  `createDraft({saleId, terminalId, createdAt, body})` allocates `sequence = last + 1` for that terminal (first is 1) inside the same transaction that inserts the row. Allocation never goes back and a cancelled draft keeps its number. `complete` on `COMPLETED` throws `SALE_ALREADY_COMPLETED`; every other write to a `COMPLETED` or `CANCELLED` sale throws `SALE_IMMUTABLE`.
  `raiseSequenceFloor(terminalId, highWaterMark)` sets `lastSequence = max(lastSequence, highWaterMark)` and returns it (the recovery rule of 6.3: the next sequence is above the server mark). The event-log record of the recovery is written by the caller in the same transaction.
- `TillSession { tillId: Uuid; terminalId; operatorId: string; openedAt; floatAmount: DecimalString; status: 'OPEN' | 'CLOSED'; closedAt: IsoTimestamp | null; closeBody: JsonValue | null }`, `TillMovement { movementId: Uuid; kind: string (^[A-Z][A-Z0-9_]{1,31}$); amount: DecimalString; at; body: JsonValue }` (append-only). A second `openTill` for a terminal with an open till throws `TILL_ALREADY_OPEN` (single writer: this terminal).
- `TenderRecord { tenderId: Uuid; saleId: Uuid; method: string (^[A-Z][A-Z0-9_]{1,31}$); amount: DecimalString; currency: string (^[A-Z]{3}$); referenceText: string | null (max 64 characters); recordedAt }`, append-only, and `referenceText` passes `containsCardData` (D8: it must return false).
- `EventLogEntry { seq: number; eventId: Uuid; type: string; at; payload: JsonValue; chained: boolean; hash: string | null }`. For `chained: true`, `hash = sha256Hex(prevChainHash + "\n" + canonicalJson({seq, eventId, type, at, payload}))` where `prevChainHash` is the hash of the previous chained entry or 64 zero characters for the first.
  `verifyChain()` returns `{ ok: true, checked: number }` or `{ ok: false, brokenAtSeq: number }`. `eventId` is unique: appending a known `eventId` with the same type and payload returns the existing entry, with a different type or payload throws `KEY_REUSED_DIFFERENT_PAYLOAD`.
- `UploadEntry { entryId: Uuid; kind: string; idempotencyKey: string; body: JsonValue; state: 'PENDING' | 'IN_FLIGHT' | 'QUARANTINED'; ackLevel: 0 | 1 | 2; attempts: number; nextRetryAt: IsoTimestamp | null; enqueuedAt; acknowledgedAt: IsoTimestamp | null; quarantineReason: string | null }`.
  `ackLevel` is 0 not acknowledged, 1 branch-acknowledged, 2 cloud-acknowledged (`architecture.md` D-5). The names given to the levels on the wire are E5's (OQ-E4-5). The level only rises (`ACK_LEVEL_DECREASE`). **Behaviour at level 1 (S-1 review, finding 1 of E5):** `claimBatch` returns only `PENDING` entries at level 0; `markAcknowledged` returns an `IN_FLIGHT` entry to `PENDING` (a level-1 entry rests there until the cloud confirms level 2, polled by the status query using `scheduleRetry` and `list(..., {ackLevel: 1})`); `quarantine` works at any level and keeps the level; a quarantined entry is never purged; `oldestPendingAt()` looks at level 0 only. `enqueue` with a known `idempotencyKey` and the same canonical body returns the existing entry; with a different body it throws `KEY_REUSED_DIFFERENT_PAYLOAD`.
  `purgeAcknowledged({olderThan})` deletes only entries with `ackLevel` 2 whose `acknowledgedAt` is before `olderThan` (the retention period is added by the caller) and returns the count. Nothing else deletes an entry. `releaseInFlight()` returns every `IN_FLIGHT` entry to `PENDING` (call at start after a crash), keeps `attempts` and `nextRetryAt`, and returns the count. `scheduleRetry` on an `IN_FLIGHT` entry at level 0 returns it to `PENDING` with the new `attempts` and `nextRetryAt` (S-1 amendment A-26).
- `DeviceCredentialRecord { terminalId: string; storeId: string; tenantId: string; nodeType: 'terminal'; generation: number (integer >= 1); credential: string (opaque, `<tenant_id>.<43 chars>`); credentialId: string | null; credentialExpiresAt: IsoTimestamp | null; deviceKeyAlias: string; deviceKeyJkt: string (43 chars, RFC 7638, equals `cnf.jkt`); lanServerPin: string | null (43 chars, `pin-sha256` of the branch server certificate, E1 D13); enrolledAt }`. `credentialId` and `credentialExpiresAt` are the E1 issue response fields `credential_id` and `expires_at` when the enrolment answer carries them, else `null`. The access token is not stored (E1 D5, memory only). One row at most. The device private key is not here: it lives behind `KeyStorePort`.
- `OperatorSnapshot { meta: { snapshotVersion: number; issuedAt; expiresAt; receivedAt }; operators: OperatorRecord[]; revokedOperatorIds: string[]; roleDefinitions: RoleDefinition[] }`, `RoleDefinition { roleId: string; permissions: string[]; limits: Record<string, string> }` (limit names `^[a-z][a-zA-Z0-9]{1,31}$`, values `DecimalString`; A-4; `replaceSnapshot` stores the definitions in the same transaction and `getRoleDefinitions()` returns them, empty when none), `OperatorRecord { operatorId: string; displayName: string; roles: string[]; verifier: string; supervisorVerifier: string | null; active: boolean }`. `replaceSnapshot` swaps all rows in one transaction step. `verifier` is an opaque encoded salted memory-hard hash string (doc 3 8.4); the algorithm and the lockout numbers belong to P06.
  `AttemptState { failures: number; lockedUntil: IsoTimestamp | null; lastFailureAt: IsoTimestamp | null }`; the store counts and keeps, the caller decides the policy.
- `FiscalJournalEntry { idempotencyKey: string; saleId: Uuid; requestBody: JsonValue; requestedAt; response: JsonValue | null; respondedAt: IsoTimestamp | null; state: 'REQUESTED' | 'IN_DOUBT' | 'ANSWERED'; inDoubtAt: IsoTimestamp | null; inDoubtReason: string | null (code, 1 to 64 characters) }`, append-only and written before sending and before printing (6.2). `markInDoubt(idempotencyKey, {at, reason})` moves `REQUESTED` to `IN_DOUBT`, the same call again is a no-op, an `ANSWERED` entry throws `RESPONSE_ALREADY_RECORDED`, an unknown key throws `ENTRY_NOT_FOUND` (A-6). `appendRequest` with a known key and the same canonical body returns `{entry, outcome: 'EXISTING'}`, with a different body throws `KEY_REUSED_DIFFERENT_PAYLOAD` (the name used by the fiscal port, `parallel-plan.md` 3.3 row 1);
  `recordResponse` once, from `REQUESTED` or from `IN_DOUBT`; the same response again is a no-op, a different one throws `RESPONSE_ALREADY_RECORDED`.

Why these nine and not more: they are the six logical stores of 6.2 (the journal is `FiscalJournalRepository`, the till store holds till and tender) plus the identity and operator state of increment 2.1. Receipts are rendered from the sale, tender and fiscal journal rows (P10) and need no store of their own.

### D4. Error codes

`StoreError extends Error { code: StoreErrorCode; details?: Readonly<Record<string, string | number>> }`. Details never carry bodies, credentials or verifiers (a test scans error JSON). Codes (18):
`STORE_CLOSED`, `NESTED_TRANSACTION`, `INVALID_ARGUMENT`, `SALE_EXISTS`, `SALE_NOT_FOUND`, `SALE_IMMUTABLE`, `SALE_ALREADY_COMPLETED`, `TILL_ALREADY_OPEN`, `TILL_NOT_FOUND`, `TILL_CLOSED`,
`ENTRY_NOT_FOUND`, `ACK_LEVEL_DECREASE`, `KEY_REUSED_DIFFERENT_PAYLOAD`, `RESPONSE_ALREADY_RECORDED`, `CARD_DATA_REJECTED`, `ENCRYPTION_REQUIRED`, `UNSYNCED_DATA` (A-9, `wipe` refused), `INJECTED_FAULT` (thrown only by fakes under a fault plan).

### D5. Area registry and SQLite stubs

`packages/store-ports/src/areas.ts` exports `AREAS` (7 entries): `replica 100-199`, `sale 200-299`, `till 300-399` (till and tender), `log 400-499`, `queue 500-599`, `identity 600-699` (device credential and operator), `fiscal 700-799`.
`packages/store-sqlite/src/migrations/<area>/README.md` states the range and the owner lane (`replica`, `sale`, `log`, `queue`: L2; `till`: L8; `identity`: L1 and L9; `fiscal`: L15). `packages/store-sqlite/src/repositories/<aggregate>.sqlite.ts` exists for the 9 aggregates
(`replica`, `sale`, `till`, `tender`, `event-log`, `upload-queue`, `device-credential`, `operator`, `fiscal-journal`) and exports a factory built with `createNotImplemented<R>('<aggregate>')`, a `Proxy` whose every method rejects with `NOT_IMPLEMENTED` (a code of the store-sqlite package, not of the port).
A-10: E4 also creates `packages/store-sqlite/src/adapter/repositories.ts` with one import per aggregate stub file (9 import lines), wired to the 9 stubs, and it is never edited again. It exports `AGGREGATE_FACTORIES: { [A in AggregateName]: (db: SqliteDatabase) => Repositories[A] }` (the `Repositories` keys of D2) built from the factory each stub file exports under the name `create<Aggregate>Repository`; P02's adapter calls the nine factories inside one transaction scope. P02 builds the SQLite adapter around it and never edits it; an aggregate owner (P04, P06, P09, P10, P24) replaces only its own `*.sqlite.ts` stub. This removes the one-line cross-lane edits of those lanes. Ownership: the file is created by lane 0A in this change; from wave 1 it is inside the L2 glob `packages/store-sqlite/**` by the E3 ownership table and L2 treats it as read-only.
D5 amendment (skeleton review 2026-12-09): migrations are TypeScript modules, not `.sql` files read at runtime (the Angular bundle cannot list a folder). A migration is a module `NNN-lower-kebab.ts` exporting `{ id, sql }` (type `Migration`, `src/migrations/migration.ts`) inside its area folder and number range. Each area folder has ONE manifest `src/migrations/<area>/index.ts` exporting `migrations: readonly Migration[]` (empty at first), created by 0A and owned afterwards only by the lane of the area; `identity` has two manifests, `identity/devices.index.ts` (L1, 600 to 649) and `identity/operators.index.ts` (L9, 650 to 699). The single file `src/migrations/index.ts` imports the manifests and exports the ordered list; 0A creates it and it is never edited again; the migration runner of P02 consumes only that file. A unit test checks that it imports every manifest and that ids are unique and inside the range of the area.
`packages/store-sqlite/scripts/check-store-migrations.mjs` (npm script `check:store-migrations` in that workspace, run by root `verify` through the workspace test) fails on a file `NNN-slug.sql` whose number is outside its area range, on a duplicate number across areas, and on a name that is not `NNN-lower-kebab.sql`. Numbers need not be gapless (ranges are reserved per owner).

### D6. In-memory fakes and fault injection

`createInMemoryStore(options?)` in `src/fakes/` implements `LocalStore`. Transactions copy-on-begin: the writer works on a structural clone and swaps it in on commit, so rollback is dropping the clone. Options: `sha256`, `faults`, `encryption` (the `EncryptionStatus` it reports, default `{enabled: false}`).
`FaultPlan`: `failOnWriteNumber(n, error?)` throws `INJECTED_FAULT` at the n-th write call of the next transaction (writes are counted across repositories), `failOnCommit(error?)`, and `reset()`. The faults make "killed in the middle" testable in process; the real kill test is P02's.
`reopen()` on the test hooks returns a new `LocalStore` over the same backing data, standing in for a restart.

### D7. Conformance suite

The subpath entry points are `packages/store-ports/conformance/index.ts` (`@cc-suit/store-ports/conformance`), `packages/device-ports/conformance/index.ts` (`@cc-suit/device-ports/conformance`) and `packages/device-ports/src/fakes/index.ts` (`@cc-suit/device-ports/fakes`), outside the browser profile for the conformance ones and aliased by E3 (S-1 review). `@cc-suit/store-ports/conformance` exports `runStoreConformance(name: string, factory: () => Promise<StoreUnderTest>)`, which registers Jest `describe` blocks: `transactions`, then one block per repository (9), then `encryption-status`.
`StoreUnderTest { store: LocalStore; hooks: { reopen(): Promise<LocalStore>; corruptEventPayload(seq: number): Promise<void> }; dispose(): Promise<void> }`.
An adapter owner calls it from one test file. The suite exports `CONFORMANCE_TEST_IDS`, an array of stable ids (the new amendment scenarios included: `wipe` in block `transactions`, `appliedSeq` in `replica`, `role definitions` in `operator`, `in doubt` in `fiscal-journal`, list order in `upload-queue`) with one id per scenario of `specs/store-fakes-and-conformance` and `specs/local-store-ports`; a task test asserts that every id was registered by `runStoreConformance`, so deleting a test fails a test.
Self-test: `conformance/mutants/` holds 7 deliberately broken stores built by decorating the in-memory fake, each of which must fail at least one conformance test: `NON_ATOMIC_TRANSACTION` (no rollback), `SEQUENCE_REUSE_AFTER_CANCEL`, `STALE_RECORD_APPLIED`, `COMPLETED_SALE_UPDATABLE`, `PURGE_DELETES_UNACKNOWLEDGED`, `CHAIN_NOT_VERIFIED`, `JOURNAL_OVERWRITES_DIFFERENT_PAYLOAD`. The mutants live outside `src/` so they are never bundled.

### D8. Device ports

All in `packages/device-ports/src/`; errors are `DevicePortError { code: DeviceErrorCode }`, codes (10): `DEVICE_OFFLINE`, `PAPER_OUT`, `COVER_OPEN`, `TIMEOUT`, `NOT_SUPPORTED`, `SCALE_TIMEOUT`, `KEY_STORE_UNAVAILABLE`, `KEY_NOT_FOUND`, `CARD_DATA_REJECTED`, `INJECTED_FAULT` (the new `HttpPort` adds no code: its fake rejects with an existing code such as `TIMEOUT` or `DEVICE_OFFLINE`).

```ts
interface PrinterPort  { print(job: { jobId: string; bytes: Uint8Array }): Promise<void>; status(): Promise<{ online: boolean; paperOut: boolean; coverOpen: boolean }> }
interface DrawerPort   { open(): Promise<void> }
interface ScannerPort  { onScan(listener: (scan: ScanEvent) => void): () => void }           // ScanEvent { code: string; scannedAt: IsoTimestamp; source: 'KEYBOARD_WEDGE' | 'SERIAL' | 'FAKE' }
interface ScalePort    { readWeight(options?: { timeoutMs?: number }): Promise<WeightReading> } // { value: DecimalString; unit: 'kg'; stable: boolean; readAt: IsoTimestamp }
interface PaymentTerminalPort { confirmExternalPayment(request: { saleId: Uuid; amount: DecimalString; currency: string }): Promise<ExternalPaymentResult> }
interface KeyStorePort { isHardwareBacked(): boolean; getSecret(alias): Promise<Uint8Array | null>; putSecret(alias, bytes): Promise<void>; deleteSecret(alias): Promise<void>;
                         createSigningKey(alias, algorithm: 'ES256'): Promise<{ publicKeyJwk: DeviceKeyJwk }>; sign(alias, data: Uint8Array): Promise<Uint8Array>;
                         getPublicKey(alias): Promise<DeviceKeyJwk | null>;   // A-5: null when no signing key under the alias
                         deleteKey(alias): Promise<void> }                    // A-5: removes a signing key (public and private part), idempotent; deleteSecret stays for secrets
// DeviceKeyJwk = { kty: 'EC'; crv: 'P-256'; x: string; y: string } (each of x, y: 43 base64url characters), exactly the key shape of E1 D3.
// sign returns the IEEE P1363 form (64 bytes, r then s), the form E1 D3 and D13 require for the proof; never DER.
// jwkThumbprint(jwk: DeviceKeyJwk, sha256: (bytes: Uint8Array) => Promise<Uint8Array>): Promise<string> is exported by device-ports (RFC 7638, E1 D3).
interface SecureRandomPort { bytes(length: number): Uint8Array; uuid(): Uuid }
interface ClockPort    { nowIso(): IsoTimestamp; monotonicMs(): number }
interface HttpPort     { fetch(url: string, init?: HttpRequestInit): Promise<HttpResponse> }   // A-8: structural subset of fetch
// HttpRequestInit { method?: string; headers?: Record<string, string>; body?: string | Uint8Array; signal?: AbortSignalLike }  (declared locally: lib ES2022, types [] has no DOM types)
// HttpResponse { status: number; headers: { get(name: string): string | null }; text(): Promise<string>; json(): Promise<unknown>; arrayBuffer(): Promise<ArrayBuffer> }
```
`HttpPort` is one request and one answer: no retry, no cache, no endpoint knowledge. A transport failure rejects, a 4xx or 5xx status resolves. The global `fetch` is assignable to `HttpPort['fetch']`, and the `FetchLike` types of P03 and P04 (and the import of P06) become aliases of `HttpPort['fetch']`.
Q7 default behind them (`architecture.md`): the printer takes a ready ESC/POS byte stream (`PrinterPort` does not know receipts), the drawer is a separate port (the real adapter may pulse it through the printer), the scanner is a keyboard wedge (listener), the scale returns a weight and price-embedded barcodes need no scale,
card payment on an external terminal is a confirmation with reference text only: `ExternalPaymentResult = { approved: true; referenceText: string | null } | { approved: false; reason: 'DECLINED' | 'CANCELLED' }`, no card field exists in any type.
`containsCardData(text): boolean` (exported from `device-ports`) removes spaces and hyphens, finds digit runs of 13 to 19 digits, and returns true when a run passes the Luhn check. The `PaymentTerminalPort` fake throws `DevicePortError('CARD_DATA_REJECTED')` for a `referenceText` it flags, and `TenderRepository.record` throws `StoreError('CARD_DATA_REJECTED')`. The rule is conservative on one side only: a PAN-like run that fails Luhn is accepted. Q12 says no card data is stored; the rule is a guard, not a certification (OQ-E4-3).
Fakes (`src/fakes/`): each records its calls (`printer.jobs`, `drawer.openCount`, `scanner.emit(code)`, `scale.setReading(...)`, `paymentTerminal.script(result)`, `http.requests` with `http.script(response)`) and takes scripted failures: `failNext(code, count = 1)` and `failOnCall(callNumber, code)`.
Contract suites (`conformance/`): `runPrinterContract`, `runDrawerContract`, `runScannerContract`, `runScaleContract`, `runPaymentTerminalContract`, `runKeyStoreContract`, `runSecureRandomContract`, `runClockContract`, `runHttpContract` (9). Every future adapter (P22 and others) must pass its suite; 2 mutants (a printer that swallows a scripted failure, a scale that reports an unstable reading as stable) prove the suites can fail.
`packages/device-ports/adapters/` is created with a `README.md` only, naming change P22 (lane L18) and the Q7 gate, and a test asserts the folder contains nothing else.

### D9. Encryption port

```ts
interface StoreEncryption { keyFor(storeName: string): Promise<StoreKey> }
class StoreKey { readonly keyId: string; reveal(): Uint8Array; toJSON(): string; toString(): string }   // toJSON and toString return '[REDACTED]'
interface EncryptionStatus { enabled: boolean; cipher: string | null; keyId: string | null; hardwareBacked: boolean }
function assertEncryptionPolicy(status: EncryptionStatus, policy: { requireEncryption: boolean }): void   // throws ENCRYPTION_REQUIRED
function createKeyStoreBackedEncryption(deps: { keyStore: KeyStorePort; random: SecureRandomPort; sha256: Sha256Hex; alias?: string }): StoreEncryption
```
`createKeyStoreBackedEncryption`: first `keyFor` generates 32 random bytes with `random.bytes(32)`, stores them with `keyStore.putSecret('<alias>:<storeName>', bytes)` (default alias `pos-store-key`), and returns a `StoreKey` whose `keyId` is the first 16 hex characters of the SHA-256 of the key. Later calls return the same bytes. A `KEY_STORE_UNAVAILABLE` from the key store propagates unchanged: the helper never creates a key anywhere else, never writes a file, never logs.
The adapters decide how the key is used (SQLCipher key pragma on Android, PoC-8). The dev and test Node SQLite adapter reports `{enabled: false}`, and the terminal open path (P02) calls `assertEncryptionPolicy` with `requireEncryption` true for production builds on Android.

### D10. Terminal wiring

`apps/terminal/src/app/core/ports.tokens.ts` exports 10 `InjectionToken`s: `LOCAL_STORE`, `PRINTER_PORT`, `DRAWER_PORT`, `SCANNER_PORT`, `SCALE_PORT`, `PAYMENT_TERMINAL_PORT`, `KEY_STORE_PORT`, `SECURE_RANDOM_PORT`, `CLOCK_PORT`, `STORE_ENCRYPTION`.
`core/ports.providers.ts` (the empty array of E3) now returns providers that bind each token to a fake. A feature lane replaces a binding by providing the same token later in `features/<name>/<name>.providers.ts` (Angular uses the last provider), so no lane edits the file. Every fake carries `readonly kind = 'FAKE'` and the fakes entry points export `isFake(x)`, so the acceptance run can list which bindings are still fakes. The Phase 2 default builds ship the fakes (Q7 gate).

### D11. Risks of this change

| Risk | Effect | Mitigation |
|---|---|---|
| A port too narrow for a lane | The lane edits the port (forbidden) or waits | Bodies are opaque JSON; lanes request an addition by a spec update of this change; the lane check forbids `packages/store-ports/**` outside lane 0A |
| Adapter passes the suite but loses data on a kill | R-9, R-3 | The suite checks atomicity by fault injection; P02 adds the killed-process test with the same repository calls |
| Fake behaves unlike SQLite | Tests green, adapter wrong | One conformance suite, no fake-only test of a repository rule |
| Card-like text in a reference | Q12 breach | `containsCardData` on tender and payment terminal paths, with scenarios |
| Key bytes in a log or JSON | R-5, 8.4 | `StoreKey` redaction, error details without bodies, a scan test |

### Needed but not in an S-1 contract

1. The signing-key operations of `KeyStorePort` (`createSigningKey`, `sign`, algorithm `ES256`) serve the proof of possession of the device credential. E1 decided ES256 on P-256 (E1 D3, OQ-E1-3), so this change aligns with it: `DeviceKeyJwk`, a 64-byte P1363 signature and `jwkThumbprint` (RFC 7638) are part of the port. The same key signs the exchange proof (E1 D3) and the LAN proof (E1 D13). P04 and the LAN client are the consumers. OQ-E4-2 is closed.
2. The device credential field list (D3) is aligned with E1 D2, D4 and D13 (S-1 review): see `DeviceCredentialRecord` in D3. OQ-E4-4 is closed.
3. Resolved by S-1 amendment A-3: the numeric feed sequence applied (`ReplicaCursorState.appliedSeq`); P03 no longer keeps `REPLICA_META:applied-seq`.
4. Resolved by S-1 amendment A-4: the role definitions (`OperatorSnapshot.roleDefinitions`, `OperatorRepository.getRoleDefinitions`); P06 no longer keeps `REPLICA_POLICY:roles`.
5. Resolved by S-1 amendment A-5: the public key read and key delete of `KeyStorePort`; P04 no longer keeps the `<alias>:public-jwk` secret or the orphan key rule.
6. Resolved by S-1 amendment A-6: the in-doubt journal state (`IN_DOUBT`, `markInDoubt`); P24 no longer derives the state from age.
7. Resolved by S-1 amendment A-7: the upload queue `list` order.
8. Resolved by S-1 amendment A-8: the HTTP port (`HttpPort`); `FetchLike` of P03 and P04 become aliases.
9. Resolved by S-1 amendment A-9: the store wipe (`LocalStore.wipe`, `UNSYNCED_DATA`) for re-enrolment into another tenant.
10. Resolved by S-1 amendment A-10: the wiring file `repositories.ts` pre-created by E4.

No other port or contract is needed.

### S-1 amendment log (S-3 pass, 2026-12-04; additive, contract version stays 1.x)

| Amendment | Where in this change |
|---|---|
| A-3 `ReplicaCursorState.appliedSeq` | D3 shapes and table, `local-store-ports` (ReplicaRepository requirement and 3 scenarios) |
| A-4 `roleDefinitions`, `getRoleDefinitions` | D3 shapes and table, `local-store-ports` (identity requirement and 5 scenarios) |
| A-5 `getPublicKey`, `deleteKey` | D8, `device-ports` (KeyStorePort requirement and 5 scenarios) |
| A-6 `IN_DOUBT`, `markInDoubt` | D3 shapes and table, `local-store-ports` (journal requirement and 8 scenarios) |
| A-7 queue order | D3 table and shape, `local-store-ports` (queue requirement and 3 scenarios) |
| A-8 `HttpPort` | D8 (9 ports, 9 contract suites), `device-ports` (HttpPort requirement and 10 scenarios) |
| A-9 `wipe`, `UNSYNCED_DATA` | D2, D4 (18 codes), `local-store-ports` (wipe requirement and 6 scenarios) |
| A-10 `src/adapter/repositories.ts` | D5, `local-store-ports` (stubs requirement and 2 scenarios), proposal owned paths |

### Finding for the orchestrator (OQ-E4-7)

The plan had the build order of lane 0A as E3, E5, E4, but E5 needs the upload-queue port names and types of E4 (plan section 2, S-1 part 2). **Decided by the S-1 review: build order E3, E4, E5**, and `parallel-plan.md` sections 4 and 5 now say so. E5 depends on E4 and E3.

## Open questions

| Id | Question | Default taken | If the answer differs |
|---|---|---|---|
| OQ-E4-1 | Store-level sale statuses (`DRAFT`, `SUSPENDED`, `COMPLETED`, `CANCELLED`) versus the state machine of P01 | Four statuses; P01 maps its richer states onto them in `body` | A spec update of E4 adds a status; adapters change one enum |
| OQ-E4-2 | Signing algorithm of the device key | `ES256` P-256, closed by E1 D3 | None |
| OQ-E4-3 | Card-data guard strictness | Luhn-valid 13 to 19 digit runs rejected | Rule changes in one function |
| OQ-E4-4 | Device credential fields | Aligned with E1 (D3 above), closed | None |
| OQ-E4-5 | Names of ack levels on the wire | Integers 0, 1, 2 in the store; E5 names them | Mapping in `sync-core` |
| OQ-E4-6 | Operator repository shape (P06 not specified yet) | Minimal D3 shape, verifier opaque | P06 asks for additions by spec update |
| OQ-E4-7 | Build order | E3, E4, E5 (decided by S-1 review, closed) | None |

## Lane gate findings (lane 0A, 2026-12-09)

Report: `factory/jobs/027-phase2-pos-and-signing/reports/lane-0A-gate.md`.

- Conformance on the in-memory fake: 104 tests per run (`in-memory.conformance.test.ts`), 7 of 7 store mutants caught, 2 of 2 device mutants caught, 9 device contract suites, `@cc-suit/store-ports` 236 tests and `@cc-suit/device-ports` 113 tests green inside `verify`. Hand mutations (rollback removed, `putIfNewer` `<=` to `<`, purge of level 1) each failed the suite and were restored.
- `packages/device-ports/README.md` was still the E3 stub text and was rewritten at the gate (ports, Q7 default, suites, adapters gate). `CLAUDE.md` got the persistence paragraph (task 21.2).
- No spec text changed. The store-encryption scenario "Redaction" is covered by `packages/store-ports/src/encryption.test.ts`; the scenario map found it by hand.
