# Capability: device-registration-and-lease

`packages/fiscal-client/src/registration.ts` and `features/supervisor` (`supervisor/register`). Design D6. Source contract: E7b `registerDevice` and `renewDeviceRegistration`.

## ADDED Requirements

### Requirement: Register with a one-time code
`registerWithInstance({target, code})` SHALL normalise the code to 12 characters of `A-Z` and `0-9`, read the public key with `KeyStorePort.getPublicKey(alias)` (amendment A-5, the alias read from `DeviceCredentialRecord.deviceKeyAlias`), call `POST {baseUrl}/instance/v1/devices/registrations` (`registerDevice`) with the closed body `{code, devicePublicKey}` through the fetch from `createLanFetch({ deviceAuth, baseFetch, recoverOn401: false })` of P04 (the proof, the body hash and the 401 recovery are P04's, amendment A-2; this change builds none), and store the registration summary in the key store secret `fiscal:registration:<kind>`.

#### Scenario: Success
- **WHEN** the stub local instance answers 201 with `registrationId`, `expiresAt` 7 days ahead and `renewAfter` 483,840 s after registration
- **THEN** the summary SHALL be stored with those fields and the state `active`, and the target SHALL no longer be flagged `NOT_REGISTERED`

#### Scenario: Code normalisation
- **WHEN** the user types `abcd-2345 efgh`
- **THEN** the body code SHALL be `ABCD-2345-EFGH` (12 characters in three hyphenated groups of four, the form of the vendored `RegisterDeviceRequest.code` pattern); a code of 11 or 13 characters or with a symbol SHALL be refused before any request; the alphabet (no `I`, `L`, `O`, `0`, `1`) is checked by the instance, whose `422` for a code outside it SHALL show the same one text as `REGISTRATION_CODE_INVALID`

#### Scenario: Body is closed
- **WHEN** the request is captured
- **THEN** the body SHALL have exactly the keys `code` and `devicePublicKey` (2 members, the key an object with `kty`, `crv`, `x`, `y`) and the proof headers SHALL come from the injected P04 fetch (a spy asserts that this package never calls a JWS or hash function for a proof)

#### Scenario: Refusals
- **WHEN** the instance answers `REGISTRATION_CODE_INVALID`, `DEVICE_KEY_MISMATCH`, `RATE_LIMITED` with `Retry-After: 30`, and a 503
- **THEN** the screen SHALL show one text for the first, a defect text for the second, a 30 s countdown for the third and a retry message for the fourth, and nothing SHALL be stored

#### Scenario: Public key source
- **WHEN** the registration runs against a key store fake holding one signing key under the alias
- **THEN** `getPublicKey(alias)` SHALL be called once, no secret named `<alias>:public-jwk` SHALL be read, and an alias with no key SHALL refuse before any request

#### Scenario: No branch-server key recovery for a local instance
- **WHEN** the registration, a renewal, a health probe, a status call, a sign and a consult are made against a local instance, with a P04 fake whose `createLanFetch` records its options
- **THEN** every fetch SHALL have been created with `recoverOn401: false`, `recoverLanAuth` SHALL never be called by this change, and a 401 from the instance SHALL flag the target `NOT_REGISTERED` and raise no automatic retry

#### Scenario: Alias from the credential record
- **WHEN** the registration reads the alias
- **THEN** it SHALL come from `DeviceCredentialRecord.deviceKeyAlias` and this change SHALL not build or store an alias of its own

#### Scenario: Code never logged
- **WHEN** a registration runs with spy loggers
- **THEN** no log call or event SHALL contain the code

### Requirement: Renewal at 80 percent of the lease
When `now >= renewAfter` and the instance is reachable the terminal SHALL call `POST {baseUrl}/instance/v1/devices/{terminalId}/renewals` with the LAN headers, at most once every 300 s while it fails, and SHALL replace the stored summary on success.

#### Scenario: Due
- **WHEN** the clock reaches `renewAfter` (483,840 s after registration)
- **THEN** one renewal request SHALL be sent and, on success, `expiresAt` and `renewAfter` SHALL move forward by a lease

#### Scenario: Not yet due
- **WHEN** the clock is at 483,839 s
- **THEN** no renewal SHALL be sent

#### Scenario: Failing renewal
- **WHEN** the renewal keeps failing for 10 minutes after it became due
- **THEN** at most 3 requests SHALL be sent (at 0 s, 300 s and 600 s) and the last error SHALL show on the registration list

#### Scenario: Lease numbers
- **WHEN** the default lease is used
- **THEN** 7 x 86,400 = 604,800 s and 80 percent = 483,840 s SHALL be asserted in the test

### Requirement: Expired and revoked registrations
A registration whose `expiresAt` has passed SHALL be `EXPIRED`, a `DEVICE_REVOKED` answer SHALL set `REVOKED`; in both cases the target SHALL be flagged `NOT_REGISTERED`, skipped for signing, shown in the supervisor attention view, and re-registered with a new code.

#### Scenario: Expired
- **WHEN** the clock passes `expiresAt` with no renewal
- **THEN** the state SHALL be `EXPIRED`, the next sale SHALL be signed on the standby or cloud (`N1`), and the registration screen SHALL offer a new code

#### Scenario: Revoked
- **WHEN** `renewDeviceRegistration` answers `DEVICE_REVOKED`
- **THEN** the state SHALL be `REVOKED` and the local SHALL not be asked to sign

#### Scenario: Re-register
- **WHEN** a new code is accepted
- **THEN** the state SHALL be `active` and the next sale SHALL go to the local again once the sticky rule allows

### Requirement: The registration screen
`supervisor/register` SHALL need `approval.grant` to register and `report.sync` to look, SHALL let the user choose local or standby, format the code in groups of four as typed, register on Enter, show the dates and states, show a loading state and visible errors with retry, disable buttons while running, run once on a double Enter, announce results, and use `supervisor.*` strings in both catalogues.

#### Scenario: Keyboard only
- **WHEN** a supervisor selects `local`, types the code and presses Enter with no pointer events
- **THEN** one registration request SHALL be sent

#### Scenario: Cashier
- **WHEN** a cashier opens the route
- **THEN** the denied text and the approval offer SHALL show and no request SHALL be sent

#### Scenario: List
- **WHEN** the local is active and the standby is expired
- **THEN** the list SHALL show both with state text and icon and a renew or register action each

#### Scenario: Strings
- **WHEN** `check:i18n` runs
- **THEN** it SHALL exit 0 and only the key `supervisor` SHALL differ in both catalogues
