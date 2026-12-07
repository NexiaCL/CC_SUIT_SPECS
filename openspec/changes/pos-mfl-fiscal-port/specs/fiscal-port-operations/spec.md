# Capability: fiscal-port-operations

The terminal-facing API of every signing instance (test signer, MFL local, standby, cloud), version 1.
Normative field tables are in `design.md` sections D2 to D6. Package `@cc-suit/fiscal-port`, files under
`packages/fiscal-port/schemas/v1/`.

## ADDED Requirements

### Requirement: Five operations and no export operation
The port SHALL define exactly five operations: `sign`, `consult`, `folioStatus`, `reconcile` and
`submissionStatus`, each with a request schema and a response schema in `schemas/v1/`, a TypeScript type, and
an HTTP route under `/fiscal/v1/`. The `FiscalPort` interface SHALL have exactly these five methods and no
method that returns a certificate, a private key or a numbering authorization file. Any other route under
`/fiscal/v1/` SHALL answer `UNKNOWN_OPERATION`; paths outside `/fiscal/v1/` (for example `/instance/v1/` of
`pos-mfl-admin-api-contracts`) are not decided by this contract and belong to the host server.

#### Scenario: Interface surface
- **WHEN** the `FiscalPort` type of the package is inspected
- **THEN** it SHALL have the five methods named above and no other member

#### Scenario: Unknown route
- **WHEN** a client posts to `/fiscal/v1/export-certificate`
- **THEN** the instance SHALL answer HTTP 404 with an error envelope whose code is `UNKNOWN_OPERATION`

#### Scenario: Unknown route under the prefix
- **WHEN** a client sends `GET /fiscal/v1/` and `POST /fiscal/v1/sign/extra`
- **THEN** both SHALL answer HTTP 404 with code `UNKNOWN_OPERATION`

#### Scenario: Wrong method on a known route
- **WHEN** a client sends `GET /fiscal/v1/sign`
- **THEN** the instance SHALL answer HTTP 405 with code `UNKNOWN_OPERATION` and change no state

### Requirement: Closed requests, open responses, exact decimals
Every request schema SHALL set `additionalProperties: false` and carry `apiVersion` (`"1"`) and `requestId`
(UUID). Money and quantities SHALL be decimal strings matching the `Decimal` pattern; a JSON number SHALL NOT
carry an amount or a quantity. Every response schema SHALL allow unknown properties and a consumer SHALL ignore
them. Timestamps SHALL be UTC with exactly three fraction digits.

#### Scenario: Unknown request property
- **WHEN** a `sign` request has a property that is not in the schema
- **THEN** the instance SHALL answer `VALIDATION_ERROR` and SHALL NOT assign a number

#### Scenario: Amount as JSON number
- **WHEN** `document.totals.total` is the JSON number `1190`
- **THEN** the instance SHALL answer `VALIDATION_ERROR` with a violation at `/document/totals/total`

#### Scenario: Unknown response property
- **WHEN** a client receives a `sign` response with an additional property
- **THEN** the client SHALL accept the response and ignore the property

### Requirement: Sign request and response content
A `sign` request SHALL carry `signingKey`, an optional `inDoubt` flag and a `document` with `kind`, `currency`,
`taxMode`, `issuedAt`, `lines`, `totals`, `taxBreakdown`, `receiver` and `reference` as defined in design D4.2.
A successful response SHALL carry `result` (`signed` or `replayed`), `registryCheck`, `instance`, `nonFiscal`,
`signingKey`, `payloadHash` and a `document` with `kind`, `typeCode`, `series`, `number`, `issuedAt`,
`environment`, `currency`, `totals`, `documentHash`, `signed` and `representation` as defined in design D4.3.
The request SHALL carry no tenant, store or terminal identifier; scope SHALL come from the credential.

#### Scenario: Valid receipt
- **WHEN** a valid receipt request is signed on a fresh target
- **THEN** the response SHALL validate against `sign.response.schema.json`, `result` SHALL be `signed` and `number` SHALL be at least 1

#### Scenario: Invoice without receiver
- **WHEN** an `invoice` request has `receiver: null`
- **THEN** the instance SHALL answer `VALIDATION_ERROR` with a violation at `/document/receiver`

