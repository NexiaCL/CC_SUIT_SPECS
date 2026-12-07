# Capability: cloud-kit-tenancy-auth

`packages/cloud-kit`: plumbing shared by every cloud service of the POS repository (router, tenant transactions, config, Lambda wrapper, K2 verifier). Copied from `CC_SUIT_TENANT_ADMIN` after E1 and E2, with a header comment on each copied file naming its source. Design D1 to D3.

## ADDED Requirements

### Requirement: Tenant transaction
`withTenant(pool, tenantId, work)` SHALL open one transaction, set `app.tenant_id` with `set_config(..., true)` (transaction local), run `work` with a query-only handle, commit, and roll back and rethrow on error. It SHALL reject an id that is not a UUID with `InvalidTenantIdError` before opening a connection, and SHALL release the connection in every case.

#### Scenario: Tenant value is transaction local
- **WHEN** one pooled connection runs `withTenant(TEN_A, ...)` and then a plain query `SELECT current_setting('app.tenant_id', true)`
- **THEN** the second query SHALL return an empty value

#### Scenario: Invalid tenant id
- **WHEN** `withTenant` receives `"x'; drop table sync_item;--"`
- **THEN** it SHALL throw `InvalidTenantIdError` and the pool test double SHALL record 0 `connect` calls

#### Scenario: Rollback and release
- **WHEN** `work` throws after one insert
- **THEN** the insert SHALL not be visible, the error SHALL be rethrown unchanged and the connection SHALL be released once

### Requirement: Neutral HTTP types and router
`packages/cloud-kit/src/http` SHALL export `ApiRequest` (method, path, params, query, headers with lower-case names, `body` as `unknown`, `rawBody` as a string or null), `ApiResponse` (status, headers, body), `NeutralHandler`, `createRouter(routes)` with `:param` patterns, and `ApiError(status, code, message)`. The entry SHALL import neither `pg`, `aws-lambda` nor any `node:` module other than `node:crypto`.

#### Scenario: Unknown route
- **WHEN** the router receives `GET /nope`
- **THEN** it SHALL answer 404 `NOT_FOUND` with a JSON error body and no stack

#### Scenario: Import boundary
- **WHEN** the lint test reads the import graph of `src/http`
- **THEN** it SHALL find 0 imports of `pg`, `aws-lambda` and of any `node:` module except `node:crypto`

### Requirement: Lambda wrapper
`createApiHandler(startRuntime, logger)` SHALL build the runtime once per container, map an API Gateway HTTP API v2 event to `ApiRequest`, return the `ApiResponse` as the Lambda result, and answer 500 `INTERNAL_ERROR` without the cause when the runtime start or the handler throws, retrying the start on the next call. It SHALL NOT log the request body or the authorization header.

#### Scenario: Memoised runtime
- **WHEN** the handler is invoked 3 times
- **THEN** `startRuntime` SHALL be called once

#### Scenario: Failed start is retried and hides the cause
- **WHEN** the first start rejects with an error text containing `ECONNREFUSED 10.0.0.5:5432`
- **THEN** the first answer SHALL be 500 `INTERNAL_ERROR` without that text, and the second call SHALL start the runtime again

### Requirement: K2 user token verification
`verifyUserToken` SHALL accept a token only if the signature verifies against the key set (RS256, `kid` found), `typ` is `JWT`, `iss` equals the configured issuer, `aud` is `cc-suite`, `nbf` holds with a skew of 60 seconds and `exp` holds with no skew, `tenant_id` is a UUID, and the payload has no `node_type`.

#### Scenario: Golden tokens as user tokens
- **WHEN** the 12 golden tokens of `device-golden-tokens.json` are verified at their `verifyAt`
- **THEN** all 12 SHALL be refused by `verifyUserToken`

#### Scenario: A valid user token
- **WHEN** `signTestToken({tenant: TEN_A, roles:["tenant_admin"]})` is verified
- **THEN** the result SHALL carry `tenantId` `TEN_A` and the roles

#### Scenario: Algorithm confusion
- **WHEN** a token with header `alg` `none`, or `HS256` signed with the public key text, is verified
- **THEN** it SHALL be refused

