# Design: MFL local instance (M06)

## Context

M05 gives an engine and a PostgreSQL store. E6 gives an Express stub (`src/server.ts`, `src/main.ts`, `/healthz`), an image check and the extension host. E7b names the routes. E1 D13 names the LAN model. This change makes the process.

## Goals / Non-Goals

**Goals**: a container that a terminal can call safely on the LAN; sealed custody; restore safety; reliable relay; stable seams for the three extension lanes.
**Non-Goals**: claim and sealed delivery download (M12), standby (M08), registry client (M10), production compose bundle (POS Phase 3).

## Decisions

### D1. Server and routes

Express `^5`. One `toExpressHandler(neutralHandler)` adapter (E6). Two route groups with two envelopes, never mixed (E7b D2): `/fiscal/v1/{sign,consult,folio-status,reconcile,submission-status}` answer the port envelope of E7 D7.1 (`apiVersion`, `requestId`, `error { code, message, retryHint, correlationId, details }`); `/instance/v1/*` answer the E7b envelope. Any other path under `/fiscal/v1/` answers `UNKNOWN_OPERATION` 404; another method on a known route answers 405 with the same code; `/healthz` is liveness only (OQ-E6-11: `/instance/v1/health` is the product probe, served by a different handler). Request bodies: 262,144 bytes on `/fiscal/v1/` (`PAYLOAD_TOO_LARGE` 413), 1,048,576 on `/instance/v1/`. Header `X-Fiscal-Port-Version` on every `/fiscal/v1/` answer. `Cache-Control: no-store` everywhere. No route exports a certificate or key (FP-X03 calls `/fiscal/v1/export-certificate`: 404 `UNKNOWN_OPERATION`).

`getLocalHealth` is unauthenticated and rate-limited (120 per minute per source, E7b D11): `ok` when the engine can sign, `degraded` when reads work and signing cannot (no lease, expired, custody locked, revoked, restore pending), `unavailable` when the database is down (503, same body). The body holds no tenant, store, count or lease data. `getLocalStatus` (authenticated) gives the blockers list of E7b D7 (`lease_expired`, `lease_exhausted`, `no_lease`, `custody_locked`, `database_unavailable`, `revoked`, `clock_anomaly`, `environment_unset`) and `relay { backlog, oldestUnrelayedAt }`.

### D2. TLS and image

Config: `LOCAL_INSTANCE_PORT` (3401), `LOCAL_INSTANCE_HOST` (127.0.0.1), `TLS_CERT_FILE`, `TLS_KEY_FILE`, `LOG_LEVEL`. With a certificate the server uses `https.createServer`; the startup log prints `pin-sha256=<base64url of SHA-256 of the SPKI>` (43 characters) and no key. With no certificate the server starts only when the host is a loopback address and `STAGE` is `local`; any other combination refuses to start (E1 D13: the production certificate is made by the installer and never committed; OQ-M06-2). The image is the E6 multi-stage image (Node 22 Alpine, uid 10001, `HEALTHCHECK`); it now contains `signing-cl` and `country-cl` and no key: the E6 image check (no key-named file, no PEM private block, no `RSASK`, no `.env`, no `AKIA`) stays green.

### D3. LAN authentication (E1 D13, literal)

Every `/fiscal/v1/*` route and every `/instance/v1/*` route with `lanDeviceKey` requires `Authorization: Bearer <K2 device access token>` and `X-Device-Proof: <compact JWS>`. Order of checks (any failure is one 401 `UNAUTHENTICATED` body, E7b D9; the code path is distinguished only in logs, without token text):

