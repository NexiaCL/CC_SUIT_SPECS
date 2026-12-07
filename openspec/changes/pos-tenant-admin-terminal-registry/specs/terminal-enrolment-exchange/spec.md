# Capability: terminal-enrolment-exchange

The POS calls this API at its first start. Example limits used by the scenarios (configuration, not
requirements): 10 attempts per source per minute, 5 failures within 10 minutes lock a source for
15 minutes, PIN lifetime 72 hours.

## ADDED Requirements

### Requirement: Single-use exchange of a PIN for a device credential
`POST /device/v1/enrolments` with `pin` and `device_public_key` SHALL, for a valid PIN of a
`pending_enrolment` terminal, request a device credential for the tenant, store and terminal through the
issuer port, mark the terminal `enrolled`, spend the PIN, and answer 201 with `terminal_id`, `tenant_id`,
`store_id`, `device_credential` and its expiry.

#### Scenario: Successful exchange
- **WHEN** terminal `C01` of store `S01` is pending, its PIN is valid and a request presents it with a public key
- **THEN** the response SHALL be 201 with the ids of the terminal, tenant `T-A` and store `S01`, a credential from the issuer, the terminal SHALL be `enrolled` at version 2, one `terminal-changed` event and one `terminal.enrolled` audit record SHALL exist, and the lookup row SHALL be deleted

#### Scenario: PIN cannot be used twice
- **WHEN** the same PIN is presented again after a success
- **THEN** the response SHALL be 401 `ENROLMENT_REJECTED` and no second credential SHALL be issued

#### Scenario: Two parallel exchanges
- **WHEN** two requests present the same valid PIN at the same time
- **THEN** exactly one SHALL answer 201 and the other 401 `ENROLMENT_REJECTED`, and the issuer SHALL be called once

#### Scenario: Credential is bound to the terminal
- **WHEN** the issuer port is called
- **THEN** it SHALL receive the tenant id, store id, terminal id, the public key and the next generation, all taken from the registry and none from the request body

#### Scenario: After enrolment the PIN is not needed
- **WHEN** the terminal has enrolled
- **THEN** the contract SHALL define that later starts use the device credential and the registry SHALL expose no operation that accepts the PIN again

### Requirement: Uniform failure answer
Every refusal that depends on the PIN SHALL answer 401 `ENROLMENT_REJECTED` with the same body, whether
the PIN is unknown, expired, spent, reissued, for a retired terminal, locked, for a closed store, for a
suspended tenant, or the expected store differs.

#### Scenario: Reasons look the same
- **WHEN** requests present an unknown PIN, an expired PIN, a spent PIN, an old reissued PIN, and a valid PIN with a wrong `expected_store_id`
- **THEN** all five responses SHALL have status 401, code `ENROLMENT_REJECTED` and an identical body

#### Scenario: Reason is kept for the operator
- **WHEN** an attributable request is refused
- **THEN** a `terminal.enrolment_rejected` audit record SHALL hold the reason code, and an unattributable one SHALL write an `enrolment_attempt` row with the reason

#### Scenario: Timing does not separate unknown from known
- **WHEN** the work done for an unknown PIN and for an expired PIN is compared in a test
- **THEN** both SHALL perform one lookup, one attempt write and no other branch-dependent database call before answering

#### Scenario: Body shape is validated first
- **WHEN** the body has no `device_public_key`, or a `pin` of 9 digits
- **THEN** the response SHALL be 422 `VALIDATION_FAILED` regardless of whether the PIN exists

### Requirement: Binding to the store
The PIN SHALL map to one terminal of one store for life. A caller MAY state `expected_store_id` and a
mismatch SHALL be refused. A closed store SHALL accept no enrolment.

#### Scenario: Expected store matches
- **WHEN** the request states `expected_store_id` of `S01` and the terminal belongs to `S01`
- **THEN** the exchange SHALL succeed and the response SHALL name `S01`

#### Scenario: Expected store differs
- **WHEN** the request states the id of store `S02`
- **THEN** the response SHALL be 401 `ENROLMENT_REJECTED`, the PIN SHALL remain valid, and a terminal request counter SHALL increase

#### Scenario: Closed store
- **WHEN** the store of the terminal is closed
- **THEN** the exchange SHALL be refused with 401 `ENROLMENT_REJECTED`

#### Scenario: Suspended tenant
- **WHEN** the tenant is suspended
- **THEN** the exchange SHALL be refused with 401 `ENROLMENT_REJECTED` and no credential SHALL be requested

### Requirement: Rate limiting
The unit SHALL limit the attempts of one source and SHALL answer 429 with `Retry-After` above the limit.

#### Scenario: Within the limit
- **WHEN** a source makes 10 attempts in a minute
- **THEN** each SHALL be processed

#### Scenario: Above the limit
- **WHEN** the same source makes an 11th attempt in the same minute
- **THEN** the response SHALL be 429 with `Retry-After`, and the PIN SHALL not be looked up

#### Scenario: Other sources are not affected
- **WHEN** another source makes an attempt
- **THEN** it SHALL be processed

#### Scenario: Source is opaque
- **WHEN** `enrolment_attempt` and `source_lockout` are read
- **THEN** they SHALL hold no raw address, only an opaque key

### Requirement: Lockout
A source that fails repeatedly SHALL be locked for a growing time, and a locked source SHALL get 429 even
for a correct PIN.

#### Scenario: Source locked
- **WHEN** a source makes 5 failed attempts within 10 minutes
- **THEN** it SHALL be locked for 15 minutes and the next attempt, even with a valid PIN, SHALL answer 429 and not consume the PIN

