# Capability: chile-correction-policy

`packages/country-cl/src/correction/`. Implements `CorrectionPolicy` of `pos-mfl-fiscal-port` D8 and the AN-1 and AN-2 layers of ADR-007. The legal form of both options is UNCONFIRMED (OQ-5, OQ-17); they are profile data.

## ADDED Requirements

### Requirement: Two options as data
`options(situation)` SHALL offer `AN-1` (kind `withdraw_unsubmitted`, approval `fiscal_administrator`) only when `submission` is `held` or `queued` and `deliveredToCustomer` is false, and `AN-2` (kind `reverse_by_credit_note`, approval `fiscal_administrator`, `creditNoteKind` `credit_note`) when `submission` is `sent`, `accepted` or `retrying` or the document was delivered. It SHALL offer neither for `in_doubt`.

#### Scenario: Never delivered, never submitted
- **WHEN** the cause is `duplicate_for_sale`, status `held`, `deliveredToCustomer` false
- **THEN** `options` SHALL contain `AN-1` and `AN-2` SHALL be absent

#### Scenario: Submitted
- **WHEN** the status is `accepted`
- **THEN** `options` SHALL contain `AN-2` and no option of kind `withdraw_unsubmitted`

#### Scenario: Delivered but held
- **WHEN** status is `held` and `deliveredToCustomer` is true
- **THEN** `options` SHALL contain `AN-2` and SHALL NOT contain `AN-1`

#### Scenario: In doubt
- **WHEN** the status is `in_doubt`
- **THEN** `options` SHALL be empty

### Requirement: Reason codes and references
`reasonCodes` SHALL include the five standard codes `DEFECTIVE`, `WRONG_ITEM`, `CHANGED_MIND`, `PRICE_ERROR` and `OTHER` (the entries of `STANDARD_CREDIT_NOTE_REASON_CODES`, S-1 amendment A-15) and the Chile codes `duplicate_for_sale`, `customer_return` and `issuing_error`, eight in all, each with a description. The mapping of the five standard codes to the SII reference code is UNCONFIRMED; the fallback maps all five to one default `codigo` in `corrections.json`. `buildReference` SHALL return every field of `CorrectionReference` (`originalKind`, `originalSeries`, `originalNumber`, `originalIssuedAt`, `reasonCode`, `reasonText`) and SHALL reject a `reasonCode` that is not listed.

#### Scenario: Reference complete
- **WHEN** `buildReference` is called for original number 17 with option `AN-2` and reason `customer_return`
- **THEN** the six fields SHALL be present, `originalSeries` SHALL be null and `originalNumber` SHALL be 17

#### Scenario: Five standard codes
- **WHEN** `reasonCodes` is compared with `STANDARD_CREDIT_NOTE_REASON_CODES` of `@cc-suit/fiscal-port`
- **THEN** every standard `code` SHALL be present with a non-empty description, no `code` SHALL be duplicated, there SHALL be eight entries, and `buildReference` SHALL accept each of the five and put the standard code in `reasonText`

#### Scenario: Reference code mapping is data
- **WHEN** `corrections.json` is read
- **THEN** each of the eight reason codes SHALL map to a `codigo` of 1, 2 or 3, the file header SHALL say `"status": "UNCONFIRMED"` for the five standard codes, and changing one mapping in the file SHALL change `referencias[0]` of a built credit note with no code change

#### Scenario: Unknown reason
- **WHEN** `buildReference` receives reason `"unknown_reason"`
- **THEN** it SHALL throw a validation error naming the allowed codes

### Requirement: Plug-in conformance
`runPluginConformance(createChilePlugin(deps), support)` SHALL pass all 13 cases FP-P01 to FP-P13, with sample drafts for the three kinds and a deterministic `KeyAccess` factory built from seeded material.

#### Scenario: Conformance green
- **WHEN** the suite runs against the Chile plug-in
- **THEN** 13 cases SHALL pass and none SHALL be skipped

#### Scenario: Mutants fail
- **WHEN** the suite runs against three mutants of the Chile plug-in (numbering returns a number past `last`, `interpret` returns `rejected` for an unknown body, `options` offers `AN-1` for `accepted`)
- **THEN** FP-P06, FP-P11 and FP-P12 SHALL fail respectively
