# Capability: outbox-registry-api

`services/outbox/openapi/outbox.v1.yaml` (18 operations: 13 console, 5 instance-facing or terminal-facing). Central outbox status and retries, the SII_IN_DOUBT queue, the sale-key registry and the pair queue, tenant settings, the instance relay, and the central fetch of a document after `KEY_SIGNED_ELSEWHERE`. Normative text: `design.md` D6. Sources: doc 3 sections 7.6.3 and 7.7; the bridge contract `../DTE-SII-BRIDGE/docs/api-spec.yml` (read only). AN-1 and AN-2 are data of the Chile correction policy; their legal form is UNCONFIRMED (OQ-5, OQ-17 of `architecture.md`).

## ADDED Requirements

### Requirement: Outbox documents, summary and retries
The file SHALL define `listOutboxDocuments`, `getOutboxDocument`, `getOutboxSummary`, `retryOutboxDocument`. `OutboxDocument.status` SHALL be one of the 8 values of `SubmissionStatus` without `not_found`, and SHALL carry `correlationId` (stable per document), `attempts`, `nextAttemptAt`, `holdUntil`, `lastError` (`LastError`) and `authority` (`Authority`). It SHALL carry no document bytes. `OutboxSummary` SHALL give 8 counts, `oldestUnsentAgeSeconds`, `openInDoubt` and `openPairs`. `retryOutboxDocument` SHALL answer 202 for `queued` and `retrying`, `IN_DOUBT_NO_BLIND_RESEND` for `in_doubt`, `REJECTION_NOT_RETRYABLE` for `rejected`, and `DOCUMENT_STATE_CONFLICT` for every other status with `details.status` (and `details.holdUntil` for `held`).

#### Scenario: Eight statuses
- **WHEN** the test reads `OutboxDocument.status`
- **THEN** it SHALL have exactly the 8 values and not `not_found`

#### Scenario: Stable correlation id
- **WHEN** the test reads the description of `correlationId`
- **THEN** it SHALL state that it is the same on every retry of one document

#### Scenario: No bytes in the console view
- **WHEN** the test lists the properties of `OutboxDocument` and `attemptHistory` items
- **THEN** none SHALL be named like `signed`, `signedBase64`, `bytes` or `xml`

#### Scenario: Retry of a document in doubt
- **WHEN** the example `IN_DOUBT_NO_BLIND_RESEND` is read
- **THEN** it SHALL be 409, and the description of `retryOutboxDocument` SHALL say that the bridge refuses to find out by sending again

#### Scenario: Retry of a rejected document
- **WHEN** the example `REJECTION_NOT_RETRYABLE` is read
- **THEN** it SHALL be 409 and the description SHALL say that a definitive rejection is never retried and that the way forward is the correction policy

#### Scenario: Held document
- **WHEN** the example `DOCUMENT_STATE_CONFLICT.held` is read
- **THEN** `details.status` SHALL be `held` and `details.holdUntil` SHALL be an `IsoDateTime`

#### Scenario: Summary metric
- **WHEN** the example `getOutboxSummary.success` is validated
- **THEN** it SHALL have the 8 counts and `oldestUnsentAgeSeconds` as an integer or null

#### Scenario: Filters
- **WHEN** the test reads `listOutboxDocuments`
- **THEN** it SHALL accept `status`, `legalEntityId`, `typeCode`, `instanceId`, `signingKey`, `issuedFrom`, `issuedTo`, `limit`, `cursor`

### Requirement: SII_IN_DOUBT queue
The file SHALL define `listInDoubtItems`, `getInDoubtItem`, `checkInDoubtStatus`, `resolveInDoubt`. An `InDoubtItem` SHALL exist for each document whose last error code is `SII_IN_DOUBT`, with `trackId` (or null), `status` (`open`, `resolved`), `lastCheck` (or null) and `resolution` (or null). `checkInDoubtStatus` SHALL perform one status query by track identifier through the bridge operation `getEnvelopeStatus` and SHALL NOT send any document; without a track id it SHALL answer `NO_TRACK_ID`; when the authority cannot be asked it SHALL answer `AUTHORITY_UNAVAILABLE`. `resolveInDoubt` SHALL take `decision` (`accepted`, `rejected`), `authorityReference` (required for `accepted`) and `note` (10 to 200 characters), and SHALL record the actor.

