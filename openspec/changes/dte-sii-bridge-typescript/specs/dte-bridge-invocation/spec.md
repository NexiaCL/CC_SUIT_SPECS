# Capability: dte-bridge-invocation

## ADDED Requirements

### Requirement: Stateless invocation contract
The bridge SHALL expose each capability as a discrete operation invoked with a single
self-contained payload, and SHALL NOT read or write any business database. Every value the
operation needs — emitter data, branch data, document body, assigned folio, CAF, certificate
reference and certificate password, target SII environment — MUST be present in the payload.

#### Scenario: Payload carries all required data
- **WHEN** the platform invokes `signDocument` with emitter, receiver, line items, document type,
  assigned folio, CAF XML, certificate reference and certificate password
- **THEN** the bridge SHALL produce the signed document without querying any database

#### Scenario: Required field missing
- **WHEN** an operation is invoked without a field its contract declares mandatory
- **THEN** the bridge SHALL reject the invocation with a validation error naming every missing
  field, and SHALL NOT contact the SII

#### Scenario: No database connection exists
- **WHEN** the deployed service is inspected for outbound dependencies
- **THEN** it SHALL declare no database client, no database credentials and no VPC attachment

### Requirement: Operation catalogue
The bridge SHALL expose exactly these operations in v1: `signDocument`, `signEnvelope`,
`dispatchEnvelope`, `getToken`, `getEnvelopeStatus`, `getDocumentRegistryInfo`,
`extractTed`, `generateTedBarcode`, and `validateDocument`. Any other operation present in the
superseded Java services SHALL NOT be exposed.

#### Scenario: Unknown operation requested
- **WHEN** a caller invokes an operation name outside the catalogue
- **THEN** the bridge SHALL return a `UNKNOWN_OPERATION` error without side effects

#### Scenario: Retired debug operation is absent
- **WHEN** the deployed function list is inspected
- **THEN** it SHALL contain no encryption oracle (`encriptar`, `desencriptar`) and no seed debug
  endpoint equivalent to the superseded `getSemilla` handler

### Requirement: Response envelope and error taxonomy
Every operation SHALL answer with the project standard envelope: `{ "data": ..., "message": ... }`
on success and `{ "message": ..., "code": ... }` on failure. Error codes SHALL distinguish at least
`VALIDATION_ERROR`, `CERTIFICATE_ERROR`, `CAF_ERROR`, `SIGNATURE_ERROR`, `SII_REJECTED`,
`SII_UNAVAILABLE`, `DUPLICATE_FOLIO` and `INTERNAL_ERROR`.

#### Scenario: SII rejects the envelope
- **WHEN** the SII answers an upload with a non-acceptance state
- **THEN** the bridge SHALL return `SII_REJECTED` together with the SII state code and glosa, and
  SHALL NOT present the failure as a success

#### Scenario: SII is unreachable
- **WHEN** a request to the SII times out or fails at transport level
- **THEN** the bridge SHALL return `SII_UNAVAILABLE` and SHALL mark the work as retryable

### Requirement: Correlation and traceability
Every invocation SHALL accept a `correlationId` supplied by the caller and SHALL echo it in the
response, in every log entry and in every queue message and result notification it emits.

#### Scenario: Correlation id is propagated
- **WHEN** the platform invokes an operation with `correlationId: "abc-123"`
- **THEN** every log line and emitted message for that invocation SHALL carry `correlationId: "abc-123"`

#### Scenario: Correlation id is absent
- **WHEN** a caller omits `correlationId`
- **THEN** the bridge SHALL generate one, use it consistently, and return it to the caller

### Requirement: Caller obligations are explicit
The bridge SHALL NOT assign folios, SHALL NOT persist document state, SHALL NOT retain trackIds and
SHALL NOT reconcile dispatch results. The invoking platform retains ownership of folio sequencing,
CAF custody, document state and reconciliation.

#### Scenario: Folio omitted from the payload
- **WHEN** `signDocument` is invoked without `folio`
- **THEN** the bridge SHALL reject the invocation with `VALIDATION_ERROR` and SHALL NOT derive,
  reserve or increment a folio

#### Scenario: Caller asks the bridge to remember a trackId
- **WHEN** a dispatch completes and returns a trackId
- **THEN** the bridge SHALL publish the trackId in its result notification, SHALL record it only on
  that envelope's submission marker so the result survives a publication failure, and SHALL expose
  no query over it

### Requirement: Access control
Every operation SHALL be reachable only by authenticated callers — Lambda invoke under an IAM
principal, or a private API Gateway route with an API key — and SHALL NOT be exposed as a public
endpoint. Responses SHALL NOT set a wildcard CORS origin in production.

#### Scenario: Unauthenticated HTTP call
- **WHEN** an HTTP request arrives without the required API key
- **THEN** API Gateway SHALL reject it before the function executes

#### Scenario: Production CORS
- **WHEN** the service is deployed to the production stage
- **THEN** `Access-Control-Allow-Origin` SHALL be a configured origin and SHALL NOT be `*`
