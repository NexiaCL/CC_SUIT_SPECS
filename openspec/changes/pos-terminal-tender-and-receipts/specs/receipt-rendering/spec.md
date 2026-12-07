# Capability: receipt-rendering

`packages/pos-core/src/receipt`. The receipt model and the ESC/POS byte stream. Design D4. Roadmap acceptance test of increment 2.6: receipt content. Fiscal and tax wording is whatever the plug-in returns in `representation`; this change prints no tax statement of its own.

## ADDED Requirements

### Requirement: Receipt content
`buildReceiptModel` SHALL include the store header, the sale sequence, the document's instance time (the sale time when no document exists), the operator name, the active lines with quantity, unit price and line total, discounts, the net, tax by category and total, every tender with its change, the fiscal block and the copy mark when it is a copy, and SHALL not include voided lines, costs, card data or the PIN.

#### Scenario: Two-line sale
- **WHEN** the model is built for the butter line (3 x 1,990, total 5,970) and the weighted line (1.500 kg x 2,490, total 3,735) with a cash tender of 10,000 and the test signer's response, locale es-CL
- **THEN** the model SHALL list 2 lines with `lineTotalText` `5.970` and `3.735`, `totals.total` `9.705`, net `8.156`, tax `1.549`, one tender with `tenderedText` `10.000` and `changeText` `295`, and the document block with the series `TEST`, the number and the `printLines` of the response

#### Scenario: Voided line absent
- **WHEN** a third line was voided
- **THEN** it SHALL not appear in the model

#### Scenario: Discount shown
- **WHEN** a line has a 10 percent manual discount (3 packs, gross 5,373)
- **THEN** the line SHALL show the discounted line total `5.373` and a discount text with the percent

#### Scenario: Instance time wins
- **WHEN** the document's `issuedAt` differs from the sale's `completedAt`
- **THEN** `meta.issuedAt` SHALL be the document's

#### Scenario: Nothing forbidden
- **WHEN** the model's serialised text is scanned for the operator's PIN, a verifier, the credential, a cost field and 13 to 19 digit runs
- **THEN** it SHALL find none

#### Scenario: English
- **WHEN** the locale is `en`
- **THEN** the amounts SHALL use `,` for thousands and the labels SHALL come from the English map

### Requirement: ESC/POS bytes
`renderReceipt(model, {columns, codePage: 'CP858'})` SHALL return a `Uint8Array` that starts with `1B 40` (initialise), then `1B 74 13` (code page 858), wraps every text line at `columns` (48 or 32), pads two-part lines (left text and right amount) to exactly `columns` characters, separates sections with `-` of `columns` characters, ends with the feed `1B 64 04` and the partial cut `1D 56 42 00`, and SHALL not contain the drawer pulse `1B 70`.

#### Scenario: Header bytes
- **WHEN** the two-line receipt is rendered with 48 columns
- **THEN** the first 5 bytes SHALL be `1B 40 1B 74 13` and the last 4 SHALL be `1D 56 42 00`

#### Scenario: Line width
- **WHEN** the text lines of the 48-column and 32-column renders are split on `0A`
- **THEN** every line SHALL have at most `columns` characters and every two-part line SHALL have exactly `columns`

#### Scenario: Long description
- **WHEN** a description has 70 characters
- **THEN** it SHALL be wrapped on a word boundary where possible into lines of at most `columns` characters and the amount line SHALL follow

#### Scenario: No drawer pulse
- **WHEN** the bytes are scanned for `1B 70`
- **THEN** none SHALL be found

#### Scenario: Golden bytes
- **WHEN** the two-line receipt is rendered at 48 and at 32 columns in es-CL
- **THEN** the bytes SHALL equal the files in `src/receipt/__golden__/`

### Requirement: Code page 858
`encodeCp858(text)` SHALL map characters through the CP850 table with the euro sign at `0xD5`, SHALL map ASCII unchanged, SHALL replace an unmapped character by `?` and report it as a warning.

#### Scenario: Spanish characters
- **WHEN** `ñ Ñ á é í ó ú ¿ ¡ Á Í Ó Ú €` are encoded
- **THEN** the bytes SHALL be `A4 A5 A0 82 A1 A2 A3 A8 AD B5 D6 E0 E9 D5` (each separated by `20` in the test input)

#### Scenario: Unmapped
- **WHEN** the text contains `✓` and a Japanese character
- **THEN** each SHALL become `3F` and the warnings SHALL list 2

#### Scenario: Round trip
- **WHEN** every byte of the table from `80` to `FF` is decoded with the test's own copy of the mapping and re-encoded
- **THEN** the result SHALL equal the input

### Requirement: Barcode and stamp
The renderer SHALL print `qr` and `pdf417` barcodes with `encoding` `utf8` through the native 2D commands (`GS ( k` with `cn` 49 for QR and 48 for PDF417), SHALL print `text` data as wrapped text, and SHALL print the line `receipt.barcode.imageNotPrinted` with the warning `BARCODE_IMAGE_UNSUPPORTED` for `base64_png`.

#### Scenario: QR
- **WHEN** the barcode is `{format: 'qr', encoding: 'utf8', data: 'ZZ-NON-FISCAL-TEST:abc'}`
- **THEN** the bytes SHALL contain the store command `1D 28 6B <pL> <pH> 31 50 30` followed by the data and the print command `1D 28 6B 03 00 31 51 30`

#### Scenario: PDF417
- **WHEN** the format is `pdf417` with `utf8` data
- **THEN** the bytes SHALL contain the store command with `30 50 30` and the print command `1D 28 6B 03 00 30 51 30`

#### Scenario: Text barcode of the test signer
- **WHEN** the test signer's `{format: 'text', encoding: 'utf8'}` is rendered
- **THEN** the data SHALL print as text lines

#### Scenario: Image form
- **WHEN** the barcode is `{format: 'pdf417', encoding: 'base64_png', data: ...}`
- **THEN** the line SHALL print, the warning SHALL be present and no binary image bytes SHALL be emitted

#### Scenario: Verification text
- **WHEN** `verificationText` is present
- **THEN** it SHALL print after the barcode

### Requirement: Non-fiscal and copy marks
A banner `receipt.nonFiscal` SHALL print at the top and at the bottom when the document is non-fiscal or from a test instance; a copy SHALL print `receipt.copy` and `receipt.reprintedAt` after the header.

#### Scenario: Test signer receipt
- **WHEN** the response has `nonFiscal` true
- **THEN** the banner SHALL appear twice, bold and centered, in addition to the signer's own first `printLines` entry

#### Scenario: Copy
- **WHEN** the model has `copy.isCopy`
- **THEN** the copy line and the reprint time SHALL print and the original model SHALL not

#### Scenario: Fiscal grade document
- **WHEN** `nonFiscal` is false and the instance kind is `local`
- **THEN** no banner SHALL print

### Requirement: Rendering is pure
`render` SHALL be a pure function of the model and the options: the same input SHALL give the same bytes, and it SHALL import no printer, store or clock.

#### Scenario: Deterministic
- **WHEN** the same model is rendered twice
- **THEN** the bytes SHALL be equal

#### Scenario: Boundaries
- **WHEN** the import scan runs over `src/receipt`
- **THEN** it SHALL find no `node:*`, no `@angular`, no device port import other than types
