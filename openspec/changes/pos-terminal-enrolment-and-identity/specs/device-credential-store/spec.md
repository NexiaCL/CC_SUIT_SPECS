# Capability: device-credential-store

`packages/store-sqlite/src/repositories/device-credential.sqlite.ts`, `src/migrations/identity/600-device-credential.sql`, and the gate component. Design D7 and D9. Criterion 12 (start without the PIN).

## ADDED Requirements

### Requirement: One credential row in SQLite
Migration `identity/600-device-credential.sql` SHALL create the `STRICT` table `device_credential` of design D9 with a single-row check, `generation >= 1`, a 43-character `device_key_jkt` and an optional 43-character `lan_server_pin`. `device-credential.sqlite.ts` SHALL replace the E4 stub in place and implement `get`, `put` (upsert of row 1) and `clear`. The wiring file `src/adapter/repositories.ts` created by E4 (amendment A-10) SHALL NOT be edited by this change.

#### Scenario: Conformance block
- **WHEN** the `device-credential` block of `runStoreConformance` runs against the SQLite store
- **THEN** every test of the block SHALL pass, with the credential field list of E4 (`terminalId`, `storeId`, `tenantId`, `nodeType`, `generation`, `credential`, `credentialId`, `credentialExpiresAt`, `deviceKeyAlias`, `deviceKeyJkt`, `lanServerPin`, `enrolledAt`)

#### Scenario: One row
- **WHEN** `put` is called twice with different records
- **THEN** the table SHALL hold 1 row and `get` SHALL return the second record

#### Scenario: Constraints
- **WHEN** a raw connection inserts `generation` 0, a 42-character thumbprint or `node_type` `branch_server`
- **THEN** each insert SHALL fail

#### Scenario: Clear
- **WHEN** `clear` runs
- **THEN** `get` SHALL return null and the table SHALL be empty

#### Scenario: Wiring untouched
- **WHEN** `git diff --stat <wave base> -- packages/store-sqlite/src/adapter/repositories.ts` runs at the end of this change
- **THEN** it SHALL show no change, and the SQLite store of P02 SHALL return the real repository from `repositories.deviceCredential`

#### Scenario: Range
- **WHEN** `npm run check:store-migrations` runs
- **THEN** it SHALL exit 0 with file 600 inside the identity range and no number from 650 to 699 used

#### Scenario: Survives a restart
- **WHEN** the store is reopened after `put`
- **THEN** `get` SHALL return an equal record

### Requirement: Start without the PIN
`EnrolmentGateComponent` SHALL read the credential record on start, SHALL navigate to `operator-login` (replacing the URL) when it exists, SHALL show the enrolment page when it does not, SHALL show a loading state while the store opens and a visible error with a retry button when it cannot be read.

#### Scenario: Three starts
- **WHEN** the app starts 3 times over the same store after a successful enrolment
- **THEN** the PIN field SHALL never render again and each start SHALL end on `operator-login`

#### Scenario: Unenrolled
- **WHEN** the store holds no record
- **THEN** the enrolment page SHALL render with the PIN field focused

#### Scenario: Store cannot be read
- **WHEN** the store rejects with `STORE_CLOSED`
- **THEN** an error with a retry button SHALL show and the PIN field SHALL not render

#### Scenario: Back button
- **WHEN** the user presses back on `operator-login`
- **THEN** the gate SHALL not show the enrolment page

### Requirement: Credential expiry is warned, not enforced
`credentialStatus(record, now)` SHALL return `OK`, `EXPIRING` (fewer than 2,592,000 s left) or `EXPIRED`, and the feature SHALL show a banner for the last two, without blocking selling.

#### Scenario: Boundaries
- **WHEN** the time left is 2,592,001 s, 2,592,000 s and 0 s
- **THEN** the statuses SHALL be `OK`, `EXPIRING` and `EXPIRED`

#### Scenario: Null expiry
- **WHEN** `credentialExpiresAt` is null
- **THEN** the status SHALL be `OK`

#### Scenario: Banner text
- **WHEN** the status is `EXPIRING` on 2027-12-04 with expiry 2028-01-02
- **THEN** the banner SHALL name the date and tell the user to ask for a new PIN

### Requirement: Isolation of one terminal
The identity code SHALL treat the store as holding one tenant. A terminal that holds a record SHALL never be given another record by a flow other than the same-terminal re-enrolment of the enrolment capability.

#### Scenario: No other writer
- **WHEN** a static test lists the callers of `credentials.put`
- **THEN** only `enrolTerminal` SHALL call it (`DeviceAuth` never writes the record, amendment A-11)
