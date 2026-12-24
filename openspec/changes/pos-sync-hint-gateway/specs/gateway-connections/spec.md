# Capability: gateway-connections

Connect, authenticate, register, limit, expire and disconnect WebSocket connections. Design D1 to D3. Tests call the route handlers with API Gateway WebSocket event fixtures and a recording `ConnectionSender`; tokens come from `signTestToken` and the E1 golden tokens.

## ADDED Requirements

### Requirement: Token authentication at connect
`$connect` SHALL accept a K2 device access token from `Authorization: Bearer <token>` or from a `Sec-WebSocket-Protocol` list that contains `k9.v1` and `bearer.<token>`, SHALL verify it with `verifyDeviceToken` (no expiry grace), SHALL accept `node_type` `terminal` and `branch_server` only, and SHALL answer every authentication failure with status 401 and an empty body. A token in the query string SHALL be ignored. A token longer than 4,096 characters SHALL be refused without parsing.

#### Scenario: Header form
- **WHEN** a branch-server token is sent in `Authorization`
- **THEN** the answer SHALL be 200 and one row SHALL exist in `gateway_connection` with the node, store and `token_exp` of the token

#### Scenario: Subprotocol form
- **WHEN** the protocol list is `k9.v1, bearer.<terminal token>`
- **THEN** the answer SHALL be 200 with the header `Sec-WebSocket-Protocol: k9.v1` and the response SHALL NOT contain the token

#### Scenario: Token in the query string
- **WHEN** the only token is in `?access_token=<token>`
- **THEN** the answer SHALL be 401 and no row SHALL exist

#### Scenario: Uniform refusals
- **WHEN** the 12 golden tokens of E1 are used at their `verifyAt` times
- **THEN** only entries 1 (`terminal-valid`) and 2 (`branch-server-valid`) SHALL be accepted, the other 10 SHALL answer 401 with the same empty body and headers, and a user token (no `node_type`) SHALL be refused

#### Scenario: Oversized token
- **WHEN** the token has 4,097 characters
- **THEN** the answer SHALL be 401 and the verifier SHALL not be called

### Requirement: Origin rule
A `$connect` with an `Origin` header SHALL be accepted only when the origin is in `GATEWAY_ALLOWED_ORIGINS`; a request without `Origin` SHALL not be checked. With an empty list every browser origin SHALL be refused with 403.

#### Scenario: Allowed and refused origins
- **WHEN** the list is `https://pos.example` and requests carry `https://pos.example`, `https://evil.example` and no origin, each with a valid token
- **THEN** the answers SHALL be 200, 403 and 200 in that order

#### Scenario: Empty list
- **WHEN** the list is empty and a request carries any `Origin`
- **THEN** the answer SHALL be 403

### Requirement: Registry rows and limits
Each accepted connection SHALL insert one `gateway_connection` row in `withTenant` of the token's tenant with `state` `OPEN` and `sealed_token`. A node (tenant and node id) SHALL have at most `MAX_CONNECTIONS_PER_NODE` (2) open connections: a third connection SHALL succeed and the oldest connection of that node SHALL be closed and its row deleted. A store SHALL have at most `MAX_CONNECTIONS_PER_STORE` (100) open connections: above that the new connection SHALL succeed and the oldest open connection of the store SHALL be closed and its row deleted, so a store never holds more than the cap and a reconnecting node is never refused by a full store.

#### Scenario: Make before break
- **WHEN** a node connects 3 times
- **THEN** after the third connect 2 rows SHALL be open, the first connection SHALL have been closed through the sender, and the node SHALL never have had fewer than 1 open connection

#### Scenario: Store cap
- **WHEN** 100 connections of a store are open (cap lowered to 3 in the unit test) and another node of the store connects
- **THEN** the answer SHALL be 101 (accepted), the oldest connection of the store SHALL be closed through the sender and its row deleted, and the store SHALL keep 100 open rows

#### Scenario: Two tenants, same ids
- **WHEN** tenant A and tenant B each connect a node with the same node id and store id values
- **THEN** each SHALL have its own row and neither SHALL count towards the other's caps

### Requirement: Disconnect and expiry
`$disconnect` SHALL delete the row found by `gateway_connection_tenant`; an unknown connection id SHALL be a no-op. The sweeper SHALL close and delete connections whose `token_exp` has passed, sending first a `heartbeat-rejected` frame with `UNAUTHENTICATED`.

#### Scenario: Disconnect
- **WHEN** `$disconnect` arrives for an open connection
- **THEN** the row SHALL be deleted

#### Scenario: Unknown disconnect
- **WHEN** `$disconnect` arrives for an id with no row
- **THEN** the handler SHALL answer 200 and write nothing

#### Scenario: Expiry sweep
- **WHEN** the clock passes `token_exp` of 3 of 5 connections and the sweeper runs
- **THEN** 3 frames `heartbeat-rejected` `UNAUTHENTICATED` SHALL be sent, the 3 connections SHALL be closed and their rows deleted, and 2 rows SHALL remain

### Requirement: Hint on connect
After a successful `$connect` response the gateway SHALL send the current hint of the store when the master head can be read within 800 ms, and SHALL send nothing otherwise.

#### Scenario: Reconnect gets the current sequence
- **WHEN** the head of the store is 124 and a node connects
- **THEN** the node SHALL receive one `hint` frame with `latestSeq` 124 within 1,000 ms of the connect

#### Scenario: Master down at connect
- **WHEN** the head request times out
- **THEN** the connect SHALL still succeed and no hint SHALL be sent

### Requirement: No secret in logs, tables or errors
Logs, error answers and access logs SHALL NOT contain a token, an `Authorization` or `Sec-WebSocket-Protocol` header value, or a sealed token.

#### Scenario: Scan after the connect cases
- **WHEN** the connect scenarios run with a log capture and the tables are dumped
- **THEN** the token text SHALL appear 0 times in the log and in any column (the sealed column holds ciphertext)

#### Scenario: Access log format
- **WHEN** a test reads the access log format of `serverless.yml`
- **THEN** it SHALL contain only `requestId`, `routeKey`, `status`, `connectionId` and `ip` fields and no header, query or body variable
