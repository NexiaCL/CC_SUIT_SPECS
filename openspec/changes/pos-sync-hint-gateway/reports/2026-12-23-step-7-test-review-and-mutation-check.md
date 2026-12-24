# Step 7 Report - Test Review, Scenario Map and Mutation Check

- Date: 2026-12-23
- Change: pos-sync-hint-gateway (P16)
- Agent: cc-pos-agent (lane c13 of parallel run 3; worktree `.factory-worktrees/par/c12/CC_SUIT_POS`, branch `par/c12`, base `adac914`)

## 7.1 Existing tests

The unit and database runs of `services/gateway`, the workspace half of the unit suite (every workspace) and the root unit project with the skeleton tests (`workspaces`, `scripts`, `stubs`, `paths`, `ownership`) are in the step 8 report. No stub test needed an update and no frozen contract test was touched. This session added one test (the store filter of `openConnections`, below).

## 7.2 Scenario map

Test files are in `services/gateway/src/`.

| Scenario | Test file | Test name |
|---|---|---|
| Handover without a gap | `hint/lease.db.test.ts` | `hands over without a gap: B waits from 60 s, A releases at 62 s, B holds it within 200 ms` |
| Crash of the leader | `hint/lease.db.test.ts` | `recovers from a crash: the lease of a dead holder expires and another takes it within 5 s` |
| Two pollers never tick together | `hint/lease.db.test.ts`, `hint/poller.test.ts` | `never lets two concurrent holders take it at the same instant`; `does not run when the lease stays busy for 5 s`; `stops when it loses the lease, and keeps going when one tick throws` |
| Only connected stores | `registry/store-contract.ts` (memory and PostgreSQL) | `lists the stores that have an open connection, once each, limited` |
| Concurrency cap | `hint/ticker.test.ts` | `reads at most 20 heads at once for 50 stores` |
| Service key is sent and not logged | `hint/head-client.test.ts` | `calls the head route with the service key and returns latestSeq`; `rejects on a non-200 answer ... without the key in the message` |
| Golden hint, No change no hint, Branch server and terminals both connected | `hint/ticker.test.ts` | `sends the golden hint to every connection of a store when the head rises, and nothing when it does not change` |
| Burst of changes, Lower value ignored | `hint/ticker.test.ts` | `sends only the latest value after a burst, and ignores a lower value`; `persists the last hint and does not resend it after a restart` |
| Other store and other tenant | `hint/ticker.test.ts`, `registry/store-contract.ts` | `sends nothing to another store or another tenant`; `does not mix two tenants that use the same node and store ids`; new: `lists the open connections of the asked store only, not those of another store of the same tenant` |
| Gateway time for a store of 6 connections | `hint/ticker.test.ts` | `sends 6 connections of a store in one go, and at most 10 at once for 25` |
| Master down | `hint/ticker.test.ts` | `logs the source down once after 5 failed ticks and up once at the next success` |
| Gone connection, One send fails | `hint/ticker.test.ts` | `removes a gone connection (410) and keeps sending to the others when one send fails` |
| Sweep cadence | `hint/ticker.test.ts`, `connect/disconnect.test.ts` | `refreshes the store list every 5 ticks, not every tick`; `with 3 of 5 expired it sends the frame, closes, then deletes only those 3` |
| Oversize | `frame/frame.test.ts` | `refuses a frame over 2,048 bytes with TOO_LARGE and never calls the ingest` |
| Too frequent, Exactly one second | `frame/frame.test.ts`, `registry/store-contract.ts` | `refuses a second frame 400 ms later, accepts one exactly 1,000 ms after the last`; `allows a frame only when the last one is at least 1,000 ms older` |
| Expired token | `frame/frame.test.ts` | `answers UNAUTHENTICATED and closes when the token has expired` |
| Wrong type | `frame/frame.test.ts` | `refuses a frame of another type with SCHEMA_INVALID and keeps its message id` |
| Accepted heartbeat | `frame/frame.test.ts` | `forwards the identical text with the node token and returns the ack unchanged` |
| Scope mismatch is the ingest's answer | `frame/frame.test.ts` | `returns a 4xx body (the ingest decides scope mismatch) unchanged` |
| Ingest down, Latest wins, nothing is buffered | `frame/frame.test.ts` | `sends nothing and buffers nothing when the ingest is down, on a 5xx or on a timeout` |
| Token sealing: Round trip, Wrong additional data, Wrong key or short key, Fresh nonce | `crypto/seal.test.ts` | `round trips the token`; `refuses another connection id, another tenant and another key`; `refuses a key that is not 32 bytes`; `uses a fresh nonce each time`; `does not store the token text, and rejects a tampered or truncated value` |
| Two tenants interleaved | `frame/frame.test.ts` | `keeps two tenants apart over 100 interleaved frames: each forward carries its own token` |
| Header form, Subprotocol form | `connect/connect.test.ts`, `connect/extract-token.test.ts` | `accepts the Authorization header form and registers the connection`; `accepts the subprotocol form and echoes k9.v1 only`; `reads the Authorization header, any header case`; `reads the subprotocol form and echoes k9.v1 only` |
| Token in the query string | `connect/connect.test.ts`, `connect/extract-token.test.ts` | `ignores a token in the query string`; `ignores the query string` |
| Uniform refusals, Oversized token | `connect/connect.test.ts`, `connect/extract-token.test.ts` | `refuses a user token, an oversized token and a malformed one with the same empty 401`; `accepts golden tokens 1 and 2 and refuses 3 to 12`; `refuses a malformed header and a token over 4,096 characters before any verification` |
| Allowed and refused origins, Empty list | `connect/connect.test.ts` | `applies the origin rule: none passes, a listed origin passes, another is 403, an empty list refuses every browser` |
| Make before break | `connect/connect.test.ts`, `registry/store-contract.ts` | `closes the oldest connection of a node when a third connects (make-before-break)`; `keeps two connections per node: the third closes the oldest (make-before-break)` |
| Store cap | `registry/store-contract.ts` | `with the store cap lowered to 3 the fourth node closes the oldest connection of the store` (see the finding below) |
| Two tenants, same ids | `registry/store-contract.ts` | `does not mix two tenants that use the same node and store ids` |
| Disconnect, Unknown disconnect | `connect/disconnect.test.ts` | `removes the row through the tenant lookup, and an unknown id is a no-op` |
| Expiry sweep | `connect/disconnect.test.ts` | `with 3 of 5 expired it sends the frame, closes, then deletes only those 3`; `deletes the row of a gone connection and of one whose send fails, and keeps going`; `honours the limit` |
| Reconnect gets the current sequence, Master down at connect | `connect/connect.test.ts` | `sends the current hint of the store after the response (head 124)`; `sends no hint when the master is down, and the connection stays registered` |
| Scan after the connect cases | `connect/connect.test.ts` | `writes the token text nowhere in the logs, even when the registry fails`; `seals the token: the stored bytes do not hold it ...` (and the real run, step 9) |
| Access log format | `serverless-config.test.ts` | `logs access with the request id, route, status, connection id and source address only` (and the packaged template, step 9) |
| Cross-tenant read, Uniqueness | `registry/registry.db.test.ts`, `registry/tables.isolation.test.ts` | `shows a tenant only its own rows and none without a tenant`; `keeps the connection id globally unique, also across tenants`; `passes every probe on both tenant tables` |
| Changelog hygiene | `npm run check:service-changelogs` | `ok (sync, gateway, branch-server)` (step 8) |
| Open stores, Limit, Privileges, Search path | `registry/registry.db.test.ts` | `lists open stores, identifiers only, least recently polled first and limited`; `lists expired connections, identifiers only, oldest first and limited`; `is executable by the gateway role only, not by PUBLIC or the sync role`; `is not fooled by a shadowing temporary table, and a direct select still returns nothing` |
| Secrets never printed, Plain http outside local | `config/config.test.ts` | `names the variable and never a value when one is missing`; `requires https for the master and the ingest outside local`; `accepts plain http on loopback only with ADAPTERS=local` |
| Function list, Package content, Local stage resolves no SSM value | `serverless-config.test.ts` | `declares the health route and the four gateway functions`; `packages the built handlers only and maps every environment variable to a stage parameter`; `has no SSM lookup in the main file or the local params, and no secret value in any params file` (and `serverless package --stage local`, step 9) |
| End to end in process | `local/server.test.ts` | `delivers a hint within 2,000 ms of a rise and answers a heartbeat within 500 ms` (and the real run, step 9) |
| Port conflict and loopback | real run only (step 9) | no unit test: the spec scenario was exercised against the built bundle |
| Stub client of the API Gateway adapter | `adapters/apigw-sender.test.ts` | `posts the frame text to the connection (200)`; `maps a 410 to GoneConnectionError, by name and by status`; `closes with DeleteConnection and treats an already gone connection as closed` |

