# Capability: chile-document-builder

`packages/country-cl/src/builder/`. Implements `DocumentBuilder` of `pos-mfl-fiscal-port` D8. Normative detail in `design.md` D1, D2. All type codes and limits are UNCONFIRMED (no SII page opened for them).

## ADDED Requirements

### Requirement: Three kinds with Chile type codes from data
`documentBuilder.kinds` SHALL list `receipt` with `typeCode` `39`, `invoice` with `33` and `credit_note` with `61`, with `requiresReceiver` false, true, true, `requiresReference` false, false, true and `maxLines` 1000, read from `kinds.json`. The plug-in SHALL contain no tax rate: no numeric literal equal to a VAT rate in `src/**` outside tests and fixtures.

#### Scenario: Kinds
- **WHEN** a test reads `kinds`
- **THEN** it SHALL equal the table of the requirement, with unique kinds and type codes

#### Scenario: No rate in code
- **WHEN** a test scans `src/**/*.ts` (excluding `*.test.ts`) for the integer literals 19 and 0.19
- **THEN** it SHALL find none

### Requirement: Validation includes the five port checks and Chile rules
`validate(draft)` SHALL return a violation for each of the five arithmetic checks of `pos-mfl-fiscal-port` D4.2 that fails, and SHALL return violations `clp_whole_pesos` (any monetary field with a non-zero fraction), `exempt_only_not_supported` (every line has `taxCode` `EXENTO`), `receiver_required` (invoice or credit note with null receiver), `reference_required` (credit note with null reference) and `tax_code_unknown` (a `taxCode` that is neither `IVA` nor `EXENTO`), each with a JSON Pointer path. It SHALL be pure and deterministic.

#### Scenario: Fractional pesos
- **WHEN** a draft has `lines[0].lineTotal` `"1000.5"`
- **THEN** `validate` SHALL return a violation at `/document/lines/0/lineTotal` with rule `clp_whole_pesos`

#### Scenario: Weighed quantity allowed
- **WHEN** a draft has `quantity` `"0.753"` and whole-peso amounts
- **THEN** `validate` SHALL return no violation for the quantity

#### Scenario: Missing receiver on invoice
- **WHEN** an invoice draft has `receiver: null`
- **THEN** `validate` SHALL return a violation at `/document/receiver`

#### Scenario: Exempt only
- **WHEN** every line of a receipt has `taxCode` `EXENTO`
- **THEN** `validate` SHALL return `exempt_only_not_supported`

#### Scenario: Determinism
- **WHEN** `validate` runs 100 times on each sample draft
- **THEN** all results for one draft SHALL be equal

### Requirement: Build produces the canonical unsigned payload
`build(draft, assignment, issuedAt)` SHALL return an `UnsignedDocument` whose `bytes` are the canonical JSON (the rule of `pos-mfl-fiscal-port` D5) of a `ChilePayload` with `tipoDTE`, `folio`, `fechaEmision`, `receptor`, `totales`, `detalles` and, for a credit note, `referencias`. The payload SHALL contain no issuer, no CAF and no key. Totals SHALL be mapped as in `design.md` D2: receipt `montoTotal` equals the sum of line totals; invoice and credit note `montoTotal` equals `montoNeto + montoExento + iva`.

#### Scenario: Deterministic bytes
- **WHEN** `build` is called twice with the same draft, assignment and time
- **THEN** the two `bytes` SHALL be equal

#### Scenario: Receipt totals
- **WHEN** a receipt draft has three affected lines of 1190, 2380 and 595 and one exempt line of 500
- **THEN** `totales.montoTotal` SHALL be 4665, `montoExento` 500 and `montoNeto + iva` 4165 (the sums are recomputed by the test from the draft, not copied)

#### Scenario: Anonymous receipt receiver
- **WHEN** a receipt draft has `receiver: null`
- **THEN** `receptor` SHALL be the configured anonymous receiver of `receipt-defaults.json`

#### Scenario: No key or issuer in bytes
- **WHEN** the bytes of a build are scanned for `RSASK`, `PRIVATE`, `emisor` and `caf`
- **THEN** none SHALL be found

#### Scenario: Credit note reference
- **WHEN** a credit note draft carries a reference to original number 17 of type 39
- **THEN** `referencias[0]` SHALL carry the original type code, number and date and the reason code mapped from `corrections.json`
