# Design: MFL hot standby (M08)

## Context

Doc 3 section 7.4: "A promoted standby never continues the primary's counter: it uses its own sub-range." Section 7.6.1 case e: a lagging replica promoted would, if it shared the primary's range, reuse a number with different content; separate sub-ranges turn that case into the two-documents-one-sale case of ADR-007. The standby is "an optional hot standby per store"; the engine and image are those of M06.

## Goals / Non-Goals

**Goals**: a standby that can take over signing in a bounded, checked, audited way; no way for it to use the primary's numbers; an update order that does not break replication.
**Non-Goals**: production packaging, automatic failover, a console action, fencing hardware, the 50,000-request run.

## Decisions

### D1. Topology and replication

One store, two hosts. Each host runs the `local-instance` image and a PostgreSQL 16 cluster (the version of E6 compose, `postgres:16.16-alpine`, OQ-M08-6). The primary cluster has `wal_level=replica`, `max_wal_senders=4`, `max_replication_slots=2`, `wal_keep_size=256MB` (placeholder), a physical slot `standby_slot`, a role `mfl_repl` with `REPLICATION LOGIN` and a password from a mounted secret, and a `pg_hba.conf` line for the standby address only. The standby is built with `pg_basebackup -R -X stream -S standby_slot` and runs `hot_standby=on` with `primary_conninfo`. Replication is asynchronous (`synchronous_standby_names` empty, OQ-M08-1): availability of the primary does not depend on the standby. A config switch `SYNC_REPLICATION=on` sets `synchronous_standby_names='standby'` and `synchronous_commit=on` (option M-3 of doc 3 section 7.6.2) and is tested once; the consequence (the primary blocks signing when the standby is down) is stated in the runbook. Physical replication copies roles, databases and RLS policies, so the standby holds an exact copy of `mfl_local` including documents, key records, outbox rows and the audit chain. Ports: primary 55437, standby 55438, `127.0.0.1` only. Compose project `027-cc-suit-mfl-standby`; `mem_limit: 256m` per PostgreSQL container (placeholder; recorded measurement).

### D2. The standby role (what runs before promotion)

The extension runs when `INSTANCE_ROLE=standby` (config) and calls `backends.setRole('standby')`, `setItemStore(FileItemStore)` and `setLeaseSink(VaultLeaseSink)`:
- `FileItemStore`: a directory `MFL_STANDBY_VAULT_DIR` of files named by the hash of the item key, each AES-256-GCM under the sealing key (the standby's own, a mounted file, not the primary's), written by temp file, `fsync` and rename. It holds the standby's identity (device key, credential), its custody items (certificate and CAF copies delivered to the standby as an instance of kind `standby`) and its reserved lease grant. Nothing of it is in the replicated database, so replication never carries the standby's secrets and the standby never needs a write on the replica.
- Reads: `consult`, `folioStatus` (lease state `none`), `reconcile` and `submissionStatus` work on the replica. `sign` answers `LEASE_EXPIRED` because the engine finds no active lease on the replica, as for any instance with no lease (E7 D6.5); health is `degraded` and status lists the blocker `no_lease` (F-3: E7b has no `standby_not_promoted` blocker). `instance.kind` is `standby`.
- Migrations, the relay, the registry publisher and the lease-need loop do not start (M06 role switch, D8a); the `ReplicationMonitor` starts.
- `ReplicationMonitor`: every 5 seconds (placeholder) asks the replica `SELECT pg_is_in_recovery(), pg_last_wal_receive_lsn(), pg_last_wal_replay_lsn(), now() - pg_last_xact_replay_timestamp()` and records `receiveLsn`, `replayLsn`, `replayDelaySeconds`, `upstreamReachable` (a `pg_stat_wal_receiver` row). The values feed `ReplicationProbe` and are written to the log without payload.
- The reserved lease: fiscal-config leases the standby as its own instance (kind `standby`, own `instanceId`, own K2 credential) exactly as for any instance (M04, M12); the grant lands in the vault through `VaultLeaseSink` and is checked with `checkLeaseSet` against the primary's leases known from the replica (ranges must not overlap; the vault refuses an overlap).

