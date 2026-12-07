# Capability: fiscal-test-signer

`packages/test-signer` (`@cc-suit/test-signer`): the deterministic, key-free, non-fiscal implementation of the
fiscal port that lets CC_SUIT_POS finish Phase 2 without any real signing (roadmap 2.9). Details in `design.md` D9.

## ADDED Requirements

### Requirement: Factory and surface
`createTestSigner(options)` SHALL return `{ port, handler, control, plugin }`: a `FiscalPort`, a transport-neutral
HTTP handler implementing the binding, a `ConformanceControl` and the `ZZ` `CountryPlugin`. The handler SHALL
expose no control route. The port, the handler and `createHttpFiscalPort` over an in-memory `fetch` SHALL give
equal results for the same calls.

#### Scenario: Same behaviour through the HTTP binding
- **WHEN** the same ordered script of 20 calls runs on the port and through the handler with `createHttpFiscalPort`
- **THEN** the typed results SHALL be equal

#### Scenario: No control route
- **WHEN** a request is sent to `/fiscal/v1/control` or any other path under `/fiscal/v1/` outside the five routes
- **THEN** the handler SHALL answer HTTP 404 `UNKNOWN_OPERATION`

### Requirement: Determinism
With the same options and the same ordered calls the test signer SHALL return byte-identical responses. Its
default clock SHALL start at `2026-01-01T00:00:00.000Z` and advance one second per read. Numbers SHALL start at
`lease.first` and increase by one. It SHALL NOT read the wall clock, a random source or the environment.

#### Scenario: Two fresh signers
- **WHEN** two fresh signers receive the same 20 calls
- **THEN** the two transcripts SHALL be byte-identical

#### Scenario: Static scan
- **WHEN** the source of `packages/test-signer/src` is scanned
- **THEN** it SHALL contain no `Date.now`, `new Date()` without an argument, `Math.random`, `randomUUID` or `process.env`

### Requirement: No key and no secret
The package SHALL contain no private key, certificate, numbering authorization, password or secret, no import of a
signing library (`node-forge`, `xml-crypto`) and no call to a key service. The "signature" SHALL be
`sha256Hex("ZZ-NON-FISCAL-TEST|" + kind + "|" + number + "|" + payloadHash)`, a hash of public values anyone can
recompute. The signed bytes SHALL be the canonical JSON of `{ nonFiscal, marker, kind, series, number, issuedAt,
payloadHash, signature }`.

#### Scenario: Dependency and content scan
- **WHEN** `package.json` and the sources are scanned
- **THEN** there SHALL be no dependency on a signing library and no PEM or XML key marker

#### Scenario: Anyone can recompute the signature
- **WHEN** a test recomputes the signature from the response fields
- **THEN** it SHALL equal the signature inside the signed bytes

### Requirement: Clearly marked non-fiscal
Every response SHALL carry `nonFiscal: true`, `instance.kind: "test"` and `document.environment: "test"`; series
SHALL be `TEST` and type codes SHALL be `T-RCP`, `T-INV` and `T-CRN`; `representation.printLines` SHALL begin
with `{ label: "NON-FISCAL", value: "TEST DOCUMENT - NOT VALID FOR TAX PURPOSES" }`, `verificationText` SHALL equal
that value, and the barcode SHALL be `{ format: "text", encoding: "utf8", data: "ZZ-NON-FISCAL-TEST:" +
signature }`. `assertFiscalGrade` of the port package SHALL return `NON_FISCAL_DOCUMENT` for any such response.

#### Scenario: Five markers
- **WHEN** a receipt is signed
- **THEN** the response SHALL show all five markers above

#### Scenario: Production guard
- **WHEN** `assertFiscalGrade` receives the response
- **THEN** it SHALL return `NON_FISCAL_DOCUMENT`

#### Scenario: Not importable by real instances
- **WHEN** the lint boundary rule added by this change runs on `services/local-instance` and `services/cloud-instance` stubs that import `@cc-suit/test-signer`
- **THEN** the rule SHALL fail the lint

### Requirement: Scriptable faults
`control.script(fault)` SHALL queue faults `{ operation, code, times, details? }` for any catalogue code of origin
`instance`, and the client-origin codes `NO_INSTANCE`, `REQUEST_TIMEOUT` and `TRANSPORT_ERROR` through the port.
The fault `dropResponseAfterCommit` (`{ operation: "sign", times }`) SHALL commit the sign (number consumed, key
stored, outbox row `queued`) and return `REQUEST_TIMEOUT` to the caller.

#### Scenario: Scripted lease error
- **WHEN** a fault `{ operation: "sign", code: "LEASE_EXPIRED", times: 1 }` is queued
- **THEN** the next sign SHALL answer `LEASE_EXPIRED` and consume no number, and the sign after it SHALL succeed

#### Scenario: Response lost after commit
- **WHEN** `dropResponseAfterCommit` is queued and a sign runs
- **THEN** the caller SHALL see `REQUEST_TIMEOUT`, and `consult` of the key SHALL return `signed` with number 1 on a fresh signer

### Requirement: Totals check and echo
The test signer SHALL apply the five checks of design D4.2 and SHALL return `document.totals` computed from the
stored document, so that POS tests compare the domain total with the echoed total. It SHALL NOT claim
independence from `pos-domain`. The signer checks the five arithmetic equalities without a domain library (assumption A-2, accepted by the S-1 review); the line-level recomputation of totals with the vendored domain library is a POS test (P01, P10) that compares its own total with the echoed `document.totals`.

#### Scenario: Echo
- **WHEN** a valid document with total "1190" is signed
- **THEN** `document.totals.total` SHALL be "1190"

#### Scenario: Mismatch
- **WHEN** the declared subtotal plus tax does not equal the declared total
- **THEN** the signer SHALL answer `TOTALS_MISMATCH` with `check: 3`

### Requirement: The `ZZ` plug-in
The test signer SHALL export a `CountryPlugin` with `countryCode: "ZZ"` and a builder with kinds `receipt`
(`T-RCP`, no receiver required), `invoice` (`T-INV`, receiver required) and `credit_note` (`T-CRN`, reference
required), a `leased_range` numbering policy, a signer with `profile: "zz-test-v1"`, a submitter whose
`correlationId` is `"ZZ:" + kind + ":" + series + ":" + number`, an offline policy and a correction policy with
the options `ZZ-WITHDRAW` and `ZZ-CREDIT` and `reasonCodes` equal to exactly the five codes of `STANDARD_CREDIT_NOTE_REASON_CODES` (no other). It SHALL pass `runPluginConformance`.

#### Scenario: ZZ lists exactly the five standard reason codes
- **WHEN** a test reads `plugin.correctionPolicy.reasonCodes` of the `ZZ` plug-in
- **THEN** the `code` values SHALL equal `DEFECTIVE`, `WRONG_ITEM`, `CHANGED_MIND`, `PRICE_ERROR`, `OTHER` and nothing else

#### Scenario: Plug-in conformance
- **WHEN** `runPluginConformance(plugin, support)` runs on the `ZZ` plug-in
- **THEN** all 13 plug-in cases SHALL pass

#### Scenario: Port uses the plug-in
- **WHEN** the test signer signs a receipt
- **THEN** the number SHALL come from the plug-in `numberingPolicy.next` and the bytes from the plug-in `documentBuilder.build`
