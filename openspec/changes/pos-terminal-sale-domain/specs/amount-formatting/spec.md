# Capability: amount-formatting

`packages/pos-core/src/checkout/format.ts` and `packages/pos-core/conformance/sale/format-vectors.json`. The one shared formatter of decimal strings for display (S-1 amendment A-14). Design D13. New in the S-3 pass; consumers are P07, P09, P10, P11 and P19.

## ADDED Requirements

### Requirement: formatDecimal formats a decimal string without floating point
`formatDecimal(amount, minorDigits, locale)` SHALL be exported from `@cc-suit/pos-core` (through the `checkout` barrel) and SHALL return the display text of `amount` for `locale` `es-CL` or `en`, using string arithmetic only (no `Number`, `parseFloat`, `toFixed`, `Intl`, `BigInt`). `amount` SHALL match `^-?(0|[1-9][0-9]*)(\.[0-9]+)?$` and have at most 64 characters, `minorDigits` SHALL be an integer from 0 to 6. The output SHALL group the integer part by 3 digits (always from 4 digits), use `.` for grouping and `,` for the decimal mark in `es-CL`, `,` and `.` in `en`, contain no currency symbol and no space, and have exactly `minorDigits` fraction digits (no mark when 0).

#### Scenario: Locale separators
- **WHEN** `5970` is formatted with 0 digits for `es-CL` and for `en`, and `1234567.5` with 2 digits for `en` and for `es-CL`
- **THEN** the results SHALL be `5.970`, `5,970`, `1,234,567.50` and `1.234.567,50`

#### Scenario: Quantity scale
- **WHEN** `0.750000` is formatted with 3 digits for `es-CL`
- **THEN** the result SHALL be `0,750`

#### Scenario: Large integer part
- **WHEN** `12345678901234567890.123456` is formatted with 6 digits for `en`
- **THEN** the result SHALL be `12,345,678,901,234,567,890.123456` (no loss above 2^53)

#### Scenario: No floating point
- **WHEN** the static test reads `format.ts`
- **THEN** it SHALL find no `Number(`, `parseFloat`, `toFixed`, `Intl` or `BigInt`

### Requirement: Rounding is half away from zero with carry, and negative zero has no sign
When `amount` has more fraction digits than `minorDigits`, the function SHALL round half away from zero on the digit string, carrying through the integer part. When it has fewer, it SHALL pad with zeros. A negative value SHALL keep a leading `-` before the first digit in both locales, and a value that rounds to zero SHALL be printed without the sign.

#### Scenario: Half rounds away from zero
- **WHEN** `2.5` with 0 digits, `0.005` with 2 digits and `-1990.5` with 0 digits for `es-CL` are formatted
- **THEN** the results SHALL be `3`, `0.01` (for `en`) and `-1.991`

#### Scenario: Carry
- **WHEN** `999.995` is formatted with 2 digits for `en`
- **THEN** the result SHALL be `1,000.00`

#### Scenario: Below half
- **WHEN** `2.4999` with 0 digits and `0.004` with 2 digits are formatted for `en`
- **THEN** the results SHALL be `2` and `0.00`

#### Scenario: Negative zero
- **WHEN** `-0.4` with 0 digits and `-0` with 0 digits are formatted for `en`
- **THEN** both results SHALL be `0`

### Requirement: Invalid input throws a typed error that does not echo the input
The function SHALL throw `FormatDecimalError` with code `FORMAT_AMOUNT_INVALID` for text that does not match the decimal pattern, `FORMAT_MINOR_DIGITS_INVALID` for a `minorDigits` that is not an integer from 0 to 6, and `FORMAT_LOCALE_UNSUPPORTED` for any locale other than `es-CL` and `en`. The error message SHALL NOT contain the input text.

#### Scenario: Bad text
- **WHEN** the text is empty, ` 1`, `+1`, `1e3`, `12,5`, `.5`, `5.`, `007`, `1.2.3` or `NaN`
- **THEN** the function SHALL throw `FORMAT_AMOUNT_INVALID` and the message SHALL not contain the text

#### Scenario: Bad digits and locale
- **WHEN** `minorDigits` is -1, 7 or 1.5, and the locale is `fr-FR`
- **THEN** the function SHALL throw `FORMAT_MINOR_DIGITS_INVALID` for the first three and `FORMAT_LOCALE_UNSUPPORTED` for the last

### Requirement: One vector file is the parity oracle
`packages/pos-core/conformance/sale/format-vectors.json` SHALL hold `{ "version": 1, "cases": [...], "errorCases": [...] }` with exactly the 24 value cases and 14 error cases below (ids unique). A test of P01 SHALL run every case against `formatDecimal`. Consumers (P07, P09) SHALL run the same file against their own re-export, and a re-export SHALL be the same function object as the barrel export. No other change SHALL own or copy a formatter (P09 does not own `payments/format.ts`).

