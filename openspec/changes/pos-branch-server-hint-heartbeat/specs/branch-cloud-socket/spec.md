# Capability: branch-cloud-socket

The outbound WebSocket from the branch server to the gateway of P16. Design D2. Tests use a fake gateway built on the `ws` server class listening on an ephemeral loopback port inside the test, a fake clock and a fake token manager.

## ADDED Requirements

### Requirement: Outbound connection with the branch token
`CloudSocket` SHALL open `GATEWAY_WS_URL` with the subprotocol `k9.v1`, the header `Authorization: Bearer <token>` of the branch token manager, a handshake timeout of 10,000 ms, a maximum payload of 4,096 bytes and TLS verification at its defaults. It SHALL accept `wss:` URLs, and `ws:` only for loopback hosts when `ADAPTERS=local`.

#### Scenario: Handshake content
- **WHEN** the socket connects to the fake gateway
- **THEN** the gateway SHALL see the subprotocol `k9.v1`, the bearer token of the manager and no query string

#### Scenario: Plain ws refused
- **WHEN** `GATEWAY_WS_URL` is `ws://203.0.113.5/k9/v1/socket` with `ADAPTERS=dev`
- **THEN** the loader SHALL fail naming `GATEWAY_WS_URL`

#### Scenario: Certificate verification is not disabled
- **WHEN** the test greps `services/branch-server/src` for `rejectUnauthorized`
- **THEN** it SHALL find 0 matches

### Requirement: No inbound listener
The cloud socket modules SHALL NOT create a server, and the process SHALL have exactly one listening handle, the LAN port. The cloud SHALL have no way to open a connection to the node.

#### Scenario: Handles
- **WHEN** the socket connects to the in-process fake gateway and the test counts the `TCPServerWrap` entries of `process.getActiveResourcesInfo()` before and after the connection
- **THEN** the count SHALL be equal (the fake gateway is itself a listener of the test process, so the absolute number cannot be 1 there; the service adds none)

#### Scenario: Import rule
- **WHEN** the lint test reads `src/extensions/cloud-socket`
- **THEN** it SHALL find 0 uses of `createServer` and `listen`

#### Scenario: Only one port is exposed
- **WHEN** the test reads the `Dockerfile`
- **THEN** it SHALL find exactly 1 `EXPOSE` line, for the LAN port

### Requirement: Reconnect with jitter
After a close or an error the socket SHALL reconnect with full-jitter backoff (delay a random integer from 0 to `min(60000, 1000 x 2^(attempt-1))` ms), reset the attempt count after a connection stayed open for at least 30,000 ms, and never reconnect faster than the jitter allows.

#### Scenario: Ceilings
- **WHEN** the gateway refuses 8 attempts in a row and the random source returns its maximum
- **THEN** the delays SHALL be 1,000, 2,000, 4,000, 8,000, 16,000, 32,000, 60,000 and 60,000 ms

#### Scenario: Reset after a stable connection
- **WHEN** a connection stays open 31 s and then closes
- **THEN** the next delay ceiling SHALL be 1,000 ms

#### Scenario: Short connection does not reset
- **WHEN** a connection stays open 5 s after 3 failed attempts and then closes
- **THEN** the next ceiling SHALL be 8,000 ms

### Requirement: Rotation before the token expires
The socket SHALL open a second connection at `exp - 60 s` of the token in use with the latest token, close the old connection when the new one is open, and keep the old one when the new one cannot open within 10,000 ms. At no time SHALL the node be left with no open connection because of a rotation that can succeed.

#### Scenario: Make before break
- **WHEN** a token with `exp` 600 s after connect is in use and the clock reaches 540 s
- **THEN** a second connection SHALL open with the token renewed at 480 s, and the first SHALL close only after the second is open

#### Scenario: New connection fails
- **WHEN** the second connection cannot open for 10,000 ms
- **THEN** the old connection SHALL stay open until the gateway closes it at `exp`, and the next attempt SHALL follow the reconnect backoff

#### Scenario: Gateway closes at expiry
- **WHEN** the gateway closes the only connection at `exp`
- **THEN** the socket SHALL reconnect with the renewed token on the backoff schedule (first ceiling 1,000 ms)

### Requirement: Frame handling and liveness
The socket SHALL accept text frames only, SHALL drop a frame over 4,096 bytes or not valid JSON and close the connection with code 1009 or 1003, and SHALL hand `hint` frames to the hint service, `heartbeat-ack` frames to the heartbeat service and `heartbeat-rejected` frames to the log (code only). It SHALL terminate and reopen a connection that received no frame for `3 x HEARTBEAT_INTERVAL_SECONDS + 5` seconds, and SHALL send a protocol ping every 60 s with a pong timeout of 10 s.

#### Scenario: Silent connection
- **WHEN** the gateway sends nothing for 36 s with the default interval of 10 s
- **THEN** the socket SHALL be terminated and reopened

#### Scenario: Ping without pong
- **WHEN** a ping gets no pong within 10 s
- **THEN** the connection SHALL be terminated and reopened

#### Scenario: Oversize frame
- **WHEN** the gateway sends a frame of 4,097 bytes
- **THEN** the connection SHALL close with code 1009 and the frame SHALL not be parsed

#### Scenario: Rejected frame logged by code only
- **WHEN** a `heartbeat-rejected` frame with code `TOO_FREQUENT` arrives
- **THEN** the log SHALL hold the code and no other frame content

### Requirement: Work continues with the socket down
While no connection is open the K4 poll SHALL continue, the branch heartbeat SHALL be sent by HTTP, and the LAN API SHALL be unaffected.

#### Scenario: Gateway unreachable for a minute
- **WHEN** the gateway refuses every connection for 60 s
- **THEN** the K4 poll SHALL have run every 5 s, the HTTP heartbeat every 10 s, and a LAN request SHALL have been answered normally
