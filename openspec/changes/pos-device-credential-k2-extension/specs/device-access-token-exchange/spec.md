# Capability: device-access-token-exchange

Repo `CC_SUIT_ADMIN`. `POST /device/v1/tokens`: the device presents its credential and a proof of possession and gets a
short-lived K2 access token. Claims, lifetime, errors, the revocation bound, JWKS publication and token confusion.
Design D3 and D5 to D8.

## ADDED Requirements

### Requirement: Exchange a credential and a proof for an access token
`POST /device/v1/tokens` SHALL answer 200 with a device access token when the credential is active and not expired, the
proof is valid, and the tenant is active.

#### Scenario: A terminal gets a token
- **WHEN** a terminal posts its credential and a fresh proof signed with the device key
- **THEN** the answer SHALL be 200 with `Cache-Control: no-store` and the body `{ access_token, token_type: "Bearer", expires_in: 600 }` (default configuration)
- **AND** the token SHALL verify against the published JWKS with header `{ alg: RS256, typ: JWT, kid }` and its payload SHALL validate against `access-token-claims.v1.schema.json`

#### Scenario: Claims of a terminal token
- **WHEN** the payload of the token of terminal T, store S, tenant X, credential generation 3 is decoded
- **THEN** it SHALL have `iss` equal to `ISSUER_NAME`, `sub` T, `aud` `cc-suite`, `nbf` equal to `iat`, `exp` equal to `iat + 600`, `ver` 1, `roles` `["terminal"]`, `tenant_id` X, `store_id` S, `node_type` `terminal`, `scopes` `[{store S},{terminal T}]`, `generation` 3, `cnf.jkt` equal to the stored thumbprint, and no other member

#### Scenario: Claims of a branch server token
- **WHEN** the payload of the token of branch server B in store S is decoded
- **THEN** `sub` SHALL be B, `roles` `["branch-relay"]`, `node_type` `branch_server`, `scopes` exactly `[{store S}]`

#### Scenario: Lifetime is configured and bounded
- **WHEN** `DEVICE_ACCESS_TOKEN_TTL_SECONDS` is 299, 901, or larger than `ACCESS_TOKEN_TTL_SECONDS`
- **THEN** the configuration loader SHALL fail naming the variable, and 300, 600 and 900 (not above `ACCESS_TOKEN_TTL_SECONDS`) SHALL load

### Requirement: Proof of possession
The proof SHALL be a JWS with header exactly `alg` `ES256` and `typ` `k2-device-pop+jwt`, payload exactly `aud`
`cc-suit-device-token`, `iat`, `jti` (uuid) and `ath` (base64url SHA-256 of the credential string), signed with the key
stored for the credential. The unit SHALL verify it against the stored key only.

#### Scenario: Valid proof
- **WHEN** the golden proof of `examples/device-token-request.json` is verified at its `iat`
- **THEN** it SHALL be accepted

#### Scenario: Each defect is refused with the same answer
- **WHEN** the proof has a different `alg`, a `jwk`, `kid` or `crit` header member, an extra payload member, a wrong `aud`, an `ath` of another credential, a signature of another key, a truncated signature, or is not three base64url parts
- **THEN** the answer SHALL be 401 `DEVICE_CREDENTIAL_INVALID` with the same status, body and headers as an unknown credential

#### Scenario: A key embedded in the proof is ignored
- **WHEN** the proof header carries a `jwk` of another key and is signed with that key
- **THEN** the answer SHALL be 401 `DEVICE_CREDENTIAL_INVALID` because only the stored key counts

#### Scenario: Replay
- **WHEN** the same valid proof is posted twice, the second time 5 s later, or twice at the same moment
- **THEN** exactly one request SHALL answer 200 and the other SHALL answer 401 `DEVICE_CREDENTIAL_INVALID`

#### Scenario: Stale or future proof
- **WHEN** the proof `iat` is 61 s before or after the clock of the unit, with a valid signature
- **THEN** the answer SHALL be 401 `DEVICE_PROOF_STALE` with a `Date` header, and a proof 60 s off SHALL be accepted

#### Scenario: Replay table is pruned
- **WHEN** an exchange succeeds for a credential that has rows older than 300 s in `device_proof_seen`
- **THEN** those rows SHALL be deleted in the same transaction and the new row SHALL remain

### Requirement: Order of checks and what each answer reveals
The unit SHALL check, in order: body size and shape; credential format; credential row by hash; proof; proof age;
revoked or expired; tenant state; replay. It SHALL reveal revoked, expired, stale and tenant state only after the proof
was verified.

#### Scenario: Unknown, malformed and wrong-secret credentials look alike
- **WHEN** the credential is malformed, has an unknown tenant prefix, has a known prefix and a wrong random part, or has a right random part with a wrong proof
- **THEN** every answer SHALL be 401 `DEVICE_CREDENTIAL_INVALID` with an identical body and headers

