# Capability: simulated-documents-reporting

`packages/pos-core/src/reporting/{simulated,attention,sync-report,till-report}.ts`, `apps/terminal/src/app/features/{reports,supervisor}`, i18n keys `reports`, `supervisor`; lane L15. Design D11, D12. Read only: nothing here writes a sale, a till, a journal entry or a queue entry.

## ADDED Requirements

### Requirement: Derived simulation state
A simulated document SHALL be `SIMULATED_DISCARDED` when a `FISCAL_SIMULATION_CLOSED` event with `throughSequence` at or above its sale sequence exists, and `SIMULATED_PENDING_SUBMISSION` otherwise. The fiscal journal state of its entry SHALL stay `ANSWERED`.

#### Scenario: Before and after a close
- **WHEN** simulated documents of sequences 5 and 41 exist and one close event has `throughSequence` 40
- **THEN** sequence 5 SHALL be `SIMULATED_DISCARDED`, sequence 41 `SIMULATED_PENDING_SUBMISSION`, and both journal entries SHALL be `ANSWERED`

### Requirement: Counts of simulated documents
`simulatedDocuments(events)` SHALL count, over the events of the report window, the `SIGN_ANSWERED` events whose instance is the simulator, by kind (from the `SIGN_REQUESTED` event of the same signing key, `UNKNOWN` when none is in the window) and by state, with the first and last answer time. Answers of other instances SHALL not be counted.

#### Scenario: Mixed events
- **WHEN** the window holds 7 simulated receipts, 2 simulated invoices, 1 simulated credit note, 1 simulated answer whose request is outside the window and 3 answers of the test signer
- **THEN** the result SHALL be total 11, receipt 7, invoice 2, credit_note 1, UNKNOWN 1, and the test signer answers SHALL not be counted

### Requirement: Sync report section
The sync report SHALL include a section `simulated` with the current fiscal mode and the counts; a failure to read it SHALL be the section's own error while the other sections render. The page `/reports/sync` SHALL show the section with the id `simulated` and the label `Documentos simulados (sin valor tributario)`.

#### Scenario: Section shown
- **WHEN** a supervisor opens `/reports/sync` in `SIMULATED` with 10 pending simulated documents
- **THEN** the section SHALL show the mode `SIMULADO`, total 10, the count per kind and pending 10, discarded 0

#### Scenario: Section error
- **WHEN** the event read of the section fails
- **THEN** the section SHALL show its error with a retry and the queue section SHALL still render

### Requirement: Till detail count
The till detail SHALL show the number of completed records of the till whose document is simulated, next to the sales count, without changing the frozen `closeBody` figures.

#### Scenario: Till with simulated sales
- **WHEN** a closed till holds 20 completed sales and 2 returns, all simulated
- **THEN** the detail SHALL show 22 simulated documents and the close figures SHALL equal the `closeBody` values

### Requirement: Attention items and signing input
In mode `SIMULATED` the attention list SHALL show the item `FISCAL_SIMULATED` with severity `HIGH` and the count of pending simulated documents, even when the count is 0; when `refused` is set it SHALL show `FISCAL_SIMULATION_REFUSED` with severity `HIGH`. Enter on either item SHALL open `/reports/sync#simulated`. In `SIMULATED` the supervisor providers SHALL supply `REPORT_SIGNING` with `{ level: 'N0', instanceKind: 'SIMULATED', updateRequired: false, registrations: [] }`, so the list shows the signing level `N0` and the instance `SIMULATED`; in `MFL` they SHALL supply no `REPORT_SIGNING`.

#### Scenario: Item at count zero
- **WHEN** the attention list opens in `SIMULATED` before any sale
- **THEN** it SHALL list `FISCAL_SIMULATED` with count 0 at severity `HIGH`, and the signing line SHALL read `N0` and `SIMULATED`

#### Scenario: MFL mode
- **WHEN** the attention list opens in `MFL` with no refusal
- **THEN** neither `FISCAL_SIMULATED` nor `FISCAL_SIMULATION_REFUSED` SHALL be listed

#### Scenario: Keyboard
- **WHEN** the item `FISCAL_SIMULATED` has focus and Enter is pressed
- **THEN** the route SHALL become `/reports/sync` with the fragment `simulated`
