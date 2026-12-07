# Capability: outbox-bridge-dispatch

`services/outbox/src/{dispatch,bridge,results,indoubt}/`. The bridge contract K8 (`../DTE-SII-BRIDGE/docs/api-spec.yml`) is unchanged and is consumed through a port. Detail in `design.md` D2, D4, D5. SII behaviour is UNCONFIRMED; the bridge's own statements are quoted from its contract.

## ADDED Requirements

### Requirement: Envelope signed by the bridge, one dispatch per document
For each releasable document the dispatcher SHALL call `signEnvelope` and then `dispatchEnvelope` with the `CertificateSecretRef` form of the certificate, an explicit `environment`, `rutEmisor`, the resolution (`numeroResolucion`, `fechaResolucion`), `tipoDTE`, `folio`, `fechaEmision` and a `correlationId` equal to `documentSubmitter.correlationId(ref)`. It SHALL send no certificate bytes and no key to the bridge.

#### Scenario: Happy path against the fake bridge
- **WHEN** one `queued` document is dispatched
- **THEN** the fake SHALL receive `signEnvelope` then `dispatchEnvelope`, the request bodies SHALL validate against the contract schemas, `environment` SHALL equal the document's, the status SHALL become `sent` with `envelope_ref` and one `attempt_history` row SHALL exist

#### Scenario: Stable correlation id
- **WHEN** a document is retried 5 times
- **THEN** all 5 dispatch calls SHALL carry the same `correlationId`, and two documents with different numbers SHALL carry different ones

#### Scenario: No secrets out
- **WHEN** every request to the fake bridge of a run is scanned for PEM markers, `RSASK`, a passphrase and the certificate bytes
- **THEN** none SHALL be found and the certificate argument SHALL contain only `bucket`, `key` and `secretArn`

#### Scenario: Issuer data from the legal entity (A-18)
- **WHEN** a document of legal entity E is dispatched and the issuer directory returns `taxId` "76123456-7", `resolutionNumber` 80 and `resolutionDate` "2014-08-22"
- **THEN** the `signEnvelope` request SHALL carry `rutEmisor` "76123456-7" and the resolution number 80 and date "2014-08-22", and the request SHALL validate against the contract schema

#### Scenario: Missing resolution
- **WHEN** the directory returns `resolutionDate` null
- **THEN** the document SHALL become `retrying` with `last_error.code` `VALIDATION_ERROR` and `details.field` `resolutionDate`, no bridge call SHALL be made and an `AlertRaised` event SHALL be queued

#### Scenario: Missing reference
- **WHEN** no certificate reference exists for the legal entity and environment
- **THEN** the document SHALL become `retrying` with `last_error.code` `CERTIFICATE_ERROR`, no bridge call SHALL be made and an alert SHALL be sent

### Requirement: Ledger events and alerts reach fiscal-config through `applyLedgerEvents` (S-1 amendment A-17)
The sender SHALL post at most 200 queued `LedgerEvent` values per call to `applyLedgerEvents` with a credential of audience `mfl-fiscal-config`, subject kind `outbox` and scope `fiscal.ledger.write` (A-23), SHALL mark a row sent on `applied`, `duplicate` or a definitive `rejected`, and SHALL retry a transport failure with the same `eventId` values. The `AlertSink` real adapter SHALL queue `AlertRaised` events for `outbox_oldest_unsent` and `duplicate_number_rejected`.

#### Scenario: Batches of 200
- **WHEN** 450 events are queued and the fake fiscal-config answers `applied` for all
- **THEN** three calls of 200, 200 and 50 SHALL be made in `created_at` order, every request SHALL carry the credential of audience `mfl-fiscal-config`, and every row SHALL be marked sent

#### Scenario: Retry is safe
- **WHEN** the fake times out after applying a batch and the sender repeats it
- **THEN** the repeat SHALL carry the same `eventId` values, the fake SHALL answer `duplicate` for each and no row SHALL stay unsent

#### Scenario: Definitive rejection
- **WHEN** the fake answers `rejected` with `INVALID_ITEM` for one event
- **THEN** the row SHALL be marked sent, an audit event SHALL be written and the other events of the batch SHALL be unaffected

#### Scenario: Alert as event
- **WHEN** the oldest unsent document exceeds the tenant threshold
- **THEN** one `AlertRaised` event with `data.alertType` `outbox_oldest_unsent` SHALL be queued per subject key and not again while the first is unsent

### Requirement: Crash and retry safety
The dispatcher SHALL claim rows with `FOR UPDATE SKIP LOCKED` and a lease marker, SHALL repeat `signEnvelope` freely and SHALL repeat `dispatchEnvelope` with the same correlation id after any transport failure.

#### Scenario: Crash after the bridge accepted
- **WHEN** the process stops after the fake accepted the dispatch and before the row is updated, and the next tick runs
- **THEN** the fake SHALL answer `claim: resumed`, the row SHALL become `sent` and the fake SHALL count one accepted submission for the folio

