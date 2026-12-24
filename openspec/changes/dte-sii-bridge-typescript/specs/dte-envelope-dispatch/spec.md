# Capability: dte-envelope-dispatch

## ADDED Requirements

### Requirement: Envelope assembly
The bridge SHALL wrap one or more signed documents in an `EnvioDTE` envelope, or signed boletas in an
`EnvioBOLETA` envelope, with a `Caratula` built from payload data: emitter RUT, sender RUT derived
from the certificate, receiver RUT, SII resolution date and number, and the per-type document
subtotals. The envelope itself SHALL be signed.

#### Scenario: Envelope for the SII
- **WHEN** an envelope is assembled for submission
- **THEN** its `Caratula` receiver RUT SHALL be the SII RUT `60803000-K`

#### Scenario: Envelope copy for the receiver
- **WHEN** the caller requests the receiver copy of the envelope
- **THEN** the bridge SHALL produce a second signed envelope whose `Caratula` carries the document
  receiver instead of the SII, as the superseded implementation did

#### Scenario: Subtotals per document type
- **WHEN** an envelope carries documents of more than one type
- **THEN** the `Caratula` SHALL declare one subtotal entry per document type with the correct count

### Requirement: Dispatch through a queue
The bridge SHALL enqueue each envelope for asynchronous submission rather than uploading it inline,
and a queue consumer SHALL perform the submission. The enqueue operation SHALL return before the SII
is contacted.

#### Scenario: Envelope enqueued
- **WHEN** `dispatchEnvelope` is invoked with a signed envelope
- **THEN** the bridge SHALL place one message on the dispatch queue and return an accepted response
  carrying the `correlationId`

#### Scenario: Consumer submits the envelope
- **WHEN** the consumer receives a queue message
- **THEN** it SHALL obtain a token, upload the envelope to the SII and publish the result

### Requirement: Folio-level deduplication
Before enqueueing, the bridge SHALL claim the folio by writing the envelope to its deterministic
archive key (environment, normalised emitter RUT, document type, folio) with a condition that fails
if the key already exists. The queue deduplication id and the consumer's in-memory submission key
SHALL be derived from the same tuple, so no layer treats two environments as one folio. A failed claim SHALL be answered
`DUPLICATE_FOLIO` and SHALL NOT enqueue anything. The queue SHALL additionally deduplicate on the
tuple emitter RUT, document type and folio as a second layer, so the same folio is never submitted
to the SII twice by concurrent or repeated invocations.

#### Scenario: Duplicate dispatch of the same folio
- **WHEN** a second invocation dispatches an emitter RUT, document type and folio whose archive key
  already exists
- **THEN** the bridge SHALL answer `DUPLICATE_FOLIO`, SHALL NOT enqueue a message and SHALL NOT
  overwrite the archived envelope

#### Scenario: Concurrent dispatch of the same folio
- **WHEN** two invocations claim the same folio concurrently
- **THEN** exactly one claim SHALL succeed and exactly one message SHALL reach the consumer

#### Scenario: Same folio in two environments
- **WHEN** a folio is dispatched to `certification` and the same emitter, type and folio is then
  dispatched to `production`
- **THEN** both SHALL be claimed independently and neither SHALL be answered `DUPLICATE_FOLIO`

#### Scenario: Same folio with a different document date
- **WHEN** the same environment, emitter, type and folio is dispatched twice with different
  `fechaEmision` values
- **THEN** the second SHALL be answered `DUPLICATE_FOLIO`

#### Scenario: Different folios dispatch independently
- **WHEN** two invocations enqueue different folios of the same emitter and type
- **THEN** both SHALL be delivered and submitted

### Requirement: A claimed folio is never stranded
The folio claim SHALL record the claiming `correlationId` on the archived object. A retry carrying
the same `correlationId` as the existing claim SHALL be treated as a resumption and SHALL proceed to
enqueue, so a folio claimed by a dispatch whose enqueue failed can always be completed. Only a
different `correlationId` SHALL be answered `DUPLICATE_FOLIO`.

#### Scenario: Enqueue fails after the claim succeeds
- **WHEN** the conditional write succeeds and the queue send then fails
- **THEN** the bridge SHALL return a retryable `INTERNAL_ERROR` carrying the archive reference and
  the `correlationId`, and SHALL NOT delete or overwrite the archived object

#### Scenario: Caller retries the failed dispatch
- **WHEN** the caller retries with the same `correlationId` and the claim already exists with that
  `correlationId`
- **THEN** the bridge SHALL enqueue the envelope and succeed, instead of answering `DUPLICATE_FOLIO`

