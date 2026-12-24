# token-contract-k2 Specification

## Purpose
TBD - created by archiving change pos-admin-tenant-lifecycle. Update Purpose after archive.
## Requirements
### Requirement: Access token claims
The issuer SHALL sign access tokens as JWS with header `alg`, `kid` and `typ` `JWT` and claims `iss`,
`sub`, `aud`, `iat`, `exp`, `jti` and `ver` 1; tenant tokens SHALL also carry `tenant_id`, `roles`
(array of role codes) and `scopes` (array of `{type, id}` with type `tenant`, `store` or `terminal`).

#### Scenario: Tenant token claims
- **WHEN** the first administrator of tenant `T` signs in
- **THEN** the token SHALL have `aud` `cc-suite`, `tenant_id` `T`, `roles` `["tenant_admin"]`, `scopes` `[{"type":"tenant","id":"T"}]`, `ver` 1 and a unique `jti`

#### Scenario: Schema validation
- **WHEN** a contract test validates an issued token payload against `contracts/k2/access-token-claims.v1.schema.json`
- **THEN** it SHALL pass, and a payload without `tenant_id` for audience `cc-suite` SHALL fail

#### Scenario: Tenant comes from the verified user, never the request
- **WHEN** a sign-in request body contains an extra field `tenant_id` of another tenant
- **THEN** the field SHALL be ignored and the token SHALL carry the tenant of the resolved alias

#### Scenario: Short lifetime
- **WHEN** a token is issued with the default configuration
- **THEN** `exp` minus `iat` SHALL equal 900 and a token verified at `exp` plus 1 second SHALL be rejected

### Requirement: Key set publication
The unit SHALL publish public keys at `GET /.well-known/jwks.json` for keys with status `active` or
`retiring`, with a `Cache-Control` max-age from configuration (default 300), and SHALL never publish
private material.

#### Scenario: Published key verifies a token
- **WHEN** a consumer fetches the key set and verifies an issued token by `kid`
- **THEN** verification SHALL succeed

#### Scenario: No private material
- **WHEN** the key set response is parsed
- **THEN** no member named `d`, `p`, `q`, `dp`, `dq` or `qi` SHALL exist

#### Scenario: Retired keys not published
- **WHEN** a key has status `retired`
- **THEN** it SHALL not appear in the key set

#### Scenario: Cache header
- **WHEN** the key set is requested
- **THEN** the response SHALL carry `Cache-Control: public, max-age=300`

### Requirement: Key rotation keeps old tokens valid
The unit SHALL support rotation in which the new key becomes `active` and signs new tokens, the previous
key becomes `retiring` and stays published, and a `retiring` key becomes `retired` only after token
lifetime plus key-set max-age (900 + 300 = 1200 s in the default configuration).

#### Scenario: Rotate
- **WHEN** rotation runs while a token signed by key `k1` exists
- **THEN** the key set SHALL list `k1` (retiring) and `k2` (active), new tokens SHALL carry `kid` `k2` and the old token SHALL still verify

#### Scenario: Retire after the window
- **WHEN** the clock is advanced 1200 s after rotation and the retire job runs
- **THEN** `k1` SHALL be `retired` and absent from the key set

#### Scenario: Not retired early
- **WHEN** the clock is advanced 1199 s after rotation and the retire job runs
- **THEN** `k1` SHALL remain `retiring`

#### Scenario: Rotation is audited
- **WHEN** rotation runs
- **THEN** an audit record `key.rotated` with the old and new `kid` SHALL exist and no key material SHALL appear in it

### Requirement: Key custody reference only
The database SHALL store `private_key_ref` as a reference and SHALL NOT store private key material; the
local key store SHALL keep keys outside the repository.

#### Scenario: No key material in the database
- **WHEN** a test scans every text column of `signing_key` for the markers `PRIVATE KEY` and `"d":`
- **THEN** none SHALL be found

#### Scenario: Key file ignored by git
- **WHEN** the local key file exists under the configured `ISSUER_KEY_PATH`
- **THEN** `git status` SHALL not list it and `check:secrets` SHALL pass

