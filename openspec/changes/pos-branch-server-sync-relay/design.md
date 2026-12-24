# Design: POS branch server sync relay (P15)

Sources: `docs/pos-platform/02-technical-architecture.md` sections 6.4, 6.5, 6.6 (recall row), 6.9, 8.1, 8.5, 9.7; `architecture.md` D-1, D-4 item 4 (superseded by E1 D13), D-5; round 7 of `answers.md`; frozen inputs of `proposal.md`. No tax or SII statement is made.

## Context

One branch server serves one store of one tenant. Terminals reach it over the store LAN, authenticate with the K2 device access token plus a proof with the device key (E1 D13), and use three families of routes: sync-v1 (E5), the K4 feed (same paths as the master) and the operator snapshot (same path as the cloud). The branch server in turn pulls from the master and the cloud with its own device credential (`node_type` `branch_server`, role `branch-relay`).

## Goals / Non-goals

Goals: a LAN API that is authenticated, store-scoped and passes the sync suite as a `BRANCH` receiver; durable level-1 acknowledgement; a relay that never creates a key and never drops an item; K4 pages served byte-identical to the master's; behaviour while the cloud is unreachable (sell, upload and pull from cache continue).
Non-goals: hint, heartbeat, sockets (P17), terminal code (P04, P14, P18), signing, MFL, production bundle and updater (Phase 3), TPM custody of the device key (the substitute of doc 3 section 9.7 is Phase 3).

## D1. Runtime shape and transport

`server.ts` and `http/neutral.ts` stay as in E3. `main.ts` is edited (owned) to read the TLS variables and the runtime. Behaviour:

| `BRANCH_TLS_MODE` | Condition | Result |
|---|---|---|
| `auto` (default) | `BRANCH_TLS_CERT_FILE` and `BRANCH_TLS_KEY_FILE` both set and readable | `https.createServer` with `minVersion: 'TLSv1.2'`, no `requestCert`, all routes mounted |
| `auto` | neither set | plain HTTP, **only `GET /healthz` mounted** (this is the E3 shell, so `npm run check:image` keeps passing) |
| `required` | any file missing | the process exits with a message naming the variable |
| `off` | explicit, refused when `NODE_ENV` is `production` | plain HTTP with all routes (tests and local development) |

The pin is `pin-sha256`: base64url without padding (43 characters) of the SHA-256 of the certificate's SubjectPublicKeyInfo DER (`crypto.X509Certificate.publicKey.export({type:'spki', format:'der'})`). `main.ts` prints one line `pin-sha256=<43 chars>` at start, and `npm run print-pin --workspace services/branch-server -- <cert file>` prints it without starting. A public value, safe in logs. Certificate and key are mounted at run time, are never in the image or in git, and a certificate rotation is a re-pin at every terminal (E1 D13). Test certificates are made at run time by a helper that runs `openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes` into a temporary directory (the test skips with a visible message when `openssl` is absent and the report says so).

## D2. Runtime registry

Because `server.ts` is unchanged, extensions read their dependencies from a typed `Runtime` held in `src/runtime.ts` (`setRuntime`, `getRuntime`), set once by `main.ts` before the app is built and replaced by fakes in tests. `Runtime` holds: config, clock, the database pool, the identity and token manager, the cloud clients, the K2 verifier, the receiver and handlers, and (added by P17) the hint and heartbeat services. `extensions/index.ts` lists the registrars (`lan`, `sync`, `feed`, `config`); that file is edited by this change and P17, never `server.ts`.

## D3. LAN authentication (E1 D13 made executable)

Every route except `GET /healthz` runs `lanAuth(request)`. Steps, in this order; any failure answers 401 with the same body `{"error":{"code":"UNAUTHENTICATED","message":"Authentication failed"}}`, the same headers, and logs one line with a reason code from a closed list of 14 (`NO_TOKEN`, `NO_PROOF`, `TOKEN_INVALID`, `TOKEN_EXPIRED`, `WRONG_STORE`, `DEVICE_REVOKED`, `KEY_UNKNOWN`, `PROOF_MALFORMED`, `PROOF_STALE`, `PROOF_BINDING`, `PROOF_SIGNATURE`, `KEY_THUMBPRINT`, `PROOF_REPLAY`, `THROTTLED`) and no value:

