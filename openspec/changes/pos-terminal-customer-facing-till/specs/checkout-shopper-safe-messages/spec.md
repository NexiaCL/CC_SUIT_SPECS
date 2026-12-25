## ADDED Requirements

### Requirement: The customer view is an allow-list
The customer zone SHALL render only a `CustomerView` built by `toCustomerView`, which copies these fields and no others: for each line its description, quantity text, unit label, unit price, line total and voided flag; for each discount its name and amount; the item count and the total. A field of the sale that is not copied SHALL NOT be reachable from the customer zone.

#### Scenario: New field in the sale
- **WHEN** a field is added to the sale body and `toCustomerView` is not changed
- **THEN** the customer zone SHALL NOT display it, and a test that compares the keys of the view with the allowed list SHALL pass

#### Scenario: Extra key in the view
- **WHEN** `toCustomerView` returns a key that is not in the allowed list
- **THEN** the allow-list test SHALL fail

### Requirement: Cashier-only information never reaches the shopper
The customer zone and the idle screen SHALL NOT show or depend on the operator name, PIN or session, permissions, approvals, costs, margins, reason codes, the till, the replica status, the connection or offline state, or data of any other sale. They SHALL NOT inject the services that hold that information.

#### Scenario: Selling offline
- **WHEN** the terminal has no connection and a sale is in progress
- **THEN** the customer zone SHALL look the same as when online, and the offline indicator SHALL appear only in the cashier zone status slot

#### Scenario: Stale replica with lines in the cart
- **WHEN** the replica reaches the warning level while the cart has lines
- **THEN** the customer zone SHALL show no warning, and the cashier zone SHALL show the age as before

#### Scenario: Shell status bar and menu on the till screens
- **WHEN** the shopper-visible screens `/checkout` and `/checkout/pay` are rendered with the status bar and the menu registered
- **THEN** the status bar and menu text SHALL appear only inside the cashier zone of `/checkout` and nowhere on `/checkout/pay`, and the customer zone and everything outside the cashier zone SHALL contain none of it

#### Scenario: Dialogs and approvals stay in the cashier zone
- **WHEN** any dialog of the checkout feature or the supervisor approval dialog opens over the till screen
- **THEN** it SHALL cover the cashier zone only and the customer zone SHALL stay readable

#### Scenario: Dependency check
- **WHEN** the source of the customer zone and idle components is scanned for the operator, replica, till and status services
- **THEN** none SHALL be found

### Requirement: Item problems show a neutral text to the shopper
When a scan produces no line (unknown code, not sold here, retired, no price, no tax category, scale failure), the customer zone SHALL show one neutral text from the `customer.*` catalogue and SHALL NOT show the code scanned, the reason or the failure. The cashier zone SHALL keep showing the detailed message and its action.

#### Scenario: Unknown code
- **WHEN** the cashier scans a code that is not found
- **THEN** the cashier zone SHALL show "code not found" with the code, and the customer zone SHALL show the neutral text "One moment, we are checking this item"

#### Scenario: Product without a tax category
- **WHEN** the scan resolves to a product that has no tax assignment
- **THEN** the customer zone SHALL show the same neutral text and SHALL NOT show `NO_TAX_CATEGORY` or any tax wording

#### Scenario: Neutral text clears
- **WHEN** the next line is added or the cashier clears the problem
- **THEN** the neutral text SHALL disappear from the customer zone

### Requirement: Gate reasons stay with the cashier
When the start gate is closed and the cart is empty, the customer zone SHALL show the idle screen and SHALL NOT show the gate banner, its reason or its action text. The banner SHALL stay in the cashier zone with `role="alert"`.

#### Scenario: Replica too old
- **WHEN** the gate reason is `REPLICA_TOO_OLD` with an empty cart
- **THEN** the cashier zone SHALL show the banner and the customer zone SHALL show the idle screen

#### Scenario: No till
- **WHEN** the gate reason is `NO_TILL`
- **THEN** the cashier banner SHALL link to the till and the customer zone SHALL show the idle screen

### Requirement: Every code has a mapping and no neutral text leaks internals
`customerMessage` SHALL give, for every `checkout.scan.*`, `checkout.error.*` and `checkout.saleError.*` message key of the checkout catalogue (the label key `checkout.scan.label` excepted), either a `customer.*` catalogue key or `null` (a notice that is not about an item and is shown to the cashier only), and SHALL return the generic neutral key for an unknown message key. Gate reasons SHALL NOT be mapped and SHALL NOT reach the customer zone. No neutral text SHALL contain a reason code, a permission name, or the words "offline" or "replica" in either language.

#### Scenario: Exhaustive mapping
- **WHEN** the test enumerates every `checkout.scan.*`, `checkout.error.*` and `checkout.saleError.*` key of the catalogue
- **THEN** every key SHALL be in the map, as a `customer.*` key present in both catalogues or as `null`

#### Scenario: Unknown key
- **WHEN** `customerMessage` receives a message key that is not in the map
- **THEN** it SHALL return the generic neutral key

#### Scenario: Leak scan
- **WHEN** the test scans every neutral text of both languages
- **THEN** none SHALL contain a code, a permission name, "offline" or "replica"

### Requirement: Nothing of a previous sale stays on screen
The customer zone SHALL be rebuilt from the current sale only. When the checkout page opens after a sale closed, it SHALL show the idle screen. The draft recovery dialog and the lines of a recovered draft SHALL be shown only in the cashier zone until the cashier resumes the draft.

#### Scenario: Next shopper
- **WHEN** the checkout page opens after a sale closed and no draft exists
- **THEN** the customer zone SHALL show the idle screen and no line of the closed sale

#### Scenario: Draft recovery at start
- **WHEN** the page opens with a draft that has lines and the recovery dialog is shown
- **THEN** the customer zone SHALL show the idle screen until the cashier resumes that draft
