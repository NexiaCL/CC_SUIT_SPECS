# Capability: operator-snapshot-sync

`pos-core/src/operators/{snapshot,sync}.ts`. Fetch, validate, store, expire, revoke. Design D2, D3. Source contract: `pos-cloud-operator-directory` (P05) route 11.

## ADDED Requirements

### Requirement: Conditional request that still renews the expiry
`syncOperatorSnapshot` SHALL send `GET {base}/pos/v1/stores/{storeId}/operator-snapshot` with the K2 bearer (cloud) or through `createLanFetch` of P04 (branch server: LAN headers, and `recoverLanAuth` plus one repeat on a 401; this change builds no proof), SHALL add `If-None-Match: "<snapshotVersion>-<storeId>"` only while the held snapshot is younger than half of its life, and SHALL otherwise ask unconditionally.

#### Scenario: Young snapshot
- **WHEN** the held snapshot has `issuedAt` 10 hours ago and `expiresAt` 62 hours ahead (life 72 h, half 36 h)
- **THEN** the request SHALL carry `If-None-Match` and a 304 SHALL leave the stored snapshot unchanged

#### Scenario: Old snapshot
- **WHEN** the held snapshot is 36 hours old or older
- **THEN** the request SHALL carry no `If-None-Match`, and a 200 SHALL replace the snapshot with a later `expiresAt`

#### Scenario: Branch server path
- **WHEN** `branchServerBaseUrl` is set
- **THEN** the request SHALL go to the branch server with `X-Device-Proof` and SHALL NOT be sent to the cloud on a transport failure

#### Scenario: No snapshot yet
- **WHEN** nothing is stored
- **THEN** the request SHALL be unconditional and the state before it SHALL be `NONE`

### Requirement: Validation before any write
The client SHALL validate the answer (version, meta, operators, verifiers, roles, role definitions, counts) and SHALL write nothing when validation fails. An operator whose role has no definition SHALL be dropped and counted as `ROLE_UNDEFINED`. A snapshot with a lower `snapshotVersion` than the held one SHALL be refused with `SNAPSHOT_OLDER` unless the held one is expired.

#### Scenario: Valid answer
- **WHEN** the answer has 3 operators, 1 revoked id and 2 role definitions
- **THEN** the store SHALL hold 3 operators and 1 revoked id, `receivedAt` SHALL be the injected clock, and the result SHALL list `operators: 3`

#### Scenario: Invalid verifier
- **WHEN** one operator's `verifier` is `scrypt$N=3,r=8,p=1$x$y`
- **THEN** the outcome SHALL be `SNAPSHOT_INVALID` and the stored snapshot SHALL be unchanged

#### Scenario: Duplicate operator id
- **WHEN** two operators share an id
- **THEN** the outcome SHALL be `SNAPSHOT_INVALID`

#### Scenario: Role without definition
- **WHEN** an operator names role `warehouse` and no definition exists
- **THEN** that operator SHALL not be stored and the result SHALL count `ROLE_UNDEFINED` 1

#### Scenario: Older directory
- **WHEN** the held version is 9 and valid and the answer is 7
- **THEN** the outcome SHALL be `SNAPSHOT_OLDER`; with the held snapshot expired it SHALL be accepted

#### Scenario: 5,001 operators
- **WHEN** the answer has 5,001 operators
- **THEN** the outcome SHALL be `SNAPSHOT_INVALID`

### Requirement: One transaction for operators and role definitions
The operators, the revoked ids, the meta and the role definitions SHALL be written by one `OperatorRepository.replaceSnapshot` call inside one `store.transaction` (amendment A-4); a failure SHALL leave the previous directory and the previous role definitions.

#### Scenario: Fault during the replace
- **WHEN** the store fails while `replaceSnapshot` writes (fault plan write number 1, then 2)
- **THEN** the directory and `getRoleDefinitions()` SHALL still be the previous ones and the outcome SHALL be `STORE_ERROR`

#### Scenario: Attempt counters kept
- **WHEN** an operator with 3 recorded failures is in the new snapshot
- **THEN** the counter SHALL still read 3 afterwards

### Requirement: Snapshot state
`snapshotState` SHALL return `NONE`, `VALID`, `EXPIRING` (21,600 s or less remain) or `EXPIRED` (`now >= expiresAt`).

#### Scenario: Boundaries
- **WHEN** the time remaining is 21,601 s, 21,600 s, 1 s and 0 s
- **THEN** the states SHALL be `VALID`, `EXPIRING`, `EXPIRING` and `EXPIRED`

#### Scenario: Clock earlier than issuedAt
- **WHEN** `now` is 2 hours before `issuedAt`
- **THEN** the state SHALL be `VALID` and `clockSkew` SHALL be true

### Requirement: Failure classes
401 SHALL be `AUTH_REQUIRED` (the caller recovers and repeats once); 403 `STORE_MISMATCH`, 404, 410 and 413 SHALL be defects with no retry; 429, 5xx and status 0 SHALL be `TRANSIENT`.

#### Scenario: Mapping
- **WHEN** the stub answers each of 401, 403, 404, 410, 413, 429, 503 and a network error
- **THEN** the outcomes SHALL be `AUTH_REQUIRED`, `DEFECT`, `DEFECT`, `DEFECT`, `DEFECT`, `TRANSIENT`, `TRANSIENT`, `TRANSIENT` and the store SHALL be unchanged each time

### Requirement: Role policy from the stored role definitions
`loadPolicyTable(operators)` SHALL read `OperatorRepository.getRoleDefinitions()` and return `policyTableFrom(definitions)`, which SHALL build the policy table of P01 with limits mapped by name and a missing limit set to zero, and SHALL fall back to `DEFAULT_POLICY_TABLE` (the fail-closed default of P01) only when no definition is stored, with the notice key `operator.policy.default`. The table SHALL be served through `OperatorContext.policy()` and rebuilt after every successful sync.

#### Scenario: Missing limit is zero
- **WHEN** a role defines `maxDiscountPercent` `"10"` and no `maxReturnAmount`
- **THEN** its discount limit SHALL be `"10"` and its return limit `"0"`

#### Scenario: No definitions
- **WHEN** `getRoleDefinitions()` returns an empty array
- **THEN** the table SHALL be `DEFAULT_POLICY_TABLE` and the notice SHALL show

#### Scenario: Table follows the repository
- **WHEN** a snapshot with the role `cashier` and limit `maxDiscountPercent` `"10"` is synced, then `loadPolicyTable` runs, then a newer snapshot with `"15"` is synced
- **THEN** the first table SHALL give the cashier `"10"`, the second `"15"`, and `OperatorContext.policy()` SHALL return the second without a restart

#### Scenario: Unknown limit name
- **WHEN** a role defines a limit `maxFoo`
- **THEN** it SHALL be ignored and the result SHALL count `LIMIT_NAME_UNKNOWN` 1
