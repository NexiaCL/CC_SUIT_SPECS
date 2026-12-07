# Capability: branch-hint-to-lan

Handling of hints from the cloud and release of hints to terminals over the LAN. Design D1 and D3. The master is a fake serving K4 fixture pages; the LAN requests are made through the LAN authentication of P15 with a test helper.

## ADDED Requirements

### Requirement: Cloud hints are validated and never applied
A frame of type `hint` SHALL be validated against the vendored closed schema, SHALL be at most 512 bytes, and SHALL have the identity's `tenantId` and `storeId`; otherwise it SHALL be dropped and counted. A hint SHALL cause only a pull, never a data change.

#### Scenario: Golden hint accepted
- **WHEN** the golden `hint.json` with the identity's tenant and store arrives with `latestSeq` 124 and the branch cursor is 123
- **THEN** one pull SHALL start at once

#### Scenario: Foreign store
- **WHEN** the hint carries another store id
- **THEN** it SHALL be dropped, counted, and no pull SHALL start

#### Scenario: Extra member
- **WHEN** the hint has a member `data`
- **THEN** it SHALL be dropped and counted

#### Scenario: Not newer
- **WHEN** the hint carries `latestSeq` 123 and the cursor is 123 or 124
- **THEN** no pull SHALL start

### Requirement: Single-flight pull with retries
Pulls triggered by hints SHALL be single flight: a hint that arrives during a pull SHALL mark one more pull to run after it. After a pull the service SHALL retry at 1,000 ms spacing up to `HINT_PULL_RETRIES` (3) times while the cursor is below the hint's `latestSeq`, and then stop.

#### Scenario: Burst of hints
- **WHEN** hints 124, 125 and 126 arrive within 100 ms and each pull takes 300 ms
- **THEN** at most 2 pulls SHALL run and the cursor SHALL reach 126

#### Scenario: Head leads the feed
- **WHEN** the hint says 130 and the master pages end at 128 for 3 retries
- **THEN** 1 pull plus 3 retries SHALL run at 1,000 ms spacing and then stop, and the log SHALL carry `hint_seq_not_reached`

### Requirement: LAN long-poll route
`GET /k9/v1/hint?afterSeq=<n>&waitSeconds=<w>` SHALL require the LAN authentication of P15, accept `afterSeq` an integer 0 or more and `waitSeconds` an integer 1 to 25 (default 25; 400 `INVALID_REQUEST` otherwise), answer 200 at once with a K9 hint when the branch cursor `latest_seq` is above `afterSeq`, otherwise wait and answer 200 with a hint when the cursor rises, or 204 at `waitSeconds`. At most 100 requests SHALL wait; the 101st SHALL be answered 429 with `Retry-After: 1`. Every answer SHALL carry `Cache-Control: no-store` and `X-Branch-Cloud-Link`.

#### Scenario: Immediate answer
- **WHEN** the branch cursor is 124 and a terminal asks with `afterSeq` 120
- **THEN** it SHALL receive 200 with a hint of `latestSeq` 124 within 100 ms

#### Scenario: Wait then release
- **WHEN** a terminal waits with `afterSeq` 124 and the branch applies a page that raises the cursor to 126 after 3 s
- **THEN** the terminal SHALL receive 200 with `latestSeq` 126, validating against `hint.v1.schema.json`, within 50 ms of the apply

#### Scenario: Timeout
- **WHEN** nothing changes for `waitSeconds` 2
- **THEN** the answer SHALL be 204 with no body after 2 seconds (fake clock)

#### Scenario: Release goes to every waiter
- **WHEN** 6 terminals wait and the cursor rises
- **THEN** all 6 SHALL receive the hint, each with its own `sentAt`, within 100 ms of the apply

#### Scenario: Only waiters below the new sequence
- **WHEN** one waiter has `afterSeq` 126 and the cursor rises to 126
- **THEN** it SHALL keep waiting

#### Scenario: Capacity
- **WHEN** 100 requests wait and a 101st arrives
- **THEN** the 101st SHALL receive 429 with `Retry-After: 1` and the 100 SHALL be unaffected

#### Scenario: Client abort frees the slot
- **WHEN** a waiting client disconnects
- **THEN** the waiter count SHALL drop by 1 and no write SHALL be attempted to the closed response

#### Scenario: Bad parameters
- **WHEN** `waitSeconds` is 0, 26 or `abc`, or `afterSeq` is `-1`
- **THEN** each SHALL be answered 400 `INVALID_REQUEST`

#### Scenario: Not authenticated
- **WHEN** the request has no proof
- **THEN** it SHALL be answered with the uniform 401 of P15 and SHALL not count as a waiter

### Requirement: Hint after apply, with the branch cursor
A hint released to the LAN SHALL be built with the vendored `buildHint` from the identity and the branch cursor `latest_seq` after the page was stored, SHALL be sent only after the transaction that stored the page committed, and SHALL NOT be sent on the receipt of a cloud hint.

#### Scenario: Not on receipt
- **WHEN** a cloud hint for 130 arrives while the master is slow (pull takes 2,000 ms)
- **THEN** the waiting terminal SHALL receive nothing until the page is stored and then a hint with the stored cursor

#### Scenario: Poll-driven rise releases too
- **WHEN** the poll (no hint) raises the cursor from 126 to 127
- **THEN** waiters SHALL be released with `latestSeq` 127

#### Scenario: Hint size
- **WHEN** a hint is built with the largest allowed values
- **THEN** it SHALL be at most 512 bytes and validate against the schema
