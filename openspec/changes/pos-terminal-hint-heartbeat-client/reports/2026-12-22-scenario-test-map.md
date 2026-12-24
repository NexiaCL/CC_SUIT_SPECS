# Scenario to test map (task 5.2), lane par2-p18, pure-code session

Tests live in `packages/sync-core/src/hint/__tests__/` of the worktree `par/p18` (branch `par/p18`). `OPEN` means the scenario belongs to the Angular feature (section 4) or to the bundle build (4.8), which this session leaves open on purpose.

## terminal-hint-reaction

| Scenario | File | Test |
|---|---|---|
| Valid examples accepted | validators.test.ts | `$name validator accepts the vendored example` (4 validators) |
| Agree with the schemas | validators.test.ts | `agrees with Ajv on every generated variant (at least 20 invalid ones)` and `agrees with Ajv on the edge cases of the formats and ranges` |
| Bundle has no dynamic code | browser-rules.test.ts | `the bundle grep of the terminal build output` (pure function on fixtures); the run over the real `dist` is task 4.8, OPEN |
| Hint triggers a pull | lan-hint-loop.test.ts | `pulls on a hint and sends the next request with the new afterSeq after the pull completed` |
| Timeout loops at once | lan-hint-loop.test.ts | `loops at once with the same afterSeq on a 204 and reports the LAN reply` |
| Hint for another store | lan-hint-loop.test.ts | `ignores a hint of another store and starts no pull` |
| Not newer | lan-hint-loop.test.ts | `starts no pull when the hint says 123 and the applied seq is 123 / 124`, `does not spin when a hint is not newer` |
| No copy of the backoff | backoff.test.ts | `no copy of the backoff in src/hint (amendment A-25)` (2 tests) |
| Backoff ceilings (LAN) | lan-hint-loop.test.ts, backoff.test.ts | `backs off 1,000 to 30,000 ms over 7 failures and a 204 resets the sequence`, `gives the LAN ceilings 1,000 to 30,000` |
| Retry-After | lan-hint-loop.test.ts | `waits Retry-After seconds on a 429` |
| Unauthorised after recovery | lan-hint-loop.test.ts | `treats a 401 that remains as a network failure: one call per attempt, 1,000, 2,000 and 4,000 ms apart` |
| Recovery is not duplicated | browser-rules.test.ts | `holds no proof, header or key registration code (%s)` (5 patterns) |
| One request at a time | lan-hint-loop.test.ts | `runs one request at a time: the next long poll starts only after the pull completes` |
| Request shape | lan-hint-loop.test.ts | `builds the request without a body, without headers and with a signal` |
| Burst | pull-trigger.test.ts | `gives at most 2 pulls for a burst of 3 hints in 100 ms with pulls of 300 ms` |
| Socket opens with the token in the subprotocol | cloud-socket-loop.test.ts | `opens with the token in the subprotocol and no query string in the url` |
| Hint on the socket | hint-reaction.test.ts | `starts one pull on a hint frame of the socket when the applied seq is below it` |
| Rotation | cloud-socket-loop.test.ts | `rotates make-before-break at exp - 60 s: ...`, `keeps the first socket when the rotation socket fails to open, and tries again later` |
| Silence | cloud-socket-loop.test.ts | `closes and reopens after 36 s with no frame (35 s of silence by default)` |
| Three failures stop the attempts | cloud-socket-loop.test.ts | `stops trying after 3 failed opens within 60 s, for 300 s, then tries again`, `counts a factory that throws as a failed open` |
| Backoff ceilings of the socket | cloud-socket-loop.test.ts, backoff.test.ts | `backs off 1,000 to 32,000 then 60,000 ms over 8 failed opens (stop rule disabled)` |
| Identity cleared | hint-reaction.test.ts | `stops with the identity: long poll aborted, ...`, `stops with the identity: socket closed, ...`, `keeps a pull of a stopped client from starting a new request`; client.test.ts `makes no request and keeps no timer after stop` |

## terminal-heartbeat

