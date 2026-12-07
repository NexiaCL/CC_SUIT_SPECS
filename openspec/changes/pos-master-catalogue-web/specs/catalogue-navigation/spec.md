# Capability: catalogue-navigation

Sections of the console, deferred sections and deep links.

## ADDED Requirements

### Requirement: Sections
The console SHALL offer Units, Categories, Products and Attributes, and SHALL mark Barcodes and Prices as coming later.

#### Scenario: Navigation entries
- **WHEN** a signed-in user sees the navigation
- **THEN** it SHALL list Units, Categories, Products, Attributes, and Barcodes and Prices with the text "coming later", and the current section SHALL carry `aria-current="page"`

#### Scenario: Deferred sections make no request
- **WHEN** the user focuses or activates Barcodes or Prices
- **THEN** the entries SHALL have `aria-disabled="true"`, no request SHALL be sent, and opening `/barcodes` or `/prices` directly SHALL show an explanatory page and make no API call

#### Scenario: No barcode or price client exists yet
- **WHEN** the sources under `web/src/app` are scanned for service files whose name contains `barcode` or `price`
- **THEN** none SHALL be found until the changes `pos-master-barcodes` and `pos-master-price-engine` are applied and extend this app

#### Scenario: Product placeholder
- **WHEN** a product detail page is shown
- **THEN** a panel "Barcodes and prices" SHALL say they arrive in a later version and offer no action

### Requirement: Deep links and titles
Every page SHALL be reachable by URL and SHALL have its own title.

#### Scenario: Deep link
- **WHEN** a signed-in user opens `/products/<id>`
- **THEN** the product detail SHALL load directly, and an unknown id SHALL show "not found" (404 `NOT_FOUND`) with a link to the list

#### Scenario: Title
- **WHEN** a route is activated
- **THEN** the document title SHALL be the localised page title followed by the product name of the console

### Requirement: Search and status filter in lists
Lists SHALL filter by status and by text.

#### Scenario: Status filter
- **WHEN** the user chooses Retired in a list
- **THEN** the request SHALL carry `status=RETIRED`, with Active as the default and All available

#### Scenario: Text search
- **WHEN** the user types `leche` in the product search
- **THEN** the request SHALL carry `q=leche` after a 300 ms pause, previous requests SHALL be cancelled, and the list SHALL show a loading state while waiting

#### Scenario: Paging
- **WHEN** the response has `pagination.nextCursor` `abc`
- **THEN** Load more SHALL be shown, disabled while loading, requesting `cursor=abc` and appending without duplicates
