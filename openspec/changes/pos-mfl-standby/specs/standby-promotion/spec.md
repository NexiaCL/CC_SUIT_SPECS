# Capability: standby-promotion

`packages/mfl-core/src/standby/` (pure planner and ports) and the CLI of the standby extension. Detail in `design.md` D3 to D6. Promotion is manual; there is no automatic path and no HTTP route.

## ADDED Requirements

### Requirement: The plan names every refusal
`planPromotion` SHALL be pure and SHALL return `ok: false` with every failing precondition among `NOT_IN_RECOVERY`, `PROBE_UNAVAILABLE`, `LAG_TOO_LARGE`, `NO_OWN_LEASE`, `LEASE_OVERLAP`, `CUSTODY_LOCKED`, `CLOCK_ANOMALY`, `VERSION_OLDER` and `REVOKED`, not only the first.

#### Scenario: One test per refusal
- **WHEN** the planner receives an input that breaks exactly one rule, for each of the 9 rules
- **THEN** it SHALL return exactly that refusal name

#### Scenario: Several at once
- **WHEN** the lease is missing and the version is older
- **THEN** the refusals SHALL list both

#### Scenario: Lag with the primary down
- **WHEN** the upstream is unreachable and everything received is replayed
- **THEN** `LAG_TOO_LARGE` SHALL not be raised and the lag SHALL be recorded in the plan

#### Scenario: Determinism
- **WHEN** the planner runs 100 times on one input
- **THEN** all results SHALL be equal

### Requirement: Promotion activates only the standby's own range
After a successful promotion the new primary SHALL close every lease of the old primary in its copy (`closed_by_failover`), install the reserved lease, append the audit events, start the relay and the registry publisher, and sign only numbers of the reserved range.

#### Scenario: Kill and promote
- **WHEN** the primary is stopped hard after 500 signatures and `standby:promote` runs
- **THEN** the first sign on the promoted standby SHALL return the reserved `first` number, every later number SHALL be inside the reserved range, none SHALL be in the primary's range, and signatures of the primary replicated before the kill SHALL answer `consult`

#### Scenario: Audit
- **WHEN** promotion completes
- **THEN** the audit chain SHALL contain `standby.promoted:receive=...;replay=...;lag=...` and `lease.installed` and SHALL verify

#### Scenario: Lagging replica
- **WHEN** the replica lacks the last 20 commits of the primary at the kill
- **THEN** promotion SHALL succeed (primary down), the 20 numbers SHALL never be issued by the standby, and when the primary's relay later arrives the central outbox SHALL store them (no conflict)

#### Scenario: Relay after promotion
- **WHEN** the replicated outbox has rows the primary had not relayed and some it had relayed before the kill
- **THEN** the promoted standby SHALL relay all unrelayed rows and the outbox fake SHALL answer `duplicate` for those already stored

#### Scenario: Idempotent CLI
- **WHEN** `standby:promote` runs twice
- **THEN** the second run SHALL refuse with `NOT_IN_RECOVERY` and change nothing

### Requirement: Forced mode is narrow and accountable
`--force` SHALL require `--reason` of 10 to 200 characters and `--by`, SHALL waive only `LAG_TOO_LARGE`, `PROBE_UNAVAILABLE` and `CLOCK_ANOMALY`, and SHALL write reason and person into the audit event.

#### Scenario: Forced
- **WHEN** the probe is unavailable and the reserved lease is valid and `--force --reason "primary host destroyed" --by "J. Operator"` is used
- **THEN** promotion SHALL succeed and the audit event SHALL carry both texts

#### Scenario: Not waivable
- **WHEN** `--force` is used with no own lease, a lease overlap, custody locked, a revoked instance or no recovery state
- **THEN** each SHALL still refuse

#### Scenario: No reason
- **WHEN** `--force` is used without `--reason`
- **THEN** the CLI SHALL exit non-zero before touching the database

### Requirement: Automatic promotion does not exist
No code path SHALL promote without the CLI.

#### Scenario: Static check
- **WHEN** a test greps `src/**` for `pg_promote` and `promote_trigger_file`
- **THEN** the only call site SHALL be the executor invoked by the CLI command

### Requirement: Update the standby first
The primary SHALL append `instance.started:<version>` at each start. The planner SHALL refuse a standby older than the highest version in the replicated chain. The planned switchover SHALL drain the primary, confirm lag 0, promote, and print the rebuild steps for the old primary.

#### Scenario: Older standby
- **WHEN** the primary started as 1.4.0 and the standby runs 1.3.9
- **THEN** the plan SHALL contain `VERSION_OLDER`, and 1.4.0 versus 1.4.0 and 1.5.0 versus 1.4.0 SHALL not

#### Scenario: Switchover
- **WHEN** the switchover runs with a lag of 0
- **THEN** no document SHALL be lost (the 100 keys signed before drain are all consulted on the new primary), signing SHALL resume on the new primary from its own range, and the printed rebuild steps SHALL name `pg_basebackup`, the slot and `INSTANCE_ROLE=standby`

#### Scenario: Additive migration
- **WHEN** a fake additive migration (a nullable column) is applied on the primary and the standby code does not know the schema id recorded in `schema:<id>`
- **THEN** promotion SHALL refuse with `VERSION_OLDER`

### Requirement: Old primary returning
After a promotion, an instance started with `INSTANCE_ROLE=primary` that can see `standby.promoted` in the other host's chain SHALL not sign (reason `promoted_elsewhere`), and the runbook SHALL describe the rebuild and the lease return.

#### Scenario: Refuses
- **WHEN** the old primary restarts after the standby was promoted and the replica probe is reachable
- **THEN** `sign` SHALL answer `LEASE_EXPIRED` with reason `restore_pending_renewal` and status SHALL list the blocker, and a rebuild as standby SHALL clear it
