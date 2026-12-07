# Capability: terminal-hint-reaction

How the terminal learns of a master change: the LAN long poll behind a branch server, the own socket without one, and the pull trigger. Design D1 to D2. Tests use fake ports, a fake clock and the vendored K9 examples; no network.

## ADDED Requirements

### Requirement: Validators without Ajv
`parseHint`, `parseAck` and `parseRejected` SHALL be hand-written closed validators with no import of Ajv, `new Function` or `eval`. They SHALL accept exactly the vendored examples and SHALL reject any extra member, wrong type or wrong constant. The terminal bundle SHALL contain no Ajv.

#### Scenario: Valid examples accepted
- **WHEN** the three validators run on `hint.json`, `heartbeat-ack.json` and `heartbeat-rejected.json` of `vendor/k9`
- **THEN** each SHALL accept its example

#### Scenario: Agree with the schemas
- **WHEN** the test generates 20 invalid variants per message (extra member, missing member, wrong type, wrong constant, oversize string, null where not allowed) and checks each with Ajv and with the validator
- **THEN** the validator SHALL reject exactly the variants that Ajv rejects, for all 60

#### Scenario: Bundle has no dynamic code
- **WHEN** the bundle test greps the terminal build for `ajv`, `new Function(` and `eval(` in the `sync-core` output
- **THEN** it SHALL find 0 matches

### Requirement: LAN long poll
In LAN mode the client SHALL loop `GET {lanBaseUrl}/k9/v1/hint?afterSeq=<applied seq or 0>&waitSeconds=25` through `LanFetch` (`createLanFetch` of P04 adds the bearer and proof headers for the target including the query, and recovers once after a 401; the client builds no header and calls no key registration, amendments A-1 and A-2), one request at a time, with a timeout of 30,000 ms by `signal`. A 200 SHALL be parsed, checked for tenant and store of the identity and `latestSeq` above the applied seq, and SHALL trigger `FeedPuller.pullNow()` before the next request with the new `afterSeq`. A 204 SHALL loop at once. A 429 SHALL wait `Retry-After` seconds. A 401 that is still returned by `LanFetch` (after its own single recovery) SHALL be treated as a network failure with the backoff below. A network error or 5xx SHALL back off with `fullJitterDelayMs` imported from `@cc-suit/sync-core` (E5, amendment A-25) clamped to 30,000 ms, reset after any 200 or 204.

#### Scenario: Hint triggers a pull
- **WHEN** the applied seq is 123 and the server answers 200 with a golden hint of `latestSeq` 124
- **THEN** `pullNow()` SHALL be called once and the next request SHALL carry `afterSeq=124` after the pull completed

#### Scenario: Timeout loops at once
- **WHEN** the server answers 204
- **THEN** the next request SHALL start within 10 ms (fake clock) with the same `afterSeq`

#### Scenario: Hint for another store
- **WHEN** the answer carries another `storeId`
- **THEN** it SHALL be ignored, counted, and no pull SHALL start

#### Scenario: Not newer
- **WHEN** the hint says 123 and the applied seq is 123 or 124
- **THEN** no pull SHALL start

#### Scenario: No copy of the backoff
- **WHEN** a static test reads `src/hint/**`
- **THEN** `fullJitterDelayMs` SHALL be imported from `@cc-suit/sync-core` and no file SHALL define a jitter function, a base or factor constant, or call the random source for a delay other than through that function

#### Scenario: Backoff ceilings
- **WHEN** 7 requests fail in a row with the random source at its maximum
- **THEN** the delays SHALL be 1,000, 2,000, 4,000, 8,000, 16,000, 30,000 and 30,000 ms, and a 204 SHALL reset the sequence

#### Scenario: Retry-After
- **WHEN** the server answers 429 with `Retry-After: 3`
- **THEN** the next request SHALL start 3,000 ms later

#### Scenario: Unauthorised after recovery
- **WHEN** the fake `LanFetch` answers 401 (its recovery already failed) 3 times in a row
- **THEN** the loop SHALL back off 1,000, 2,000 and 4,000 ms (random source at its maximum) and SHALL make exactly one `LanFetch` call per attempt

#### Scenario: Recovery is not duplicated
- **WHEN** the test scans `src/hint` for `X-Device-Proof`, `recoverLanAuth`, `registerLanKey`, `lanHeaders` and `crypto.subtle`
- **THEN** it SHALL find 0 matches

#### Scenario: One request at a time
- **WHEN** a hint arrives during a pull
- **THEN** the next long poll SHALL start only after the pull completes

#### Scenario: Request shape
- **WHEN** the request is built
- **THEN** `LanFetch` SHALL be called with the URL `{lanBaseUrl}/k9/v1/hint?afterSeq=124&waitSeconds=25`, method `GET`, no body, a `signal` and no `Authorization` or `X-Device-Proof` header set by the client

### Requirement: Pull trigger is single flight and coalesced
A hint that arrives while a pull runs SHALL mark one more pull to run when it ends; any number of hints during one pull SHALL cause at most one extra pull.

#### Scenario: Burst
- **WHEN** hints for 124, 125 and 126 arrive within 100 ms and each pull takes 300 ms
- **THEN** at most 2 pulls SHALL run

### Requirement: Own socket in a store without a branch server
When `hasLanServer` is false the client SHALL open `cloudSocketUrl` with the subprotocols `k9.v1` and `bearer.<token>`, parse `hint` frames and trigger pulls, reconnect with `fullJitterDelayMs` imported from `@cc-suit/sync-core` (A-25) clamped to 60,000 ms, reset after 30 s open, rotate with make-before-break at `exp - 60 s`, reopen after 35 s of silence, and after 3 consecutive failures to open within 60 s stop trying for 5 minutes. The token SHALL never be placed in the URL.

#### Scenario: Socket opens with the token in the subprotocol
- **WHEN** the client opens the socket
- **THEN** the factory SHALL be called with a URL without a query string and the list `['k9.v1', 'bearer.<token>']`

#### Scenario: Hint on the socket
- **WHEN** a golden hint frame arrives and the applied seq is below its `latestSeq`
- **THEN** one pull SHALL start

#### Scenario: Rotation
- **WHEN** the token expires 600 s after connect and the clock reaches 540 s
- **THEN** a second socket SHALL open with the renewed token and the first SHALL close only after the second opened

#### Scenario: Silence
- **WHEN** no frame arrives for 36 s with the default heartbeat interval
- **THEN** the socket SHALL be closed and reopened

#### Scenario: Three failures stop the attempts
- **WHEN** 3 opens fail within 60 s
- **THEN** no open SHALL be attempted for 300 s, the polling and HTTP heartbeat SHALL continue, and an open SHALL be attempted at 300 s

#### Scenario: Backoff ceilings of the socket
- **WHEN** 8 opens fail (in a test that disables the 3-failure stop) with the random source at its maximum
- **THEN** the delays SHALL be 1,000, 2,000, 4,000, 8,000, 16,000, 32,000, 60,000 and 60,000 ms

### Requirement: The client stops with the identity
When the credential is cleared (revoked or re-enrolment) the client SHALL cancel every timer, close the socket, abort the pending long poll and send nothing more.

#### Scenario: Identity cleared
- **WHEN** the identity is cleared while a long poll and a socket are open
- **THEN** both SHALL be closed, no timer SHALL remain, and no further request SHALL be made