1. `Authorization: Bearer <token>` and `X-Device-Proof` present and below 4,096 characters each.
2. Token: cloud-kit device mode over the cached JWKS (D6), with `expGraceSeconds` = `LAN_TOKEN_GRACE_SECONDS`; `tenant_id` and `store_id` equal the identity of this server.
3. Revocation: no entry of the revocation list (D8) for `(sub, node_type)` with `generation` at most the entry's.
4. Key: the registered public key for `(tenant_id, cnf.jkt)` (D4). Missing is `KEY_UNKNOWN` (internal reason only, the answer stays the uniform 401; the client reaction is `recoverLanAuth()` of P04, A-2).
5. Proof: compact JWS, header exactly `{"alg":"ES256","typ":"k2-device-lan-pop+jwt"}`, payload exactly `aud` `cc-suit-device-lan`, `iat`, `jti`, `ath`, `htm`, `htu`, `bh` (no other member); `iat` within 60 s of the server clock; `ath` equals base64url SHA-256 of the token string; `htm` equals the method; `htu` equals the path and query as received; `bh` equals base64url SHA-256 of the raw body bytes (empty body hashes the empty string).
6. Signature: ES256, IEEE P1363 (64 bytes), verified with the registered key (`compactVerify` of `jose`, installed by E3 for this service, A-22 d, after this step 5 has checked the header and payload members by hand); the key's RFC 7638 thumbprint (`calculateJwkThumbprint` of `jose`, no hand-written thumbprint) equals `cnf.jkt`.
7. Replay: `jti` not seen in the last 300 s (in-memory map, capacity 50,000 entries; at capacity with nothing expired the request is refused as `THROTTLED`, which keeps memory near 2 MB: 50,000 x about 40 bytes). The `jti` is recorded only after step 6 succeeded.

Resulting `CallerContext`: `tenantId`, `storeId`, `nodeType` (`terminal` or `branch_server`; a `branch_server` token is refused on every LAN route in this change, `WRONG_STORE`-like code `TOKEN_INVALID`), `nodeId = sub`. Grace boundary: with `exp` E and grace G the token is accepted while `now < E + G`; with the defaults G = 86,400 s (24 h), so a token with `exp` 1893456600 is accepted until 1893543000 exclusive. The bound of exposure on the LAN for a revoked-but-not-listed device is therefore token life plus grace: 600 + 86,400 = 87,000 s (24 h 10 min); a listed device is refused at the next request after the list is pulled (D8, at most one `CONFIG_POLL_SECONDS`, default 30 s, after the cloud entry exists). UNCONFIRMED against the stores' offline target (OQ-E1-11).
Time: LAN servers use their own clock for `iat`; a branch clock more than 60 s off makes every proof stale. The branch server compares its clock with the cloud `Date` header on each cloud answer and logs a warning above 5 s (heartbeat reports the offset, P17).

## D4. Device key registration (E1 D13 item 6, amendment A-1)

