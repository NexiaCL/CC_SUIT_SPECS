# Capability: mfl-token-verification

`packages/cloud-kit/src/auth/`. Detail in `design.md` D2. Fixtures: `vendor/k2/` (golden tokens, JWKS) from E1.

## ADDED Requirements

### Requirement: User tokens are verified with the K2 rules
The user verifier SHALL check signature by `kid`, header `typ` `JWT`, `iss`, `aud` `cc-suite`, `nbf` and `iat` within 60 seconds, `exp` with no skew, `ver` 1 and the presence of `tenant_id`, and SHALL refuse a token that has a `node_type` claim.

#### Scenario: Golden user token
- **WHEN** the golden tenant token of `vendor/k2/` is verified against the golden JWKS
- **THEN** the principal SHALL carry the golden `tenant_id`, `sub` and `roles`

#### Scenario: Each check fails alone
- **WHEN** the golden token is altered in turn in `iss`, `aud`, `exp` (one second past), `nbf` (61 seconds ahead), `ver` (2), `typ`, and a signature byte
- **THEN** each SHALL be refused with `UNAUTHENTICATED` and exactly one cause SHALL be logged without the token

#### Scenario: Device token on a user route
- **WHEN** the golden device token is presented to a route that accepts `userToken`
- **THEN** the answer SHALL be 401 `UNAUTHENTICATED`

### Requirement: Device tokens are verified with the E1 rules
The device verifier SHALL additionally require `node_type` in the route's accepted list, `store_id`, `generation` at least 1, `cnf.jkt`, a role that agrees with the node type, and, when the route says so, `sub` equal to a path identifier.

#### Scenario: Golden device tokens
- **WHEN** the golden terminal token and the golden branch-server token are verified
- **THEN** the principals SHALL carry `nodeType` `terminal` and `branch_server` with the golden `storeId`, `generation` and `jkt`

#### Scenario: Node type not accepted
- **WHEN** a terminal token is presented to a route whose `x-node-types` is `branch_server`
- **THEN** the answer SHALL be 403 `SCOPE_VIOLATION` with a message that names no owner

#### Scenario: Path identity
- **WHEN** a branch-server token whose `sub` is instance A calls a route with path instance B
- **THEN** the answer SHALL be 403 `SCOPE_VIOLATION`

#### Scenario: Role and node type disagree
- **WHEN** a token has `node_type` `terminal` and role `branch-relay`
- **THEN** it SHALL be refused with `UNAUTHENTICATED`

### Requirement: JWKS client is bounded
The client SHALL fetch only over https (the stage `local` may use `http://localhost`), SHALL apply a timeout of 3,000 ms and a size cap of 65,536 bytes, SHALL cache for `max-age` capped at 300 seconds, SHALL force at most one refetch per 30 seconds on an unknown `kid`, SHALL use a cached set up to 1,200 seconds past expiry when a fetch fails, and SHALL answer `AUTH_UNAVAILABLE` 503 when no usable key set exists. The JWKS host SHALL come from configuration only.

#### Scenario: Insecure URL
- **WHEN** the configured URL is `http://keys.example` in stage `dev`
- **THEN** startup SHALL fail with a message naming the setting

#### Scenario: Oversized or slow answer
- **WHEN** the server answers 65,537 bytes, or does not answer within 3,000 ms
- **THEN** the fetch SHALL fail, the previous set SHALL be used if inside the 1,200 second window, and otherwise the route SHALL answer `AUTH_UNAVAILABLE`

#### Scenario: Unknown kid storm
- **WHEN** 100 requests with an unknown `kid` arrive within 10 seconds
- **THEN** at most one refetch SHALL happen

#### Scenario: Rotation window
- **WHEN** the key set rotates and a token signed by the retiring key arrives within 1,200 seconds
- **THEN** it SHALL verify

### Requirement: Permissions and roles
`requirePermission(name)` SHALL implement the 13 permissions and 3 roles of E7b D2: `fiscal-admin` holds all 13, `tenant-owner` and `auditor` hold `fiscal.read` and `fiscal.outbox.read`, and a write permission implies `fiscal.read`.

#### Scenario: Role matrix
- **WHEN** the matrix test evaluates 3 roles against 13 permissions (39 cells)
- **THEN** exactly 13 + 2 + 2 = 17 cells SHALL be allowed (13 for `fiscal-admin`, 2 each for `tenant-owner` and `auditor`) and the other 22 SHALL return `FORBIDDEN` with `details.permission`

#### Scenario: No fiscal role
- **WHEN** a valid user token carries no `fiscal-admin`, `tenant-owner` or `auditor` role
- **THEN** every protected route SHALL answer 403 `FORBIDDEN`
