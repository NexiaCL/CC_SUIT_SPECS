# Capability: till-screens

`apps/terminal/src/app/features/till`. Vitest through `ng test`. Design D7.

## ADDED Requirements

### Requirement: Open and status
The route `till` SHALL show the open form when no till is open (float field focused, Enter submits) and the status page when one is open (operator, open since, the movement list, the cash in and cash out buttons, the close button), and SHALL show a loading state while the store opens and an error with retry when it cannot be read.

#### Scenario: Open by keyboard
- **WHEN** a test types `50000` and presses Enter
- **THEN** the till SHALL open once and the status page SHALL show

#### Scenario: Float with grouping
- **WHEN** `50.000` is pasted in es-CL
- **THEN** the value SHALL be normalised to `"50000"`

#### Scenario: Status for a blind operator
- **WHEN** a cashier opens the status page
- **THEN** it SHALL show the movements but no expected cash and no total of cash movements

#### Scenario: Store error
- **WHEN** the store rejects with `STORE_CLOSED`
- **THEN** an error text and a retry button SHALL show

### Requirement: Cash movement dialog
The dialog SHALL take the direction, the amount and the reason code, SHALL show the limit refusal and the approval path, and SHALL announce the result.

#### Scenario: Cash out
- **WHEN** a cashier records an expense of 5,000
- **THEN** the list SHALL show a line `-5.000` with the reason and the live region SHALL announce it

#### Scenario: Over the limit
- **WHEN** the amount is above the limit and no approval is available
- **THEN** `till.error.approvalRequired` SHALL show and nothing SHALL be recorded

#### Scenario: Double Enter
- **WHEN** Enter is pressed twice
- **THEN** one movement SHALL be recorded

### Requirement: Close wizard
The wizard SHALL have three steps (count, result, summary), SHALL keep focus on the amount field, advance on Enter, go back on Escape, show the variance only after the count for a blind operator, ask for the reason and the approval when needed, and end on the summary of a closed till.

#### Scenario: Keyboard only
- **WHEN** a test types the counted amount, Enter, Enter on the result and Enter on the summary with no pointer events
- **THEN** the till SHALL be closed once

#### Scenario: Reason and approval
- **WHEN** the variance is above the limit
- **THEN** the second step SHALL show the reason list and a request for the supervisor approval, and the confirm button SHALL be disabled until both are present

#### Scenario: Blocked by a sale
- **WHEN** the close fails with `SALE_IN_PROGRESS`
- **THEN** the text SHALL name the sale (its time and total) and offer to go to the checkout

#### Scenario: Summary of a closed till
- **WHEN** the summary opens
- **THEN** it SHALL show every number of `closeBody`, the provisional state at the close and the derived state now

#### Scenario: Attention text and no action
- **WHEN** the derived state is `ATTENTION`
- **THEN** the summary SHALL say that the confirmation is waiting and that the supervisor should open a support case, SHALL state that the till stays provisional-closed, and SHALL show no resolve, release or retry button for the quarantined entry (v1: E4 and E5 give no way out of quarantine)

### Requirement: Accessibility and strings
Every `till.*` string SHALL exist in both catalogues, `check:i18n` SHALL pass, only the key `till` SHALL change, dialogs SHALL trap and restore focus, colour SHALL never be the only signal, and buttons SHALL be disabled while a request runs.

#### Scenario: Check
- **WHEN** `check:i18n` and the lane check for L8 run
- **THEN** both SHALL pass

#### Scenario: Focus
- **WHEN** a dialog closes
- **THEN** focus SHALL return to the control that opened it

### Requirement: The till context
`till.providers.ts` SHALL provide `TillContext` of P01 whose `activeTill()` follows the open till and becomes null after the close.

#### Scenario: Follows the till
- **WHEN** a till is opened and then closed
- **THEN** `activeTill()` SHALL return the till and then null, and a consumer using the default `NO_TILL_CONTEXT` SHALL see null before the provider exists

### Requirement: Amounts use the shared formatter
The till screens SHALL format every amount with `formatDecimal(amount, minorDigits, locale)` imported from `@cc-suit/pos-core` (owned by P01, S-1 amendment A-14) and this change SHALL contain no formatter of its own.

#### Scenario: Parity with the P01 vectors
- **WHEN** the parity test runs every case of `packages/pos-core/conformance/sale/format-vectors.json` against the function the till screens import
- **THEN** every output SHALL equal the vector and every error case SHALL throw

#### Scenario: No second formatter
- **WHEN** the static test scans `packages/pos-core/src/till/**` and `apps/terminal/src/app/features/till/**`
- **THEN** it SHALL find no file that defines an amount formatter and no `payments/format.ts`