#### Scenario: Status check never resends
- **WHEN** the test reads the description of `checkInDoubtStatus`
- **THEN** it SHALL say "no document is sent" and name `getEnvelopeStatus`

#### Scenario: Check outcomes
- **WHEN** the test reads the `lastCheck.outcome` enum
- **THEN** it SHALL be `accepted`, `rejected`, `still_unknown`, `unavailable`

#### Scenario: Manual decision needs a reference
- **WHEN** a request example for `decision: "accepted"` has no `authorityReference`
- **THEN** validation SHALL fail

#### Scenario: Already resolved
- **WHEN** the example `IN_DOUBT_ALREADY_RESOLVED` is read
- **THEN** it SHALL be 409 and both `checkInDoubtStatus` and `resolveInDoubt` SHALL list it

#### Scenario: Oldest first
- **WHEN** the test reads `listInDoubtItems`
- **THEN** its description SHALL say oldest first and it SHALL accept the filter `status`

#### Scenario: Rate limit on checks
- **WHEN** the test reads `checkInDoubtStatus`
- **THEN** it SHALL declare a 429 response with `Retry-After`

### Requirement: Sale-key registry and pairs
The file SHALL define `publishRegistryEntries`, `lookupRegistryKey`, `listSaleKeyPairs`, `getSaleKeyPair`, `resolveSaleKeyPair`. `publishRegistryEntries` SHALL take 1 to 200 entries with `signingKey`, `kind`, `series`, `number`, `signedAt`, `terminalId`, SHALL take the instance id from the credential, and SHALL answer one result per entry with outcome `recorded`, `duplicate` or `pair_detected` and a `settings` member (`InstanceRegistrySettings`, S-1 amendment A-19); a second publisher of a key SHALL receive `pair_detected` and not an error. `lookupRegistryKey` SHALL answer a `RegistryRecord` (the active document of the key) or the uniform 404. A `SaleKeyPair` SHALL hold exactly two documents, the `options` of the correction policy, `state` (`open`, `follow_up_pending`, `resolved`) and SHALL stop both documents from being sent while open. `resolveSaleKeyPair` SHALL take `optionId`, `keepDocumentId` and `note`, SHALL refuse an option not offered (`OPTION_NOT_OFFERED`), SHALL refuse a `withdraw_unsubmitted` option on a submitted document with `DOCUMENT_ALREADY_SUBMITTED` (details name the document and the proposed option), and for `reverse_by_credit_note` SHALL answer `followUp: { type: "credit_note_required", documentId }` and leave the pair `follow_up_pending`.

#### Scenario: Pair has two documents
- **WHEN** the test reads the `SaleKeyPair.documents` schema
- **THEN** it SHALL have `minItems: 2` and `maxItems: 2`

#### Scenario: Second publisher is not an error
- **WHEN** the example `publishRegistryEntries.pair_detected` is validated
- **THEN** the HTTP status SHALL be 200, the result `outcome` SHALL be `pair_detected` and `pairId` SHALL be a uuid

#### Scenario: Same entry again
- **WHEN** the example `publishRegistryEntries.duplicate` is validated
- **THEN** `outcome` SHALL be `duplicate` and `pairId` SHALL be `null`

#### Scenario: Instance identity comes from the credential
- **WHEN** the test reads the `publishRegistryEntries` request schema
- **THEN** it SHALL have no `instanceId` property

#### Scenario: AN-1 style option on a submitted document
- **WHEN** the example `DOCUMENT_ALREADY_SUBMITTED` is read
- **THEN** it SHALL be 409 with `details.documentId` and `details.proposedOptionId`

#### Scenario: Credit-note follow-up
- **WHEN** the example `resolveSaleKeyPair.credit_note` is validated
- **THEN** the pair `state` SHALL be `follow_up_pending` and `followUp.type` SHALL be `credit_note_required`

