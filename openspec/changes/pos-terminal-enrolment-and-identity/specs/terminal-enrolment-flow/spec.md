# Capability: terminal-enrolment-flow

`pos-core/src/identity` (`pin.ts`, `enrol.ts`) and `apps/terminal/src/app/features/enrolment`. Design D2 to D4, D6, D10. Amendments A-5, A-9, A-11. Acceptance criterion 12 (terminal half), criterion 9 (terminal half).

## ADDED Requirements

### Requirement: PIN normalisation
`normalisePin(text)` SHALL remove spaces and hyphens and SHALL accept exactly 10 ASCII digits, otherwise throw `PIN_FORMAT`.

#### Scenario: Accepted forms
- **WHEN** the inputs are `0123456789`, `012 345 6789` and `012-345-6789`
- **THEN** each SHALL return `0123456789`

#### Scenario: Refused forms
- **WHEN** the inputs are 9 digits, 11 digits, `01234 5678a`, an empty string, full-width digits and `0123456789\n`
- **THEN** each SHALL throw `PIN_FORMAT`

### Requirement: The enrolment request
`enrolTerminal` SHALL create the device key in the key store with a fresh alias, SHALL call `POST {tenantAdminBaseUrl}/device/v1/enrolments` with exactly the members `pin`, `device_public_key` (the JSON text of the JWK with members `kty`, `crv`, `x`, `y` in that order) and, when given, `expected_store_id`, with no `Authorization` header, and SHALL never send the private key or any other member.

#### Scenario: Request shape
- **WHEN** the flow runs against a stub server with a fake key store
- **THEN** the stub SHALL receive one POST whose body keys are `pin` and `device_public_key`, whose `device_public_key` parses to an object with exactly 4 members, and no `Authorization` header

#### Scenario: Expected store
- **WHEN** the user enters a store id in the advanced section
- **THEN** the body SHALL carry `expected_store_id` with that UUID, and an invalid UUID SHALL be refused before any request

#### Scenario: Key store unavailable
- **WHEN** `createSigningKey` throws `KEY_STORE_UNAVAILABLE`
- **THEN** no request SHALL be sent and the screen SHALL show the secure-storage message

#### Scenario: Fresh alias per attempt
- **WHEN** two attempts are made
- **THEN** the two aliases SHALL differ and match `^device-key-[0-9a-f]{8}$`

#### Scenario: A failed attempt leaves no key
- **WHEN** the stub answers 401, 429, 503, a malformed 201, a 201 for another tenant on a re-enrolment, or the save fails three times
- **THEN** `keyStore.deleteKey` SHALL have been called once with the alias of that attempt, `getPublicKey` of that alias SHALL return null, and a `KEY_STORE_UNAVAILABLE` raised by the delete SHALL not change the reported outcome

### Requirement: The answer is stored in one transaction
On 201 the flow SHALL validate the answer (eight fields: `terminal_id`, `tenant_id`, `store_id`, `device_credential`, `device_credential_expires_at`, `generation`, `credential_id` and `expires_at`; UUIDs, `generation` an integer of at least 1, credential shape `<tenant_id>.<43 chars>`, UTC expiries; amendment A-11), SHALL build the `DeviceCredentialRecord` with `nodeType` `terminal`, `generation`, `credentialId` and `credentialExpiresAt` (from `expires_at`) taken from the answer, `deviceKeyJkt` from `jwkThumbprint`, `lanServerPin` as given or null and `enrolledAt` from the clock, and SHALL store it with `credentials.put` inside `store.transaction`.

#### Scenario: Stored record
- **WHEN** the stub answers 201 with the golden values
- **THEN** `credentials.get()` SHALL return a record whose `terminalId`, `storeId` and `tenantId` equal the answer, `deviceKeyJkt` SHALL have 43 characters and equal the thumbprint of the public key sent, and `generation`, `credentialId` and `credentialExpiresAt` SHALL equal the answer's `generation`, `credential_id` and `expires_at`

#### Scenario: Malformed answer
- **WHEN** the answer lacks `device_credential`, `generation`, `credential_id` or `expires_at`, or its tenant prefix differs from `tenant_id`
- **THEN** the flow SHALL end with `ENROLMENT_ANSWER_INVALID` and nothing SHALL be stored

#### Scenario: Write fails once
- **WHEN** the first `put` throws and the second succeeds
- **THEN** the record SHALL be stored and the flow SHALL report success

#### Scenario: Write fails three times
- **WHEN** all 3 retries fail
- **THEN** the screen SHALL show `enrolment.error.notSaved`, nothing SHALL be stored, and the credential string SHALL not appear in any log call or error text

### Requirement: Refusals do not reveal the cause
Every 401 SHALL show one message whatever the cause, a 429 SHALL show a countdown from `Retry-After`, and a network failure or 5xx SHALL show a retry message.

#### Scenario: Same message
- **WHEN** the stub answers 401 `ENROLMENT_REJECTED` for a wrong PIN, a spent PIN and a wrong store
- **THEN** the rendered text SHALL be identical for the three

#### Scenario: Rate limited
- **WHEN** the stub answers 429 with `Retry-After: 59`
- **THEN** the screen SHALL show a countdown from 59 seconds, the submit button SHALL be disabled until it reaches 0 and the PIN field SHALL keep its focus handling

#### Scenario: Service unreachable
- **WHEN** the fetch rejects or the request exceeds 15,000 ms
- **THEN** the screen SHALL show the retry message and the button SHALL be enabled again

### Requirement: A second enrolment cannot change tenant or terminal
When a credential record exists, `enrolTerminal` SHALL return `ALREADY_ENROLLED` unless the user chose re-enrolment, which is offered only in the states `CREDENTIAL_REJECTED`, `REVOKED` and `CREDENTIAL_EXPIRED`. A re-enrolment answer with another `tenant_id` or `terminal_id` SHALL be discarded with `TENANT_CHANGE_REFUSED` and the stored record SHALL not change.

