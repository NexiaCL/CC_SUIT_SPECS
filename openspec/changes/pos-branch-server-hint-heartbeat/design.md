# Design: POS branch server hint and heartbeat (P17)

Sources: `docs/pos-platform/01-functional-architecture.md` section 9.1 (states S0 to S5 and who reports them); `docs/pos-platform/02-technical-architecture.md` sections 6.4, 6.9, 6.12; K9 `README.md`; frozen inputs of `proposal.md`. No tax or SII statement is made.

## Context

The cloud never opens a connection to a node. The branch server keeps one outbound WebSocket to the gateway (P16), receives hints on it and sends its own heartbeat on it. Terminals behind the branch server do not open cloud sockets: they ask the branch server over the LAN. Heartbeats of terminals travel to the ingest in a batch with the terminal's own token (K9 relay rule).

## Goals / Non-goals

Goals: branch share of the budget (steps 3 and 4: pull and apply 6 s, LAN hint 1 s, doc 3 6.12) met with margin; a hint never carries data; a heartbeat is never queued across an outage; the branch keeps working with the socket down (poll fallback); one place where the poll rule is checked.
Non-goals: the gateway, the terminal client (P18), the dashboard, a LAN WebSocket server, a new inbound port, hint-triggered price application (the terminal pulls).

## D1. The LAN contract shared with P18 (finding F-2)

P17 and P18 are built in the same wave by different lanes, so this table is copied verbatim into `pos-terminal-hint-heartbeat-client` (P18) and the parity test of P23 checks both against each other. This is an accepted risk (finding F-2) with a fallback: if the orchestrator does not copy the table into a contract file, the P23 contract test is the only guard, and a literal that differs fails there, not earlier. The literals are:

| Item | Value |
|---|---|
| LAN hint route | `GET /k9/v1/hint?afterSeq=<integer >= 0>&waitSeconds=<integer 1..25>` |
| LAN hint answers | 200 with a K9 `hint` frame (JSON, at most 512 bytes) when the branch's latest seq is above `afterSeq`; 204 with no body after `waitSeconds`; 429 with `Retry-After: 1` when 100 requests already wait |
| LAN heartbeat route | `POST /k9/v1/heartbeats`, body one K9 `heartbeat` (at most 2,048 bytes), answers 202 with a `heartbeat-ack`, 4xx with a `heartbeat-rejected` (the codes and statuses of the K9 README: 401, 403, 413, 422, 426, 429) |
| Response headers on both routes | `X-Branch-Cloud-Link: up` or `down`; on the heartbeat answer also `X-K9-Clock-Basis: cloud-estimated` or `branch` |
| Authentication | the LAN chain of P15 D3 on both routes (the terminal's token and its proof; for the long poll the proof's `htu` includes the query string) |
| Limits | at most 100 waiting hint requests per server, at most 1 heartbeat per second per node |

`X-Branch-Cloud-Link` is `up` when the last successful exchange with the cloud (an ack, a relay 200 or a K4 200) is at most `CLOUD_LINK_FRESH_SECONDS` (30) old. The terminal needs it to show S0 versus S1 locally (doc 1 section 9.1).

Why a long poll and not a LAN WebSocket (OQ-P17-3, finding F-1): a browser or WebView terminal cannot set the `Authorization` and `X-Device-Proof` headers on a WebSocket, which the LAN chain requires, while a `fetch` can. A long poll gets a fresh proof per request, needs no second protocol on the LAN, and reaches the target with a release latency of one local write. Cost: with 24 terminals about one request per second at 25 s waits.

## D2. Outbound cloud socket

`CloudSocket` (`src/extensions/cloud-socket/`): `new WebSocket(GATEWAY_WS_URL, ['k9.v1'], {headers: {Authorization: 'Bearer <token>'}, handshakeTimeout: 10000, maxPayload: 4096})` from the `ws` package, with TLS verification at its defaults (no `rejectUnauthorized`). The token is `TokenManager.getToken()` of P15.
- Frames in: `hint` (to D3), `heartbeat-ack` (updates the clock offset and the link time), `heartbeat-rejected` (logged by code). Any frame over 4,096 bytes or not valid JSON closes the connection with code 1009 or 1003 and counts a failure.
- Reconnect: full-jitter backoff, base 1,000 ms, factor 2, cap 60,000 ms, reset after a connection stayed open at least 30 s.
- Rotation: the token is renewed at 80 percent (480 s of 600, P15 D6) and the gateway closes at `exp`. The socket opens a second connection at `exp - 60 s` (540 s) with the renewed token and closes the old one when the new one is open (make-before-break, the gateway allows 2 per node). Between the two no hint is lost because the gateway sends the current hint on every connect.
- Liveness: a frame (ack or hint) is expected within `3 x HEARTBEAT_INTERVAL_SECONDS + 5` (35 s with the default 10 s); otherwise the connection is terminated and re-opened. Protocol pings every 60 s with a 10 s pong timeout.
- No inbound: the module imports no `http.createServer`, `https.createServer` or `net.createServer`, and the process has exactly one listener, the LAN port (checked by a test that lists the server handles of the process). The image keeps one `EXPOSE`. The cloud sees only an outbound connection.
- While the socket is down the node still works: the K4 poll (D5) runs, the heartbeat goes by HTTP (D6).