#### Scenario: A different caller finds the folio claimed
- **WHEN** a dispatch arrives for a folio whose claim carries a different `correlationId`
- **THEN** the bridge SHALL answer `DUPLICATE_FOLIO` and SHALL NOT enqueue

#### Scenario: Retry after the first enqueue actually succeeded
- **WHEN** a retry with the same `correlationId` enqueues a message whose predecessor was in fact
  delivered
- **THEN** queue deduplication SHALL collapse the two, so the SII receives the envelope once

### Requirement: Queue messages carry no secrets
A dispatch queue message SHALL carry only the archive reference of the envelope, the certificate
location, the certificate password's Secrets Manager reference, the target environment, the
correlation id and the folio identity. It SHALL NOT carry the certificate password, the encryption
seed, the private key, the CAF or the document body.

#### Scenario: Message content inspected
- **WHEN** a queue message is inspected
- **THEN** it SHALL contain no password, seed, private key, CAF or document body

#### Scenario: Consumer authenticates
- **WHEN** the consumer processes a message
- **THEN** it SHALL read the certificate from S3, read the password from the referenced secret, and
  obtain its own SII token

### Requirement: Submission to the SII
The consumer SHALL submit the envelope as a multipart upload carrying `rutSender`, `dvSender`,
`rutCompany`, `dvCompany` and the XML file, with the SII token presented as the `TOKEN` cookie
scoped to the upload host, matching the protocol the superseded implementation uses. The returned
`trackid` SHALL be captured.

#### Scenario: Submission accepted
- **WHEN** the SII answers with a `trackid`
- **THEN** the consumer SHALL publish a success result carrying the trackId, the SII state and the
  `correlationId`

#### Scenario: Submission answered without a trackid
- **WHEN** the SII answers without a `trackid`
- **THEN** the consumer SHALL treat it as a rejection, publish a failure result carrying the SII
  state, and SHALL NOT retry automatically

### Requirement: Retry and dead-letter handling
Transport-level failures and SII unavailability SHALL be retried with exponential backoff up to a
configured limit, after which the message SHALL be moved to a dead-letter queue. Business
rejections by the SII SHALL NOT be retried.

#### Scenario: SII unavailable
- **WHEN** the submission fails at transport level
- **THEN** the message SHALL be retried with backoff and SHALL NOT be reported as a definitive
  failure until the retry limit is exhausted

#### Scenario: Retry limit exhausted
- **WHEN** the retry limit is reached
- **THEN** the message SHALL be moved to the dead-letter queue and a failure result SHALL be
  published naming the last error

#### Scenario: Business rejection is not retried
- **WHEN** the SII rejects the envelope on its content
- **THEN** the message SHALL be consumed, a failure result published, and no retry attempted

### Requirement: Result publication for reconciliation
Every terminal dispatch outcome SHALL be published to a result notification channel carrying at
least `correlationId`, emitter RUT, document type, folio, outcome, trackId when present, the SII
state and glosa when present, and `errorCode` when the bridge itself failed. `glosa` and `estado`
SHALL carry SII text only; the bridge's own failure text SHALL NOT be placed in them.

#### Scenario: Platform reconciles a dispatch
- **WHEN** a dispatch reaches a terminal outcome
- **THEN** a single result notification SHALL be published

#### Scenario: Bridge failure is distinguishable from an SII rejection
- **WHEN** the bridge itself fails rather than the SII rejecting the document
- **THEN** the notification SHALL carry `errorCode` from the frozen error set, and SHALL NOT present
  the bridge's message as an SII `glosa`

### Requirement: An in-doubt submission is never repeated
Before uploading, the consumer SHALL write an `attempting` marker on the claim object. A redelivery
that finds `attempting` and no recorded outcome SHALL NOT upload: it SHALL stop, publish an
`IN_DOUBT` result carrying the `correlationId` and folio identity, and leave the resolution to an
operator who can query the SII. A document the SII may already hold SHALL never be submitted twice.
An outcome tag SHALL never be overwritten by a later one; tag writes SHALL merge.

#### Scenario: Consumer dies after the SII answered
- **WHEN** the consumer is terminated after the upload and before the outcome is recorded, and the
  message is redelivered
- **THEN** the redelivery SHALL NOT upload, SHALL publish `IN_DOUBT`, and SHALL leave the marker
  as `attempting`

#### Scenario: Transport failure before the upload reached the SII
- **WHEN** the upload fails at transport level before any response and the message is redelivered
- **THEN** the redelivery SHALL still stop as `IN_DOUBT`, because the bridge cannot know whether the
  SII received the bytes

#### Scenario: A rejection does not overwrite an acceptance
- **WHEN** an outcome tag already records `accepted`
- **THEN** a later write SHALL NOT replace it

