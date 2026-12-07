# Capability: public-endpoint-throttling

Source throttle for the two public tenant routes that the sign-in protection of job 024 did not cover. Rationale in `design.md` D1. Extends `pos-admin-tenant-lifecycle` spec `sign-in-protection` (same table, same answer).

## ADDED Requirements

### Requirement: Refresh and invitation acceptance count refusals per source
`POST /auth/refresh` and `POST /auth/invitations/accept` SHALL reserve one attempt in `signin_throttle` for the caller's source key (scope `refresh_source` and `invitation_source`) after the request body has passed its schema check and before the token is looked up or any password is hashed. A request that ends in an `ApiError` keeps the attempt; a request that succeeds gives its attempt back. When the reserved count exceeds `REFRESH_MAX_FAILURES_SOURCE` (default 20) or `INVITATION_MAX_FAILURES_SOURCE` (default 10) inside `SIGNIN_WINDOW_SECONDS` (default 900), the source SHALL be locked for `SIGNIN_LOCK_BASE_SECONDS` (60) doubling per lock up to `SIGNIN_LOCK_MAX_SECONDS` (86,400), and every request from it SHALL answer `429` with code `TOO_MANY_ATTEMPTS`, message `Too many attempts, try again later` and header `retry-after`, without any hashing or token lookup.

#### Scenario: Twenty-first failed refresh from one source is refused
- **WHEN** one source sends 20 refresh requests with unknown tokens and then a 21st
- **THEN** the first 20 SHALL answer `401 INVALID_REFRESH_TOKEN`, the 21st SHALL answer `429 TOO_MANY_ATTEMPTS` with `retry-after: 60`, and a valid refresh token sent from the same source during the lock SHALL also answer 429

#### Scenario: Successful refreshes do not use the budget
- **WHEN** one source performs 100 successful rotations in the window
- **THEN** every one SHALL answer 200 and the `refresh_source` counter SHALL be 0 afterwards

#### Scenario: Eleventh failed invitation acceptance is refused
- **WHEN** one source sends 10 acceptance requests with unknown tokens and an 11th
- **THEN** the first 10 SHALL answer `404 INVITATION_NOT_FOUND` (the existing code of `invitationNotFound`) and the 11th SHALL answer `429 TOO_MANY_ATTEMPTS`

#### Scenario: No scrypt for a locked source
- **WHEN** a locked source sends an acceptance request with a valid password
- **THEN** the password hasher SHALL be called 0 times (a spy on `passwordHasher.hash`) and the answer SHALL be 429

#### Scenario: Concurrent failures cannot exceed the limit
- **WHEN** 50 refresh requests with unknown tokens are sent in parallel from one source
- **THEN** at most 20 SHALL reach the token lookup (a spy on the lookup query) and the others SHALL answer 429

#### Scenario: Sources are independent
- **WHEN** source A is locked and source B sends a valid refresh
- **THEN** source B SHALL get 200

#### Scenario: IPv6 sources share a /64
- **WHEN** failed requests come from `2001:db8:1:2::1` and `2001:db8:1:2::ffff`
- **THEN** both SHALL count against the same key, and `2001:db8:1:3::1` SHALL count against another

#### Scenario: The forwarded header is ignored
- **WHEN** a request carries `x-forwarded-for: 203.0.113.9`
- **THEN** the key SHALL come from `requestContext.http.sourceIp` only

### Requirement: The table holds only hashes for the new scopes
`signin_throttle.scope` SHALL accept exactly `staff_account`, `staff_source`, `tenant_account`, `tenant_source`, `refresh_source`, `invitation_source`. Rows of the new scopes SHALL hold the HMAC of the source key only (never an address, token or tenant id). Changeset `0021-signin-throttle-scopes.sql` SHALL change the constraint and carry a rollback that restores the four scopes.

#### Scenario: Constraint accepts the six scopes and nothing else
- **WHEN** a DB test inserts a row for each of the six scopes and then one with scope `refresh_account`
- **THEN** the six SHALL succeed and the last SHALL fail with a check violation

#### Scenario: No identity in the rows
- **WHEN** a DB test sends a refresh request from `198.51.100.7` with a token string and then selects every `signin_throttle` row
- **THEN** no column SHALL contain `198.51.100.7`, the token string or the tenant id, and `key_hash` SHALL match `^[0-9a-f]{64}$`

#### Scenario: Migration is repeatable and reversible
- **WHEN** Liquibase runs the changelog twice and then rolls back changeset 0021 and applies it again
- **THEN** the second run SHALL apply 0 changesets and the rollback SHALL leave a constraint with the four original scopes

### Requirement: Configuration is validated and documented
`REFRESH_MAX_FAILURES_SOURCE` and `INVITATION_MAX_FAILURES_SOURCE` SHALL be positive integers with the defaults above; a zero, negative or non-numeric value SHALL stop the start-up with an error naming the variable and not its value. Both SHALL appear in `.env.example`, `serverless/params.*.yml` and `docs/api.md`.

#### Scenario: Invalid value stops start-up
- **WHEN** `REFRESH_MAX_FAILURES_SOURCE=0` is set
- **THEN** `loadConfig` SHALL throw an error whose message contains `REFRESH_MAX_FAILURES_SOURCE` and not `0`

#### Scenario: Documentation matches the code
- **WHEN** a test compares the variable names in `src/config/index.ts` with `.env.example` and `docs/api.md`
- **THEN** both new names and defaults SHALL appear in both files
