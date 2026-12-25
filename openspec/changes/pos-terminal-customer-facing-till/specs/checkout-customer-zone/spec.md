## ADDED Requirements

### Requirement: The customer zone shows the last scanned line
The checkout page SHALL render a customer zone that shows the most recent active line with its description, quantity with the sold unit, unit price and line total, in the sizes of the legibility floor. For a weighted line the quantity SHALL show the weight with its unit and the unit price SHALL show the price per unit of weight.

#### Scenario: Plain scan
- **WHEN** the cashier scans a code that resolves to a fixed presentation and a line is added
- **THEN** the customer zone SHALL show that line's description, `1 x` its unit, the unit price and the line total

#### Scenario: Quantity prefix
- **WHEN** the cashier enters `3*code` and the line is added with quantity 3
- **THEN** the customer zone SHALL show quantity 3, the unit price and the line total of three units

#### Scenario: Weighted item
- **WHEN** a variable presentation is added with a stable weight of 1.500 kg
- **THEN** the customer zone SHALL show `1,500 kg`, the price per kg and the line total, formatted by `formatDecimal` for the active locale

### Requirement: The customer zone shows the running total and the item count
The customer zone SHALL show the tax-included total of the sale and the number of active items, and SHALL update both after each saved operation. Amounts SHALL be formatted with `formatDecimal` and SHALL NOT pass through a floating-point `Number`.

#### Scenario: Second line
- **WHEN** a second line is added
- **THEN** the total SHALL be the sum of both lines as the domain returns it and the item count SHALL be 2

#### Scenario: Line not saved
- **WHEN** a line write fails and the cashier banner `checkout.error.notSaved` is shown
- **THEN** the customer zone SHALL still show the previous lines and total, with no new line

### Requirement: Discounts and voided lines are visible
The customer zone SHALL show the manual discount of a line as its own row under that line, with the generic label "Discount" (and the percent when the discount is a percentage) and a negative amount, and SHALL keep a voided line in the list with a strike-through and the word "Voided", excluded from the total. The discount reason and its approval SHALL NOT be shown.

#### Scenario: Line discount
- **WHEN** a manual discount is applied to a line
- **THEN** the customer zone SHALL show a discount row with the label "Discount" and a negative amount, the total SHALL include it, and the reason code SHALL NOT appear

#### Scenario: Voided line
- **WHEN** the cashier voids a line
- **THEN** the line SHALL stay in the customer list, struck through and marked "Voided", and SHALL NOT count in the total or the item count

### Requirement: The newest line is in view and cued
The customer zone SHALL scroll so that the newest line is fully visible after each added line, and SHALL mark it with an outline and a text marker for assistive technology for a short time. The cue SHALL NOT depend on colour alone and SHALL NOT animate when the user prefers reduced motion.

#### Scenario: Long cart
- **WHEN** the cart holds more lines than fit the list and a new line is added
- **THEN** the list SHALL scroll so the new line is fully visible

#### Scenario: Reduced motion
- **WHEN** the system preference is reduced motion
- **THEN** the cue SHALL be a static outline with no animation

### Requirement: Legibility floor for reading at a distance
The customer zone SHALL use at least these sizes, which are placeholders to be confirmed at the first real run: total 4 rem, last-line description and its line total 2 rem, list rows 1.25 rem. Amounts SHALL use tabular figures. Text SHALL have a contrast ratio of at least 7:1 against its background in the light theme and, once the terminal has one (`pos-terminal-visual-redesign`), in the dark theme. Interactive targets of the page SHALL be at least 48 px.

#### Scenario: Contrast
- **WHEN** the customer zone is rendered in each theme the terminal has (the light theme today; the terminal has no dark theme yet)
- **THEN** every text colour of the zone SHALL meet 7:1 against its background, checked by a test over the palette tokens

#### Scenario: Sizes
- **WHEN** the component test maps the size classes of the total, the last-line texts and the list rows to rem
- **THEN** each SHALL meet the floor, and the computed sizes SHALL be measured on the real page in the end-to-end run

### Requirement: Payment screens show the total and the change legibly
The total, the remaining amount and the change on the pay screen (`checkout/pay`) SHALL be shown at the sizes of the legibility floor. The pay screen SHALL NOT show card data. Its other cashier-only content (the signing-service banner and its reason, document internals) is outside this change and is recorded as open question OQ-CF4.

#### Scenario: Cash payment
- **WHEN** the shopper pays cash and a change amount is due
- **THEN** the change SHALL be shown at the size of the total

#### Scenario: Card payment
- **WHEN** the payment is made on the external terminal
- **THEN** the screen SHALL show the amount and the result only, with no card number, brand or authorisation code

### Requirement: Dialogs stay in the cashier zone and are not announced twice
Modal dialogs (void confirmation, quantity editor, draft recovery, supervisor approval) SHALL be rendered and trap focus inside the cashier zone, so the customer zone stays visible. The customer zone SHALL have `aria-live="off"` and SHALL NOT repeat the announcements of the cashier zone.

#### Scenario: Void confirmation open
- **WHEN** the void confirmation dialog is open
- **THEN** the customer zone SHALL remain visible and unchanged

#### Scenario: Added line announced once
- **WHEN** a line is added
- **THEN** exactly one polite announcement SHALL be made, from the cashier zone live region

### Requirement: Responsive layout
At a width of 1024 px or more the customer zone and the cashier zone SHALL be side by side; under 1024 px the customer zone SHALL be above the cashier zone, keeping the last line and the total visible without scrolling.

#### Scenario: Small till screen
- **WHEN** the viewport is 1024 x 768
- **THEN** the last line, the total and the scan field SHALL all be visible without scrolling

### Requirement: Strings in both languages
Every text of the customer zone SHALL come from `customer.*` keys in `es-CL.json` and `en.json`, and a test SHALL fail when a key exists in one catalogue and not in the other or when a template renders a literal with letters.

#### Scenario: Missing key
- **WHEN** a `customer.*` key is present in `es-CL.json` and absent from `en.json`
- **THEN** `check:i18n` SHALL fail
