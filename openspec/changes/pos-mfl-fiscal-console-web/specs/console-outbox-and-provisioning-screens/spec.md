# Capability: console-outbox-and-provisioning-screens

`web/src/app/features/{outbox,in-doubt,provisioning}/`. Detail in `design.md` D3. AN-1, AN-2 and annulments carry the unconfirmed-legal-form notice (OQ-5, OQ-17). Production issuance is blocked by the server gate; the console only reports it.

## ADDED Requirements

### Requirement: Outbox summary, documents and settings
The outbox area SHALL show the eight status counts and the oldest unsent age, list documents with a status filter, show a document with its attempt history (last 50) and no document content, allow retry only where the server will accept it, and edit settings with `If-Match`.

#### Scenario: Summary
- **WHEN** the summary example is shown
- **THEN** the eight counts SHALL appear with their status labels (text and icon) and `oldestUnsentAgeSeconds` SHALL be formatted as `hh:mm`, or "none" when null

#### Scenario: Polling
- **WHEN** the page stays visible for 65 seconds with a fake clock
- **THEN** the summary SHALL be requested 3 times (at load, 30 and 60 seconds), none while the tab is hidden, and after 3 failures polling SHALL stop with a retry control

#### Scenario: Retry rules
- **WHEN** the document is `in_doubt` or `rejected`
- **THEN** the retry control SHALL be absent or disabled with a stated reason, and for `queued` and `retrying` it SHALL call `retryOutboxDocument` and show the 202 as "scheduled"

#### Scenario: No content
- **WHEN** a document detail is rendered
- **THEN** no signed bytes, receiver data or document body SHALL be present

#### Scenario: Settings ranges
- **WHEN** `holdWindowSeconds` 172,801 is typed
- **THEN** the form SHALL block submission with the range message, and fail-closed SHALL show its trade-off text ("sales may be blocked when the registry is unreachable")

### Requirement: In-doubt items and manual resolution
The in-doubt area SHALL list items, check status (message at the rate limit: 6 per minute per item), and resolve manually with decision, authority reference (required for `accepted`), a note of 10 to 200 characters and a confirmation stating that the administrator checked the authority outside the system.

#### Scenario: Check
- **WHEN** a check answers `still_unknown`
- **THEN** the item SHALL stay open with the time of the check, and `NO_TRACK_ID` SHALL disable the check with its reason

#### Scenario: Resolve
- **WHEN** the note has 9 characters, then 10
- **THEN** submit SHALL be disabled, then enabled, and after success the item SHALL show the resolution with actor and time

#### Scenario: Already resolved
- **WHEN** the server answers `IN_DOUBT_ALREADY_RESOLVED`
- **THEN** the page SHALL reload the item and show the existing resolution

### Requirement: Sale-key pairs
The pairs screens SHALL show both documents side by side with status, submitted and delivered flags (unknown as "unknown"), the options with their approval level, the proposal, a chooser of the kept document, and the AN-2 closing step. AN-1 SHALL require typing the confirmation word.

#### Scenario: AN-1 confirmation
- **WHEN** AN-1 is chosen
- **THEN** the confirm button SHALL enable only after the word (`RETIRAR` in `es-CL`, `WITHDRAW` in `en`) is typed and a note of 10 to 200 characters is given, and the notice about the unconfirmed legal form SHALL be visible

#### Scenario: Submitted extra
- **WHEN** the server answers `DOCUMENT_ALREADY_SUBMITTED` with `proposedOptionId` `AN-2`
- **THEN** the dialog SHALL close, show the reason and preselect AN-2 without submitting it

#### Scenario: Option not offered
- **WHEN** the server answers `OPTION_NOT_OFFERED`
- **THEN** the options SHALL be reloaded and the choice cleared

#### Scenario: Follow-up and closing
- **WHEN** a pair is `follow_up_pending`
- **THEN** a closing form SHALL appear with the chosen option and kept document fixed, a note field and a confirm action, and after success the pair SHALL show `resolved`

### Requirement: Provisioning codes, instances and signing environment
The provisioning area SHALL create codes (shown once), list codes without text, revoke codes, list and show instances with their deliveries, revoke an instance with reason and note, and show and switch the signing environment.

#### Scenario: Code once
- **WHEN** a code is created
- **THEN** a modal SHALL show it with a copy button and a warning that it cannot be shown again, closing SHALL remove it from the DOM, and the list SHALL show only state and expiry

#### Scenario: Store not bound
- **WHEN** the server answers `STORE_NOT_BOUND`
- **THEN** the message SHALL link to the legal-entities area for that store

#### Scenario: Revoke instance
- **WHEN** an instance is revoked for `suspected_compromise`
- **THEN** the dialog SHALL list the effects (credential revoked, deliveries cancelled, leases revoked, critical alert) before confirming, and a second revoke SHALL show the same state

#### Scenario: Environment gate
- **WHEN** switching to `production` answers `PRODUCTION_BLOCKED`
- **THEN** the page SHALL show that the production gate is closed and stay on `certification`

#### Scenario: Production confirmation
- **WHEN** the switch dialog opens
- **THEN** the confirm button SHALL enable only after the reason (10 to 200 characters), the legal-effect checkbox and the typed word (`PRODUCCIÓN` or `PRODUCTION`) are given, and prerequisites missing SHALL be listed from `details.missing`