A proof carries no key (the header is exactly `alg` and `typ`, the payload has no key) and a thumbprint cannot verify a signature, so every LAN server verifies with a **registered** device public key (E1 D13 item 6). Route (owned here): `PUT /lan/v1/device-keys/self`, body `{"devicePublicKey":{"kty":"EC","crv":"P-256","x":"...","y":"..."}}` (closed, exactly those 4 members in the key, at most 1,024 bytes; the member name is the one of E7b `registerDevice`). Authentication is the D3 chain with two differences: step 4 takes the key from the body, and the body key's thumbprint must equal `cnf.jkt` (else 422 `DEVICE_KEY_MISMATCH`, a code of the E1 D13 list). The proof is signed with that key, so possession is proved. The row `lan_device_key(tenant_id, node_id, jkt, public_jwk, generation, registered_at)` is stored once per `(tenant_id, jkt)`; a repeat with the same key answers 200 (idempotent), a different key under the same `node_id` and `generation` replaces nothing (422 `DEVICE_KEY_MISMATCH` by the thumbprint rule). A member `d` is refused with 422 `DEVICE_KEY_REJECTED` (the E1 D3 code), value not logged. A public key is not a secret and the token's `cnf.jkt` is a one-way hash, so a token thief cannot register anything useful. A server that holds no key for `cnf.jkt` answers the uniform 401 and logs the internal reason `KEY_UNKNOWN`. Client side (amendment A-2): the terminal clients (P14, P18, P06 and the other LAN callers) never build the request themselves; P04 `registerLanKey` calls the route once after enrolment and P04 `recoverLanAuth()` calls it again after a 401, and the clients go through P04 `createLanFetch`. Keys of revoked devices are deleted by the revocation refresh.

## D5. LAN routes

| Family | Routes | Authority |
|---|---|---|
| Open | `GET /healthz` | E3 |
| Device key | `PUT /lan/v1/device-keys/self` | D4 |
| Sync (role `BRANCH`) | the 9 routes of E5 D2 under `/sync/v1` | E5 |
| K4 relay | `GET /v1/stores/{storeId}/snapshot`, `GET /v1/stores/{storeId}/changes`, `GET /v1/stores/{storeId}/feed/head` | `../CC_SUIT_MAESTRA/src/http/feed/routes.ts`; same paths so the replica client changes only its base URL |
| Config relay | `GET /pos/v1/stores/{storeId}/operator-snapshot` | P05 |

`{storeId}` must equal the server's store (403 `STORE_MISMATCH`). Request limits: sync body 1,048,576 bytes (413), device key body 1,024 bytes, others no body. `server.ts` keeps its JSON error shape for unknown routes. CORS is closed by default; the browser development shell and the fleet e2e of P21 need an origin allow-list `LAN_CORS_ORIGINS` (empty by default, exact origins only, no wildcard), specified in capability `branch-lan-security`. A Capacitor build with native HTTP sends no `Origin` and does not need it (OQ-P15-2).

## D6. Identity and tokens of the branch server

`BRANCH_IDENTITY_FILE` (default `/run/branch-server/identity.json`, mode 0600 required, the process refuses a group- or world-readable file) holds `{tenantId, storeId, nodeId, generation, credential, devicePrivateJwk}` (finding F-8: the provisioning that writes it is MFL M12; this change fixes the file as the interface). The private key is imported with WebCrypto as non-extractable and never logged; the JSON is parsed once and dropped from memory. `TokenManager.getToken()` exchanges at `K2_TOKEN_URL` (ADMIN `POST /device/v1/tokens`, E1 D6) with `{credential, proof}` where the proof is the exchange proof of E1 D3 (header `typ` `k2-device-pop+jwt`, payload `aud` `cc-suit-device-token`, `iat`, `jti` uuid, `ath` of the credential); renews at 80 percent of `expires_in` (480 s for 600); on 401 `DEVICE_PROOF_STALE` corrects the clock offset from the HTTP `Date` header and retries once; on 401 `DEVICE_CREDENTIAL_REVOKED` or `EXPIRED` stops relaying and exposes a state `credential_invalid` to P17's heartbeat and `/healthz` stays 200 (the process is alive; the state is data). The access token lives in memory only. JWKS for the LAN verifier: `K2_JWKS_URL` through the cloud-kit key set (https only), persisted to table `jwks_cache` so a restart without a cloud link still verifies (D9).

## D7. Ingest at the branch (E5 role `BRANCH`)

