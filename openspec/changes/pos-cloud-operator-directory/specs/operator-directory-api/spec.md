# Capability: operator-directory-api

Administration of cashier operators, role definitions and directory settings of one tenant, in `services/sync` (`src/operators/`). Routes 1 to 10 and 13 of `design.md` D1. Callers are K2 tenant-user tokens with the role `tenant_admin`. All scenarios use the test issuer helper of P12 (`signTestToken`) and the isolation harness; tenants are `TEN_A` and `TEN_B`, stores `STORE_1` and `STORE_2`.

## ADDED Requirements

### Requirement: Administrator authentication and tenancy
Every administrator route SHALL require `Authorization: Bearer <K2 user token>` with `aud` `cc-suite`, a `tenant_id` and the role `tenant_admin`, and no `node_type` claim. The tenant SHALL be the token's `tenant_id` and SHALL NOT be read from the body, the path or a header. A token without the role SHALL be refused with 403 `FORBIDDEN`; a missing, expired, mis-signed or device token SHALL be refused with 401 `UNAUTHENTICATED` and no database connection SHALL be opened.

#### Scenario: Device token on an administrator route
- **WHEN** a valid terminal token (`node_type` `terminal`) calls `GET /pos/v1/operators`
- **THEN** the answer SHALL be 401 `UNAUTHENTICATED` and the test double of the pool SHALL record 0 `connect` calls

#### Scenario: User without the role
- **WHEN** a valid user token with roles `["viewer"]` calls `POST /pos/v1/operators`
- **THEN** the answer SHALL be 403 `FORBIDDEN` and 0 rows SHALL exist in `pos_operator`

#### Scenario: Tenant isolation
- **WHEN** `TEN_A` creates operator `OP_A` and `TEN_B` lists operators and reads `OP_A` by id
- **THEN** the list SHALL be empty and the read SHALL be 404 `OPERATOR_NOT_FOUND`, and the isolation harness SHALL report `pos_operator`, `pos_operator_store`, `pos_role`, `pos_directory_state`, `pos_operator_revocation`, `pos_device_revocation` and `pos_directory_audit` as isolated (7 of 7)

### Requirement: Create an operator
`POST /pos/v1/operators` SHALL accept `{displayName, roles, storeIds, pin, supervisorPin?}` and no other member (closed body), create the operator with `active` true and `row_version` 1, increase `snapshot_version` in the same transaction and answer 201 with `{operatorId, displayName, roles, storeIds, active, version}`. `displayName` SHALL be 1 to 64 characters after trimming. `roles` SHALL hold 1 to 8 distinct role ids that exist for the tenant (422 `ROLE_UNKNOWN` naming the role id otherwise). `storeIds` SHALL hold 0 to 200 distinct uuids. The answer SHALL NOT contain the PIN, a verifier or a hash. A tenant SHALL hold at most 5,000 operators.

#### Scenario: Successful create
- **WHEN** an administrator of `TEN_A` posts `{displayName:"Ana Soto", roles:["cashier"], storeIds:[STORE_1], pin:"483920"}` and role `cashier` exists
- **THEN** the answer SHALL be 201, `pos_operator` SHALL hold 1 row with a verifier that starts with `scrypt$N=32768,r=8,p=1$`, `pos_operator_store` SHALL hold 1 row, `pos_directory_state.snapshot_version` SHALL have increased by 1, and `pos_directory_audit` SHALL hold 1 row with action `operator.created`

#### Scenario: Unknown role
- **WHEN** the body names role `ghost`
- **THEN** the answer SHALL be 422 `ROLE_UNKNOWN`, no row SHALL be written and `snapshot_version` SHALL not change

#### Scenario: Extra member
- **WHEN** the body contains `verifier:"x"`
- **THEN** the answer SHALL be 422 `VALIDATION_FAILED` and the value SHALL NOT appear in the answer or the log

#### Scenario: Operator limit
- **WHEN** a tenant already has 5,000 operators (fixture with a lowered limit of 3 in the unit test)
- **THEN** the next create SHALL answer 409 `OPERATOR_LIMIT_REACHED`

#### Scenario: Atomic write
- **WHEN** the insert of the audit row fails (fault injected after the operator insert)
- **THEN** no operator row, store row or version increase SHALL remain

### Requirement: List, read and change operators
`GET /pos/v1/operators` SHALL return operators of the caller's tenant ordered by `displayName` then `operatorId`, with `limit` 1 to 200 (default 50), an opaque `cursor` and a `status` filter `active`, `inactive` or `all` (default `all`). `GET /pos/v1/operators/{operatorId}` SHALL return the record and the header `ETag` equal to the quoted `row_version`. `PATCH` SHALL require `If-Match` (428 `PRECONDITION_REQUIRED` without it, 412 `VERSION_CONFLICT` when it differs), accept only `displayName`, `roles` and `storeIds`, increase `row_version` and `snapshot_version` by 1 each, and answer 200. No answer SHALL carry a verifier.

