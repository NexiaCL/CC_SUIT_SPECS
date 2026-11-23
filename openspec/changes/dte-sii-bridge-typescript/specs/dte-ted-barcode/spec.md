# Capability: dte-ted-barcode

## ADDED Requirements

### Requirement: TED extraction from a signed document
The bridge SHALL expose `extractTed`, which takes a signed boleta or DTE and returns the TED block
as a string in ISO-8859-1, cleaned of formatting whitespace exactly as the superseded
`extractTEDBoleta` / `extractTEDDocumento` pair produced it.

#### Scenario: TED extracted from a boleta
- **WHEN** `extractTed` is invoked with a signed boleta
- **THEN** the bridge SHALL return the TED string that the printed document must carry

#### Scenario: Document without a TED
- **WHEN** `extractTed` is invoked with a document that carries no TED
- **THEN** the bridge SHALL fail with `VALIDATION_ERROR` and SHALL NOT return an empty barcode payload

### Requirement: PDF417 barcode generation
The bridge SHALL expose `generateTedBarcode`, which renders a TED string as a PDF417 barcode image
using the printing parameters the SII requires: module width of 0.008 inches, row height of three
module widths, quiet zone of 0.25 inches, error correction level 5, 14 columns, and a bitonal
raster at 300 dpi.

#### Scenario: Barcode generated
- **WHEN** `generateTedBarcode` is invoked with a valid TED
- **THEN** the bridge SHALL return a PNG image encoded with those parameters

#### Scenario: Parameters are not caller-configurable
- **WHEN** a caller supplies alternative barcode parameters
- **THEN** the bridge SHALL ignore them and apply the SII parameters, because a narrower module
  width than 0.0067 inches is not scannable by the SII

#### Scenario: Barcode round trip
- **WHEN** the generated image is decoded by a PDF417 reader
- **THEN** the decoded payload SHALL equal the TED string that was supplied

### Requirement: PDF rendering is out of scope
The bridge SHALL NOT render printable documents. It SHALL return the signed XML, the TED and the
PDF417 image, leaving layout and PDF or thermal-ticket rendering to the consuming frontend.

#### Scenario: Caller requests a PDF
- **WHEN** a caller asks the bridge for a rendered PDF
- **THEN** the bridge SHALL answer with `UNKNOWN_OPERATION`, since no PDF operation exists in v1

#### Scenario: Frontend has what it needs
- **WHEN** a document has been signed
- **THEN** the response SHALL carry every field the printed representation requires — emitter,
  branch, receiver, totals, line items, references, payments, resolution data, folio, document type
  label and the TED — so the frontend can render without calling back for data