`createPgSyncReceiver({role: 'BRANCH', ackLevelReader, recall, onAccepted})` of P12 is built with:
- `onAccepted(tx, items)`: inserts one `relay_item` row `PENDING` per newly stored item in the same transaction (the "upload queue to the cloud" of doc 3 6.5). The acknowledgement `BRANCH_ACKNOWLEDGED` is therefore durable before it is sent (E5 D10).
- `ackLevelReader`: for a key, `CLOUD_ACKNOWLEDGED` when `relay_item.cloud_ack_level` is 2, `BRANCH_ACKNOWLEDGED` otherwise; for the status query `REJECTED` with `rejectedBy` `CLOUD` and the cloud's code when the relay recorded a rejection.
- `recall`: PostgreSQL implementation of E5 D12 (tables `suspended_sale`, `suspended_sale_claim`), lease 900 s, first claim wins by `INSERT ... ON CONFLICT` on a partial unique index of live claims plus a row lock on the sale.
- High-water mark (route 3): the branch answers `max(own mark, cloud mark)` where the cloud mark is read with a 1,500 ms timeout through the relay client when the cloud link is up and cached 60 s per terminal (`relay_cloud_mark`); on failure the own mark is returned (OQ-P15-4). `COUNTER_ROLLBACK` is raised at the branch against its own mark only.
The sale body validator of P12 (`createBodyValidator`, amendment A-12) is reused unchanged, so a `SALE` item whose body root `kind` is not `SALE` or `RETURN` is answered `REJECTED` `BODY_KIND_INVALID` at the branch (the terminal quarantines it as `BRANCH:BODY_KIND_INVALID`), is not stored and creates no relay row. Apart from that check the branch server never reads `kind`: a return takes the next terminal sequence, has the same key string and gap rules as a sale, and travels through `relay_item` like any `SALE` item. The sale body is stored as `body_text` (canonical JSON) so the relay sends it byte for byte.

## D8. Relay worker

A single loop (`RELAY_INTERVAL_MS` default 500 when work exists, 2,000 when idle) claims up to 100 `PENDING` rows ordered by `terminal_id` then `sequence` with `FOR UPDATE SKIP LOCKED`, builds one request (`apiVersion` 1, new `batchId`, `storeId`, items copied from `sync_item`: `kind`, key, `createdAt`, `bodySha256`, `body` parsed from `body_text`), stops adding items when the body would pass `min(1,048,576, cloud `X-Sync-Max-Batch-Bytes`)` bytes or `min(100, cloud `X-Sync-Max-Batch-Items`)` items, sends it to `CLOUD_SYNC_URL/sync/v1/uploads` with the branch token and `X-Sync-Api-Version: 1`, and applies the E5 outcomes:

| Cloud outcome | Action |
|---|---|
| 200, per-key `ACCEPTED`, `ALREADY_KNOWN`, `ACCEPTED_WITH_GAP` | `relay_item` DONE with `cloud_ack_level` 2 |
| 200, per-key `REJECTED` | `relay_item` REJECTED with the code; the status query tells the terminal `rejectedBy: CLOUD` (the terminal quarantines with `CLOUD:<code>`); one structured log line and an in-process counter |
| network failure, timeout, 502, 503, 504, 429 | rows back to `PENDING`, backoff with full jitter from the E5 constants (base 1,000 ms, factor 2, cap 300,000 ms, reset after any 200), honour `Retry-After` when larger |
| 401 | one token renewal and one immediate retry, then backoff |
| 426 | `HOLD`: keep queueing, set state `update_required`, retry on the normal schedule |
| 413 | split the batch by half and retry |
| 400, 403, 404 | `DEFECT`: rows back to `PENDING`, state `relay_defect` (visible to P17), retry at the backoff cap; nothing is quarantined for a whole-request failure |