### Requirement: K2 device token verification
`verifyDeviceToken` SHALL apply the signature and time rules of the user mode and SHALL require `node_type` `terminal` or `branch_server`, `roles` equal to `["terminal"]` for a terminal and `["branch-relay"]` for a branch server, `store_id`, `generation` (integer 1 or more), `cnf.jkt` (43 characters), a `store` scope whose id equals `store_id`, and for a terminal a `terminal` scope whose id equals `sub`. It SHALL accept an option `expGraceSeconds` (integer 0 to 604,800, default 0) that lets a token be accepted up to that many seconds after `exp` (used only by LAN servers such as the branch server of P15). It SHALL return the E5 `CallerContext`, the generation and `cnf.jkt`.

#### Scenario: Golden tokens as device tokens
- **WHEN** the 12 golden tokens are verified at their `verifyAt`
- **THEN** entries 1 (`terminal-valid`) and 2 (`branch-server-valid`) SHALL be accepted and entries 3 to 12 SHALL be refused, each with its reason code

#### Scenario: Expiry grace is opt-in
- **WHEN** a valid terminal token is verified 1 s after its `exp` with the default options, and again with `expGraceSeconds` 86,400
- **THEN** the first SHALL be refused `expired` and the second SHALL be accepted, and a value above 604,800 or below 0 SHALL be refused at construction

#### Scenario: Not-before skew
- **WHEN** a token is verified 59 s and 61 s before its `nbf`
- **THEN** the first SHALL be accepted and the second refused

#### Scenario: Role and node type disagree
- **WHEN** a validly signed token has role `terminal` and `node_type` `branch_server`
- **THEN** it SHALL be refused

#### Scenario: Store scope disagrees with `store_id`
- **WHEN** a validly signed token has `store_id` S1 and a `store` scope with id S2
- **THEN** it SHALL be refused

### Requirement: JWKS key set
`createJwksKeySet` SHALL accept an optional `KeySetStore` port (`load()` and `save(text)`) to persist the last good set, and SHALL fetch the key set only over `https:`, except `http:` to `127.0.0.1` or `localhost` when `ADAPTERS` is `local`; SHALL time out after 3,000 ms; SHALL refuse a response above 65,536 bytes; SHALL refuse a key with an RSA modulus below 2,048 bits; SHALL refetch at most once per 30 seconds for an unknown `kid`; and SHALL keep the last good set when a refetch fails or returns an invalid set.

#### Scenario: Plain http refused outside the local stage
- **WHEN** the URL is `http://127.0.0.1:9999/jwks` and `ADAPTERS` is `dev`
- **THEN** the key set SHALL refuse to start with an error that names `K2_JWKS_URL` and does not print any other variable

#### Scenario: Loopback allowed locally
- **WHEN** the same URL is used with `ADAPTERS=local`
- **THEN** the key set SHALL load

#### Scenario: Oversized and slow responses
- **WHEN** the server answers 65,537 bytes, or does not answer within 3,000 ms (fake clock)
- **THEN** the fetch SHALL fail, and with a previous good set the verifier SHALL keep accepting tokens of the old keys

#### Scenario: Unknown key id refetch limit
- **WHEN** 5 tokens with an unknown `kid` arrive within 10 seconds
- **THEN** the key set SHALL be fetched once

#### Scenario: Persistent last good set
- **WHEN** a `KeySetStore` port is supplied, one fetch succeeds, and the process restarts with the network down
- **THEN** the key set SHALL load the stored set from the port, tokens signed by its keys SHALL verify, and a set that fails to parse SHALL never be saved

#### Scenario: Short modulus
- **WHEN** the set holds a key of 2,016 bits
- **THEN** that key SHALL be ignored and tokens signed by it SHALL be refused

### Requirement: Config loader and provenance
The config loader SHALL parse a typed object from the environment, fail fast with an error that names the variable and never prints a value, and freeze the result. `packages/cloud-kit/PROVENANCE.md` SHALL list, for each copied file, the source path, the source repository commit and the sha256 of the source file at copy time, and every copied source file SHALL start with a comment naming its source path. Adapted files are listed as `adapted: yes`.

#### Scenario: Error names the variable only
- **WHEN** `DB_PORT=abc` and `DB_PASSWORD=s3cr3t-probe` are set
- **THEN** the error message SHALL contain `DB_PORT` and SHALL NOT contain `abc` or `s3cr3t-probe`

#### Scenario: Provenance check
- **WHEN** the provenance test reads `PROVENANCE.md` and the `src` folder
- **THEN** every source file with a `Copied from` header SHALL have one entry with a 64-character hex hash and a commit, every entry SHALL name an existing file, and when the sibling checkout is at the recorded commit an unadapted file SHALL hash to the recorded value
