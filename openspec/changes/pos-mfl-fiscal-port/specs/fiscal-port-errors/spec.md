# Capability: fiscal-port-errors

The error envelope and the error code catalogue of port v1 (`catalogue/errors.v1.json`,
`schemas/v1/error.schema.json`, `src/errors.ts`). The table of 32 codes is in `design.md` D7.2.

## ADDED Requirements

### Requirement: Error envelope
Every error SHALL be returned as `{ apiVersion, requestId, error: { code, message, retryHint, correlationId,
details } }` and typed as `PortError` (the same fields plus `origin` and `httpStatus`). `retryHint` SHALL be one
of `none`, `same_instance`, `other_instance`, `consult_first`. `message` SHALL be at most 200 characters and
SHALL NOT contain request content, personal data, a key, a stack trace or a tenant, store or terminal name.
`code` SHALL be an open set for consumers.

#### Scenario: Validation error shape
- **WHEN** an instance rejects an invalid request
- **THEN** the body SHALL validate against `error.schema.json`, and `details.violations` SHALL list each violation as a JSON Pointer path and a rule name

#### Scenario: No personal data in a message
- **WHEN** an invoice with receiver name "Maria Perez" is rejected for `TOTALS_MISMATCH`
- **THEN** the `message` and `details` SHALL NOT contain the receiver name or tax id

#### Scenario: Unknown code at the consumer
- **WHEN** a consumer meets a code absent from its catalogue
- **THEN** it SHALL act on `retryHint` and the HTTP status class

### Requirement: Catalogue of 32 codes
The catalogue SHALL contain exactly these 32 codes, each with HTTP status (or none), origin, `retryHint` and
the detail keys of design D7.2: `VALIDATION_ERROR`, `UNKNOWN_OPERATION`, `UNSUPPORTED_API_VERSION`,
`PAYLOAD_TOO_LARGE`, `UNAUTHENTICATED`, `SCOPE_VIOLATION`, `DOCUMENT_KIND_NOT_ALLOWED`, `TOTALS_MISMATCH`,
`LIMIT_AMOUNT_EXCEEDED`, `RATE_LIMITED`, `KEY_REUSED_DIFFERENT_PAYLOAD`, `KEY_SIGNED_ELSEWHERE`,
`REGISTRY_UNREACHABLE`, `LEASE_EXPIRED`, `LEASE_EXHAUSTED`, `INSTANCE_REVOKED`, `CLOCK_ANOMALY`,
`CERTIFICATE_ERROR`, `CAF_ERROR`, `SIGNATURE_ERROR`, `INSTANCE_UNAVAILABLE`, `INTERNAL_ERROR`,
`DUPLICATE_FOLIO`, `SII_IN_DOUBT`, `SII_REJECTED`, `SII_UNAVAILABLE`, `DUPLICATE_SALE_KEY`, `NO_INSTANCE`,
`REQUEST_TIMEOUT`, `TRANSPORT_ERROR`, `NON_FISCAL_DOCUMENT`, `INVALID_RESPONSE`. The TypeScript union
`ErrorCode`, the JSON catalogue and the table in the spec SHALL list the same codes.

#### Scenario: Catalogue and type agree
- **WHEN** the unit test compares the codes of `catalogue/errors.v1.json` with the `ErrorCode` union and with `CONTRACT.json.errorCodeCount`
- **THEN** all three SHALL list the same 32 codes

#### Scenario: Names shared with the bridge
- **WHEN** the codes `CERTIFICATE_ERROR`, `CAF_ERROR`, `SIGNATURE_ERROR`, `INTERNAL_ERROR`, `DUPLICATE_FOLIO`, `SII_IN_DOUBT`, `SII_REJECTED`, `SII_UNAVAILABLE`, `VALIDATION_ERROR` and `UNKNOWN_OPERATION` are compared with `components.schemas.ErrorCode` of `../DTE-SII-BRIDGE/docs/api-spec.yml` when the sibling exists
- **THEN** each SHALL be present there under the same spelling (the test is skipped with a warning when the sibling is missing)

### Requirement: Lease and registry codes
`LEASE_EXPIRED` (HTTP 503, `other_instance`) SHALL carry `details.reason` `expired` or `restore_pending_renewal`.
An instance restored from a backup SHALL answer `LEASE_EXPIRED` with `restore_pending_renewal` until its lease
is renewed. `LEASE_EXHAUSTED` (503, `other_instance`) SHALL be answered when every number of the lease is used.
`KEY_REUSED_DIFFERENT_PAYLOAD` (409, `none`) SHALL carry both hashes. `KEY_SIGNED_ELSEWHERE` (409, `none`) SHALL
carry `instanceId`, `instanceKind`, `kind`, `series` and `number`. `REGISTRY_UNREACHABLE` (503, `same_instance`)
SHALL be used only for the fail-closed case.