Gap confirmations accepted at the branch (route 4) are forwarded: `relay_confirmation` rows (written inside the confirmation transaction through the `onConfirmed(tx, confirmation)` hook of the P12 receiver, finding F-10 decided 2026-12-23; resend-safe by the unique `(terminal, sequence)`; up to 100 per request, one request per terminal) sent to the cloud route 4 with the same retry rules until each answers `RECORDED`, `NOT_A_GAP` or `ALREADY_RESOLVED`. The relay never creates a key and never edits a body; a test compares the bytes sent with `body_text`, for a body of `kind` `SALE` and for one of `kind` `RETURN` (A-12: the relay carries `kind` transparently and does not branch on it). `DONE` rows of `relay_item` older than `RELAY_RETENTION_DAYS` (default 30) are purged; `sync_item` rows are immutable and kept, because they are the idempotency record of layer L4 (OQ-P15-5 notes that the growth of `sync_item` is bounded by a Phase 3 retention rule, not decided here).
Behaviour with the cloud unreachable: the LAN API keeps accepting at level 1, `relay_item` grows, queue depth and oldest age are exposed to P17 (`queue.depth`, `queue.oldestAgeSeconds` of K9), and nothing is dropped.

## D9. K4 relay (finding F-2, OQ-P15-1)

`architecture.md` D-5 says the branch server applies K4 into its own replica and serves pages generated from it. Two facts in the frozen inputs make that unsafe: E4 `ReplicaRecord` keeps `rowVersion` but not the feed `seq` or the commit grouping, and a K4 delta page "ends only at a `commit_id` boundary" and carries a `contentHash` over its own body, so a page regenerated from rows can differ from the master's. This change therefore relays pages: the branch server fetches them from the master, verifies the hash, stores each page body verbatim and serves it unchanged (doc 3 6.4 says it "never changes records and never re-signs a page"). Terminals keep using the master's opaque cursors; a cursor the branch has never issued is simply a cache miss.
- `k4_page(tenant_id, store_id, kind ('SNAPSHOT','DELTA'), request_key, schema_version, body_text, content_hash, next_key, fetched_at)`; `request_key` is the sha256 hex of the cursor or page token that requested the page (empty string for the first snapshot page). Unique on `(tenant_id, store_id, kind, request_key, schema_version)`.
- `k4_state(tenant_id, store_id, cursor, schema_version, latest_seq, applied_at, mode, snapshot_label)`: the branch's own position: the `nextCursor` of the last stored delta page, the greatest entry `seq`, the time the page was stored.
- Puller: `pullNow()` and a poll every `K4_POLL_SECONDS` (default 5) request `changes?cursor=<cursor>` from the master with the branch token and `X-Feed-Max-Schema-Version` set to the highest version in the vendored schema; on `hasMore` it continues at once; each page is checked with the vendored `contentHashOf` and the closed schema before it is stored (a bad page is dropped, retried up to 3 times with 1 s spacing, then the pull stops without changing state and the failure is counted); a response `mode: SNAPSHOT` (reset) is followed page by page through `snapshot?pageToken=`; 426 is recorded as `feed_update_required`. Pull and store are one transaction per page so a kill leaves a valid cursor.
- Serving: a terminal request is answered from `k4_page` when the key matches (header `X-Feed-Relay: hit`), otherwise proxied to the master with the **branch** token and the terminal's `X-Feed-Max-Schema-Version`, verified and stored (miss), otherwise 503 `UPSTREAM_UNAVAILABLE` with `Retry-After: 5` when the master cannot be reached within 2,000 ms. Upstream 4xx answers (426, 400) are passed through with their body and status and are not cached. `feed/head` is answered from `k4_state` when its age is under 10 s, else proxied.
- Retention: pages older than `K4_PAGE_RETENTION_HOURS` (default 168 = 7 days, OQ-P15-5) are deleted hourly except the newest page of each kind.
Consequence recorded: a terminal whose cursor is older than the retained pages and who reaches the branch server while the master is down cannot catch up until the master returns; it keeps selling with its replica and shows the version age (P03). A terminal that is only a few cursors behind (the normal case after a hint) is always a hit.

## D10. Config relay