## D3. Hint handling and release to the LAN

`HintService`:
1. A frame from the socket is validated against the vendored hint schema with Ajv (closed), size at most 512 bytes (`checkHintSize`), and `tenantId` and `storeId` must equal the identity; otherwise it is dropped and counted. A hint is information only: nothing in it is applied.
2. If `latestSeq` is above the branch cursor `k4_state.latest_seq`, call `pullNow()` of P15 (single flight: a hint that arrives during a pull marks the pull dirty and one more pull follows).
3. After the pull, if the cursor is still below `latestSeq` (the master head can lead the store feed for a moment) retry at 1,000 ms up to `HINT_PULL_RETRIES` (3) times; then stop and leave it to the poll.
4. Whenever `k4_state.latest_seq` rises, by a hint-triggered pull or by the poll, `release(seq)` answers every waiting LAN request whose `afterSeq` is below `seq` with a hint built by the vendored `buildHint` (tenant, store, `latestSeq` = the branch cursor, `sentAt` now). The hint is therefore sent after the branch applied the delta (doc 3 6.12 step 3 before step 4), never on receipt of the cloud hint.
5. A LAN request that arrives with `afterSeq` already below the branch cursor is answered at once.
Waiters are held in memory (at most 100, 429 above), removed on client abort, and answered 204 at `waitSeconds` (default 25, accepted 1 to 25: below common proxy and mobile timeouts). The server sets no cache headers other than `Cache-Control: no-store`.

## D4. Heartbeats

Branch's own heartbeat (`HeartbeatService`): a K9 `heartbeat` with `nodeType` `branch_server`, `nodeId` and `tenantId` and `storeId` from the identity, `connectivityState` `S0` (finding F-3: the branch can report `S0` or `S1` but `S1` means no heartbeat leaves the store, so the only value that can be heard is `S0`), `feedCursor {seq, schemaVersion, appliedAt}` from `k4_state` (`appliedAt` null before the first page), `queue {depth, oldestAgeSeconds}` from `queueStats()` of P15, `signingLevel` `N0` (OQ-P17-2: the branch does not sign; the level of the local MFL instance is added when M11 exists), `packageVersion` from `PACKAGE_VERSION` (pattern `^[A-Za-z0-9.+-]{1,64}$`), `clockOffsetMs` (D6, null before the first ack), `sentAt` now, a new `messageId` per message. Sent on the socket every `HEARTBEAT_INTERVAL_SECONDS` (default 10) and at once when the cursor changes (at most one per second, K9 minimum interval; a change inside the second waits for the second to pass and sends the latest state). Every outgoing frame is validated against the vendored schema and size-checked (2,048 bytes) before it is sent; an invalid frame is not sent and is counted. With the socket down it is posted to `K9_INGEST_URL/k9/v1/heartbeats` with the branch token at the same interval; nothing is queued.
Terminal heartbeats (`POST /k9/v1/heartbeats` on the LAN): checks in the K9 order adapted to the LAN (the LAN chain of P15 has already authenticated): size at most 2,048 bytes before parsing (413 `TOO_LARGE`), JSON and schema validation (422 `SCHEMA_INVALID`, body never echoed), schema version negotiation with `negotiateSchemaVersion` (426 with `supportedVersions`), scope: `tenantId`, `storeId`, `nodeId` (and `nodeType` `terminal`) must equal the caller (403 `CREDENTIAL_MISMATCH`), minimum interval 1,000 ms per node (429 `TOO_FREQUENT` with `Retry-After: 1`), a repeated `messageId` seen in the last 60 s is answered 202 again without storing. Accepted: stored in memory as the latest of that node with the terminal's access token (the raw bearer string, taken from the request, never persisted, never logged) and `receivedAtMs`; answer 202 with `heartbeat-ack` `{type, schemaVersion: 1, messageId, receivedAt}`.
Clock basis (OQ-P17-4): `receivedAt` is the branch clock minus the branch's own offset to the cloud, with `X-K9-Clock-Basis: cloud-estimated` when the offset is known (at most 60 s old) and the plain branch clock with `branch` otherwise. The terminal computes `clockOffsetMs` as its clock minus `receivedAt` (K9) and leaves it null when the basis is `branch`, so the 20 second measurement counts that sample as unmeasurable by reason (doc 3 6.12), not as a wrong one. The error of the estimate is the LAN round trip, tens of milliseconds, against the 20 s target. The branch's own offset is `localClock - ack.receivedAt` estimated with the midpoint of send and receive times, and the precision is that of the ack (milliseconds, `toISOString`, finding F-4).
Relay: `HeartbeatRelay` runs every `HEARTBEAT_FLUSH_MS` (default 1,000): it selects entries not yet sent, received at most `HEARTBEAT_MAX_AGE_SECONDS` (30) ago, whose token `exp` is in the future, takes up to 100 entries and 102,400 bytes, and posts `K9_INGEST_URL/k9/v1/heartbeats:batch` with `Authorization: Bearer <branch token>` and body `{"heartbeats":[{"credential":"<terminal token>","heartbeat":{...}}]}`, the heartbeat as received. A 202 marks the entries sent; per-entry results with a 4xx `heartbeat-rejected` are logged by node id and code (a terminal learns nothing from it because it already received its LAN ack). A failure of the whole request (network, 5xx, 429) leaves the entries as they are, so the next flush sends only the latest of each node, and entries older than 30 s are dropped (the K9 relay rule: never replay an old heartbeat, E1 OQ-E1-5). The map holds one entry per node and is cleared on restart.

