## ADDED Requirements

### Requirement: Price lists are listed with their state
The Price lists tab SHALL list `GET /v1/price-lists` with code, name, country, currency, tax mode, default flag, validity, published or draft, and status, paged with the master cursor, and SHALL filter by status (Active by default), country and text.

#### Scenario: Default list
- **WHEN** the user opens the tab
- **THEN** the active lists are shown, each marked Published or Draft

#### Scenario: A tenant without lists
- **WHEN** there is no list
- **THEN** the tab explains what a list is and, for a user who can write, offers to create one

### Requirement: A price list is created with the defaults of its country
The console SHALL create a list with `POST /v1/price-lists` from code, name and country, with optional currency, tax mode, default flag and validity. When the user leaves currency and tax mode empty the master fills them from the country profile and the console SHALL show the values the API returned.

#### Scenario: Create with defaults
- **WHEN** the user creates a list with code, name and country only
- **THEN** the list appears with the currency and tax mode of the country profile

#### Scenario: Duplicate code
- **WHEN** the API answers 409 for the code
- **THEN** the form stays open and the code field shows that the code exists

#### Scenario: Invalid validity
- **WHEN** the end of the validity is before its start
- **THEN** the form blocks the send

### Requirement: A list is edited with the version the user saw
The console SHALL change name, country, currency, tax mode and validity with `PATCH /v1/price-lists/{id}` and `If-Match: <rowVersion>`. A stale version SHALL show that another change happened and offer Reload without losing what was typed.

#### Scenario: Successful edit
- **WHEN** the user changes the name
- **THEN** only the changed field is sent with the version and the list shows the new name

#### Scenario: Stale version
- **WHEN** the API answers 409 or 428
- **THEN** the dialog offers Reload and keeps the typed values

### Requirement: Publishing is explicit and warned
The console SHALL publish a draft list with `POST /v1/price-lists/{id}/publish` only after a confirmation that says what publishing does (its prices reach the terminals) and only to a user with `price.publish`. A published list SHALL show its publication time and SHALL not offer Publish again.

#### Scenario: Publish
- **WHEN** the user confirms
- **THEN** the list is shown as published with its time

#### Scenario: Rule refusal
- **WHEN** the API answers 422 because the list cannot be published
- **THEN** the message of the rule is shown in the dialog and the list stays a draft

#### Scenario: Without publish permission
- **WHEN** the token has no role that maps to `price.publish`
- **THEN** the Publish control is not shown

### Requirement: A list is retired with confirmation
The console SHALL retire a list with `POST /v1/price-lists/{id}/retire` and `If-Match` after a confirmation, and the list SHALL stay visible under Retired.

#### Scenario: Retire
- **WHEN** the user confirms
- **THEN** the list is shown as retired and leaves the Active filter