`ConfigPuller` calls `GET {CLOUD_SYNC_URL}/pos/v1/stores/{storeId}/operator-snapshot` with `If-None-Match` and the branch token every `CONFIG_POLL_SECONDS` (default 30), stores the body verbatim in `operator_snapshot_cache` (`etag`, `body_text`, `fetched_at`) and serves it on the same path to terminals (same `ETag`, `Cache-Control: no-store`, 304 on `If-None-Match`). It also pulls `.../device-revocations?since=<version>` into `device_revocation` (rows: `revocation_id`, `node_id`, `node_type`, `generation`, `lifted_at`, `version`) and removes registered LAN keys of nodes it revokes. When the cloud is unreachable the last snapshot is served and `fetched_at` is available to P17; the terminal enforces `expiresAt` itself.

## D11. Database

The service uses the Liquibase master and `ranges.json` that E3 created (amendment A-21): `services/branch-server/db/changelog/db.changelog-master.yaml` is an `includeAll` over `core/` then `relay/`, and `ranges.json` reserves `core` 0001 to 0199 and `relay` 0200 to 0299. This change adds changesets only: `core/0001` to `0004` (the four shared ingest files, byte copies of P12, D12) and `relay/0200` to `0210` (the 11 own tables in this order: `relay_item` 0200, `relay_confirmation` 0201, `relay_cloud_mark` 0202, `k4_page` 0203, `k4_state` 0204, `suspended_sale` 0205, `suspended_sale_claim` 0206, `lan_device_key` 0207, `operator_snapshot_cache` 0208, `device_revocation` 0209, `jwks_cache` 0210). Fifteen changeset files, fifteen tenant tables: 4 shared (`sync_terminal`, `sync_item`, `sync_gap`, `sync_alert`) and 11 own (`relay_item`, `relay_confirmation`, `relay_cloud_mark`, `k4_page`, `k4_state`, `suspended_sale`, `suspended_sale_claim`, `lan_device_key`, `operator_snapshot_cache`, `device_revocation`, `jwks_cache`; the last holds one row per tenant, the tenant of this server). Detail in capability `branch-server-database`. Role `pos_branch_app`, database `pos_branch` (E3 initdb). Every table is tenant scoped with forced RLS even though a branch holds one tenant, because the shared isolation harness and the shared DDL assume it, and it protects against a wrong tenant in a token.
Migrations and the changelog check run through the root scripts `db:migrate` and `check:service-changelogs`, which E3 extended to `pos_branch` and `services/branch-server` (A-21); this change writes no `db-migrate.sh` and no changelog checker. The database tests of this change remain (layout, tables, RLS, constraints, parity, idempotent migrate, rollback of the last changeset). Appliance migration (who runs Liquibase on the store host) is a Phase 3 deployment decision (OQ-P15-6).

## D12. Shared DDL copy

`db/changelog/core/000{1..4}-*.sql` are byte copies of P12's `services/sync/db/changelog/core/000{1..4}-*.sql` with three textual replacements (`pos_sync_app` to `pos_branch_app`, the Liquibase placeholder `${appRole}` to `pos_branch_app`, `${migratorRole}` to `pos_migrator`; the P12 files now use the two placeholders and the branch master of E3, which this change does not edit, defines none). `tests/shared-ddl-parity.test.ts` reads `../sync/db/changelog/core/` and fails on any difference after that single replacement (finding F-4 of P12). The copy step is a documented script `services/branch-server/scripts/copy-shared-ddl.mjs`.

## D13. Findings: needed but not in a frozen input

