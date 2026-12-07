# Capability: operator-login-and-session

`features/operator-login` and `pos-core/src/operators/session.ts`. Design D6, D8. Roadmap increment 2.1.

## ADDED Requirements

### Requirement: Sign-in rules
`signIn(operatorId, pin)` SHALL require a snapshot state `VALID` or `EXPIRING`, an operator that is in the snapshot, active, not revoked and not locked, and a PIN that verifies. `NONE` and `EXPIRED` SHALL give `SNAPSHOT_EXPIRED`.

#### Scenario: Sign-in offline
- **WHEN** the terminal has a valid snapshot and no connection and the right PIN is given
- **THEN** a session SHALL start with the operator's id, name and roles and the app SHALL navigate to `checkout`

#### Scenario: Expired snapshot
- **WHEN** the snapshot expired 1 s ago
- **THEN** the screen SHALL show `operator.error.snapshotExpired`, the list SHALL be disabled and a retry button SHALL call the sync

#### Scenario: Never synced
- **WHEN** no snapshot exists
- **THEN** the screen SHALL show the empty state "connect to download the operators" and a retry button

#### Scenario: Operator removed at the last sync
- **WHEN** an operator is not in the new snapshot
- **THEN** they SHALL not appear in the list

### Requirement: Keyboard-first screen
The sign-in screen SHALL focus the name filter on load, filter by display name ignoring case and accents, move with ArrowDown and ArrowUp, select with Enter and move focus to the PIN field, submit on Enter, return to the filter on Escape, show at most 50 names with a count of the rest, disable submit while hashing with a visible indicator, clear the PIN after each attempt, and use `type="password"`, `inputmode="numeric"`, `autocomplete="off"` and `maxlength` 8.

#### Scenario: Keyboard only
- **WHEN** a test types `jos`, presses Enter, types 6 digits and presses Enter with no pointer events
- **THEN** exactly one verification SHALL run and the session SHALL start

#### Scenario: Accents
- **WHEN** the display name is `José Peña` and the user types `jose pe`
- **THEN** it SHALL be listed

#### Scenario: Long list
- **WHEN** the snapshot has 120 operators
- **THEN** 50 SHALL be listed with the text for the remaining 70

#### Scenario: Lock countdown
- **WHEN** the operator is locked for 30 s
- **THEN** the screen SHALL show the countdown in an `aria-live="polite"` region and the PIN field SHALL be disabled until it ends

#### Scenario: Snapshot line
- **WHEN** the snapshot was received 5 minutes ago and expires in 66 hours
- **THEN** the line SHALL read that the operators were updated 5 minutes ago and are valid for 66 hours, in both languages

#### Scenario: PIN cleared
- **WHEN** an attempt fails
- **THEN** the PIN field SHALL be empty and focused

### Requirement: Idle lock keeps the sale
After `idleLockSeconds` (300 by default, 0 disables) without a key, pointer or scanner event, the session SHALL be locked: the screen SHALL ask the same operator for the PIN, the sale SHALL stay in the store and be hidden with `aria-hidden`, and nothing SHALL be lost. Sign-out SHALL be refused while the sale has a captured tender.

#### Scenario: Lock at 300 s
- **WHEN** the clock advances 299 s and then 301 s without events
- **THEN** the session SHALL be active and then locked

#### Scenario: Scanner event keeps it active
- **WHEN** a scan event arrives at 250 s
- **THEN** the lock timer SHALL restart

#### Scenario: Sale intact
- **WHEN** a locked session is unlocked
- **THEN** the sale in the store SHALL be byte-equal to its state before the lock

#### Scenario: Sign-out with a tender
- **WHEN** the operator signs out with a tender captured
- **THEN** sign-out SHALL be refused with `operator.error.saleOpen`

#### Scenario: Wrong operator unlocks
- **WHEN** another operator's PIN is typed on the lock screen
- **THEN** it SHALL be refused with the standard refusal

### Requirement: Revocation takes effect after the open sale
When a sync shows the signed-in operator revoked, removed or inactive, the session SHALL become `REVOKED`, an open sale MAY finish, `SaleStartGate` SHALL be false, and the app SHALL sign the operator out when the open sale ends.

#### Scenario: Revoked during a sale
- **WHEN** a sale is in `TENDERING` and a sync revokes the operator
- **THEN** the tender and the document steps SHALL not be refused, and after completion the session SHALL end and the sign-in screen SHALL show

#### Scenario: Revoked with no sale
- **WHEN** no sale is open
- **THEN** the session SHALL end at once

### Requirement: Start of a sale combines three controls
`SaleStartGate.state().allowed` SHALL be true only when the device lease of P04 allows it, the snapshot state is `VALID` or `EXPIRING`, and the session is `ACTIVE`, with a reason code otherwise.

#### Scenario: Truth table
- **WHEN** the three inputs are varied over their allowed values
- **THEN** only the combination (lease not expired, snapshot valid or expiring, session active) SHALL be true, and the reasons SHALL be `LEASE_EXPIRED`, `SNAPSHOT_EXPIRED`, `NO_OPERATOR`, `SESSION_LOCKED` or `REVOKED`

### Requirement: Contracts for the checkout lanes
The feature SHALL provide the abstract classes `OperatorContext`, `SaleStartGate` and `ApprovalRequester` of `pos-core` (`checkout/context.ts`) in `operator-login.providers.ts`.

#### Scenario: Root injector
- **WHEN** the root injector resolves the three classes with the P06 providers
- **THEN** `OperatorContext.operator()` SHALL return the session's operator or null, `SaleStartGate.state()` SHALL follow the truth table above, and `ApprovalRequester.request` SHALL open the dialog and return an `Approval` or null

#### Scenario: Before sign-in
- **WHEN** no session exists
- **THEN** `OperatorContext.operator()` SHALL be null and the gate reason SHALL be `NO_OPERATOR`

#### Scenario: Not the defaults
- **WHEN** the providers are installed
- **THEN** none of the three resolved objects SHALL be the fail-closed default object of its class

### Requirement: Strings and states
Every `operator.*` key SHALL exist in both catalogues, `npm run check:i18n` SHALL exit 0, and only the key `operator` SHALL change in them.

#### Scenario: i18n check
- **WHEN** `check:i18n` runs
- **THEN** it SHALL exit 0 and the lane check SHALL accept the catalogue diff