#### Scenario: Option data comes from the profile
- **WHEN** the test reads the description of `SaleKeyPair.options`
- **THEN** it SHALL say that the values are data of the country correction policy and that, for Chile, the legal form is UNCONFIRMED

#### Scenario: Lookup is uniform
- **WHEN** the test reads `lookupRegistryKey`
- **THEN** its only 404 SHALL be `NOT_FOUND` for both unknown and out-of-scope keys, and its description SHALL say so

#### Scenario: Record is the active document
- **WHEN** the test reads the description of `RegistryRecord`
- **THEN** it SHALL say that it is the first published document until a pair is resolved and then the kept document

### Requirement: Instance relay and submission statuses
The file SHALL define `relayDocuments` and `getSubmissionStatuses`. `relayDocuments` SHALL take 1 to 100 items with the 13 fields of design D6, SHALL answer one ack per item in order with `outcome` `stored`, `duplicate` or `rejected`, SHALL be idempotent on legal entity, type, series and number with an equal `documentHash`, and SHALL reject an item with the same legal entity, type and number and another `documentHash` with the item code `NUMBER_CONFLICT`. Its 200 answer SHALL also carry `settings` (`InstanceRegistrySettings`, A-19). `relayDocuments`, `publishRegistryEntries`, `lookupRegistryKey` and `getSubmissionStatuses` SHALL accept `instanceCredential` only with audience `mfl-outbox` (A-23). `getSubmissionStatuses` SHALL take 1 to 100 signing keys and SHALL answer results whose item is the port's `submissionStatus` result (`signingKey`, `status`, `kind`, `series`, `number`, `updatedAt`, `attempts`, `authority`, `lastError`); an unknown key or a key of another scope SHALL be `not_found` with null fields and `attempts` 0.

#### Scenario: Relay item fields
- **WHEN** the test reads the `RelayBatch.items` schema
- **THEN** its required properties SHALL be `outboxId`, `signingKey`, `payloadHash`, `legalEntityId`, `kind`, `typeCode`, `series`, `number`, `issuedAt`, `environment`, `terminalId`, `documentHash`, `signedBase64` (13)

#### Scenario: Per-item outcomes
- **WHEN** the example `relayDocuments.mixed` is validated
- **THEN** it SHALL hold acks in request order with outcomes `stored`, `duplicate`, `rejected`, and the rejected ack SHALL have `code: "NUMBER_CONFLICT"` and `documentId: null`

#### Scenario: Settings travel on relay and publish answers
- **WHEN** the examples `relayDocuments.mixed`, `publishRegistryEntries.success` and `publishRegistryEntries.pair_detected` are validated
- **THEN** each 200 response SHALL have `settings` with `failClosedOnInDoubt` (boolean), `holdWindowSeconds` (integer 0 to 172,800 or null) and `version` (integer >= 1), and `settings` SHALL be required in both response schemas

#### Scenario: No new operation for the setting
- **WHEN** the test lists the operations of `outbox.v1.yaml`
- **THEN** there SHALL still be 18, and `InstanceRegistrySettings` SHALL have the same names and bounds as `failClosedOnInDoubt` and `holdWindowSeconds` of `OutboxSettings`

#### Scenario: Item codes are not HTTP errors
- **WHEN** the test reads the catalogue
- **THEN** `NUMBER_CONFLICT` and `INVALID_ITEM` SHALL be in `itemCodes` and not in the 60 codes

#### Scenario: Size limits
- **WHEN** the test reads `relayDocuments`
- **THEN** `items` SHALL have `minItems: 1`, `maxItems: 100`, `signedBase64` `maxLength: 36000`, and `x-max-body-bytes` SHALL be 4194304

#### Scenario: Status item equals the port's
- **WHEN** the parity test compares the result item with the port's `submissionStatus` item
- **THEN** property names and enums SHALL be equal (after E7 lands; skipped with `UNSKIP-IN: pos-mfl-fiscal-port` before)

