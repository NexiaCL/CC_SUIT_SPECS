## ADDED Requirements

### Requirement: Idle screen with the store logo
When no sale is in progress and no draft recovery is pending, the customer zone SHALL show the idle screen: the store logo from the `BRAND_LOGO` token and the welcome text `customer.idle.welcome`. The idle screen SHALL NOT be blank and SHALL NOT show errors, gate texts or operator data.

#### Scenario: Page opens with no sale
- **WHEN** the checkout page opens and there is no draft
- **THEN** the customer zone SHALL show the logo and the welcome text

#### Scenario: Gate closed
- **WHEN** the start gate is closed and the cart is empty
- **THEN** the customer zone SHALL show the idle screen

### Requirement: Fallback without a logo
When `BRAND_LOGO.url` is null, or the image fails to load, the idle screen SHALL show the welcome text alone, with no broken-image icon and no error text. The logo SHALL carry the `alt` text of the `customer.idle.logoAlt` catalogue key.

#### Scenario: No logo configured
- **WHEN** `BRAND_LOGO.url` is null
- **THEN** the idle screen SHALL show only the welcome text

#### Scenario: Image fails to load
- **WHEN** the logo image raises a load error
- **THEN** the idle screen SHALL switch to the welcome text alone and SHALL show no error text

### Requirement: Transitions at sale start and close
The first line of a sale SHALL replace the idle screen immediately. The closing result (total, means of payment, change) stays on the pay and receipt screens, which the shopper already sees; when the cashier returns to the checkout after a sale closes, the customer zone SHALL show the idle screen at once.

#### Scenario: First line
- **WHEN** the first line of a sale is saved
- **THEN** the customer zone SHALL show the cart with that line and no idle screen

#### Scenario: Back from a closed sale
- **WHEN** the checkout page opens after a sale was closed and no draft exists
- **THEN** the customer zone SHALL show the idle screen and no line of the closed sale

### Requirement: The idle screen does not lock the till
The idle screen SHALL NOT disable, hide or take focus from any control of the cashier zone. The scan field SHALL stay focused and accept scans while the idle screen is shown.

#### Scenario: Scan from idle
- **WHEN** the idle screen is shown and the cashier scans a code
- **THEN** the scan SHALL be handled as in the checkout and the idle screen SHALL give way to the cart

### Requirement: Idle texts in both languages
The welcome text and the logo alt text SHALL come from `customer.*` keys in `es-CL.json` and `en.json`.

#### Scenario: Language en
- **WHEN** the locale is `en`
- **THEN** the welcome text SHALL be the English catalogue text
