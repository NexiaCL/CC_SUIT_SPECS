## ADDED Requirements

### Requirement: Scale patterns are listed by priority
The Barcodes section SHALL list the scale patterns from `GET /v1/barcode-scale-patterns` ordered as the API returns them (by priority), with name, store scope, symbology, total length, prefix, value kind, priority and status, and SHALL filter by Active, Retired and All.

#### Scenario: Default list
- **WHEN** the user opens the Scale patterns tab
- **THEN** the active patterns are listed by priority

#### Scenario: Empty list
- **WHEN** the tenant has no pattern
- **THEN** the tab explains what a scale pattern is and offers to create one

### Requirement: A scale pattern is created and edited with its positions checked in the form
The console SHALL create a pattern with `POST /v1/barcode-scale-patterns` and change its mutable fields with `PUT /v1/barcode-scale-patterns/{id}` (the API takes no `If-Match`: the last write wins). The form SHALL check, before sending, that the item code and the value fit inside the total length and do not overlap each other, and SHALL send the tolerance as a decimal string.

#### Scenario: Positions outside the length
- **WHEN** the item code starts at 7 and is 6 long on a pattern of 13 digits
- **THEN** the form blocks the send and names the field that does not fit

#### Scenario: Successful creation with overlap warnings
- **WHEN** the API answers 201 with overlap warnings
- **THEN** the pattern is added and the warnings are listed with their code and a link to the overlaps view

#### Scenario: Edit
- **WHEN** the user changes the priority of a pattern
- **THEN** the console sends the full set of mutable fields and the list reflects the new order

#### Scenario: A rule violation
- **WHEN** the API answers 422 for a pattern that breaks a rule of the master
- **THEN** the dialog shows the message of the rule on the field it names and nothing is added or changed

### Requirement: A scale pattern is retired and its overlaps are inspected
The console SHALL retire a pattern with `POST /v1/barcode-scale-patterns/{id}/retire` after asking for a reason, and SHALL show `GET /v1/barcode-scale-patterns/{id}/overlaps`: the active exact codes that start with the prefix of the pattern.

#### Scenario: Overlaps
- **WHEN** the user opens the overlaps of a pattern
- **THEN** the codes that start with its prefix are listed with a link to the presentation that owns each

#### Scenario: Retire
- **WHEN** the user retires a pattern with a reason
- **THEN** it is shown as retired