#### Scenario: Revoked credential with a valid proof
- **WHEN** the credential was revoked and the proof is valid
- **THEN** the answer SHALL be 401 `DEVICE_CREDENTIAL_REVOKED` and no token SHALL be issued

#### Scenario: Revoked credential with an invalid proof
- **WHEN** the credential was revoked and the proof is invalid
- **THEN** the answer SHALL be 401 `DEVICE_CREDENTIAL_INVALID`

#### Scenario: Expired credential
- **WHEN** `expires_at` is not after the clock and the proof is valid
- **THEN** the answer SHALL be 401 `DEVICE_CREDENTIAL_EXPIRED`; at one second before `expires_at` the exchange SHALL succeed

#### Scenario: Tenant not active
- **WHEN** the tenant is `suspended` and the proof is valid, and again when it is not `active` for another reason
- **THEN** the answers SHALL be 403 `TENANT_SUSPENDED` and 403 `TENANT_NOT_ACTIVE`, and after reinstatement the same credential SHALL exchange again

#### Scenario: Body limits
- **WHEN** the body is larger than 4,096 bytes, is not JSON, or has an unknown or missing member
- **THEN** the answers SHALL be 413 and 422 `VALIDATION_FAILED`, and no database connection SHALL be opened

#### Scenario: No secret in logs
- **WHEN** the route tests run with log capture over success and every refusal
- **THEN** no log line, error message or audit record SHALL contain the credential, the proof or the access token

### Requirement: Revocation bound
After a revoke or a newer issue is committed, the unit SHALL issue no new token for the old credential, and a token
issued before SHALL expire at its `exp`, at most `DEVICE_ACCESS_TOKEN_TTL_SECONDS` plus the duration of one request after
the commit. Verifiers SHALL check `exp` without skew.

#### Scenario: Exchange after revoke
- **WHEN** a credential is revoked and the device exchanges at once
- **THEN** the answer SHALL be 401 `DEVICE_CREDENTIAL_REVOKED`

#### Scenario: Exchange after supersede
- **WHEN** the node is issued a new credential and the device exchanges with the old one
- **THEN** the answer SHALL be 401 `DEVICE_CREDENTIAL_REVOKED` and the new credential SHALL exchange with `generation` increased by one

#### Scenario: Token in flight (R-6)
- **WHEN** with a fake clock and a barrier an exchange has read the active row at t - 1 s, the revoke commits at t, the barrier releases and the token is signed at t + 2 s (so `exp` = t + 602 s), and a verifier is asked at t + 601 s, t + 602 s and t + 603 s
- **THEN** the token SHALL verify at t + 601 s and SHALL be refused as expired at t + 602 s and t + 603 s, an exchange started at t + 1 s SHALL answer 401 `DEVICE_CREDENTIAL_REVOKED`, and the test SHALL assert `exp - t` equals 600 s plus the barrier delay and never more

#### Scenario: Bound is stated in the documents
- **WHEN** `docs/contracts.md` and `docs/api.md` of ADMIN are read after the change
- **THEN** both SHALL state the bound with the defaults (600 s) and the maximum (900 s) and the K9 generation check as the stricter path

### Requirement: JWKS publication and rotation
`GET /.well-known/jwks.json` SHALL keep publishing the `active` and `retiring` public keys with `Cache-Control: public,
max-age=300`, and device tokens SHALL verify against it through a rotation.

#### Scenario: Rotation during a token lifetime
- **WHEN** a device token is signed by key `k1`, the keys rotate so `k2` is active and `k1` retiring, and the token is verified against the fetched set
- **THEN** it SHALL verify until `exp`, and `retireKeys` SHALL NOT retire `k1` before `device TTL + JWKS max-age` has passed

#### Scenario: Credentials survive rotation
- **WHEN** the keys rotate twice
- **THEN** every `active` device credential SHALL still exchange for a token signed by the new active key

#### Scenario: The set is the one that is published as the example
- **WHEN** `examples/jwks.json` is validated against `jwks.v1.schema.json`
- **THEN** it SHALL pass, every `n` SHALL decode to an RSA modulus of at least 2,048 bits, and the golden tokens SHALL verify against it (replacing the present filler values)

### Requirement: Device tokens are not user tokens
A token with `node_type` SHALL be refused by every user and staff route of ADMIN, and a token without `node_type` SHALL
never be accepted as a device token.

#### Scenario: Device token on a tenant route
- **WHEN** a valid terminal token is sent to `GET /tenant/self` and to `GET /tenant/self/entitlements`
- **THEN** both SHALL answer 401 `UNAUTHENTICATED`

#### Scenario: Device token on a staff route
- **WHEN** a valid device token is sent to `GET /platform/tenants`
- **THEN** it SHALL answer 401 (audience mismatch already refuses it; the test pins it)

#### Scenario: Existing tokens are unchanged
- **WHEN** the existing tenant and staff token tests of `src/tokens/token-service.test.ts` run
- **THEN** they SHALL pass unchanged and the issued tenant and staff payloads SHALL still validate against the extended schema
