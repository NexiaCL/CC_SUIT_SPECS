# Fleet Status Contract K9 (Heartbeat, Hint, Shared Schema and Node Simulator)

## Why

Decisions round 5 (`factory/jobs/003-pos-platform-discovery/answers.md`, 2026-12-03) add a fleet status
contract, K9. Branch servers and terminals report their state, the cloud derives online or offline from a
missing heartbeat for N seconds, and the same connection carries the change hint that lets a price reach
a terminal within 20 seconds. The customer console unit (`CC_SUIT_TENANT_ADMIN`) shows the fleet to the
customer: each store with a green, amber or red indicator and its terminals underneath.

The POS unit does not exist yet (Phase 2), but the contract, the read model and the dashboard API are
Phase 1 work against simulated nodes (roadmap increments 1.11 and 1.12). A contract that two repositories
build against needs one schema, golden examples, a simulator that produces valid and invalid traffic, and
consumer-driven tests, written before either side. This change delivers exactly that and no runtime
service.

Documents: `docs/pos-platform/02-technical-architecture.md` sections 3.4 (K9 row and K9 detail), 6.4, 6.9
and 6.12, `01-functional-architecture.md` sections 9.1 and 9.7, `04-roadmap.md` increment 1.11.

## What Changes

- **Schema package**: JSON Schemas for the heartbeat, the hint, and the socket frames (heartbeat, hint,
  acknowledgement, rejection), golden examples, closed schemas, size limits, schema version 1. Heartbeat
  fields: node id, tenant, store, node type (branch server or terminal), connectivity state S0 to S5,
  price and catalogue cursor and the schema version in use, queue depth and age of the oldest item,
  signing level N0, N1 or N2, package version, clock offset, sent-at. Two additions needed by the
  decisions and flagged in `design.md`: the time the cursor was applied (the stop point of the 20 second
  measurement) and a message id (duplicate handling).
- **Hint message**: carries tenant, store, the new latest `seq` and the time sent. It never carries data.
- **Transport rules**: one outbound socket opened by the node carries heartbeats up and hints down, plain
  HTTP heartbeat is the fallback, a terminal behind a branch server is relayed with its own credential,
  a store with no branch server has its terminals talk to the cloud directly. Authentication by device
  credential, tenant scoping, size limits and a minimum interval per node.
- **Liveness derivation rule**: online or offline from a missing heartbeat for N seconds, N configurable,
  with hysteresis on the way up, as a pure reference function with shared test vectors.
- **Node simulator** (test support module) that produces heartbeats for any number of stores and
  terminals, with scripted silences, flaps, lagging cursors, signing levels and clock offsets, on a
  virtual clock.
- **Consumer-driven contract tests**: consumer expectation files for the fleet read model and for the
  hint gateway, verified against the simulator and the golden examples, in both directions.
- **No personal data**: schemas have no field that can carry an email, a name or a token, and a scan test
  proves it.

Out of scope, listed in `design.md`: the ingestion endpoint and the read model (`pos-tenant-admin-fleet-dashboard`),
the real socket gateway and the POS side producer (Phase 2, `CC_SUIT_POS`), the master latest-seq and
commit-time queries (`pos-master-terminal-feed`), device credential issuance (`pos-tenant-admin-terminal-registry`
and OQ-21), alert routing, and any user interface.

## Capabilities

### New Capabilities

- `fleet-heartbeat-schema`: heartbeat and hint content, closed schemas, enumerations, limits, privacy, versioning.
- `fleet-transport-and-auth`: frames, outbound socket, HTTP fallback, relay by a branch server, authentication, tenant scoping, rate and size limits.
- `fleet-liveness-derivation`: online or offline from a missing heartbeat, N, hysteresis, reference function and vectors.
- `fleet-simulator-and-contract-tests`: node simulator, golden examples, consumer expectations and two-way verification.

### Modified Capabilities

None.

## Impact

- **Target repository**: `../CC_SUIT_TENANT_ADMIN`, domain agent `cc-tenant-admin-agent`. Branch `main`. The schema is kept in `contracts/k9/` and the simulator in `test-support/k9/`, as the K3 files are (`pos-tenant-admin-store-registry`).
- **Depends on**: `pos-platform-dev-environment` (task groups 1 to 8 and tasks 10.6 to 10.11: scaffold, harness for `CC_SUIT_TENANT_ADMIN`). No other change is required. It does not need the store registry or the terminal registry.
- **Depended on by**: `pos-tenant-admin-fleet-dashboard` (ingestion, read model and API), the Phase 2 POS producer and the hint gateway (import the schemas, examples and simulator as fixtures), and `pos-master-terminal-feed` (the latest-seq response must be usable as a hint).
- **Contracts published**: K9 (owner `CC_SUIT_TENANT_ADMIN`, consumers: its own read model, the POS unit as producer and gateway). **Consumed**: K2 for the credential key set, through a port (OQ-K2).
- **Data**: none. This change adds no table, so no Liquibase changeset.
- **Propagation**: `factory/config.yaml` `sharedContracts` has no K9 entry yet. It should list `pos-fleet-status` with owner `cc-suit-tenant-admin` and consumer `cc-suit-pos`. This change does not edit the factory manifest (see open questions).
- **Legacy**: the legacy changes are archived and the platform is built from zero. Nothing outside `openspec/changes/pos-fleet-status-contract/` is touched in this specs repository.
