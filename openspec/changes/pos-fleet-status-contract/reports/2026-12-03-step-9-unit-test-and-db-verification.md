# Step 9 Report - Unit Tests and Database Verification

- Date: 2026-12-03
- Change: pos-fleet-status-contract
- Agent: cc-tenant-admin-agent (factory job 010, worktree `.factory-worktrees/010-pos-fleet-status-contract/CC_SUIT_TENANT_ADMIN`, branch `factory/010-pos-fleet-status-contract`)

## Commands Executed
- `npm ci` (Node 22.22.3)
- Baseline on the untouched branch: `npm run typecheck`, `npm run lint`, `npm run test:unit` (38 suites, 395 tests, all passed)
- Per group: `npx jest --selectProjects unit --testPathPattern <group files>` (red first for groups 3 to 6, see Notes)
- Final: `node scripts/check-node-major.mjs && npm run typecheck && npm run lint && npm run check:secrets && npm run check:changelog && bash scripts/check-shared-drift.sh && npm run test:unit`
- `npm run build` (production build), then `find dist -path '*k9*'` (nothing) and `rm -rf dist`
- K9 tests three more times: `npx jest --selectProjects unit --testPathPattern "k9|fleet-contract"`
- `openspec validate pos-fleet-status-contract --strict`

`npm run verify` was NOT run as a whole: its last step `test:db` needs PostgreSQL, and the brief for this job
forbids starting Docker or using a database (port 55434 belongs to job 009). Every other step of `verify` ran
and passed (list above). The database step is deferred to job 014 (`pos-tenant-admin-fleet-dashboard`) and to
the merge of job 009.

## Unit Test Results
- Targeted tests (K9 and contract code, `k9|fleet-contract`): 260 passed, 0 failed, 0 skipped, 19 suites. Three repeated runs gave the same result.
- Full unit suite (`npm run test:unit`): 655 passed, 0 failed, 0 skipped, 57 suites (baseline was 395 tests in 38 suites; K9 adds 260 tests in 19 suites).
- Runtime: full unit suite 27.6 s (about 60 s for the whole verify chain without the database step); K9 tests about 10 s.
- `npm run typecheck`: clean. `npm run lint`: clean. `check:secrets`, `check:changelog`: clean. `check-shared-drift.sh`: exit 0 (siblings not present in the worktree layout print a warning only, the own general and K9 manifests are current).
- `openspec validate pos-fleet-status-contract --strict`: "Change 'pos-fleet-status-contract' is valid".
- Notes:
  - One flaky test was found and fixed: `fakes.test.ts` tampered the last base64url character of a signature, whose low bits are padding, so the tampered credential sometimes still verified (1 failure in 2 runs). It now changes the first signature character. Six reruns of the file passed.
  - TDD order: groups 3 to 6 and 7.1 were written test first and run red (module missing) before the implementation. Groups 1 and 2 (schemas, examples) were written together with their tests and run once after both existed, so the red run for those was not observed separately except the first one (`checkHeartbeatSize` module missing). Task 5.6 (build exclusion) and the run-through test passed on first run, because the build config already excluded `test-support/`; no build configuration change was needed.

## Database State Verification
- Pre-test baseline:
  - No database was started or used (brief). `databasechangelog` row count and the table list: not measured, deferred.
  - Evidence that no table is added: `git diff main --stat -- db` is empty, there is no new changeset, `package.json` and `compose.yaml` are unchanged.
- Post-test validation:
  - Same evidence at the end of the job: `git diff main --name-only` lists only `contracts/k9/`, `src/fleet-contract/`, `test-support/k9/`, `tests/contracts/k9-*`, `tests/shared/check-shared-drift-k9.test.ts`, `CLAUDE.md`, `docs/contracts.md` and `scripts/check-shared-drift.sh`.
- State restored: Yes (nothing was changed). No Docker container, volume or port was used.
- Restoration actions (if any): none.

## Manual endpoint (group 10) and E2E (group 11)
- 10.1 N/A: no endpoint runs in this change. The HTTP fallback is proven by the reference receiver conformance tests (`test-support/k9/receiver.test.ts`, `relay.test.ts`). The real endpoint and its curl tests belong to `pos-tenant-admin-fleet-dashboard` (task group 14).
- 11.1 N/A: no user interface in this change. The dashboard is specified in `pos-tenant-admin-fleet-dashboard`.

## Scenario mapping (task 8.2)

