## ADDED Requirements

### Requirement: The entries in force are shown by presentation and instant
The page of a price list SHALL show `GET /v1/price-lists/{id}/entries` for an instant (now by default, changeable) and an optional presentation, with the presentation, minimum quantity tier, unit price, currency, tax mode, validity, version number and reason. Amounts SHALL be shown as the API returned them.

#### Scenario: Entries now
- **WHEN** the user opens a list
- **THEN** the versions in force at this moment are shown

#### Scenario: Another instant
- **WHEN** the user picks a past or future instant
- **THEN** the console asks again with `as_of` and shows what was or will be in force

#### Scenario: Filter by presentation
- **WHEN** the user picks a presentation with the picker
- **THEN** only its entries are shown

### Requirement: A price is added as a new version
The console SHALL add a price with `POST /v1/price-lists/{id}/entries` from the presentation, the minimum quantity (default 1), the unit price, the validity, the active flag and an optional reason, with every number as a string. The form SHALL say that an entry is never edited and that adding a price for the same presentation and tier creates a new version.

#### Scenario: First price
- **WHEN** the user adds a price for a presentation with no entry
- **THEN** the entry appears with version 1

#### Scenario: New version
- **WHEN** the user adds a price for a presentation and tier that already have one
- **THEN** the entry shows the next version number and the previous one stays in the history

#### Scenario: Invalid amount
- **WHEN** the unit price is negative, empty or has more decimals than allowed
- **THEN** the form blocks the send and names the field

#### Scenario: A retired list
- **WHEN** the list is retired
- **THEN** no add control is shown

### Requirement: The history of an entry is readable
The console SHALL show `GET /v1/price-entries/{entryKey}/versions` for an entry: every version with its price, validity, author and time, newest first.

#### Scenario: History
- **WHEN** the user opens the history of an entry with three versions
- **THEN** the three versions are listed with the author and the time of each
