# Tasks — Tenant Administration Fleet Dashboard (read model and API)

Requirements live in `specs/*/spec.md`; rationale in `design.md`. Repository: `../CC_SUIT_TENANT_ADMIN`
(agent `cc-tenant-admin-agent`). Paths are relative to that repository. TDD in strict order: failing test,
implementation, refactor. One small step at a time. Every table task has three parts: failing database
test, Liquibase changeset from the tenant-table template, harness registration. Changeset numbers continue
after the highest one of `pos-tenant-admin-terminal-registry`. English only.

Prerequisites: `pos-fleet-status-contract` is merged (schemas, simulator, `deriveLiveness`, vectors),
`pos-tenant-admin-terminal-registry` is merged or its `listExpectedTerminals` function and fakes exist, and
`pos-tenant-admin-store-registry` groups 1 to 8 are done. Until `pos-master-terminal-feed` provides the
latest-seq and commit-time queries, the master side is a fake behind `MasterFeedHead`. The Angular dashboard
is **not** built by this change: it moved to `pos-tenant-admin-console-web` (see "Moved" at the end).

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 In `../CC_SUIT_TENANT_ADMIN` create `feature/pos-tenant-admin-fleet-dashboard-backend` from `main`. Under the Software Factory use the factory branch and do not create a second one
- [x] 0.2 Verify the branch and a clean `git status`; run `npm run verify` and expect green before any change
- [x] 0.3 Confirm the K9 files are present (`contracts/k9/`, `test-support/k9/`, `src/fleet-contract/`) and note the highest changeset number

## 1. Ports, fakes and fixtures

- [x] 1.1 Write failing unit tests for the new ports with fakes: `MasterFeedHead` (`getHead`, `getCommitTime`, can be told to fail, records calls) and `TerminalDirectory` (over the registry function, plus a fake). Reuse `Clock`, `TokenVerifier` and `DeviceCredentialVerifier`
- [x] 1.2 Implement the port interfaces and fakes in `test-support/fakes/`; make the tests pass
- [x] 1.3 Add factories: tenant `T-A` with stores `S01` to `S04`, enrolled terminals `T-01` to `T-06` per store through the real handlers, branch servers `B-01` to `B-03` learned through ingestion, and a simulator-driven fleet helper that feeds the real ingestion function

## 2. Tenant settings (`fleet-read-model`)

- [x] 2.1 Write failing DB tests for `fleet_setting`: PK `tenant_id`, nullable override columns, check constraints, cross-tenant probes
- [x] 2.2 Write the changeset from the tenant-table template with rollback; make 2.1 pass; register in the harness
- [x] 2.3 Write failing unit tests for `resolveFleetParams(defaults, override)` and its validation (N 15 with interval 10 rejected, M 0 rejected, N 60 override used, thresholds must be positive). Implement using `validateLivenessParams` of the contract
- [x] 2.4 Write failing handler tests for `GET` and `PUT /v1/fleet/settings` (`tenant_admin` only, 422 for invalid values, audit not required). Implement

## 3. Node state and ingestion (`fleet-ingestion`)

- [x] 3.1 Write failing DB tests for `fleet_node_state`: PK `(tenant_id, node_id)`, columns of D2, `run_count` and `was_offline` defaults, cross-tenant probes
- [x] 3.2 Write the changeset; make 3.1 pass; register in the harness
- [x] 3.3 Write failing unit tests for `ingestHeartbeat`: replace by node, duplicate message id changes nothing, reordered delivery keeps the last received, cursor and queue fields stored, one row after 1,000 heartbeats, node must be an enrolled terminal or a branch server of the credential, branch server learned from its first heartbeat, tenant only from the claims, retired terminal refused
- [x] 3.4 Implement `ingestHeartbeat(claims, message, receivedAt)` in one transaction under `withTenant`; make 3.3 pass
- [x] 3.5 Write failing unit tests that ingestion never calls `MasterFeedHead` and works with the master port failing. Make them pass (no code path to the port)

## 4. Liveness and transitions (`fleet-read-model`)

