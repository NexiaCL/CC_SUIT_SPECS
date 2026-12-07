# Capability: device-auth-tokens-and-proofs

`pos-core/src/identity/device-auth.ts`, `jws.ts`. Token exchange, memory cache, refresh, failure classes, cloud and LAN headers. Design D5. Contracts: E1 D3, D5, D6, D13. This change is the single owner of `DeviceAuth` and `lanHeaders` (amendment A-2); `fetch` is of type `FetchLike`, the alias of `HttpPort['fetch']` (amendment A-8).

## ADDED Requirements

### Requirement: The exchange proof matches the contract
The exchange proof SHALL be a compact JWS with header exactly `{"alg":"ES256","typ":"k2-device-pop+jwt"}`, payload exactly `aud` `cc-suit-device-token`, `iat`, `jti` (a UUID v4 from `SecureRandomPort`) and `ath` (base64url SHA-256 of the credential string), signed with the device key in the 64-byte P1363 form, and the request SHALL be `POST {adminBaseUrl}/device/v1/tokens` with the closed body `{credential, proof}`.

#### Scenario: Golden shape
- **WHEN** the proof is built for the example credential and the example key of `vendor/k2/contracts/k2/examples/device-token-request.json` at its `iat`
- **THEN** the decoded header and payload SHALL equal the fixture's, the signature SHALL have 64 bytes, and it SHALL verify with the fixture's public JWK through WebCrypto ES256

#### Scenario: Fixture verifies with our verifier
- **WHEN** the compact proof stored in the fixture is checked with the same WebCrypto routine
- **THEN** it SHALL verify, which proves the routine

#### Scenario: Body is closed
- **WHEN** the request body is parsed
- **THEN** it SHALL have exactly the keys `credential` and `proof` and be under 4,096 bytes

#### Scenario: No key in the proof
- **WHEN** the header is inspected
- **THEN** it SHALL have exactly `alg` and `typ`, with no `jwk`, `kid` or `crit`

#### Scenario: Missing fixture
- **WHEN** `vendor/k2/PENDING` exists or `vendor/k2/contracts/k2/examples/device-token-request.json` is absent (the orchestrator copy of amendment A-20 has not run)
- **THEN** the fixture tests SHALL fail with a message naming `vendor/k2`, and the build task 0.3 SHALL stop and report instead of skipping

### Requirement: The token lives in memory and refreshes at 80 percent
The access token SHALL be kept in memory only, SHALL be renewed after 80 percent of `expires_in` (480 s of 600 s) or when less than 60 s remain at a call, and concurrent calls SHALL share one exchange.

#### Scenario: Refresh time
- **WHEN** the clock advances 479 s and then 481 s after an exchange with `expires_in` 600
- **THEN** the first `accessToken()` SHALL make no request and the second SHALL make one

#### Scenario: Single flight
- **WHEN** 50 `accessToken()` calls start together
- **THEN** exactly 1 exchange request SHALL be made and all 50 SHALL get the same token

#### Scenario: Not persisted
- **WHEN** a full run ends
- **THEN** no storage value, repository record or log call SHALL contain the token or a proof

### Requirement: Failure classes
`DeviceAuth` SHALL classify exchange failures as: `TRANSIENT` for status 0, timeout, 408, 425, 429, 500, 502, 503, 504 (retry after `fullJitterDelayMs` and `RETRY_POLICY` imported from `@cc-suit/sync-core`: base 1,000 ms, factor 2, cap 300,000 ms, `Retry-After` honoured; no copy of the helper in this change); clock correction and one immediate retry for 401 `DEVICE_PROOF_STALE` with a `Date` header, then `CLOCK_WRONG`; `CREDENTIAL_REJECTED` for 401 `DEVICE_CREDENTIAL_INVALID`; `REVOKED` for `DEVICE_CREDENTIAL_REVOKED`; `CREDENTIAL_EXPIRED` for `DEVICE_CREDENTIAL_EXPIRED`; `TENANT_BLOCKED` for 403 `TENANT_SUSPENDED` and `TENANT_NOT_ACTIVE`; `DEFECT` for other 4xx. The four terminal classes SHALL stop retrying.

#### Scenario: Backoff ceilings
- **WHEN** the ten attempts after a series of 503 answers are computed with the random source fixed at its maximum
- **THEN** the delay ceilings SHALL be those of `fullJitterDelayMs` of `@cc-suit/sync-core`: 1,000; 2,000; 4,000; 8,000; 16,000; 32,000; 64,000; 128,000; 256,000; 300,000 ms and a success SHALL reset the series