Every scenario has a test or a real run. Two notes:

- The scenario "Store cap" says a 100-connection store refuses the next node with 503, but the code and the contract test do the opposite for a store over its cap: `register` closes the oldest connection of the store and accepts the new one (`with the store cap lowered to 3 the fourth node closes the oldest connection of the store`), and `connect.ts` can answer 503 only when the registry refuses. This is not changed here (a behaviour decision of the build, recorded in the report of step 9 and handed to the orchestrator as a spec difference, see the step 11 report).
- "Port conflict and loopback" had no test; the real run covers it.

## 7.3 Mutation spot check

Rules of the Risks table of `design.md`: "Wrong store reached by a hint" (M1), "Seal key leak" (M2: the binding of the sealed token), "Hint storm" (M3) and the K9 relay rule of one frame per second (M4). Each mutation was applied, the tests ran, and the file was restored from a copy kept outside the repository (`git status` clean afterwards).

| # | Mutation | Test run | Result |
|---|---|---|---|
| M1 | `registry/pg-store.ts`: `openConnections` ignores the store (`AND store_id = $2` replaced by a neutral condition) | database, `src/registry` | 24 of 24 PASSED: the mutation survived. Only the tenant was tested, never two stores of one tenant |
| M2 | `crypto/seal.ts`: the additional data holds the tenant only, no connection id | unit | 1 failed (`refuses another connection id, another tenant and another key`) |
| M3 | `hint/ticker.ts`: `latest <= last` replaced by `latest === last` (a lower value is pushed) | unit | 1 failed (`sends only the latest value after a burst, and ignores a lower value`) |
| M4 | `frame/frame.ts`: the minimum interval between frames is 0 | unit | 1 failed (`refuses a second frame 400 ms later ...`) |

M1 got a test in the shared contract of both stores (`lists the open connections of the asked store only, not those of another store of the same tenant`); with it the same mutation fails 1 of 25 tests and the restored code passes 25 of 25.

_Update 2026-12-23:_ the "Store cap" difference was decided as option A (design.md B-1): the scenario now says the oldest connection of the store is closed and the new one accepted, which is what the contract test checks. Task 7.2 is ticked.