### Requirement: A submitted document's result is never lost
Submission SHALL be exactly once and result delivery SHALL be at least once. The submission marker
written before publication SHALL record the outcome **and the trackId**, and a redelivery that finds
the marker SHALL skip the upload and publish the recorded outcome. A publication failure SHALL
therefore never strand a document that the SII already holds.

This is a deliberate, narrow exception to the rule that the bridge retains no trackId: the trackId is
recorded only on the submission marker of the envelope the bridge already archives, solely so the
result can be delivered. The bridge SHALL NOT read it for any business purpose and SHALL NOT expose
any query over it.

#### Scenario: Publication fails after a successful upload
- **WHEN** the upload succeeds, the marker is written, and the publication then fails
- **THEN** the message SHALL be retried, and the retry SHALL publish the outcome recorded on the
  marker without uploading again

#### Scenario: Redelivery on a cold container
- **WHEN** a redelivered message is handled by a container with no in-memory record, and the marker
  exists
- **THEN** the bridge SHALL skip the upload, read the outcome and trackId from the marker, and
  publish them

#### Scenario: Repeated publication of the same outcome
- **WHEN** an outcome is published more than once because of redelivery
- **THEN** each notification SHALL carry the same `correlationId`, trackId and outcome, so the
  consumer can treat them as idempotent

#### Scenario: Optional caller callback
- **WHEN** the original invocation supplied a `callbackUrl`
- **THEN** the bridge SHALL record it on the claim object's metadata rather than in the queue
  message, SHALL additionally POST the result to that URL, and a callback failure SHALL NOT prevent
  the result notification from being published

#### Scenario: Callback URL restrictions
- **WHEN** a `callbackUrl` is supplied
- **THEN** the bridge SHALL accept it only if it is an `https` URL with no userinfo, no query string,
  no fragment and no non-default port, whose host is an exact (case-folded) match of an entry in the
  `CALLBACK_HOST_ALLOWLIST` setting, and SHALL refuse literal IP hosts, `localhost` forms and
  look-alike hosts with `VALIDATION_ERROR` before claiming the folio
- **AND** WHEN the allowlist is empty or unset, every `callbackUrl` SHALL be refused
- **AND** the delivery SHALL refuse redirects and SHALL enforce a deadline

### Requirement: Envelope identity is verified before the claim
`dispatchEnvelope` SHALL verify the submitted envelope before the irreversible folio claim: the
outer signature and every enclosed document signature SHALL verify inside the envelope, the bytes
SHALL contain exactly one document, and the emitter RUT, document type and folio read from the
envelope SHALL equal the request fields `rutEmisor`, `tipoDTE` and `folio`.

#### Scenario: Envelope does not match the request
- **WHEN** the envelope carries a different emitter, type or folio than the request, or more than one
  document, or fails signature verification
- **THEN** the bridge SHALL return `VALIDATION_ERROR` and SHALL NOT claim the folio or enqueue

#### Scenario: Receiver copy refused at dispatch
- **WHEN** the envelope's `RutReceptor` is not the SII RUT
- **THEN** the bridge SHALL return `VALIDATION_ERROR` before the claim

#### Scenario: Upload answers that are not a judgement of the document
- **WHEN** the upload answers `STATUS` 5 (not authenticated)
- **THEN** the consumer SHALL invalidate the token, clear the attempt marker and retry
- **AND WHEN** it answers `STATUS` 9 (system blocked) **THEN** the consumer SHALL clear the marker and
  retry without recording a rejection; `STATUS` 1, 2, 3, 6, 7 and 8 remain rejections (the status
  table is UNVERIFIED, U-6)

### Requirement: Envelope archival in S3
Each dispatched envelope SHALL be stored in S3 under a deterministic key derived from the target
`environment`, the emitter RUT normalised to digits plus check digit, the document type and the
folio, so the submitted bytes can be audited later. The key SHALL NOT contain any date taken from the
document, because a date would let the same folio be claimed twice under two different keys. The
key SHALL include `environment`, because a certification dispatch of a folio must never block, or be
answered in place of, the production dispatch of the same folio.

#### Scenario: Envelope stored before submission
- **WHEN** an envelope is submitted
- **THEN** its exact submitted bytes SHALL already be stored in S3 under the deterministic key,
  because that write is the folio claim that precedes enqueueing

#### Scenario: Key collision with an existing object
- **WHEN** the deterministic key already exists
- **THEN** the conditional write SHALL fail, the existing object SHALL be preserved untouched, and
  the invocation SHALL be answered `DUPLICATE_FOLIO`