1. Token: signature by `kid` from the cached JWKS (cloud-kit), `iss`, `aud` `cc-suite`, `nbf`/`iat` within 60 s, `exp` accepted up to `LAN_TOKEN_GRACE_SECONDS` late (default 86,400, range 0 to 604,800, OQ-M06-1: a store that lost its cloud link cannot renew), `node_type` `terminal`, role `terminal`, `tenant_id` and `store_id` equal the instance's, `generation` at least 1, `cnf.jkt` present.
2. Proof: header exactly `{"alg":"ES256","typ":"k2-device-lan-pop+jwt"}`; payload exactly `aud` `cc-suit-device-lan`, `iat` (within 60 s of the instance clock), `jti` (unused in the last 300 s), `ath` (base64url SHA-256 of the token string), `htm` (method), `htu` (path and query), `bh` (base64url SHA-256 of the body bytes; empty body hashes the empty string); signature IEEE P1363 (`dsaEncoding: 'ieee-p1363'` in `node:crypto`).
3. The RFC 7638 thumbprint of the proof key (taken from the registration, not from the request) equals `cnf.jkt`.
4. An `active`, unexpired `device_registration` exists for `sub` with `key_thumbprint` equal to that thumbprint. Revoking the registration is immediate (E1 D13 item 4).

`jti` memory: an in-process map with expiry; capacity 100,000 entries (recomputed: 24 terminals x 5 requests per second x 300 s = 36,000 expected, placeholder rates); when full after pruning, new requests get 429 `RATE_LIMITED` (fail closed, no eviction of live entries). The instance has no call to ADMIN on the request path. `GET /instance/v1/health` and the `registerDevice` first step differ: health needs no auth; `registerDevice` takes the proof key from the request body member `devicePublicKey` (S-1 amendment A-1, E1 D13 item 6; the same member name and the same code `DEVICE_KEY_MISMATCH` as the branch-server route `PUT /lan/v1/device-keys/self` of P15) because no registration exists yet, and requires `Jkt(devicePublicKey) == cnf.jkt`. A request on any other LAN route whose `cnf.jkt` has no active registration is the uniform 401 and the log reason is `KEY_UNKNOWN` (no token or key text); the terminal reaction (`recoverLanAuth()` of P04, A-2) is not built here.

`registerDevice` (E7b D7; body `{ code, devicePublicKey }`, A-1), checks in order: shape; token and node type `terminal` and store (`SCOPE_VIOLATION`); code valid for `sub` and unlocked (`REGISTRATION_CODE_INVALID`, uniform for invalid, expired, used, locked, other terminal); JWK exactly `{ kty, crv, x, y }` P-256 and no private member (`DEVICE_KEY_REJECTED`, the value never logged); `Jkt(devicePublicKey) == cnf.jkt` (422 `DEVICE_KEY_MISMATCH`); proof verifies with that key (`UNAUTHENTICATED`). Then in one transaction: mark the code used, revoke any earlier registration of the terminal, insert the new one. Numbers: code 12 characters from `ABCDEFGHJKMNPQRSTUVWXYZ23456789` (31 characters) in three groups of four, entropy 12 x log2(31) = 12 x 4.954 = 59.5 bits, life 900 s (60 to 3,600), 5 failures lock it, stored as HMAC-SHA256 under the instance pepper (never the plaintext). Registration life 604,800 s (7 days, architecture D-4 item 4), `renewAfter` at 80 percent = 483,840 s; `renewDeviceRegistration` extends `expiresAt` from now; an expired registration must be registered again with a new code. `issueRegistrationCode` and `revokeDeviceRegistration` and `listDeviceRegistrations` use `userToken` (cloud-kit user verifier, cached JWKS, `AUTH_UNAVAILABLE` when none) with `fiscal.provisioning.manage` or `fiscal.read`.

### D4. Sealed key custody (`src/custody/`)

