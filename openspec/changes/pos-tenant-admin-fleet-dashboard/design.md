# Design: Fleet read model, API and dashboard capability

Target repo: `../CC_SUIT_TENANT_ADMIN` (agent `cc-tenant-admin-agent`). Sources: `answers.md` (decisions
round 5), `docs/pos-platform/01-functional-architecture.md` sections 9.1 and 9.7,
`02-technical-architecture.md` sections 3.4 (K9), 6.9, 6.12, 9.4, `04-roadmap.md` increment 1.12 and Phase 2
acceptance criteria 11 and 13, `pos-fleet-status-contract` (schema, liveness rule, simulator),
`pos-tenant-admin-terminal-registry` (expected terminals), `pos-tenant-admin-store-registry` (stores, roles,
token verification, data-access patterns), `factory/config.yaml` `uxRules`.

## Context

K9 is the contract. This change is its receiver: it stores what nodes report, derives liveness, and answers
the console. Phase 1 has no real node, so every test uses the simulator of `pos-fleet-status-contract`.
The rules of Deliverable 3 that bind this change: the tenant comes from a verified credential or token, never from a body; a heartbeat
is a status and is never buffered; liveness is derived from the receiver's clock; the dashboard is not in the sale path.

## Goals / Non-Goals

**Goals**

- A read model that is correct for the 4 stores x 6 terminals example under simulated faults.
- An explicit, testable rule for the colour of a store, with reasons, adjustable per tenant.
- The 20 second measurement as data: lag per node and per feed entry, exclusions by reason.
- An API a dashboard can call without computing anything itself.

**Non-Goals** (see open questions)

- The Angular dashboard (moved to `pos-tenant-admin-console-web`), the socket gateway, the POS producer, alerting and
  notification, background workers across tenants, a price-only version distinction.

## Decisions

### D1. Handlers over ports, local dev server

As in the store registry D1. Ports: `Clock`, `TokenVerifier`, `DeviceCredentialVerifier` (from the contract
change, a fake in tests), `MasterFeedHead` (new: `getHead(tenantId, storeId)` returns the greatest feed
`seq` visible to the store and its commit time, and `getCommitTime(tenantId, seq)`; a fake in Phase 1, a
client of `pos-master-terminal-feed` later), `TerminalDirectory` (reads the terminals of a store from the
registry). Response bodies follow `docs/backend-standards.md`. REST bodies are snake_case like the store API.

### D2. Data model (Liquibase, one changeset per table, tenant-table template)

All tables are tenant scoped with forced row-level security. Changeset numbers continue after the highest
one of the terminal registry change.

| Table | Notes |
|---|---|
| `fleet_node_state` | PK `(tenant_id, node_id)`. `store_id`, `node_type`, `last_received_at` (receiver clock), `last_sent_at`, `last_message_id`, `connectivity_state`, `cursor_seq`, `cursor_schema_version`, `cursor_applied_at`, `queue_depth`, `queue_oldest_age_seconds`, `signing_level`, `package_version`, `clock_offset_ms`, `run_count` and `was_offline` (hysteresis, D4), `first_seen_at`. One row per node, replaced by each accepted heartbeat. |
| `fleet_liveness_transition` | `(tenant_id, node_id, at, from_state, to_state)`. Written at ingest only (D4). Retention window (D8). |
| `fleet_propagation_sample` | PK `(tenant_id, node_id, seq)`. `store_id`, `applied_at_receiver` (applied time converted to the receiver clock), `committed_at` (null until resolved), `lag_ms`, `outcome`, `received_at`. |
| `fleet_store_head` | PK `(tenant_id, store_id)`. `latest_seq`, `committed_at`, `observed_at`. A cache of the master's answer, refreshed on read (D6). |
| `fleet_setting` | PK `tenant_id`. Optional overrides of the parameters of D5 and D4. A null column means the default from configuration. |

No raw heartbeat is stored. The read model keeps only the latest state, the transitions and the samples.

### D3. Ingestion