#### Scenario: Two dispatchers
- **WHEN** two dispatcher loops run on 100 queued documents
- **THEN** each document SHALL be sent exactly once (the fake counts claims per correlation id) and no row SHALL be processed by both

#### Scenario: Transport failure
- **WHEN** the fake times out on `signEnvelope` for a document 3 times and then succeeds
- **THEN** the status SHALL be `retrying` with delays 60, 120 and 240 s and then `sent`, with 4 `attempt_history` rows

### Requirement: Answers are interpreted by the plug-in and nothing unknown is resent
`SII_UNAVAILABLE` SHALL set `retrying` with the plug-in delay. `SII_REJECTED` SHALL set `rejected`. `SII_IN_DOUBT` or an unrecognised answer SHALL set `in_doubt` and create an `in_doubt_item`. `DUPLICATE_FOLIO` SHALL set `retrying` with a null `next_attempt_at`, `last_error` `DUPLICATE_FOLIO` and an `AlertRaised` event (`duplicate_number_rejected`, A-17). A document in `in_doubt` SHALL never be selected by a tick.

#### Scenario: Each answer
- **WHEN** the fake answers in turn `SII_UNAVAILABLE`, `SII_REJECTED`, `SII_IN_DOUBT`, `DUPLICATE_FOLIO` and an HTML body
- **THEN** the statuses SHALL be `retrying`, `rejected`, `in_doubt`, `retrying` with null next attempt, and `in_doubt`

#### Scenario: No blind resend
- **WHEN** 10 ticks run with one `in_doubt` document present
- **THEN** the fake SHALL receive no call for it

#### Scenario: Rejection never retried
- **WHEN** a `rejected` document exists and 10 ticks run
- **THEN** the fake SHALL receive no call for it

#### Scenario: Attempt limit
- **WHEN** a document fails with `SII_UNAVAILABLE` 20 times
- **THEN** after the 20th attempt `next_attempt_at` SHALL be null and the console SHALL show it as needing attention

### Requirement: Results are applied idempotently
The notification consumer SHALL apply each `DispatchResultNotification` by `correlationId`, SHALL be idempotent on `(correlationId, trackId, outcome)`, SHALL store `trackId`, `estado` and `glosa` verbatim, SHALL not overwrite a final `accepted` or `rejected`, and SHALL return unknown ids to the queue for the dead-letter rule.

#### Scenario: Accepted twice
- **WHEN** the same notification arrives twice
- **THEN** one `attempt_history` row SHALL record it and the status SHALL be `accepted` with `authority { reference, state, text }` equal to the message values

#### Scenario: Conflicting later outcome
- **WHEN** `accepted` is followed by `rejected` for the same document
- **THEN** the status SHALL stay `accepted`, an audit event and an attempt row SHALL record the conflict

#### Scenario: Failed outcome
- **WHEN** the outcome is `failed` with `errorCode` `SII_UNAVAILABLE`
- **THEN** the document SHALL be `retrying` with the plug-in delay

#### Scenario: Queue behaviour
- **WHEN** a batch of 10 messages has one unknown id and one poison body
- **THEN** only those two SHALL be reported as batch item failures (`ReportBatchItemFailures`), the other 8 SHALL be applied, and after 5 receives the two SHALL go to the dead-letter queue

### Requirement: In-doubt queue
`checkInDoubtStatus` SHALL call `getEnvelopeStatus` once with the stored `trackId`, SHALL never resend, SHALL update `lastCheck`, and SHALL resolve the item and the document when the answer is `accepted` or `rejected` by the plug-in's mapping. `resolveInDoubt` SHALL record a manual decision with the actor, the authority reference (required for `accepted`) and a note of 10 to 200 characters.

#### Scenario: Check does not resend
- **WHEN** `checkInDoubtStatus` runs
- **THEN** the fake SHALL see exactly one `getEnvelopeStatus` and no `dispatchEnvelope`, and an unknown `estado` SHALL leave the item open with `lastCheck.outcome` `still_unknown`

#### Scenario: No track id
- **WHEN** the item has no `trackId`
- **THEN** the answer SHALL be 409 `NO_TRACK_ID`

#### Scenario: Manual resolution
- **WHEN** an administrator resolves with `decision` `accepted`, `authorityReference` `T-1` and a 12-character note
- **THEN** the document SHALL be `accepted` with `resolution.resolvedBy` the actor, and a second resolution SHALL answer 409 `IN_DOUBT_ALREADY_RESOLVED`

#### Scenario: Rate limit
- **WHEN** 7 checks arrive for one item within a minute
- **THEN** the 7th SHALL answer 429 `RATE_LIMITED`

#### Scenario: Bridge down
- **WHEN** the fake bridge is unavailable during a check
- **THEN** the answer SHALL be 503 `AUTHORITY_UNAVAILABLE` and the item SHALL be unchanged
