# Tasks — Fleet Status Contract K9

Requirements live in `specs/*/spec.md`; rationale in `design.md`. Repository: `../CC_SUIT_TENANT_ADMIN`
(agent `cc-tenant-admin-agent`). Paths are relative to that repository. TDD in strict order: failing test,
implementation, refactor. One small step at a time. English only. No table is added, so there is no
Liquibase changeset in this change (the reason is recorded in group 13).

Prerequisite: `pos-platform-dev-environment` task groups 1 to 8 and tasks 10.6 to 10.11 are done for
`CC_SUIT_TENANT_ADMIN` (scaffold, scripts, hooks). The store registry and the terminal registry are not
required. No Angular code and no runtime service are written here (the dashboard is `pos-tenant-admin-console-web`).

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_TENANT_ADMIN` create `feature/pos-fleet-status-contract-backend` from `main`. Under the Software Factory use the factory branch and do not create a second one
- [x] 0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green before any change
- [x] 0.3 Confirm the folder layout: `contracts/k9/` (schemas, `examples/`, `consumer/`, `liveness-vectors.json`), `test-support/k9/` (simulator, reference receiver), `src/fleet-contract/` (validators, reference function). Note that `test-support/k9/` must not import from `src/` except `src/fleet-contract/`

## 1. Schema tooling and the heartbeat schema (`fleet-heartbeat-schema`)

- [x] 1.1 Write failing tests that load `contracts/k9/heartbeat.v1.schema.json` with the repository's JSON Schema validator and validate the golden terminal heartbeat (T-03, S-01, cursor 123, queue 2 and 14 s, `N0`, `1.4.2`, offset 120) and the golden branch server heartbeat
- [x] 1.2 Write the closed heartbeat schema and the two golden examples; make 1.1 pass
- [x] 1.3 Write failing tests for missing required fields (`tenantId`, `feedCursor`, `signingLevel`), extra properties (`online`, `userName`), enumerations (`S6`, `N3`, `server`), cursor never applied (seq 0, `appliedAt` null, offset null). Make them pass
- [x] 1.4 Write failing tests for the node type rule (branch server with `S4` fails, terminal with `S4` and `S5` passes). Implement with a conditional in the schema
- [x] 1.5 Write failing tests for the string rules: `packageVersion` `1.4.2` passes, `1.4.2; rm` fails, a 65-character value fails. Make them pass
- [x] 1.6 Write failing tests for the size rule: a 2,049-byte heartbeat gives `TOO_LARGE`, the golden example is below 1,024 bytes. Implement `checkHeartbeatSize` in `src/fleet-contract/`

## 2. Hint schema and frames (`fleet-heartbeat-schema`, `fleet-transport-and-auth`)

- [x] 2.1 Write failing tests for `contracts/k9/hint.v1.schema.json`: the valid hint (T-A, S-01, `k4`, 124), an extra `price`, `data`, `entries` or `rows` fails, feed `prices` fails, a 513-byte hint fails
- [x] 2.2 Write the hint schema and its golden example; make 2.1 pass
- [x] 2.3 Write failing tests for `heartbeat-ack` and `heartbeat-rejected` schemas (message id, receive time, rejection codes `SCHEMA_INVALID`, `UNSUPPORTED_SCHEMA_VERSION`, `TOO_LARGE`, `TOO_FREQUENT`, `CREDENTIAL_MISMATCH`, `UNAUTHENTICATED`). Write the schemas and examples; make them pass
- [x] 2.4 Write the failing privacy scan test over every schema and example (no property named like email, name, address, phone, user, token, secret, password, price, cost, sale), including the negative case with a test-only schema that adds `email`. Implement the scan helper
- [x] 2.5 Write failing tests for version handling: version 3 gives `UNSUPPORTED_SCHEMA_VERSION` before other validation; with a test-only version 2 fixture, version 1 is accepted inside the window and rejected after it. Implement `negotiateSchemaVersion` with the window as a parameter (OQ-K7)
- [x] 2.6 Write the drift test: the schema hash stored beside the examples changes when a schema changes and no example does. Implement

## 3. Liveness derivation (`fleet-liveness-derivation`)

- [x] 3.1 Write failing table-driven tests of the worked case with H 10, N 30, M 2: heartbeats at 0, 10, 20 give online at 45, offline at 51, online at exactly 50, offline at 60 (first of two), online at 70
- [x] 3.2 Write failing tests for hysteresis: a gap of 40 restarts the run (offline at 60 and 100, online at 110); a node never offline needs no run; heartbeats at 0, 10, 35, 45 stay online; `never_seen` before the first heartbeat; the node's sent-at is ignored
- [x] 3.3 Implement `deriveLiveness(receiveTimes, now, params)` as a pure function in `src/fleet-contract/`; make 3.1 and 3.2 pass
- [x] 3.4 Write failing tests for parameter validation (N 15 with H 10 rejected, M 0 rejected, per-tenant override N 60 used). Implement `validateLivenessParams`
- [x] 3.5 Write `contracts/k9/liveness-vectors.json` from the scenarios, a test that runs the reference function over every vector, and a test that a variant using `at least N` fails the exact-N vector
- [x] 3.6 Write the store-silence test: 7 nodes of S-01 stop at 100, all offline at 131 with their last state and a last-heard age of 31; branch server silent while T-02 keeps sending `S2`. Make it pass with the same function

## 4. Reference receiver and wire rules (`fleet-transport-and-auth`)

- [x] 4.1 Write failing tests for ports with fakes: `Clock` (virtual), `DeviceCredentialVerifier` (in-memory key pair, claims tenant and node), `HeartbeatSink` (records). Implement the ports in `src/fleet-contract/ports.ts` and the fakes in `test-support/k9/`
- [x] 4.2 Write failing tests for the reference receiver authentication: no credential 401 before parsing, tenant mismatch 403 `CREDENTIAL_MISMATCH` with nothing stored, another node's body 403, a branch server credential with a terminal body 403, expired credential 401, the credential and body absent from the captured log
- [x] 4.3 Write failing tests for limits and codes: oversize 413 `TOO_LARGE` without parsing, invalid body 422 `SCHEMA_INVALID` with no echo, version 426, too frequent 429 with `Retry-After` and `TOO_FREQUENT` on the socket, another node unaffected
- [x] 4.4 Implement the reference receiver (`handleHeartbeatHttp`, `handleHeartbeatFrame`) over the ports until 4.2 and 4.3 pass
- [x] 4.5 Write failing tests for batches: 100 accepted, 101 `TOO_LARGE`, a batch of 3 with one invalid returns three ordered results and stores two. Implement `handleBatch`
- [x] 4.6 Write failing tests for duplicates and order: the same message id twice leaves one stored state and two acks; heartbeat B before A leaves the last received. Implement
- [x] 4.7 Write failing tests for acknowledgement and rejection frames on the socket path (message id echoed, receiver time present, no body echo). Implement
- [x] 4.8 Write the structural conformance test that no operation requires the cloud to open a connection to a node (connection direction recorded by the harness). Make it pass

## 5. Node simulator (`fleet-simulator-and-contract-tests`)

- [x] 5.1 Write failing tests for the simulator core: a fleet description of 4 stores of 6 terminals with a branch server in 3 stores emits valid heartbeats for 24 terminals and 3 servers; the same seed twice gives identical sequences; advancing the virtual clock by 60 seconds sends no real time
- [x] 5.2 Implement the simulator core (fleet builder, virtual clock, per-node interval, sinks: function, reference receiver, HTTP client over the same wire rules)
- [x] 5.3 Write failing tests for scripts: silence 100 to 160 for T-03; state change `S0`/`N0` to `S2`/`N1`; queue growth; clock offset 2,000 ms null before the first ack; lagging cursor with a 7 second apply delay and `appliedAt`; coalesced heartbeat after a cursor change. Implement each script step in turn
- [x] 5.4 Write failing tests for deliberately invalid traffic of each kind and for duplicated and reordered delivery. Implement the generators
- [x] 5.5 Write the run-through test: the reference fleet runs for 5 simulated minutes into the reference receiver and `deriveLiveness` gives the expected liveness for a scripted silence and a flap
- [x] 5.6 Write a test that the production build does not include `test-support/k9/`. Adjust the build configuration

## 6. Consumer-driven tests (`fleet-simulator-and-contract-tests`)

- [x] 6.1 Write failing tests that load `contracts/k9/consumer/fleet-read-model.expect.json` and `contracts/k9/consumer/hint-gateway.expect.json` and verify them against the simulator output and the examples (provider side)
- [x] 6.2 Write both expectation files (fields, types, enumerations the read model and the gateway read; the gateway reads only hint fields). Make 6.1 pass
- [x] 6.3 Write failing tests for the consumer side: an expectation that names an undefined field fails naming the expectation; removing `signingLevel` from the schema fails the read model expectation by name. Implement the verifier messages
- [x] 6.4 Write the failing test that the golden hint is the only message the hint gateway expectation accepts, and that a hint built from a latest-seq response of the master fixture (`seq` 124, no other field) validates. Make it pass

## 7. Handoff and shared files

- [x] 7.1 Extend `scripts/check-shared-drift.sh` (or create it if absent) to cover `contracts/k9/` and `test-support/k9/`, with a failing test for a drifted copy. Implement
- [x] 7.2 Write `contracts/k9/README.md`: messages, fields, limits, liveness rule with the worked case, how the POS repo imports the files, open questions OQ-K1 to OQ-K10
- [x] 7.3 Refactor: remove duplicated fixtures between groups 1 to 6; confirm no module imports `pg` and no file in `src/fleet-contract/` imports from outside itself

## 8. Review and Update Existing Unit Tests (MANDATORY)

- [x] 8.1 Review all tests of groups 1 to 7 for names that state input and expected result, independence from order, virtual clock instead of the wall clock, no hard-coded secrets
- [x] 8.2 Map every scenario of the four capability specs to at least one test and write the mapping into the report of group 9 (list any scenario without a test and fix it)
- [x] 8.3 Re-run the shared drift check and confirm exit 0

## 9. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 9.1 Capture the pre-test baseline: `databasechangelog` row count and the list of tables (expect no change in this group because no table is added)
- [x] 9.2 Run targeted tests per group (`test:unit` for `src/fleet-contract/` and `test-support/k9/`), recording passed, failed and skipped
- [x] 9.3 Run the full `npm run verify` and record totals, runtime and flaky tests
- [x] 9.4 Verify the post-test state equals the baseline (same changelog count and tables) and record it
- [x] 9.5 Create `openspec/changes/pos-fleet-status-contract/reports/YYYY-MM-DD-step-9-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md` and the scenario mapping of 8.2
- [x] 9.6 Mark this group complete only after the tests pass and the report exists

## 10. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 10.1 N/A: no endpoint runs in this change. The HTTP fallback is proven by the reference receiver conformance tests of group 4. The real endpoint and its curl tests are in `pos-tenant-admin-fleet-dashboard` (task group 14). Record this reason in the report of group 9

## 11. E2E Testing with Playwright MCP (MANDATORY if applicable)

- [x] 11.1 N/A: no user interface in this change. The dashboard is specified in `pos-tenant-admin-fleet-dashboard`. Record the reason in the report of group 9

## 12. Update Technical Documentation (MANDATORY)

- [x] 12.1 Update `CC_SUIT_TENANT_ADMIN/docs/contracts.md`: K9 provided (schemas, examples, vectors, simulator), link to `contracts/k9/README.md`
- [x] 12.2 Update `CC_SUIT_TENANT_ADMIN/CLAUDE.md`: the unit owns contract K9, the rule that `test-support/k9/` is never shipped, the rule that liveness uses receiver time only
- [x] 12.3 Report to the specs workspace (not edited by this change): the proposed `sharedContracts` entry for K9 in `factory/config.yaml` (OQ-K8), and the overlap with the master heartbeat (OQ-K9)
- [x] 12.4 Run `openspec validate pos-fleet-status-contract --strict` and fix findings

## 13. Mandatory-step adaptation notes

- Liquibase: not applicable, no table. Tenant-isolation tests: not applicable, no table. The tenant scoping of messages is tested in group 4.
- Database state of step 9: unchanged by design, the baseline comparison proves it.
