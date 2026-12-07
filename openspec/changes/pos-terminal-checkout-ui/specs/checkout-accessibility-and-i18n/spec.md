# Capability: checkout-accessibility-and-i18n

Keyboard map, announcements, formats, strings and UX states of the checkout. Design D3, D4, D9.

## ADDED Requirements

### Requirement: The keyboard map is data and is tested
`CHECKOUT_KEYMAP` SHALL list the keys of design D3, each key SHALL run its action only in the stated condition, and the page SHALL print the map on screen.

#### Scenario: Each key
- **WHEN** a test presses each key of the table in its condition and in a wrong condition
- **THEN** the action SHALL run in the first case and SHALL not run in the second

#### Scenario: Focus returns
- **WHEN** any dialog or the search overlay closes, or the router returns to `checkout`
- **THEN** `document.activeElement` SHALL be the scan field

#### Scenario: Reserved function keys
- **WHEN** the keymap is read
- **THEN** it SHALL not use `F1`, `F5`, `F11` or `F12`

#### Scenario: Buttons mirror keys
- **WHEN** the page renders
- **THEN** every command SHALL have a button with its key printed and a target of at least 44 by 44 CSS pixels

### Requirement: Announcements and semantics
The cart SHALL be `role="grid"` with `aria-rowcount`, the selected row `aria-selected="true"`; additions, voids and blocked scans SHALL be announced in a polite live region and errors in an assertive one; colour SHALL never be the only signal; dialogs SHALL trap and restore focus.

#### Scenario: Added line
- **WHEN** the butter line is added
- **THEN** the polite region SHALL read "Added Mantequilla 250 g, 3, total 5.970" in es-CL

#### Scenario: Error
- **WHEN** a quantity error occurs
- **THEN** the assertive region SHALL carry the error text

#### Scenario: Grid semantics
- **WHEN** the cart has 3 active lines and 1 voided line
- **THEN** `aria-rowcount` SHALL be 4 (3 lines and the header) and the voided line SHALL not be a row of the body

### Requirement: Decimal strings are formatted without floating point
The checkout SHALL format every amount and quantity with `formatDecimal(amount, minorDigits, locale)` imported from `@cc-suit/pos-core` (owned by P01, amendment A-14) and SHALL NOT keep a formatter of its own. The function groups the integer part by 3, uses the locale's separators, enforces `minorDigits` for money, refuses text that is not a decimal string, and never converts to `Number`; the grid shows a dash when it throws.

#### Scenario: Parity with the P01 vectors
- **WHEN** the parity test runs every case of `packages/pos-core/conformance/sale/format-vectors.json` against the function imported by the screens
- **THEN** every output SHALL equal the vector and every error case SHALL throw

#### Scenario: Examples
- **WHEN** `5970` is formatted for es-CL and en with 0 minor digits, and `1234567.5` with 2 digits for en and es-CL
- **THEN** the results SHALL be `5.970`, `5,970`, `1,234,567.50` and `1.234.567,50`

#### Scenario: Quantity
- **WHEN** `0.750000` is formatted as a quantity with scale 3 in es-CL
- **THEN** the result SHALL be `0,750`

#### Scenario: Bad input
- **WHEN** the text is `1e3`, `12,5` or an empty string
- **THEN** the function SHALL throw and the grid SHALL show a dash

#### Scenario: Large and small
- **WHEN** `999999999999.99` and `0.01` are formatted with 2 digits for en
- **THEN** the results SHALL be `999,999,999,999.99` and `0.01`

#### Scenario: No Number conversion
- **WHEN** the static test scans `features/checkout/**` for a file that defines an amount formatter, and for `Number(`, `parseFloat`, `+text` or `toFixed` used on amounts
- **THEN** it SHALL find no formatter file and none of those calls

### Requirement: States of the screen
The page SHALL show a loading state while the store opens and prices load, a visible error with a retry button for load failures, disabled buttons while an operation runs, and a double press SHALL run once.

#### Scenario: Loading
- **WHEN** the store opens slowly (fake 500 ms)
- **THEN** the loading text SHALL show and the scan field SHALL be disabled until it ends

#### Scenario: Load failure
- **WHEN** the store rejects with `STORE_CLOSED`
- **THEN** an error with a retry button SHALL show and the retry SHALL reopen

#### Scenario: Buttons disabled while running
- **WHEN** an operation is running
- **THEN** the command buttons SHALL have `disabled` set

### Requirement: Strings
Every `checkout.*` key used by the feature SHALL exist in `es-CL.json` and `en.json`, `npm run check:i18n` SHALL exit 0, only the key `checkout` SHALL change in them, and no template SHALL render a literal text outside the catalogue.

#### Scenario: Check
- **WHEN** `check:i18n` and the lane check for L7 run
- **THEN** both SHALL pass

#### Scenario: Literal text
- **WHEN** the static test scans the templates of the feature for text nodes with letters outside `{{ }}` and `| translate` usage
- **THEN** it SHALL find none, except key labels printed from `CHECKOUT_KEYMAP`