#### Scenario: Enrolled device
- **WHEN** a record exists and enrolment is started
- **THEN** it SHALL return `ALREADY_ENROLLED` and no request SHALL be sent

#### Scenario: Other tenant in the answer
- **WHEN** re-enrolment is chosen and the stub answers with another `tenant_id`
- **THEN** it SHALL return `TENANT_CHANGE_REFUSED` and the stored record SHALL be byte-equal to the earlier one

#### Scenario: Same terminal, new credential
- **WHEN** re-enrolment is chosen and the answer has the same `tenant_id` and `terminal_id`
- **THEN** the record SHALL be replaced in one transaction, the replica SHALL not be cleared, and `deleteKey` SHALL have been called for the previous alias

### Requirement: Moving to another tenant wipes first and refuses unsent data
`enrolTerminal({moveToNewTenant: true})` SHALL, before any request, call `store.wipe({allowUnsynced: false})`, then `keyStore.deleteKey(previousAlias)`, and then run the first-enrolment flow with a fresh alias. When `wipe` throws `UNSYNCED_DATA` the flow SHALL end with the result `UNSYNCED_DATA`, send no request and change nothing. The flow SHALL NOT call `wipe` with `allowUnsynced` true.

#### Scenario: Synced terminal moves
- **WHEN** the store holds a record, 3 replica records and 2 upload entries at `ackLevel` 2, and the stub then answers 201 for another tenant
- **THEN** the order of calls SHALL be `wipe({allowUnsynced: false})`, `deleteKey(previousAlias)`, `createSigningKey`, the POST, and the store SHALL hold only the new record and no replica or sale row

#### Scenario: Unsent sale blocks the move
- **WHEN** the queue holds one entry at `ackLevel` 0
- **THEN** the result SHALL be `UNSYNCED_DATA`, no request SHALL be sent, `deleteKey` SHALL not be called, and the old record and the old key SHALL be unchanged

#### Scenario: Move fails after the wipe
- **WHEN** the stub answers 503 after the wipe
- **THEN** the terminal SHALL hold no record, the key of the new attempt SHALL be deleted, and a second enrolment attempt SHALL be possible

### Requirement: The PIN is handled as a secret
The PIN SHALL be held only in the component while the request runs, SHALL be cleared on success, failure and navigation, SHALL never be written to storage, a URL or a log, and the input SHALL have `autocomplete="off"`, `inputmode="numeric"` and `autocapitalize="off"`.

#### Scenario: Spy logger
- **WHEN** a full flow runs with a spy on every logger and on `localStorage`
- **THEN** no call or value SHALL contain the PIN, the credential string or the key text

#### Scenario: Cleared
- **WHEN** the flow ends in success and in failure
- **THEN** the PIN field value SHALL be empty afterwards

### Requirement: Keyboard-first screen with the shared states
The enrolment page SHALL focus the PIN field on load, submit on Enter, show a loading state, show visible errors with `aria-describedby`, disable submit while a request runs, keep an advanced section collapsed by default (the members of `TerminalConfig`: `masterBaseUrl`, `adminBaseUrl`, `tenantAdminBaseUrl`, `branchServerBaseUrl`, `cloudSyncBaseUrl`, `gatewayUrl`, `fiscal.local`, `fiscal.standby`, `fiscal.cloud`, plus the certificate pin and the store id) that writes the key `cc-suit.terminal-config` of the WebView storage and nothing else, and use only `enrolment.*` strings in both catalogues.

#### Scenario: Keyboard only
- **WHEN** a test types 10 digits and presses Enter with no pointer events
- **THEN** the request SHALL be sent once

#### Scenario: Double Enter
- **WHEN** Enter is pressed twice quickly
- **THEN** exactly one request SHALL be sent

#### Scenario: Certificate pin format
- **WHEN** the advanced pin has 42 characters, 44 characters or a character outside `[A-Za-z0-9_-]`
- **THEN** the form SHALL show the field error and send nothing

#### Scenario: Advanced section writes the configuration
- **WHEN** the user fills the nine address fields with valid URLs (the optional ones `branchServerBaseUrl`, `fiscal.local`, `fiscal.standby`, `fiscal.cloud` may be left empty) and saves
- **THEN** the key `cc-suit.terminal-config` SHALL hold a JSON object with exactly the members `masterBaseUrl`, `adminBaseUrl`, `tenantAdminBaseUrl`, `branchServerBaseUrl`, `cloudSyncBaseUrl`, `gatewayUrl` and `fiscal` (with `local`, `standby`, `cloud`), the empty optional fields stored as `null`, and `loadTerminalConfig` SHALL return it

#### Scenario: Address rules apply to every member
- **WHEN** any address field holds an `http` URL on a non-loopback host, a relative URL or a URL with `user:pass@` (tested for each of the nine members)
- **THEN** the form SHALL show the field error naming the member, SHALL write nothing, and `loadTerminalConfig` SHALL throw `CONFIG_URL_INVALID` for a stored value like that; an `http` loopback URL SHALL be accepted

#### Scenario: Required address missing or unknown member
- **WHEN** a stored object lacks `cloudSyncBaseUrl` or has a member that is not in the list
- **THEN** `loadTerminalConfig` SHALL throw `CONFIG_MEMBER_MISSING` or `CONFIG_MEMBER_UNKNOWN`

#### Scenario: Strings
- **WHEN** `npm run check:i18n` runs
- **THEN** it SHALL exit 0 and only the key `enrolment` SHALL differ in both catalogues