`ingestHeartbeat(claims, message, receivedAt)` is transport-neutral and is what the Phase 2 socket gateway will call.
The HTTP handlers `POST /k9/v1/heartbeats` and `POST /k9/v1/heartbeats:batch` apply the wire rules of
`pos-fleet-status-contract` in this order: size check, credential verification, schema validation, version
check, credential and body agreement, minimum interval, then ingestion under `withTenant(claims.tenantId)`.
The upsert is one transaction. A message with the same `messageId` as the last stored one is acknowledged and
changes nothing. A heartbeat from a node that no registered terminal and no known branch server matches is
accepted (a branch server is learned from its first heartbeat, OQ-FD4) when the credential is valid and its
terminal id exists in the registry as `enrolled`; a heartbeat for a retired terminal is refused 403. The node
is stored under the tenant of the credential, so cross-tenant writes are impossible.

### D4. Liveness, stored state and the reference function

At read time the liveness of a node is `never_seen`, `online` or `offline` from `last_received_at`, the
tenant's N and M and the stored `run_count` and `was_offline`:

- no row: `never_seen`;
- now minus `last_received_at` greater than N: `offline`;
- otherwise `online` if `was_offline` is false or `run_count` is at least M, else `offline` (recovering).

At ingest: gap = receive time minus the previous `last_received_at`. If gap is greater than N the node was
offline: set `was_offline` true, `run_count` 1 and write transition `online` to `offline` at previous receive
time plus N. Otherwise increase `run_count` (capped at M). When `was_offline` is true and `run_count`
reaches M, set `was_offline` false and write transition `offline` to `online` at the receive time. A first
ever heartbeat sets `was_offline` false. A property test generates random heartbeat histories and asserts
that this stored-state derivation equals the pure reference function of `pos-fleet-status-contract` and the
shared vectors. There is no sweeper: a node that never returns has no recorded `offline` transition, so the
history API adds the open period `offline since last_received_at + N` when it builds the answer.

### D5. Store status rule (decision asked by the brief, proposal [U], OQ-24)

Definitions for one store. **Expected nodes**: every `enrolled` terminal of the store in the registry, and
the branch server if the read model has ever received a heartbeat from one for the store (OQ-FD4). Terminals
in `pending_enrolment` are listed as not enrolled and never affect the colour. A node is **offline** when its
liveness is `offline` or `never_seen`. A node is **behind** when the store head (D6) has a latest seq greater
than the node's cursor and the head was committed more than `behindGraceSeconds` ago (default 30, which is
the 20 second target plus a margin [U]). The number shown is the head seq minus the cursor seq, in feed
sequence numbers (OQ-FD5).

| Status | Rule (first match wins) |
|---|---|
| grey | The store expects no node (no enrolled terminal and no known branch server). Reason `NO_NODES` |
| red | No expected node is online (reason `STORE_DARK`), or any online node reports signing level `N2` (reason `SIGNING_N2`) |
| amber | Not red, and any of: an expected node is offline (`NODE_OFFLINE`); an online node reports `N1` (`SIGNING_N1`); an online node is behind (`PRICE_BEHIND`); an online node has `queue.oldestAgeSeconds` above `queueAgeAmberSeconds` (`QUEUE_OLD`, default 300 [U]); an online node has an absolute clock offset above `clockOffsetAmberMs` (`CLOCK_DRIFT`, default 60,000 [U]); an online node reports a connectivity state other than `S0` or `S4` (`CONNECTIVITY_DEGRADED`) |
| green | None of the above |

The status carries the list of every reason that applies, not only the first, so the dashboard can say why.
The status is not the colour only: the API returns the word. Thresholds are per-tenant settings with
defaults from configuration. A silent store cannot distinguish an uplink failure from a power failure
(functional section 9.1), and the rule says `STORE_DARK` for both.

### D6. Store head and "behind"

For each store in a status request the API refreshes `fleet_store_head` through `MasterFeedHead.getHead` if
its `observed_at` is older than `headTtlSeconds` (default 5 [U]). If the master is unavailable the cached
value is used and the answer carries `head_stale` true with the age. With no value at all, the behind
check is skipped and the status carries the note `HEAD_UNKNOWN`. The master never receives a heartbeat from
this unit and ingestion never calls the master, so a master outage cannot stop ingestion.

### D7. Propagation measurement

