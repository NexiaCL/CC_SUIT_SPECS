# MFL local instance (M06): Docker + Express server, LAN authentication, device registration, lease handling, relay, sealed key custody

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M06 of `architecture.md`. Roadmap increment 2S.3 (server half). Round 7: the local instance is a Docker container with Node.js and Express, not a Lambda. LAN authentication is E1 D13 (S-1 review): server-only TLS with a pinned certificate, K2 access token plus `X-Device-Proof`, no LAN certificate, no store CA. Risk R-1 guard (e) (restore) and risk R-5, R-15.

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S.3.
- **Wave**: 2, lane L6, second change (order M05, M06). Database lane (`mfl_local`).
- **Depends on**: M05 (engine, PostgreSQL store, flags), M03 (cloud-kit: router, K2 verifiers, JWKS client), E1 (fixtures of the LAN proof and golden tokens), E7 and E7b (routes and schemas), E6 (Express stub, image check, extension host).
- **Depended on by**: M08 (standby is this image with a flag), M09 (relay target), M10 (registry client extension), M11 (levels read local status), M12 (provisioning extension uses the host superset defined here), P15, P24, P25 (POS clients).
- **Frozen inputs** (read only):
  - `openspec/changes/pos-device-credential-k2-extension/` (E1): `design.md` D3 (ES256 P-256, `jkt`), D5 (device token claims), D6 (exchange `POST /device/v1/tokens`, `expires_in` 600), D13 (LAN model: transport, request authentication, verifier rules, revocation, no new key), fixtures `device-lan-proof.v1.schema.json` and `examples/device-lan-proof.json` under `vendor/k2/` (E6 creates the folder and the drift entry; the orchestrator copy commit lands at the end of wave 0 after E1 merges, S-1 amendment A-20; this change reads `vendor/k2/` only, never `contracts/consumed/k2/`), D13 item 6 (S-1 amendment A-1: a LAN server verifies a proof only with a registered device public key; `registerDevice` carries `devicePublicKey`, code `DEVICE_KEY_MISMATCH`).
  - `openspec/changes/pos-mfl-admin-api-contracts/` (E7b): `services/local-instance/openapi/instance.v1.yaml` (7 operations), `services/outbox/openapi/outbox.v1.yaml` (`relayDocuments`, limits D11), `design.md` D7 (device registration flow, `HealthResponse`, `InstanceStatus`), D8 (sealed delivery format `SealedDelivery`: `alg` `ECDH-ES+A256KW` or `RSA-OAEP-256`, `enc` `A256GCM`, compact JWE with `kid` and `cc-delivery`), D11 (numbers).
  - `openspec/changes/pos-mfl-fiscal-port/` (E7): D4 routes under `/fiscal/v1/`, D7 envelope and statuses, D10 (`mfl-local` target: base, lease, clock, limits, scope, revocation, outbox-control, http-binding).
  - `openspec/changes/pos-mfl-scaffold/` (E6): D3 (`KeyCustody`, `SealedPackage`, `Submitter`, `ExtensionHost`), D4, D5 (Express image, `/healthz`), D10 (image check).
  - `openspec/changes/pos-mfl-instance-core/` (M05): engine options, `PgInstanceAdmin`, `PgSigningStore`.
  - `docs/pos-platform/02-technical-architecture.md` sections 7.2, 7.4, 7.9, 7.10 (steps for the last two: registration codes), 8.1, 9.7.
- **Owned paths** (lane L6, restricted to this change): `services/local-instance/**` except `src/extensions/**` and `openapi/**`. It does not touch `packages/mfl-core/src/{engine,audit,limits,pg}` (M05, same lane, finished).

## Why

The terminal talks to one process on the store LAN. That process must (1) authenticate a terminal with no certificate authority, (2) sign through the engine, (3) hold the certificate and the folio authorization where a stolen disk is useless, (4) keep its lease alive and refuse to sign after a restore until a new lease arrives, and (5) get every document to the central outbox. Each of the five has a risk row in `architecture.md` (R-1 e, R-5, R-15).

