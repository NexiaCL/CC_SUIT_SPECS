# Capability: local-lan-authentication

`services/local-instance/src/auth/` and `src/devices/`. E1 D13 literally; fixtures from `vendor/k2/` (E6 mechanism, orchestrator copy at the end of wave 0, S-1 amendment A-20). The registered device key source is `registerDevice` (S-1 amendment A-1). Detail in `design.md` D3. No LAN certificate, no store CA, no mutual TLS.

## ADDED Requirements

### Requirement: Token and proof are both required and bound
A LAN request SHALL carry a K2 device access token and a proof whose header is exactly `{"alg":"ES256","typ":"k2-device-lan-pop+jwt"}` and whose payload has exactly `aud` `cc-suit-device-lan`, `iat`, `jti`, `ath`, `htm`, `htu`, `bh`. The proof SHALL be checked with the registered key of the terminal and bound to the token hash, method, path with query and body hash.

#### Scenario: Golden request
- **WHEN** the golden terminal token, key and proof of `vendor/k2/` are replayed against a registered terminal inside the clock window
- **THEN** the request SHALL be accepted

#### Scenario: Each binding fails alone
- **WHEN** one request is sent in each variant: `ath` of another token; `htm` `GET` for a `POST`; `htu` of another path; `bh` of another body; `aud` `cc-suite`; `typ` of the exchange proof; `iat` 61 seconds old; reused `jti`; signature of another key; DER signature
- **THEN** each SHALL answer 401 `UNAUTHENTICATED` with the same body bytes (apart from the correlation id)

#### Scenario: Registration pinning
- **WHEN** the proof key's thumbprint equals `cnf.jkt` but no active registration holds that thumbprint, or the registration is revoked
- **THEN** the answer SHALL be 401, and after `revokeDeviceRegistration` the next request SHALL fail at once (no token expiry wait)

#### Scenario: Token grace
- **WHEN** the token is 3,600 seconds past `exp` with the default grace of 86,400, and then 86,401 seconds past
- **THEN** the first SHALL pass and the second SHALL fail

#### Scenario: Wrong store
- **WHEN** the token's `store_id` differs from the instance's store
- **THEN** the answer SHALL be 401 on `/fiscal/v1/` routes and 403 `SCOPE_VIOLATION` on `registerDevice`

#### Scenario: Replay memory
- **WHEN** 100,000 distinct `jti` values are live and one more request arrives
- **THEN** it SHALL answer 429 `RATE_LIMITED` and no live entry SHALL be evicted

#### Scenario: No log of secrets
- **WHEN** all variants run with a recording logger
- **THEN** no string SHALL contain a token, a proof or a JWK member

### Requirement: Device registration by one-time code
`issueRegistrationCode` SHALL return a 12-character code (alphabet of 31, three groups of four, 59.5 bits) once, valid 900 seconds by default, bound to a terminal id, stored only as an HMAC. `registerDevice` SHALL apply the checks in the order of `design.md` D3 and SHALL answer one status, code and message for every invalid code.

#### Scenario: Happy path
- **WHEN** an administrator issues a code for terminal T and T registers with its token, key and the code
- **THEN** the answer SHALL be 201 `DeviceRegistration` with `state` `active`, `expiresAt` 604,800 seconds after `registeredAt`, `renewAfter` 483,840 seconds after, and no certificate in the body

#### Scenario: Uniform refusal
- **WHEN** the code is wrong, expired, already used, locked, or issued for another terminal
- **THEN** each SHALL answer 401 `REGISTRATION_CODE_INVALID` with the same message

#### Scenario: Lock
- **WHEN** 5 wrong codes are tried for terminal T and then the right one
- **THEN** the right code SHALL answer `REGISTRATION_CODE_INVALID`

#### Scenario: Key checks
- **WHEN** the JWK has a `d` member, is not P-256, or its thumbprint differs from `cnf.jkt`
- **THEN** the codes SHALL be `DEVICE_KEY_REJECTED`, `DEVICE_KEY_REJECTED` and `DEVICE_KEY_MISMATCH`, and the code SHALL stay unused

#### Scenario: Registration body member (A-1)
- **WHEN** `registerDevice` is called with the body `{ code, devicePublicKey }` and, in another call, with the old member name `publicKey`
- **THEN** the first SHALL pass the shape check and the second SHALL fail the shape check (closed body) with `VALIDATION_FAILED`, and the proof SHALL be verified with `devicePublicKey` of the body, not with a stored key

#### Scenario: Key mismatch is 422
- **WHEN** the thumbprint of `devicePublicKey` differs from `cnf.jkt`
- **THEN** the answer SHALL be 422 `DEVICE_KEY_MISMATCH`, the code SHALL stay unused and no registration SHALL be written

#### Scenario: No registered key
- **WHEN** a request with a valid token reaches `/fiscal/v1/sign` and no active registration holds `cnf.jkt`
- **THEN** the answer SHALL be the uniform 401, and the log SHALL contain the reason `KEY_UNKNOWN` and no token, proof or key member

#### Scenario: Re-registration
- **WHEN** terminal T registers again with a new code
- **THEN** the older registration SHALL become `revoked` and only the new one SHALL be `active`

#### Scenario: Renewal
- **WHEN** `renewDeviceRegistration` is called after `renewAfter`, and again after the registration expired
- **THEN** the first SHALL extend `expiresAt` by 604,800 seconds from now and the second SHALL answer `DEVICE_REVOKED`

#### Scenario: Administrator routes
- **WHEN** a user token without `fiscal.provisioning.manage` calls `issueRegistrationCode`, and a request arrives with no JWKS cached or reachable
- **THEN** the answers SHALL be 403 `FORBIDDEN` and 503 `AUTH_UNAVAILABLE`

#### Scenario: Entropy recomputed
- **WHEN** a test computes 12 * log2(31)
- **THEN** it SHALL be between 59.4 and 59.5, and 1,000 generated codes SHALL be distinct and use only the alphabet

#### Scenario: Tables
- **WHEN** the isolation harness and Liquibase checks run on the two new tables
- **THEN** both SHALL pass (forced RLS, registered, ranges from `core/0010`)
