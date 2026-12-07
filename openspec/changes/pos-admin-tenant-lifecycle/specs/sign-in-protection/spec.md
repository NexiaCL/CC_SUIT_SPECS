# Capability: sign-in-protection

Origin: security review round 1 (`factory/jobs/round-1-security-review.md`) findings M-4, L-1, L-3, L-4, L-5, L-8
for `CC_SUIT_ADMIN`; factory job 024-security-fixes-admin.

## ADDED Requirements

### Requirement: Sign-in throttling and lockout
`POST /platform/auth/token` (staff) and `POST /auth/token` (tenant) SHALL record each attempt, per account
and per source, in the database before the password hash is compared, using one atomic statement per key so
that concurrent requests cannot exceed the limit. The account key SHALL be a keyed hash of the submitted
identity (staff email, or tenant alias plus email) whether or not the account exists. The source key SHALL be
the `sourceIp` of the API Gateway request context (never `x-forwarded-for`), with IPv6 addresses reduced to
their /64 prefix. After `SIGNIN_MAX_ATTEMPTS_ACCOUNT` (default 5) attempts on one account, or
`SIGNIN_MAX_ATTEMPTS_SOURCE` (default 20) on one source, within `SIGNIN_WINDOW_SECONDS` (default 900), the key
SHALL be locked for `SIGNIN_LOCK_BASE_SECONDS` (default 60) doubling at each further lock up to
`SIGNIN_LOCK_MAX_SECONDS` (default 86400). A locked key SHALL be refused with 429 `TOO_MANY_ATTEMPTS`, a
`Retry-After` header in whole seconds, one generic message, and without running the hash. A successful
sign-in SHALL reset the account counter and give back the source attempt it used.

#### Scenario: Account locks after the limit
- **WHEN** 5 wrong passwords are sent for one staff account and a 6th (even with the right password) follows
- **THEN** the first 5 SHALL answer 401 `INVALID_CREDENTIALS` and the 6th SHALL answer 429 `TOO_MANY_ATTEMPTS` with `Retry-After` 60

#### Scenario: Unknown account behaves like a known one
- **WHEN** 6 attempts are sent for an email that does not exist
- **THEN** the answers SHALL be the same statuses, codes, messages and `Retry-After` as for an existing account

#### Scenario: Concurrent attempts cannot exceed the limit
- **WHEN** 50 wrong passwords are sent in parallel for one account
- **THEN** at most 5 SHALL reach the hash comparison and the rest SHALL answer 429

#### Scenario: Source limit
- **WHEN** one source sends 21 attempts for 21 different accounts within the window
- **THEN** the 21st SHALL answer 429 and a different source SHALL still sign in

#### Scenario: Lock expires and grows
- **WHEN** the lock time has passed and 5 more wrong attempts follow
- **THEN** sign-in SHALL be possible again after the first lock, and the second lock SHALL last 120 seconds

#### Scenario: Success resets the account
- **WHEN** 4 wrong attempts are followed by a correct one and then 4 wrong ones
- **THEN** no answer SHALL be 429

#### Scenario: Tenant sign-in is protected the same way
- **WHEN** the same sequence is sent to `POST /auth/token`
- **THEN** the behaviour SHALL be identical, and a different tenant alias with the same email SHALL be a different account key

#### Scenario: Lock is audited
- **WHEN** a staff account becomes locked
- **THEN** one `staff.signin_locked` platform audit row SHALL be written without the email or the password

### Requirement: Token issuance and verification checks
Access tokens SHALL carry `nbf` equal to `iat`. Verification SHALL require header `typ` `JWT`, `iss` equal to
the configured issuer, `aud` equal to the expected audience, `nbf` and `iat` not later than now plus 60
seconds of skew, and `exp` strictly after now. The contract schema `contracts/k2/access-token-claims.v1.schema.json`
SHALL list `nbf`.

#### Scenario: Wrong issuer
- **WHEN** a token signed by the active key carries `iss` of another issuer
- **THEN** verification SHALL fail with `TOKEN_INVALID`

#### Scenario: Not yet valid
- **WHEN** a token has `nbf` 61 seconds after the clock
- **THEN** verification SHALL fail with `TOKEN_INVALID`, and with `nbf` 60 seconds ahead it SHALL pass

