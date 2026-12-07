# Capability: chile-signer-and-submitter

`packages/country-cl/src/signer/` and `src/submitter/`. Implements `DocumentSigner` and `DocumentSubmitter` of `pos-mfl-fiscal-port` D8. Detail in `design.md` D4, D5. The bridge contract K8 is not changed.

## ADDED Requirements

### Requirement: The signer signs through the library inside the scoped callback
`documentSigner.profile` SHALL be `cl-sii-dte-v1`. `sign` SHALL complete the unsigned payload with the issuer from the injected `IssuerDirectory` (its real adapter reads the E7b `IssuerData` of `getLegalEntityIssuer` through an injected `IssuerReader` port that the hosting instance implements, S-1 amendments A-18 and A-24; the package makes no HTTP call itself) and with the CAF supplied by `useSigningMaterial`, SHALL call the copied `signDocument` and SHALL return bytes equal to those the bridge code produces for the same inputs. It SHALL refuse environment `test`, and SHALL pass the environment to the library explicitly with no default.

#### Scenario: Byte parity with a vector
- **WHEN** the signer signs the payload of vector V01 of M01 with the seeded certificate and CAF (handle created with `createKeyHandle`) and the clock of the vector
- **THEN** the signed bytes SHALL equal the committed vector bytes

#### Scenario: Issuer fields come from the legal entity
- **WHEN** the real `IssuerDirectory` adapter maps an E7b `IssuerData` (the example `getLegalEntityIssuer.success`) with `giro`, `acteco`, `comuna`, `branchCode`, `resolutionNumber` and `resolutionDate` set
- **THEN** `ChileIssuer` SHALL carry `giro`, `acteco` (each six-digit string converted to the number the bridge type `acteco` takes), `comuna`, `codigoSucursalSii` equal to `branchCode` and `resolucion` with `numeroResolucion` equal to `resolutionNumber` and `fechaResolucion` equal to `resolutionDate`, and the signed bytes SHALL carry the same values

#### Scenario: Missing issuer field
- **WHEN** the `IssuerData` has `comuna` null
- **THEN** `issuerOf` SHALL reject with the port error `VALIDATION_ERROR` and `details.field` `comuna`, `sign` SHALL reject with the same error, and no material SHALL be requested

#### Scenario: Issuer data is read through the instance and cached
- **WHEN** `issuerOf` is called twice within the cache TTL (default 300 seconds, a constructor option, placeholder) and then once after it, with a fake `IssuerReader` that counts calls
- **THEN** the reader SHALL be called once for the first two calls and once more after the TTL, an unchanged `etag` after the TTL SHALL keep the cached `ChileIssuer`, a changed `etag` SHALL replace it, and the reader SHALL be given only the `legalEntityId` of the context

#### Scenario: Reader unavailable
- **WHEN** the TTL has expired and the reader rejects, and a previous answer exists
- **THEN** `issuerOf` SHALL return the previous `ChileIssuer` (the branch instance keeps signing offline); with no previous answer it SHALL reject with the reader's error unchanged and no material SHALL be requested

#### Scenario: Missing member of IssuerData
- **WHEN** the reader answers an `IssuerData` with `branchCode` null, or with `acteco` empty
- **THEN** `issuerOf` SHALL reject with the port error `VALIDATION_ERROR` and `details.field` equal to the E7b member name (`branchCode` or `acteco`), and a rejected answer SHALL NOT be cached as good

#### Scenario: Environment test refused
- **WHEN** `context.environment` is `test`
- **THEN** `sign` SHALL reject with code `ENVIRONMENT_NOT_SIGNABLE` and no material SHALL be requested

#### Scenario: Foreign handle
- **WHEN** `context.keys` is a handle of the E6 fake custody
- **THEN** `sign` SHALL reject with `KEY_NOT_FOUND` and the message SHALL contain no key text

#### Scenario: Representation
- **WHEN** a receipt is signed
- **THEN** `representation.barcode.format` SHALL be `pdf417`, `encoding` `base64_png`, `printLines` SHALL be non-empty, `verificationText` SHALL be null and `authority` SHALL be null

#### Scenario: No key in the result or logs
- **WHEN** the result and every logged string of a signing run are scanned for the markers and the CAF text
- **THEN** none SHALL be found

