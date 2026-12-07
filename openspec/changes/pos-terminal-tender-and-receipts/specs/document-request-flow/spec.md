# Capability: document-request-flow

`packages/pos-core/src/payments/request-document.ts`. Journal first, call, compare, complete. Design D3. Acceptance criterion 4; risks R-2 (same instance) and R-10. Tests use the vendored test signer through a `FiscalGateway` adapter and the fault control of the signer.

## ADDED Requirements

### Requirement: Order of effects
`requestDocument` SHALL move the sale to `AWAITING_DOCUMENT`, write the journal request before calling the gateway, record the journal response before comparing or completing, compare the totals, and only then complete the sale; it SHALL never print.

#### Scenario: Happy path order
- **WHEN** a fully tendered two-line sale is requested with a spy over the store and the gateway
- **THEN** the calls SHALL be `transition`, `appendRequest`, `sign`, `recordResponse`, `completeSale` in that order and the outcome SHALL be `COMPLETED` with the sale stored as `COMPLETED`

#### Scenario: Totals match
- **WHEN** the test signer signs the sale
- **THEN** `response.document.totals.total` SHALL equal `"9705"`, the comparison SHALL be `MATCH` and the sale body SHALL hold the series, number, type code and document hash

#### Scenario: Incomplete tender
- **WHEN** `remaining` is above zero
- **THEN** it SHALL fail with `TENDER_INCOMPLETE` and nothing SHALL be written

#### Scenario: Called twice
- **WHEN** `requestDocument` is called again for a completed sale
- **THEN** it SHALL return `COMPLETED` and the gateway SHALL not be called

### Requirement: Credit notes use the same flow
`requestDocument` SHALL accept `kind` `credit_note` with a `CorrectionReference` for a sale whose body `kind` is `RETURN`, SHALL compute the remaining amount from the absolute values of its refund tenders, and SHALL record `kind` and `issuedAt` of the answered document in the sale body.

#### Scenario: Credit note
- **WHEN** a return sale with gross 1,990 and one refund tender of `"-1990"` is requested with a reference to document `TEST` number 17
- **THEN** the draft SHALL be a `credit_note` with that reference, the outcome SHALL be `COMPLETED`, and `document.kind` SHALL be `credit_note`

#### Scenario: Missing reference
- **WHEN** `kind` is `credit_note` and `reference` is null
- **THEN** it SHALL fail with `REFERENCE_REQUIRED` and nothing SHALL be written

#### Scenario: Document stamps in the body
- **WHEN** any document is answered
- **THEN** the sale body `document` SHALL hold `kind` and `issuedAt` equal to the response's

### Requirement: The request is frozen at the first attempt
The request body SHALL be built once, written to the journal, and reused verbatim by every retry, so the payload hash is the same and the instance answers `replayed`.

#### Scenario: Retry after a retryable error
- **WHEN** the first `sign` answers `NO_INSTANCE` and the second succeeds a minute later (clock advanced)
- **THEN** both calls SHALL carry the same `document` including the same `issuedAt`, the journal SHALL hold 1 entry, and the signer SHALL have issued 1 document

#### Scenario: Crash after the response
- **WHEN** the process stops after `recordResponse` and before `completeSale`, and `requestDocument` runs again after a reopen
- **THEN** the gateway SHALL not be called, and the sale SHALL complete with the stored response once

#### Scenario: Crash after the request
- **WHEN** the process stops after `appendRequest` and before `sign`
- **THEN** the next call SHALL reuse the journalled body and issue exactly 1 document

### Requirement: The journal travels up as events
The request and the response SHALL each be written together with a `SIGNING_JOURNAL` upload event (`SIGN_REQUESTED`, `SIGN_ANSWERED`) in the same transaction, and the events SHALL carry identifiers, the payload hash, the instance and the document number, and no document body, receiver or line data.

#### Scenario: Two events
- **WHEN** a sale is signed
- **THEN** the queue SHALL hold 2 `SIGNING_JOURNAL` entries for the signing key (requested, answered) in that order, and the sale entry after them

#### Scenario: Atomic with the journal
- **WHEN** the store fails at the second write of the request transaction
- **THEN** neither the journal entry nor the event SHALL exist and the gateway SHALL not be called

#### Scenario: No personal data
- **WHEN** an invoice with a receiver is signed
- **THEN** the serialised events SHALL not contain the receiver's identifier, name or address

### Requirement: The comparison blocks a mismatch
When `verifyDocumentAgainstSale` returns `MISMATCH`, the outcome SHALL be `BLOCKED_MISMATCH`, the journal response SHALL stay recorded, the local event `document.totals.mismatch` SHALL be written, the sale SHALL stay `AWAITING_DOCUMENT`, and nothing SHALL be completed or printed.

#### Scenario: One unit off
- **WHEN** a stub gateway answers `document.totals.total` `"9706"`
- **THEN** the outcome SHALL be `BLOCKED_MISMATCH`, the sale state `AWAITING_DOCUMENT`, the queue empty of `SALE` entries, and the printer fake untouched

#### Scenario: Event content
- **WHEN** the event is read
- **THEN** it SHALL hold the field names and the two values and no line data

#### Scenario: Retry gives the same
- **WHEN** the flow is called again
- **THEN** the journalled response SHALL be reused and the outcome SHALL be `BLOCKED_MISMATCH` again

### Requirement: Error classes
The flow SHALL classify failures by `retryHint` first and code second: `consult_first` runs a consult; `other_instance` and `same_instance` give `RETRYABLE` with the code and `retryAfterSeconds`; `KEY_SIGNED_ELSEWHERE` gives `RETRYABLE` with the details; `none` gives `DEFINITE_REFUSAL`; an unknown code falls back to the HTTP status class.

