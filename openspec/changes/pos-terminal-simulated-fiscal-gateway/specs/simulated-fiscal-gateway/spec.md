# Capability: simulated-fiscal-gateway

`packages/pos-core/src/payments/{simulated-gateway,simulated-document}.ts`, lane L8. Design D2, D3, D5, D6, D7, D8.

## ADDED Requirements

### Requirement: The simulated gateway answers valid non-fiscal port responses
`createSimulatedFiscalGateway({ terminalId })` SHALL return a `Members<FiscalGateway>` whose `sign` answers a `SignResponse` with `instance.kind` `test`, `instance.id` `pos-simulator-<terminalId>`, `nonFiscal` `true`, `registryCheck` `not_applicable`, `document.environment` `test`, `document.currency` and `document.totals` equal to the request draft, `document.issuedAt` equal to the draft's `issuedAt`, and `payloadHash` equal to the SHA-256 of the canonical JSON of the draft. Every response and error it returns SHALL validate against the vendored schemas `sign.response.schema.json`, `consult.response.schema.json` and `error.schema.json`.

#### Scenario: Receipt answered
- **WHEN** a receipt draft of total 1,190 is signed under key `SIGN:<terminalId>:17:<uuid>`
- **THEN** the answer SHALL be ok with `result` `signed`, `instance.kind` `test`, `nonFiscal` `true`, `document.kind` `receipt`, `document.totals.total` `"1190"`, and SHALL validate against `sign.response.schema.json`

#### Scenario: Schema-valid in a full run
- **WHEN** the 200-basket run of sales, invoices and returns completes with the simulated gateway
- **THEN** every `SignRequest` sent and every response received SHALL validate against the vendored request and response schemas, with 0 violations

### Requirement: Simulated numbering per kind and per terminal
The document SHALL carry `typeCode` `SIM39` for `receipt`, `SIM33` for `invoice` and `SIM61` for `credit_note`, `series` equal to `SIM` followed by the first 5 hexadecimal characters of the terminal id in upper case, and `number` equal to the sale sequence parsed from the signing key. A signing key not of the form `SIGN:<uuid>:<positive integer>:<uuid>` SHALL be refused with `VALIDATION_ERROR` at `/signingKey` rule `simulated_key_format`, and a key whose terminal part differs from the gateway's terminal id with rule `simulated_terminal`.

#### Scenario: Number from the sequence
- **WHEN** the terminal `a1b2c3d4-…` signs a receipt for sequence 17 and a credit note for sequence 18
- **THEN** the receipt SHALL be `SIM39`, series `SIMA1B2C`, number 17, and the credit note `SIM61`, series `SIMA1B2C`, number 18

#### Scenario: Never a real folio
- **WHEN** any simulated document is compared with the Chile plug-in kinds (`39`, `33`, `61`, series always null)
- **THEN** its `typeCode` SHALL not be `39`, `33` or `61` and its `series` SHALL not be null

#### Scenario: Other terminal's key
- **WHEN** the gateway of terminal A receives a key whose terminal part is terminal B
- **THEN** it SHALL answer `VALIDATION_ERROR` with a violation at `/signingKey` rule `simulated_terminal` and no document

### Requirement: The marker and the placeholder stamp
Every simulated document SHALL carry the text `SIMULADO - SIN VALOR TRIBUTARIO` as the value of its first print line (label `Documento`), as its `verificationText` and as the member `marker` of its signed payload; its second print line SHALL be `Folio simulado` with `<typeCode> <series>-<number>`; its barcode SHALL have format `text`, encoding `utf8` and data `SIMULADO|<typeCode>|<series>|<number>`; its `signed.mediaType` SHALL be `application/json`. It SHALL never carry a barcode of format `pdf417` or `qr`.

#### Scenario: Stamp of a receipt
- **WHEN** receipt 17 of series `SIMA1B2C` is signed
- **THEN** `representation.printLines[0]` SHALL be `{ label: 'Documento', value: 'SIMULADO - SIN VALOR TRIBUTARIO' }`, the barcode data SHALL be `SIMULADO|SIM39|SIMA1B2C|17`, and the base64-decoded `signed.data` SHALL be JSON whose `marker` is `SIMULADO - SIN VALOR TRIBUTARIO`

#### Scenario: Predicate
- **WHEN** `isSimulatedDocument` is called with `{ nonFiscal: true, typeCode: 'SIM61' }`, `{ nonFiscal: true, typeCode: 'T-RCP' }` and `{ nonFiscal: false, typeCode: 'SIM39' }`
- **THEN** it SHALL answer `true`, `false` and `false`