Value cases (`amount`, `minorDigits`, `locale` give `expected`):

| Id | amount | minorDigits | locale | expected |
|---|---|---|---|---|
| V01 | `5970` | 0 | es-CL | `5.970` |
| V02 | `5970` | 0 | en | `5,970` |
| V03 | `1234567.5` | 2 | en | `1,234,567.50` |
| V04 | `1234567.5` | 2 | es-CL | `1.234.567,50` |
| V05 | `0.750000` | 3 | es-CL | `0,750` |
| V06 | `0.750000` | 3 | en | `0.750` |
| V07 | `0` | 0 | en | `0` |
| V08 | `0` | 2 | es-CL | `0,00` |
| V09 | `999` | 0 | en | `999` |
| V10 | `1000` | 0 | en | `1,000` |
| V11 | `1990.0000` | 0 | es-CL | `1.990` |
| V12 | `2.5` | 0 | en | `3` |
| V13 | `2.4999` | 0 | en | `2` |
| V14 | `0.005` | 2 | en | `0.01` |
| V15 | `0.004` | 2 | en | `0.00` |
| V16 | `999.995` | 2 | en | `1,000.00` |
| V17 | `-1990.4` | 0 | es-CL | `-1.990` |
| V18 | `-1990.5` | 0 | es-CL | `-1.991` |
| V19 | `-0.4` | 0 | en | `0` |
| V20 | `-0` | 0 | en | `0` |
| V21 | `-1234.5` | 1 | es-CL | `-1.234,5` |
| V22 | `12345678901234567890.123456` | 6 | en | `12,345,678,901,234,567,890.123456` |
| V23 | `1000000` | 0 | es-CL | `1.000.000` |
| V24 | `3735` | 2 | es-CL | `3.735,00` |

Error cases (each throws the `code`):

| Id | amount | minorDigits | locale | code |
|---|---|---|---|---|
| E01 | `` | 0 | en | `FORMAT_AMOUNT_INVALID` |
| E02 | ` 1` | 0 | en | `FORMAT_AMOUNT_INVALID` |
| E03 | `+1` | 0 | en | `FORMAT_AMOUNT_INVALID` |
| E04 | `1e3` | 0 | en | `FORMAT_AMOUNT_INVALID` |
| E05 | `12,5` | 0 | es-CL | `FORMAT_AMOUNT_INVALID` |
| E06 | `.5` | 1 | en | `FORMAT_AMOUNT_INVALID` |
| E07 | `5.` | 0 | en | `FORMAT_AMOUNT_INVALID` |
| E08 | `007` | 0 | en | `FORMAT_AMOUNT_INVALID` |
| E09 | `1.2.3` | 0 | en | `FORMAT_AMOUNT_INVALID` |
| E10 | `NaN` | 0 | en | `FORMAT_AMOUNT_INVALID` |
| E11 | `1990` | -1 | en | `FORMAT_MINOR_DIGITS_INVALID` |
| E12 | `1990` | 7 | en | `FORMAT_MINOR_DIGITS_INVALID` |
| E13 | `1990` | 1.5 | en | `FORMAT_MINOR_DIGITS_INVALID` |
| E14 | `1990` | 0 | fr-FR | `FORMAT_LOCALE_UNSUPPORTED` |

#### Scenario: Every vector passes
- **WHEN** the P01 test runs the 24 value cases and the 14 error cases
- **THEN** every output SHALL equal `expected` and every error case SHALL throw its `code`

#### Scenario: Ids are unique and counts are pinned
- **WHEN** the vector file is read
- **THEN** `cases` SHALL hold 24 members, `errorCases` 14, and all 38 ids SHALL be distinct

#### Scenario: Consumer parity
- **WHEN** the parity test of a consumer imports its own re-export and the barrel export
- **THEN** `Object.is` of the two SHALL be true and the 38 vectors SHALL pass through the re-export (on the base no consumer keeps a re-export: `format.test.ts` asserts `Object.is` of the barrel and module exports, `apps/terminal/src/app/features/till/till-format-parity.spec.ts` runs the vectors through the barrel, and `checkout/format-parity.spec.ts` imports the module path, which the terminal test runner loads as a second copy, so `Object.is` is not asserted across the two paths there)

#### Scenario: Exported from the barrel
- **WHEN** a test imports `formatDecimal` and `FormatDecimalError` from `@cc-suit/pos-core`
- **THEN** both SHALL resolve, and `packages/pos-core/src/index.ts` SHALL be unchanged by this change