#### Scenario: No instance, then available
- **WHEN** the test signer is scripted to answer `NO_INSTANCE` 3 times and then succeed
- **THEN** the first 3 outcomes SHALL be `RETRYABLE` with code `NO_INSTANCE`, the 4th `COMPLETED`, the sale SHALL stay `AWAITING_DOCUMENT` in between and the journal SHALL hold 1 entry

#### Scenario: Definite refusal
- **WHEN** the signer answers `VALIDATION_ERROR`
- **THEN** the outcome SHALL be `DEFINITE_REFUSAL` with the code and the sale SHALL stay `AWAITING_DOCUMENT`

#### Scenario: Unknown code
- **WHEN** an unknown code arrives with HTTP status 503 and with 422
- **THEN** the outcomes SHALL be `RETRYABLE` and `DEFINITE_REFUSAL`

#### Scenario: Table covered
- **WHEN** every code of the E7 catalogue with origin `instance` or `client` is fed to the classifier
- **THEN** each SHALL map to the class its `retryHint` implies and a test SHALL fail if a code of the vendored catalogue is not covered

### Requirement: Unknown outcome is consulted
For `REQUEST_TIMEOUT`, `TRANSPORT_ERROR`, `INTERNAL_ERROR` and `INVALID_RESPONSE` the flow SHALL call `consult` with the signing key: `signed` completes with the consulted document if its payload hash equals the hash of the journalled document; `not_found` repeats `sign` once with the same body; `known_elsewhere` and a failed consult give `IN_DOUBT_UNRESOLVED`.

#### Scenario: Response lost after commit
- **WHEN** the test signer commits and then returns `REQUEST_TIMEOUT` (`dropResponseAfterCommit`)
- **THEN** the flow SHALL consult, find `signed`, complete the sale with the consulted document and the signer SHALL have consumed exactly 1 number

#### Scenario: Never reached the instance
- **WHEN** the signer answers `TRANSPORT_ERROR` before the commit
- **THEN** the consult SHALL answer `not_found`, the repeat SHALL succeed and exactly 1 number SHALL be consumed

#### Scenario: Another instance has it
- **WHEN** the consult answers `known_elsewhere`
- **THEN** the outcome SHALL be `IN_DOUBT_UNRESOLVED` and the sale SHALL stay `AWAITING_DOCUMENT`

#### Scenario: Journal state names
- **WHEN** a request is journalled, the answer is lost, `consult` answers `known_elsewhere`, and later the same key is answered
- **THEN** the entry SHALL be `REQUESTED` after `appendRequest` (this change never calls `markInDoubt`), the outcome SHALL be `IN_DOUBT_UNRESOLVED`, `listUnanswered()` SHALL return the entry in any unanswered state, and after `recordResponse` the entry SHALL be `ANSWERED` whether it was `REQUESTED` or `IN_DOUBT`

#### Scenario: Hash differs
- **WHEN** the consulted `payloadHash` differs from the journalled document's hash
- **THEN** the outcome SHALL be `DEFINITE_REFUSAL` with `PAYLOAD_HASH_DIFFERS`

### Requirement: Production guard
With `policy.requireFiscalGrade`, a response with `nonFiscal` true or `instance.kind` `test` SHALL give `NON_FISCAL_REFUSED`: the response is journalled, the event `document.nonfiscal.refused` is written, and the sale is not completed or printed.

#### Scenario: Test document in production
- **WHEN** the test signer answers while `requireFiscalGrade` is true
- **THEN** the outcome SHALL be `NON_FISCAL_REFUSED` and no `SALE` queue entry SHALL exist

#### Scenario: Default is production-safe
- **WHEN** no `FISCAL_POLICY` provider exists
- **THEN** the policy SHALL be `{ requireFiscalGrade: true }`

#### Scenario: Development
- **WHEN** `requireFiscalGrade` is false
- **THEN** the same answer SHALL complete the sale and the receipt SHALL carry the non-fiscal banner

### Requirement: No MFL means the sale is blocked
With the default gateway the document SHALL never be obtained and no sale SHALL be completed.

#### Scenario: Default gateway
- **WHEN** `requestDocument` runs with `UNAVAILABLE_FISCAL_GATEWAY` for a fully tendered sale
- **THEN** the outcome SHALL be `RETRYABLE` with code `NO_INSTANCE`, the sale SHALL stay `AWAITING_DOCUMENT`, and the store SHALL hold 0 completed sales and 0 `SALE` queue entries

#### Scenario: Pre-flight avoids the card case
- **WHEN** the gateway is unavailable before the first tender
- **THEN** no tender SHALL be captured (see tender-capture) so no customer is charged

### Requirement: The same flow serves 1,000 baskets and 200 sales
The flow SHALL complete the 1,000 generated baskets of P01 and the 200 scripted sales of design D8, with every comparison `MATCH`.

#### Scenario: 1,000 baskets
- **WHEN** the generator of P01 supplies 1,000 baskets (500 per rounding point) and each is tendered in cash and requested
- **THEN** 1,000 outcomes SHALL be `COMPLETED` and 0 `BLOCKED_MISMATCH`

#### Scenario: 200 sales
- **WHEN** the D8 script runs on the in-memory store and on SQLite
- **THEN** 200 sales SHALL complete, the signer numbers SHALL be 1 to 200 without a gap, and the journal SHALL hold 200 answered entries and 0 unanswered
