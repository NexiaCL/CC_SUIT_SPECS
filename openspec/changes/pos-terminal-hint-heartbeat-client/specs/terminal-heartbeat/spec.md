# Capability: terminal-heartbeat

The terminal's K9 heartbeat: content, schedule, routes, states, outage state and clock offset. Design D4 to D6. Fake ports, fake clock, vendored examples.

## ADDED Requirements

### Requirement: Heartbeat content validates
The builder SHALL produce a K9 `heartbeat` with a new `messageId` uuid, `nodeId` equal to the terminal id, the tenant and store of the identity, `nodeType` `terminal`, `connectivityState`, `feedCursor`, `queue`, `signingLevel`, `packageVersion`, `clockOffsetMs` and `sentAt`, and SHALL validate it and its size (at most 2,048 bytes) before sending. An invalid frame SHALL not be sent and SHALL be counted.

#### Scenario: Cursor from the applied sequence
- **WHEN** `FeedPuller.appliedCursor()` is implemented over `ReplicaRepository.getCursorState()` returning a state with `appliedSeq` 123, and over a store whose `getCursorState()` is null
- **THEN** the first SHALL give `seq` 123 and the second SHALL give null, so the heartbeat carries `feedCursor.seq` 0 and the hint comparison uses 0 (amendment A-3)

#### Scenario: Matches the golden example shape
- **WHEN** the builder runs with the cursor `{seq: 123, schemaVersion: 1, appliedAt: 2026-12-03T10:00:00Z}`, queue `{depth: 2, oldestAgeSeconds: 14}`, level `N0`, version `1.4.2`, offset 120 and state `S0`
- **THEN** the result SHALL equal `heartbeat-terminal.json` except `messageId` and `sentAt`, and validate against the schema

#### Scenario: Nothing applied yet
- **WHEN** `appliedCursor()` returns null
- **THEN** `feedCursor` SHALL be `{seq: 0, schemaVersion: 1, appliedAt: null}` and the frame SHALL validate

#### Scenario: Queue figures
- **WHEN** the queue has 3 pending, 1 in flight, 4 awaiting the cloud and 2 quarantined entries, and the oldest pending is 30 s old and the oldest awaiting entry is 90 s old
- **THEN** `depth` SHALL be 8 (pending, in flight and awaiting the cloud; quarantined entries are not counted) and `oldestAgeSeconds` SHALL be 90

#### Scenario: Invalid frame is dropped
- **WHEN** a test injects `packageVersion` `1.4 2`
- **THEN** no frame SHALL be sent and the invalid counter SHALL increase

#### Scenario: No private data
- **WHEN** the privacy scan runs over a built heartbeat
- **THEN** it SHALL find no token, credential, sale, price, user or name member

### Requirement: Schedule
A heartbeat SHALL be sent every `HEARTBEAT_INTERVAL_SECONDS` (default 10, accepted 5 to 60) with a jitter of plus or minus 10 percent, at once when the applied cursor changes, and at once when the connectivity state changes, never more than once per second, and the latest state SHALL win when several triggers fall inside one second. A failed send SHALL be dropped and never queued.

#### Scenario: Periodic and immediate
- **WHEN** the clock runs 25 s with the random jitter at 0 and the cursor changes at 12 s
- **THEN** heartbeats SHALL be sent at 0, 10, 12 and 20 s

#### Scenario: One per second
- **WHEN** the cursor changes at 10.0 s and again at 10.4 s
- **THEN** one heartbeat SHALL be sent at 10.0 s and one at 11.0 s carrying the second state

#### Scenario: Jitter bounds
- **WHEN** the random source returns 0 and 1
- **THEN** the interval SHALL be 9,000 ms and 11,000 ms

#### Scenario: Failed send is not queued
- **WHEN** a send fails at 10 s and the next trigger comes at 20 s
- **THEN** exactly 1 heartbeat SHALL be sent at 20 s and it SHALL carry the state of 20 s

#### Scenario: Interval range
- **WHEN** the setting is 4 or 61
- **THEN** the client SHALL refuse it naming `HEARTBEAT_INTERVAL_SECONDS`

### Requirement: Routes
In LAN mode the heartbeat SHALL be posted to `{lanBaseUrl}/k9/v1/heartbeats` through `LanFetch` (P04 `createLanFetch`; the client sets no proof header); when the LAN request fails and `cloudOk` is possible it SHALL be posted to `{ingestUrl}/k9/v1/heartbeats` with `Authorization: Bearer <token>` (state S2). In direct mode it SHALL be sent as a frame on the socket, or by HTTP to the ingest when no socket is open. Answers: 202 ack; 413, 422, 403 logged by code; 426 sets `updateRequired` and stops sending; 429 waits `Retry-After`; 401 refreshes the token once and then backs off 30 s.

#### Scenario: LAN ack
- **WHEN** the branch server answers 202 with an ack of the same `messageId`
- **THEN** `lanOk` SHALL be true and the offset SHALL be recorded

#### Scenario: Branch server down
- **WHEN** the LAN request fails and the ingest answers 202
- **THEN** the state SHALL become S2 and the next heartbeat SHALL carry `S2`