When a heartbeat advances a node's cursor from `a` to `b`, ingestion writes one sample for `(node, b)` with
`outcome` `pending`. The sample records the applied time converted to the receiver clock
(`cursor.appliedAt` minus `clockOffsetMs`). Resolution is lazy: a read of the propagation report, or the
command `fleet:resolve --tenant <id>`, asks `MasterFeedHead.getCommitTime(tenantId, b)` for the pending samples (bounded count per call),
sets `committed_at` and `lag_ms = applied_at_receiver - committed_at`, and sets the outcome:

| Outcome | Rule |
|---|---|
| `measured` | Lag computed and the node was online throughout the window |
| `excluded_offline` | Between the commit and the report, the node was silent for more than N seconds (the time since the later of the previous heartbeat and the commit, to this heartbeat, exceeds N) |
| `excluded_clock` | The offset is null or its absolute value exceeds `clockOffsetLimitMs` (default 1,000 [U]), or the lag would be negative |
| `excluded_not_enrolled` | The terminal was not `enrolled` at the commit time |
| `unavailable` | The master could not give the commit time before the retention window ended |

The report gives, per store and for the tenant, the number of samples per outcome, and for `measured` the
share within 20 seconds, the p50, the p95 and the maximum lag. Limits: only the newest entry of the applied
page is measured, so a node that applied several entries in one page is measured on the last one; in the
normal hint path each commit triggers its own pull, so the last entry is the trigger (OQ-FD5). The feed
sequence covers every entity, not only prices, so the report is about feed changes and not price
entries alone. Master and receiver clocks are assumed to be synchronised by the platform.

### D8a. Device credential check and the master client (security review round 1, M-3, job 023)

- Ingestion rejects a heartbeat whose credential `generation` differs from the `credential_generation` of the
  terminal in the registry, and a credential that carries no `cnf` key binding (reason `CREDENTIAL_REVOKED`, 401,
  same code as an unknown credential for the caller). A reissue followed by a new enrolment therefore never
  revives the old credential. The `generation` and `cnf` claims are part of the device credential contract (see D12 of
  `pos-tenant-admin-terminal-registry`).
- The real `MasterFeedHead` adapter is an HTTP client of `pos-master-terminal-feed` (`docs/terminal-feed.md` of the
  master): `GET /feed/v1/tenants/{tenantId}/stores/{storeId}/head` answers `{ latestSeq, committedAt }` (404 `STORE_NOT_FOUND` or
  `committedAt` null: no entry, so `null`); `GET /feed/v1/tenants/{tenantId}/commit-time?seq=` answers `{ seq, committedAt }`, and
  404 `SEQ_NOT_FOUND` is `null`. Header `X-Service-Key` carries the static key (local stand-in for IAM). The client uses
  an `https` base URL (plain `http` only to localhost in the `local` stage), a timeout (default 2 s) and a response size
  cap (64 KiB), never follows redirects, validates the answer with a schema and rejects (so the dashboard shows the
  master as unavailable) on any other status, timeout or invalid body. The key is never logged. It is selected by
  `MASTER_FEED_URL` with `MASTER_FEED_SERVICE_KEY` (at least 32 characters); without `MASTER_FEED_URL` the file fake is used (local only).

### D8. Retention

Liveness transitions and propagation samples are kept for `historyRetentionDays` (default 30 [U]). Node state
rows that have not been heard for `nodeRetentionDays` (default 90 [U]) are deleted. `fleet:cleanup --tenant <id>`
performs it. No background worker runs across tenants in this change: every operation is on one tenant, as an
HTTP request or a command with an explicit tenant id. A scheduler that runs the commands for every tenant is
an infrastructure change (OQ-FD6).

### D9. API

`GET /v1/fleet/stores` (cursor pagination by store code, filter `status`), `GET /v1/fleet/stores/{storeId}`
(store summary, the branch server if known, and the terminals), `GET /v1/fleet/stores/{storeId}/nodes/{nodeId}/history?window=`
(transitions and the open offline period, flap count), `GET /v1/fleet/propagation?store_id=&window=`,
`GET` and `PUT /v1/fleet/settings`. Reads need any authenticated user of the tenant, settings writes need
role `tenant_admin`. The tenant comes only from the verified K2 token. Another tenant's store id gives 404.
Responses carry `as_of` (the receiver time used) so a client can show data age. Fields of a terminal row:
`terminal_id`, `code`, `name`, `registry_status`, `liveness`, `last_seen_at`, `last_seen_age_seconds`,
`connectivity_state`, `signing_level`, `feed_cursor_seq`, `seq_behind`, `behind` (boolean), `queue_depth`,
`queue_oldest_age_seconds`, `package_version`, `clock_offset_ms`, `flaps_last_hour`. No PIN, no credential,
no per-sale data.

