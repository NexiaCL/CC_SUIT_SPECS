# Capability: fiscal-reports

Routes 4 and 5: submission status of the legal documents through the MFL outbox API, and the sale to document count check. Design D5. The outbox is a fake HTTP server built from the examples of `services/outbox/openapi/outbox.v1.yaml` (E7b).

## ADDED Requirements

### Requirement: Document list through the outbox API
Route 5 SHALL call `GET {OUTBOX_URL}/v1/outbox/documents` with the caller's bearer token, pass `status`, `typeCode`, the date range as `issuedFrom` and `issuedTo` (UTC instants of the local day bounds) and the cursor, validate the answer against the E7b schemas, and return documents projected to `documentId`, `storeId`, `terminalId`, `kind`, `typeCode`, `series`, `number`, `issuedAt`, `environment`, `status`, `attempts`, `lastError` and `updatedAt`. The projection SHALL omit `signingKey`, `correlationId`, `instanceId` and `authority`.

#### Scenario: Projection
- **WHEN** the fake outbox returns the canonical example document
- **THEN** the answer item SHALL have exactly the 11 listed members and none of the 4 omitted ones

#### Scenario: Filters are forwarded
- **WHEN** the request has `status=rejected` and the range 2030-01-01 to 2030-01-31 in `America/Santiago`
- **THEN** the fake outbox SHALL receive `status=rejected`, `issuedFrom` `2030-01-01T03:00:00.000Z` and `issuedTo` `2030-02-01T02:59:59.999Z` (UTC-3 in January, summer time) and the bearer token of the caller

#### Scenario: Environment stays visible
- **WHEN** documents of both environments are returned
- **THEN** each item SHALL carry `environment` `certification` or `production`

#### Scenario: Token goes to one host only
- **WHEN** the test records every outgoing request host during all fiscal scenarios
- **THEN** only the host of `OUTBOX_URL` SHALL be called, over https (loopback http only with `ADAPTERS=local`), and the token text SHALL appear 0 times in the log

### Requirement: Store filter is applied here
When `storeId` is given the service SHALL filter returned items by `OutboxDocument.storeId`, fetch at most 10 pages of the maximum page size for one request, and answer `truncated` true when more pages remained.

#### Scenario: Filter across pages
- **WHEN** 3 pages of 200 documents hold 40 documents of the store
- **THEN** the answer SHALL list those 40 and `truncated` SHALL be false

#### Scenario: Page cap
- **WHEN** the outbox has 12 pages and no document of the store appears in the first 10
- **THEN** the answer SHALL be empty with `truncated` true and the fake outbox SHALL have received 10 calls

### Requirement: Errors of the outbox are mapped
A 5xx, a timeout of `OUTBOX_TIMEOUT_MS` (3,000) or a network failure SHALL give 503 `FISCAL_UNAVAILABLE` on route 5; a 401 or 403 SHALL give 403 `FISCAL_FORBIDDEN`; a body that fails the schema SHALL give 502 `FISCAL_BAD_RESPONSE`. No upstream text SHALL be echoed.

#### Scenario: Unavailable
- **WHEN** the fake outbox answers 503 and then does not answer for 3,001 ms (fake clock)
- **THEN** both SHALL give 503 `FISCAL_UNAVAILABLE`

#### Scenario: Caller lacks the fiscal permission
- **WHEN** the fake outbox answers 403 `FORBIDDEN`
- **THEN** the answer SHALL be 403 `FISCAL_FORBIDDEN` with a generic message

#### Scenario: Bad response
- **WHEN** the fake outbox returns an item with `status` `exploded`
- **THEN** the answer SHALL be 502 `FISCAL_BAD_RESPONSE`

### Requirement: Summary and reconciliation by counts
Route 4 SHALL return the outbox summary (`counts` of the 8 statuses, `oldestUnsentAgeSeconds`, `openInDoubt`, `openPairs`, `asOf`) and, per store and day in the range, `salesCount` (mappable items of the sync database whose body `kind` is `SALE`), `returnsCount` (mappable items whose body `kind` is `RETURN`), `documentCount` (documents issued that day by `issuedAt` with status other than `annulled`, credit notes included) and `delta` (`salesCount + returnsCount - documentCount`). When the outbox is unavailable it SHALL answer 200 with `fiscal` `{available: false, reason: "OUTBOX_UNAVAILABLE"}` and the sale counts only.

#### Scenario: Counts match
- **WHEN** 10 sales exist for a store on one day and the outbox lists 10 documents issued that day
- **THEN** `delta` SHALL be 0

#### Scenario: Returns count as documents
- **WHEN** a store has 8 sales and 2 returns on one day and the outbox lists 8 invoices or receipts and 2 credit notes issued that day
- **THEN** `salesCount` SHALL be 8, `returnsCount` 2 and `delta` 0

#### Scenario: Missing documents
- **WHEN** 10 sales and 8 documents exist
- **THEN** `delta` SHALL be 2 and the text of the answer SHALL name it an indicator of counts

#### Scenario: Annulled documents do not count
- **WHEN** 10 documents exist of which 1 has status `annulled`
- **THEN** `documentCount` SHALL be 9

#### Scenario: Summary pass-through
- **WHEN** the fake outbox returns `oldestUnsentAgeSeconds` 90 and `openInDoubt` 1
- **THEN** the answer SHALL carry the same values

#### Scenario: Outbox down
- **WHEN** the outbox does not answer
- **THEN** the answer SHALL be 200 with `fiscal.available` false and the sale counts, and no 5xx

### Requirement: No fiscal rule is invented
The report SHALL display statuses as the outbox gives them and SHALL not apply a submission deadline, a legal interpretation or a per-document tax statement. Any statement about tax or SII behaviour in the answer text or the README SHALL be marked UNCONFIRMED.

#### Scenario: Text scan
- **WHEN** the README and the answer strings are scanned for the words `deadline`, `legal`, `SII` and `plazo`
- **THEN** each occurrence SHALL be in a sentence that marks the statement UNCONFIRMED or says the value is shown as reported