- [x] 4.1 Write failing DB tests for `fleet_liveness_transition`: columns, PK, cross-tenant probes. Write the changeset; make them pass; register in the harness
- [x] 4.2 Write failing unit tests for the stored-state derivation with the worked case (N 30, M 2: online at 45, offline at 51, exact 50 online, 60 first of two, 70 online), a gap restarting the run, a late heartbeat not flapping, `never_seen`
- [x] 4.3 Implement `deriveLivenessFromState(state, now, params)` and the update of `run_count` and `was_offline` and the transition writes at ingest; make 4.2 pass
- [x] 4.4 Write the failing property test: random heartbeat histories replayed through ingestion give at every probe time the same liveness as the contract's `deriveLiveness`, and the shared vectors pass through ingestion and read. Make it pass or fix the stored-state rules
- [x] 4.5 Write failing tests for transitions (offline at 40 and online at 70 recorded; a node that never returns has none; a duplicate delivery adds none) and for the open offline period in the history function. Implement `buildNodeHistory`

## 5. Store status rule (`fleet-status-api`)

- [x] 5.1 Write failing table-driven unit tests for the pure `evaluateStoreStatus(nodes, head, params, now)`: every scenario of the store status requirement (healthy green, one terminal offline amber, dark red, N2 red, N1 amber, branch server down amber with two reasons, store with no server green, behind amber, head too young not behind, queue age 301 and offset 60,001, several reasons listed, pending terminals ignored, nothing expected grey, per-tenant threshold)
- [x] 5.2 Implement `evaluateStoreStatus` as a pure function; make 5.1 pass
- [x] 5.3 Refactor: one reason-code enumeration shared by the rule, the API and the later UI; a test that every reason has a text key

## 6. Store head (`fleet-status-api`)

- [x] 6.1 Write failing DB tests for `fleet_store_head`: PK `(tenant_id, store_id)`, columns, cross-tenant probes. Write the changeset; make them pass; register in the harness
- [x] 6.2 Write failing unit tests for `getStoreHead`: refresh when older than the TTL, cache hit within it, master failure uses the cache with `head_stale` and its age, no cache gives `HEAD_UNKNOWN`. Implement

## 7. Fleet API (`fleet-status-api`)

- [x] 7.1 Write failing integration tests for `GET /v1/fleet/stores`: the reference fleet (green, amber, red, grey in code order with counts), status filter, closed store grey with flag, pagination 120 stores with page 100, `as_of`, `head_stale`, `HEAD_UNKNOWN`
- [x] 7.2 Implement the list over the registry, the node states and the head; make 7.1 pass
- [x] 7.3 Write failing integration tests for `GET /v1/fleet/stores/{storeId}`: branch server and 6 terminals ordered by code with all fields, never-seen terminal with null state fields, `registry_status`, other tenant's store 404 identical to unknown, no secret or sale data in the body (scan). Implement
- [x] 7.4 Write failing integration tests for the node history route (two transitions, open period, flap count 2, window bound 422) and the `flaps_last_hour` field. Implement
- [x] 7.5 Write failing handler tests for authorization: no token 401, staff token 401, `tenant_id` in query rejected or ignored, reads for any tenant user, settings writes for `tenant_admin`. Implement the routes and the dev server mapping

## 8. Ingestion endpoints (`fleet-ingestion`)

- [x] 8.1 Write failing handler tests for `POST /k9/v1/heartbeats`: 202 with acknowledgement, 413 before parsing, 401 without credential, 403 for mismatch, 422 for schema, 426 for version, 429 with `Retry-After`, no body or credential in the captured logs
- [x] 8.2 Implement the handler using the K9 reference rules from `src/fleet-contract/` in the order of the requirement; make 8.1 pass
- [x] 8.3 Write failing tests for the batch route: 100 accepted, 101 `TOO_LARGE`, three ordered results with one invalid, relay cannot speak for a terminal. Implement
- [x] 8.4 Run the contract's reference-receiver conformance suite against this real handler (swap the receiver under test) and fix differences. Make it pass

## 9. Propagation measurement (`fleet-propagation-measurement`)

