# POS terminal local store on SQLite (P02): adapter, migration runner, crash tests, encryption binding

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P02 of `architecture.md`. Roadmap increment 2.2 (local store). Risks R-3, R-9. Gate row PoC-8.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.2 (first acceptance test: a killed write leaves the store consistent and the replica at a valid cursor).
- **Wave**: 1. Lane L2 (with P03).
- **Depends on**: E4 `pos-terminal-store-contract` (ports, in-memory fakes, `runStoreConformance`, `StoreEncryption`, `AREAS`, SQLite stubs, the pre-created wiring file `src/adapter/repositories.ts` of amendment A-10, `LocalStore.wipe` and `UNSYNCED_DATA` of A-9, `ReplicaCursorState.appliedSeq` of A-3, the list order of A-7 and migration folders), E3 `pos-terminal-scaffold` (including `terminal:build` running the `prebuild` of every workspace, amendment A-22).
- **Depended on by**: P04, P06, P09, P10, P24 (each replaces only its own `*.sqlite.ts` stub in place; none edits the adapter wiring), P07, P14.
- **Frozen inputs** (consumed, never edited):
  - `openspec/changes/pos-terminal-store-contract` (E4): the nine repository interfaces and record types, `LocalStore` (with `wipe`), `StoreError` and its 18 codes (including `UNSYNCED_DATA`), `AREAS` and the ranges (replica 1xx, sale 2xx, till 3xx, log 4xx, queue 5xx, identity 6xx, fiscal 7xx), `createNotImplemented`, `src/adapter/repositories.ts` (pre-created, read-only here), `check-store-migrations.mjs`, `StoreEncryption`, `EncryptionStatus`, `assertEncryptionPolicy`, `runStoreConformance` and its mutants, `createInMemoryStore` (the reference behaviour), `canonicalJson`, `Sha256Hex`.
  - `openspec/changes/pos-sync-upload-contract` (E5), by name: the upload queue behaviour at ack level 1 (E4 text) is what the SQLite queue must give.
  - `openspec/changes/pos-device-credential-k2-extension` (E1), by name only: nothing here stores a credential (P04).
  - `vendor/k4/contracts/k4/feed.v1.schema.json` (record shape of the replica).
- **Owned paths** (lane L2, `parallel-plan.md` section 6): `packages/store-sqlite/**` except the till, tender, identity and fiscal aggregates and their migration ranges. In files: `src/{driver,runner,errors}/**`, `src/adapter/**` except `src/adapter/repositories.ts` (created by E4 with 9 import lines, never edited again; read-only for this change), `src/repositories/{replica,sale,event-log,upload-queue}.sqlite.ts` (each replaces the E4 stub in place), `src/migrations/{replica,sale,log,queue}/**`, `tests/**`, `scripts/` files this change adds (not the E4 checker), `package.json` of the workspace. Not owned: `src/repositories/{till,tender,device-credential,operator,fiscal-journal}.sqlite.ts` and `src/migrations/{till,identity,fiscal}/**`.

## Why

Every selling function writes to the local store, and the store is the only place an unsent sale lives (R-9). A killed process must never leave a sale without its sequence, a page without its cursor, or a completed sale without its queue entry. Those rules are already tests in the conformance suite of E4 against a fake; this change makes a real adapter pass the same tests and adds the kill tests that a fake cannot run.

## What Changes

- **`SqlDriver` port** (async, single writer) with a Node adapter over `node:sqlite` (WAL, `synchronous=FULL`, `foreign_keys=ON`), a Capacitor adapter written against a minimal plugin interface, and a fake plugin for contract tests. The encrypted Android run is gated on PoC-8.
- **Migration runner**: reads `NNN-slug.sql` per area from a `MigrationSource`, applies in numeric order, records area, number and SHA-256 in `schema_migrations`, refuses a changed file, one transaction per file.
- **Four repositories** on the adapter: `ReplicaRepository`, `SaleRepository`, `EventLogRepository`, `UploadQueueRepository`, with their migrations (replica 100 to 102, sale 200 to 202, log 400 and 401, queue 500 and 501). The event log is append-only in the database itself (triggers).
- **`createSqliteStore(options)`** built around the E4 wiring file `repositories.ts` (A-10): the four real aggregates of this lane plus the stubs of E4 for the five that other changes replace in place, with `wipe({allowUnsynced})` (A-9), `schemaInfo()` and the encryption status. The journal state `IN_DOUBT` and `markInDoubt` (A-6) are exposed through the shared `Repositories` type; their SQLite implementation is P24's.
- **Conformance run** of `runStoreConformance` limited to the blocks this change implements, and the crash tests: 100 killed-writer runs on the sale path, 50 on the replica page path, 50 on first-open migration.
- **Encryption binding**: `openSqliteStore` asks `StoreEncryption.keyFor('terminal')`, passes the key only to a driver that declares support, and calls `assertEncryptionPolicy`.

Not in this change: till, tender, identity, operator and fiscal journal repositories (P09, P10, P04, P06, P24; the SQL of `FiscalJournalRepository.markInDoubt` is P24's), the conformance scenarios of list order (E4's; this change only passes them), the K4 apply rule (P03), the sale rules (P01), wiring the store into the Angular app (P03 binds `LOCAL_STORE` in its own provider file), SQLCipher on a real device (PoC-8 evidence, pilot).

## Capabilities

### New Capabilities

- `sqlite-driver-and-migrations`: the driver port, the three adapters, the runner and its rules.
- `sqlite-repositories`: the four repositories, their tables, constraints and conformance run.
- `store-crash-safety`: the kill tests and the invariants they check.
- `store-encryption-binding`: key request, policy, no key at rest, status report.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written, inside `packages/store-sqlite`. One new runtime dependency is possible (`better-sqlite3`, only if the spike of task 1.1 shows `node:sqlite` unusable); it is added to the workspace `package.json` and the orchestrator regenerates the lockfile.
- The adapter source for the terminal bundle must be free of Node types: `src/driver/node-sqlite.driver.ts` and `src/migrations/fs-source.ts` are the only Node files and sit outside the browser entry point (`src/browser.ts`).

## Open questions (defaults in `design.md`)

OQ-P02-1 which Node SQLite binding; OQ-P02-2 how migrations reach the browser and Capacitor bundles; OQ-P02-3 the conformance block filter; OQ-P02-4 the number of kill runs.
Resolved by S-1 amendments A-3, A-6, A-7, A-9, A-10 and A-22 and the remaining open items: see `design.md` section "Resolved by S-1 amendments and still open".
