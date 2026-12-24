## ADDED Requirements

### Requirement: Overrides in force are listed
The Overrides tab SHALL list `GET /v1/price-overrides` for an instant, with filters by presentation and scope type, showing presentation, scope, type, value, minimum quantity, validity, priority, reason and version.

#### Scenario: Overrides now
- **WHEN** the user opens the tab
- **THEN** the overrides in force at this moment are shown

### Requirement: An override is time-boxed and has a reason
The console SHALL add an override with `POST /v1/price-overrides` from the scope, the presentation, the type (fixed price, percent off or amount off), the value as a string, the minimum quantity, the validity with a required end, the priority and a required reason, and SHALL refuse an empty end or reason before sending.

#### Scenario: A percent off
- **WHEN** the user adds 10 percent off for one week with a reason
- **THEN** the override is listed with its end date

#### Scenario: No end date
- **WHEN** the end is empty
- **THEN** the form blocks the send and says an override always ends

#### Scenario: Percent over 100
- **WHEN** the type is percent off and the value is over 100
- **THEN** the form blocks the send

### Requirement: The history of an override is readable
The console SHALL show `GET /v1/price-overrides/{overrideKey}/versions` newest first, and a change of an override SHALL be a new version added with the same key.

#### Scenario: History
- **WHEN** the user opens the history of an override
- **THEN** every version is listed with its value, validity, author and time
