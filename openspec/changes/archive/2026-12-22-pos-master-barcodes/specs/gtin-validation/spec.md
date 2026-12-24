# Capability: gtin-validation

Pure functions of the domain library (no IO). **Every rule in this capability is UNCONFIRMED [U] (OQ-D4-16)** until task 1 of `tasks.md` has verified it against the GS1 General Specifications and recorded the source in `docs/pos-platform/sources.md`. Implementation of any requirement below is blocked by that gate. If the verification corrects a rule, this spec is updated first (AGENTS.md section 7). The example codes are fictional and their check digits were recomputed in section 21.2 of the data model document.

## ADDED Requirements

### Requirement: GTIN check digit
The library SHALL provide `computeCheckDigit(digitsWithoutCheck)` and `isValidGtin(code)` for lengths 8, 12, 13 and 14. Weights 3 and 1 alternate starting at the digit next to the check digit, counting from the right. The check digit brings the weighted sum to the next multiple of ten.

#### Scenario: Valid check digits of the worked examples
- **WHEN** `isValidGtin` is called with each of `90000010`, `9000000000018`, `9000000000025`, `9000000000032`, `9000000000049`, `090000000018`, `0090000000018`, `19000000000039`, `012000003455`, `2000123012506`, `2100123029907`
- **THEN** every call SHALL return true

#### Scenario: Invalid check digits
- **WHEN** `isValidGtin` is called with `9000000000019`, `9000000000101` and `90000011`
- **THEN** every call SHALL return false

#### Scenario: Computation for a prefix
- **WHEN** `computeCheckDigit` is called with `900000000001` (12 digits)
- **THEN** it SHALL return 8
- **AND** with `200012301250` it SHALL return 6

#### Scenario: Unsupported input
- **WHEN** the input has letters, or a length other than 8, 12, 13, 14
- **THEN** the function SHALL return a typed failure `INVALID_LENGTH` or `NON_DIGIT` and SHALL NOT throw

### Requirement: Normalisation to GTIN-14
The library SHALL provide `normalizeGtin(code, symbology)` returning the 14-digit left-padded GTIN.

#### Scenario: Padding table of the data model
- **WHEN** `normalizeGtin` is called with `EAN_8` `90000010`, `EAN_13` `9000000000018`, `UPC_A` `090000000018`, `EAN_13` `0090000000018`, `ITF_14` `19000000000039`
- **THEN** the results SHALL be `00000090000010`, `09000000000018`, `00090000000018`, `00090000000018`, `19000000000039`

#### Scenario: Symbology and length must agree
- **WHEN** `normalizeGtin` is called with symbology `UPC_A` and a 13-digit string
- **THEN** it SHALL return a typed failure `LENGTH_MISMATCH`

### Requirement: UPC-E expansion
The library SHALL expand a UPC-E (6 digits, number system 0 assumed, or 8 digits with number system and check digit) to the 12-digit UPC-A by the zero-suppression rule, for number system 0 only (GS1 General Specifications Release 26.0, 5.2.2.4.1: the first digit SHALL be zero). The check digit is that of the expanded UPC-A. The 8-digit form is not described by the GS1 General Specifications (NOT FOUND, UNCONFIRMED). It is therefore a rule flag, `acceptEightDigit` in the library and `BARCODE_RULE_UPC_E_8_DIGIT=on` in the deployment, and it is OFF by default: with the flag off an 8-digit UPC-E fails `INVALID_LENGTH` in the library, `INVALID_FORMAT` when registering, and is not a UPC-E candidate in resolution.

#### Scenario: Worked expansion
- **WHEN** `expandUpcE("123450")` is called
- **THEN** it SHALL return `012000003455`, and `normalizeGtin` of the result as `UPC_A` SHALL be `00012000003455`

#### Scenario: Eight-digit form is off by default
- **WHEN** `expandUpcE("01234505")` is called without the rule flag
- **THEN** it SHALL return the typed failure `INVALID_LENGTH`

#### Scenario: Eight-digit form with the rule flag on
- **WHEN** `expandUpcE("01234505", { acceptEightDigit: true })` is called (number system 0, six digits `123450`, check digit 5)
- **THEN** it SHALL return `012000003455`