## What Changes

- **Express server** (`src/server.ts`, `src/main.ts`): `/fiscal/v1/*` (five operations, port envelope), `/instance/v1/*` (7 operations of the local file, E7b envelope), `/healthz`; port by variable; server-only TLS from mounted files; prints the `pin-sha256` of the SPKI at start; non-root image, health check, scan clean.
- **LAN authentication** (`src/auth/`): K2 device token with `exp` grace, `X-Device-Proof` verification, `jti` replay window, `cnf.jkt` equality, active registration with equal key thumbprint; uniform 401.
- **Device registration** (A-1: `registerDevice` body `{ code, devicePublicKey }`, `DEVICE_KEY_MISMATCH` 422): `issueRegistrationCode`, `registerDevice`, `renewDeviceRegistration`, `revokeDeviceRegistration`, `listDeviceRegistrations`; tables `registration_code`, `device_registration`.
- **Sealed key custody** (`src/custody/`): software-sealed `KeyCustody` (AES-256-GCM under a sealing key outside the database), `install(SealedPackage)` that opens the JWE, `open` through `createKeyHandle`, `describe` metadata; instance identity key (ES256) and the K2 token client.
- **Lease handling** (`src/leases/`): installer, need detection, `restore_pending` with a high-water sidecar file, expiry behaviour.
- **Outbox relay** (`src/relay/`): batches of at most 100, at-least-once, backoff, `markRelayed`, results applied through `applySubmissionResult`.
- **Backend seams** (`src/backends/`): `ItemStore`, `LeaseSink` and `BackendRegistry` so that the standby extension can use a file vault and defer database writes until promotion (design D8a).
- **Host superset** (`src/host.ts`): `LocalExtensionHost` and `asLocalHost(host)` so that M08, M10 and M12 extensions reach the store, custody, identity and lease installer without a change to the frozen E6 host.
- **Conformance** `mfl-local` through HTTP: 57 cases.

Not built: claim, sealed delivery download and acknowledgement, certificate rotation on the instance (M12); standby replication (M08); registry client (M10); levels (M11); the branch-server compose bundle (POS Phase 3).

## Capabilities

### New Capabilities

- `local-instance-server`: routes, envelopes, TLS, image, health and status, conformance.
- `local-lan-authentication`: the LAN verifier and device registration by one-time code.
- `local-key-custody`: sealed custody, identity key, token client.
- `local-lease-and-relay`: lease installer and need, restore guard, relay.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written.
- Tables (`mfl_local`, `core/` from 0010): `registration_code`, `device_registration`, `custody_item`, `identity_item`, `relay_state`; forced RLS and harness registration.
- Findings for the S-3 reviewer (not added here): F-1 `ExtensionHost` of E6 carries no store or custody; this change adds `LocalExtensionHost` and `asLocalHost` inside local-instance (design D8); F-2 the plaintext layout of a sealed delivery is not in E7b; this change fixes `delivery-plaintext.v1` for M12 to produce (design D4); F-3 the provisioning extension needs `claim` to store the credential: `InstanceIdentity.setCredential` is provided here; F-4 the sidecar detects a database restore but not a whole-disk image restore (design D6); F-5 a standby cannot write into its replicated database, so `ItemStore` and `LeaseSink` seams are added here for M08 (design D8a).
- Tax and SII statements: none asserted. Key custody is the proposal of doc 3 section 7.9 (UNCONFIRMED: TPM use and managed-key SHA-1 support); the fallback is the software seal.

## Open questions (defaults taken, see `design.md`)

OQ-M06-1 LAN token grace; OQ-M06-2 TLS source in production; OQ-M06-3 sealing key source; OQ-M06-4 high-water sidecar cost; OQ-M06-5 JWE library; OQ-M06-6 relay numbers (the fail-closed and hold-window settings come from the relay answer, S-1 amendment A-19, with the operator value as fallback); OQ-M06-7 plaintext layout of a delivery.