#### Scenario: No copy of the backoff
- **WHEN** a static test reads `packages/pos-core/src/identity/**`
- **THEN** `fullJitterDelayMs` and `RETRY_POLICY` SHALL be imported from `@cc-suit/sync-core` and no file of the folder SHALL define a function or constant of those names or the literal `60000` as a backoff cap

#### Scenario: Clock too far off
- **WHEN** the first answer is 401 `DEVICE_PROOF_STALE` with a `Date` header 3 minutes ahead
- **THEN** one immediate retry SHALL use `iat` corrected by the offset, and with a success the state SHALL be `OK`; a second stale answer SHALL give `CLOCK_WRONG`

#### Scenario: Terminal classes
- **WHEN** the answers are the four terminal classes
- **THEN** no further exchange SHALL be attempted until `warmUp()` or a re-enrolment is called

#### Scenario: Uniform invalid
- **WHEN** the exchange answers 401 `DEVICE_CREDENTIAL_INVALID`
- **THEN** the state SHALL be `CREDENTIAL_REJECTED` and the message SHALL not say whether the credential, the proof or a replay was the cause

### Requirement: The token is checked against the stored key binding, and the record is never written
The enrolment answer carries `generation` (amendment A-11), so `DeviceAuth` SHALL NOT reconcile the generation from a token and SHALL NOT write the credential record. A `cnf.jkt` in the first token of a session that differs from the stored `deviceKeyJkt` SHALL set the state `KEY_MISMATCH`.

#### Scenario: Generation in the token differs
- **WHEN** the record holds generation 2 from the enrolment answer and the token says 3
- **THEN** the record SHALL still read 2 and no `credentials.put` SHALL have been called by `DeviceAuth`

#### Scenario: Key mismatch
- **WHEN** the token's `cnf.jkt` is another value
- **THEN** the state SHALL be `KEY_MISMATCH` and the record SHALL not change

### Requirement: Cloud and LAN headers
`cloudHeaders()` SHALL return `Authorization: Bearer <token>`. `lanHeaders({method, pathAndQuery, body})` SHALL return the bearer header and `X-Device-Proof`, a compact JWS with header exactly `{"alg":"ES256","typ":"k2-device-lan-pop+jwt"}` and payload exactly `aud` `cc-suit-device-lan`, `iat`, `jti`, `ath` (base64url SHA-256 of the access token string), `htm` (upper-case method), `htu` (path and query as sent) and `bh` (base64url SHA-256 of the body bytes), with a new `jti` for every call.

#### Scenario: Golden LAN proof
- **WHEN** the proof is built for the fixed request of `vendor/k2/contracts/k2/examples/device-lan-proof.json`
- **THEN** with `iat` and `jti` supplied by the injected clock and random source set to the fixture's values, the decoded header and payload SHALL equal the fixture's, and the signature SHALL verify with the fixture's public JWK

#### Scenario: Empty body hash
- **WHEN** the body is empty
- **THEN** `bh` SHALL be `47DEQpj8HBSa-_TImW-5JCeuQeRkm5NMpJWZG3hSuFU`

#### Scenario: Different requests, different proofs
- **WHEN** two calls are made for `GET /v1/stores/s/changes?cursor=a` and `?cursor=b`
- **THEN** `htu` SHALL differ, `jti` SHALL differ, and neither proof SHALL verify for the other request's `htu`

#### Scenario: LAN grace
- **WHEN** the issuer is unreachable and the last token expired 3,600 s ago
- **THEN** `lanHeaders` SHALL still return headers with the last token, and 86,401 s after expiry it SHALL return the failure `TOKEN_EXPIRED_BEYOND_GRACE`

#### Scenario: No token available
- **WHEN** no token was ever obtained and the issuer is unreachable
- **THEN** both header functions SHALL return a failure and no header

### Requirement: The authorizer hook
`authorizer('CLOUD')` and `authorizer('LAN')` SHALL return functions of the shape the replica transport expects (the `authorize` hook of `pos-sync-replica-client`: `{method, pathAndQuery, bodyBytes}` to a header record), delegating to `cloudHeaders` and `lanHeaders`, and SHALL throw `AUTH_UNAVAILABLE` when no headers can be made. This hook is the whole of what P03 needs; P03 builds no LAN proof (amendment A-2).

#### Scenario: Plug into the replica transport
- **WHEN** the authorizer is passed to `createHttpFeedTransport`
- **THEN** every request SHALL carry the headers, and on `AUTH_UNAVAILABLE` the transport SHALL report `AUTH_REQUIRED` to the client
