# POS replica client (P03): K4 apply rule, hash check, cursors, reset, 426, version-age indicator, stale policy

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P03 of `architecture.md`. Roadmap increment 2.2 (replica apply, version-age indicator). Acceptance criterion 10, risk R-4 (K4 skew), prerequisite of criterion 11 (price propagation, measured in P23).

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.2.
- **Wave**: 1. Lane L2 (after P02 in the lane).
- **Depends on**: E4 (ports, in-memory store, `ReplicaRepository`, `ReplicaCursorState.appliedSeq` of A-3, the type `HttpPort` of A-8), vendor K4 (`vendor/k4`), E3. P04 only by name: its `DeviceAuth.authorizer` and `createLanFetch` satisfy the `authorize` hook through the assembly of P07 (A-2), with no import between the two packages. Uses P02 only for the one binding of `LOCAL_STORE` in `replica-status.providers.ts` (same lane, merged earlier in the lane).
- **Depended on by**: P07 (reads `canSell`, assembles the client), P14, P15 (the branch server relay uses the same client logic), P18 (hint and poll interval call `syncOnce`).
- **Frozen inputs** (consumed, never edited):
  - `vendor/k4/contracts/k4/feed.v1.schema.json`, `vendor/k4/contracts/k4/fixtures/*.json`, `vendor/k4/contracts/k4/consumer/*.expect.json`, `vendor/k4/tests/support/mock-terminal-client.ts` (the executable apply rule, used as an oracle in a differential test), `vendor/k4/src/feed/canonical.ts` (`contentHashOf`).
  - `openspec/changes/pos-terminal-store-contract` (E4): `ReplicaRepository` (`getCursorState`, `setCursorState`, `putIfNewer`, `get`, `count`, `clear`), `LocalStore.transaction`, `ReplicaRecord`, `ReplicaCursorState` with `appliedSeq` (A-3), `HttpPort` (type of `FetchLike`, A-8), `canonicalJson`, `Sha256Hex`, `ClockPort`, `STATUS_SLOT` (E3), `LOCAL_STORE` token (E4).
  - `openspec/changes/pos-device-credential-k2-extension` (E1) by name: the device access token is the bearer of K4 requests (MAESTRA accepts it, E1 D11); the `authorize` hook of the transport is satisfied by `DeviceAuth.authorizer` and `createLanFetch` of P04 (amendment A-2); this change builds no LAN proof.
  - `openspec/changes/pos-sync-upload-contract` (E5): not used (this is the downstream path).
- **Owned paths** (lane L2, `parallel-plan.md` section 6): `packages/replica-client/**`, `apps/terminal/src/app/features/replica-status/**`, and the i18n key `replica` of the two catalogues (the key assumed by E3 design for lane L2).

## Why

Terminals sell from the replica, so the replica must be applied exactly as K4 says: per page in one local transaction, only when the row version is higher, after the page hash is verified, with the cursor moving in the same transaction. Two more things are needed by the cashier: whether the data is old, and whether the terminal is too old to be served ("update required"). The master already ships a mock client that is the executable rule; this change makes the real client equal to it and adds what the mock leaves out (resume of a snapshot after a kill, status and policy).

## What Changes

- **`@cc-suit/replica-client`**: `createReplicaClient({store, transport, sha256, clock, storeId, policy, onApplied})` with `syncOnce()` (snapshot, delta, reset on `CURSOR_TOO_OLD` and `CURSOR_AHEAD`, hash retry bound 3, 426 handling, store binding check), `checkHead()`, coalesced `requestSync()`, `report()` for the K9 heartbeat fields, and `createHttpFeedTransport` (`fetch: FetchLike` = `HttpPort['fetch']`, authorize hook injected and satisfied by P04, timeout, size cap).
- **Applied sequence** is `ReplicaCursorState.appliedSeq` (E4, amendment A-3), written by `setCursorState` in the same transaction as the page; it is the `masterVersion` that P01 stamps on sale lines. No reserved record exists.
- **Freshness**: `evaluateFreshness` (`FRESH`, `WARN`, `BLOCK`, `NEVER_SYNCED`) from the time of the last confirmed poll and a policy (`warnAfterSeconds`, `blockAfterSeconds`); versions behind from the head.
- **Terminal feature `replica-status`**: `ReplicaStatusService` (signals: freshness, `canSell`, `updateRequired`, applied sequence, behind), a status bar slot component, the `replica.*` strings, and the providers file that binds `LOCAL_STORE` to the SQLite store on a native platform and keeps the in-memory fake in the browser.
- **Differential test** against the vendored `MockTerminalClient`, a kill test at every write of a 500-record page, a resume test for a three-page snapshot.

Not in this change: the hint and the poll interval (P18), heartbeat sending (P18), the branch server relay (P15), assembling the client in the app (P07), the stale-block message on the checkout screen (P07), price propagation timing (P23).

## Capabilities

### New Capabilities

- `replica-apply-rule`: the pull, apply, reset, hash and version rules, the transport, the stored sequence.
- `replica-freshness-policy`: age, versions behind, levels and `canSell`.
- `replica-status-and-wiring`: the status service, slot component, strings and the store binding.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. `packages/replica-client` is pure TypeScript with no `node:*` import and no timer of its own; transport and clock are injected, so the branch server (P15) reuses it unchanged.
- The vendored K4 files are read in tests only.

## Open questions and findings (defaults in `design.md`)

OQ-P03-1 (resolved by A-3); OQ-P03-2 default policy numbers; OQ-P03-3 a reset does not empty the replica; OQ-P03-4 who assembles the client in the app; OQ-P03-5 response size cap.
Resolved by S-1 amendments A-2, A-3, A-8 and A-20 and the remaining open items: see `design.md` section "Resolved by S-1 amendments and still open".