### Requirement: Validation with the port's error codes
`sign` SHALL refuse, with no document recorded: an `apiVersion` other than `1` with `UNSUPPORTED_API_VERSION`; an `invoice` without a receiver with `VALIDATION_ERROR` at `/document/receiver`; a `credit_note` without a reference with `VALIDATION_ERROR` at `/document/reference`; a `credit_note` whose `reference.originalSeries` is not a simulated series with `VALIDATION_ERROR` at `/document/reference/originalSeries` rule `simulated_original_required`; a draft that fails `checkTotals` with `TOTALS_MISMATCH` and the failing check.

#### Scenario: Totals mismatch
- **WHEN** a draft whose line total is one unit above its quantity times unit price is signed
- **THEN** the answer SHALL be `TOTALS_MISMATCH` with `check` 1 and a later `consult` of that key SHALL answer `not_found`

#### Scenario: Credit note for a real document
- **WHEN** a credit note references `originalSeries` null (a real Chilean document)
- **THEN** the answer SHALL be `VALIDATION_ERROR` with a violation at `/document/reference/originalSeries` rule `simulated_original_required`

### Requirement: Replay, payload reuse and consult
Within one gateway instance, a second `sign` of the same key and payload SHALL answer the same document with `result` `replayed`; a second `sign` of the same key with another payload SHALL answer `KEY_REUSED_DIFFERENT_PAYLOAD` with both hashes; `consult` SHALL answer `signed` with the stored payload hash and document for a signed key and `not_found` otherwise, and SHALL never answer `known_elsewhere`. A new gateway instance (after a reload) SHALL answer `not_found` for every key and SHALL sign the same request into a document equal in every member except `result` and `requestId`.

#### Scenario: Replay
- **WHEN** the same request is signed twice
- **THEN** both answers SHALL have equal `document`, the first `signed` and the second `replayed`

#### Scenario: Same document after a reload
- **WHEN** a request is signed by one gateway instance and then by a new instance for the same terminal
- **THEN** the second instance's `consult` SHALL answer `not_found` before signing, and the two documents SHALL be equal (number, series, type code, document hash, representation)

### Requirement: In-doubt and offline behave as the real port
With the test wrapper of `payments/testing/faulty-gateway.ts`, the P10 flow SHALL reach the same outcomes as with the test signer: a timeout after commit SHALL end `COMPLETED` with exactly one document after consult; `NO_INSTANCE` SHALL leave the sale `AWAITING_DOCUMENT` with outcome `RETRYABLE` or `IN_DOUBT_UNRESOLVED` as P10 classifies it; a later attempt without the fault SHALL complete with the same number. The production gateway SHALL expose no fault member.

#### Scenario: Timeout after commit
- **WHEN** the wrapper commits the document and answers `REQUEST_TIMEOUT` once
- **THEN** `requestDocument` SHALL consult, receive `signed`, journal one answer and complete the sale with number equal to its sequence

#### Scenario: Offline then back
- **WHEN** the wrapper answers `NO_INSTANCE` for the first attempt and nothing for the second
- **THEN** the first outcome SHALL not be `COMPLETED`, the sale SHALL stay `AWAITING_DOCUMENT`, and the second attempt SHALL complete it

#### Scenario: No fault API in production code
- **WHEN** the static test scans `packages/pos-core/src/payments` and `apps/terminal/src/app/features` sources outside `testing/` and specs
- **THEN** none SHALL import `faulty-gateway` and the gateway object SHALL have exactly the members `sign`, `consult`, `readiness`

### Requirement: Readiness and no network
`readiness()` SHALL return a signal whose value is `{ ready: true, reason: 'OK', detail: null, updateRequired: false, instanceKind: 'test', level: 'N0' }`. The simulated gateway and its module SHALL make no network call and SHALL import neither `node:crypto`, nor `@cc-suit/test-signer`, nor `@cc-suit/fiscal-client`.

#### Scenario: Ready at once
- **WHEN** the gateway is created before any sign
- **THEN** its readiness SHALL be ready with `instanceKind` `test` and `level` `N0`

#### Scenario: No network and browser-safe imports
- **WHEN** the 200-basket run executes with a fetch spy that fails on any call, and the static test reads the imports of the simulated modules
- **THEN** the spy SHALL record 0 calls and no import SHALL name `node:crypto`, `@cc-suit/test-signer` or `@cc-suit/fiscal-client`
