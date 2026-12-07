# Capability: report-screens-and-print

`apps/terminal/src/app/features/reports` and the till slip. Design D6, D9. Vitest through `ng test`.

## ADDED Requirements

### Requirement: Permissions
The report routes SHALL require `report.till` (tills, variance) or `report.sync` (sync), SHALL offer the approval path of P06 when the decision is `REQUIRES_APPROVAL`, and SHALL never put expected cash or variance in the data given to a viewer without `report.till`.

#### Scenario: Cashier
- **WHEN** a cashier opens `reports/tills`
- **THEN** the denied text and the approval offer SHALL show and the till rows SHALL not be requested

#### Scenario: Supervisor sees the numbers
- **WHEN** a supervisor opens a closed till's detail
- **THEN** expected cash, counted cash and variance SHALL show

#### Scenario: Approval is single use
- **WHEN** a supervisor approval unlocks the page for a cashier and the cashier leaves and returns
- **THEN** the page SHALL ask again

### Requirement: Till screens
`reports/tills` SHALL list the tills with state, variance, confirmation and integrity labels (text and icon), open a detail on Enter with every number of the row and the movement list, show a loading state and an error with retry, and `reports/variance` SHALL show the summary with the period keys `D`, `W` and `M`.

#### Scenario: List and detail
- **WHEN** 3 tills exist and Enter is pressed on the second
- **THEN** the detail SHALL show its float, movements by kind, expected, counted, variance, reason, approver and the state at close and now

#### Scenario: Integrity text
- **WHEN** a row's integrity does not match
- **THEN** `reports.integrity.mismatch` SHALL show with the two counts

#### Scenario: Period keys
- **WHEN** `W` is pressed on the variance page
- **THEN** the table SHALL recompute for the week and the live region SHALL announce it

#### Scenario: Empty
- **WHEN** no till exists in the window
- **THEN** `reports.tills.none` SHALL show

### Requirement: Sync screen
`reports/sync` SHALL show the sections of design D7 with counts, ages, the quarantined list (reason as origin and code text), the offline approvals, the state lines and the offline periods, with a refresh button and the per-section error.

#### Scenario: Sections
- **WHEN** the page loads with data in every section
- **THEN** each section SHALL render with its heading and counts

#### Scenario: Section error
- **WHEN** one section fails
- **THEN** only that section SHALL show the error and retry

### Requirement: Till slip
`renderTillSlip` SHALL return ESC/POS bytes starting with `1B 40 1B 74 13`, ending with `1D 56 42 00`, wrapped at 48 or 32 columns, with the fields of design D9; printing SHALL write the `TILL_SLIP_PRINTED` audit event first and refuse to print when that write fails; a blind operator's slip SHALL not contain the expected cash.

#### Scenario: Slip content
- **WHEN** the slip of the example close (float 50,000, expected 175,000, counted 173,500, variance -1,500, reason `CASH_SHORT`, approved) is rendered at 48 columns
- **THEN** the text SHALL hold the float, the movements by kind, the expected, counted and variance, the reason, the approver and no `PROVISIONAL` line when the close was not provisional

#### Scenario: Provisional
- **WHEN** the close was provisional
- **THEN** the slip SHALL carry a `PROVISIONAL` line

#### Scenario: Golden bytes
- **WHEN** the example slip is rendered at 48 and 32 columns
- **THEN** the bytes SHALL equal the golden files in `packages/pos-core/src/reporting/__golden__/`

#### Scenario: Audit first
- **WHEN** the audit write fails
- **THEN** printing SHALL be refused and the printer fake SHALL receive nothing

#### Scenario: Blind operator
- **WHEN** a cashier prints the slip of their own close
- **THEN** the slip SHALL show the variance and SHALL not show the expected cash

#### Scenario: Printer failure
- **WHEN** the printer fake fails with `PAPER_OUT`
- **THEN** the screen SHALL show the reason and a retry button and the till SHALL be unchanged

### Requirement: Strings and accessibility
Every `reports.*` and `supervisor.*` string SHALL exist in both catalogues, `check:i18n` SHALL pass, only those keys SHALL change, tables SHALL use `role="table"`, severity SHALL have an icon and text, dialogs SHALL trap and restore focus, and buttons SHALL be disabled while a request runs.

#### Scenario: Check
- **WHEN** `check:i18n` and the lane check for L15 run
- **THEN** both SHALL pass

#### Scenario: Severity not by colour only
- **WHEN** the attention list is rendered
- **THEN** each severity SHALL carry an icon and a text label

### Requirement: Amounts use the shared formatter
The report screens and the till slip SHALL format every amount with `formatDecimal(amount, minorDigits, locale)` imported from `@cc-suit/pos-core` (owned by P01, S-1 amendment A-14) and this change SHALL contain no amount formatter of its own.

#### Scenario: Slip amounts equal the vectors
- **WHEN** the slip and a report row render the amounts `5970` and `-5000` for es-CL with 0 minor digits
- **THEN** the text SHALL equal the output of `formatDecimal` for the same inputs (`5.970`, `-5.000`) and the static test SHALL find no formatter file in `reporting/**`, `features/reports/**` or `features/supervisor/**`