#### Scenario: Lock grows
- **WHEN** the same source is locked a second time
- **THEN** the duration SHALL be 30 minutes, and it SHALL never exceed 24 hours

#### Scenario: Unlock after the time
- **WHEN** the lock time has passed
- **THEN** the next attempt SHALL be processed

#### Scenario: Terminal lock on repeated bad requests
- **WHEN** a valid PIN is presented 5 times in a row with a refused key or store mismatch
- **THEN** the terminal SHALL be locked for 15 minutes and the next valid exchange SHALL answer 401, and a reissue SHALL clear the lock

#### Scenario: Counters survive a rolled-back exchange
- **WHEN** an exchange fails and its transaction rolls back
- **THEN** the failure SHALL still be counted

### Requirement: Global failure alarm
The unit SHALL count failures across all sources and SHALL tighten the per-source limit and log a warning
when the rate exceeds a threshold.

#### Scenario: Threshold crossed
- **WHEN** more than 100 failures occur in one minute from many sources
- **THEN** a WARN log with the count and no PIN SHALL be written and the per-source limit SHALL be halved until the rate falls

#### Scenario: Back to normal
- **WHEN** the rate stays below the threshold for a full minute
- **THEN** the per-source limit SHALL return to its configured value

### Requirement: Issuer failure keeps the PIN valid
When the issuer port fails or times out, the exchange SHALL roll back completely and the PIN SHALL stay valid.

#### Scenario: Issuer unavailable
- **WHEN** the fake issuer throws
- **THEN** the response SHALL be 503 `ISSUER_UNAVAILABLE`, the terminal SHALL stay `pending_enrolment`, the lookup row SHALL exist, and no event SHALL be written

#### Scenario: Retry after the issuer recovers
- **WHEN** the same exchange is repeated and the issuer works
- **THEN** it SHALL succeed

#### Scenario: Issuer called with the row locked
- **WHEN** two exchanges run and the issuer is slow
- **THEN** the second SHALL wait for the lock and then fail with 401, and the issuer SHALL have been called once

### Requirement: Credential revocation on retirement
Retiring a terminal SHALL remove its lookup row and request revocation of its credential through the
issuer port.

#### Scenario: Retire an enrolled terminal
- **WHEN** an enrolled terminal is retired
- **THEN** the issuer revoke SHALL be called with the terminal id and its generation, and the audit record `terminal.retired` SHALL exist

#### Scenario: Retire a pending terminal
- **WHEN** a pending terminal is retired
- **THEN** its PIN SHALL be refused by the exchange and the lookup row SHALL be deleted

## MODIFIED Requirements

### Requirement: Rate limiting
The unit SHALL reserve each attempt atomically before the PIN lookup, SHALL limit the attempts of one source, and SHALL
answer 429 with `Retry-After` above the limit. A caller on IPv6 SHALL be identified by its /64 prefix.

#### Scenario: Parallel guesses are counted
- **WHEN** 50 requests with wrong PINs arrive at the same time from one source and the limit is 10
- **THEN** at most 10 SHALL reach the PIN lookup and the others SHALL answer 429 with `Retry-After`

#### Scenario: One IPv6 network is one source
- **WHEN** two requests come from two addresses of the same /64 prefix
- **THEN** both SHALL be counted for the same source, and an IPv4 address SHALL be a source by itself

## ADDED Requirements

### Requirement: Global cap on PIN guesses
The unit SHALL keep, in the database, a count of guesses per minute for all sources, for the store named by
`expected_store_id` and for the tenant of a resolved PIN, and SHALL block (not only log) when a cap is reached.

#### Scenario: Global cap reached
- **WHEN** the guesses of all sources in the current minute reach the global cap
- **THEN** a request from any source, including a new one, SHALL answer 429 `TOO_MANY_ATTEMPTS` and the PIN SHALL not be looked up

#### Scenario: Store cap reached
- **WHEN** the guesses naming store `S01` reach the store cap
- **THEN** a request naming `S01` SHALL answer 429 and a request naming `S02` SHALL be processed

#### Scenario: Tenant cap reached
- **WHEN** the failures of resolved PINs of tenant `T-A` reach the tenant cap and a valid PIN of `T-A` is presented
- **THEN** the response SHALL be the uniform 401 `ENROLMENT_REJECTED` and the PIN SHALL remain valid

#### Scenario: A success does not use the cap
- **WHEN** an exchange succeeds
- **THEN** the counters it incremented SHALL be given back

#### Scenario: Cap holds across instances
- **WHEN** two runtimes with separate memory share one database
- **THEN** the cap SHALL apply to their combined guesses

### Requirement: Refusals take a minimum time
A refusal that depends on the PIN SHALL not be answered before `ENROLMENT_REFUSAL_MIN_MS` has passed since the request began.

#### Scenario: Unknown and refused PINs take the same minimum time
- **WHEN** a request with an unknown PIN and a request with a valid PIN refused for a store mismatch are answered
- **THEN** both SHALL wait until the minimum has passed, and a 201 or a 429 SHALL not wait

### Requirement: Device credential carries a generation and a key binding
The credential requested from the issuer SHALL be for the next generation of the terminal and bound to the device public
key, and the unit SHALL revoke it when the exchange does not commit.

#### Scenario: Issuer receives generation and key
- **WHEN** the exchange asks the issuer for a credential
- **THEN** the request SHALL carry the next generation and the public key of the device, and the dev credential SHALL expose both as `generation` and `cnf`

#### Scenario: Orphan credential is revoked
- **WHEN** the issuer issued a credential and the transaction then fails
- **THEN** `revoke` SHALL be called for that generation