Test files: `HS` = `tests/contracts/k9-heartbeat-schema.test.ts`, `HF` = `tests/contracts/k9-hint-and-frames-schema.test.ts`, `EX` = `tests/contracts/k9-examples.test.ts`, `LV` = `tests/contracts/k9-liveness-vectors.test.ts`, `CE` = `tests/contracts/k9-consumer-expectations.test.ts`, `BE` = `tests/contracts/k9-build-exclusion.test.ts`, `BO` = `tests/contracts/k9-boundaries.test.ts`, `DR` = `tests/shared/check-shared-drift-k9.test.ts`, `VE` = `src/fleet-contract/version.test.ts`, `LI` = `src/fleet-contract/liveness.test.ts`, `RC` = `test-support/k9/receiver.test.ts`, `GW` = `gateway.test.ts`, `RL` = `relay.test.ts`, `SI` = `simulator.test.ts`, `IT` = `invalid-traffic.test.ts`, `RT` = `run-through.test.ts`, `PS` = `privacy-scan.test.ts`, `SH` = `schema-hash.test.ts` (all `RC` to `SH` in `test-support/k9/`).

### fleet-heartbeat-schema
| Scenario | Test |
| --- | --- |
| Terminal heartbeat is valid | HS "accepts the golden terminal heartbeat (T-03, ...)" |
| Branch server heartbeat is valid | HS "accepts the golden branch server heartbeat" |
| Missing required field | HS "rejects a heartbeat without tenantId / feedCursor / signingLevel" |
| Extra property rejected | HS "rejects the extra property online / userName / status", "extra property inside feedCursor and inside queue" |
| Enumerations | HS "rejects connectivityState = S6 / signingLevel = N3 / nodeType = server" |
| Cursor never applied | HS "accepts a terminal that applied nothing: cursor seq 0, appliedAt null, clock offset null" |
| Branch server reports a terminal-only state | HS "rejects a branch server in S2 / S3 / S4 / S5" |
| Terminal in a store with no server | HS "accepts a terminal in S0 ... S5" (S4 and S5 included) |
| Self-reported liveness | HS "rejects the extra property online / status" |
| Valid hint | HF "accepts the golden hint" |
| A hint cannot carry data | HF "rejects a hint that also carries price / data / entries / rows"; CE same four against the gateway expectation |
| Unknown feed | HF "rejects the feed prices" |
| Oversized heartbeat | HS "rejects a heartbeat of 2,049 bytes with TOO_LARGE" (also RC "413 TOO_LARGE ... without parsing") |
| Package version pattern | HS "accepts 1.4.2", "rejects the package version `1.4.2; rm` / 65 characters" |
| Typical heartbeat is far below the limit | HS "keeps the golden terminal heartbeat below 1,024 bytes" |
| Property name scan | PS "finds no ... property in <schema>" and "... in the example <file>" for all 4 schemas and 5 examples |
| A leaking schema is detected | PS "names the property of a test-only schema that adds email" |
| Unsupported version | VE "rejects version 3 with UNSUPPORTED_SCHEMA_VERSION"; RC "answers 426 ... before validating anything else" |
| Previous version inside the window | VE "accepts version 1 inside the window ...", "rejects version 1 after the window ..." (test-only current version 2) |

### fleet-liveness-derivation
| Scenario | Test |
| --- | --- |
| Within N / Beyond N / Exactly N | LI "worked case" (45, 50, 51); LV vectors "worked case", "exactly N is still online" |
| Never seen | LI "is never_seen before the first heartbeat ..."; LV "never seen ...", "a registered node with no heartbeat ..." |
| Node clock is not used | LI "takes no sent-at"; RT "uses receive times only: a node clock that is 10 minutes slow ..."; RC "records the receiver time, not the sent-at" |
| Recovery needs two | LI "stays offline at 60 ... online at 70"; LV "worked case" |
| A gap resets the run | LI "restarts the run after a gap of 40"; LV "a gap after an offline period restarts the run" |
| A node that was never offline needs no run | LI "needs no run ..."; LV "a node that was never offline needs no run" |
| One late heartbeat does not flap | LI "does not flap on one late heartbeat"; LV "one late heartbeat does not flap" |
| N too small / M below one | LI "rejects N 15 with H 10", "rejects M 0 ..." |
| Override per tenant is possible | LI "uses the tenant override N 60 over the default 30"; LV "per-tenant override" |
| Vectors pass the reference function | LV "the reference function passes the vector: ..." (10 vectors) and "passes as a whole" |
| A different implementation is caught | LV "catches an implementation that uses at least N" |
| Pure function | LI "is pure ..." |
| Whole store silent | LI "shows all 7 nodes of S-01 offline at 131 ..." |
| Terminal still reports while the server is silent | LI "shows B-01 offline while T-02 keeps sending S2 ..." |

