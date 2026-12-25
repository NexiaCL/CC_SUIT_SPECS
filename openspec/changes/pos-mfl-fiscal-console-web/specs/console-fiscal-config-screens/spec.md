# Capability: console-fiscal-config-screens

`web/src/app/features/{legal-entities,certificates,caf,leases,ledger,alerts}/`. Detail in `design.md` D3. Legal validity statements stay UNCONFIRMED and are shown as such.

## ADDED Requirements

### Requirement: Every screen has loading, empty, error and content states
Each list and detail page SHALL show a loading indicator, an empty state with the next action, an error panel with retry, and content; write buttons SHALL be disabled while a request is pending.

#### Scenario: States
- **WHEN** a page is driven through delayed, empty, failing and successful fake answers
- **THEN** the four states SHALL appear in order and the document title and focus SHALL update

#### Scenario: Load more
- **WHEN** a list answers `nextCursor`
- **THEN** a "Load more" control SHALL append the next 50 and disappear when `nextCursor` is null

#### Scenario: Filters in the URL
- **WHEN** a filter is applied
- **THEN** the URL query SHALL hold it and a reload SHALL restore it, with no cursor in the URL

### Requirement: A non-production environment is always visible
Every area SHALL show a banner, above its content, when any legal entity of the tenant is not in `production` (the instance reports certification or a simulated environment), stating that documents signed there have no tax validity. The source is `listLegalEntities` for now; the certificate environment guard (M12) replaces it later behind the same signal.

#### Scenario: Banner shown
- **WHEN** an entity has environment `certification`
- **THEN** every area SHALL show the banner with the environment name in the active language

#### Scenario: Banner absent
- **WHEN** every entity is in `production`
- **THEN** no banner SHALL be shown

### Requirement: Legal entities and store binding
The legal-entities area SHALL list, create and edit entities (with `If-Match`), including the six issuer fields `giro`, `acteco`, `comuna`, `branchCode`, `resolutionNumber` and `resolutionDate` (S-1 amendment A-18), and show the store binding and its dated history. The country field SHALL offer the profiles the server accepts and show `COUNTRY_PROFILE_UNSUPPORTED` when refused.

#### Scenario: Create
- **WHEN** the form is submitted with a valid tax id
- **THEN** the entity SHALL appear in the list and the key of `Idempotency-Key` SHALL be reused on a retry

#### Scenario: Issuer fields shown and edited (A-18)
- **WHEN** an entity with the six fields is opened, `comuna` is changed and `acteco` gets a third code, and the form is saved
- **THEN** the form SHALL show the six values, the `PATCH` body SHALL carry the changed members with `If-Match`, and a bound violation at `/acteco/1` SHALL appear on the second code with `aria-describedby`

#### Scenario: Required marks for Chile
- **WHEN** an entity of country `CL` is created
- **THEN** `giro`, `comuna`, `resolutionNumber` and `resolutionDate` SHALL carry the "required to bind a store" mark, `branchCode` and `acteco` SHALL carry the "needed to sign" mark, saving without them SHALL be possible, and no help text SHALL state that the SII requires a field

#### Scenario: Bind refused with missing fields
- **WHEN** the server answers the bind with 422 `VALIDATION_FAILED` and `details.missing` `["comuna", "resolutionDate"]`
- **THEN** the dialog SHALL list the two fields by label, each with a link that opens the entity form focused on that field, and the chosen store, date and reason SHALL stay filled

#### Scenario: Duplicate tax id
- **WHEN** the server answers `LEGAL_ENTITY_TAX_ID_EXISTS`
- **THEN** the tax id field SHALL show the message and keep its value

#### Scenario: Binding history
- **WHEN** a store has two bindings
- **THEN** the history SHALL list the newer first with `effectiveFrom`, actor and reason and offer no edit

### Requirement: Certificates, rotations and revocation
The certificates area SHALL show only the metadata of E7b D4 (20 properties), with days to expiry and a warning when below the alert lead time, SHALL import through a dialog, SHALL retire and revoke with confirmation, and SHALL start and follow rotations with counts and the cloud state.

#### Scenario: Metadata only
- **WHEN** a certificate detail is rendered from the success example
- **THEN** only the 20 documented properties SHALL be shown and no element SHALL offer download or copy of certificate content

#### Scenario: Import errors
- **WHEN** the server answers `CERTIFICATE_INVALID` with `details.reason` `wrong_passphrase`
- **THEN** the dialog SHALL say the passphrase was wrong without echoing it and keep the file selected

#### Scenario: Revoke note
- **WHEN** the revoke dialog opens
- **THEN** it SHALL state that revoking with the issuer is a separate act and require confirmation

#### Scenario: Rotation progress
- **WHEN** a rotation with total 3, acknowledged 2, failed 1 and cloud `pending` is shown
- **THEN** the counts, each instance state and the cloud state SHALL be visible and the rotation SHALL not be reported as complete

### Requirement: CAF, leases and ledger
The caf area SHALL list authorizations with counts and expiry as given and import through a dialog. The leases area SHALL grant and revoke. The ledger area SHALL show the summary with its sum check, filter entries by range and state, and annul numbers with an all-or-nothing conflict list.

#### Scenario: Summary sums
- **WHEN** the ledger summary example is rendered
- **THEN** the footer SHALL show that the eight states add up to `total`, and a mismatch in a fake SHALL show an inconsistency warning

#### Scenario: Grant and capacity
- **WHEN** `grantLease` answers `NO_NUMBERING_CAPACITY`
- **THEN** the message SHALL link to the alerts area

#### Scenario: Annul conflict
- **WHEN** `annulNumbers` answers `LEDGER_STATE_CONFLICT` with 3 conflicts
- **THEN** the 3 numbers and states SHALL be listed, nothing SHALL be shown as annulled and the unconfirmed-legal-form notice SHALL be visible in the dialog

#### Scenario: Validity help
- **WHEN** a CAF has `expiresAt` null
- **THEN** the page SHALL show "no expiry set by the profile" and the help text that the validity rule is unconfirmed

### Requirement: Alerts
The alerts area SHALL list alerts, acknowledge them and edit settings with `If-Match`, showing null thresholds as "profile default".

#### Scenario: Acknowledge
- **WHEN** an open alert is acknowledged twice
- **THEN** both answers SHALL show the acknowledged state, and acknowledging a resolved alert SHALL show `ALERT_STATE_CONFLICT`

#### Scenario: Settings validation
- **WHEN** `criticalRemaining` is above `warnRemaining`
- **THEN** the form SHALL show the pointer message from the server and keep the values
