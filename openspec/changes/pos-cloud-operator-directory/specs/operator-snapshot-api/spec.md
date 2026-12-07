# Capability: operator-snapshot-api

`GET /pos/v1/stores/{storeId}/operator-snapshot` (route 11, design D3): what a terminal or a branch server downloads to verify cashiers offline. Member names are those of E4 `OperatorSnapshot`, including `roleDefinitions` (S-1 amendment A-4).

## ADDED Requirements

### Requirement: Device authorisation of the snapshot
The route SHALL require a K2 device access token (E1 D5) whose `node_type` is `terminal` or `branch_server` and whose `store_id` equals the path `storeId`; the tenant SHALL be the token's `tenant_id`. A user token SHALL be 401, a store mismatch SHALL be 403 `STORE_MISMATCH`, and a token whose `generation` is listed in `pos_device_revocation` for that node (not lifted, generation at most the entry's) SHALL be 401 `UNAUTHENTICATED`.

#### Scenario: Store mismatch
- **WHEN** a terminal token of `STORE_1` asks for `STORE_2`
- **THEN** the answer SHALL be 403 `STORE_MISMATCH` and no operator data SHALL be read

#### Scenario: Revoked device
- **WHEN** a revocation `{nodeId: T1, generation: 3}` exists and a token of `T1` with generation 3 calls the route, then a token of `T1` with generation 4
- **THEN** the first SHALL be 401 and the second 200

#### Scenario: User token
- **WHEN** a tenant-user token calls the route
- **THEN** the answer SHALL be 401 `UNAUTHENTICATED`

### Requirement: Snapshot content
The answer SHALL be `{apiVersion:"1", meta:{snapshotVersion, issuedAt, expiresAt}, operators, revokedOperatorIds, roleDefinitions}`. `operators` SHALL hold active operators whose store scope is empty or contains `storeId`, each with exactly `operatorId`, `displayName`, `roles`, `verifier`, `supervisorVerifier` (null when none) and `active` true. `issuedAt` SHALL be the server time in ISO 8601 UTC with milliseconds and `expiresAt` SHALL be `issuedAt` plus `snapshot_ttl_hours`. `revokedOperatorIds` SHALL hold the ids revoked in the last 30 days. `roleDefinitions` SHALL hold exactly the roles named by the returned operators, each as `{roleId, permissions, limits}` with `limits` a map from limit name to decimal string (E4 `RoleDefinition`). A 304 SHALL NOT change `expiresAt` of the snapshot the terminal holds. The response SHALL carry `Cache-Control: no-store`.

#### Scenario: Scope by store
- **WHEN** operator `OP1` has store scope `[STORE_1]`, `OP2` has an empty scope and `OP3` has `[STORE_2]`, and `STORE_1` asks
- **THEN** `operators` SHALL hold `OP1` and `OP2` only

#### Scenario: Expiry arithmetic
- **WHEN** the server time is `2030-01-01T00:00:00.000Z` and the tenant TTL is 72 hours
- **THEN** `expiresAt` SHALL be `2030-01-04T00:00:00.000Z`

#### Scenario: Deactivated operator
- **WHEN** `OP2` was deactivated 2 days ago
- **THEN** `operators` SHALL not hold `OP2` and `revokedOperatorIds` SHALL hold `OP2`; an operator deactivated 31 days ago SHALL not appear in `revokedOperatorIds`

#### Scenario: Shape equals E4
- **WHEN** the answer for a snapshot of 12 operators is validated by the type-level test against `OperatorSnapshot` of `@cc-suit/store-ports` (with `receivedAt` added by the test)
- **THEN** `replaceSnapshot` of the in-memory store SHALL accept it

#### Scenario: Roles used only
- **WHEN** the tenant has 5 roles and the returned operators use 2
- **THEN** `roleDefinitions` SHALL hold 2 entries

#### Scenario: Role definition shape
- **WHEN** the role `cashier` has permissions `["sale.create"]` and limits `{"maxDiscountPercent":"5"}` and an operator uses it
- **THEN** `roleDefinitions` SHALL hold `{"roleId":"cashier","permissions":["sale.create"],"limits":{"maxDiscountPercent":"5"}}` and nothing else for that role

#### Scenario: Definitions accepted by the store
- **WHEN** the type-level test feeds the answer (with `receivedAt` added) to `replaceSnapshot` of the in-memory store and then calls `getRoleDefinitions()`
- **THEN** the returned definitions SHALL equal the answer's `roleDefinitions`

### Requirement: Version and conditional read
The `ETag` SHALL be `"<snapshotVersion>-<storeId>"`. A request with an equal `If-None-Match` SHALL be answered 304 with no body and the `ETag`. The version SHALL change after create, update, PIN reset, deactivation, reactivation, role put and settings put, and SHALL NOT change after a read, a failed write or a repeated idempotent write.

#### Scenario: 304
- **WHEN** a terminal reads, then reads again with the received `ETag`
- **THEN** the second answer SHALL be 304 and carry no body

#### Scenario: Version moves after a PIN reset
- **WHEN** a PIN reset follows the first read and the terminal reads again with the old `ETag`
- **THEN** the answer SHALL be 200 with a higher `snapshotVersion` and a different `verifier` for that operator only

### Requirement: Size guard
The route SHALL answer 413 `SNAPSHOT_TOO_LARGE` when the body would exceed 4,194,304 bytes.

#### Scenario: Guard with a lowered limit
- **WHEN** the limit is set to 2,000 bytes in the unit test and 10 operators exist
- **THEN** the answer SHALL be 413 and no partial body SHALL be sent

### Requirement: No operator data in logs or errors
Error bodies and logs of this route SHALL NOT contain a verifier, a display name or a token.

#### Scenario: Log scan
- **WHEN** the route runs with an unknown store and with a valid store and the log is scanned for the stored verifier and display name
- **THEN** 0 matches SHALL be found
