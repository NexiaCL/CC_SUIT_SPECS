# Capability: sii-status-query

## ADDED Requirements

### Requirement: Envelope status query
The bridge SHALL expose `getEnvelopeStatus`, which queries the SII for the processing state of a
previously submitted envelope using its trackId and the emitter RUT, and returns the state, the
glosa and the accepted, rejected and reparo counts.

#### Scenario: Status retrieved
- **WHEN** `getEnvelopeStatus` is invoked with a valid trackId and emitter RUT
- **THEN** the bridge SHALL return the SII state, glosa and document counts

#### Scenario: Unknown trackId
- **WHEN** the SII does not recognise the trackId
- **THEN** the bridge SHALL return `SII_REJECTED` carrying the SII response, and SHALL NOT present
  the absence of data as an accepted document

### Requirement: Status response parsing is defensive
The bridge SHALL parse the SII status response as XML rather than by unchecked pattern matching, and
SHALL report a parse failure as an error instead of raising an unhandled exception, correcting the
unchecked regular-expression extraction in the superseded implementation.

#### Scenario: Unexpected response shape
- **WHEN** the SII response lacks the expected state element
- **THEN** the bridge SHALL fail with `SII_REJECTED` reporting the raw response, and SHALL NOT throw
  an unhandled error

#### Scenario: Partial response fields
- **WHEN** the response carries a state but no counts
- **THEN** the bridge SHALL return the state with the counts reported as absent rather than zero

### Requirement: Document registry and claim query
The bridge SHALL expose `getDocumentRegistryInfo`, which queries the SII registro/reclamo service
for a document identified by emitter RUT, document type and folio, returning the SII reception date,
the cedible response and the list of historical events with their codes, descriptions, dates and
responsible RUTs.

#### Scenario: Registry information retrieved
- **WHEN** `getDocumentRegistryInfo` is invoked for an accepted document
- **THEN** the bridge SHALL return the reception date, the cedible response and every event the SII
  reports

#### Scenario: Boleta queried
- **WHEN** the query targets a boleta type, which the registro/reclamo service does not cover
- **THEN** the bridge SHALL reject the invocation with `VALIDATION_ERROR` explaining that the
  service applies to DTE types only

### Requirement: Service endpoints are pinned by configuration
The SII service endpoints used by status queries SHALL be resolved from the selected environment and
SHALL NOT reference a WSDL location outside the deployed artifact, removing the developer-machine
temporary path embedded in the superseded generated client.

#### Scenario: Endpoints resolved for certification
- **WHEN** a status query runs with `environment: certification`
- **THEN** it SHALL target the SII certification endpoints only

#### Scenario: No local WSDL reference
- **WHEN** the deployed artifact is inspected
- **THEN** no service client SHALL reference a local filesystem path for its service description

### Requirement: Queries are read-only
Status and registry queries SHALL NOT modify any document, SHALL NOT enqueue work and SHALL NOT
resubmit anything to the SII.

#### Scenario: Query during a failed dispatch
- **WHEN** a status query runs for a document whose dispatch failed
- **THEN** it SHALL report the SII state and SHALL NOT retry the submission