| # | Finding | Resolution |
|---|---|---|
| F-1 | Resolved by S-1 amendment A-1 (E1 D13 item 6): LAN servers verify with a registered key; the route is `PUT /lan/v1/device-keys/self` with body `{devicePublicKey}` and 422 `DEVICE_KEY_MISMATCH` (D4). The terminal side is P04 `registerLanKey` and `recoverLanAuth` (A-2). | None left. The number F-1 is kept. |
| F-2 | `architecture.md` D-5 (replica regenerated with `contentHashOf`) conflicts with E4 `ReplicaRecord` (no `seq`, no commit group) and with K4 page integrity. | D9 page relay. Recorded for the architect (OQ-P15-1). |
| F-3 | `architecture.md` lists P03 as a dependency, an unfrozen group A change. | Not imported. Only `vendor/k4` is used; the K4 rules are re-implemented minimally (verify hash, follow reset, 426) and checked by the K4 mock client. Duplicated rule logic is flagged for a later extraction. |
| F-4 | The terminal credential record of E4 holds `lanServerPin` but not the LAN base URL, and no S-1 change says how the terminal learns the URL or finds the server. | D5 states the URL is a terminal setting entered with the pin at enrolment (OQ-E1-12). P04 must keep it. Raised to the orchestrator. |
| F-5 | Resolved by S-1 amendment A-21: E3 created the branch master and `ranges.json` and extended the root `db:migrate` and `check:service-changelogs`; `check:image` stays plain HTTP (`auto` mode, D1). | D11. This change has no migrate or checker script. |
| F-6 | P12 must offer role `BRANCH`, ports for ack levels and recall, an `expGraceSeconds` option and a persistent key set store. | Added to P12 as the requirement "Receiver and verifier extension points". |
| F-7 | Resolved by S-1 amendment A-20: the K2 fixtures are `vendor/k2/`, copied by the orchestrator at the end of wave 0 (gate W0). | Tests read `vendor/k2/`; if it still holds only `PENDING` the builder stops and reports, golden tests are never `todo`. |
| F-8 | The provisioning interface that delivers the identity file (MFL M12) is later. | D6 fixes the file as the interface and the permissions rule. |
| F-10 | P12 offered `onAccepted` for items but no hook inside the confirmation transaction of route 4. | DECIDED 2026-12-23 by the user: P12 gains `onConfirmed(tx, confirmation)` (change `pos-sync-ingest-service`, task 5.5a) and the relay row is written in the same transaction; no separate transaction, no resend trick. |
| F-11 | The image build fetched `esbuild@0.28.1` with `npx --yes` at build time: no lockfile integrity check (found by the run 2 and 3 reports). | DECIDED 2026-12-23 by the user: pin `esbuild` as a dependency of `services/branch-server` (exact version, recorded with its integrity in `package-lock.json`) and make the Dockerfile run the locked copy, with no `npx --yes` and no network fetch of the bundler (task 1.6). |
| F-9 | The LAN proof `htu` is "path and query"; E1 does not say whether it is the original or the decoded form. | The raw `request-target` as received (`req.originalUrl`), no normalisation. |

## Open questions (defaults used)

| Id | Question | Default taken |
|---|---|---|
| OQ-P15-1 | Replica regenerated versus page relay | Page relay (D9) |
| OQ-P15-2 | TLS mode and browser origins | `auto` default, `LAN_CORS_ORIGINS` empty |
| OQ-P15-3 | Where the device key is registered | Resolved by A-1: `PUT /lan/v1/device-keys/self`, body `{devicePublicKey}` |
| OQ-P15-4 | Cloud mark in the answer | `max(own, cloud)` best effort, 1,500 ms |
| OQ-P15-5 | Retention of K4 pages (168 h) and relay rows (30 days) | Defaults, UNCONFIRMED against disk size of the branch hardware (PoC-1 open) |
| OQ-P15-6 | Who runs migrations on the appliance | Phase 3 bundle |

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Branch DB lost | Level-1 acknowledged sales not yet relayed are lost | The terminal keeps a sale until level 2 (doc 3 6.5 rule 7); the high-water mark of the cloud and the counter recovery rule cover restore; backup is Phase 3 |
| Clock drift above 60 s | Every LAN request refused | Warning at 5 s, offset in the heartbeat (P17), visible in the report |
| Page cache miss while the master is down | Terminal cannot catch up | Stated consequence; replica of the terminal keeps selling |
| Identity file leak | Impersonation of the store | Mode 0600, non-extractable import, never in image or logs, device key bound credential revocable by ADMIN |
| Wrong `htu` normalisation | Valid terminals refused | Raw request target, fixture test with encoded characters |