- [x] 9.1 Write failing DB tests for `fleet_propagation_sample`: PK `(tenant_id, node_id, seq)`, outcome check, cross-tenant probes. Write the changeset; make them pass; register in the harness
- [x] 9.2 Write failing unit tests for sample creation at ingest: cursor 123 to 124 with `appliedAt` 1007.5 and offset 500 ms gives applied time 1007.0, an unchanged cursor writes nothing, a duplicate delivery writes one
- [x] 9.3 Implement sample creation inside `ingestHeartbeat`; make 9.2 pass
- [x] 9.4 Write failing unit tests for resolution: measured 7,000 ms, offline in the window (990 then 1045), online throughout (1000, 1010, 1020), clock null or 1,500 ms or negative lag, not enrolled at commit, master failure keeps `pending`, `unavailable` after retention. Implement `resolveSamples` with the per-call limit and the command `fleet:resolve --tenant <id>`
- [x] 9.5 Write failing tests for the report (lags 3, 4, 4, 5, 6, 7, 8, 9, 12, 25 give 10 measured, 9 within 20 s, p50 6, p95 25, max 25; exclusion counts; empty window; other tenant's store 404; a 25 second lag is recorded and raises no error). Implement `GET /v1/fleet/propagation`

## 10. Retention (`fleet-read-model`)

- [x] 10.1 Write failing tests for `fleet:cleanup --tenant <id>`: transitions and samples older than the retention deleted, node state not heard for the node retention deleted while an enrolled terminal still shows `never_seen`, other tenants untouched. Implement
- [x] 10.2 Add the retention parameters to the typed config with defaults and document them

## 11. Isolation and end-to-end with the simulator

- [x] 11.1 Run `test:isolation` with the five new tables registered and the concurrent-pool run; fix findings
- [x] 11.2 Write the end-to-end test: the simulator runs the example fleet of 4 stores of 6 terminals for 5 simulated minutes into the real ingestion, with a scripted variant (a silent terminal, a terminal at `N1`, a dark store, a store with no terminals, a lagging cursor) and the API shows the expected statuses and reasons. Make it pass
- [x] 11.3 Write the 20 second mechanics test: the simulator applies an entry after 7 seconds and after 25 seconds; both are measured and reported, a node offline in the window is excluded and counted
- [x] 11.4 Refactor: remove duplicated fixtures, confirm no module imports `pg` outside `src/db/`

## 12. Review and Update Existing Unit Tests (MANDATORY)

- [x] 12.1 Review all tests of groups 1 to 11 for names that state input and expected result, independence from order, virtual clock, no hard-coded secrets
- [x] 12.2 Review the tests of the store registry, the terminal registry and the contract change that this change touches (`TerminalDirectory`, shared fakes) and update them
- [x] 12.3 Map every scenario of the four implemented capability specs to at least one test and write the mapping into the report of group 13 (list any scenario without a test and fix it). The `fleet-dashboard-ui` scenarios moved to `pos-tenant-admin-console-web` and are mapped there
- [x] 12.4 Re-run the shared drift check and confirm exit 0

## 13. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 13.1 Capture the pre-test baseline: row counts of every table, `databasechangelog` count, roles present
- [x] 13.2 Run targeted tests per group (`test:unit`, then `test:db`, then `test:isolation`) and record passed, failed and skipped
- [x] 13.3 Run the full `npm run verify` and record totals, runtime and flaky tests
- [x] 13.4 Verify the post-test state equals the baseline; restore with `db:reset` if not, and document it
- [x] 13.5 Create `openspec/changes/pos-tenant-admin-fleet-dashboard/reports/YYYY-MM-DD-step-13-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md` and the scenario mapping of 12.3
- [x] 13.6 Mark this group complete only after the tests pass and the report exists

## 14. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 14.1 Start the database (`db:up`), apply `db:migrate`, start `npm run dev` with the fake key set, the fake credential verifier and the fake master, and create tenant `T-A`, store `S01`, terminals `T-01` to `T-06` through the registry API
- [x] 14.2 POST heartbeats with the simulator as client over HTTP: one valid (202), a batch of 3 with one invalid, a body of another tenant (403), oversize (413), unknown field (422), version 3 (426), too frequent (429), no credential (401)
- [x] 14.3 GET the store list and the store detail: green, then silence one terminal for 31 seconds and see amber with `NODE_OFFLINE`, silence all and see red `STORE_DARK`, a store with no terminals grey
- [x] 14.4 Move a terminal to `N1` and to `N2` and see amber and red, advance the fake master head and see `PRICE_BEHIND` after the grace time
- [x] 14.5 GET node history with an open offline period, GET the propagation report after a simulated apply delay of 7 seconds
- [x] 14.6 Settings: PUT N 60 as `tenant_admin` (200), N 15 (422), as a plain user (403), read with another tenant's token (404 for another tenant's store)
- [x] 14.7 Run `fleet:resolve` and `fleet:cleanup` for the tenant and confirm other tenants are untouched
- [x] 14.8 Restore: stop the dev server, run `db:reset`, confirm the baseline of 13.1
- [x] 14.9 Record every curl command and response in `openspec/changes/pos-tenant-admin-fleet-dashboard/reports/YYYY-MM-DD-step-14-curl-verification.md`

