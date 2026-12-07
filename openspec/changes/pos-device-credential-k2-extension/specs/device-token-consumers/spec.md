# Capability: device-token-consumers

Repos `CC_SUIT_TENANT_ADMIN` and `CC_SUIT_MAESTRA`. How the two Phase 1 consumers obtain, verify and refuse device
credentials and tokens after the change. Design D8, D10 and D11.

## ADDED Requirements

### Requirement: TENANT_ADMIN issues and revokes through ADMIN
The unit SHALL implement `DeviceCredentialIssuer` with an adapter that calls the two ADMIN service routes, and the
enrolment exchange SHALL store the generation that ADMIN returns.

#### Scenario: Enrolment gets a real credential
- **WHEN** a valid PIN and a P-256 public JWK (as JSON text in `device_public_key`) are posted to `POST /device/v1/enrolments` with the ADMIN fake or real service answering 201
- **THEN** the answer SHALL be 201 with the credential returned by ADMIN, `terminal.credential_generation` SHALL equal the returned `generation`, the PIN lookup row SHALL be deleted as today, and the credential SHALL NOT be stored in this unit's database, audit or logs

#### Scenario: The adapter sends only what ADMIN needs
- **WHEN** the adapter issues for terminal T of store S in tenant X
- **THEN** the request SHALL have the header `x-service-key` from `ADMIN_DEVICE_ISSUE_KEY`, the body of design D4 and nothing else, SHALL use the time limit of `ISSUER_TIMEOUT_MS`, and SHALL accept https or loopback http only with `ADAPTERS=local`

#### Scenario: Key refused by the issuer
- **WHEN** ADMIN answers 422 `DEVICE_KEY_REJECTED`, or the text in `device_public_key` is not a JSON object
- **THEN** the exchange SHALL end as today for reason `KEY_REJECTED` (uniform 401 `ENROLMENT_REJECTED`, counted against the terminal lock by `COUNTED_AGAINST_TERMINAL`, audit reason `KEY_REJECTED`), and for the non-JSON text the adapter SHALL make no call

#### Scenario: Issuer down
- **WHEN** ADMIN times out, answers 5xx, 401, 403, 409 or a body that does not match the response schema
- **THEN** the exchange SHALL answer 503 `ISSUER_UNAVAILABLE`, the transaction SHALL roll back, the PIN SHALL stay valid, and no body of ADMIN SHALL be logged

#### Scenario: Failure after the issue
- **WHEN** the tenant is suspended during the call, or the commit fails
- **THEN** the adapter SHALL send the revoke with the returned generation (best effort, failure ignored), as the dev adapter did through the registry

#### Scenario: Reissue and retire revoke
- **WHEN** a terminal is retired, or its PIN is reissued while `enrolled`
- **THEN** the adapter SHALL post a revoke with the terminal's current `credential_generation`, a refused revoke SHALL roll back the operation (as today), and the next enrolment SHALL receive a generation above every earlier one

### Requirement: K9 ingestion accepts device access tokens only
The `DeviceCredentialVerifier` SHALL verify K2 device access tokens against the ADMIN key set and nothing else, and its
`verify` SHALL be asynchronous.

#### Scenario: Golden tokens
- **WHEN** the 12 golden tokens go through `K2DeviceCredentialVerifier` with the golden JWKS and each entry's `verifyAt`
- **THEN** entries 1 and 2 SHALL give `ok: true` with `tenantId`, `storeId`, `nodeId` (the `sub`), `nodeType`, `generation` and `cnf` (the `jkt`), and entries 3 to 12 SHALL give `ok: false` with reason `expired` for entry 3 and `invalid` for the others

#### Scenario: Heartbeat accepted with a device token
- **WHEN** a terminal posts a K9 heartbeat to `/k9/v1/heartbeats` with `Authorization: Bearer <device token>` whose claims equal the heartbeat's tenant, store, node and node type
- **THEN** the answer SHALL be 202 with the acknowledgement of K9 v1, unchanged in shape

#### Scenario: Old credential refused
- **WHEN** a request carries the former HMAC credential form (`<base64url>.<base64url>`)
- **THEN** the answer SHALL be 401 `UNAUTHENTICATED` and the body SHALL not be read

#### Scenario: Generation is still checked for terminals
- **WHEN** a terminal's token carries generation 2 and the registry row has `credential_generation` 3
- **THEN** the heartbeat SHALL be rejected `UNAUTHENTICATED` (`credential_generation_stale`) at once, before the token expires

#### Scenario: Branch server relay and batch
- **WHEN** a branch server posts `/k9/v1/heartbeats:batch` with its own token and one entry per terminal, one of the entries carrying a terminal token that expired 1 s ago
- **THEN** that entry SHALL be answered `UNAUTHENTICATED`, the others SHALL be processed, an entry token that is a branch-server token SHALL be answered `CREDENTIAL_MISMATCH`, and a relay token with `node_type` `terminal` SHALL be refused for the whole batch