## D5. Poll fallback, budget and instrumentation

Rule of doc 3 section 6.12 for a terminal behind a branch server: `branchPoll + branchPullApply + terminalPoll + terminalPullApply + margin <= 20`. For a store without a server: `terminalPoll + terminalPullApply + margin <= 20`.
The function is not written here (amendment A-13): `propagationBudget(input)` of `@cc-suit/sync-core` (E5 D16, `packages/sync-core/src/contract/propagation-budget.ts`) takes `{targetSeconds, branchPollSeconds, branchPullApplySeconds, terminalPollSeconds, terminalPullApplySeconds, marginSeconds}` and returns `{ok: true, totalSeconds, slackSeconds}` or `{ok: false, totalSeconds, shortfallSeconds}`; `PROPAGATION_TARGET_SECONDS` is 20. This change only maps its variables onto the input: `K4_POLL_SECONDS` to `branchPollSeconds`, `PULL_APPLY_BUDGET_SECONDS` to both pull-and-apply terms, `ASSUMED_TERMINAL_POLL_SECONDS` to `terminalPollSeconds`, `BUDGET_MARGIN_SECONDS` to `marginSeconds`. Defaults (placeholders until the P23 measurement, labelled): `K4_POLL_SECONDS` 5, `PULL_APPLY_BUDGET_SECONDS` 2 (branch and terminal each), `ASSUMED_TERMINAL_POLL_SECONDS` 5, `BUDGET_MARGIN_SECONDS` 3. The vector table below is the one in `contracts/sync-v1/propagation-budget.vectors.json` (E5 owns it, lane 0A); this change keeps a test that runs that file against the imported function and does not keep a second table in code:

| Case | branchPoll | branchPA | terminalPoll | terminalPA | margin | total | ok |
|---|---|---|---|---|---|---|---|
| defaults | 5 | 2 | 5 | 2 | 3 | 17 | yes, slack 3 |
| doc budget shares as measured values | 5 | 6 | 5 | 6 | 3 | 25 | no, shortfall 5 |
| doc example, 1 s pull and apply | 7 | 1 | 8 | 1 | 3 | 20 | yes, slack 0 (7 + 8 = 15) |
| one second over | 7 | 1 | 9 | 1 | 3 | 21 | no, shortfall 1 |
| store without a server | n/a | n/a | 5 | 2 | 3 | 10 | yes, slack 10 |

