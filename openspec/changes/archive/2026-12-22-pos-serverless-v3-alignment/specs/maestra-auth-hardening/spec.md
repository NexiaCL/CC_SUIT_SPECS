# Capability: maestra-auth-hardening

Applies to `CC_SUIT_MAESTRA` only. Source: security review round 1 (`factory/jobs/round-1-security-review.md`),
findings M-6 (JWKS fetch), L-1 (token claims), L-4 (dev-only code in the package), L-5 (database ports) and L-8
(malformed percent encoding). Added to this change under `AGENTS.md` section 7 because the fixes touch the same files as group M.

## ADDED Requirements

### Requirement: The key set is fetched over https with a timeout and a size cap
The API configuration SHALL accept `K2_JWKS_URL` only as an `https:` URL. The scheme `http:` SHALL be accepted
only when the stage is `local` (environment variable `STAGE`) and the host is `localhost`, `127.0.0.1` or `[::1]`.
A missing `STAGE` SHALL count as a stage that is not `local`. The fetcher SHALL abort after 2000 ms and SHALL
refuse a response body larger than 65536 bytes.

#### Scenario: Plain http in a real stage
- **WHEN** `loadApiConfig` receives `K2_JWKS_URL=http://issuer.example/.well-known/jwks.json` and `STAGE=dev`
- **THEN** it SHALL throw an error that names `K2_JWKS_URL` and does not contain the value

#### Scenario: Plain http with no stage
- **WHEN** `loadApiConfig` receives an `http:` URL and no `STAGE`
- **THEN** it SHALL throw the same error

#### Scenario: Local stage with a loopback host
- **WHEN** `STAGE=local` and `K2_JWKS_URL=http://127.0.0.1:3100/.well-known/jwks.json`
- **THEN** the configuration SHALL be accepted

#### Scenario: Local stage with a remote http host
- **WHEN** `STAGE=local` and `K2_JWKS_URL=http://issuer.example/jwks.json`
- **THEN** it SHALL throw an error that names `K2_JWKS_URL`

#### Scenario: Hung issuer
- **WHEN** the issuer does not answer within 2000 ms
- **THEN** the fetch SHALL be aborted and the request SHALL fail closed (500, no 401 claimed)

#### Scenario: Oversized key set
- **WHEN** the response declares or streams more than 65536 bytes
- **THEN** the fetch SHALL fail without parsing the body

### Requirement: The token verifier checks issuer, type and not-before
`TokenVerifier` SHALL require the header `typ` to equal `JWT`, the claim `iss` to equal the configured issuer
(`K2_ISSUER`, required by `loadApiConfig`), and, when the claim `nbf` is present, `nbf` to be a number not later
than the current time. Every failure SHALL return the same `TokenError` as other invalid tokens.

#### Scenario: Wrong issuer
- **WHEN** a correctly signed token has `iss` other than the configured issuer
- **THEN** `verify` SHALL throw `TokenError`

#### Scenario: Missing issuer
- **WHEN** a correctly signed token has no `iss`
- **THEN** `verify` SHALL throw `TokenError`

#### Scenario: Wrong type
- **WHEN** a correctly signed token has header `typ` `support-grant+jwt` or no `typ`
- **THEN** `verify` SHALL throw `TokenError`

#### Scenario: Not yet valid
- **WHEN** a correctly signed token has `nbf` in the future, or `nbf` that is not a number
- **THEN** `verify` SHALL throw `TokenError`

#### Scenario: Valid not-before
- **WHEN** `nbf` equals or precedes the current time
- **THEN** the token SHALL be accepted

### Requirement: Malformed percent encoding in a path answers 400
The router SHALL answer 400 `BAD_REQUEST` when a path segment holds a malformed percent sequence, instead of
raising an exception or answering 404 or 500.

#### Scenario: Bad escape in a parameter
- **WHEN** a request for `GET /v1/stores/%zz` reaches the router
- **THEN** the answer SHALL be 400 with code `BAD_REQUEST` and no handler SHALL run

### Requirement: Development-only code is not packaged
The Lambda zip SHALL contain only `dist/src/**` and production dependencies. `tsconfig.build.json` SHALL NOT
compile `scripts/` or `test-support/` into the zip, so `dist/scripts/dev-server.js` and the fake issuer
(`test-issuer`) are absent.

#### Scenario: Zip content
- **WHEN** the package test lists `.serverless/cc-suit-maestra.zip`
- **THEN** no entry SHALL contain `test-issuer`, `dev-server`, `dist/scripts/` or `dist/test-support/`

### Requirement: Local database ports are bound to the loopback interface
`compose.yaml` SHALL publish the PostgreSQL and PgBouncer ports on `127.0.0.1` only, so the development
credentials are not reachable from the local network.

#### Scenario: Published ports
- **WHEN** a test reads `compose.yaml`
- **THEN** every entry of `ports` of `db` and `pgbouncer` SHALL start with `127.0.0.1:`

### Requirement: Development adapters are unreachable outside the local stage
The fake issuer and the dev server SHALL be built only by `tsconfig.dev.json` into `dist-dev/`, never into the
zip. The dev server SHALL refuse to start when `STAGE` is set to a value other than `local`. The deployed
`composeApi` SHALL verify tokens only through the JWKS key set and SHALL NOT import `test-support/`.

#### Scenario: Dev server in a real stage
- **WHEN** the dev server is started with `STAGE=dev`
- **THEN** it SHALL exit with an error before opening a port or a database connection

#### Scenario: Deployed composition
- **WHEN** a test reads the sources reachable from `src/app/compose.ts` and `src/handlers/*.ts`
- **THEN** none SHALL import `test-support/` or `scripts/`