#### Scenario: Socket frames re-verify
- **WHEN** `handleHeartbeatFrame` receives a frame on a connection whose token expired between two frames
- **THEN** the second frame SHALL be answered with a `heartbeat-rejected` `UNAUTHENTICATED`

#### Scenario: Revoked credential, token in flight
- **WHEN** a branch server's credential is revoked and its token has 400 s left
- **THEN** K9 SHALL accept that token until its `exp` (the bound of the design) and no new token SHALL be issued by ADMIN

### Requirement: Tenant user routes refuse device tokens
`KeySetTokenVerifier.verify` SHALL refuse a payload with `node_type`, so a device token cannot read or change console data.

#### Scenario: Device token on a console route
- **WHEN** the golden terminal token (valid, `aud` `cc-suite`, `tenant_id` set) is sent to `GET /v1/stores` and to `GET /v1/fleet/stores`
- **THEN** both SHALL answer 401 `UNAUTHENTICATED`

#### Scenario: User tokens unchanged
- **WHEN** the existing tests of `src/auth/verify-tenant-token.test.ts` run
- **THEN** they SHALL pass unchanged, and a user token (no `node_type`) SHALL be refused by the device verifier

### Requirement: The development credential is gone
TENANT_ADMIN SHALL contain no development device credential: `DevCredentialIssuer`, `DevDeviceCredentialSigner`,
`DevDeviceCredentialVerifier`, `keyThumbprintOf` and the variable `DEVICE_CREDENTIAL_DEV_KEY` are removed, and local
runs and tests use the K2 stand-in of `test-support/k2/`.

#### Scenario: No trace
- **WHEN** the repository is searched for `DEVICE_CREDENTIAL_DEV_KEY`, `DevDeviceCredential`, `DevCredentialIssuer` and `keyThumbprintOf`
- **THEN** the search SHALL return no match in `src/`, `serverless.yml`, `serverless/`, `.env.example`, `web/` and `docs/` except a line of `docs/security-pin.md` that records the removal

#### Scenario: Local stand-in signs the contract shape
- **WHEN** the stand-in issues for a terminal and the key set it publishes is loaded by `KeySetTokenVerifier`
- **THEN** the token payload SHALL validate against the copied claims schema and the K9 verifier SHALL accept it

#### Scenario: Local runs and Playwright still work
- **WHEN** `npm run dev` starts with `ADAPTERS=local` and the existing fleet and resilience Playwright specs run
- **THEN** they SHALL pass using the stand-in (task T9)

#### Scenario: Compose refuses missing settings
- **WHEN** `ADMIN_ISSUER_URL` or `ADMIN_DEVICE_ISSUE_KEY` is missing outside `ADAPTERS=local`
- **THEN** the configuration loader SHALL fail naming the variable and not printing any value

### Requirement: MAESTRA verifies the device claims
`TokenVerifier.verify` SHALL accept the device claims, require `node_type` to agree with a device role, require `store_id`
for a device token, and ignore `generation` and `cnf`.

#### Scenario: Golden tokens
- **WHEN** the 12 golden tokens go through the real `TokenVerifier` with `JwksKeySet` over the golden JWKS and each entry's `verifyAt`
- **THEN** entries 1 and 2 SHALL give a principal with `tenantId`, `roles` and `storeId` equal to the claims, and entries 3 to 12 SHALL throw `TokenError`

#### Scenario: Feed with a terminal token
- **WHEN** the golden terminal token calls `GET /v1/stores/{storeId}/changes` for its own store and then for another store of the same tenant (route `/v1/stores/:storeId/changes` of `src/http/feed/routes.ts`)
- **THEN** the first SHALL succeed and the second SHALL answer 403, and a branch-server token SHALL pull `/snapshot` and `/feed/head` of its own store

#### Scenario: Role and node type must agree
- **WHEN** a validly signed token has role `terminal` and `node_type` `branch_server`, role `branch-relay` and `node_type` `terminal`, role `terminal` without `node_type`, or `node_type` without `store_id`
- **THEN** each SHALL be refused with `TokenError` and the response SHALL be 401 with the same body as any other invalid token

#### Scenario: Unknown extra claims are ignored
- **WHEN** a valid device token has `generation` 7 and a `cnf` object
- **THEN** the principal SHALL be the same as without them and nothing SHALL read them

#### Scenario: Other roles are unaffected
- **WHEN** the existing tests of `src/auth/token-verifier.test.ts` and `permissions.test.ts` run with their user tokens
- **THEN** they SHALL pass unchanged

#### Scenario: Test issuer produces the new shape
- **WHEN** `test-support/k2/test-issuer.ts` signs a terminal or branch token
- **THEN** the payload SHALL carry `node_type`, `generation`, `cnf`, `scopes` and validate against the copied claims schema, and `snapshot.db.test.ts` and `feed-api.ts` SHALL use that helper

#### Scenario: Master keeps working through rotation
- **WHEN** the JWKS served to `JwksKeySet` rotates between two requests carrying golden tokens signed by `k1` and `k2`
- **THEN** both SHALL verify (cache refetch on an unknown `kid`, at most once per 10 s as today)