### fleet-simulator-and-contract-tests
| Scenario | Test |
| --- | --- |
| Reference fleet | SI "builds 24 terminals and 3 branch servers ...", "emits heartbeats valid against the schema ..." |
| Deterministic | SI "gives the same message sequence for the same description and seed ..." |
| Virtual clock | SI "advances only the virtual clock ..." |
| Scripted silence | SI "keeps T-03 silent from 100 to 160 and resumes at 160" |
| Scripted lagging cursor | SI "shows cursor 123 until a 7 second apply delay passes ..." |
| Scripted signing level and state | SI "carries S2 and N1 in the next heartbeat ..." |
| Clock offset | SI "reports a null clock offset before the first acknowledgement and about 2,000 after it" |
| Deliberately invalid traffic | IT "the reference receiver rejects missing-field / extra-property / oversize / wrong-tenant / bad-state / unsupported-version" |
| Duplicates and reordering | IT "ends in the same stored state for a duplicated delivery ...", "... messages of different nodes arrive in another order", "keeps the last received message when two messages of one node swap" |
| Examples validate | EX "<file> validates against the schema of its type" (5 files), "fails a terminal heartbeat example without tenantId" |
| Schema change without example change | SH "fails naming the schema when a schema changes and the stored hashes do not" |
| Provider verification | CE "satisfies the fleet read model with the simulator output ...", "satisfies the hint gateway ..." |
| Consumer expects a field the schema lacks | CE "fails naming the expectation and the field when an expectation names a field the schema lacks" |
| Provider drops a field | CE "fails the read model expectation by name when the schema removes signingLevel" |
| Hint gateway expectation | CE "hint gateway expectation accepts exactly the hint fields and no data field" (6 tests) |
| Receiver applies every wire rule | RC (all), GW, RL, plus the fleet-transport-and-auth table below |
| Receiver is not production code | BE "keeps test-support/k9 and the K9 tests out of the production build file list"; BO "has no module that imports pg"; `npm run build` produced no K9 file in `dist` |
| Drift detected | DR "exits 1 naming the file when the schema in the consumer checkout differs" (and 5 more drift cases) |

### fleet-transport-and-auth
| Scenario | Test |
| --- | --- |
| Heartbeat acknowledged (socket) | RC "answers a heartbeat-ack with the message id and the receiver time"; GW "answers a heartbeat on the connection with an ack ..." |
| Heartbeat rejected (socket) | RC "answers a heartbeat-rejected with SCHEMA_INVALID and no echo of the body" and the `it.each` for UNAUTHENTICATED, TOO_LARGE, CREDENTIAL_MISMATCH, TOO_FREQUENT frames |
| Hint travels down the same connection | GW "delivers one hint frame on the connection of the store ..."; GW "does not send the hint to a connection of another store or tenant" |
| No inbound port | GW "records every connection as opened by a node and offers no operation that opens one to a node"; GW "opens no connection to a store that has none ..." |
| Single heartbeat over HTTP | RC "answers 202 with the acknowledgement for a valid heartbeat" |
| Invalid body | RC "answers 422 SCHEMA_INVALID for an invalid body and does not echo it", "answers 422 for a body that is not JSON" |
| Oversized body | RC "answers 413 TOO_LARGE for an oversized body without parsing it" |
| Unsupported schema version | RC "answers 426 with the supported versions ..." |
| The hint has no HTTP fallback | RC "has no HTTP delivery of hints: a hint path answers 404 ..."; GW "... no HTTP fallback exists"; documented in `contracts/k9/README.md` |
| Relay without changes | RL "forwards the exact message and credential that the terminal created" |
| Batch limit | RC "accepts a batch of 100", "rejects a batch of 101 with 413 TOO_LARGE" |
| Partial batch | RC "returns three ordered results for a batch of 3 with one invalid ..." |
| No stale heartbeats after an outage | RL "sends only the latest heartbeat of each terminal after a 10 minute outage" |
| Store with no branch server | RL "has its terminals send directly with their own credential over the HTTP fallback"; RT (S-04 has no server) |
| No credential | RC "answers 401 UNAUTHENTICATED without a credential and does not parse the body" |
| Body disagrees with the credential | RC "answers 403 CREDENTIAL_MISMATCH when the body names another tenant, and stores nothing" |
| Another node's body | RC "answers 403 when the credential of T-03 is used with the body of T-04" |
| Relay cannot speak for a terminal | RC "answers 403 when the branch server credential is used with the body of terminal T-03"; RC batch "rejects an entry whose credential is the relay own credential ..." |
| Expired or revoked credential | RC "answers 401 for a credential that does not verify and for an expired one", "answers 401 for a revoked node" |
| The credential is never logged | RC "keeps the credential and the body out of every response and of the captured log" |
| Too frequent | RC "answers 429 with Retry-After for a second heartbeat 0.4 seconds later, and keeps the first state"; "TOO_FREQUENT on the socket" |
| Another node is not affected | RC "does not slow another node down: T-04 is accepted within the same second" |
| Cursor change is coalesced | SI "coalesces two cursor changes within the minimum interval into one heartbeat ..." |
| Duplicate message id | RC "stores one state and acknowledges both deliveries of the same message id" |
| Reordered delivery | RC "keeps the state of the last received message when B (sent later) arrives before A" |

