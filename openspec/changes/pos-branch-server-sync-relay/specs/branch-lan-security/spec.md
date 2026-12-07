# Capability: branch-lan-security

Transport and caller authentication of the branch server on the store LAN. Implements `pos-device-credential-k2-extension` D13 inside `services/branch-server`. Design D1 to D5. Test tokens come from `signTestToken` of `cloud-kit` and the golden fixtures of E1; proofs are made by a test helper with a P-256 key generated at run time.

## ADDED Requirements

### Requirement: TLS modes and the pin
`main.ts` SHALL start `https.createServer` with `minVersion` `TLSv1.2` and no `requestCert` when `BRANCH_TLS_MODE` is `auto` and both `BRANCH_TLS_CERT_FILE` and `BRANCH_TLS_KEY_FILE` are readable; SHALL start plain HTTP with only `GET /healthz` mounted when mode is `auto` and neither variable is set; SHALL exit naming the variable when mode is `required` and a file is missing; and SHALL refuse mode `off` when `NODE_ENV` is `production`. It SHALL print one line `pin-sha256=<43 characters>` at start, where the value is the base64url (no padding) SHA-256 of the certificate's SPKI DER.

#### Scenario: Pin of a known certificate
- **WHEN** the test makes a certificate with `openssl`, computes the pin with `print-pin`, and computes it independently with `openssl x509 -pubkey | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64` converted to base64url without padding
- **THEN** the two values SHALL be equal and have 43 characters

#### Scenario: Client with the right pin connects, with another pin refuses
- **WHEN** a test client connects to the TLS server and checks the server certificate's SPKI pin first against the right value, then against a pin of another certificate
- **THEN** the first connection SHALL complete a request to `/healthz` and the second SHALL be refused by the client before any request is sent

#### Scenario: Plain mode serves only health
- **WHEN** the server starts with no TLS variables and mode `auto`, and the test requests `/healthz` and `/sync/v1/uploads`
- **THEN** `/healthz` SHALL answer 200 and the second SHALL answer 404

#### Scenario: Required mode without files
- **WHEN** mode is `required` and `BRANCH_TLS_KEY_FILE` points to a missing file
- **THEN** the process SHALL exit with a message that names `BRANCH_TLS_KEY_FILE` and prints no path content

#### Scenario: Off refused in production
- **WHEN** `BRANCH_TLS_MODE=off` and `NODE_ENV=production`
- **THEN** the process SHALL exit with a message naming `BRANCH_TLS_MODE`

#### Scenario: No client certificate option
- **WHEN** the test greps `services/branch-server/src` for `requestCert`, `rejectUnauthorized` and `ca:`
- **THEN** it SHALL find 0 matches (the E3 rule stays)

#### Scenario: Server file is unchanged
- **WHEN** the test compares `src/server.ts` and `src/http/neutral.ts` with their E3 hashes recorded in the test
- **THEN** both SHALL be equal

### Requirement: Authentication chain with one uniform answer
Every route except `GET /healthz` SHALL pass the seven steps of design D3 in order and SHALL answer every failure with status 401, the body `{"error":{"code":"UNAUTHENTICATED","message":"Authentication failed"}}` and identical headers. The failure reason code (one of 14) SHALL be logged and never returned. The caller SHALL be `CallerContext` with `nodeId` equal to `sub`; a token with `node_type` `branch_server` SHALL be refused on every LAN route.

#### Scenario: Valid terminal request
- **WHEN** a terminal with a registered key sends `POST /sync/v1/uploads/status` with a valid token and a valid proof (`htm` POST, `htu` the path, `bh` of the body, `ath` of the token, `iat` now)
- **THEN** the answer SHALL not be 401

#### Scenario: Uniform failures
- **WHEN** 12 requests fail respectively for: no token, no proof, a token signed by an unknown key, an expired token beyond grace, a token of another store, a revoked device, an unregistered key, a malformed proof, a stale proof, a proof for another path, a wrong signature, a replayed `jti`
- **THEN** all 12 answers SHALL have the same status, body and header names, and the 12 log lines SHALL carry 12 different reason codes from the list and no token or proof text

