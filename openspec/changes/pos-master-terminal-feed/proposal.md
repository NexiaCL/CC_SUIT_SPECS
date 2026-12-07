# POS Master: Terminal Feed and Sync Contract K4 (increment 1.7)

## Why

A terminal sells offline on a local replica of the catalogue and prices. The master is the only
writer (C1) and must publish its data as a feed a terminal can pull: a snapshot per store, then
deltas since a cursor, safe to replay, safe out of order, verifiable by hash, versioned, and free of
cost, supplier and audit data (C6). Document 3 section 3.4 (K4, K7), Document 4 B13 and B3.12, and
the roadmap (`docs/pos-platform/04-roadmap.md`, section 5.1, row 1.7) define it. Phase 1 acceptance
criteria 1, 2 and 5 depend on this change.

## What Changes

- **Target repo**: `../CC_SUIT_MAESTRA` (factory name `cc-suit-maestra`). **Domain agent**: `cc-maestra-agent`.
- **Depends on**: 1.2 `pos-master-catalog-core`, 1.3 `pos-master-barcodes`, 1.4 `pos-master-price-engine`
  (their entities are the feed content) and transitively 1.0 and 1.1 (tenant partition, `store_ref`).
  `pos-master-costs` (1.5) and `pos-master-audit` (1.6) supply the "not terminal-visible" flags used
  by the C6 test. Sibling change names were taken from the `openspec/changes` listing and belong to
  other agents.
- `change_feed` append-only outbox with a **per-tenant monotonic `seq`** assigned inside the
  publishing transaction, equal to the `row_version` of the changed row (B3.12, B13.2).
- A feed publisher port that the services of 1.2 to 1.4 call, and an allowlist of terminal-visible entities (B13.1).
- **Snapshot per store**, labelled with the greatest `seq`, paged, each page with a **content hash**.
- **Delta since a cursor**, with **tombstones** (`RETIRE`), scope by store, hash per page, full
  snapshot instead of a delta when the cursor is older than the oldest retained entry.
- **Schema version and compatibility window**: the master serves the current and the previous
  version for the window; a client states the highest version it understands (C10).
- **Heartbeat of the version in use**: a terminal reports cursor and schema version, the master stores the latest per terminal. (Round 5 adds the fleet heartbeat K9 to the customer console unit. The two overlap on the cursor, see OQ-F16.)
- **Latest seq and commit time queries** (round 5): a cheap query of the greatest `seq` visible to a store with its commit time, and the commit time of a given `seq`, used for hints and for the 20 second measurement.
- **Contract K4** (and **K7** data: tax mapping, country profile rounding data, price evaluation
  parameters as data) as a JSON Schema file in the repo, with **consumer-driven contract tests** and a
  **mock terminal client** in the test suite that implements the apply rule.
- **Contract C6**: no cost, supplier or audit data in any snapshot or delta.

### Out of scope for Phase 1 but planned

This change does not specify the following increments of the roadmap table (section 5.1). They are
listed so the plan is visible. No task in this change implements them.

| Inc | Name | Status |
|---|---|---|
| 1.8 | Import and optional SAP B1 adapter | Not in the MVP (decision D-R8, round 4 of `answers.md`, 2026-12-03). Not specified. It stays planned for after the MVP. OQ-D4-11 and OQ-D4-18 stay open until it is scheduled. |
| 1.9 | Phase 1 exit check | Not yet specified. End-to-end check, the 50,000-variant snapshot timing on a reference terminal fixture, archive of the changes, contract tests green in both pipelines. Needs 1.0 to 1.7. |

Also not built here: the POS-side consumer (Phase 2, repo `CC_SUIT_POS`), the branch server relay,
terminal enrolment and device credentials (terminal enrolment is now the change
`pos-tenant-admin-terminal-registry`), the hint socket and gateway itself, hash chains, and any admin UI.

### The change hint and the 20 second target (round 5, 2026-12-03)

Earlier text of this change listed push notification of new versions as out of scope. Decisions round 5
of `answers.md` make the change hint part of the MVP and set a target: a price saved in the master is
visible at the terminal within 20 seconds. The hint channel (an outbound socket opened by the branch
server, carrying hints and heartbeats) and the fleet status contract are specified by the changes
`pos-fleet-status-contract` (contract K9) and `pos-tenant-admin-fleet-dashboard`, and the target and its
measurement are in `docs/pos-platform/02-technical-architecture.md` section 6.12. This change still does
not build the socket or the gateway. It adds the two things the master must offer for them:

- A **cheap latest-seq query** per store, returning only the greatest `seq` visible to the store and its
  commit time, with no entity data. The gateway builds the hint from it, and a hint carries only the new
  `seq`, never data. The feed endpoints keep delivering the data by pull.
- The **commit time of a given `seq`** is queryable. It is the start point of the 20 second measurement:
  the `committed_at` of the feed entry whose `seq` equals the `row_version` of the price version.

How the gateway learns that the master committed (a post-commit notice, or polling the cheap query) is not
decided here (OQ-F15). The cheap query makes both possible.

## Capabilities

### New Capabilities
- `change-feed`: append-only per-tenant feed, monotonic `seq`, scope, tombstones, retention, visibility allowlist (C6).
- `terminal-snapshot`: full snapshot per store, labelled, paged, hashed.
- `terminal-delta`: delta since a cursor, apply rule, out-of-order and replay safety, reset to snapshot.
- `feed-contract`: K4 and K7 schema, schema version, compatibility window, decimal encoding, consumer-driven tests, mock terminal client.
- `terminal-heartbeat`: report and store of the version in use.

### Modified Capabilities
None.

## Impact

- Repo `../CC_SUIT_MAESTRA` only.
- Shared contract **K4/K7** (master to POS). Propagation required to `cc-suit-pos`: the contract
  schema and fixtures must be imported by its consumer tests in Phase 2. No edit is made there by this change.
- The services of increments 1.2 to 1.4 must call the feed publisher. This change provides the port
  and a conformance test. The wiring tasks live in this change as small adapters (see tasks section 4)
  only if those services are already merged, otherwise as handoff items.
