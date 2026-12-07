# Capability: terminal-management-ui

Terminals per store with the show-once PIN, over the routes of `pos-tenant-admin-terminal-registry`.

## ADDED Requirements

### Requirement: Terminal list per store
The store page SHALL list the terminals of the store ordered by code with status and PIN validity.

#### Scenario: Six terminals
- **WHEN** store `S01` has terminals `T-01` to `T-06`, four `enrolled`, one `pending_enrolment` with a valid PIN and one `retired`
- **THEN** the section SHALL list six rows with code, name, a status word, for the pending one "PIN valid until <local time>", and `GET /v1/stores/{id}/terminals` SHALL have been called once

#### Scenario: Never shows a PIN
- **WHEN** the list or detail is rendered
- **THEN** no PIN, hash, public key or credential SHALL be shown, and the row SHALL show only `has_valid_pin` and `pin_expires_at`

#### Scenario: Status filter and paging
- **WHEN** the user filters by `retired` or loads the next page with `cursor`
- **THEN** the request SHALL carry `status=retired` or `cursor=<next_cursor>`, and Load more SHALL be disabled while loading

#### Scenario: Empty store
- **WHEN** the store has no terminal
- **THEN** the section SHALL explain it and offer Create terminal to an administrator

#### Scenario: Error with retry
- **WHEN** the list fails
- **THEN** a visible error with Retry SHALL replace the list

### Requirement: Create a terminal and show the PIN once
An administrator SHALL create a terminal in an active store and SHALL be shown its 10-digit PIN once.

#### Scenario: Create
- **WHEN** the administrator enters code `T-07` and name `Lane 7` in store `S01` and submits
- **THEN** the app SHALL send `POST /v1/stores/{id}/terminals` with `{ "code": "T-07", "name": "Lane 7" }`, then open a dialog with the PIN as 10 digits grouped for reading, the expiry time and the text that it cannot be shown again

#### Scenario: Copy
- **WHEN** the administrator presses Copy
- **THEN** the 10 digits without separators SHALL be written to the clipboard, a visible confirmation SHALL appear, and when the clipboard is denied a visible message SHALL say so and the PIN SHALL remain selectable text

#### Scenario: Explicit close
- **WHEN** the user clicks outside the dialog or presses Escape
- **THEN** the dialog SHALL stay open, and it SHALL close only with the button "I have noted the PIN"

#### Scenario: PIN is gone after close
- **WHEN** the dialog closes
- **THEN** the PIN SHALL be cleared from memory (no component or service field holds it), the terminal SHALL appear in the list as `pending_enrolment`, and reopening the row SHALL not show a PIN

#### Scenario: PIN never stored or logged
- **WHEN** the create flow runs under test with spies on `console`, `localStorage`, `sessionStorage` and the router
- **THEN** none SHALL receive the PIN, and the URL SHALL never contain it

#### Scenario: No automatic retry
- **WHEN** the create request fails with status 0 (network)
- **THEN** the app SHALL NOT resend it, and SHALL show "result unknown: reload the list before trying again" with a Reload button

#### Scenario: Double click
- **WHEN** the user double clicks Create terminal
- **THEN** exactly one request SHALL be sent

#### Scenario: Terminal limit
- **WHEN** the API answers 409 `TERMINAL_LIMIT_REACHED` with the message "The terminal limit of the plan (3) is reached"
- **THEN** the form SHALL show the localised sentence with the number 3 and keep its values

#### Scenario: Code conflict and closed store
- **WHEN** the API answers 409 `TERMINAL_CODE_CONFLICT` or `STORE_CLOSED`
- **THEN** the form SHALL show the matching localised error, and for a closed store the Create terminal button SHALL be disabled with the reason

### Requirement: Reissue a PIN
An administrator SHALL issue a new PIN for a terminal, after a confirmation, and see it once.

#### Scenario: Reissue for an enrolled terminal
- **WHEN** the administrator confirms the reissue for enrolled terminal `T-03`
- **THEN** the confirm dialog SHALL have said that the terminal returns to pending enrolment and its credential is revoked, the app SHALL send `POST /v1/terminals/{id}/pin/reissue` with `{}`, and the show-once dialog SHALL open with the new PIN

#### Scenario: Reissue for a pending terminal
- **WHEN** the terminal is `pending_enrolment`
- **THEN** the confirm text SHALL say that the old PIN stops working, and the same show-once dialog SHALL open

#### Scenario: Retired terminal
- **WHEN** the API answers 409 `TERMINAL_RETIRED`
- **THEN** the page SHALL show the localised message and refresh the row, and Reissue SHALL not be offered for retired terminals

### Requirement: Rename a terminal
An administrator SHALL change the code or name of a terminal that is not retired.

#### Scenario: Rename
- **WHEN** terminal `T-02` at version 3 is renamed `Lane 2 front`
- **THEN** the app SHALL send `PATCH /v1/terminals/{id}` with `{ "name": "Lane 2 front", "expected_version": 3 }` and show version 4

#### Scenario: Stale version
- **WHEN** the API answers 409 `VERSION_CONFLICT`
- **THEN** the dialog SHALL offer Reload and keep the text

#### Scenario: Never moves
- **WHEN** the rename form is shown
- **THEN** it SHALL offer no way to change the store of a terminal

### Requirement: Retire a terminal
An administrator SHALL retire a terminal after a confirmation that names the terminal and states the effect.

#### Scenario: Retire
- **WHEN** the administrator confirms retiring `T-05`
- **THEN** the dialog SHALL have said that the PIN stops working, an enrolled terminal's credential is revoked and the code stays reserved, the app SHALL send `POST /v1/terminals/{id}/retire` with `{ "expected_version": <seen> }`, and the row SHALL show `retired` with the retired time

#### Scenario: Confirm disabled while running
- **WHEN** the retire request is in flight
- **THEN** the confirm button SHALL be disabled and busy

#### Scenario: Already retired
- **WHEN** the API answers 409 `TERMINAL_RETIRED`
- **THEN** the localised message SHALL appear and the row SHALL refresh

### Requirement: Read-only users
Users without the role `tenant_admin` SHALL see terminals but no write control.

#### Scenario: Read-only
- **WHEN** the token has no `tenant_admin` role
- **THEN** Create terminal, Rename, Reissue and Retire SHALL be hidden
