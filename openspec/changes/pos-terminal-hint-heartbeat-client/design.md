# Design: POS terminal hint and heartbeat client (P18)

Sources: doc 1 section 9.1; doc 3 sections 6.4, 6.9, 6.12; `architecture.md` D-1 (`sync-core`), D-5, D-6; K9 `README.md`; frozen inputs of `proposal.md`. No tax or SII statement is made.

## Context

Two topologies. With a branch server (`DeviceCredentialRecord.lanServerPin` is not null): hint by long poll to the branch server, heartbeat to the branch server, K4 pulls from the branch server (the base URL change is P03's). Without one: the terminal opens its own WebSocket to the gateway of P16, sends heartbeats on it (or by HTTP when the socket is down) and pulls K4 directly from the master. In both, a missed hint is caught by the poll.

## Goals / Non-goals

Goals: one client class used by both topologies; every dependency a port with a fake; no Node-only code in the bundle; deterministic tests with a fake clock and fake transports; a state display that does not rely on colour alone.
Non-goals: the K4 apply rule, the replica store (P03), the sale upload and its queue (P14), the LAN signer implementation and the enrolment (P04), the signing level source (P24), the desktop shell.

## D1. Ports (all in `packages/sync-core/src/hint/ports.ts`)

| Port | Methods | Implemented by |
|---|---|---|
| `Clock` | `nowMs()`, `monotonicMs()` | `ClockPort` of device-ports |
| `Timers` | `setTimeout`, `clearTimeout` (injectable) | fakes in tests |
| `RandomPort` | `uuid()`, `float()` | `SecureRandomPort` of device-ports |
| `NodeIdentity` | `terminalId`, `storeId`, `tenantId`, `generation`, `hasLanServer`, `lanBaseUrl` or null, `cloudSocketUrl`, `ingestUrl` | built by the terminal feature from `DeviceCredentialRecord` plus `TerminalConfig` of P04 (A-27, finding F-3): `lanBaseUrl` is `branchServerBaseUrl` and `hasLanServer` is `branchServerBaseUrl !== null`; `ingestUrl` is `gatewayUrl`; `cloudSocketUrl` is `gatewayUrl` with the scheme `https` changed to `wss` (a loopback `http` to `ws`) |
| `AccessTokens` | `getAccessToken()`, `expiresAtMs()` | P04 |
| `CloudFetch` | `HttpPort['fetch']` (E4, amendment A-8: `fetch(url, init?: {method, headers, body, signal})` returning `{status, headers.get(name), text(), json(), arrayBuffer()}`); timeouts through `signal` | the fetch adapter in the feature (a native HTTP adapter on Capacitor); direct-mode calls add `Authorization` from `AccessTokens` |
| `LanFetch` | `HttpPort['fetch']` | `createLanFetch({ deviceAuth, baseFetch })` of P04 (amendment A-2), built by the feature from `DEVICE_AUTH` and the fetch adapter: it adds `Authorization` and `X-Device-Proof` for the final method, path, query and body bytes, and on a 401 calls `recoverLanAuth()` once and repeats the request once. The core builds no header, no proof and no body hash, and calls no key registration |
| `CloudSocketFactory` | `open(url, subprotocols) -> SocketHandle {send, close, onMessage, onClose, onOpen}` | browser `WebSocket` adapter in the feature |
| `FeedPuller` | `pullNow() -> Promise<void>` single flight owned by the implementor, `appliedCursor() -> {seq, schemaVersion, appliedAt} \| null` | P03; its `appliedCursor()` reads `ReplicaRepository.getCursorState()` and returns `seq = appliedSeq` (E4, amendment A-3), `appliedAt` and `schemaVersion` of that state, and `null` when the state is null (a fresh store; the client then uses seq 0) |
| `EventLog` | `append({type, at, payload}) -> Promise<void>` | the feature adapter over `EventLogRepository.append` of E4 with `chained: false` (a local diagnostic entry, never uploaded) |
| `QueueStatus` | `snapshot() -> {depth, oldestAgeSeconds}` | P14, from `counts()` and `list` |
| `SigningLevel` | `current() -> 'N0' \| 'N1'` | P24, default `N0` when absent |

**Build differences (found by the build, 2026-12-22, no frozen contract touched).** `ClockPort` of device-ports has `nowIso()` and `monotonicMs()` (no `nowMs()`): the client reads wall milliseconds as `Date.parse(nowIso())`. The random port is `RandomPort {float(), uuid()}` built by `createRandomPort(SecureRandomPort)` over the P14 `randomUnit` (no second byte-to-float code). `QueueStatus`, `TimerPort`, `AbortHandle` and `SyncLogger` are the P14 exports of `packages/sync-core/src/client`, not new declarations (the barrel would collide). `AccessTokens.getAccessToken({forceRefresh})` is added: the 401 handling (D4) and the make-before-break rotation (D2) need a renewed token. `FeedPuller.appliedCursor()` is asynchronous (the replica read is). The request timeout needs an abort port (`abort: () => AbortHandle` as in P14) because `AbortController` is not in the browser profile types. `EventLog.append` takes `{type, at, payload}` with `payload` a map of strings; the feature adapter adds `chained: false`.

The client never reads a store and never decodes a token. The only writes it causes are the `CONNECTIVITY_CHANGED` entries of D5 through the `EventLog` port.

## D1a. The LAN contract shared with P17 (copied verbatim)

This table is the server side contract of P17 D1, copied here verbatim because the two changes are built in the same wave by different lanes (L10 and L9). The P23 parity test checks the two copies against each other; this is an accepted risk (P17 finding F-2) with the fallback that the P23 contract test is the only guard.

| Item | Value |
|---|---|
| LAN hint route | `GET /k9/v1/hint?afterSeq=<integer >= 0>&waitSeconds=<integer 1..25>` |
| LAN hint answers | 200 with a K9 `hint` frame (JSON, at most 512 bytes) when the branch's latest seq is above `afterSeq`; 204 with no body after `waitSeconds`; 429 with `Retry-After: 1` when 100 requests already wait |
| LAN heartbeat route | `POST /k9/v1/heartbeats`, body one K9 `heartbeat` (at most 2,048 bytes), answers 202 with a `heartbeat-ack`, 4xx with a `heartbeat-rejected` (the codes and statuses of the K9 README: 401, 403, 413, 422, 426, 429) |
| Response headers on both routes | `X-Branch-Cloud-Link: up` or `down`; on the heartbeat answer also `X-K9-Clock-Basis: cloud-estimated` or `branch` |
| Authentication | the LAN chain of P15 D3 on both routes (the terminal's token and its proof; for the long poll the proof's `htu` includes the query string); built by P04 `createLanFetch`, not here |
| Limits | at most 100 waiting hint requests per server, at most 1 heartbeat per second per node |

## D2. Hint reaction

Hint frames and LAN answers are parsed by hand-written closed validators (`parseHint`, `parseAck`, `parseRejected`) with no Ajv in the bundle (finding F-6: Ajv compiles with `new Function`, which the terminal's CSP forbids). Tests prove each validator against the vendored JSON Schemas with Ajv in test code and with 20 generated invalid variants per message.
LAN mode loop (`LanHintLoop`): `GET {lanBaseUrl}/k9/v1/hint?afterSeq=<applied seq or 0>&waitSeconds=25` through `LanFetch` (P04 `createLanFetch` adds the headers, the proof with the target including the query, and the one recovery after a 401, amendments A-1 and A-2), request timeout 30,000 ms by `signal`. 200: parse and check `tenantId` and `storeId` against the identity and `latestSeq` above the applied seq, then `FeedPuller.pullNow()` and loop with the new `afterSeq`. 204: loop at once. 429: wait the `Retry-After` seconds. 401 that remains after the recovery of `createLanFetch` (key registration and token refresh did not help): treated as a network failure with the backoff below, so the loop never spins; the recovery itself is P04's. Network error or 5xx: backoff from `fullJitterDelayMs(attempt, random)` imported from `@cc-suit/sync-core` (E5, amendment A-25) clamped to 30,000 ms, reset to attempt 1 after any 200 or 204. The loop never runs two requests at once and stops when the identity is cleared.
Direct mode loop (`CloudSocketLoop`, store without a branch server): open `cloudSocketUrl` with the subprotocols `['k9.v1', 'bearer.<token>']` (OQ-P18-1: UNCONFIRMED on API Gateway, see P16 D1 and its spike); a `hint` frame is parsed and triggers `pullNow()`; backoff from `fullJitterDelayMs(attempt, random)` imported from `@cc-suit/sync-core` (A-25) clamped to 60,000 ms, attempt reset to 1 after 30 s open; make-before-break rotation at `token exp - 60 s`; `3 x heartbeat interval + 5 s` of silence (35 s) reopens. After 3 consecutive failures to open within 60 s the loop stops trying for 5 minutes and the client runs on poll and HTTP heartbeat only (the documented fallback of K9).
**Backoff helper (amendment A-25).** `src/hint/backoff.ts` holds no jitter code and no constants of its own: `connectionDelayMs(attempt, capMs, random) = min(capMs, fullJitterDelayMs(attempt, random))` over the E5 function, with `capMs` 30,000 for the LAN loop and 60,000 for the socket. The clamp only shortens the E5 ceiling (E5 `RETRY_POLICY.capMs` is 300,000 ms); it adds no second random draw. The ceilings are 1,000, 2,000, 4,000, 8,000, 16,000, 30,000 (LAN) and 1,000 to 32,000, 60,000 (socket).
A hint is information: the client only compares `latestSeq` with its applied seq. `pullNow()` is single flight; hints that arrive while a pull runs mark one more pull, so a burst of 3 hints in 100 ms gives at most 2 pulls.

## D3. Poll fallback and the budget (amendment A-13, shared with P17)

The function is not written here: `propagationBudget(input)`, `maxTerminalPollSeconds(input)` and `PROPAGATION_TARGET_SECONDS` (20) are imported from `@cc-suit/sync-core` (E5 D16, `packages/sync-core/src/contract/propagation-budget.ts`, browser-safe), with the input `{targetSeconds, branchPollSeconds, branchPullApplySeconds, terminalPollSeconds, terminalPullApplySeconds, marginSeconds}` and the result `{ok: true, totalSeconds, slackSeconds}` or `{ok: false, totalSeconds, shortfallSeconds}`. There is no `timing.ts` in `src/hint`; P17 imports the same export and both run the vector file `contracts/sync-v1/propagation-budget.vectors.json`. Defaults (placeholders until P23): terminal poll `K4_POLL_SECONDS` 5, terminal pull and apply `PULL_APPLY_BUDGET_SECONDS` 2, assumed branch poll 5, assumed branch pull and apply 2, margin 3. The vectors (owned by E5, repeated here only as an orientation, the file is the source): LAN default total 17 (ok, slack 3), maximum terminal poll 20 - 5 - 2 - 2 - 3 = 8; direct default total 10 (ok), maximum 20 - 2 - 3 = 15; with the doc shares (6 s pull and apply each) the LAN maximum is 20 - 5 - 6 - 6 - 3 = 0, which means "no valid interval". A configuration that breaks the rule is rejected at start (the client constructor throws `POLL_BUDGET_EXCEEDED` naming the setting) and the terminal shows a configuration error instead of silently using it.
The configuration is mapped onto the input of `propagationBudget` (with the two branch terms 0 in direct mode); the constructor throws `POLL_BUDGET_EXCEEDED` when `ok` is false.
The poll scheduler calls `pullNow()` every terminal poll interval with a jitter of plus or minus 10 percent (so 24 terminals do not align), whether or not a hint loop is running (OQ-P18-5: a longer interval while connected would break the target when a hint is lost). It owns the timer (finding F-7); P03 provides only the pull.

## D4. Heartbeat

Content (K9 `heartbeat` v1): `messageId` (uuid from `RandomPort`), `nodeId` = `terminalId`, `tenantId`, `storeId`, `nodeType` `terminal`, `connectivityState` (D5), `feedCursor` from `FeedPuller.appliedCursor()` (`{seq: 0, schemaVersion: 1, appliedAt: null}` when nothing applied), `queue` from `QueueStatus.snapshot()`, `signingLevel`, `packageVersion` (build constant, pattern `^[A-Za-z0-9.+-]{1,64}$`), `clockOffsetMs` (D6) and `sentAt`. The builder validates its own output with the hand-written validator and the 2,048-byte limit before sending.
Schedule: every `HEARTBEAT_INTERVAL_SECONDS` (default 10, accepted 5 to 60) with a jitter of plus or minus 10 percent, and at once when the applied cursor changes (the dashboard learns `appliedAt` without waiting, doc 3 6.12 stop definition), at most one per second per node (K9 minimum), the latest state wins when several changes fall in one second, and at once when the connectivity state changes. A heartbeat is never queued: if the send fails it is dropped, the next one carries the then-current state.
Routes: LAN mode `POST {lanBaseUrl}/k9/v1/heartbeats` through `LanFetch` (the LAN 401 recovery is P04's, done once inside `createLanFetch`); direct mode a socket frame, or `POST {ingestUrl}/k9/v1/heartbeats` with `Authorization: Bearer <token>` when no socket is open; LAN mode with the branch server unreachable falls back to the ingest by HTTP (state S2). K9 answers: 202 ack, 413, 422, 426 (sets `updateRequired` and stops sending until a new build), 429 (waits `Retry-After`), 401 and 403 (token refresh once, then back off 30 s; in LAN mode a 401 that remains after the recovery of `createLanFetch` counts as a failed LAN send).
CORS note (OQ-P18-2, finding F-4): the K9 ingest of TENANT_ADMIN declares no CORS for browser origins. The Capacitor build uses the native HTTP adapter and is not subject to it; the browser development shell needs a development proxy or a CORS entry in TENANT_ADMIN (not changed here). The tests use fakes; the e2e of P21 uses the proxy of its harness.

## D5. Connectivity state (doc 1 section 9.1)

Every change of the derived state is recorded: the client appends one entry to the local event log through the `EventLog` port, type `CONNECTIVITY_CHANGED`, `at` the time of the change, payload `{from, to}` with the two states `S0` to `S5` (a closed payload, no other member), `chained: false`, never uploaded. P19 reads these entries to list offline periods. The initial derivation after start is not a change and writes nothing (so a terminal that starts offline and stays offline has no entry; P19 states that case as not recorded); the state the worst-state rule of the outage (below) puts in a heartbeat is not an entry. A failed append is counted and logged without values, and never delays the heartbeat or the state. One entry per change, so the number of entries is bounded by the 30 s freshness window of the inputs.

Inputs: `lanOk` (an authenticated reply from the branch server within `FRESH_SECONDS` = 30: a heartbeat ack, a 200 or 204 of the long poll or a feed answer), `cloudLink` (the last `X-Branch-Cloud-Link` header, `up` or `down`, unknown before the first), `cloudOk` (an authenticated reply from the cloud within 30 s: an ack of a direct heartbeat, a socket frame or a direct feed answer), `hasLanServer`.

| `hasLanServer` | `lanOk` | other | State |
|---|---|---|---|
| yes | yes | `cloudLink` `up` | S0 |
| yes | yes | `cloudLink` `down` or unknown | S1 |
| yes | no | `cloudOk` | S2 |
| yes | no | not `cloudOk` | S3 |
| no | n/a | `cloudOk` | S4 |
| no | n/a | not `cloudOk` | S5 |

S1, S3 and S5 cannot be heard while they last (no heartbeat leaves the store or the terminal). Outage state (OQ-P18-3): when every path failed for at least one heartbeat interval the client remembers the worst state seen (S3 or S5, or S1) and the first heartbeat that is delivered after recovery carries it once, then the current state resumes ("S3 is known only from the first heartbeat after recovery", doc 1 9.1). The terminal's own display uses the derived state immediately.

## D6. Clock offset

On each ack the client records `offset = (sendLocalMs + receiveLocalMs) / 2 - ack.receivedAt` in milliseconds (rounded), keeps it for 120 s, and sends it in the next heartbeats as `clockOffsetMs` when the ack's basis is `cloud` (a direct ack, a socket ack, or a LAN ack with `X-K9-Clock-Basis: cloud-estimated`). With basis `branch`, no ack yet, or an offset beyond plus or minus 86,400,000 ms (the K9 range) the value is `null`, which the dashboard counts as an unmeasurable sample by reason.

## D7. Terminal feature `fleet-heartbeat`

Folder `apps/terminal/src/app/features/fleet-heartbeat/`: `fleet-heartbeat.providers.ts` (merged by `core/providers.ts`; builds the client from the ports and starts it after the identity is available, stops it when the credential is cleared), adapters (`fetch-http.ts`, `native-http.ts`, `browser-socket.ts`), `connectivity.service.ts` (a signal of `{state, updateRequired, lastContactSeconds}`), `connectivity-chip.component.ts` registered in `STATUS_SLOT`. The chip shows an icon and a text for each state (never colour alone), `role="status"` with `aria-live="polite"` announced only on a state change, a visible "update required" badge, and keeps a minimum touch target of 44 px when it is interactive (it is not: no click action). Text keys under `fleet.*`: `fleet.state.S0` to `fleet.state.S5`, `fleet.updateRequired`, `fleet.lastContact`, `fleet.chip.label`, `fleet.config.error` (poll budget), in `es-CL.json` and `en.json`; `check:i18n` passes with both files holding the same 10 keys. es-CL texts: S0 "En línea", S1 "Sin conexión a la nube", S2 "Sin servidor de la tienda", S3 "Sin conexión", S4 "En línea (sin servidor de tienda)", S5 "Sin conexión", "Actualización requerida".

**Build differences of the screen lane (2026-12-24, lane `scr`, no frozen contract touched).** (1) Files: `connectivity.service.ts`, `connectivity-chip.component.ts`, `fleet-heartbeat.providers.ts`, `fetch-http.ts`, `native-http.ts`, `browser-socket.ts`, `fleet-adapters.ts` (feed cursor, event log, access token) and `README.md`; the tokens `HINT_CLIENT_FACTORY`, `FLEET_HTTP`, `WEB_SOCKET`, `PACKAGE_VERSION` let the specs bind fakes. (2) The providers read the credential and `TerminalConfig` every 1 s while the terminal is not enrolled and every 10 s after, start the client once per identity (the key is the whole `NodeIdentity`, so a new generation or a changed configuration restarts it) and stop it when the credential is cleared; the chip then shows S3 with a branch server and S5 without. A configuration that `loadTerminalConfig` refuses starts nothing and is read again at the next poll. (3) The chip refreshes the seconds since the last contact from `client.snapshot()` once per second; `onChange` pushes state changes at once. (4) `DeviceAuth` has no forced refresh: `AccessTokens.getAccessToken({forceRefresh})` returns `accessToken()`, which renews on its own schedule, so the retry after a 401 gets the renewed token. (5) The native adapter passes `connectTimeout` and `readTimeout` of 30,000 ms to Capacitor HTTP and cannot be aborted by a `signal` (the plugin has no abort). (6) `packageVersion` is the token `PACKAGE_VERSION`, default `0.0.0`, until the release pipeline injects the build constant. (7) The signing level is the constant `N0` (no signing lane provides another; this is not an MFL dependency). (8) Not done, by dependency: the Playwright spec of 4.7 (no Playwright dependency or configuration; `tsconfig.spec.json` would compile and Vitest would run it) and the axe and contrast scenarios (no axe package, installing is not allowed). (9) The chip has no `aria-label` on its container (a `div` without a role may not carry one); `fleet.chip.label` is a visually hidden text before the live region.

## D8. Findings: needed but not in a frozen input

| # | Finding | Resolution |
|---|---|---|
| F-1 | Resolved by S-1 amendments A-1 and A-2: P04 owns the LAN proof builder, the body hash and the one-time `PUT /lan/v1/device-keys/self` (body `{devicePublicKey}`) through `createLanFetch`, `registerLanKey` and `recoverLanAuth`. | This change builds none of them (D1, port `LanFetch`). The number F-1 is kept. |
| F-2 | Resolved by S-1 amendment A-3: `ReplicaCursorState.appliedSeq` is the numeric feed sequence. | `FeedPuller.appliedCursor()` reads it (D1). The number F-2 is kept. |
| F-3 | Resolved by amendment A-27: `TerminalConfig` of P04 has `branchServerBaseUrl` and `gatewayUrl` (the only configuration object; key `cc-suit.terminal-config`). | `NodeIdentity` is built from the credential record plus `TerminalConfig` (D1). This change keeps no configuration key and asks nothing more of P04. The number F-3 is kept. |
| F-4 | The K9 ingest has no browser CORS. | D4 note. |
| F-5 | Resolved by S-1 amendment A-13: one function, `propagationBudget` of `@cc-suit/sync-core`, one vector file run by P17 and P18. | None left. The number F-5 is kept. |
| F-6 | Ajv cannot run under the terminal's CSP. | Hand-written validators proven by tests. |
| F-7 | Nobody owns the terminal poll timer (P03 owns only the pull rule, P14 the upload). | This change owns it (D3). |

## Open questions (defaults used)

| Id | Question | Default taken |
|---|---|---|
| OQ-P18-1 | Direct socket authentication by subprotocol | As P16 D1; after 3 failures fall back to poll and HTTP |
| OQ-P18-2 | Browser CORS for the HTTP heartbeat | Not solved here; native adapter and proxy |
| OQ-P18-3 | State carried after an outage | Worst state once, then current |
| OQ-P18-4 | Oldest age of entries acknowledged at the branch | Minimum of `oldestPendingAt()` and the first of `list('PENDING', {limit: 1, ackLevel: 1})`; `list` returns ascending `enqueuedAt` (E4, amendment A-7), so the assumption is now a contract |
| OQ-P18-5 | Poll interval while connected | Same as disconnected, 5 s |

## Risks

| Risk | Effect | Mitigation |
|---|---|---|
| Terminal clock wrong | Offsets wrong | Basis rule and null offset, unmeasurable by reason |
| Many terminals align their timers | Burst at the ingest | Jitter plus or minus 10 percent, minimum 1 s |
| Long poll blocked by a proxy | No hint | Poll continues every 5 s; budget rule holds |
| Token expiry during a request | 401 loops | One refresh then back off; P04 renews at 80 percent |
| Direct socket never works | No hint for stores without a server | Poll and HTTP heartbeat keep the target by the budget rule |
