# Capability: simulated-documents-in-sale-flows

`packages/pos-core/src/payments/fiscal-mode.ts`, `packages/pos-core/src/returns`, `apps/terminal/src/app/features/{tender,returns}`, i18n keys `receipt`, `returns`; lane L8. Design D1, D4, D9.

## ADDED Requirements

### Requirement: Fiscal mode resolution
`resolveFiscalMode({ configured, developmentBuild })` SHALL return `{ mode, configured, refused }`: when `developmentBuild` is false the mode SHALL be `MFL`, with `refused` `SIMULATION_NOT_ALLOWED` when `configured` is `SIMULATED` and null otherwise; when `developmentBuild` is true the mode SHALL be `configured`, or `SIMULATED` when `configured` is null, with `refused` null. The terminal token `FISCAL_MODE` (`features/tender/tender.tokens.ts`) SHALL default to `resolveFiscalMode({ configured: null, developmentBuild: DEVELOPMENT_BUILD })`.

#### Scenario: Truth table
- **WHEN** the six combinations of `configured` (`null`, `SIMULATED`, `MFL`) and `developmentBuild` (`true`, `false`) are resolved
- **THEN** the modes SHALL be `SIMULATED`, `SIMULATED`, `MFL` for a development build and `MFL`, `MFL`, `MFL` otherwise, and `refused` SHALL be `SIMULATION_NOT_ALLOWED` only for `SIMULATED` on a non-development build

#### Scenario: Default token on a production build
- **WHEN** `FISCAL_MODE` is injected with `DEVELOPMENT_BUILD` false and no other provider
- **THEN** its mode SHALL be `MFL`

### Requirement: One switch binds the gateway and the document policy
`tender.providers.ts` SHALL provide `FiscalGateway` as the simulated gateway when `FISCAL_MODE.mode` is `SIMULATED` and as null otherwise, and `FISCAL_POLICY` as `{ requireFiscalGrade: false }` when the mode is `SIMULATED` and `{ requireFiscalGrade: true }` otherwise. The tender and returns service factories SHALL keep `orDefault(inject(FiscalGateway, { optional: true }), UNAVAILABLE_FISCAL_GATEWAY)` unchanged.

#### Scenario: Simulated mode completes a sale
- **WHEN** the app providers are created with mode `SIMULATED` and a cash sale of 1,190 is paid on the pay screen
- **THEN** the service readiness SHALL be ready, the outcome SHALL be `COMPLETED`, and the sale's `document` SHALL have `instanceKind` `test`, `nonFiscal` `true` and `typeCode` `SIM39`

#### Scenario: MFL mode without wiring stays blocked
- **WHEN** the app providers are created with mode `MFL` and no other `FiscalGateway` provider
- **THEN** the service SHALL report `{ ready: false, reason: 'NO_INSTANCE' }`, the sale SHALL be blocked, and `FISCAL_POLICY` SHALL be `{ requireFiscalGrade: true }`

#### Scenario: A simulated answer under MFL policy is refused
- **WHEN** a sale's journal entry holds a simulated answer and `requestDocument` runs with `requireFiscalGrade` true
- **THEN** the outcome SHALL be `NON_FISCAL_REFUSED` and the sale SHALL stay `AWAITING_DOCUMENT`

### Requirement: Invoices and credit notes through the same flows
In mode `SIMULATED` the P10 invoice path (receiver required) and the P11 return path (credit note with a `CorrectionReference`) SHALL complete through `requestDocument` with no change to `requestDocument`, `completeSale` or the P11 refund order, giving `SIM33` and `SIM61` documents whose totals `MATCH` the sale.

#### Scenario: Invoice
- **WHEN** an invoice with a receiver is requested for a 5,970 sale
- **THEN** the outcome SHALL be `COMPLETED` with `typeCode` `SIM33` and number equal to the sale sequence

#### Scenario: Credit note of a simulated sale
- **WHEN** 1 of 3 butter packs of a simulated receipt is returned and refunded in cash
- **THEN** the return SHALL complete with a `SIM61` document whose reference names the original `SIM39` series and number, and the refund movement SHALL be written as in P11

### Requirement: Returns never cross fiscal modes
`startReturn` SHALL take the current `FiscalMode` and SHALL refuse, before any tender, approval or write, an original whose document is simulated while the mode is `MFL`, or not simulated while the mode is `SIMULATED`, with `ORIGINAL_FISCAL_MODE_DIFFERS`. `returns.providers.ts` SHALL pass `FISCAL_MODE.mode`.

#### Scenario: Simulated original under MFL
- **WHEN** a return of a sale with a `SIM39` document is started in mode `MFL`
- **THEN** it SHALL be refused with `ORIGINAL_FISCAL_MODE_DIFFERS` and no sale record, tender or movement SHALL be written

#### Scenario: Real original under simulation
- **WHEN** a return of a sale whose document has `nonFiscal` false is started in mode `SIMULATED`
- **THEN** it SHALL be refused with `ORIGINAL_FISCAL_MODE_DIFFERS`

### Requirement: Every simulated document prints the marker
The `es-CL` catalogue value of `receipt.label.nonFiscal` SHALL be `SIMULADO - SIN VALOR TRIBUTARIO` and the `en` value `SIMULATED - NO TAX VALUE`. A simulated receipt, invoice or credit note rendered with the app labels SHALL print that text in bold and centred as its first and its last text line, followed in the fiscal block by the print lines, the text barcode and the verification text of D2. The existing sale and credit note goldens SHALL stay byte-identical; two new goldens (`simulated-receipt-48`, `simulated-credit-note-48`) SHALL be built with the `es-CL` labels. A reprint SHALL print the same marker with no gateway call.

#### Scenario: Simulated receipt bytes
- **WHEN** a simulated receipt is rendered at 48 columns with the `es-CL` labels
- **THEN** the bytes SHALL equal `simulated-receipt-48.bin`, and its text SHALL contain `SIMULADO - SIN VALOR TRIBUTARIO` at least 3 times (banner top, banner bottom, print line) and `SIMULADO|SIM39|` once

#### Scenario: Credit note bytes
- **WHEN** a simulated credit note is rendered at 48 columns
- **THEN** the bytes SHALL equal `simulated-credit-note-48.bin` and SHALL contain the marker at the top and the bottom

#### Scenario: Reprint
- **WHEN** a completed simulated receipt is reprinted
- **THEN** the gateway SHALL receive 0 calls and the reprint SHALL carry the marker and the copy label

### Requirement: The upload body of a simulated sale is accepted unchanged
The upload body of a completed simulated sale or return SHALL be built by the unchanged P01 builder with `document.nonFiscal` `true`, `document.instanceKind` `test`, a simulated `typeCode` and series, and SHALL be accepted by the ingest body validator (`createBodyValidator` of `@cc-suit/sync-store-pg`) and match every required path of `contracts/k5/sale-body-expectation.json`.

#### Scenario: Ingest accepts
- **WHEN** the upload item of a simulated sale and of a simulated return are passed to the ingest body validator
- **THEN** both SHALL be `{ ok: true }`, and the return body SHALL keep `kind` `RETURN`, positive `total` and negative tenders

### Requirement: Two hundred baskets without MFL
200 generated baskets (receipts, invoices and partial returns, seeded) SHALL complete through the real flows with the simulated gateway on the in-memory store and on the SQLite store: every outcome `COMPLETED`, every totals check `MATCH`, every number equal to its sale sequence, no two documents with the same kind, series and number, and 0 network calls.

#### Scenario: In-memory and SQLite
- **WHEN** the 200-basket run executes on each store
- **THEN** both runs SHALL meet every condition above and record their elapsed time in the report
