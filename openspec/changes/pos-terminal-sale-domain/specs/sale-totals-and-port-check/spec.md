# Capability: sale-totals-and-port-check

`packages/pos-core/src/sale`. Totals from the vendored library, the document draft of the fiscal port, and the comparison of POS totals with the totals the port echoes. Design D8, D11. Risk R-10, acceptance criterion 4.

## ADDED Requirements

### Requirement: Totals come from the vendored library
`computeTotals` SHALL call `totalise` of `@cc-suit/pos-domain` over the quotes of the active lines with the country profile of the replica, and SHALL return `gross`, `net` and `tax` as decimal strings with the currency's minor digits. It SHALL not compute any amount with floating-point numbers.

#### Scenario: Two lines
- **WHEN** the butter line (gross 5,970, net 5,017, tax 953) and the weighted line (gross 3,735, net 3,139, tax 596) are active, rounding at line
- **THEN** `totals` SHALL be gross `9705`, net `8156`, tax `1549`

#### Scenario: No floating point
- **WHEN** the static check scans `packages/pos-core/src/{sale,checkout}` for `parseFloat`, `Number(` applied to an amount, and arithmetic operators on amount variables
- **THEN** it SHALL find none outside the allow-listed integer counters

### Requirement: The document draft satisfies the five equalities of the port
`buildDocumentDraft` SHALL return a `DocumentDraft` of `pos-mfl-fiscal-port` for which `sum(lines[].lineTotal)` equals `totals.total` (inclusive mode), `totals.subtotal + totals.taxTotal` equals `totals.total`, `sum(taxBreakdown[].base)` equals `totals.subtotal`, and `sum(taxBreakdown[].amount)` equals `totals.taxTotal`, with `lineNumber` strictly increasing from 1 over active lines, whatever the rounding point of the profile.

#### Scenario: Draft of the two-line sale
- **WHEN** the draft is built for the sale of the previous requirement
- **THEN** `lines` SHALL have 2 items numbered 1 and 2 with `lineTotal` `5970` and `3735`, `totals` SHALL be `{subtotal: "8156", taxTotal: "1549", total: "9705"}`, and the draft SHALL validate against `sign.request.schema.json` of the vendored port

#### Scenario: Voided line not in the draft
- **WHEN** line 1 of 3 is voided
- **THEN** the draft SHALL have 2 lines numbered 1 and 2 and the sale SHALL keep its own line numbers 2 and 3

#### Scenario: Rounding at document level
- **WHEN** the profile rounds at `DOCUMENT` and the exact line amounts do not add to the rounded total
- **THEN** the draft SHALL allocate the difference by largest remainder with ties to the lowest line number so that the sum of `lineTotal` equals `totals.total`

#### Scenario: Mixed tax modes
- **WHEN** one line is inclusive and another exclusive
- **THEN** it SHALL throw `MIXED_TAX_MODES`

#### Scenario: Credit note draft
- **WHEN** the draft is built with kind `credit_note` and no reference
- **THEN** it SHALL throw `REFERENCE_REQUIRED`

### Requirement: POS compares its totals with the totals the port echoes
`verifyDocumentAgainstSale(body, response)` SHALL compare as exact decimals `body.totals.gross` with `response.document.totals.total`, `net` with `subtotal` and `tax` with `taxTotal`, and SHALL return `MATCH` only when all three are equal, otherwise `MISMATCH` with the list of differing fields and both values. A `MISMATCH` SHALL be recorded by the caller as the event `document.totals.mismatch` and SHALL block printing and completion.

#### Scenario: Test signer echo equals POS total
- **WHEN** the two-line sale is signed through `createTestSigner().port.sign` and the response is compared
- **THEN** the result SHALL be `MATCH` and `response.document.totals.total` SHALL be `"9705"`

#### Scenario: One unit off
- **WHEN** a stub port answers `document.totals.total` `"9706"`
- **THEN** the result SHALL be `MISMATCH` with one difference `{field: 'total', own: '9705', echoed: '9706'}`

#### Scenario: Numerically equal, textually different
- **WHEN** the echoed total is `"9705.000000"` and the own total is `"9705"`
- **THEN** the result SHALL be `MATCH`

#### Scenario: Three differences
- **WHEN** the stub echoes totals `{subtotal: "8157", taxTotal: "1548", total: "9706"}`
- **THEN** the result SHALL list 3 differences

#### Scenario: Port rejects first
- **WHEN** the draft carries a total one unit above the sum of the lines
- **THEN** the port SHALL answer `TOTALS_MISMATCH` before any comparison is needed, and the test SHALL show both paths end without a document

### Requirement: 1,000 generated baskets
A seeded test SHALL generate 1,000 baskets as in design D11 (500 with a profile that rounds at line and 500 at document), build each draft, sign it through the vendored test signer, and compare. All 1,000 SHALL end `MATCH`, each draft SHALL pass the five equalities, and the expected sums SHALL be recomputed in the test with `Decimal`, not read from the code under test.

#### Scenario: All match
- **WHEN** the 1,000-basket test runs with seed 20261204
- **THEN** 1,000 SHALL be `MATCH`, 0 SHALL be `MISMATCH`, and the run SHALL finish in under 60 seconds on the reference machine (a placeholder bound that catches a quadratic loop)

#### Scenario: The test can fail
- **WHEN** a mutant of `computeTotals` that rounds each line half-down is substituted
- **THEN** at least one basket SHALL end `MISMATCH` or fail an equality, which proves the test has teeth

#### Scenario: Generator is deterministic
- **WHEN** the generator runs twice with the same seed
- **THEN** both outputs SHALL be byte-equal, and a different seed SHALL give a different output
