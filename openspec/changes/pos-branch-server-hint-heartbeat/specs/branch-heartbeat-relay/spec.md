# Capability: branch-heartbeat-relay

The branch server's own heartbeat, the LAN heartbeat route and the latest-only relay to the K9 ingest. Design D4. The ingest is a fake built on the K9 reference receiver rules; golden examples come from `vendor/k9`.

## ADDED Requirements

### Requirement: Own heartbeat
The branch server SHALL send a K9 heartbeat with `nodeType` `branch_server`, its identity ids, `connectivityState` `S0`, `feedCursor`, `queue`, `signingLevel` `N0`, `packageVersion`, `clockOffsetMs` and `sentAt`, with a new `messageId`, on the socket every `HEARTBEAT_INTERVAL_SECONDS` (default 10) and at once when the cursor changes, at most one per second. Every outgoing heartbeat SHALL be validated against the vendored schema and the 2,048-byte limit before sending. With no open socket it SHALL be posted to `K9_INGEST_URL/k9/v1/heartbeats` with the branch token. A heartbeat SHALL never be queued.

#### Scenario: Content validates
- **WHEN** the service builds a heartbeat with cursor 124 applied at `2030-01-01T00:00:00.000Z`, relay depth 3 and oldest age 14 s
- **THEN** the frame SHALL validate against `heartbeat.v1.schema.json`, carry `feedCursor.seq` 124, `queue.depth` 3, `queue.oldestAgeSeconds` 14, `signingLevel` `N0` and `connectivityState` `S0`

#### Scenario: Before the first page
- **WHEN** nothing was applied yet
- **THEN** `feedCursor` SHALL be `{seq: 0, schemaVersion: 1, appliedAt: null}` and the frame SHALL validate

#### Scenario: Interval and immediate send
- **WHEN** the clock runs 25 s with the cursor changing at 12 s
- **THEN** heartbeats SHALL be sent at 0, 10, 12 and 20 s (the change at 12 s is sent at once, the next periodic one stays at 20 s)

#### Scenario: Change inside the minimum interval
- **WHEN** the cursor changes at 10.0 s and again at 10.4 s
- **THEN** one heartbeat SHALL be sent at 10.0 s and one at 11.0 s carrying the latest state

#### Scenario: Invalid frame is not sent
- **WHEN** a test injects a `packageVersion` with a space into the heartbeat builder, bypassing the config loader (which refuses such a value at start)
- **THEN** no frame SHALL be sent and the failure counter SHALL increase

#### Scenario: HTTP fallback
- **WHEN** no socket is open and the interval elapses
- **THEN** one `POST /k9/v1/heartbeats` with the branch token SHALL be sent, and when it fails nothing SHALL be retried or queued

#### Scenario: Offset from the ack
- **WHEN** the ack `receivedAt` is 400 ms behind the branch clock at the midpoint of send and receive
- **THEN** the next heartbeat SHALL carry `clockOffsetMs` 400

### Requirement: LAN heartbeat route
`POST /k9/v1/heartbeats` SHALL require the LAN authentication of P15 and SHALL apply, in order: body size over 2,048 bytes answers 413 with a `heartbeat-rejected` `TOO_LARGE` before parsing; JSON or schema failure answers 422 `SCHEMA_INVALID` without echoing the body; an unsupported `schemaVersion` answers 426 `UNSUPPORTED_SCHEMA_VERSION` with `supportedVersions`; `tenantId`, `storeId`, `nodeId` or `nodeType` different from the caller answers 403 `CREDENTIAL_MISMATCH`; a second heartbeat from the same node within 1,000 ms answers 429 `TOO_FREQUENT` with `Retry-After: 1`; a `messageId` seen in the last 60 s answers 202 again without storing; otherwise the heartbeat is stored as the node's latest and the answer is 202 with a `heartbeat-ack`. Every answer SHALL carry `X-Branch-Cloud-Link`, and a 202 SHALL carry `X-K9-Clock-Basis`.

#### Scenario: Golden terminal heartbeat
- **WHEN** a terminal with matching claims posts `heartbeat-terminal.json`
- **THEN** the answer SHALL be 202 with a body that validates against `heartbeat-ack.v1.schema.json` and carries the same `messageId`