#### Scenario: Credit note without reference
- **WHEN** a `credit_note` request has `reference: null`
- **THEN** the instance SHALL answer `VALIDATION_ERROR` with a violation at `/document/reference`

### Requirement: Credit note reason codes come from the plug-in and include the standard five
For a `credit_note` request the instance SHALL validate `document.reference.reasonCode` against the `reasonCodes` of its plug-in's `CorrectionPolicy`, which include the five codes of `STANDARD_CREDIT_NOTE_REASON_CODES` exported by `@cc-suit/fiscal-port` (S-1 amendment A-15). The terminal reads the constant; the instance does not trust it. An unknown code SHALL answer `VALIDATION_ERROR` with a violation at `/document/reference/reasonCode` and SHALL NOT assign a number.

#### Scenario: Standard code accepted
- **WHEN** a `credit_note` request carries `reference.reasonCode` `PRICE_ERROR` on the test signer
- **THEN** the instance SHALL sign it

#### Scenario: Unknown code refused
- **WHEN** a `credit_note` request carries `reference.reasonCode` `NOT_A_CODE`
- **THEN** the instance SHALL answer `VALIDATION_ERROR` with a violation at `/document/reference/reasonCode` and SHALL NOT assign a number

### Requirement: Declared totals must be arithmetically consistent
The instance SHALL check the five equalities of design D4.2 with exact decimal arithmetic and SHALL answer
`TOTALS_MISMATCH` with `check`, `declared` and `computed` when one fails. The port SHALL NOT round and SHALL NOT
recompute `quantity * unitPrice`.

#### Scenario: Total one unit too high
- **WHEN** an inclusive request declares `totals.total` one unit above the sum of `lines[].lineTotal`
- **THEN** the instance SHALL answer `TOTALS_MISMATCH` with `check: 1`, the declared and the computed value, and SHALL NOT assign a number

#### Scenario: Tax breakdown does not add up
- **WHEN** the sum of `taxBreakdown[].amount` differs from `totals.taxTotal`
- **THEN** the instance SHALL answer `TOTALS_MISMATCH` with `check: 5`

#### Scenario: Exclusive mode
- **WHEN** `taxMode` is `exclusive` and `sum(lineTotal) + taxTotal` equals `total`
- **THEN** the instance SHALL sign the document

### Requirement: Key idempotency and payload hash
`payloadHash` SHALL be `sha256Hex(canonicalJson(document))` over the `document` object of the request. The
package SHALL export `canonicalJson` and `payloadHashOf(document, sha256Hex)` with the hash function injected,
and SHALL ship at least 8 canonical-JSON vectors in `examples/v1/canonical-vectors.json`. On one instance a
second `sign` with the same `signingKey` and the same payload hash SHALL answer `result: "replayed"` with the
stored document and SHALL NOT consume a number. The same key with a different hash SHALL answer
`KEY_REUSED_DIFFERENT_PAYLOAD` and SHALL NOT consume a number. Concurrent requests with one key SHALL produce one number.

#### Scenario: Replay
- **WHEN** the same request is sent twice
- **THEN** the second response SHALL have `result: "replayed"`, the same `number` and `documentHash`, and the next new key SHALL receive the number after the first one

#### Scenario: Same key, other payload
- **WHEN** the same `signingKey` is sent with a changed line quantity
- **THEN** the instance SHALL answer `KEY_REUSED_DIFFERENT_PAYLOAD` with `existingPayloadHash` and `receivedPayloadHash`, and the next new key SHALL receive the number after the last assigned one

#### Scenario: Twenty concurrent requests with one key
- **WHEN** 20 requests with the same key and payload run concurrently
- **THEN** exactly one number SHALL be assigned and every successful response SHALL carry it

#### Scenario: Hash is runtime independent
- **WHEN** the canonical vectors run in Node and in a bare `vm` context
- **THEN** every `canonical` and `sha256` value SHALL equal the committed one

### Requirement: Numbering and time guarantees
On one instance and document kind an assigned number SHALL be unique, strictly increasing in commit order and
inside the active lease. The number, the stored document, the key record and the outbox row SHALL be written in one
transaction. Every error response except `INTERNAL_ERROR` SHALL guarantee that no number was assigned and nothing was stored.
The instance SHALL use its own clock for `document.issuedAt` and SHALL answer `CLOCK_ANOMALY` when that time is
earlier than its last signature or farther from its last trusted time than its configured skew.

