# POS terminal enrolment and identity (P04): PIN screen, device key, credential store, tokens, start without PIN, device lease

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P04 of `architecture.md`. Roadmap increment 2.1 (enrolment by PIN, device identity). Acceptance criteria 9 (isolation) and 12 (enrolment by PIN), risk R-6 (device credential lifetime), OQ-20.

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.1.
- **Wave**: 1. Lane L1 (with P01).
- **Depends on**: E1 `pos-device-credential-k2-extension` (contract fixtures, read from `vendor/k2/` after the orchestrator copy at the end of wave 0, amendments A-11 and A-20), E4 `pos-terminal-store-contract` (`DeviceCredentialRepository`, `KeyStorePort` with `getPublicKey` and `deleteKey` (A-5), `HttpPort` whose `fetch` type `FetchLike` aliases (A-8), `LocalStore.wipe` and `UNSYNCED_DATA` (A-9), `jwkThumbprint`, and the pre-created `src/adapter/repositories.ts` (A-10)), E3 (`vendor/k2/`, the `''` to `enrolment` redirect of A-22). This change replaces its own stub `device-credential.sqlite.ts` in place and edits no adapter wiring.
- **Depended on by**: P03 (through P07's assembly, the `authorize` hook), P06 (`FetchLike`, `createLanFetch`, `recoverLanAuth`), P07 (token for K4 and the start route), P14, P18, P24 and P25 (all consume `DeviceAuth`, `lanHeaders`, `createLanFetch`, `registerLanKey` and `recoverLanAuth`; none builds its own LAN proof, amendment A-2).
- **Frozen inputs** (consumed, never edited):
  - `openspec/changes/pos-device-credential-k2-extension` (E1): D2 (credential record), D3 (ES256 P-256 device key, JWK form, RFC 7638 thumbprint, proof of possession `k2-device-pop+jwt` with `aud` `cc-suit-device-token`), D5 (token claims, 600 s default), D6 (`POST /device/v1/tokens`, order of checks, error codes `DEVICE_CREDENTIAL_INVALID`, `DEVICE_PROOF_STALE`, `DEVICE_CREDENTIAL_REVOKED`, `DEVICE_CREDENTIAL_EXPIRED`, `TENANT_SUSPENDED`, `TENANT_NOT_ACTIVE`), D7 (revocation bound), D13 (LAN proof `k2-device-lan-pop+jwt`, `aud` `cc-suit-device-lan`, server certificate pin), D13 item 6 (amendment A-1: the LAN key source, body member `devicePublicKey`, code `DEVICE_KEY_MISMATCH`), D10 (amendment A-11: the enrolment answer also carries `generation`, `credential_id` and `expires_at`), and the fixtures under `vendor/k2/contracts/k2/examples/` (`device-token-request.json`, `device-lan-proof.json`; amendment A-20).
  - `openspec/changes/pos-terminal-store-contract` (E4): `DeviceCredentialRepository` (`get`, `put`, `clear`), `DeviceCredentialRecord`, `KeyStorePort` (`createSigningKey`, `sign` as 64-byte P1363, `getPublicKey`, `deleteKey`, `isHardwareBacked`), `HttpPort['fetch']` (the alias `FetchLike`), `LocalStore.wipe`, `jwkThumbprint`, `ClockPort`, `SecureRandomPort`, `Sha256Hex`, `ReplicaRepository.getCursorState` (read only, for the lease), the injection tokens.
  - `../CC_SUIT_TENANT_ADMIN` `POST /device/v1/enrolments` (`src/terminals/enrolment/enrolment-body.ts`, `handlers.ts`, `docs/api.md` lines 86 and 280 to 300): request `{pin, device_public_key, expected_store_id?}`, answer 201 `{data: {terminal_id, tenant_id, store_id, device_credential, device_credential_expires_at, generation, credential_id, expires_at}, message}` (the last three added by amendment A-11), uniform 401 `ENROLMENT_REJECTED`, 429 `TOO_MANY_ATTEMPTS` with `Retry-After`.
  - `openspec/changes/pos-branch-server-sync-relay` (P15, group B, written in parallel; not an S-1 contract) D3 and D4: the LAN authentication chain and the key registration route `PUT /lan/v1/device-keys/self` that this change calls (P15 D4 still names the body member `publicKey`; the register A-1 name `devicePublicKey` is used here).
  - `openspec/changes/pos-mfl-admin-api-contracts` (E7b) by name: the 7-day device registration lease of the local instance (`renewAfter` 483,840 s) is the model for the terminal's lease; the registration calls themselves are P24 and P25.
- **Owned paths** (lane L1, `parallel-plan.md` section 6): `packages/pos-core/src/identity/**`, `apps/terminal/src/app/features/enrolment/**`, `packages/store-sqlite/src/repositories/device-credential.sqlite.ts` (replaces the E4 stub in place) and `packages/store-sqlite/src/migrations/identity/**` (range 6xx: this change uses 600 to 649, P06 uses 650 to 699), and the i18n key `enrolment` of the two catalogues (the key assumed by E3 for lane L1).

## Why

A terminal is identified by a credential bound to a key that never leaves the device, not by the PIN (decision of round 5, OQ-20). The PIN is spent once; everything after that, the K4 pull, the K9 heartbeat, the upload and the signing requests, depends on this change getting a short-lived access token from the issuer and, on the LAN, a proof signed with the same key. If this is wrong, a terminal either cannot start without the PIN (criterion 12) or keeps a secret where it should not.

## What Changes

- **Enrolment screen** (`features/enrolment`): PIN entry (keyboard-first), advanced fields for the service addresses of `TerminalConfig` (master, ADMIN, TENANT_ADMIN, branch server, cloud sync, gateway, and the three Signing Module endpoints, amendment A-27), the store's certificate pin and the expected store id, a single non-revealing refusal message, rate-limit countdown, loading, retry, disabled submit during the request.
- **Enrolment flow** (`pos-core/src/identity`): normalise the PIN, create the device key in the key store, call `POST /device/v1/enrolments`, store the credential record (with the answer's `generation`, `credential_id` and `expires_at`) in one transaction, delete the key of any failed attempt, refuse a second enrolment into another tenant or terminal, offer the explicit move to another tenant through `LocalStore.wipe({allowUnsynced: false})` then `deleteKey`, report the one unrecoverable case (the answer arrived and could not be saved).
- **`DeviceAuth`**: access token exchange with the proof of possession, in-memory token cache with refresh at 80 percent of its life, single-flight, clock offset from the `Date` header, backoff, failure classes; the cloud bearer header; the LAN headers (bearer plus `X-Device-Proof` with method, path and body hash).
- **Credential store**: `device-credential.sqlite.ts`, migration `identity/600-device-credential.sql`, conformance run for the `device-credential` block.
- **Start without PIN**: the gate route sends an enrolled terminal to the operator login and an unenrolled one to the enrolment screen; credential expiry warning.
- **LAN key registration and the single LAN proof owner** (amendment A-2): `PUT /lan/v1/device-keys/self` with body `{devicePublicKey}` after enrolment and on recovery, `recoverLanAuth` and `createLanFetch` for every LAN client. The exported surface is `createDeviceAuth`, `createLanFetch` and the type `DeviceAuth` (members `lanHeaders`, `registerLanKey`, `recoverLanAuth`), plus `FetchLike`.
- **Device lease**: the time since the last authenticated server reply, `VALID`, `EXPIRING`, `EXPIRED`, and `canStartSale`.

No operator login or verifier (P06), no K4 pull (P03), no K9 heartbeat (P18), no branch server certificate enforcement in the transport (see "Resolved by S-1 amendments and still open"), no registration with the local MFL instance (`registerDevice`, P25), no credential renewal (E1 OQ-E1-1: re-enrol after 365 days).

## Capabilities

### New Capabilities

- `terminal-enrolment-flow`: screen, request, storage, refusals, isolation.
- `device-auth-tokens-and-proofs`: exchange, cache, refresh, failure classes, cloud and LAN headers.
- `device-credential-store`: SQLite repository, migration, start without PIN, expiry warning.
- `device-lease`: lease evaluation and `canStartSale`.
- `lan-key-registration`: registering the device public key with the branch server, `recoverLanAuth`, `createLanFetch`.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_POS` is written. `pos-core/src/identity` is pure (ports and injected `fetch`); it imports no `node:*`.
- No private key, no access token and no PIN is ever stored, logged or placed in a Playwright trace. The credential string is stored in the encrypted store only.

## Open questions and findings (defaults in `design.md`)

OQ-P04-1 (resolved by A-11); OQ-P04-2 runtime configuration of the service addresses; OQ-P04-3 certificate pin enforcement per shell; OQ-P04-4 (resolved by A-9); OQ-P04-5 the lease clock source; OQ-P04-6 the credential expiry warning; OQ-P04-9 the interval between LAN recoveries.
Resolved by S-1 amendments A-1, A-2, A-5, A-8, A-9, A-10, A-11, A-20 and A-22 and the remaining open items: see `design.md` section "Resolved by S-1 amendments and still open".