No scenario is left without a test.

## Outcome
- Step 9 status: PASS for everything that does not need a database. The database part (baseline row count, post-state comparison) is deferred by the brief; the no-table evidence is in the Database State section.
- Blocking issues: none.

## Assumptions and decisions taken (design.md defaults unless noted)
- Batch body format is not in the specs. Chosen: `{ "heartbeats": [ { "credential", "heartbeat" } ] }` with the relay's own bearer credential (must be a `branch_server`), each entry verified with the terminal's own credential and required to belong to the relay's tenant and store. Response 202 with `{ "results": [ { "status", "body" } ] }`. Documented in `contracts/k9/README.md`.
- Credential claims of the fake verifier: tenant, store, node id and node type (OQ-K2). A batch of 101 or more than 100 KiB answers 413 `TOO_LARGE` for the whole batch.
- Order of checks in the receiver: credential, size, JSON, schema version, schema, scope, duplicate, minimum interval. A duplicate is acknowledged before the interval check so that both deliveries get an ack. Invalid messages do not count toward the minimum interval (the size limit bounds their cost).
- The `heartbeat-rejected` schema has an optional `supportedVersions` (only with `UNSUPPORTED_SCHEMA_VERSION`, for HTTP 426) and allows a null `messageId` (unreadable body). Both are additions to D2 and D6.
- Spec reading: the simulator scenario "Duplicates and reordering ... same stored state as the in-order delivery" holds for duplicates and for reordering across nodes. For two messages of one node, the transport spec says the last received wins, so the test asserts that instead.
- No `openspec` artifact other than `tasks.md` ticks and this report was edited. No spec bug forced a change.
- `schema-hashes.json` is rewritten with `K9_WRITE_SCHEMA_HASHES=1 npx jest ... schema-hash` (no extra script, so the production build and `scripts/` stay unchanged).
- The drift check change is additive: K9 files have their own manifest `contracts/k9/SHARED_MANIFEST.sha256` and are compared only with a checkout that has `contracts/k9/` (default consumer `../CC_SUIT_POS`). The general manifest and the other two repositories are not affected.

## Report to the specs workspace (task 12.3, not edited by this change)
- OQ-K8: proposed `sharedContracts` entry for `factory/config.yaml`: contract `K9`, provider `CC_SUIT_TENANT_ADMIN`, paths `contracts/k9/`, `test-support/k9/` (non-test files), `src/fleet-contract/` (non-test files), drift check `bash scripts/check-shared-drift.sh ../CC_SUIT_POS` run in `CC_SUIT_TENANT_ADMIN`, consumer `CC_SUIT_POS` (Phase 2).
- OQ-K9: the master change `pos-master-terminal-feed` defines a heartbeat to the master (`terminal_sync_status`, OQ-F5) and K9 defines the fleet heartbeat, so a terminal could send two. This change does not decide. The K9 heartbeat already carries the K4 cursor (`feedCursor.seq`, `appliedAt`), so the gateway could forward it to the master instead; a decision is needed before the POS producer is built.
- The K9 copy for the POS repository must include `src/fleet-contract/` (non-test files) because the simulator imports its types and limits. The task text names only `contracts/k9/` and `test-support/k9/`.

## Open questions (new)
- OQ-K11: the batch body format above is a proposal; the dashboard change and the POS producer must confirm it.
- OQ-K12: should invalid messages count toward the minimum interval (flood protection) at the cost of parsing first. Current choice: no.