#### Scenario: Fifty concurrent distinct keys
- **WHEN** 50 requests with distinct keys run concurrently
- **THEN** the responses SHALL carry 50 distinct numbers, each inside the `[first, last]` range of `folioStatus`

#### Scenario: Expired lease
- **WHEN** the active lease of the document kind has expired
- **THEN** `sign` SHALL answer `LEASE_EXPIRED`, SHALL NOT assign a number, and `consult`, `folioStatus`, `reconcile` and `submissionStatus` SHALL still answer

#### Scenario: Clock moved back
- **WHEN** the instance clock is set earlier than its last signature and a sign arrives
- **THEN** the instance SHALL answer `CLOCK_ANOMALY` with reason `earlier_than_last_signature`

### Requirement: Consult by sale key
`consult` SHALL return `signed` with the stored document and payload hash when the instance holds the key,
`not_found` when neither the instance nor (if it checks) the registry knows the key, and `known_elsewhere` with
the instance id, kind, document kind, series and number when the registry says another instance signed it.
`consult` SHALL NOT write and SHALL NOT consume a number.

#### Scenario: Consult after sign
- **WHEN** a key was signed and then consulted
- **THEN** the response SHALL have `status: "signed"` and the same `payloadHash` and `document` as the sign response

#### Scenario: Unknown key
- **WHEN** an unknown key is consulted
- **THEN** the response SHALL have `status: "not_found"` and `folioStatus` SHALL be unchanged

### Requirement: Folio status
`folioStatus` SHALL return the numbering state of one document kind: `model`, `series`, `leaseState`
(`active`, `expired`, `exhausted`, `none`), `lease`, `nextNumber`, `available`, `used`, `annulled`,
`lowBalance` and `authorizationExpiresAt`, with `lease` null if and only if `leaseState` is `none`, and
`available` and `nextNumber` zero and null unless `leaseState` is `active`.

#### Scenario: Fresh lease
- **WHEN** an instance has a lease `[1, 100]` and nothing was signed
- **THEN** `folioStatus` SHALL report `leaseState: "active"`, `used: 0`, `available: 100` and `nextNumber: 1`

#### Scenario: After five signs
- **WHEN** five documents were signed
- **THEN** `used` SHALL be 5, `available` SHALL be 95 and `nextNumber` SHALL be 6

#### Scenario: No lease
- **WHEN** the lease of a kind is removed
- **THEN** `leaseState` SHALL be `none`, `lease` SHALL be null and `available` SHALL be 0

### Requirement: Reconcile
`reconcile` SHALL compare a terminal's journal entries with the instance and return one result per entry with
outcome `match`, `signed_on_instance`, `missing_on_instance`, `payload_mismatch` or `number_mismatch`, and an
`instanceOnly` list of documents signed for the credential's own terminal inside the window and absent from the
entries. `instanceOnly` SHALL be empty when `complete` is false and SHALL never list another terminal's
documents. `reconcile` SHALL NOT change any counter or state. More than 500 entries SHALL answer `VALIDATION_ERROR`.

#### Scenario: Entry in doubt that the instance signed
- **WHEN** an entry with state `in_doubt` names a key the instance signed with an equal hash
- **THEN** its outcome SHALL be `signed_on_instance` and carry the number and series

#### Scenario: Orphan on the instance
- **WHEN** `complete` is true and the instance signed a document in the window that is not in `entries`
- **THEN** `instanceOnly` SHALL list it

#### Scenario: Incomplete window
- **WHEN** the same request is sent with `complete: false`
- **THEN** `instanceOnly` SHALL be empty

### Requirement: Submission status
`submissionStatus` SHALL return one result per requested key (1 to 100 keys) with `status` one of `not_found`,
`queued`, `held`, `sent`, `accepted`, `rejected`, `retrying`, `in_doubt`, `annulled`, the `attempts` count, the
`authority` reference and the `lastError` (code and message) when present. An `in_doubt` status SHALL be
information only: the port SHALL NOT resend. A signed document SHALL start as `queued` with `attempts: 0`.