## 15. E2E Testing with Playwright MCP (MANDATORY if applicable)

- [x] 15.1 N/A for this change: no user interface is built here. The Angular dashboard is built and E2E-tested by `pos-tenant-admin-console-web` (its Playwright step feeds this backend with the simulator). Record the reason in the report of group 14

## 16. Update Technical Documentation (MANDATORY)

- [x] 16.1 Update `CC_SUIT_TENANT_ADMIN/docs/api.md` (ingestion and fleet endpoints, reason codes, error codes, examples from group 14) and `docs/contracts.md` (K9 received, the master port, links to the contract files)
- [x] 16.2 Update `CC_SUIT_TENANT_ADMIN/CLAUDE.md`: the unit hosts the fleet read model, ingestion never calls the master, liveness uses receiver time only, no raw heartbeats are kept, no cross-tenant worker
- [x] 16.3 Write `docs/fleet-status-rule.md` in the repo: the colour rule, the thresholds and their defaults tagged [U], OQ-FD1
- [x] 16.4 Report to the specs workspace (not edited by this change): changes needed in `pos-master-terminal-feed` (latest-seq response carries `committedAt`), the open questions OQ-FD1 to OQ-FD9, and the factory manifest note (OQ-FD7)
- [x] 16.5 Run `openspec validate pos-tenant-admin-fleet-dashboard --strict` and fix findings

## Moved: Angular fleet dashboard (now `pos-tenant-admin-console-web`)

This section has no checkboxes on purpose. The capability `fleet-dashboard-ui` and its acceptance criteria moved
to `openspec/changes/pos-tenant-admin-console-web/specs/fleet-dashboard-ui/spec.md`; its tasks are group 8 of
`openspec/changes/pos-tenant-admin-console-web/tasks.md`, gated on the `/v1/fleet/*` routes of this change being
on `main`. Task 16.4 below reports to that change any API field the UI needs that D9 does not return.

## 17. Credential generation check and HTTP client of the master feed (security review round 1, job 023)

Source: findings M-3 of `factory/jobs/round-1-security-review.md` and the master routes of `CC_SUIT_MAESTRA/docs/terminal-feed.md`. Design: D8a.

- [x] 17.1 Update design D8a and the specs `fleet-ingestion` and `fleet-status-api` (artifacts first)
- [x] 17.2 Write failing tests for the generation and key-binding check in `ingestHeartbeat` (old generation after a new enrolment, no `cnf`); implement
- [x] 17.3 Write failing unit tests of `HttpMasterFeedHead` against a fake HTTP server (head, no entry, commit time, `SEQ_NOT_FOUND`, 500, redirect, invalid body, oversized body, timeout, header sent, key not in errors); implement
- [x] 17.4 Wire the adapter by `MASTER_FEED_URL` and `MASTER_FEED_SERVICE_KEY` (config tests, https rule), keep the file fake for local