At start the service runs the check with its own values and refuses to start on `not ok`, naming `K4_POLL_SECONDS`, `PULL_APPLY_BUDGET_SECONDS` and `ASSUMED_TERMINAL_POLL_SECONDS` (doc 3: "a configuration that breaks the rule is rejected"). The same poll interval is used with the socket up or down (OQ-P17-1): a longer interval while connected would save requests (one empty page request per 5 s per store, 0.2 per second) but would break the target whenever a hint is lost. P18 imports the same function and runs the same vector file; neither change re-implements it (amendment A-13).
`PropagationRecorder` records for each hint-driven or poll-driven cursor rise: `hintReceivedAt` (when there was a hint), `pullStartedAt`, `appliedAt`, `lanReleasedAt` on a monotonic clock, and emits one log line `propagation seq=<n> hintToPullMs=<n> pullToApplyMs=<n> applyToLanMs=<n> source=hint|poll` with numbers only; the last 200 samples are kept in memory for tests. The measurement of the 20 seconds itself is done by the dashboard from the K9 heartbeats (`feedCursor.appliedAt` of each terminal, `clockOffsetMs`, the master's commit time, doc 3 6.12 start and stop definitions), run end to end by P21 and P23; this change makes the branch contribution measurable and bounded.
Branch share acceptance (in process, fake master answering in 50 ms, real timers, labelled placeholders): from the hint frame at the socket to the LAN release at most 1,000 ms (steps 3 plus the local part of step 4 with a 50 ms master), with the doc budget as the ceiling: pull and apply at most 6,000 ms and the LAN release at most 1,000 ms after the apply.

## D6. Configuration (added to `config.ts`)

`GATEWAY_WS_URL` (wss, or ws on loopback with `ADAPTERS=local`), `K9_INGEST_URL` (https or loopback http locally), `HEARTBEAT_INTERVAL_SECONDS` (10, accepted 5 to 60), `HEARTBEAT_FLUSH_MS` (1000, accepted 500 to 5000), `HEARTBEAT_MAX_AGE_SECONDS` (30, accepted 10 to 120), `CLOUD_LINK_FRESH_SECONDS` (30), `HINT_PULL_RETRIES` (3), `HINT_WAIT_MAX_SECONDS` (25), `K4_POLL_SECONDS` (5, owned by P15), `PULL_APPLY_BUDGET_SECONDS` (2), `ASSUMED_TERMINAL_POLL_SECONDS` (5), `BUDGET_MARGIN_SECONDS` (3), `PACKAGE_VERSION`. Errors name the variable and never print a value.

## D7. Findings: needed but not in a frozen input

| # | Finding | Resolution |
|---|---|---|
| F-1 | The LAN model needs request headers that a browser WebSocket cannot send. | D1 long poll for the LAN hint. |
| F-2 | The LAN hint and heartbeat routes are used by P18 (terminal) and no frozen contract defines them; P17 and P18 are built in the same wave. | D1 table copied verbatim to P18; the P23 parity test checks both. Accepted risk, fallback: the P23 contract test. The orchestrator may instead copy the table into a contract file. |
| F-3 | K9 lets a branch report S0 or S1, but S1 is only knowable by silence (doc 1 9.1). | The branch reports `S0`; the cloud link state is carried in `X-Branch-Cloud-Link` for the terminals' own display. |
| F-4 | Clock offset needs the receiver time of the ack, relayed by the branch for terminals. | D4 clock basis header. |
| F-5 | Resolved by S-1 amendment A-13: one function, `propagationBudget` of `@cc-suit/sync-core` (E5 D16), imported by P17 and P18, one vector file run by both. | None left. The number F-5 is kept. |

## Open questions (defaults used)

| Id | Question | Default taken |
|---|---|---|
| OQ-P17-1 | Poll interval while the socket is up | Same as down, 5 s |
| OQ-P17-2 | Signing level of a branch heartbeat | `N0` |
| OQ-P17-3 | LAN hint transport | Long poll |
| OQ-P17-4 | Clock estimate for terminal acks | Branch clock corrected by the branch's own offset |
| OQ-P17-5 | Shared timing constants | Resolved by A-13: the shared `propagationBudget` of `@cc-suit/sync-core` and its vector file; the variable defaults stay per service |

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Hint lost | Up to one poll interval of extra delay | Poll every 5 s regardless; budget rule rejects a slower config |
| Token expired at the ingest for a queued terminal heartbeat | Entry dropped | Intended (E1 OQ-E1-5); latest heartbeat follows within 10 s |
| Long polls exhaust server sockets | LAN API starves | Cap of 100 waiters, 429 above; Node defaults handle thousands of idle sockets |
| Branch clock wrong | Terminal offsets wrong | Basis header, warning at 5 s drift (P15), unmeasurable counted by reason |
| Gateway cap of 2 connections | Rotation fails | Close old connection before the third opens if the new one fails to open within 10 s |