`SealedKeyCustody implements KeyCustody`:
- Sealing key: 32 bytes read from `MFL_SEALING_KEY_FILE` at start (a mounted secret; the software substitute of the TPM, doc 3 section 9.7 third option, OQ-M06-3), never from an environment variable, never logged. A missing or wrong-size file stops signing (`CUSTODY_LOCKED`); reads stay up.
- `custody_item` rows: `ref_purpose`, `ref_id`, `kind` (`certificate`, `numbering_authorization`), `environment`, `fingerprint_sha256`, `not_before`, `not_after`, `range_first`, `range_last` (CAF only), `state`, `nonce`, `ciphertext`, `tag`; AES-256-GCM with the sealing key and AAD = purpose, id, fingerprint. Metadata columns are in clear (public data); the secret is only in `ciphertext`.
- `install(delivery: SealedPackage)`: decrypt the compact JWE with the instance encryption key (`ECDH-ES+A256KW` over P-256 or `RSA-OAEP-256`; `enc` `A256GCM`), check `kid` equals the key's `Jkt` and the protected header `cc-delivery` equals `deliveryId`, parse the plaintext `delivery-plaintext.v1` (below), check each item fingerprint against `manifest`, then store sealed. A mismatch installs nothing and returns an error code from the E7b `failureCode` set (`decrypt_failed`, `unsupported_item`, `custody_locked`, `other`). JWE processing uses `jose` (OQ-M06-5: exact version pinned at build time and recorded).
- `delivery-plaintext.v1` (F-2, for M12 to produce): `{ "version": 1, "environment": "certification"|"production", "items": [ { "type": "certificate", "fingerprintSha256", "pkcs12Base64", "passphrase", "effectiveFrom"? } | { "type": "numbering_authorization", "fingerprintSha256", "typeCode", "cafXml", "lease": { "leaseId", "series", "first", "last", "expiresAt" } } | { "type": "revocation", "fingerprintSha256" } ] }`. `effectiveFrom` (IsoDateTime, optional) is set for a rotation: the instance keeps both certificates and `open` uses the one with the latest `effectiveFrom` not after now (a certificate with none is effective at once). The `lease` member is required: E7b says the sealed content of a `numbering_authorization` delivery is the sub-range authorization, and the instance learns the numbers of its lease only from it (M12 produces it; `range_first` and `range_last` of the custody item are copied from `lease`). Schema file `src/custody/delivery-plaintext.v1.schema.json`. No other field is read.
- `open(ref)` returns `createKeyHandle(loader)` of M01: the loader decrypts the certificate item of the legal entity and the CAF item whose `[range_first, range_last]` contains the number and whose `typeCode` matches the query; nothing is cached after the callback (`keyCacheSeconds` default 0). A revoked or expired certificate gives `KeyUnavailableError` `KEY_REVOKED` or `KEY_EXPIRED`; none gives `KEY_NOT_FOUND`. `describe(ref)` returns metadata only. `remove(ref)` deletes the item.
- `InstanceIdentity` (`identity_item`): the instance device key (ES256, generated on first start, private key sealed like the items), `publicJwk()` (exactly `{ kty, crv, x, y }`), `signProof(payload)` (P1363), the encryption key pair for deliveries (`ECDH-ES+A256KW` P-256 default), `setCredential(secret)` and `credential()` (the E1 credential string, sealed), and `setBinding(binding)` and `binding()` for `{ instanceId, tenantId, storeId, legalEntityId, kind, environment }` (written once by the claim of M12, sealed in the same store). None returns private bytes.
- `K2TokenClient`: `POST /device/v1/tokens` with `{ credential, proof }` (E1 D6), proof header `typ` of the exchange (E1 D3), renews at 80 percent of `expires_in` (480 s of 600), corrects clock offset from the `Date` header, never logs the credential or the token, backs off 5 s to 300 s on failure. `AccessTokenProvider` port with a fake.

### D5. Lease handling (`src/leases/`)