#### Scenario: Eight-digit form with a wrong check digit
- **WHEN** `expandUpcE("01234508", { acceptEightDigit: true })` is called
- **THEN** the result SHALL carry `checkDigitValid` false

#### Scenario: Other number systems
- **WHEN** the number system digit is 1 to 9 (GS1 Release 26.0 allows 0 only)
- **THEN** the function SHALL fail with `UPC_E_NUMBER_SYSTEM_UNSUPPORTED`

#### Scenario: Remaining last-digit cases come from the verified source
- **WHEN** the verification note of task 1 (`reports/2026-12-03-gs1-verification.md`) lists the expansion pattern for each last digit
- **THEN** the library tests SHALL contain at least one vector per last-digit case, each taken from the note and not computed by the implementation under test (for example `123455` to `012345000058`, `456784` to `045670000080`, `345670` to `034000005673`, `984753` to `098400000751`)

### Requirement: GS1 application identifier 01
The library SHALL read the GTIN-14 from a GS1-128 or DataBar string that starts with application identifier 01 followed by 14 digits, keep the remainder as raw scan data, and not interpret other identifiers.

#### Scenario: AI 01 read
- **WHEN** `readGs1("0109000000000032")` is called
- **THEN** the GTIN-14 SHALL be `09000000000032` and the remaining data SHALL be empty

#### Scenario: Extra elements are kept raw
- **WHEN** `readGs1("010900000000003210LOT7")` is called
- **THEN** the GTIN-14 SHALL be `09000000000032` and the remaining data SHALL be `10LOT7` and SHALL not be parsed

#### Scenario: Not a GS1 string
- **WHEN** the string has fewer than 16 digits after the identifier `01`, or does not start with `01`
- **THEN** the function SHALL return a typed failure `NOT_GS1_01`

### Requirement: Prefix classification
The library SHALL classify a normalised GTIN with the rows of the platform table `barcode_prefix_rule` passed as input. The rule is chosen by the longest matching prefix among rules whose length range contains the code length, evaluated on the 13-digit form. No match gives `STANDARD_GTIN` with action `ACCEPT`. The country-of-issue prefix SHALL NOT be used for any decision.

#### Scenario: Default rows of B8.3
- **WHEN** the classifier runs with the default rows on `2000123012506`, `2070000000001`, `9780000000002`, `9900000000004`, `9000000000018`, `090000000018`
- **THEN** the results SHALL be, in order: `RESTRICTED_CIRCULATION` with action `ACCEPT_ONLY_IF_SCALE_PATTERN`, the same, `PUBLICATION` with `ACCEPT`, `COUPON` with `REJECT`, `STANDARD_GTIN` with `ACCEPT`, and `STANDARD_GTIN` (UPC-A `090000000018` is `0090000000018` in 13 digits and starts with `00`)

#### Scenario: UPC-A with the variable-measure prefix 2
- **WHEN** a UPC-A starting with `2` is classified
- **THEN** its 13-digit form starts with `02` and SHALL be `RESTRICTED_CIRCULATION`

#### Scenario: Non-zero indicator
- **WHEN** an ITF-14 with indicator 1 such as `19000000000039` is classified
- **THEN** the result SHALL be `STANDARD_GTIN` (assumption A5)

### Requirement: Platform prefix rule data
The master SHALL hold the platform table `barcode_prefix_rule` (no `tenant_id`) seeded with the rows of B8.3 after the verification gate, each row with `prefix`, `min_length`, `max_length`, `classification`, `action` and `note`. The `note` SHALL cite the verified source id once task 1.4 has created it, or the text `UNCONFIRMED` before.

#### Scenario: Seed matches the verified table
- **WHEN** the seed changeset has run
- **THEN** the table SHALL contain exactly the rows of the verification note (rows `02`, `20` to `29`, `977`, `978`, `979`, `981` to `983`, `99` (verified: `984` is reserved, not a coupon prefix))

#### Scenario: Seed is repeatable
- **WHEN** the changelog runs twice
- **THEN** the table SHALL hold the same rows, with no duplicates
