# Capability: standby-replication

`deploy/standby/` and `services/local-instance/src/extensions/standby/`. Detail in `design.md` D1, D2. Ports 55437 and 55438 on `127.0.0.1`; compose project `027-cc-suit-mfl-standby`.

## ADDED Requirements

### Requirement: Streaming replication with a slot, asynchronous by default
The deployment SHALL run a primary and a hot standby PostgreSQL 16 cluster with a physical replication slot, `hot_standby=on`, a dedicated `REPLICATION LOGIN` role with a password from a mounted secret, and a `pg_hba` entry for the standby only. `synchronous_standby_names` SHALL be empty unless `SYNC_REPLICATION=on`.

#### Scenario: Replica follows
- **WHEN** 100 documents are signed on the primary instance
- **THEN** within 10 seconds the replica SHALL answer `consult` for all 100 keys and `pg_last_wal_replay_lsn()` SHALL equal the primary's `pg_current_wal_lsn()` at rest

#### Scenario: Ports and binding
- **WHEN** `lsof -i :55437` and `:55438` are inspected
- **THEN** both SHALL be bound to `127.0.0.1` only and a connection from another address SHALL be refused

#### Scenario: Roles and policies replicate
- **WHEN** the replica is queried for roles, the database `mfl_local`, and `relforcerowsecurity` of its tables
- **THEN** they SHALL equal the primary's

#### Scenario: Primary does not depend on the standby
- **WHEN** the standby container is stopped and 50 documents are signed with the default asynchronous mode
- **THEN** all 50 SHALL be signed with no added delay beyond 1 second

#### Scenario: Synchronous option
- **WHEN** `SYNC_REPLICATION=on` and the standby is stopped
- **THEN** signing on the primary SHALL block (the test asserts the timeout at 5 seconds) and resume when the standby returns

#### Scenario: Slot retains WAL
- **WHEN** the standby is down for 60 seconds with 1,000 signatures
- **THEN** it SHALL catch up on restart without a new base backup

### Requirement: The standby role keeps its secrets outside the replica
With `INSTANCE_ROLE=standby` the extension SHALL set role `standby`, use `FileItemStore` and `VaultLeaseSink`, and SHALL NOT write to the replicated database, run migrations, relay, publish to the registry or run the lease-need loop before promotion.

#### Scenario: No write on the replica
- **WHEN** the standby process runs for 60 seconds with traffic of reads
- **THEN** the replica's `pg_stat_database` SHALL show no write by the application role and no migration SHALL be attempted

#### Scenario: Vault sealed
- **WHEN** the vault directory is scanned for a PEM marker, `RSASK`, the passphrase and the credential
- **THEN** none SHALL be found in clear, and a file moved to another item key SHALL fail authentication

#### Scenario: Vault write is atomic
- **WHEN** the process is killed during a vault write (50 repetitions, seeded)
- **THEN** each item SHALL be either the old or the new complete value, never partial

#### Scenario: Reads and blocked signing
- **WHEN** a terminal calls `consult` for a key signed by the primary and then `sign`
- **THEN** `consult` SHALL answer `signed`, `sign` SHALL answer `LEASE_EXPIRED`, health SHALL be `degraded` with `instance.kind` `standby`, and status SHALL list `no_lease`

#### Scenario: Reserved lease overlap refused
- **WHEN** the vault is offered a lease overlapping any lease visible in the replica
- **THEN** it SHALL refuse with `LEASE_OVERLAP`

### Requirement: Replication is monitored without payloads
The monitor SHALL record receive LSN, replay LSN, replay delay and upstream reachability every 5 seconds and SHALL log no document data.

#### Scenario: Probe values
- **WHEN** the primary is stopped
- **THEN** `upstreamReachable` SHALL become false within 15 seconds and the last LSNs SHALL be retained

#### Scenario: Log scan
- **WHEN** a run's logs are scanned for document bytes, receiver text and key markers
- **THEN** none SHALL be found
