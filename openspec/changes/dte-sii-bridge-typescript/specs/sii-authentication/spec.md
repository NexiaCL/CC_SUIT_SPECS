# Capability: sii-authentication

## ADDED Requirements

### Requirement: Seed and signed token exchange
The bridge SHALL authenticate against the SII by requesting a seed, wrapping it in a `getToken`
request, signing that request with the certificate private key using the same XMLDSig profile as
document signing, posting it as `application/xml` encoded in ISO-8859-1, and reading the returned
token.

#### Scenario: Token obtained
- **WHEN** a seed is retrieved and the signed request is accepted
- **THEN** the bridge SHALL return the token value from the response

#### Scenario: Seed request fails
- **WHEN** the seed endpoint cannot be reached or returns no seed
- **THEN** the bridge SHALL fail with `SII_UNAVAILABLE` and SHALL NOT attempt the token request

#### Scenario: Token response carries no token
- **WHEN** the token endpoint responds without a token element
- **THEN** the bridge SHALL fail with the retryable `SII_UNAVAILABLE` reporting an inert excerpt of
  the response, SHALL NOT return an empty token, and the dispatch consumer SHALL NOT record a
  `rejected` outcome, because no document was uploaded

### Requirement: Environment selected by the caller
The target SII environment SHALL be selected by an explicit `environment` field in the payload with
the values `certification` or `production`, and SHALL NOT be inferred from the deployment stage or
read from a database property.

#### Scenario: Certification requested
- **WHEN** `environment` is `certification`
- **THEN** the bridge SHALL use the SII certification seed, token and upload hosts

#### Scenario: Production requested
- **WHEN** `environment` is `production`
- **THEN** the bridge SHALL use the SII production seed, token and upload hosts

#### Scenario: Environment omitted
- **WHEN** `environment` is absent
- **THEN** the bridge SHALL reject the invocation with `VALIDATION_ERROR` rather than default to
  either environment

### Requirement: Token cache per container
The bridge SHALL cache a token in the warm container, keyed by emitter certificate and environment,
and reuse it until it is close to expiry, requesting a new seed and token only when no usable cached
token exists.

#### Scenario: Cached token reused
- **WHEN** a warm container performs a second SII operation for the same certificate and environment
  within the token lifetime
- **THEN** the cached token SHALL be reused and no new seed SHALL be requested

#### Scenario: Token near expiry
- **WHEN** the cached token is within the configured safety margin of its expiry
- **THEN** the bridge SHALL discard it and obtain a new token

#### Scenario: Token rejected by the SII
- **WHEN** the SII rejects a request because the token is invalid
- **THEN** the bridge SHALL invalidate the cached token, obtain a new one and retry the request at
  most once

### Requirement: Bounded retry on authentication failure
Token acquisition SHALL be retried at most once on a transport failure, with a delay between
attempts, and SHALL NOT be retried in a loop.

#### Scenario: First attempt fails at transport level
- **WHEN** the token request fails with a network error
- **THEN** the bridge SHALL wait and retry exactly once before failing with `SII_UNAVAILABLE`

#### Scenario: Both attempts fail
- **WHEN** the retry also fails
- **THEN** the bridge SHALL fail with `SII_UNAVAILABLE` and SHALL NOT issue further requests