#### Scenario: Proof binding
- **WHEN** a valid proof for `GET /v1/stores/S1/feed/head` is reused on `GET /v1/stores/S1/changes`, or a proof for a body A is used with a body B, or a proof is used with another token
- **THEN** each SHALL be refused with reason `PROOF_BINDING`

#### Scenario: Stale and future proofs
- **WHEN** the proof `iat` is 61 s before and 61 s after the server clock, and then 59 s before and 59 s after
- **THEN** the first two SHALL be refused `PROOF_STALE` and the last two accepted

#### Scenario: Replay
- **WHEN** the same valid request (same proof, same `jti`) is sent twice within 60 s
- **THEN** the first SHALL pass and the second SHALL be refused `PROOF_REPLAY`

#### Scenario: Replay memory is bounded
- **WHEN** 50,000 distinct valid proofs arrive within 300 s and one more follows
- **THEN** the 50,001st SHALL be refused `THROTTLED` and after 300 s requests SHALL be accepted again

#### Scenario: Wrong proof type
- **WHEN** an exchange proof (`typ` `k2-device-pop+jwt`, `aud` `cc-suit-device-token`) is sent as `X-Device-Proof`
- **THEN** it SHALL be refused `PROOF_MALFORMED`

#### Scenario: Proof key is not the token's key
- **WHEN** a proof is signed by a second key whose thumbprint differs from `cnf.jkt` while the registered key is the first
- **THEN** it SHALL be refused `PROOF_SIGNATURE`

#### Scenario: Branch token on the LAN
- **WHEN** a `branch_server` token with a valid proof calls a LAN route
- **THEN** it SHALL be refused

### Requirement: Token grace for a store without a cloud link
The verifier SHALL accept a token while `now < exp + LAN_TOKEN_GRACE_SECONDS` and SHALL read the value from configuration with default 86,400 and accepted range 0 to 604,800 (the loader refuses a value outside the range naming the variable). `nbf` SHALL hold with a skew of 60 seconds and no grace.

#### Scenario: Boundary with the defaults
- **WHEN** a token has `exp` 1893456600 and the clock is at 1893542999, 1893543000 and 1893543001
- **THEN** the first SHALL be accepted and the other two refused `TOKEN_EXPIRED`

#### Scenario: Zero grace
- **WHEN** `LAN_TOKEN_GRACE_SECONDS` is 0 and the token expired 1 s ago
- **THEN** it SHALL be refused

#### Scenario: Out-of-range configuration
- **WHEN** the value is 604,801 or `-1` or `abc`
- **THEN** the loader SHALL fail naming `LAN_TOKEN_GRACE_SECONDS` and not echoing the value

### Requirement: Device key registration
`PUT /lan/v1/device-keys/self` SHALL accept a closed body `{devicePublicKey}` (E1 D13 item 6, amendment A-1; the member name of E7b `registerDevice`) holding exactly the members `kty` `EC`, `crv` `P-256`, `x`, `y` (each 43 base64url characters) in at most 1,024 bytes, SHALL authenticate with the chain of D3 using the body key at step 4, SHALL require the RFC 7638 thumbprint of the body key (computed with `jose`) to equal `cnf.jkt` (422 `DEVICE_KEY_MISMATCH`), SHALL refuse any extra member and in particular `d` (422 `DEVICE_KEY_REJECTED`, value not logged), and SHALL store the key once per `(tenant_id, jkt)` answering 200, idempotently.

#### Scenario: First registration then use
- **WHEN** a terminal with a valid token and no registered key registers its key and then sends a sync request
- **THEN** the registration SHALL answer 200, `lan_device_key` SHALL hold 1 row and the sync request SHALL pass authentication

#### Scenario: Before registration
- **WHEN** the same terminal sends a sync request first
- **THEN** it SHALL be refused with the uniform 401 body identical to every other failure, and the log SHALL carry the internal reason `KEY_UNKNOWN`

#### Scenario: Old member name
- **WHEN** the body is `{"publicKey":{...}}` with a valid key
- **THEN** the answer SHALL be 400 `INVALID_REQUEST` (closed body, member `devicePublicKey` required) and no row SHALL be written

