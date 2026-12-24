## ADDED Requirements

### Requirement: The barcode settings are read and changed
The Settings tab SHALL show the values from `GET /v1/barcode-settings` (check digit policy STRICT, WARN or OFF; reuse cooling days; retired sale policy BLOCK or ASK_SUPERVISOR) and SHALL change them with `PUT /v1/barcode-settings`, sending only the fields that changed.

#### Scenario: Defaults
- **WHEN** the tenant has never saved settings
- **THEN** the tab shows the defaults the API returns

#### Scenario: Change one field
- **WHEN** the user changes only the check digit policy and saves
- **THEN** the request carries only that field and the tab shows the saved values

#### Scenario: Invalid number of days
- **WHEN** the user enters a negative or non-integer number of cooling days
- **THEN** the form blocks the send

### Requirement: A scan can be tested without side effects
The Test a scan tab SHALL send `POST /v1/barcode-resolution/test` with the code, and optionally the store, the symbology, the scanner prefix and suffix and the intent (SALE or RETURN), and SHALL show the status, the presentation, the quantity, the base quantity, the line amount, the flags and the events of the answer. It SHALL make clear that nothing is written and nothing is published.

#### Scenario: A resolved code
- **WHEN** the user tests a code that resolves
- **THEN** the status RESOLVED is shown with the presentation and a link to it, and the quantities as the API returned them (strings)

#### Scenario: A scale code
- **WHEN** the user tests a weighed-item code
- **THEN** the quantity, the base quantity and the line amount are shown, with the events that explain them

#### Scenario: An unknown or retired code
- **WHEN** the status is UNKNOWN_CODE or RETIRED_CODE
- **THEN** the tab explains each status in the language of the console

#### Scenario: A reader may test
- **WHEN** the user has only read permission
- **THEN** the test is available, since it needs `barcode.read`
