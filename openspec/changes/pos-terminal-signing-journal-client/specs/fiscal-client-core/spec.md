# Capability: fiscal-client-core

`packages/fiscal-client`. One instance, bounded waits, bounded query, version window. Design D1 to D3. Tests use `createTestSigner()` of the vendored package through its HTTP handler behind an in-memory `fetch`, with fake clocks.

## ADDED Requirements

### Requirement: The client wraps the port with timeouts and no retry of sign
`createFiscalClient` SHALL call `sign` once per call with the bounded wait `signMs` (5,000 ms), SHALL return a timeout as `REQUEST_TIMEOUT` and a transport failure as `TRANSPORT_ERROR` (both `retryHint` `consult_first`), SHALL never repeat a `sign`, and SHALL add only a `requestId` when the caller gave none.

#### Scenario: Normal sign
- **WHEN** a valid receipt request is signed through the test signer handler
- **THEN** the result SHALL be `ok` with `result` `signed`, and the handler SHALL have received exactly 1 request

#### Scenario: Slow instance
- **WHEN** the handler does not answer within 5,000 ms (fake clock advanced)
- **THEN** the result SHALL be an error with code `REQUEST_TIMEOUT` and `retryHint` `consult_first`, and the handler SHALL have received 1 `sign`

#### Scenario: Dropped connection
- **WHEN** the handler rejects (a dropped connection)
- **THEN** the result SHALL be `TRANSPORT_ERROR` with `origin` `client`

#### Scenario: No retry after an error
- **WHEN** the instance answers `NO_INSTANCE`-class errors, `LEASE_EXPIRED` or `INTERNAL_ERROR`
- **THEN** the client SHALL return them and make no second `sign`

#### Scenario: Request id
- **WHEN** the caller omits `requestId`
- **THEN** a UUID v4 from `SecureRandomPort` SHALL be added and the caller's own `signingKey`, `inDoubt` and `document` SHALL be unchanged byte for byte

### Requirement: Bounded query by key
`consult` SHALL call the port up to 3 times, the second and third 1,000 ms after the previous attempt ended, each bounded by 3,000 ms, SHALL stop at the first `ok` answer or at an error that repeating cannot change, SHALL wait a `RATE_LIMITED` answer's `retryAfterSeconds` (at most 3,000 ms), and SHALL never write.

#### Scenario: Signed found on the second attempt
- **WHEN** the first attempt times out and the second answers `signed`
- **THEN** the result SHALL be `ok` with status `signed` and the handler SHALL have received 2 consults

#### Scenario: Three failures
- **WHEN** all 3 attempts fail by transport
- **THEN** the result SHALL be the last error and the elapsed fake time SHALL be at most 3,000 + 1,000 + 3,000 + 1,000 + 3,000 ms

#### Scenario: Not repeated for a definite error
- **WHEN** the first attempt answers `UNAUTHENTICATED`
- **THEN** no further attempt SHALL be made

#### Scenario: Not found
- **WHEN** the instance answers `not_found`
- **THEN** the result SHALL be `ok` with status `not_found` and no further attempt

#### Scenario: Read only
- **WHEN** consult runs against a handler with a counter of numbers consumed
- **THEN** the counter SHALL not change

### Requirement: Worst case wait is stated
The package SHALL export `WORST_CASE_UNKNOWN_MS` equal to `signMs + 3 x consultMs + 2 x 1000` (16,000 with the defaults) and a test SHALL recompute it from the configured timeouts.

#### Scenario: Value
- **WHEN** the defaults are used
- **THEN** the constant SHALL be 16,000, and with `signMs` 2,000 and `consultMs` 1,000 it SHALL be 7,000

### Requirement: Version window
An `UNSUPPORTED_API_VERSION` answer whose `supportedVersions` lacks `"1"`, or a success whose `X-Fiscal-Port-Version` has another major, SHALL set `updateRequired` true until a later answer succeeds with a supported version; the error SHALL be returned unchanged.

#### Scenario: Instance speaks only version 2
- **WHEN** the handler answers 426 with `supportedVersions` `["2"]`
- **THEN** `updateRequired` SHALL be true and the error SHALL be returned as received

#### Scenario: Later success
- **WHEN** a later `sign` succeeds with port version `1.0.0`
- **THEN** `updateRequired` SHALL be false

#### Scenario: Minor difference
- **WHEN** the header is `1.2.0` and the client's contract is `1.0.0`
- **THEN** the call SHALL succeed and `updateRequired` SHALL stay false

### Requirement: Independent of the domain package and of any signing code
`packages/fiscal-client` SHALL import only the vendored fiscal port, the types of `@cc-suit/store-ports` and the type `HttpPort` of `@cc-suit/device-ports`, SHALL contain no proof builder, body hash or key registration for the LAN (the injected fetch from `createLanFetch` of P04 does that), SHALL satisfy the shape of `FiscalGateway` structurally, and SHALL contain no `N2`.

#### Scenario: Import graph
- **WHEN** the import scan runs
- **THEN** it SHALL find no `@cc-suit/pos-core`, no `node:*`, no `@angular` and no signing library

#### Scenario: Structural gateway
- **WHEN** the client is assigned to a variable of the type of `FiscalGateway` in a type test
- **THEN** it SHALL compile

#### Scenario: No N2
- **WHEN** the package source is searched for the text `N2`
- **THEN** it SHALL find none

### Requirement: Results carry no secrets
Client events and errors SHALL carry codes, instance kind and timings only, never a request body, a response body, a token or a receiver.

#### Scenario: Spy
- **WHEN** a full sign, consult and probe cycle runs with an event spy and a logger spy
- **THEN** no captured value SHALL contain the document, the receiver's name, the bearer token or the proof