| Scenario | File | Test |
|---|---|---|
| Cursor from the applied sequence | heartbeat-builder.test.ts (core side), OPEN (adapter, task 4.2) | `sends the cursor 0 with a null time when nothing was applied`; the `appliedCursor()` adapter over `appliedSeq` is a terminal adapter |
| Matches the golden example shape | heartbeat-builder.test.ts | `matches the golden example and validates` |
| Nothing applied yet | heartbeat-builder.test.ts | `sends the cursor 0 with a null time when nothing was applied` |
| Queue figures | heartbeat-builder.test.ts, client/__tests__/status.test.ts, queue-status.test.ts | `passes the queue figures through`; the 8 and 90 s computation (quarantined not counted) is the P14 `QueueStatus` and its tests |
| Invalid frame is dropped | heartbeat-builder.test.ts, client.test.ts | `drops a frame that does not validate (package version with a space)`, `drops a heartbeat that does not validate and counts it` |
| No private data | heartbeat-builder.test.ts | `holds no private member (token, credential, sale, price, user, name)` |
| Periodic and immediate | schedulers.test.ts | `sends at 0, 10, 12 and 20 s in 25 s when the cursor changes at 12 s`; client.test.ts `sends a heartbeat at once when a pull moves the applied cursor` |
| One per second | schedulers.test.ts | `sends one at 10.0 s and one at 11.0 s ...`, `never sends twice in one second` |
| Jitter bounds | schedulers.test.ts | `spread (plus or minus 10 percent)`, `uses the jitter bounds for the period` |
| Failed send is not queued | schedulers.test.ts | `does not queue a failed send: the next one is at the next trigger` |
| Interval range | client.test.ts | `refuses a heartbeat interval of %s naming HEARTBEAT_INTERVAL_SECONDS` (4, 61, 10.5) and the accepted 5 and 60 |
| LAN ack | heartbeat-sender.test.ts | `posts to the LAN with no authorization header, notes the LAN reply and records the offset ...` |
| Branch server down | heartbeat-sender.test.ts, client.test.ts | `falls back to the ingest when the branch server is down: S2 and a bearer token`, `goes to S2 when the branch server is down but the cloud answers` |
| Version too old | heartbeat-sender.test.ts, client.test.ts | `sets updateRequired on a 426 and sends nothing more in this run`, `shows the update flag after a 426 and sends no more heartbeats` |
| Rate limit | heartbeat-sender.test.ts | `waits Retry-After seconds after a 429` |
| Unauthorised | heartbeat-sender.test.ts | `on a cloud 401 refreshes the token once and retries ...`, `backs off 30 s when the retry also answers 401`, `treats a LAN 401 that remains as a failed LAN send and uses the ingest` |
| Direct mode with a socket | heartbeat-sender.test.ts, client.test.ts | `sends one frame on the open socket and makes no HTTP request`, direct-mode 120 s test |
| Direct mode without a socket | heartbeat-sender.test.ts, client.test.ts | `posts to the ingest with the bearer token when no socket is open`, `sends by HTTP to the ingest while no socket is open ...` |
| The six states | connectivity-state.test.ts | `derives the six states in order` |
| Unknown link counts as down | connectivity-state.test.ts | `counts an unknown link as down` |
| Freshness window | connectivity-state.test.ts | `has the LAN ok 29 s after the last reply and not 31 s after` |
| S3 known after recovery | client.test.ts, connectivity-state.test.ts | `carries S3 once after an outage of 35 s and S0 after it`; outage memory tests |
| Short blip | client.test.ts, connectivity-state.test.ts | `carries no outage state after a short blip ...`, `carries nothing after a short blip (one failure)` |
| Clock offset: computation, branch basis, expiry, out of range | clock-offset.test.ts | `computes ... the 400 example`, `is null with the branch basis ...`, `expires 120 s after the ack`, `is null beyond plus or minus 86,400,000 ms` |
| One entry per change | connectivity-state.test.ts | `appends one entry per change with the time of the change (S0, S1, S1, S0)` |
| First derivation is not a change | connectivity-state.test.ts | `writes nothing for the first derivation and then records S2 to S0` |
| Entry is local only | connectivity-state.test.ts (payload), OPEN (`chained: false` is the feature adapter, task 4.2) | `holds no member other than from and to in the payload` |
| Append failure | connectivity-state.test.ts | `counts an append failure (a rejection or a throw) and keeps the state` |
| Outage state is not an entry | client.test.ts | `carries S3 once after an outage ...` (the entries are only the real changes) |

## terminal-poll-fallback

| Scenario | File | Test |
|---|---|---|
| The shared vectors | budget-input.test.ts | `propagationBudget: %s` (5), `maxTerminalPollSeconds: %s` (3) |
| Invalid terms | budget-input.test.ts | `invalid: %s` (every row) |
| No second implementation | budget-input.test.ts | `no second implementation of the budget in src/hint` (2 tests) |
| Defaults accepted | client.test.ts | `accepts the defaults in both modes and reports the slack 3 and 10` |
| Interval of 9 refused in LAN mode | client.test.ts | `refuses a poll of 9 s in LAN mode ... and accepts it in direct mode` |
| Error text | OPEN | `fleet.config.error` is rendered by the feature (task 4.6) |
| Poll without any hint | schedulers.test.ts | `pulls at 5, 10, 15, 20, 25 and 30 s with no hint` |
| Jitter bounds | schedulers.test.ts | `uses the jitter bounds 4,500 and 5,500 ms` |
| Pull in progress | schedulers.test.ts, pull-trigger.test.ts | `starts no second pull while one runs`, `a poll tick during a pull starts no extra pull` |
| Simulation | schedulers.test.ts | `delivers a change within poll + pull and apply (7 s) in 1,000 seeded runs, 100 percent within 20 s` |

## terminal-connectivity-status-ui

All scenarios OPEN: the chip, the service, the providers and the texts are the Angular feature (section 4), waiting for the terminal design rework.