#### Scenario: Version too old
- **WHEN** the answer is 426 with `supportedVersions [2]`
- **THEN** `updateRequired` SHALL be true and no further heartbeat SHALL be sent in this run

#### Scenario: Rate limit
- **WHEN** the answer is 429 with `Retry-After: 2`
- **THEN** the next send SHALL be at least 2,000 ms later

#### Scenario: Unauthorised
- **WHEN** the answer is 401, the token is refreshed, and the retry answers 202
- **THEN** exactly 2 requests SHALL be made; when the retry also fails with 401 the client SHALL back off 30 s

#### Scenario: Direct mode with a socket
- **WHEN** the socket is open and the interval elapses
- **THEN** one frame SHALL be sent and no HTTP request SHALL be made

#### Scenario: Direct mode without a socket
- **WHEN** no socket is open
- **THEN** one `POST /k9/v1/heartbeats` with the bearer token SHALL be made

### Requirement: Connectivity state table
The client SHALL derive the state from `hasLanServer`, `lanOk` (an authenticated reply from the branch server within 30 s), `cloudLink` (the last `X-Branch-Cloud-Link`) and `cloudOk` (an authenticated cloud reply within 30 s) as in design D5.

#### Scenario: The six states
- **WHEN** the inputs are (LAN server, lanOk, link up), (LAN server, lanOk, link down), (LAN server, no lanOk, cloudOk), (LAN server, neither), (no LAN server, cloudOk), (no LAN server, no cloudOk)
- **THEN** the states SHALL be S0, S1, S2, S3, S4, S5 in that order

#### Scenario: Unknown link counts as down
- **WHEN** the LAN is ok and no `X-Branch-Cloud-Link` header was ever seen
- **THEN** the state SHALL be S1

#### Scenario: Freshness window
- **WHEN** the last LAN reply was 29 s ago and later 31 s ago
- **THEN** `lanOk` SHALL be true and then false

### Requirement: Outage state is reported once after recovery
When every path failed for at least one heartbeat interval, the worst state seen (S3 or S5, else S1) SHALL be carried by the first heartbeat delivered after recovery, once, and the current state SHALL be carried afterwards.

#### Scenario: S3 known after recovery
- **WHEN** both the LAN server and the cloud are unreachable for 35 s and then the LAN server answers
- **THEN** the first delivered heartbeat SHALL carry `S3` and the next `S0`

#### Scenario: Short blip
- **WHEN** a single heartbeat fails (under one interval of failure)
- **THEN** no outage state SHALL be carried

### Requirement: Clock offset
The offset SHALL be `(sendLocalMs + receiveLocalMs) / 2 - ack.receivedAt` rounded to a millisecond, kept for 120 s and sent only when the basis is cloud (direct ack, socket ack, or LAN ack with `X-K9-Clock-Basis: cloud-estimated`); otherwise, with no ack yet, or beyond plus or minus 86,400,000 ms, it SHALL be `null`.

#### Scenario: Computation
- **WHEN** the heartbeat was sent at local 10,000 ms, the ack arrived at local 10,100 ms and carries `receivedAt` equal to local 9,650 ms
- **THEN** the offset SHALL be 400

#### Scenario: Branch basis
- **WHEN** the LAN ack carries `X-K9-Clock-Basis: branch`
- **THEN** the next heartbeat SHALL carry `clockOffsetMs` null

#### Scenario: Expiry of the sample
- **WHEN** 121 s pass since the last ack
- **THEN** `clockOffsetMs` SHALL be null

#### Scenario: Out of range
- **WHEN** the computed offset is 86,400,001
- **THEN** the value SHALL be null

### Requirement: Connectivity changes are written to the event log
On every change of the derived connectivity state the client SHALL append one local event-log entry through the `EventLog` port with type `CONNECTIVITY_CHANGED`, the time of the change and the closed payload `{from, to}` (each one of `S0` to `S5`), not chained and never uploaded (S-1 pass decision: P19 reads these entries for the offline periods). The first derivation after start SHALL write nothing. A failed append SHALL be counted and SHALL NOT delay a heartbeat or change the state.

#### Scenario: One entry per change
- **WHEN** the state goes S0, S1, S1, S0 over 100 s (fake clock)
- **THEN** exactly 2 entries SHALL be appended with payloads `{"from":"S0","to":"S1"}` and `{"from":"S1","to":"S0"}` and the times of the changes

#### Scenario: First derivation is not a change
- **WHEN** the client starts and derives S2 for the first time
- **THEN** no entry SHALL be appended, and the next change S2 to S0 SHALL append `{"from":"S2","to":"S0"}`

#### Scenario: Entry is local only
- **WHEN** an entry is appended
- **THEN** it SHALL have `chained` false, the upload queue SHALL hold 0 new entries and the payload SHALL hold no member other than `from` and `to`

#### Scenario: Append failure
- **WHEN** the `EventLog` port throws on a change
- **THEN** the heartbeat for that change SHALL still be sent, the state SHALL be reported, and the failure counter SHALL be 1

#### Scenario: Outage state is not an entry
- **WHEN** a heartbeat after an outage carries the worst state `S3` once
- **THEN** no entry SHALL be written for that carried value, only for real changes of the derived state
