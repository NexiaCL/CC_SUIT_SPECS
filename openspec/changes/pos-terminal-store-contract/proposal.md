# POS terminal store contract (E4): local store ports, fakes, conformance, device ports, encryption port

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change E4 of `architecture.md`. Roadmap increment 2.2 (base). S-1 frozen contract: five lanes build against it.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.2 base (local store contract). It also carries the device ports that increments 2.3 and 2.6 use.
- **Wave**: 0, third change of lane 0A (build order of the plan: E3, E4, E5, decided in the S-1 review).
- **Depends on**: E3 `pos-terminal-scaffold` (workspaces, aliases, `core/ports.providers.ts`, lane guard, slot script).
- **Depended on by**: P01, P02, P03, P04, P06, P07, P09, P10, P14, P24 (and E5, which is built after this change and imports the upload queue types).
- **Frozen inputs** (consumed, not edited):
  - `pos-terminal-scaffold` (E3): the 14 workspaces, `tsconfig.paths.json` aliases `@cc-suit/store-ports`, `@cc-suit/device-ports`, `@cc-suit/store-sqlite`, `core/ports.providers.ts`, `ownership.json`, `scripts/with-docker-slot.sh`.
  - `vendor/k4/src/feed/canonical.ts` (test only: the event-log canonical JSON must equal `canonicalJson` of the K4 copy) and `vendor/k4/contracts/k4/feed.v1.schema.json` (record shape `entityType`, `entityId`, `rowVersion`, `data` of the replica port).
  - S-1 change `pos-mfl-fiscal-port` (E7), by name only: the fiscal journal port uses the error code name `KEY_REUSED_DIFFERENT_PAYLOAD` and an opaque request and response body. No field of the fiscal port is restated or typed here.
  - S-1 change `pos-device-credential-k2-extension` (E1), by name only: the device credential repository stores the opaque credential string and the fields of E1 D2, D4 and D13 (`terminalId`, `storeId`, `tenantId`, `nodeType`, `generation`, `credentialId`, `credentialExpiresAt`, `deviceKeyAlias`, `deviceKeyJkt`, `lanServerPin`, `enrolledAt`); the key store signs with ES256 on P-256 as E1 D3 decides. The claims are E1's.
- **Owned paths** (lane 0A, `parallel-plan.md` section 6): `packages/store-ports/**`, `packages/device-ports/**` (not `adapters/`, which is L18), the SQLite stub files and migration folders under `packages/store-sqlite/{src/repositories,src/migrations}/**` (stubs only; the adapters are P02, P04, P06, P09, P10, P24), and the wiring file `packages/store-sqlite/src/adapter/repositories.ts` (A-10: created here with one import per stub file, 9 lines, never edited again; P02 builds the adapter around it and an aggregate owner replaces only its own `*.sqlite.ts` stub), `apps/terminal/src/app/core/{ports.providers.ts,ports.tokens.ts}`, and the `README.md` files of those packages.

## Why

Five lanes (L1, L2, L8, L9, L15) write repositories and screens against the local store at the same time. If each defines its
own repository shape, the SQLite adapter, the in-memory test double and the screens drift apart, and the 200-sale offline test
(criterion 1), the exactly-once chain (R-3) and the "terminals hold no key" rule (R-5) have no common ground. The contract is one set of
ports, one in-memory fake per port, and one conformance suite that every adapter must pass. Device hardware is not chosen (Q7) and the
desktop shell is not chosen (OQ-14), so every device is a port with a fake and adapters come later behind the same port.

## What Changes

- **Local store ports** in `packages/store-ports`: `LocalStore` with serialised single-writer transactions and 9 repositories: `ReplicaRepository`, `SaleRepository`, `TillRepository`, `TenderRepository`, `EventLogRepository`, `UploadQueueRepository`, `DeviceCredentialRepository`, `OperatorRepository`, `FiscalJournalRepository`; typed error codes; the area registry with the migration number ranges (replica 1xx, sale 2xx, till 3xx, log 4xx, queue 5xx, identity 6xx, fiscal 7xx).
- **In-memory fakes** of every repository and of `LocalStore`, with scripted fault injection.
- **Repository conformance suite** (`@cc-suit/store-ports/conformance`): one suite per repository, run against the in-memory fake in this change and against each adapter when it lands. It proves itself with 7 deliberately broken fakes (mutants) that must fail.
- **SQLite stubs** for the 9 repositories (each throws `NOT_IMPLEMENTED`), the wiring file `src/adapter/repositories.ts` that imports the 9 stubs (A-10), the 7 migration folders with their ranges, and a migration-range checker.
- **Device ports** in `packages/device-ports`: `PrinterPort`, `DrawerPort`, `ScannerPort`, `ScalePort`, `PaymentTerminalPort`, `KeyStorePort`, `SecureRandomPort`, `ClockPort`, `HttpPort`; fakes with scripted failures; a contract suite per port; the card-data guard `containsCardData`. No adapter: they are gated on Q7 (change P22).
- **Encryption port** `StoreEncryption` with status reporting, the policy helper `assertEncryptionPolicy`, and a key-store-backed implementation that never writes the key to a file or a log.
- **Terminal wiring**: 10 injection tokens in `ports.tokens.ts`, bound to fakes in `core/ports.providers.ts` (the placeholder created by E3).

No product behaviour is written: no sale state machine (P01), no SQLite code (P02), no K4 apply rule (P03), no upload protocol (E5).

## Capabilities

### New Capabilities

- `local-store-ports`: `LocalStore`, transactions, the 9 repositories, error codes, area registry, SQLite stubs and migration ranges.
- `store-fakes-and-conformance`: in-memory fakes, fault injection, the conformance suite and its self-test mutants.
- `device-ports`: the 9 device ports, fakes, contract suites, the card-data guard `containsCardData`, the Q7 gate.
- `store-encryption-port`: the encryption port and its policy.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. No dependency is added beyond what E3 installed.
- `store-ports` and `device-ports` compile against a browser-safe TypeScript profile (no Node types), because the terminal bundles them.
- The terminal bundle contains the fakes until P22 replaces them; this is the Phase 2 default of `architecture.md` (Q7 gate).

## S-1 amendments carried (S-3 pass, 2026-12-04; additive, version stays 1.x)

`s1-review.md` section "S-1 amendments": A-3 `ReplicaCursorState.appliedSeq`; A-4 `OperatorSnapshot.roleDefinitions` and `OperatorRepository.getRoleDefinitions`; A-5 `KeyStorePort.getPublicKey` and `deleteKey`; A-6 journal state `IN_DOUBT` with `markInDoubt`; A-7 upload queue `list` and `claimBatch` order; A-8 `HttpPort` (the device ports become 9); A-9 `LocalStore.wipe` and the code `UNSYNCED_DATA` (18 store error codes); A-10 the wiring file `repositories.ts`. Each is in `design.md` "S-1 amendment log" and in the capability specs. Consumers switch from their workarounds as the register lists.

## Open questions and findings (defaults in `design.md`)

OQ-E4-1 store-level sale statuses; OQ-E4-2 signing algorithm of the key store; OQ-E4-3 card-data rule; OQ-E4-4 device credential fields; OQ-E4-5 ack level encoding; OQ-E4-6 operator repository minimal shape; OQ-E4-7 build order (closed: E3, E4, E5). OQ-E4-2 and OQ-E4-4 are closed by alignment with E1.
Contract or port needed that no S-1 contract provides: see `design.md` section "Needed but not in an S-1 contract".
