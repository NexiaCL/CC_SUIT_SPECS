# Capability: local-docker-environment

Docker Compose, ports, project name, the docker slot script, database roles, cloud service stubs and Liquibase masters of `../CC_SUIT_POS`. Budget rules come from `parallel-plan.md` section 1 (Docker has 6 GB; at most 2 lanes with a database; at most 3 PostgreSQL containers).

## ADDED Requirements

### Requirement: Ports come from environment variables with fixed defaults on loopback
`scripts/ports.json` SHALL be the single source of the port table: `POS_DB_PORT` 55435, `POS_PGBOUNCER_PORT` 56435, `TERMINAL_PORT` 4203, `POS_SYNC_PORT` 3300, `GATEWAY_PORT` 3301, `REPORTING_PORT` 3302, `BRANCH_SERVER_PORT` 3303 (7 variables), and a `reserved` list of the ports used by other repositories (55432, 55433, 55434, 56432, 56433, 56434, 3100, 3200, 3209, 4201, 4202; 11 ports). Every host port mapping in `compose.yaml` SHALL be `127.0.0.1:${VAR:-default}:<container port>`.

#### Scenario: No default collides
- **WHEN** the ports test intersects the 7 POS defaults with the 11 reserved ports and with the MFL defaults of the plan (55436, 56436, 55437, 55438, 3400, 3401, 3402, 3403, 4204)
- **THEN** the intersection SHALL be empty

#### Scenario: Compose matches the table
- **WHEN** the test parses `compose.yaml` with `docker compose config --format json` (no containers started)
- **THEN** every published port SHALL have host IP `127.0.0.1`, and each variable and default SHALL equal the entry of `scripts/ports.json`

#### Scenario: Documentation and example env match
- **WHEN** the test compares `scripts/ports.json` with `.env.example` and `docs/dev-environment.md`
- **THEN** all 7 variables and defaults SHALL appear in both with the same values

#### Scenario: Override works
- **WHEN** `POS_DB_PORT=55999` is set and `docker compose config` runs
- **THEN** the published database port SHALL be 55999 on `127.0.0.1`

#### Scenario: Port in use is reported
- **WHEN** `node scripts/check-ports-free.mjs POS_DB_PORT` runs while a test server holds `127.0.0.1:55435`
- **THEN** it SHALL exit 1 naming `POS_DB_PORT` and the port, and with the port free it SHALL exit 0

### Requirement: Per-worktree compose project name
`scripts/compose-project-name.mjs` SHALL print `COMPOSE_PROJECT_NAME` when it is set and non-empty; otherwise `pos-<name of the parent directory of a linked worktree>`; otherwise `pos-<current branch>`; the result SHALL contain only `[a-z0-9_-]`. `scripts/compose.sh` SHALL be the only caller of `docker compose` and SHALL export the name. `compose.yaml` SHALL fail with a message when the name is empty.

#### Scenario: Explicit name
- **WHEN** the script runs with `COMPOSE_PROJECT_NAME=027-cc-suit-pos`
- **THEN** it SHALL print `027-cc-suit-pos`

#### Scenario: Linked worktree
- **WHEN** the test creates a linked worktree at `<tmp>/027-L1/CC_SUIT_POS` and runs the script with no variable
- **THEN** it SHALL print `pos-027-l1`

#### Scenario: Branch name sanitised
- **WHEN** the current branch is `Feature/Odd Name`
- **THEN** the script SHALL print `pos-feature-odd-name`

#### Scenario: Hook environment
- **WHEN** the test runs the script with `GIT_DIR` set to another repository
- **THEN** the script SHALL derive the name from its own repository (the tests drop every `GIT_*` variable from the child environment)

#### Scenario: Only one caller
- **WHEN** the test greps the root and workspace `package.json` scripts and every file under `scripts/` for `docker compose`
- **THEN** it SHALL find the string only inside `scripts/compose.sh` (and in comments of `docs/`)

### Requirement: One PostgreSQL container with per-lane databases and roles without bypass
`compose.yaml` SHALL define `db` (PostgreSQL 16 image of the sibling repositories, volume per project, healthcheck, bound to 127.0.0.1), `pgbouncer` (profile `pooler`, `pool_mode=transaction`), `liquibase` (profile `migrate`, `mem_limit: 512m`, environment `LIQUIBASE_JAVA_OPTS=-Xmx256m`) and `branch-server` (profile `branch`). `docker/initdb/01-roles.sql` SHALL create the migrator `pos_migrator`, the databases `pos_sync`, `pos_gateway`, `pos_branch`, and one application role per database (`pos_sync_app`, `pos_gateway_app`, `pos_branch_app`), all `NOSUPERUSER NOBYPASSRLS NOCREATEROLE NOCREATEDB`, with only `pos_migrator` owning schema objects and `CONNECT` revoked from `PUBLIC`.

#### Scenario: Database becomes healthy
- **WHEN** `npm run db:up` runs through the slot script on a clean machine with Docker
- **THEN** within 60 seconds `pg_isready` on the mapped port SHALL succeed and the command SHALL exit 0

