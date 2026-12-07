# Capability: outbox-console-api

`services/outbox/src/http/`. The 13 operations of `outbox.v1.yaml` assigned to this change: `listOutboxDocuments`, `getOutboxDocument`, `getOutboxSummary`, `retryOutboxDocument`, `listInDoubtItems`, `getInDoubtItem`, `checkInDoubtStatus`, `resolveInDoubt`, `getOutboxSettings`, `putOutboxSettings`, `relayDocuments`, `getSubmissionStatuses`, `fetchDocumentBySigningKey`. The other 5 are M10's.

## ADDED Requirements

### Requirement: Contract conformance
Every operation SHALL have the method, path, permission, security scheme, request and response schema and error codes of `outbox.v1.yaml`, and every success example SHALL validate.

#### Scenario: Operation inventory
- **WHEN** the conformance test lists routes against the file
- **THEN** all 13 operations of this change SHALL be implemented and the 5 of M10 SHALL be reported as pending, with no extra route

#### Scenario: Permissions
- **WHEN** a `tenant-owner` token calls `retryOutboxDocument` and `putOutboxSettings`, and an `auditor` token calls `listOutboxDocuments`
- **THEN** the first two SHALL be 403 `FORBIDDEN` and the third SHALL be 200

#### Scenario: Documents carry no bytes
- **WHEN** `getOutboxDocument` and `listOutboxDocuments` are read
- **THEN** no response SHALL contain `signedBase64`, `signed_bytes` or document content

### Requirement: Retry rules
`retryOutboxDocument` SHALL accept only `queued` and `retrying` (202), answer `IN_DOUBT_NO_BLIND_RESEND` for `in_doubt`, `REJECTION_NOT_RETRYABLE` for `rejected` and `DOCUMENT_STATE_CONFLICT` with `details.status` (and `holdUntil` for `held`) otherwise.

#### Scenario: Matrix
- **WHEN** the operation is called for one document in each of the 8 statuses
- **THEN** exactly 2 SHALL answer 202 and the other 6 SHALL answer the codes above

#### Scenario: Retry after attention
- **WHEN** a `retrying` document with null `next_attempt_at` (duplicate number) is retried
- **THEN** `next_attempt_at` SHALL become now and the next tick SHALL call the bridge with the same correlation id

### Requirement: Settings
`putOutboxSettings` SHALL require `If-Match`, SHALL validate the ranges of E7b (hold 0 to 172,800; initial delay 1 to 3,600; multiplier 100 to 1,000 percent; maximum delay 1 to 86,400; attempts 1 to 1,000), and `failClosedOnInDoubt` SHALL default to false.

#### Scenario: Read default
- **WHEN** no settings exist
- **THEN** `getOutboxSettings` SHALL answer `version` 0, null numbers, `failClosedOnInDoubt` false and `ETag: "0"`

#### Scenario: Out of range
- **WHEN** `holdWindowSeconds` 172,801 or `maxAttempts` 0 is sent
- **THEN** the answer SHALL be 422 `VALIDATION_FAILED` with the pointer

#### Scenario: Stale write
- **WHEN** `If-Match` is stale or missing
- **THEN** the answers SHALL be 412 and 428

### Requirement: Fetch by signing key
`fetchDocumentBySigningKey` SHALL accept a terminal or branch-server device token, SHALL return the `FetchedDocument` of the oldest document of the key in the caller's store with `registryState` `active`, SHALL answer a uniform 404 for an unknown key or a key outside the caller's scope, and SHALL be limited to 60 per minute.

#### Scenario: Found
- **WHEN** a terminal of the store asks for a stored key
- **THEN** the answer SHALL contain `SignedDocumentView` equal to the original sign response view and `status`

#### Scenario: Not found or other store
- **WHEN** the key is unknown, or belongs to another store of the tenant, or another tenant
- **THEN** all three SHALL answer the same 404 body

#### Scenario: No key material
- **WHEN** the response is scanned for the markers
- **THEN** none SHALL be found