### D3. Promotion, planned in pure code

`planPromotion(input): { ok: true, steps } | { ok: false, refusals }` in `packages/mfl-core/src/standby/`, pure. Preconditions, each a named refusal:

| Name | Rule |
|---|---|
| `NOT_IN_RECOVERY` | the database must be a replica (`pg_is_in_recovery()` true), else it is already writable |
| `PROBE_UNAVAILABLE` | the replication probe must answer |
| `LAG_TOO_LARGE` | `receiveLsn - replayLsn` is 0 (everything received is replayed) and, if the upstream is reachable, `primaryLsn - replayLsn` is at most `MAX_PROMOTE_LAG_BYTES` (default 0 when the primary answers, OQ-M08-3); with the primary down the lag is whatever was received: it is recorded, not refused |
| `NO_OWN_LEASE` | the vault holds a reserved lease for each document kind the store signs, with `expiresAt` in the future and a remaining balance above 0 |
| `LEASE_OVERLAP` | the reserved lease overlaps no range of any lease visible in the replica |
| `CUSTODY_LOCKED` | the vault custody opens a handle for the legal entity and a CAF covering the reserved range |
| `CLOCK_ANOMALY` | the standby clock is not before the last signature visible in the replica and within the skew of the trusted time |
| `VERSION_OLDER` | the standby software version is at least the last version the primary wrote to the audit chain (event `instance.started:<version>`), D5 |
| `REVOKED` | the instance is not revoked |