#### Scenario: Role attributes
- **WHEN** the database test reads `pg_roles` for the 4 roles
- **THEN** each SHALL have `rolsuper = false`, `rolbypassrls = false`, `rolcreaterole = false`, `rolcreatedb = false`

#### Scenario: Application role cannot create objects
- **WHEN** `pos_sync_app` runs `CREATE TABLE x (id int)` in `pos_sync`
- **THEN** PostgreSQL SHALL reject it with SQLSTATE 42501

#### Scenario: Lanes cannot cross databases
- **WHEN** `pos_gateway_app` connects to database `pos_sync`
- **THEN** the connection SHALL be refused (SQLSTATE 42501)

#### Scenario: Shared isolation harness runs
- **WHEN** `npm run test:isolation` runs the shared `test-support/tenant-isolation` self-tests (including the deliberately leaky canary) against `pos_sync`
- **THEN** the suite SHALL pass, and the canary SHALL be reported as detected

#### Scenario: PgBouncer profile
- **WHEN** `docker compose --profile pooler up -d` runs through `scripts/compose.sh`
- **THEN** PgBouncer SHALL listen on `127.0.0.1:56435` with `pool_mode=transaction`

#### Scenario: Teardown leaves nothing
- **WHEN** `npm run db:destroy` runs (`down -v` for the project)
- **THEN** `docker ps -a` and `docker volume ls` filtered by the project name SHALL list 0 entries

### Requirement: Liquibase memory cap is measured
The Liquibase service SHALL carry `mem_limit: 512m` and `LIQUIBASE_JAVA_OPTS=-Xmx256m` (proposal [U] of the plan). The build task SHALL measure peak memory with `docker stats --no-stream` during one `db:migrate` and record it; when the container exits with code 137 the limit SHALL be raised to 768m with `-Xmx384m` and `parallel-plan.md` section 1 SHALL be updated by a spec update first.

#### Scenario: Migration fits the cap
- **WHEN** `npm run db:migrate` runs against the empty masters
- **THEN** it SHALL exit 0, apply 0 changesets, and the recorded peak memory SHALL be below 512 MiB

#### Scenario: Out-of-memory is distinguishable
- **WHEN** the migrate script receives exit code 137 from the container
- **THEN** it SHALL print a message naming `mem_limit` and the plan section, and exit 1

### Requirement: Docker slot script
`scripts/with-docker-slot.sh <command> [args...]` SHALL take one of the two slot directories `<base>/1` and `<base>/2` (`base` default `/tmp/cc-docker-slots`, overridable by `CC_DOCKER_SLOTS_DIR`) with an atomic `mkdir`, write its PID to `<slot>/pid`, run the command, return the command's exit code, and release the slot on normal exit, error, `SIGINT` and `SIGTERM`. When both slots are taken it SHALL poll every `DOCKER_SLOT_POLL_S` seconds (default 5) and give up after `DOCKER_SLOT_TIMEOUT_S` seconds (default 1800) with exit code 75 naming the holders' PIDs. A slot whose PID is not alive SHALL be reclaimed. `db:up`, `db:migrate`, `test:db`, `test:isolation` and `check:image` SHALL run through it.

#### Scenario: Takes and releases
- **WHEN** the test runs the script with the command `true`
- **THEN** exit code SHALL be 0 and the base directory SHALL contain no slot directory afterwards

#### Scenario: Exit code is passed through
- **WHEN** the command is `sh -c 'exit 7'`
- **THEN** the script SHALL exit 7 and release the slot

#### Scenario: Two slots in use, a third waits
- **WHEN** two instances hold the slots with `sleep 3`, `DOCKER_SLOT_POLL_S=1`, and a third starts
- **THEN** the third SHALL start its command only after one holder ends, within 5 seconds of that moment, and never run alongside two others (peak concurrency 2, asserted by a counter file)

#### Scenario: Timeout
- **WHEN** both slots are held, `DOCKER_SLOT_TIMEOUT_S=2` and the third waits
- **THEN** it SHALL exit 75 after at least 2 seconds and print both PIDs

#### Scenario: Stale slot
- **WHEN** slot 1 exists with a PID file naming a dead process
- **THEN** the script SHALL reclaim it and run

#### Scenario: Release on signal
- **WHEN** the running script receives `SIGTERM`
- **THEN** the slot directory SHALL be removed and the exit code SHALL be 143

#### Scenario: Identical copy in the MFL repository
- **WHEN** the build report is written
- **THEN** it SHALL contain the SHA-256 of `scripts/with-docker-slot.sh` and `docs/docker-slots.md` SHALL repeat it, so that change E6 can assert its copy is byte-identical

### Requirement: Cloud service stubs follow the Serverless v3 rules
`services/sync`, `services/gateway` and `services/reporting` SHALL each have a `serverless.yml` with `frameworkVersion: '3'`, `provider.runtime: nodejs22.x`, `serverless` `^3.40.0` as devDependency, stage parameters in `params/<stage>.yml` loaded only for the selected stage (no `${ssm:}` reference in the main file), `package.patterns` allow-listing `dist/src/**`, and one `health` function (`GET /health`). No file SHALL contain a secret.