#### Scenario: Just signed
- **WHEN** a document was signed and its submission status is requested
- **THEN** the status SHALL be `queued`, `attempts` SHALL be 0 and `number` SHALL equal the signed number

#### Scenario: Unknown key
- **WHEN** an unknown key is requested
- **THEN** the result SHALL have `status: "not_found"`, null `kind`, `series`, `number`, `updatedAt`, `authority`, `lastError`, and `attempts: 0`

#### Scenario: In doubt
- **WHEN** the central outbox marks a document in doubt with code `SII_IN_DOUBT`
- **THEN** the status SHALL be `in_doubt` with that `lastError.code`, and a later `sign` of the same key SHALL answer `replayed` and SHALL NOT create a document

### Requirement: Registry check before assigning a number
An instance that declares the capability `registry-check` SHALL ask the central registry for the key before it
assigns a number. A known key SHALL answer `KEY_SIGNED_ELSEWHERE` with the other instance's id, kind, series
and number and consume nothing. An unknown key SHALL sign with `registryCheck: "checked"`. An unreachable
registry SHALL sign with `registryCheck: "unchecked"`, except when `inDoubt` is true and the tenant option
fail-closed is on, in which case the instance SHALL answer `REGISTRY_UNREACHABLE` and consume nothing. An instance
without the capability SHALL answer `registryCheck: "not_applicable"`.

#### Scenario: Key known elsewhere
- **WHEN** the registry holds the key for another instance
- **THEN** `sign` SHALL answer `KEY_SIGNED_ELSEWHERE` with the other instance's details and the numbering state SHALL be unchanged

#### Scenario: Registry down, fail-closed
- **WHEN** the registry is unreachable, `inDoubt` is true and fail-closed is on
- **THEN** `sign` SHALL answer `REGISTRY_UNREACHABLE` and consume no number

#### Scenario: Registry down, default
- **WHEN** the registry is unreachable and fail-closed is off
- **THEN** `sign` SHALL succeed with `registryCheck: "unchecked"`

### Requirement: HTTP binding
Requests SHALL be `POST` with `Content-Type: application/json; charset=utf-8` and a body of at most 262,144
bytes (`PAYLOAD_TOO_LARGE`, HTTP 413, above that). Every response, errors included, SHALL carry
`X-Fiscal-Port-Version` with the contract version of the instance. Error statuses SHALL be those of the catalogue.
`RATE_LIMITED` SHALL carry `Retry-After`. The package SHALL export the route table, pure encode and decode helpers
and `createHttpFiscalPort({ baseUrl, fetch, headers, timeoutMs })` which performs no retry and no failover.

#### Scenario: Oversized body
- **WHEN** a body of 262,145 bytes is posted to `/fiscal/v1/sign`
- **THEN** the instance SHALL answer HTTP 413 with code `PAYLOAD_TOO_LARGE`

#### Scenario: Timeout in the client
- **WHEN** the injected `fetch` does not answer within `timeoutMs`
- **THEN** `createHttpFiscalPort` SHALL return `{ ok: false }` with code `REQUEST_TIMEOUT`, origin `client` and `retryHint: "consult_first"`

#### Scenario: Version header
- **WHEN** any response is received
- **THEN** its `X-Fiscal-Port-Version` SHALL equal `instance.portVersion` of a success body and have major 1

### Requirement: Version negotiation
Every request SHALL carry `apiVersion` as the major the caller speaks. An instance that does not serve it SHALL
answer HTTP 426 `UNSUPPORTED_API_VERSION` with `details.supportedVersions` and `details.requested`, and
SHALL change no state. A caller SHALL ignore unknown response fields, SHALL use only fields of its own minor, and
SHALL treat an unknown error code by its `retryHint` and HTTP status class.

#### Scenario: Unsupported major
- **WHEN** a request has `apiVersion: "2"` and the instance serves only `"1"`
- **THEN** the instance SHALL answer HTTP 426 with `supportedVersions` containing `"1"`

#### Scenario: Unknown error code
- **WHEN** a client receives an error code that is not in its catalogue with `retryHint: "other_instance"`
- **THEN** the client SHALL treat it as a failover-allowed error and SHALL NOT crash
