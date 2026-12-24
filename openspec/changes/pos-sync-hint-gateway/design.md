# Design: POS sync hint gateway (P16)

Sources: `docs/pos-platform/02-technical-architecture.md` sections 6.4 (hint channel, pull not push), 6.9 (heartbeat never buffered), 6.12 (20 second budget, step 1 and 2); `architecture.md` D-5 (socket protocol: WebSocket, one JSON K9 frame per message, API Gateway WebSocket API with a Lambda per route, registry in PostgreSQL), "Placement decisions" (hint gateway in POS); K9 `README.md`; frozen inputs of `proposal.md`. No tax or SII statement is made.

## Context

K9 fixes the messages and says the node opens one outbound connection, the cloud never opens one, a hint carries only `latestSeq`, a lost hint is harmless, and heartbeats are never buffered. It leaves the protocol open (OQ-K3). `architecture.md` D-5 picks WebSocket on API Gateway with Lambda routes and says the gateway polls the master's head every second for stores with an open connection.

## Goals / Non-goals

Goals: hint delivered within step 1 plus step 2 of the budget (2 s + 2 s) when the master and the connection are healthy; heartbeats forwarded with the node's own identity; tenant isolation of the registry; no secret in logs; behaviour defined when the master, the ingest or the connection fails.
Non-goals: the node side (P17, P18), a K4 data push, a post-commit notice from the master (OQ-P2-3 later), a managed broker, real deployment.

## D1. Protocol (answers OQ-K3 for the cloud end)