#### Scenario: Package runs without credentials
- **WHEN** `npx serverless package --stage local` runs in each of the 3 services with no AWS credentials in the environment
- **THEN** it SHALL exit 0 and the artifact SHALL contain `dist/src/` files only plus `package.json`

#### Scenario: Framework version
- **WHEN** the stub test reads each `serverless.yml`
- **THEN** `frameworkVersion` SHALL be `'3'` and the runtime `nodejs22.x`

#### Scenario: SSM only in stage files
- **WHEN** the test greps the 3 `serverless.yml` files for `${ssm:`
- **THEN** it SHALL find 0 matches

### Requirement: Liquibase masters with reserved number ranges
`services/sync/db/changelog/db.changelog-master.yaml` SHALL `includeAll` the folders `core`, `operators`, `events`, `reporting` (in that order), `services/gateway/db/changelog/db.changelog-master.yaml` SHALL `includeAll` the folder `core`, and `services/branch-server/db/changelog/db.changelog-master.yaml` (amendment A-21) SHALL `includeAll` the folders `core` and `relay` (in that order), each with `errorIfMissingOrEmpty: false`. `db:migrate` SHALL run the three masters against their databases `pos_sync`, `pos_gateway` and `pos_branch`. A `ranges.json` next to each master SHALL reserve for sync `core` 0001 to 0199, `operators` 0200 to 0299, `events` 0300 to 0399, `reporting` 0400 to 0499, for gateway `core` 0001 to 0099, and for branch-server `core` 0001 to 0199 and `relay` 0200 to 0299. `npm run check:service-changelogs` SHALL cover the three services (`sync`, `gateway`, `branch-server`) and SHALL fail on a file whose number is outside its folder's range, on a duplicate number inside one service, on an id that differs from the file name, on a missing rollback, and on `DROP TABLE` or `DROP COLUMN` without the label the shared script requires.

#### Scenario: Empty masters load
- **WHEN** `npm run db:migrate` runs for `pos_sync`, `pos_gateway` and `pos_branch`
- **THEN** all 3 SHALL exit 0 with 0 changesets applied

#### Scenario: Branch server master and ranges
- **WHEN** the test reads `services/branch-server/db/changelog/db.changelog-master.yaml` and `ranges.json` next to it
- **THEN** the master SHALL `includeAll` `core` then `relay` with `errorIfMissingOrEmpty: false`, and `ranges.json` SHALL reserve `core` 0001 to 0199 and `relay` 0200 to 0299

#### Scenario: Branch server number outside its range
- **WHEN** a test adds `services/branch-server/db/changelog/relay/0100-x.sql` in a temporary copy
- **THEN** `check:service-changelogs` SHALL exit 1 naming the file, the range 0200 to 0299 and the folder `relay`

#### Scenario: Branch server compliant changeset passes
- **WHEN** a test adds `services/branch-server/db/changelog/core/0001-probe.sql` with the header, id `0001-probe`, a changeset and a rollback
- **THEN** the check SHALL exit 0 and `db:migrate` for `pos_branch` SHALL apply 1 changeset in a temporary database

#### Scenario: Root scripts are the only migrate path
- **WHEN** the test reads the `package.json` scripts of `services/branch-server` and `services/sync`
- **THEN** neither SHALL define a migrate or a changelog checker script (P15 uses the root scripts)

#### Scenario: Number outside its range
- **WHEN** a test adds `services/sync/db/changelog/events/0150-x.sql` in a temporary copy
- **THEN** the check SHALL exit 1 naming the file, the range 0300 to 0399, and the folder `events`

#### Scenario: Duplicate number across folders
- **WHEN** a test adds `0001-a.sql` to `core` and `0001-b.sql` to `operators`
- **THEN** the check SHALL exit 1 (the second also violates its range) naming both files

#### Scenario: Compliant changeset passes
- **WHEN** a test adds `services/sync/db/changelog/core/0001-probe.sql` with the header, id `0001-probe`, a changeset and a rollback
- **THEN** the check SHALL exit 0

#### Scenario: Missing rollback
- **WHEN** the file has no rollback line
- **THEN** the check SHALL exit 1 naming the file

### Requirement: Docker memory budget is documented and tested
`docs/docker-slots.md` SHALL state the 6 GB budget, the limits of at most 2 database lanes and 3 PostgreSQL containers, `jest --maxWorkers=2` and database tests `--runInBand`. Every Jest invocation in the root scripts that touches the database SHALL include `--runInBand`, and every other Jest invocation SHALL include `--maxWorkers=2`.

#### Scenario: Flags present
- **WHEN** the scaffold test parses the root and workspace `package.json` scripts that call `jest`
- **THEN** each database script SHALL contain `--runInBand` and each other script SHALL contain `--maxWorkers=2`