### Requirement: Verify detects tampering and mismatch
`verify(signed, expected)` SHALL return `valid: true` for bytes produced by `sign` with the expected assignment, and failures named `stamp`, `schema`, `signature` or `assignment` otherwise.

#### Scenario: Tamper
- **WHEN** one byte of the TED, one of the signature value and one of the body are changed in turn
- **THEN** `verify` SHALL return `valid: false` each time with at least one failure name

#### Scenario: Wrong number
- **WHEN** `expected.number` differs from the signed folio
- **THEN** `failures` SHALL contain `assignment`

### Requirement: Stable correlation id, one batch per document
`correlationId(ref)` SHALL equal `mfl:<legalEntityRef>:<typeCode>:<number>`, SHALL be equal on every call for one reference and SHALL differ for different numbers. `plan(items)` SHALL return one batch per item with `batchKey` equal to the correlation id.

#### Scenario: Stability and uniqueness
- **WHEN** `correlationId` is called 3 times for one reference and for 1,000 consecutive numbers
- **THEN** the three values SHALL be equal and the 1,000 values SHALL be distinct

#### Scenario: Plan
- **WHEN** `plan` receives 7 items
- **THEN** it SHALL return 7 batches of one item each

### Requirement: Results of the bridge are read conservatively
`interpret(result)` SHALL map the three bridge channels as in `design.md` D5, SHALL return `in_doubt` with `SII_IN_DOUBT` for any unrecognised channel or body, and SHALL never return `accepted` or `rejected` for a `bridge-status` result while `sii-status-map.json` is empty.

#### Scenario: Notification accepted
- **WHEN** a `bridge-notification` body has `outcome: "accepted"`, `trackId` `"T1"`, `estado` `"E"` and `glosa` `"G"`
- **THEN** the interpretation SHALL be `accepted` with `authority { reference: "T1", state: "E", text: "G" }`

#### Scenario: Duplicate number
- **WHEN** a `bridge-error` body has code `DUPLICATE_FOLIO`
- **THEN** the interpretation SHALL be `failed` with `DUPLICATE_FOLIO` and `retry` SHALL return `{ retry: false, reason: 'manual_queue' }`

#### Scenario: Unknown body
- **WHEN** `interpret` receives `{ channel: "x", httpStatus: 200, body: "<html>" }`
- **THEN** the outcome SHALL be `in_doubt` with `SII_IN_DOUBT`

#### Scenario: Status answer is never decisive
- **WHEN** a `bridge-status` body has `estado` `"anything"`
- **THEN** the outcome SHALL be `in_doubt` and `authority.state` SHALL be `"anything"`

### Requirement: Retry table and hold window
`retry` SHALL follow the table of `design.md` D1 for `failed` with `SII_UNAVAILABLE` or null code (60, 120, 240, 480, 960, 1,920, then 3,600 seconds, 20 attempts) and SHALL never return `retry: true` for `rejected`, `accepted` or `in_doubt`. `holdWindowSeconds(kind)` SHALL equal the value of `hold.json` for every kind.

#### Scenario: Backoff
- **WHEN** `retry(1..8, 'failed', 'SII_UNAVAILABLE')` is evaluated
- **THEN** the delays SHALL be 60, 120, 240, 480, 960, 1920, 3600, 3600

#### Scenario: Attempts exhausted
- **WHEN** `retry(20, 'failed', 'SII_UNAVAILABLE')` is evaluated
- **THEN** the result SHALL be `{ retry: false, reason: 'manual_queue' }` and the sum of the delays of attempts 1 to 19 SHALL equal 50,580 seconds, computed by the test from the table

### Requirement: Submission profile without the signer
The package SHALL export `@cc-suit/country-cl/submission` with `createChileSubmissionProfile()` returning the submitter, the correction policy and the profile data, and the module closure of that entry SHALL NOT reach `@cc-suit/mfl-signing-cl`, `node-forge`, `xml-crypto` or `@xmldom/xmldom`.

#### Scenario: Closure
- **WHEN** a test follows the import graph from `src/submission.ts`
- **THEN** it SHALL reach none of the four banned modules

#### Scenario: Same behaviour
- **WHEN** the submitter of the subpath and the submitter of the full plug-in answer the same 1,000 references and the same 20 interpretation fixtures
- **THEN** all answers SHALL be equal
