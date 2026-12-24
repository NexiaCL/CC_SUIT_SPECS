# Capability: terminal-pin

Illustrative PIN `4829173650`. Real PINs come from a random source and are never fixed in production.

## ADDED Requirements

### Requirement: Unique 10-digit PIN from a secure random source
Creating a terminal SHALL generate one PIN of exactly 10 decimal digits, uniform over the whole range
including leading zeros, from a cryptographically secure random source, unique across all tenants.

#### Scenario: Format
- **WHEN** a terminal is created
- **THEN** the response PIN SHALL match exactly 10 digits and a PIN such as `0012345678` SHALL be possible

#### Scenario: Uniform digits
- **WHEN** the generator is run with a fake source that returns values 0, 9,999,999,999 and a value above the range
- **THEN** the first two SHALL be accepted unchanged and the third SHALL be discarded and drawn again (no modulo bias)

#### Scenario: Collision is retried
- **WHEN** the generated PIN already exists in the lookup table
- **THEN** a new PIN SHALL be drawn, the creation SHALL succeed, and nothing about the other terminal SHALL be revealed

#### Scenario: Never chosen by a user
- **WHEN** the create body contains `pin`
- **THEN** the response SHALL be 422 `UNKNOWN_FIELD`

#### Scenario: Uniqueness across tenants
- **WHEN** terminals of `T-A` and `T-B` are created
- **THEN** their PINs SHALL differ, enforced by the primary key of the lookup table

### Requirement: Stored only as a keyed hash
The unit SHALL store the PIN only as a keyed hash with a key id and SHALL never store the PIN itself.

#### Scenario: No plain PIN in the database
- **WHEN** a terminal is created and every column of every table is searched for the returned PIN
- **THEN** it SHALL not be found

#### Scenario: Hash depends on the key
- **WHEN** the same PIN is hashed with key 1 and with key 2
- **THEN** the hashes SHALL differ and each SHALL be stored with its key id

#### Scenario: Key rotation
- **WHEN** a PIN was hashed with the previous key and the current key is new
- **THEN** the exchange SHALL still find it, and a PIN hashed with an unknown key id SHALL not be found

#### Scenario: Lookup row holds no secret
- **WHEN** `terminal_pin_lookup` is read
- **THEN** it SHALL contain only the hash, the key id, the tenant id, the terminal id and the expiry

### Requirement: Shown once
The PIN SHALL appear only in the response of creation and of reissue, with caching disabled, and SHALL NOT
be readable afterwards.

#### Scenario: Creation response
- **WHEN** a terminal is created
- **THEN** the response SHALL carry the PIN and `pin_expires_at`, and the header `Cache-Control` SHALL be `no-store`

#### Scenario: Later reads
- **WHEN** the terminal is read afterwards
- **THEN** the response SHALL carry `has_valid_pin` true and `pin_expires_at` and no PIN

#### Scenario: Never in logs, events or audit
- **WHEN** a terminal is created and reissued and all captured logs, events and audit records are scanned for the PIN
- **THEN** it SHALL not be found in any

#### Scenario: Never in error messages
- **WHEN** an exchange is refused
- **THEN** the response and the log line SHALL not contain the submitted PIN

### Requirement: Expiry
A PIN SHALL be valid only until `pin_expires_at`, a configurable time after issue, and only while the
terminal is `pending_enrolment`.

#### Scenario: Valid inside the window
- **WHEN** the lifetime is 72 hours and the exchange is made after 71 hours
- **THEN** the PIN SHALL be valid

#### Scenario: Expired
- **WHEN** the exchange is made after 73 hours
- **THEN** the exchange SHALL be refused and `has_valid_pin` SHALL be false

#### Scenario: Reads after expiry
- **WHEN** the terminal is read after expiry
- **THEN** it SHALL show `has_valid_pin` false and status `pending_enrolment`, and the administrator SHALL be able to reissue

### Requirement: Reissue with audit
A `tenant_admin` SHALL be able to reissue the PIN of a non-retired terminal, which invalidates the old PIN
at once, writes an audit record, and, for an enrolled terminal, revokes its device credential.

#### Scenario: Reissue on a pending terminal
- **WHEN** a pending terminal is reissued
- **THEN** the response SHALL carry a new PIN, the old PIN SHALL be refused by the exchange, the status SHALL stay `pending_enrolment`, the version SHALL not change, no event SHALL be written, and one `terminal.pin_reissued` audit record SHALL exist

#### Scenario: Reissue on an enrolled terminal
- **WHEN** an enrolled terminal at version 2 is reissued
- **THEN** its status SHALL be `pending_enrolment`, its version 3, its `credential_generation` SHALL increase, the issuer revoke SHALL be called with the old generation, and a `terminal-changed` event SHALL be written

#### Scenario: Retired terminal
- **WHEN** a retired terminal is reissued
- **THEN** the response SHALL be 409 `TERMINAL_RETIRED`

#### Scenario: Role required
- **WHEN** a user without role `tenant_admin` reissues
- **THEN** the response SHALL be 403 `FORBIDDEN`

#### Scenario: Reissue clears a lock
- **WHEN** a terminal is locked after repeated bad requests and then reissued
- **THEN** its lock SHALL be cleared

## ADDED Requirements

### Requirement: Lookup table isolation does not depend on callers
`terminal_pin_lookup` SHALL have forced row-level security. The application role SHALL reach only rows of the tenant of
its transaction, and the enrolment role SHALL only read.

#### Scenario: Tenant cannot delete another tenant's lookup row
- **WHEN** a session of tenant `T-A` runs `DELETE FROM terminal_pin_lookup WHERE terminal_id = <terminal of T-B>`
- **THEN** zero rows SHALL be deleted and the row of `T-B` SHALL remain

#### Scenario: Tenant cannot plant a row for another tenant
- **WHEN** a session of tenant `T-A` inserts a lookup row with `target_tenant_id` of `T-B`
- **THEN** the insert SHALL fail with a row-level security error

#### Scenario: Enrolment role reads all rows and writes none
- **WHEN** `tadmin_enrol` selects by `pin_hash` without a tenant value and then tries to insert or delete
- **THEN** the select SHALL return the row and the writes SHALL be refused