### D10. Dashboard UI: moved to `pos-tenant-admin-console-web`

The Angular dashboard (capability `fleet-dashboard-ui`) is specified and built by
`pos-tenant-admin-console-web` (Angular 21 in `CC_SUIT_TENANT_ADMIN/web/`, decisions round 6). That change owns
the UX rules of `factory/config.yaml` for the page (loading state, visible errors, disabled buttons, status
never by colour alone) and the refresh behaviour. This change owns what the page reads: the fleet API of D9, its
field names and the reason-code enumeration of D5. A field the UI needs and D9 does not return is a change to
this API, raised through this change, not a value the UI invents. This change implements no UI.

### D11. Mandatory OpenSpec steps

Curl testing is applicable to the ingestion and API endpoints, with the simulator as client (task group 14). Playwright is not applicable to this change because no UI is built. The UI change `pos-tenant-admin-console-web`
includes it, with the simulator feeding this backend. Reports go in `openspec/changes/pos-tenant-admin-fleet-dashboard/reports/`. The backend test runner is jest; the console under `web/` uses Vitest (OQ-FD7 is settled by decisions round 6).

## Relation to legacy changes

The legacy changes `tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation` and `pos-punto-de-venta` are archived (decision round 4 of `answers.md`, 2026-12-03, under `openspec/changes/archive/2026-12-03-*`) and the platform is built from zero. This change does not edit them and shares no table, API or code with the old suite.

## Risks / Trade-offs

| Risk | Mitigation |
|---|---|
| Stored-state liveness drifts from the reference rule | Property test against the reference function and the shared vectors |
| A forged heartbeat marks a store green | Credential per node, tenant from the credential, body must agree, terminal must be enrolled |
| The master is down and the dashboard shows nothing about prices | Cached head with an age, `HEAD_UNKNOWN`, ingestion never depends on the master |
| The colour rule is not what the user wants | Rule and thresholds are explicit, per-tenant, tagged [U], reasons are returned (OQ-24) |
| Samples measure only the newest entry of a page | Stated limit, OQ-FD5 |
| Flood of heartbeats from many nodes | Size limit, minimum interval, one row per node, no raw storage |
| No cross-tenant job | Per-tenant commands, scheduler later (OQ-FD6) |
| Personal data in telemetry | Closed schema, scan test, no raw heartbeat kept |

## Open questions

| Id | Question | Default used here |
|---|---|---|
| OQ-FD1 | Thresholds of the store colour (OQ-24 of Deliverable 3) | The rule of D5, tagged [U] |
| OQ-FD2 | Values of N, the heartbeat interval and M per tenant (OQ-23, OQ-K6) | Defaults from configuration with per-tenant override |
| OQ-FD3 | Retention values | 30 days of history, 90 days of node state [U] |
| OQ-FD4 | A branch server is not in a registry: known from its first heartbeat, never retired | Learned from the first heartbeat. A decommissioned server would show offline until a retirement is defined |
| OQ-FD5 | "Price version behind" is shown as feed sequence numbers behind, and the measurement samples the newest entry | As stated in D5 and D7. A price-only distinction needs the master to tag entries |
| OQ-FD6 | Scheduling of per-tenant commands and alerting | Later infrastructure change |
| OQ-FD7 | The factory manifest listed `cc-suit-tenant-admin` as an Angular and Vitest project while the backend uses Jest | Settled by round 6: the repo has a Jest Node backend and an Angular 21 console in `web/` (Vitest). The manifest stack lists both |
| OQ-FD8 | Role needed to read the fleet when store-scoped roles exist (a store manager seeing only a store) | Any user of the tenant, as for stores |
| OQ-FD9 | The master heartbeat to `terminal_sync_status` (OQ-F5 of the master change) duplicates the cursor report of K9 | Both exist on paper, not decided here (OQ-K9) |
