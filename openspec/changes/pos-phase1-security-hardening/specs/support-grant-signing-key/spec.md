# Capability: support-grant-signing-key

A signing key for support grants that is never published in the K2 key set. Rationale in `design.md` D4. Extends `pos-admin-tenant-lifecycle` specs `support-access-grant-stub` and `token-contract-k2`.

## ADDED Requirements

### Requirement: Signing keys have a purpose and one active key per purpose
`signing_key` SHALL have `purpose` (`access` or `support_grant`, default `access`) and a unique index allowing one `active` key per purpose. Existing keys SHALL be `access`. Key ids SHALL be `k<n>` for access and `g<n>` for support grants, numbered per purpose. The key service SHALL create the first key of a purpose when none exists, at start-up, so an existing database gets its first grant key without a manual step.

#### Scenario: One active key per purpose
- **WHEN** a DB test inserts a second active key of purpose `access`, and then a second active key of purpose `support_grant`
- **THEN** both inserts SHALL fail with a unique violation, and one active key of each purpose SHALL be allowed together

#### Scenario: Existing database gets a grant key
- **WHEN** the service starts against a database that holds only `k1` (purpose access, active)
- **THEN** a key `g1` of purpose `support_grant` SHALL exist and be active, `k1` SHALL be unchanged, and a second start SHALL create nothing

#### Scenario: Rotation is per purpose
- **WHEN** `rotateKeys('support_grant')` runs
- **THEN** `g1` SHALL become `retiring`, `g2` SHALL be active, and every access key SHALL be unchanged; an audit row `key.rotated` SHALL name the purpose

#### Scenario: Retirement window of grant keys
- **WHEN** `g1` has been retiring for `SUPPORT_GRANT_MAX_SECONDS` (14,400 s by default) plus 1 s
- **THEN** `retireKeys()` SHALL retire it, and a grant signed by `g1` with `exp` before its retirement SHALL still verify until then

### Requirement: Grants are signed and verified with the grant key only
`signDocument` SHALL choose the purpose from the token type: `JWT` uses the active `access` key and `support-grant+jwt` uses the active `support_grant` key; any other type SHALL throw. `verifyDocument` SHALL verify the signature with the key named by `kid` and SHALL then require that the key purpose matches the purpose of the expected type, otherwise it SHALL fail with `TOKEN_WRONG_TYPE`.

#### Scenario: Grant header carries a grant kid
- **WHEN** a support grant is approved
- **THEN** the token header SHALL be `{"alg":"RS256","kid":"g1","typ":"support-grant+jwt"}`

#### Scenario: Access token header unchanged
- **WHEN** a tenant access token is issued
- **THEN** its header SHALL carry a `kid` starting with `k` and `typ` `JWT`, and the claims SHALL equal those of the golden K2 fixtures

#### Scenario: Grant verifies as a grant
- **WHEN** `verifySupportGrant` receives a fresh grant
- **THEN** it SHALL return `valid: true`

#### Scenario: Access token presented as a grant
- **WHEN** `verifySupportGrant` receives a valid access token
- **THEN** it SHALL return `valid: false` with reason `WRONG_TOKEN_TYPE`

#### Scenario: Grant presented as an access token
- **WHEN** the access-token verifier receives a valid grant token
- **THEN** it SHALL reject it with `TOKEN_WRONG_TYPE`

#### Scenario: Grant key used for an access type
- **WHEN** a test signs a payload with header `typ` `JWT` using the grant key's private reference and the access-token verifier receives it
- **THEN** it SHALL reject it with `TOKEN_WRONG_TYPE` (the key purpose does not match the type), even though the signature is valid

#### Scenario: Unknown type has no default key
- **WHEN** `signDocument('other+jwt', {})` is called
- **THEN** it SHALL throw and no signature SHALL be produced

### Requirement: The key set publishes access keys only
`GET /.well-known/jwks.json` SHALL list the `active` and `retiring` keys of purpose `access` and no key of purpose `support_grant`. The response headers, the key members and their order SHALL be unchanged for access keys.

#### Scenario: Grant key absent from the JWKS
- **WHEN** keys `k1` (active), `g1` (active) and `g0` (retiring) exist and the JWKS is requested
- **THEN** the body SHALL list only `k1` and its `kid` SHALL be the only one in the document

#### Scenario: K2 contract tests still pass
- **WHEN** `tests/contracts/k2-contract.test.ts` and the golden token tests run
- **THEN** they SHALL pass with no edit to `contracts/k2/**`

#### Scenario: Consumers cannot validate a grant
- **WHEN** a test takes the published JWKS, builds a consumer verifier from it (the TENANT_ADMIN verifier code copied into the test fixtures is not used; the test uses a minimal RS256 check against the JWKS) and presents a real grant token
- **THEN** the key lookup by `kid` SHALL find no key and the token SHALL be refused

### Requirement: The grant private key is held like the access key and never stored in the database
The grant key pair SHALL be created through the same `KeyStore` port as access keys, with its own reference. `signing_key` SHALL keep rejecting private members and PEM markers for both purposes.

#### Scenario: No private material in the table
- **WHEN** the DB test inserts a `support_grant` key whose `public_jwk` has a `d` member
- **THEN** the insert SHALL fail the existing check

#### Scenario: Distinct references
- **WHEN** `k1` and `g1` exist
- **THEN** their `private_key_ref` values SHALL differ