#### Scenario: Unknown key
- **WHEN** the example `getSubmissionStatuses.not_found` is validated
- **THEN** `status` SHALL be `not_found`, `kind`, `series`, `number`, `updatedAt`, `authority`, `lastError` SHALL be `null` and `attempts` SHALL be 0

### Requirement: Central fetch of a document after KEY_SIGNED_ELSEWHERE
The file SHALL define `fetchDocumentBySigningKey` (`GET /v1/documents/by-key/{signingKey}`, `x-terminal-facing: true`) for `deviceAccessToken` of `node_type` `terminal` or `branch_server`. It SHALL answer a `FetchedDocument` with `signingKey`, `payloadHash`, `instance`, `registryState` (`active`, `pair_open`), `document` (`SignedDocumentView`, the same schema text as the fiscal port's) and `status`. A `terminal` token SHALL see only keys whose `terminalId` equals its `sub`; a `branch_server` token SHALL see any key of its store; every other case SHALL be the uniform 404. The operation SHALL return no key, certificate or CAF. For a reachable other instance the port's `consult` SHALL be used and this contract adds no route for it.

#### Scenario: Response carries the legal document only
- **WHEN** the example `fetchDocumentBySigningKey.success` is validated
- **THEN** `document` SHALL have `kind`, `typeCode`, `series`, `number`, `issuedAt`, `environment`, `currency`, `totals`, `documentHash`, `signed`, `representation`, and `payloadHash` SHALL match `Sha256Hex`

#### Scenario: Same text as the port
- **WHEN** the parity test compares `SignedDocumentView` with the schema of the same name in the fiscal port
- **THEN** they SHALL be deep-equal (after E7 lands; skipped with `UNSKIP-IN: pos-mfl-fiscal-port` before)

#### Scenario: Open pair is visible to the terminal
- **WHEN** the example `fetchDocumentBySigningKey.pair_open` is validated
- **THEN** `registryState` SHALL be `pair_open`

#### Scenario: Scope rule is written
- **WHEN** the test reads the description
- **THEN** it SHALL state the terminal rule and the branch-server rule and that all other cases answer 404

#### Scenario: Terminal-facing mark
- **WHEN** the test lists `x-terminal-facing` operations of the file
- **THEN** only `fetchDocumentBySigningKey` SHALL carry it

#### Scenario: Rate limit
- **WHEN** the test reads the operation
- **THEN** it SHALL declare a 429 response with `Retry-After`

#### Scenario: Consult remains the way to another instance
- **WHEN** the test reads the description
- **THEN** it SHALL say that a reachable instance is queried with the fiscal port operation `consult`

### Requirement: Tenant settings for hold window, fail-closed and retries
The file SHALL define `getOutboxSettings` and `putOutboxSettings`. The instance reads the setting from `settings` of the relay and publish answers (A-19), not from this operation. `OutboxSettings` SHALL have `holdWindowSeconds` (integer 0 to 172,800 or null), `failClosedOnInDoubt` (boolean, default `false`), `retry` (`initialDelaySeconds` 1 to 3,600, `backoffMultiplierPercent` 100 to 1,000, `maxDelaySeconds` 1 to 86,400, `maxAttempts` 1 to 1,000, each integer or null) and `version`. Null SHALL mean the country profile default. `putOutboxSettings` SHALL require `If-Match`.

#### Scenario: Defaults
- **WHEN** the example `getOutboxSettings.defaults` is validated
- **THEN** `failClosedOnInDoubt` SHALL be `false`, `holdWindowSeconds` SHALL be `null`, and every `retry` member SHALL be `null`

#### Scenario: Bounds
- **WHEN** the test reads the schema
- **THEN** the minimum and maximum of each integer SHALL equal the values above

#### Scenario: Fail-closed is a tenant option
- **WHEN** the test reads the description of `failClosedOnInDoubt`
- **THEN** it SHALL say that availability is the default and that the fiscal port answers `REGISTRY_UNREACHABLE` only in the fail-closed case with an in-doubt request

#### Scenario: Permission
- **WHEN** the test reads `putOutboxSettings`
- **THEN** its `x-permission` SHALL be `fiscal.outbox.settings`
