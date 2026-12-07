# MFL hot standby (M08): replication, controlled promotion, own sub-range, update the standby first

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change M08 of `architecture.md`. Roadmap increment 2S.6. Decision D5 (doc 3 sections 7.4 and 9.7): PostgreSQL on the branch server gives the standby a streaming-replication story. Risk R-1 guard (d) at the scale of this lane, acceptance criteria 1 (uniqueness) and 4 (promoted standby uses only its own range).

- **Target repo**: `../CC_SUIT_MFL` (factory name `cc-suit-mfl`, domain agent `cc-mfl-agent`).
- **Roadmap increment**: 2S.6.
- **Wave**: 4, lane L13. Database lane with its own Docker project (two PostgreSQL containers, ports 55437 and 55438, `parallel-plan.md` section 1).
- **Depends on**: M06 (local instance image, host superset, backend seams D8a, relay), M05 (store, engine), M04 (lease defaults), E6 (reserved ports), E7 (`InstanceKind` `standby`).
- **Depended on by**: M10 (the standby is a checking instance, already covered there), M11 (levels), P23 (50,000-request run), P25.
- **Frozen inputs** (read only):
  - `docs/pos-platform/02-technical-architecture.md` sections 7.2 (instances), 7.4 ("A promoted standby never continues the primary's counter: it uses its own sub-range"), 7.6.1 case e, 9.5, 9.7 (branch server, hardware minimum, update strategy), ADR-008; roadmap 2S.6.
  - `openspec/changes/pos-mfl-local-instance/` (M06): `design.md` D8 (host superset), D8a (backends), D4 (custody), D5 (lease installer), D6 (sidecar and restore guard).
  - `openspec/changes/pos-mfl-instance-core/` (M05): canonical schema (`instance_lease.state` is text with no CHECK on values), audit events.
  - `openspec/changes/pos-mfl-scaffold/` (E6): D8 (ports 55437 and 55438 reserved for lane L13; one project per lane), D4 (extension folder `standby`), F-4 (extension lanes own no changelog folder).
  - `openspec/changes/pos-mfl-admin-api-contracts/` (E7b): `instance.v1.yaml` (`getLocalHealth`, `getLocalStatus` blockers; OQ-AP-11: a standby uses the same file with `instance.kind` `standby`).
- **Owned paths** (lane L13, restricted to this change): `services/local-instance/src/extensions/standby/**`, `deploy/standby/**`, `packages/mfl-core/src/standby/**`.

## Why

A store with one branch server stops signing when that server dies, and falls to the cloud instance (N1). A hot standby keeps N0-like service on the LAN. The number-uniqueness answer is simple because the standby never touches the primary's range: it signs only from a sub-range that fiscal-config leased to it as a separate instance. What needs care is everything around it: a replica is read-only, so its own custody, identity and reserved lease live outside the replicated database; promotion must be explicit and checked; and an update must go to the standby first.

## What Changes

- **Replication** (`deploy/standby/`): two PostgreSQL 16 containers (primary 55437, standby 55438, both on `127.0.0.1`), streaming replication with a physical slot, hot standby, asynchronous by default, optional synchronous mode, scripts to build the replica, a runbook.
- **Standby role** (`src/extensions/standby/`): sets role `standby` through the backend seams; a file vault (`FileItemStore`) for custody, identity and the reserved lease; `ReplicationMonitor`; reads on the replica (`consult`, `folioStatus`, `reconcile`, `submissionStatus`) with signing blocked until promotion.
- **Promotion** (`packages/mfl-core/src/standby/`, CLI `standby:promote`): a pure `planPromotion` with named preconditions, `PromotionExecutor` and `ReplicationProbe` ports, activation of the reserved own lease, closing of the primary's leases in the promoted copy, audit events, forced mode with a reason.
- **Update the standby first**: a version rule checked at promotion and at switchover, a planned switchover procedure and its test.
- **Uniqueness run**: 10,000 requests over primary, promoted standby and cloud engines with seeded timing, a hard kill of the primary, zero duplicates and every number inside its own range; the deliberately overlapping range fails the test.
- **Fault tests**: replica lag, primary kill, replica restart, base backup rebuild of the old primary.

Not built: the production branch-server bundle and image signing (POS Phase 3, ADR-008), the console button to promote (no E7b route exists, finding F-1), automatic promotion (off, finding in design D4), the 50,000-request run (P23).

## Capabilities

### New Capabilities

- `standby-replication`: topology, configuration, replica role, vault, monitor, read behaviour.
- `standby-promotion`: preconditions, procedure, forced mode, switchover, update-the-standby-first, old primary.
- `standby-range-uniqueness`: own sub-range rules and the uniqueness run.

### Modified Capabilities

None.

## Impact

- Only `../CC_SUIT_MFL` is written. No table is added (E6 finding F-4 default holds: version and promotion facts are audit events that replicate with the database).
- Docker: two PostgreSQL containers at `mem_limit` 256m each for this lane plus Node processes for the instances; project name `027-cc-suit-mfl-standby` (own project per `parallel-plan.md` section 1); `docker compose down -v` at the end.
- Findings for the S-3 reviewer (not added here): F-1 the console cannot promote because E7b has no route for it; promotion is a CLI on the standby host (design D4); F-2 M06 gained the backend seams for this change (design D8a of M06); F-3 E7b `getLocalStatus` blockers have no value for "standby not promoted"; the standby reports `no_lease` before promotion (design D2); F-4 an old primary that returns after a promotion needs a fencing signal from the platform; the default is the runbook (rebuild as a standby), numbers stay safe because ranges are disjoint, and a duplicate sale is covered by ADR-007; F-5 automatic promotion is a split-brain choice and is off by default.
- Tax and SII statements: none asserted. Whether the SII accepts documents signed under a standby's own sub-range is the same UNCONFIRMED user statement as for any lease (OQ-3, round 3: "a CAF can be split between instances"), with the same fallback (one CAF per instance).

## Open questions (defaults taken, see `design.md`)

OQ-M08-1 asynchronous replication by default; OQ-M08-2 manual promotion by default; OQ-M08-3 maximum acceptable lag at promotion; OQ-M08-4 vault format; OQ-M08-5 version rule; OQ-M08-6 PostgreSQL major version.