#### Scenario: Restored instance
- **WHEN** an instance is restored and its lease has not been renewed
- **THEN** `sign` SHALL answer `LEASE_EXPIRED` with `details.reason: "restore_pending_renewal"`

#### Scenario: Lease used up
- **WHEN** the last number of the lease was assigned and another key arrives
- **THEN** the instance SHALL answer `LEASE_EXHAUSTED` and `folioStatus.leaseState` SHALL be `exhausted`

### Requirement: Error atomicity and unknown outcome
Every code of origin `instance` except `INTERNAL_ERROR` SHALL be answered before any commit: no number assigned
and nothing stored. `INTERNAL_ERROR`, `REQUEST_TIMEOUT`, `TRANSPORT_ERROR` and `INVALID_RESPONSE` SHALL carry
`retryHint: "consult_first"`: the caller SHALL query by `signingKey` (`consult`, or `reconcile` for a batch)
before it resends to another instance.

#### Scenario: Failover after an atomic error
- **WHEN** an instance answers `LEASE_EXPIRED` and the terminal then signs the same key on another instance
- **THEN** the first instance SHALL hold no document for the key (`consult` answers `not_found`)

#### Scenario: Lost response after commit
- **WHEN** the test signer commits a sign and the fault `dropResponseAfterCommit` makes the client see `REQUEST_TIMEOUT`
- **THEN** `consult` with the same key SHALL answer `signed`, and the number SHALL have been consumed once

### Requirement: Submission codes are statuses, not call errors
The codes `DUPLICATE_FOLIO`, `SII_IN_DOUBT`, `SII_REJECTED`, `SII_UNAVAILABLE` and `DUPLICATE_SALE_KEY` SHALL
appear only as `lastError.code` of `submissionStatus` results and SHALL have no HTTP status. They SHALL be
carried verbatim from the bridge notification or from the central outbox. A profile other than Chile adds its
own codes in a minor release.

#### Scenario: Duplicate folio at the bridge
- **WHEN** the outbox records the bridge answer `DUPLICATE_FOLIO` for a document
- **THEN** `submissionStatus` SHALL show `lastError.code: "DUPLICATE_FOLIO"` and `sign` SHALL NOT return it as an error

#### Scenario: Held pair
- **WHEN** the central outbox holds two documents with one signing key
- **THEN** `submissionStatus` SHALL show `status: "held"` and `lastError.code: "DUPLICATE_SALE_KEY"`

### Requirement: Client-origin codes and no instance
`NO_INSTANCE`, `REQUEST_TIMEOUT`, `TRANSPORT_ERROR`, `NON_FISCAL_DOCUMENT` and `INVALID_RESPONSE` SHALL be created
by the port client or by a relay, never by a signing instance. `NO_INSTANCE` SHALL mean that no configured
instance answered (local, standby and cloud). There is no contingency level N2: the consequence for the sale
(no document, sale blocked, cart suspendable) is a rule of P24 and not of this contract. `NON_FISCAL_DOCUMENT`
SHALL be returned by `assertFiscalGrade` for a response with `nonFiscal: true` or `instance.kind: "test"`.

#### Scenario: Every instance failed
- **WHEN** a client composed over three instances gets `LEASE_EXPIRED`, `TRANSPORT_ERROR` and `INSTANCE_UNAVAILABLE`
- **THEN** the composed result SHALL be `NO_INSTANCE` with `details.tried` listing the three kinds and codes

#### Scenario: Test document in production
- **WHEN** `assertFiscalGrade` receives a test-signer response
- **THEN** it SHALL return `NON_FISCAL_DOCUMENT`

### Requirement: Scope and authentication codes
`UNAUTHENTICATED` (401) SHALL be answered for a missing or invalid credential. `SCOPE_VIOLATION` (403) SHALL be
answered for a valid credential used outside its tenant, store or terminal, and its message and details SHALL NOT
name the owner of the scope. Limits SHALL answer `LIMIT_AMOUNT_EXCEEDED` (422, `limit` and `requested`),
`RATE_LIMITED` (429, `retryAfterSeconds`) or `DOCUMENT_KIND_NOT_ALLOWED` (422, `kind`).

#### Scenario: Credential of another terminal's scope
- **WHEN** a request arrives with a credential outside the instance's scope
- **THEN** the instance SHALL answer `SCOPE_VIOLATION` and the message SHALL contain no tenant, store or terminal identifier

#### Scenario: Rate limit
- **WHEN** the third request in one minute exceeds a limit of 2
- **THEN** the instance SHALL answer HTTP 429 `RATE_LIMITED` with `retryAfterSeconds` and a `Retry-After` header
