# Step 9 Report - Real Run of the Gateway from its Built Bundle

- Date: 2026-12-23
- Change: pos-sync-hint-gateway (P16)
- Agent: cc-pos-agent (lane c13 of parallel run 3; worktree `.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12`)

The gateway has no HTTP business route (only the WebSocket upgrade on `/k9/v1/socket` and `GET /health`), so the run is a real WebSocket client against the built bundle. No AWS call of any kind. The API Gateway management adapter is replaced in process by the dev server's sender (a `Map` of `ws` sockets): that adapter is proven against a stub client only (`apigw-sender.test.ts`).

## How it was run

| Item | Value |
|---|---|
| Build | `npm run build` in `services/gateway` (esbuild bundle `dist/src/**`), HEAD `522f091` |
| Gateway | `node dist/src/local/server.js` with `ADAPTERS=local`, `GATEWAY_PORT=3301`, `DB_HOST=127.0.0.1`, `DB_PORT=55435`, `DB_NAME=pos_gateway`, `DB_USER=pos_gateway_app`, the local dev password, `K2_JWKS_URL=http://127.0.0.1:3190/jwks`, `K2_ISSUER=cc-suit-admin`, `MASTER_FEED_URL=http://127.0.0.1:3311`, `K9_INGEST_URL=http://127.0.0.1:3312`, `GATEWAY_ALLOWED_ORIGINS=https://pos.example`, and a random dev-only `FEED_SERVICE_KEY` and a random 32-byte `GATEWAY_TOKEN_SEAL_KEY` (neither value is written here; both were scanned for in the log). `lsof` showed nothing on 3301 before the start and the listener on `127.0.0.1` only after |
| Helpers | one throwaway script outside the repository (scratchpad) served the JWKS on 3190, a fake master on 3311 (`GET /feed/v1/tenants/{t}/stores/{s}/head`, head value and a slow mode set by the script, every request recorded with whether `x-service-key` matched), a fake ingest on 3312 (`POST /k9/v1/heartbeats`, 202 with an ack, whether `Authorization` carried the node's own token recorded) and drove the `ws` client. Tokens: `signTestToken` of `cloud-kit` with a fresh `createTestKeySet` (issuer `cc-suit-admin`, device tokens for terminals and a branch server, valid 2 hours, one valid 6 seconds). Printed as `<token>`; no real credential |
| Database | Docker project `par-c13`, database `pos_gateway` after `db:reset` |
| Restore | `TRUNCATE gateway_connection, gateway_store_hint` after each group and the full listing compared with the baseline: equal after every run |
| Stop | the gateway by its own pid (after `lsof` named it), the helper script exited; ports 3301, 3190, 3311 and 3312 free at the end |

## Result (client transcript, tokens and ids shortened)

```
== A. refusals at connect
   no token                                                      => 401 body=0B
   token only in the query string                                => 401 body=0B
   expired token                                                 => 401 body=0B
   user token (no node_type)                                     => 401 body=0B
   token longer than 4096 characters                             => 401 body=0B
   valid token, Origin https://evil.example (list holds https://pos.example) => 403 body=0B
   rows after the refusals: 0
== B. connect with the header form (Origin https://pos.example), head 124
   status 101, frames: ["hint:124","hint:124"], master calls 2 (x-service-key ok: true, x-feed-max-schema-version 1, path /feed/v1/tenants/<tenant>/stores/<store>/head)
   rows: node 1 | terminal | OPEN | token_exp in the future | sealed_token 1116 bytes
== C. subprotocol form (branch server), no Origin
   status 101, Sec-WebSocket-Protocol answered: k9.v1, frames: ["hint:124"]
   rows: 2 (terminal and branch_server)
== D. hint pushed by the poller
   head 130: terminal got [130] after 484 ms; branch server got [130]
   burst 131 then 132: terminal got [132]
   lower 120: terminal got [] ; gateway_store_hint: 132
   frame: {"type":"hint","schemaVersion":1,"tenantId":"<tenant>","storeId":"<store>","feed":"k4","latestSeq":132,"sentAt":"2026-12-23T15:57:40.989Z"}
== E. frames from the terminal
   heartbeat => {"type":"heartbeat-ack","schemaVersion":1,"messageId":"m-1"}; ingest calls 1, Authorization carries the node token: true
   second heartbeat within 1 s => heartbeat-rejected TOO_FREQUENT; ingest calls still 1
   wrong type => heartbeat-rejected SCHEMA_INVALID
   2049-byte frame => heartbeat-rejected TOO_LARGE (messageId null)
== F. token that expires in 6 s
   connect => 101; rows 3
   after 9 s: frames ["hint:132","heartbeat-rejected:UNAUTHENTICATED"], socket closed, rows 2
== G. make before break: the same node connects 3 times
   open connections of node 1: 2 (cap 2); the first socket closed
== H. tenant scope: tenant B with the same node and store ids
   status 101; rows per tenant: A 3 | B 1
== I. master down at connect (3 s answer, 800 ms timeout)
   status 101 after 33 ms, no hint frame
== J. disconnect: rows before 5, after closing every client 0
== K. 3 tokens searched in every column of gateway_connection and gateway_store_hint: found 0
```

- **Headers and bodies** (task 9.4): refusals are `HTTP/1.1 401 Unauthorized`, `Connection: close`, `Content-Length: 0` (empty body) and 403 for the origin; the accepted subprotocol answer is `Sec-WebSocket-Protocol: k9.v1` and holds no token. `X-Sync-*`, `Cache-Control` and `Retry-After` do not exist on this service (the gateway has no business route). Task 9.2 `curl`, run on the built server: an upgrade request without a token (`curl -i --http1.1 -H 'Connection: Upgrade' -H 'Upgrade: websocket' -H 'Sec-WebSocket-Version: 13' -H 'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==' http://127.0.0.1:3301/k9/v1/socket`) gives `HTTP/1.1 401 Unauthorized`, `Connection: close`, `Content-Length: 0` and nothing after the blank line (checked byte by byte); with `?access_token=<token>` only: 401 empty; a wrong path (`/other`) 404 empty; a plain `GET` of the socket path 404.
- **Fake master and ingest (task 9.2)**: the helper recorded, instead of a tail of request logs, whether each request carried what the spec says: the master saw `x-service-key` equal to the configured key on every call and `x-feed-max-schema-version: 1`; the ingest saw `Authorization: Bearer <the node's own token>` on every forwarded frame and was called once for the three frames that were refused locally.
- **Hint on connect and the poller (B, D)**: the hint of the current head arrives with the connect; the poller pushed a rise 484 ms after the head moved; a burst gave one hint with the latest value; a lower value gave nothing and `gateway_store_hint` stayed at 132. The first connection of a store received `hint:124` twice (the hint after `$connect` and the first poll, the store having no stored hint yet); harmless, recorded as difference B-2 of `design.md`.
- **Expiry (F)**: the sweep sent `heartbeat-rejected` `UNAUTHENTICATED`, closed the socket and deleted the row within 9 s of a 6 s token.
- **Master down (I)**: the connect succeeded in 33 ms, no hint came, the registry row stayed.

## Store cap and port conflict (second run, cap lowered)

With `MAX_CONNECTIONS_PER_STORE=3` and four nodes of one store connecting one after another: nodes 1 to 3 got 101 with 1, 2 and 3 rows; node 4 got 101, rows stayed 3 and one socket (node 1) was closed; the open rows were nodes 2, 3 and 4. The spec scenario says the fourth is refused with 503; the built registry evicts the oldest instead. Not changed here: open decision B-1 of `design.md` (task 7.2 stays unticked for it).

A second `node dist/src/local/server.js` started on the taken port exited with status 1 and the message `The port is in use: set GATEWAY_PORT to a free port`; `lsof` showed only the first process, on `127.0.0.1:3301`. After the first was stopped the next start bound `127.0.0.1:3301` and nothing else (scenario "Port conflict and loopback").

## Log scan (gateway process log)

The log has the start line and one `connect_hint_skipped` line (the master-down case); nothing else is printed at the default level.

| Scan | Matches |
|---|---|
| each of the 3 tokens (full text and first 40 characters), `eyJ`, `Bearer` | 0 each |
| the `FEED_SERVICE_KEY` value, the seal key value | 0 each |

## Packaging

`npm run build` then `npx serverless package --stage local` with no AWS profile or credential variable and `AWS_SHARED_CREDENTIALS_FILE=/dev/null` (exit 0, "Service packaged"). The zip `.serverless/cc-suit-pos-gateway.zip` (1,012,941 bytes) holds only `dist/src/handlers/{connect,disconnect,frame,health,hint-poller}.js` (about 1.36 MB each except `disconnect.js` 224 KB and `health.js` 1 KB) and `package.json`: no source, no test, no map, no `local/` server, no `.env`. The template lists the routes `$connect`, `$disconnect`, `$default` and `GET /health`, five functions with `ADAPTERS` from the stage parameter, the `hintPoller` schedule `rate(1 minute)` `ENABLED`, and the access log format

`{"requestId":"$context.requestId","routeKey":"$context.routeKey","status":"$context.status","connectionId":"$context.connectionId","ip":"$context.identity.sourceIp"}`

which holds no header, query string, body or token variable.

## Outcome

- Tasks 9.1, 9.2 and 9.4: done. 9.3: not applicable (no POST, PUT or PATCH route); recorded. The behaviour of the store cap differs from the spec text: B-1, open for the orchestrator.
