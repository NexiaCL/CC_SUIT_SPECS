# Capability: journal-recovery-and-reconcile

`packages/fiscal-client` (`recovery.ts`, `reconcile.ts`) and `supervisor/signing`. Design D5, D6, D8. Doc 3 section 6.8. Risk R-2 (one instance).

## ADDED Requirements

### Requirement: Unanswered entries are queried by key before anything else
`recoverJournal` SHALL list the unanswered journal entries (both states), skip the `REQUESTED` ones younger than 20,000 ms, mark the `REQUESTED` ones that reached the expiry of the bounded wait with `markInDoubt` (state `IN_DOUBT`, reason `WAIT_EXPIRED`, stored, not derived from age), `consult` each by its signing key, and hand the sale to the P10 flow through `complete(saleId)` when the instance has the document (`signed`, with equal payload hash) or has never seen the request (`not_found`); it SHALL never call `sign` and never record a response itself.

#### Scenario: Crash after commit, response lost
- **WHEN** the test signer committed a document and the terminal stopped before recording the response, and recovery runs after a restart
- **THEN** `consult` SHALL answer `signed`, `complete` SHALL be called once, the sale SHALL complete with the same document number, the signer SHALL have consumed exactly 1 number, and no `sign` SHALL have been called by recovery

#### Scenario: Crash before the instance saw it
- **WHEN** the entry is unanswered and `consult` answers `not_found`
- **THEN** `complete` SHALL be called, which signs with the frozen body, and exactly 1 number SHALL be consumed

#### Scenario: Young entry skipped
- **WHEN** a `REQUESTED` entry is 10 s old
- **THEN** recovery SHALL not consult it, SHALL not call `markInDoubt` and no event SHALL be written

#### Scenario: Bounded wait expired marks explicitly
- **WHEN** a `REQUESTED` entry is 25 s old and recovery runs, and the consult is unreachable
- **THEN** `get(key)` SHALL return state `IN_DOUBT` with `inDoubtReason` `WAIT_EXPIRED` and `inDoubtAt` equal to the pass time, and the state SHALL survive a reopen of the store

#### Scenario: Already in doubt is not skipped for age
- **WHEN** an entry is `IN_DOUBT` and 5 s old (it was marked by an earlier pass)
- **THEN** recovery SHALL consult it and `markInDoubt` SHALL not change `inDoubtAt` or `inDoubtReason`

#### Scenario: Answer recorded from IN_DOUBT
- **WHEN** an `IN_DOUBT` entry is resolved by `signed`
- **THEN** the P10 flow SHALL call `recordResponse` and the entry SHALL be `ANSWERED` with `inDoubtAt` kept

#### Scenario: Instance unreachable
- **WHEN** `consult` fails by transport
- **THEN** the entry SHALL stay unanswered in state `IN_DOUBT`, an event `SIGN_IN_DOUBT` SHALL exist once, and the next pass SHALL try again

#### Scenario: Hash differs
- **WHEN** the consulted `payloadHash` differs from the journalled document's hash
- **THEN** recovery SHALL leave the entry, write the event `SIGN_RECONCILE_DIFFERENCE` with the key and `PAYLOAD_HASH_DIFFERS`, and call nothing else

#### Scenario: Another instance has it
- **WHEN** `consult` answers `known_elsewhere`
- **THEN** the entry SHALL stay `IN_DOUBT` with the elsewhere details in the `SIGN_IN_DOUBT` event and `complete` SHALL not be called (P25 resolves it)

#### Scenario: Cadence and cap
- **WHEN** 30 entries are unanswered
- **THEN** one pass SHALL handle at most 20, oldest `requestedAt` first, and the next pass (60 s later) the rest

### Requirement: In-doubt and resolved events are idempotent
`SIGN_IN_DOUBT` and `SIGN_RESOLVED` SHALL be `SIGNING_JOURNAL` upload events written through `recordUploadedEvent` with a deterministic `eventId`, so that repeating a pass writes each at most once per key.

#### Scenario: Ten passes
- **WHEN** recovery runs 10 times over the same unanswered entry
- **THEN** the event log SHALL hold exactly 1 `SIGN_IN_DOUBT` entry and the queue 1 entry for it, and the entry SHALL be `IN_DOUBT` with one unchanged `inDoubtAt`

#### Scenario: Resolved
- **WHEN** the entry is resolved by consult
- **THEN** exactly 1 `SIGN_RESOLVED` event SHALL exist with `via` `CONSULT`, the instance kind and the number, and no document body

#### Scenario: Payload
- **WHEN** the events are serialised
- **THEN** they SHALL contain identifiers, ages, numbers and instance kinds only

### Requirement: Reconcile a window
`reconcileWindow` SHALL send at most 500 journal rows per request with `complete` true only for the last page, SHALL map results to marks and events as in design D6, and SHALL write nothing to the journal.

#### Scenario: All match
- **WHEN** 20 `ANSWERED` entries are reconciled against the test signer
- **THEN** every result SHALL be `match` and no event SHALL be written

#### Scenario: Signed on instance
- **WHEN** an `IN_DOUBT` entry's key is signed on the instance
- **THEN** the result SHALL be `signed_on_instance` and the next recovery pass SHALL consult it

#### Scenario: Missing on instance
- **WHEN** an `IN_DOUBT` entry was never seen by the instance
- **THEN** the result SHALL be `missing_on_instance`

#### Scenario: Mismatch
- **WHEN** the instance holds another payload hash for a key
- **THEN** the result SHALL be `payload_mismatch`, the event `SIGN_RECONCILE_DIFFERENCE` SHALL be written and the journal SHALL be unchanged

#### Scenario: Terminal lost rows
- **WHEN** the instance reports a document of this terminal that the journal lacks (`instanceOnly`)
- **THEN** the event `SIGN_INSTANCE_ONLY` SHALL be written and the supervisor page SHALL list it

#### Scenario: 1,200 rows
- **WHEN** the window holds 1,200 rows
- **THEN** 3 requests SHALL be sent of 500, 500 and 200 rows, with `complete` false, false and true

### Requirement: The signing page
`supervisor/signing` SHALL list the `IN_DOUBT` entries (and the `REQUESTED` ones still waiting, marked as waiting) (sale number, age, last consult result), SHALL offer "check now" for one entry and "reconcile today", SHALL show the instance status (port version, level, last probe time), SHALL be keyboard-first, SHALL show a loading state and an error with retry, and SHALL need `report.sync`.

#### Scenario: List and action
- **WHEN** 2 entries are `IN_DOUBT` and the supervisor presses Enter on the first
- **THEN** one recovery pass for that key SHALL run and the list SHALL update with an announcement

#### Scenario: Denied
- **WHEN** a cashier opens the route
- **THEN** the denied text SHALL show and no entry SHALL be loaded before an approval

#### Scenario: Empty
- **WHEN** nothing is in doubt
- **THEN** `supervisor.signing.noneInDoubt` SHALL show

#### Scenario: Strings
- **WHEN** `check:i18n` runs
- **THEN** it SHALL exit 0 and only the key `supervisor` SHALL differ in both catalogues