#### Scenario: Wrong header type
- **WHEN** a support-grant document (`typ` `support-grant+jwt`) is presented as an access token
- **THEN** verification SHALL fail with `TOKEN_INVALID`

### Requirement: Least-privilege function configuration
`serverless.yml` SHALL declare environment variables per function. The `k1Relay` function SHALL receive only the
platform database variables, the event path and `ADAPTERS`; it SHALL NOT receive the tenant database password,
`K1_SERVICE_KEY` or the sign-in key. `provider.environment` SHALL hold no secret.

#### Scenario: Relay has no unrelated secret
- **WHEN** the configuration test reads `serverless.yml`
- **THEN** `functions.k1Relay.environment` SHALL contain no key among `DB_PASSWORD`, `K1_SERVICE_KEY`, `SIGNIN_THROTTLE_KEY` and `provider.environment` SHALL contain no key whose name ends in `PASSWORD` or `KEY`

#### Scenario: Relay runtime needs only its variables
- **WHEN** the relay runtime is created with only the platform database variables
- **THEN** it SHALL start, and the same environment SHALL NOT start the API runtime

### Requirement: Local adapters are unreachable outside the local stage
Every factory that builds a file key store, file mailbox, JSON-lines publisher or static service key SHALL
refuse to run unless `ADAPTERS` is exactly `local`, independently of the Lambda wrapper. The refusal SHALL name
the variable and not its value.

#### Scenario: Factory refuses
- **WHEN** `createRuntime` or `createRelayRuntime` is called with `ADAPTERS` `aws`, empty or unset
- **THEN** it SHALL throw a `ConfigurationError` naming `ADAPTERS` and open no pool

### Requirement: Local database ports bind to loopback
`compose.yaml` SHALL publish the PostgreSQL and PgBouncer ports on `127.0.0.1` only.

#### Scenario: Compose ports
- **WHEN** the compose file is parsed
- **THEN** every published port SHALL start with `127.0.0.1:`

### Requirement: Malformed path encoding
A path with a malformed percent sequence in a parameter segment SHALL answer 400 `INVALID_PATH`, not 500.

#### Scenario: Bad escape
- **WHEN** `GET /platform/tenants/%zz` is requested
- **THEN** the answer SHALL be 400 `INVALID_PATH` with the error body shape and `x-correlation-id`

### Requirement: Console content security policy and test artefacts
The production build of the web console SHALL carry a Content-Security-Policy generated at build time from the
API origin of `config.json` (`web/scripts/csp.mjs`, run by `npm run build`): a meta element in `dist` index.html with
`default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; font-src 'self'; connect-src 'self' <api origin>; object-src 'none'; base-uri 'self'; form-action 'self'`,
and a `dist` file `security-headers.json` with the same policy plus `frame-ancestors 'none'` (not enforceable in a
meta element), `x-content-type-options`, `referrer-policy` and `x-frame-options` for the static host. The dev
server is not covered, because its injected scripts need an inline allowance. `check-build` SHALL fail when the
policy is missing, allows `unsafe-eval` or inline scripts, or when the header file lacks `frame-ancestors`.
Playwright configuration SHALL set `trace` to `off` and no video, because a trace stores request bodies with the
staff password. Screenshots stay on failure (password fields render masked).

#### Scenario: Policy generated
- **WHEN** `applyCsp` runs on a build folder whose `config.json` has `apiBaseUrl` `https://api.example.test`
- **THEN** index.html SHALL have exactly one policy meta element after the charset (also after a second run) and `security-headers.json` SHALL include `frame-ancestors 'none'`

#### Scenario: Unsafe apiBaseUrl
- **WHEN** `apiBaseUrl` is missing, not http(s), or contains `;`, a quote, a comma or whitespace
- **THEN** the build step SHALL fail and write nothing

#### Scenario: Check-build rejects a weak policy
- **WHEN** the built policy contains `unsafe-eval` or `script-src ... 'unsafe-inline'`, or has no `object-src 'none'`
- **THEN** `check-build` SHALL fail

#### Scenario: No traces
- **WHEN** the Playwright config is read
- **THEN** `use.trace` SHALL be `off`