#### Scenario: Paging
- **WHEN** 120 operators exist and the client asks `limit=50` and follows `nextCursor` twice
- **THEN** the pages SHALL hold 50, 50 and 20 items, with no repeated and no missing `operatorId`

#### Scenario: Concurrent update
- **WHEN** two administrators `PATCH` the same operator with `If-Match: "1"`
- **THEN** exactly one SHALL answer 200 and the other 412 `VERSION_CONFLICT`

#### Scenario: Missing precondition
- **WHEN** `PATCH` carries no `If-Match`
- **THEN** the answer SHALL be 428 and nothing SHALL change

### Requirement: Reset a PIN
`POST /pos/v1/operators/{operatorId}/pin` SHALL accept `{pin?, supervisorPin?, clearSupervisorPin?}` with at least one member, derive new verifiers with new random salts, increase `snapshot_version` and answer 204. `clearSupervisorPin` true with `supervisorPin` SHALL be 422. Resetting SHALL NOT change `active`.

#### Scenario: New salt on every derivation
- **WHEN** the same PIN is set on two operators
- **THEN** the two stored verifiers SHALL differ in the salt part and in the hash part

#### Scenario: Supervisor PIN equal to the login PIN
- **WHEN** the operator's login PIN is `483920` and the request sets `supervisorPin` `483920`
- **THEN** the answer SHALL be 400 `PIN_REJECTED` with reason `SAME_AS_LOGIN_PIN` and nothing SHALL change

### Requirement: Deactivate and reactivate
Deactivation SHALL set `active` false, record the id in `pos_operator_revocation` with `revoked_at` and increase `snapshot_version`. Reactivation SHALL set `active` true, delete the revocation row and increase `snapshot_version`. Both SHALL be idempotent: a repeat SHALL answer 200 with the same state and SHALL NOT increase `snapshot_version`.

#### Scenario: Idempotent deactivation
- **WHEN** an operator is deactivated twice
- **THEN** both answers SHALL be 200, `pos_operator_revocation` SHALL hold 1 row and `snapshot_version` SHALL have increased by 1 in total

### Requirement: Role definitions and settings
`PUT /pos/v1/roles/{roleId}` SHALL create or replace a role with `permissions` (0 to 200 distinct strings of the pattern of OQ-P05-5, `^[a-z][a-z0-9_.-]{1,63}$`) and `limits` (0 to 5 members; names from the closed set `maxDiscountPercent`, `maxLineVoidAmount`, `maxCashMovement`, `maxReturnAmount`, `maxVarianceAmount`; values decimal strings matching `^-?\d+(\.\d+)?$`, E4 `DecimalString`), a `roleId` matching `^[a-z][a-z0-9_]{1,31}$`, increase the role `row_version` and `snapshot_version`, and answer 200. A tenant SHALL hold at most 50 roles (409 `ROLE_LIMIT_REACHED`). `PUT /pos/v1/settings` SHALL accept `snapshotTtlHours` as an integer from 1 to 720 (422 otherwise) and `GET` SHALL return it, default 72.

#### Scenario: Every permission of the catalogue
- **WHEN** a role is put with the 15 permissions of the `pos-core` catalogue, among them `return.retired-product`
- **THEN** the answer SHALL be 200 and the role SHALL hold the 15 permissions; a permission with an uppercase letter, a space or a slash SHALL still be 422 `VALIDATION_FAILED`

#### Scenario: Limit names and values
- **WHEN** a role is put with the limit `discountPercentMax`, then with `maxDiscountPercent` as the JSON number 5, then with `maxDiscountPercent` as `"5"`
- **THEN** the first SHALL be 422 `LIMIT_NAME_UNKNOWN`, the second 422 `VALIDATION_FAILED` and the third 200

#### Scenario: Role id pattern
- **WHEN** a role is put with the id `Cashier` and with `cash-ier`
- **THEN** both SHALL be 422 `VALIDATION_FAILED`, and `cashier` SHALL be accepted

#### Scenario: Settings range
- **WHEN** `snapshotTtlHours` is 0, 721 and 72.5
- **THEN** each SHALL be answered 422 `VALIDATION_FAILED`, and 720 SHALL be accepted

#### Scenario: Default settings
- **WHEN** a tenant that never wrote settings reads them
- **THEN** the answer SHALL be `{"snapshotTtlHours":72}` and no row SHALL be created by the read

### Requirement: Audit and log hygiene
Every successful write SHALL insert one `pos_directory_audit` row with the actor `sub`, the action and the target id, and no PIN, verifier or token. The table SHALL refuse UPDATE and DELETE by trigger. Logs SHALL hold no request body.

#### Scenario: Audit is append-only
- **WHEN** a test updates or deletes an audit row as the application role
- **THEN** the statement SHALL fail with the trigger error and the row SHALL remain

#### Scenario: No secret in logs
- **WHEN** the log is captured during a create with PIN `483920`, supervisor PIN `719305` and a token
- **THEN** the log SHALL contain 0 occurrences of `483920`, `719305`, `scrypt$` and the token text
