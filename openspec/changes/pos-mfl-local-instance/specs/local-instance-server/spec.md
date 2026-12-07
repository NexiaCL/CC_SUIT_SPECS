# Capability: local-instance-server

`services/local-instance/src/{server,main,config,http}/`. Detail in `design.md` D1, D2, D9. The container is built from the E6 image definition.

## ADDED Requirements

### Requirement: Two route groups, two envelopes
`/fiscal/v1/{sign,consult,folio-status,reconcile,submission-status}` SHALL answer with the port envelope of `pos-mfl-fiscal-port` D7.1 and `X-Fiscal-Port-Version`. `/instance/v1/*` SHALL answer with the envelope of `pos-mfl-admin-api-contracts` D2. Any other path under `/fiscal/v1/` SHALL answer `UNKNOWN_OPERATION` 404 and another method on a known route 405 with the same code. `/healthz` SHALL answer `{"status":"ok"}` and nothing else.

#### Scenario: Unknown operation
- **WHEN** `GET /fiscal/v1/`, `POST /fiscal/v1/sign/extra` and `POST /fiscal/v1/export-certificate` are called
- **THEN** each SHALL answer 404 `UNKNOWN_OPERATION` in the port envelope with no stack

#### Scenario: Method
- **WHEN** `GET /fiscal/v1/sign` is called
- **THEN** the answer SHALL be 405 with code `UNKNOWN_OPERATION`

#### Scenario: Body limits
- **WHEN** a 262,145-byte body is posted to `/fiscal/v1/sign` and a 1,048,577-byte body to `/instance/v1/devices/registrations`
- **THEN** both SHALL answer 413 `PAYLOAD_TOO_LARGE` in their own envelopes

#### Scenario: Envelopes never mixed
- **WHEN** an error is produced on each group
- **THEN** the `/fiscal/v1/` body SHALL have `apiVersion` and `retryHint` and the `/instance/v1/` body SHALL have `correlationId` and no `retryHint`

### Requirement: Health and status
`GET /instance/v1/health` SHALL need no credential, SHALL answer 200 for `ok` and `degraded` and 503 for `unavailable` with the same body shape, and SHALL carry no tenant, store, count or lease data. `GET /instance/v1/status` SHALL need the LAN credentials and SHALL list the blockers of E7b D7.

#### Scenario: Degraded
- **WHEN** the lease is expired
- **THEN** health SHALL be 200 `degraded` and status SHALL list `lease_expired`, and a sign SHALL answer `LEASE_EXPIRED`

#### Scenario: Database down
- **WHEN** the database connection is refused
- **THEN** health SHALL be 503 `unavailable` and `/healthz` SHALL still answer 200

#### Scenario: Health is rate limited
- **WHEN** one source calls health 121 times in a minute
- **THEN** the 121st SHALL be 429 `RATE_LIMITED`

### Requirement: TLS and start rules
With `TLS_CERT_FILE` and `TLS_KEY_FILE` the server SHALL serve HTTPS and print `pin-sha256=` followed by the 43-character base64url SHA-256 of the SPKI; it SHALL never print the key. Without them it SHALL start only on a loopback host with `STAGE=local`.

#### Scenario: Pin
- **WHEN** the server starts with a generated test certificate
- **THEN** the printed pin SHALL equal the pin computed by the test from the certificate

#### Scenario: Refuse insecure start
- **WHEN** `LOCAL_INSTANCE_HOST` is `0.0.0.0` and no certificate is configured
- **THEN** the process SHALL exit non-zero with a message naming the two settings

#### Scenario: Image scan
- **WHEN** `npm run check:image` runs on the built image
- **THEN** it SHALL find no key file, PEM private block, `RSASK`, `.env` or `AKIA`, and the user SHALL be uid 10001

### Requirement: The server passes the port conformance
The `mfl-local` target SHALL pass the 57 cases of the capabilities base, lease, clock, limits, scope, revocation, outbox-control and http-binding through the real HTTP server.

#### Scenario: Suite
- **WHEN** `registerConformance` runs against the server with a registered test terminal
- **THEN** 57 cases SHALL pass, 6 SHALL be skipped with reasons (5 registry-check, 1 deterministic), and none SHALL fail

#### Scenario: No credential
- **WHEN** `useCredential('none')` is used
- **THEN** every operation SHALL answer 401 `UNAUTHENTICATED`
