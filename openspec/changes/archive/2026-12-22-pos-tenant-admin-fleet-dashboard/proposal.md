# Tenant Administration Fleet Dashboard: Read Model and API (Phase 1, Against Simulated Nodes)

## Why

Decisions round 5 (`factory/jobs/003-pos-platform-discovery/answers.md`, 2026-12-03) add a fleet
dashboard to `CC_SUIT_TENANT_ADMIN`: each store appears with a green, amber or red indicator and its
terminals underneath, with the price version behind and the signing level N0, N1 or N2. The full
dashboard is built in Phase 2 against real nodes. In Phase 1 the contract (K9, change
`pos-fleet-status-contract`) and the read model are built against simulated nodes (roadmap increment 1.12).

This change delivers the backend half: receiving K9 heartbeats, keeping the latest state of every node,
deriving online or offline from a missing heartbeat, keeping a short history for flapping, measuring how
long a price takes to reach a terminal (the 20 second target), and a per-tenant API that tells a dashboard
what to show and why. The Angular dashboard is specified and built by `pos-tenant-admin-console-web`.

## What Changes

- **Ingestion**: `POST /k9/v1/heartbeats` and `POST /k9/v1/heartbeats:batch` (the HTTP fallback of K9)
  and a transport-neutral ingestion function that the Phase 2 socket gateway will call. Authentication by
  device credential through a port, tenant from the credential, limits and rejection codes of K9.
- **Read model**: the latest state per node (`fleet_node_state`), liveness derived at read time with the
  rule and the shared vectors of K9, a history of liveness transitions for flap counting, and a short
  retention. Raw heartbeats are not kept.
- **Store status rule**, explicit and configurable: green, amber, red, and grey when a store expects no
  node, each with a list of reason codes (proposal [U], OQ-24). Terminals are listed under their store with
  liveness, state S0 to S5, price version behind, signing level, last seen and queue depth.
- **Fleet API** for tenant users: stores with status, one store with its branch server and terminals, the
  liveness history of a node, a propagation summary, and tenant settings (N and the other thresholds).
- **Propagation measurement**: from the commit time of a feed entry in the master (queried through a port)
  to the time the node applied it (reported in the heartbeat), with exclusions reported by reason, for the
  20 second target (`02-technical-architecture.md` section 6.12).
- **Per-tenant authorization** from the K2 token, forced row-level security on every tenant table,
  retention commands, Liquibase changesets, TDD tasks.
- **Dashboard UI** (capability `fleet-dashboard-ui`): **moved** to the change `pos-tenant-admin-console-web`
  (decisions round 6: every front end is Angular, the console lives in `CC_SUIT_TENANT_ADMIN/web/`). The
  requirements and scenarios now live in
  `openspec/changes/pos-tenant-admin-console-web/specs/fleet-dashboard-ui/spec.md`. This change keeps the
  backend half and the API contract (`/v1/fleet/*`) that the UI consumes. No UI task is in this change.

Out of scope, listed in the open questions of `design.md`: the socket gateway and the POS producer
(Phase 2), alert routing and notification, branch server registration, a price-only distinction of the
version behind, any cost or sale data.

## Capabilities

### New Capabilities

- `fleet-ingestion`: HTTP ingestion of K9 heartbeats, authentication, scoping, idempotency, limits.
- `fleet-read-model`: latest state per node, derived liveness, transitions, history window, retention.
- `fleet-status-api`: store status rule, terminals under a store, API, settings, per-tenant authorization.
- `fleet-propagation-measurement`: commit-to-apply lag samples, exclusions, report.

### Modified Capabilities

None.

## Impact

- **Target repository**: `../CC_SUIT_TENANT_ADMIN`, domain agent `cc-tenant-admin-agent`. Branch `main`.
- **Depends on**: `pos-fleet-status-contract` (schemas, simulator, liveness function and vectors),
  `pos-tenant-admin-terminal-registry` (the terminals that are expected under each store),
  `pos-tenant-admin-store-registry` (stores, `tenant_ref`, roles, token verification), and for the master
  side `pos-master-terminal-feed` (the latest-seq and commit-time queries, behind a port with a fake in Phase 1).
- **Depended on by**: `pos-tenant-admin-console-web` (its dashboard group is gated on this change's routes being on `main`), the Phase 2 POS producer and gateway, Phase 3O.
- **Contracts consumed**: K9 (receiver and owner), K2, K4 queries of the master through a port. **Published**: the fleet API for the console.
- **Data**: new tenant tables `fleet_node_state`, `fleet_liveness_transition`, `fleet_propagation_sample`,
  `fleet_store_head`, `fleet_setting` (RLS forced). No operations table.
- **Legacy**: the legacy changes are archived and the platform is built from zero. Nothing outside
  `openspec/changes/pos-tenant-admin-fleet-dashboard/` is touched in this specs repository.