| Item | Decision |
|---|---|
| Transport | WebSocket on an API Gateway WebSocket API, text frames, one JSON K9 message per frame |
| Path and subprotocol | `/k9/v1/socket`, subprotocol `k9.v1` (the same path and subprotocol are used by every node client) |
| Upward frames | `heartbeat` only, at most 2,048 bytes |
| Downward frames | `hint` (at most 512 bytes), `heartbeat-ack`, `heartbeat-rejected` |
| Authentication | K2 device access token at `$connect`: `Authorization: Bearer <token>` (clients that can set headers, such as the branch server's `ws` client) or the subprotocol list `k9.v1, bearer.<token>` (browser and Capacitor clients that cannot set headers; the token alphabet `A-Za-z0-9-_.` is valid in a subprotocol). The response echoes `Sec-WebSocket-Protocol: k9.v1` only. The token is never accepted in the query string (it would reach access logs). UNCONFIRMED on API Gateway: PoC-9 and the spike task decide (OQ-P16-3); until then a terminal falls back to the HTTP heartbeat and polling |
| Connection lifetime | At most the token's `exp` (K2 lifetime 600 s by default, 300 to 900): the gateway closes the connection at `exp`; the node reconnects with a fresh token, make-before-break (two connections per node may overlap) |
| Roles allowed | `node_type` `terminal` or `branch_server`; any other token is refused |
| Origin | A request with an `Origin` header must match `GATEWAY_ALLOWED_ORIGINS` (comma list, empty list refuses every browser origin); a request with no `Origin` (a server client) passes |
| Limits | 2 open connections per `(tenant, node)`, 100 per store (configuration `MAX_CONNECTIONS_PER_NODE`, `MAX_CONNECTIONS_PER_STORE`); the third connection of a node closes its oldest, and a connection above the store cap closes the oldest of the store (never a 503) |

The management API's `DeleteConnection` carries no close code. Before closing for an expired token the gateway sends a `heartbeat-rejected` frame with `UNAUTHENTICATED`; a node treats any close as "reconnect with a fresh token".

## D2. Registry and platform-scoped reads (finding F-3)

Tables in `pos_gateway` (`db/changelog/core/`, files 0001 to 0099, tenant template with forced RLS for the first two):

| Table | Columns | Notes |
|---|---|---|
| `gateway_connection` | `tenant_id`, `connection_id` text (API Gateway id, at most 64 characters), `store_id`, `node_id`, `node_type`, `token_exp` timestamptz, `sealed_token` bytea, `connected_at`, `last_frame_at` null, `state` (`OPEN`, `CLOSING`) | pk `(tenant_id, connection_id)`; unique `(connection_id)`; index `(tenant_id, store_id, state)` |
| `gateway_store_hint` | `tenant_id`, `store_id`, `last_hint_seq` bigint >= 0, `updated_at` | pk `(tenant_id, store_id)`; written only when the sequence rises |
| `gateway_poller_lease` | `name` text pk, `holder` text, `expires_at` | not tenant data; one row `hint-poller`; registered in the harness as a platform singleton |

Three `SECURITY DEFINER` functions owned by `pos_migrator` with `SET search_path = pg_catalog, public, pg_temp` (pg_temp last: otherwise a temporary table shadows a real one), `REVOKE ALL ... FROM PUBLIC`, `GRANT EXECUTE` to `pos_gateway_app`:
`gateway_open_stores(limit int)` returns `(tenant_id, store_id)` pairs with at least one `OPEN` connection, least recently polled first; `gateway_connection_tenant(connection_id text)` returns the tenant of a connection (the `$default` and `$disconnect` events carry only the connection id); `gateway_expired_connections(now timestamptz, limit int)` returns `(tenant_id, connection_id)` with `token_exp < now`. They return identifiers only. All other access goes through `withTenant`. The harness registers the three functions as the platform-scoped reads.

Token at rest (finding F-5): the gateway must forward heartbeats with the node's own token because the K9 ingest accepts device tokens only (E1 D10) and a Lambda route handler is stateless. `sealed_token` holds the token sealed with AES-256-GCM: key `GATEWAY_TOKEN_SEAL_KEY` (32 bytes, base64, from SSM), a random 12-byte nonce, additional data `tenantId|connectionId`, stored as `nonce || ciphertext || tag`. The row is deleted at disconnect and by the sweeper at `token_exp`, so a token lives at most its own lifetime (600 s by default) in the database. A test proves the plain token text never appears in a table, a log line or an error.

## D3. Connect, disconnect, default route

`$connect`: (1) origin rule, (2) extract token (header, else subprotocol), at most 4,096 characters, (3) `verifyDeviceToken` (no grace), (4) connection caps, (5) insert the row with `withTenant(tenant)`, (6) answer 200 with the subprotocol header when it was used, (7) after the response, send the current hint of the store (reads the head once; a master failure sends nothing). UNCONFIRMED: API Gateway accepts no send to a connection before `$connect` returns, so the Lambda route closes the evicted connections only and the local server sends the hint. Every failure answers 401 with an empty body (one answer for all reasons) except the origin rule (403) and the caps (429 is not available on `$connect`; the oldest connection is closed instead, so the connect succeeds). No log line holds a header value.
`$disconnect`: tenant by `gateway_connection_tenant`, delete the row; unknown id is a no-op.
`$default` (frame): tenant by the function, row lookup, then the heartbeat rules of D5.

## D4. Hint source (D-5, OQ-P2-3, finding F-1)

The poller is the Lambda `hintPoller`, scheduled `rate(1 minute)` (API Gateway and EventBridge have a one-minute floor, so the function loops inside one invocation). It runs for 62 seconds (function timeout 75 s, `reservedConcurrency: 2`) and holds the lease row `hint-poller` (TTL 5 s, renewed every tick). A new invocation that finds the lease held waits, retrying every 200 ms for up to 5 s, so it takes over when the previous one ends at 62 s (the two overlap by 2 s) and there is no gap; if an invocation dies the lease expires after at most 5 s (worst gap 5 s, stated). One tick per second:
1. every 5 ticks (and at start): `gateway_open_stores(500)`; keep the list in memory.
2. for each store, with at most 20 requests in flight: `GET {MASTER_FEED_URL}/feed/v1/tenants/{tenantId}/stores/{storeId}/head` with header `x-service-key` (`FEED_SERVICE_KEY`) and a timeout of 800 ms.
3. if `latestSeq` is above the in-memory `last_hint_seq` of the store (loaded from `gateway_store_hint` at start): build the hint with the vendored `buildHint`, check `checkHintSize`, send it to every `OPEN` connection of the store (`withTenant`, at most 10 concurrent `postToConnection` calls), then raise `last_hint_seq` in the table.
4. every 5 ticks: close connections returned by `gateway_expired_connections`.
A gone connection (HTTP 410 from the management API) is deleted. A hint is sent at most once per store per rise; a node that missed it is covered by its poll (K9: a lost hint is harmless).
Budget arithmetic (labelled placeholders until the P23 measurement): worst case from master commit to the hint being issued is one tick (1,000 ms) plus the head request (800 ms timeout) = 1,800 ms, inside the 2,000 ms of step 1 of doc 3 section 6.12; delivery to the socket is step 2 (2,000 ms), asserted in tests as at most 200 ms of gateway time for a store with 6 connections and a sender with 100 ms latency (10 concurrent sends, so 100 ms plus overhead).
Cost per store (OQ-P16-4): one head request per second per store with an open connection. The reference sizing of 4 stores gives 4 requests per second; 1,000 stores would give 1,000 per second against the master, which is the limit of this design and the reason OQ-P2-3 keeps a post-commit notice as the later replacement. The head of the master reads one indexed row per scope.
**Finding F-9 (build).** The open-store list is read every 5 ticks, so a store whose first connection arrives just after a refresh is polled up to 5 s later (the hint on connect covers the head at connect time, and a node polls anyway). The local server refreshes every tick. A shorter interval or a notice from `$connect` is the later fix.
A master that fails 5 ticks in a row is logged once as `hint_source_down` and again as `hint_source_up` at the next success; nodes poll meanwhile.

## D5. Heartbeat frames (K9 relay rules)

For a frame on `$default`: (1) frame size over 2,048 bytes: send `heartbeat-rejected` `TOO_LARGE` (messageId null) and stop (checked before parsing); (2) rate: `UPDATE gateway_connection SET last_frame_at = $now WHERE ... AND (last_frame_at IS NULL OR last_frame_at <= $now - interval '1 second')`; zero rows gives `TOO_FREQUENT` and no call to the ingest; (3) token not expired (`token_exp > now`), else `UNAUTHENTICATED` and close; (4) forward: `POST {K9_INGEST_URL}/k9/v1/heartbeats` with `Authorization: Bearer <unsealed token>`, `Content-Type: application/json`, the frame text unchanged, timeout 3,000 ms; (5) answer: 202 body (a `heartbeat-ack`) or a 4xx body (a `heartbeat-rejected`) is sent back as one frame, unchanged; a 5xx, a timeout or a network error sends nothing and increments a counter (an old status is not a status, K9). A frame of any other `type` gets `heartbeat-rejected` `SCHEMA_INVALID`. The gateway never parses a heartbeat beyond `type` and `messageId` (to build its own rejections), so schema validation and scope checks (`CREDENTIAL_MISMATCH`) stay in the ingest, which is the owner of K9 rules.

## D6. Serverless and local run

`services/gateway/serverless.yml`: `frameworkVersion: '3'`, `runtime: nodejs22.x`, `websocketsApiName`, `websocketsApiRouteSelectionExpression: $request.body.action`; functions `connect` (`websocket: $connect`), `disconnect` (`websocket: $disconnect`), `frame` (`websocket: $default`), `hintPoller` (`schedule: rate(1 minute)`); per-stage params files (no `${ssm:}` in a file that is loaded for the `local` stage), `package.patterns` allow-list `dist/src/**`, access logging for the WebSocket stage with a format limited to request id, route key, status, connection id and source IP (no headers, no query), `serverless package` without credentials. `src/local/server.ts`: `ws` server on `127.0.0.1:${GATEWAY_PORT:-3301}` at `/k9/v1/socket` that calls the same handler functions through an in-process `ConnectionSender`, with `ADAPTERS=local`, and the poller runs in the same process (one tick per second, no lease needed locally because one process runs). The API Gateway management adapter implements `ConnectionSender` (`send`, `close`) over `@aws-sdk/client-apigatewaymanagementapi` and is exercised with a stub client only.
Vendored K9 code is imported through one file `src/k9.ts` that re-exports `buildHint`, `checkHintSize`, `DEFAULT_WIRE_LIMITS` and the types from `../../../vendor/k9/src/fleet-contract` (finding F-7), so the relative path exists in one place and `vendor/**` is never edited.

## D7. Findings: needed but not in a frozen input

Resolved by S-1 amendment A-20: the former F-9 (K2 fixtures). Tests read `vendor/k2/`, copied from ADMIN `contracts/k2` by the orchestrator at the end of wave 0 (gate W0); lanes never create it. `signTestToken` of `cloud-kit` covers claims the fixtures do not hold. The numbers F-1 to F-8 are kept.

| # | Finding | Resolution |
|---|---|---|
| F-1 | Scheduled functions run at most once a minute; the head must be read every second. | D4 loop inside one invocation with a lease (OQ-P16-1). A Fargate task or the master notice (OQ-P2-3) are the alternatives. |
| F-2 | A browser WebSocket cannot set `Authorization`; the terminal without a branch server is a browser or WebView client. | D1 subprotocol form, UNCONFIRMED on API Gateway, fallback is the HTTP heartbeat and poll (P18). |
| F-3 | Forced RLS hides rows from the poller and from `$default` events that carry no tenant. | D2 platform-scoped definer functions returning identifiers only. |
| F-4 | The head route of the master needs `x-service-key`; the key is not defined in any S-1 change. | `FEED_SERVICE_KEY` from SSM, named after `../CC_SUIT_MAESTRA/src/config/index.ts:36`; the orchestrator provisions the same value in both stages. |
| F-5 | The ingest accepts device tokens only and the route handler has no memory. | D2 sealed token with the node's own token. |
| F-6 | The K9 README leaves the protocol open (OQ-K3). | D1 chooses it; the K9 owner may record it in the README (a documentation edit in TENANT_ADMIN, not a contract change). |
| F-7 | `vendor/**` import path from a service. | D6 single re-export file. |
| F-8 | `cloud-kit` is built by P12. | Lane order; stated in `proposal.md`. |

## Open questions (defaults used)

| Id | Question | Default taken |
|---|---|---|
| OQ-P16-1 | Sub-minute poller on Lambda | 62 s loop with a 5 s lease, reserved concurrency 2 |
| OQ-P16-2 | Where the node token lives for forwarding | Sealed in the registry for at most its lifetime |
| OQ-P16-3 | Browser socket authentication | Subprotocol `bearer.<token>`, to be proven by the spike |
| OQ-P16-4 | Cost of one head request per store per second | Accepted at the reference size; replaced by a notice at scale (OQ-P2-3) |
| OQ-P16-5 | Connection limits | 2 per node, 100 per store |

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Lease handover fails | Up to 5 s without hints | Overlapping invocations, lease wait, nodes poll |
| Seal key leak | Tokens readable for at most 600 s each | SSM, rotation by deploying a new key (existing rows expire within the token lifetime), tokens are short and device-bound |
| A flood of connects | Registry growth | Caps per node and per store; API Gateway throttling; sweeper deletes expired rows |
| Hint storm after a bulk price import | One hint per store per tick at most | The rise rule sends the latest `latestSeq` once per tick, never one per change |
| Wrong store reached by a hint | Information disclosure | A hint holds tenant, store and a sequence only; the registry lookup is per tenant and store; test with two tenants |

## Differences found by the build (closing session of 2026-12-23)

Found while closing the change (sections 7 to 11); none touches a frozen contract (`vendor/k2`, `vendor/k9`, `contracts/**`).

| # | Difference | Resolution |
|---|---|---|
| B-1 | The requirement "Registry rows and limits" and the scenario "Store cap" say a new connection above the store cap is refused with 503 and no row is added. The registry built in task 3.3 does the opposite: `register` inserts the row and evicts the oldest connection of the store, so the new node connects (200) and the oldest is closed; `ConnectResponse` has no 503. The real run with `MAX_CONNECTIONS_PER_STORE=3` confirmed it (node 4 got 101, node 1 was closed, 3 rows). The contract test `with the store cap lowered to 3 the fourth node closes the oldest connection of the store` encodes the built behaviour | DECIDED 2026-12-23 by the user: option A (the spec follows the built behaviour). The requirement and the scenario "Store cap" in `specs/gateway-connections/spec.md` now say the oldest connection of the store is closed and the new one accepted; no code change. Options as recorded by the builder: Option A (keep the built behaviour): reword the requirement and the scenario to "the oldest connection of the store is closed"; the node's make-before-break still works at a full store and a flood is bounded by the per-node cap of 2. Option B (follow the text): `register` refuses when the store holds `perStore` rows after the node's own eviction and `connect` answers 503; a node with one open connection cannot reopen while its store is full. Recommendation: A, taken |
| B-2 | The first connection of a store receives the hint twice: the one sent after `$connect` and the first push of the poller (the store has no persisted hint yet, so the head counts as a rise). Seen in the real run (`hint:124` twice for the first node, once for the second) | none: a hint is idempotent (K9: a node that already has the sequence does nothing). Noted for the node clients |
| B-3 | The mutation spot check (7.3) found a rule no test pinned: the store filter of `openConnections` (a hint reaching the connections of another store of the same tenant, the "Wrong store reached by a hint" risk); tests used one store per tenant | a test in the shared store contract (memory and PostgreSQL) |
| B-4 | `services/gateway/README.md` was the skeleton stub and `services/gateway/CLAUDE.md` did not exist | both written (tasks 11.1 and 11.2) |