Execution (`PromotionExecutor`, PostgreSQL implementation uses `pg_promote(wait => true, wait_seconds => 60)`): after `pg_promote` returns, in one transaction on the new primary: set every lease of the old primary (`state = 'active'` or `reserved` for the primary's instance) to `closed_by_failover` (text values, no schema change, a test asserts the canonical schema has no CHECK on `instance_lease.state`), install the reserved lease through `store.installLease`, append the audit events `standby.promoted:receive=<lsn>;replay=<lsn>;lag=<bytes>` and `lease.installed`, clear the role (`promotion.signal()`), start the relay, the registry publisher (checking enabled, kind `standby`) and the lease-need loop. The numbers of the old primary after its last replicated commit are never used here, whatever they were. **Forced mode** (`--force --reason "<10 to 200 characters>"`): ignores `LAG_TOO_LARGE`, `PROBE_UNAVAILABLE` and `CLOCK_ANOMALY` only (never `NO_OWN_LEASE`, `LEASE_OVERLAP`, `CUSTODY_LOCKED`, `REVOKED`, `NOT_IN_RECOVERY`), writes the reason into the audit event and names the person (`--by`). Promotion is explicit: automatic promotion is off and has no code path (F-5, OQ-M08-2); the CLI is `npm run standby:promote -w @cc-suit/local-instance -- [--force --reason ... --by ...]` run on the standby host.

Time budget (labelled placeholder, measured and reported): from the call to the first successful sign on the promoted standby.

### D4. No HTTP route, no console button (F-1)

Promotion, status and switchover are CLI commands of the standby extension (`standby:status`, `standby:promote`, `standby:switchover-plan`, `standby:rebuild-notes`) because E7b has no route for them and this job does not add contract surface. The fiscal console (M13) shows the replica state only through `getLocalStatus` of each instance (the standby's `no_lease` before promotion). A console action would be a spec update of E7b (finding F-1).

### D5. Update the standby first

Rule: the standby software version is at least the primary's. The primary appends the audit event `instance.started:<softwareVersion>` at every start (a one-line addition inside this lane's extension through `lifecycle.onStart`; no change to M05). `planPromotion` reads the highest such version from the replicated audit chain (semantic version compare) and refuses `VERSION_OLDER` when the standby is lower. Procedure (runbook and test):
1. Update the standby image and restart it; wait until `replayDelaySeconds` is below 5 and `standby:status` shows the new version.
2. Planned switchover: `standby:switchover-plan` prints the steps and checks the drain conditions: drain the primary (stop its instance process so no new signature commits; its database stays up for replication), confirm lag 0, promote the standby (not forced).
3. Rebuild the old primary as a standby with `pg_basebackup` from the new primary, run the new image, so both run the new version.
4. Optionally switch back with the same procedure.
Schema migrations: a migration changes the primary's database and replicates, so a version that changes the schema must be started on the primary after the standby already has the code that reads it; the extension tests the sequence with a fake additive migration (a nullable column) and refuses a promotion of a standby older than the schema version recorded in the audit event `schema:<changelog id>`.

### D6. Old primary returning (F-4)

An old primary that restarts after a promotion has a diverged database. Numbers are safe (its leases were closed in the new primary's copy but its own copy still shows them active, and its range is disjoint from the standby's). Duplicate sales are possible and covered by ADR-007. The runbook requires: stop the old primary service, rebuild it as a standby from the new primary (`standby:rebuild-notes` prints the commands: `pg_basebackup`, new slot, `INSTANCE_ROLE=standby`), and the fiscal administrator revokes or returns the old primary's lease in fiscal-config (M04) so its unused tail is annulled by the normal ledger rules. A guard: when `INSTANCE_ROLE=primary` and the replicated audit chain of the other host (read through the replica probe if reachable) shows `standby.promoted`, the instance refuses to start signing (`restore_pending` flag of M06 D6 with reason `promoted_elsewhere`); this is best effort and not a substitute for the runbook.

### D7. Uniqueness run (acceptance criteria 1 and 4 at this scale)

`tests/standby-run/`: three engines, `local` (primary, real PostgreSQL 55437, lease 1 to 20,000), `standby` (real replica of it, own reserved lease 20,001 to 40,000) and `cloud` (in-process engine with an in-memory store, lease 40,001 to 60,000). A scripted run of 10,000 requests with seeded timing and 8 concurrent simulated terminals: requests 1 to 4,000 go to the primary (mixed with direct cloud traffic at 10 percent), the primary container is stopped hard at request 4,000, the standby is promoted (not forced), requests 4,001 to 8,000 go to the promoted standby (10 percent to the cloud), and requests 8,001 to 10,000 go to the cloud only while the standby is restarted. Assertions: all committed numbers of the three instances are pairwise distinct (no duplicate), each number lies inside the range of the instance that issued it, no number of the standby is in 1 to 20,000, the standby's first number after promotion is 20,001 or above and equal to its reserved lease first, signing resumes within the placeholder budget of the report, and keys resent after the kill end in exactly one document per signing key (counting pairs as resolved by AN-1 in the M10 matrix, not here: this run only asserts numbers). Mutation: starting the run with the standby lease overlapping the primary range (`first` 19,000) is refused by `LEASE_OVERLAP` at promotion, and a build that bypasses the check makes the test fail on a duplicate number (the test asserts both).

## Risks / Trade-offs

| Risk | Effect | Mitigation |
|---|---|---|
| Asynchronous lag at promotion | documents of the primary missing on the standby | consult and registry, pairs, ADR-007 |
| Split brain (two writers) | two documents for one sale | disjoint ranges keep numbers safe; ADR-007 handles sales |
| Standby secrets in a file vault | theft of the standby host | sealing key outside the vault, same custody rules as the primary, hardware proof is G0-C |
| Docker memory | lane kills Docker | two containers capped at 256m, measured, project torn down |
| Version drift | replica cannot replay | update-the-standby-first rule enforced at promotion |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-M08-1 | Replication mode | asynchronous, synchronous optional |
| OQ-M08-2 | Promotion trigger | manual CLI only |
| OQ-M08-3 | Maximum lag at promotion | 0 bytes when the primary answers |
| OQ-M08-4 | Vault format | one sealed file per item |
| OQ-M08-5 | Version rule | standby at least the primary |
| OQ-M08-6 | PostgreSQL version | 16, same as the cloud (D-5) |