#### Scenario: Thumbprint mismatch
- **WHEN** the body key is a different P-256 key
- **THEN** the answer SHALL be 422 `DEVICE_KEY_MISMATCH` and no row SHALL be written

#### Scenario: Private member
- **WHEN** the body key has a member `d`
- **THEN** the answer SHALL be 422 `DEVICE_KEY_REJECTED` and the log SHALL not contain the member value

#### Scenario: Idempotent
- **WHEN** the registration is sent twice
- **THEN** both answers SHALL be 200 and 1 row SHALL exist

### Requirement: Revocation list
The verifier SHALL refuse a token of `(sub, node_type)` whose `generation` is at most the `generation` of a non-lifted entry of `device_revocation`, SHALL read the list from the database at most once per second (in-memory cache), and the refresh of the list (design D10) SHALL delete the `lan_device_key` rows of revoked nodes.

#### Scenario: Listed generation refused, newer generation accepted
- **WHEN** an entry `{nodeId: T1, generation: 3}` exists and tokens of `T1` with generation 3 and 4 are used
- **THEN** generation 3 SHALL be refused `DEVICE_REVOKED` and generation 4 SHALL pass

#### Scenario: Lifted entry
- **WHEN** the entry is lifted and the list refreshed
- **THEN** generation 3 SHALL pass again if its key is registered

#### Scenario: Refusal within one poll
- **WHEN** the cloud entry is created, the puller runs once with `CONFIG_POLL_SECONDS` 30 and the cache of 1 s expires
- **THEN** the next request of the device SHALL be refused, and the test SHALL assert that no request is refused before the puller ran

#### Scenario: Revoked device loses its key
- **WHEN** the refresh adds an entry for `T1`
- **THEN** `lan_device_key` SHALL hold 0 rows for `T1`

### Requirement: Log and error hygiene
No log line, error body or metric of the LAN layer SHALL contain a token, a proof, a JWK member `d`, a certificate or key file content, or a request body.

#### Scenario: Scan
- **WHEN** the 12 failure cases and a successful request run with log level `debug` and the log is scanned for the token text, the proof text and the private key text
- **THEN** 0 matches SHALL be found

### Requirement: Origin allow-list for browser terminals
The server SHALL answer a CORS preflight (`OPTIONS`) and add CORS headers only for origins listed in `LAN_CORS_ORIGINS` (comma list of exact origins, empty by default, no wildcard accepted by the loader). For a listed origin it SHALL answer with `Access-Control-Allow-Origin` equal to that origin, `Vary: Origin`, `Access-Control-Allow-Methods: GET, POST, PUT, OPTIONS`, `Access-Control-Allow-Headers: Authorization, Content-Type, X-Device-Proof, X-Sync-Api-Version, X-Feed-Max-Schema-Version, If-None-Match`, `Access-Control-Expose-Headers: ETag, Retry-After, X-Branch-Cloud-Link, X-K9-Clock-Basis, X-Feed-Relay, X-Sync-Max-Api-Version, X-Sync-Max-Batch-Items, X-Sync-Max-Batch-Bytes`, `Access-Control-Max-Age: 600`, and no `Access-Control-Allow-Credentials`. A preflight SHALL carry no authentication and SHALL return no data. An unlisted origin SHALL get no CORS header. A native client sends no `Origin` and is unaffected.

#### Scenario: Listed origin
- **WHEN** `LAN_CORS_ORIGINS` is `http://localhost:4203` and a preflight for `PUT /lan/v1/device-keys/self` arrives with that origin
- **THEN** the answer SHALL be 204 with the headers above and no body, and the authenticated request that follows SHALL also carry `Access-Control-Allow-Origin`

#### Scenario: Unlisted origin
- **WHEN** the origin is `https://evil.example`
- **THEN** the preflight answer SHALL carry no `Access-Control-Allow-Origin` and the real request SHALL still need authentication

#### Scenario: Wildcard refused
- **WHEN** `LAN_CORS_ORIGINS` is `*`
- **THEN** the loader SHALL fail naming `LAN_CORS_ORIGINS`

#### Scenario: Default is closed
- **WHEN** the variable is not set and a preflight arrives
- **THEN** no CORS header SHALL be sent