#### Scenario: Each rejection
- **WHEN** the route receives a 2,049-byte body, a body missing `queue`, `schemaVersion` 2, a heartbeat whose `storeId` differs from the token's, and two heartbeats 400 ms apart
- **THEN** the answers SHALL be 413, 422, 426, 403 and 202 then 429, each body validating against `heartbeat-rejected.v1.schema.json` (413, 422, 426, 403, 429), with no echo of the request body

#### Scenario: Duplicate message id
- **WHEN** the same heartbeat is posted twice 2 s apart
- **THEN** both answers SHALL be 202 and one entry SHALL exist for the node

#### Scenario: Branch token on the route
- **WHEN** a branch-server token calls the route
- **THEN** it SHALL be refused by the LAN chain

### Requirement: Clock basis of the terminal ack
The ack `receivedAt` SHALL be the branch clock minus the branch's own offset to the cloud and `X-K9-Clock-Basis` SHALL be `cloud-estimated` when that offset was measured at most 60 s ago; otherwise `receivedAt` SHALL be the branch clock and the header SHALL be `branch`.

#### Scenario: Estimated
- **WHEN** the branch offset is +400 ms (branch ahead) measured 20 s ago and the branch clock reads `2030-01-01T00:00:10.400Z`
- **THEN** `receivedAt` SHALL be `2030-01-01T00:00:10.000Z` and the header SHALL be `cloud-estimated`

#### Scenario: Unknown or old
- **WHEN** the offset is unknown, or was measured 61 s ago
- **THEN** the header SHALL be `branch` and `receivedAt` SHALL be the branch clock

### Requirement: Cloud link header
`X-Branch-Cloud-Link` SHALL be `up` when the last successful exchange with the cloud (ack, relay 200 or K4 200) is at most `CLOUD_LINK_FRESH_SECONDS` (30) old, and `down` otherwise.

#### Scenario: Up then down
- **WHEN** the last success was 29 s ago and later 31 s ago
- **THEN** the header SHALL be `up` and then `down`

### Requirement: Latest-only relay with the terminal's own token
`HeartbeatRelay` SHALL, every `HEARTBEAT_FLUSH_MS` (1,000), post to `K9_INGEST_URL/k9/v1/heartbeats:batch` with the branch token a body `{"heartbeats":[{"credential":"<terminal token>","heartbeat":{...}}]}` holding the stored heartbeat as received for each node whose entry is unsent, at most 30 s old and whose token has not expired, at most 100 entries and 102,400 bytes. A 202 SHALL mark the entries sent. A failed request SHALL leave entries as they are, and an entry older than 30 s SHALL be dropped. Tokens SHALL be kept in memory only and never logged.

#### Scenario: Latest per node
- **WHEN** a terminal sends 3 heartbeats within 2.5 s and one flush runs
- **THEN** one entry for that terminal SHALL be posted holding the third heartbeat unchanged

#### Scenario: Unsent entries only
- **WHEN** a flush runs twice with no new heartbeat
- **THEN** the second flush SHALL post nothing

#### Scenario: Expired token is dropped
- **WHEN** an entry's token expired 1 s ago
- **THEN** it SHALL not be posted and shall be removed

#### Scenario: Outage then recovery
- **WHEN** the ingest fails for 40 s while a terminal sends heartbeats every 10 s, and then recovers
- **THEN** the first successful batch SHALL hold only the latest heartbeat (not older than 30 s) of the terminal, never the 3 older ones

#### Scenario: Batch limits
- **WHEN** 150 terminals have unsent entries
- **THEN** the flush SHALL post 100 and the next flush the remaining 50

#### Scenario: Per-entry rejection is logged by code
- **WHEN** the ingest answers `UNAUTHENTICATED` for one entry
- **THEN** the log SHALL hold the node id and the code and no token, and the other entries SHALL be marked sent

#### Scenario: No token in logs or memory dumps of the log
- **WHEN** the log is scanned after a run with 3 terminals
- **THEN** it SHALL contain no token text and no heartbeat body

#### Scenario: Restart clears the map
- **WHEN** the process restarts
- **THEN** no heartbeat SHALL be sent for a terminal until it posts a new one