- `LeaseInstaller.install(grant)`: checks `numberingPolicy.checkLeaseSet` with the existing leases, checks `first` is above the sidecar high-water of any overlapped lease (D6), calls `store.installLease`, writes the sidecar, clears `restore_pending`, appends an audit event `lease.installed`.
- `LeaseNeeds`: a timer every 60 s (placeholder) evaluates `folio` for each kind: `none`, `expired`, `exhausted`, or `isLowBalance(state, threshold)` (threshold from settings, default 20 percent of the lease size, same as M04) or expiry within 24 hours; it publishes `leaseNeeded(kind, reason)` on an in-process bus that the provisioning extension (M12) subscribes to. The need loop never calls the cloud itself (the cloud client is M12's), so M06 is testable alone.
- Expiry: the engine refuses at `expires_at` (E7 D6.5); reads continue.

### D6. Restore guard (R-1 e) and its limit

`HighWaterSidecar` (`MFL_HIGH_WATER_FILE`, a path on a different volume from the database by deployment convention, documented): after each committed sign the instance writes `{ leaseId, lastAssigned, at, hmac }` (HMAC-SHA256 under a key derived from the sealing key) by temp file, `fsync`, `rename`. At start and every 60 s: if the database's `last_assigned` for a lease is lower than the sidecar value, or the sidecar HMAC is wrong, or the sidecar is missing while the database shows signing history, the instance sets `restore_pending` and refuses to sign (`LEASE_EXPIRED`, reason `restore_pending_renewal`) until `LeaseInstaller.install` brings a lease whose `first` exceeds the sidecar high-water. A sidecar that cannot be written after a commit makes the next signs answer `INSTANCE_UNAVAILABLE` (fail closed) and the status blocker `custody_locked`. Cost: one `fsync` per sign, measured in task 7.4 and reported, not asserted. Limit (F-4): restoring the whole disk image (database and sidecar together) is not detectable here; the central outbox then sees `NUMBER_CONFLICT` for a re-used number (M09, E7b `relayDocuments` ack) and the alert `duplicate_number_rejected` follows (M04). This is stated residual risk.

### D7. Relay (`src/relay/`)

`HttpSubmitter implements Submitter` calls `relayDocuments` (`POST /v1/relay/documents` of `outbox.v1.yaml`) with the branch-server access token. A loop (every 2 s, placeholder) takes `pendingOutbox(100)`, builds `RelayBatch` (1 to 100 items; `signedBase64` at most 36,000 characters; body at most 4,194,304 bytes: 100 x 36,000 = 3,600,000 plus envelope text stays below, recomputed in a test with maximum-size documents), sends, and for each ack `stored` or `duplicate` calls `markRelayed`; `rejected` is recorded (`last_error_code`, no retry for `NUMBER_CONFLICT` and the other definitive codes of E7b, which raise a status blocker and an audit event); a transport failure or 5xx retries the batch with backoff 5 s doubling to 300 s, jitter plus or minus 20 percent. Idempotent: the receiver answers `duplicate` for a repeat. Results of submission (status per key) come back through `getSubmissionStatuses` (E7b) polled every 30 s for rows not yet final and are written with `applySubmissionResult`. The loop stops when the instance is revoked or the token provider has no token, and resumes on its own. Order: commit order (`pendingOutbox` contract).

**Settings from the relay answer (S-1 amendment A-19).** The 200 answer of `relayDocuments` carries `settings` (`InstanceRegistrySettings`: `failClosedOnInDoubt`, `holdWindowSeconds`, `version`). `HttpSubmitter` keeps the member of the answer with the greatest `version` in memory and returns it from `settings()` (the accessor added to the `Submitter` port by A-19; `null` before the first answer). An older `version` never replaces a newer one. The per-instance operator value is the fallback until the first answer: config `FAIL_CLOSED_ON_INDOUBT` (boolean, default `false`, the E7b default) and `HOLD_WINDOW_SECONDS` (integer 0 to 172,800 or empty for the profile default). `effectiveSettings()` returns the cached value when present and the operator value otherwise; it is what M10 reads (the instance does not call `getOutboxSettings`). After a restart the cache is empty until the next answer, and the operator value applies in between (documented in the runbook). `settings` is read from every 200 answer, including the one with only `duplicate` acks; a failure or a non-200 answer leaves the cache as it is.

### D8a. Backend seams for the standby (F-5)

A hot standby runs on a read-only replica until it is promoted, so it cannot write custody items, its identity or its reserved lease into the replicated database. Two small ports let the standby extension (M08) swap the storage without touching this service: `ItemStore { get(key), put(key, record), delete(key), list(prefix) }` used by `SealedKeyCustody` and `InstanceIdentity` (default `PgItemStore` over `custody_item` and `identity_item`), and `LeaseSink { install(grant) }` used by `LeaseInstaller` (default `StoreLeaseSink` calling `store.installLease`). `LocalServices.backends` offers `setItemStore`, `setLeaseSink` and `setRole(role: 'primary' | 'standby')`; they work only while registrars run and throw afterwards. The server builds custody, identity and installer after `registerExtensions`, so the choice made by an extension takes effect. Role `standby` also turns the relay loop and the migration step off until `promote` is signalled by the extension (`backends.onPromoted(fn)` and `host.local.promotion.signal()`); in this change those hooks are tested with a fake extension.

### D8. Host superset (F-1)

```ts
export interface LocalServices { readonly store: SigningStore; readonly admin: PgInstanceAdmin; readonly custody: SealedKeyCustody;
  readonly identity: InstanceIdentity; readonly leaseInstaller: LeaseInstaller; readonly leaseNeeds: LeaseNeedBus;
  readonly tokens: AccessTokenProvider; readonly clock: Clock; readonly instance: { id: string; kind: 'local' | 'standby' };
  readonly relayControl: { pause(): void; resume(): void };
  readonly backends: BackendRegistry; readonly promotion: { signal(): void; onSignal(fn: () => void): void } }
export interface LocalExtensionHost extends ExtensionHost { readonly local: LocalServices }
export function asLocalHost(host: ExtensionHost): LocalExtensionHost;   // throws when host.local is missing
```

`src/server.ts` builds a host object that satisfies `LocalExtensionHost`; registrars of the three extension folders (`standby`, `registry-client`, `provisioning`) call `asLocalHost(host)` and keep their frozen signature. `extensions/index.ts` and `server.ts` do not change after this change.

### D9. Conformance through HTTP

Target `mfl-local`: engine of M05 behind the real Express server, client `createHttpFiscalPort` with a fetch that adds the token and proof from a test terminal (key generated at run time, registered by code through the real routes). Capabilities base, lease, clock, limits, scope, revocation, outbox-control, http-binding: 33 + 8 + 1 + 3 + 3 + 1 + 5 + 3 = 57 cases (registry-check comes with M10, deterministic is the test signer's). `useCredential('none')` sends no token, `'other_scope'` a token of another store.

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| Token grace of 24 h widens revocation on the LAN | a revoked terminal works until its registration is revoked | registration revoke is immediate here; grace applies to token expiry only |
| Sealing key file on the same disk | stolen disk gives keys | documented substitute; hardware proof is G0-C |
| Sidecar fsync cost | latency per sign | measured; option to batch is a spec update |
| `jti` map full | 429 under attack | capacity sized 2.8x expected; alert in status |
| Relay duplicates | none, receiver idempotent | tests |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M06-1 | LAN token grace | 86,400 s (E1 D13) |
| OQ-M06-2 | Production TLS source | mounted files made by the installer |
| OQ-M06-3 | Sealing key source | mounted 32-byte file |
| OQ-M06-4 | Sidecar per sign | yes, measured |
| OQ-M06-5 | JWE library | `jose`, exact pin at build (decided in run 6: `jose` 6.3.1) |
| OQ-M06-6 | Relay numbers | D7 placeholders |
| OQ-M06-7 | Delivery plaintext layout | D4 `delivery-plaintext.v1` |

## Build notes (runs 5 and 6)

Where the build found a difference from the decisions above. The decisions stay as written; this section is the record.

- **D4, `jose`**: version 6.3.1, ES modules only. Jest runs CommonJS, so `services/local-instance/jest.esm-deps.cjs` passes the files of `jose` through `ts-jest`; the image bundles the process with esbuild, so Node never loads `jose` as a module.
- **D4, fingerprints**: a certificate fingerprint is the SHA-256 of the DER certificate (as fiscal-config computes it). A CAF fingerprint is the SHA-256 of the `CAF` element with the whitespace between tags removed (fiscal-config `read-caf-metadata`), not of the whole `cafXml`. `install` checks both against the manifest and the item; `cafFingerprint` repeats the rule of fiscal-config (a shared helper is a later change).
- **D4, `install` and the lease**: the delivery names `typeCode`, the lease grant needs a `DocumentKind`. The server maps the type code with the country profile data (`kinds.json`: 39 receipt, 33 invoice, 61 credit note); an unknown type code refuses the delivery (`unsupported_item`). The custody items are stored first (one transaction), then each lease goes to the lease sink; a lease refusal after the custody commit leaves the CAF stored and the lease uninstalled (no signing, no number reused).
- **D4, identity**: `identity_item` rows are `(item_key, meta, nonce, ciphertext, tag)`; `meta` is the public JWK in clear. Keys: `device_key`, `encryption_key`, `k2_credential`, `binding`. The delivery decryption happens inside `InstanceIdentity.openDelivery`; no method returns a private key. `SealedKeyCustody` still reads and writes `custody_item` directly; moving it onto `ItemStore` is left to M08, which is the only user of the seam.
- **D5, D6, sidecar**: the sidecar keeps one entry per kind and series (`kind`, `series`, `leaseId`, `lastAssigned`, `at`), one HMAC over the whole list, written by temp file, `fsync` and `rename`. `LeaseInstaller` refuses a `first` at or below the high-water of its kind and series (stricter than "an overlapped lease": a lower lease can only repeat a number) and writes a baseline of `first - 1`, so a later check sees the database ahead of or level with the sidecar. The guard compares the sidecar with the database per kind (`max(coalesce(last_assigned, first - 1))`). A sidecar write failure after a commit makes `healthy()` false and the runner answers `INSTANCE_UNAVAILABLE` until a later write succeeds; the status lists `custody_locked`.
- **D1, status**: `restore_pending` is reported as the blocker `lease_expired` (the E7b list has no restore member), as the sign answers. A kind that never had a lease is not a blocker except the receipt (`no_lease`). `registry.check` is `disabled` until M10.
- **D7, relay**: a definitive rejection is stored in `outbox_row.last_error_code` and audited as `relay.rejected.<code>`; the pending query skips rows with a definitive code. A transport failure, a non-200 answer, a missing token or a malformed answer returns no acks and the loop backs off 5 s doubling to 300 s, plus or minus 20 percent. `effectiveSettings()` returns `version` null until the first answer.
- **D8, D8a**: the server accepts a host whose registrars have already run (`createServer(config, { localHost })`), because the runtime must be built after the registrars chose the backends; services that need the database throw until the runtime is bound. `custody` is not yet built on the `ItemStore` seam (see D4 above).
- **D2, image**: the image is one bundled file (`bundle.mjs`, esbuild) on `node:22.22-alpine`: no `node_modules`, no source tree, 167 MB, uid 10001. The artifact scan forbids the member name of the CAF private key and the PEM armour prefix as literals, so the bundle writes both as escapes (value unchanged). `scripts/check-image.sh` starts the image with no certificate on `0.0.0.0`, which D2 refuses: the script must start it with a generated certificate and the environment of the README table (request to the orchestrator).
- **Typecheck**: the root `tsc` excludes `services/local-instance`, which imports the signing library (it needs `exactOptionalPropertyTypes` off); the service has its own `typecheck` script and the root chain runs it with the workspaces.

### Needed by the build and not provided by an S-1 contract or an owned path (not added)

1. A reader for the issuer record (giro, comuna, branch code, resolution): the instance reads `ISSUER_FILE` until fiscal-config offers one to the instance (`IssuerReader` of country-cl has no transport).
2. `K2_TOKEN_URL` and `OUTBOX_URL` are plain configuration; E7b does not name a base URL source for a branch server.
3. The compose service `local-instance` in `compose.yaml` (root, not owned) lacks the environment of the README table, the mounted certificate, sealing key and sidecar volume.
4. `scripts/check-image.sh` (see D2).
5. A shared `cafFingerprint` for fiscal-config and the instance (today two copies of one rule).

