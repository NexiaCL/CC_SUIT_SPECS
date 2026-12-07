# Capability: mfl-docker-environment

Docker Compose, ports, project name, the docker slot script, database roles and Liquibase masters of `../CC_SUIT_MFL`. Budget rules come from `parallel-plan.md` section 1 (Docker has 6 GB; at most 2 lanes with a database; at most 3 PostgreSQL containers; the standby pair counts as one lane with two containers). The structure mirrors capability `local-docker-environment` of change `pos-terminal-scaffold`.

## ADDED Requirements

### Requirement: Ports come from environment variables with fixed defaults on loopback
`scripts/ports.json` SHALL be the single source of the port table: `MFL_DB_PORT` 55436, `MFL_PGBOUNCER_PORT` 56436, `FISCAL_CONFIG_PORT` 3400, `LOCAL_INSTANCE_PORT` 3401, `CLOUD_INSTANCE_PORT` 3402, `OUTBOX_PORT` 3403, `FISCAL_CONSOLE_PORT` 4204 (7 variables), a `reserved` list of the ports used by other repositories (55432, 55433, 55434, 56432, 56433, 56434, 3100, 3200, 3209, 4201, 4202, and the POS ports 55435, 56435, 4203, 3300, 3301, 3302, 3303; 18 ports) and a `laneReserved` list (55437 and 55438, the standby pair of lane L13; 2 ports). Every host port mapping in `compose.yaml` SHALL be `127.0.0.1:${VAR:-default}:<container port>`.

#### Scenario: No default collides
- **WHEN** the ports test intersects the 7 MFL defaults with the 18 reserved ports and the 2 lane-reserved ports
- **THEN** the intersection SHALL be empty

#### Scenario: Compose matches the table
- **WHEN** the test parses `compose.yaml` with `docker compose config --format json` (no containers started)
- **THEN** every published port SHALL have host IP `127.0.0.1`, and each variable and default SHALL equal the entry of `scripts/ports.json`

#### Scenario: Documentation and example env match
- **WHEN** the test compares `scripts/ports.json` with `.env.example` and `docs/dev-environment.md`
- **THEN** all 7 variables and defaults SHALL appear in both with the same values

#### Scenario: Override works
- **WHEN** `MFL_DB_PORT=55999` is set and `docker compose config` runs
- **THEN** the published database port SHALL be 55999 on `127.0.0.1`

#### Scenario: Port in use is reported
- **WHEN** `node scripts/check-ports-free.mjs MFL_DB_PORT` runs while a test server holds `127.0.0.1:55436`
- **THEN** it SHALL exit 1 naming `MFL_DB_PORT` and the port, and with the port free it SHALL exit 0

### Requirement: Per-worktree compose project name
`scripts/compose-project-name.mjs` SHALL print `COMPOSE_PROJECT_NAME` when it is set and non-empty; otherwise `mfl-<name of the parent directory of a linked worktree>`; otherwise `mfl-<current branch>`; the result SHALL contain only `[a-z0-9_-]`. `scripts/compose.sh` SHALL be the only caller of `docker compose` and SHALL export the name. `compose.yaml` SHALL fail with a message when the name is empty.

#### Scenario: Explicit name
- **WHEN** the script runs with `COMPOSE_PROJECT_NAME=027-cc-suit-mfl`
- **THEN** it SHALL print `027-cc-suit-mfl`

#### Scenario: Linked worktree
- **WHEN** the test creates a linked worktree at `<tmp>/027-L4/CC_SUIT_MFL` and runs the script with no variable
- **THEN** it SHALL print `mfl-027-l4`

#### Scenario: Branch name sanitised
- **WHEN** the current branch is `Feature/Odd Name`
- **THEN** the script SHALL print `mfl-feature-odd-name`

#### Scenario: Hook environment
- **WHEN** the test runs the script with `GIT_DIR` set to another repository
- **THEN** the script SHALL derive the name from its own repository (tests drop every `GIT_*` variable from the child environment)

#### Scenario: Only one caller
- **WHEN** the test greps the root and workspace `package.json` scripts and every file under `scripts/` for `docker compose`
- **THEN** it SHALL find the string only inside `scripts/compose.sh` (and in comments of `docs/`)

### Requirement: One PostgreSQL container with per-lane databases and roles without bypass
`compose.yaml` SHALL define `db` (PostgreSQL 16 image of the sibling repositories, volume per project, healthcheck, bound to 127.0.0.1), `pgbouncer` (profile `pooler`, `pool_mode=transaction`), `liquibase` (profile `migrate`, `mem_limit: 512m`, environment `LIQUIBASE_JAVA_OPTS=-Xmx256m`) and `local-instance` (profile `local`, built from `services/local-instance`). `docker/initdb/01-roles.sql` SHALL create the migrator `mfl_migrator`, the databases `mfl_fiscal`, `mfl_local`, `mfl_cloud`, `mfl_outbox`, and one application role per database (`mfl_fiscal_app`, `mfl_local_app`, `mfl_cloud_app`, `mfl_outbox_app`), all `NOSUPERUSER NOBYPASSRLS NOCREATEROLE NOCREATEDB`, with only `mfl_migrator` owning schema objects and `CONNECT` revoked from `PUBLIC`. Passwords SHALL be development placeholders in `.env.example`.

#### Scenario: Database becomes healthy
- **WHEN** `npm run db:up` runs through the slot script on a machine with Docker
- **THEN** within 60 seconds `pg_isready` on the mapped port SHALL succeed and the command SHALL exit 0

#### Scenario: Role attributes
- **WHEN** the database test reads `pg_roles` for the 5 roles
- **THEN** each SHALL have `rolsuper`, `rolbypassrls`, `rolcreaterole` and `rolcreatedb` false

#### Scenario: Application role cannot create objects
- **WHEN** `mfl_fiscal_app` runs `CREATE TABLE probe(x int)` in `mfl_fiscal`
- **THEN** PostgreSQL SHALL refuse with SQLSTATE 42501

#### Scenario: No cross-database access
- **WHEN** `mfl_fiscal_app` connects to `mfl_outbox`
- **THEN** the connection SHALL be refused (4 databases, 4 application roles, each only its own)

#### Scenario: Port is loopback only
- **WHEN** the test connects to the mapped database port through the host's LAN address
- **THEN** the connection SHALL be refused or time out

#### Scenario: Tear-down leaves nothing
- **WHEN** `npm run db:destroy` runs
- **THEN** `docker ps -a` and `docker volume ls` SHALL list no container and no volume of the project

### Requirement: Liquibase memory cap is measured
The Liquibase service SHALL carry `mem_limit: 512m` and `LIQUIBASE_JAVA_OPTS=-Xmx256m`. The build task SHALL measure peak memory with `docker stats --no-stream` during one `db:migrate` and record it; when the container exits with code 137 the limit SHALL be raised to 768m with `-Xmx384m` and `parallel-plan.md` section 1 SHALL be updated by a spec update first.

#### Scenario: Migration fits the cap
- **WHEN** `npm run db:migrate` runs against the four empty masters
- **THEN** it SHALL exit 0, apply 0 changesets, and the recorded peak memory SHALL be below 512 MiB

#### Scenario: Out-of-memory is distinguishable
- **WHEN** the migrate script receives exit code 137 from the container
- **THEN** it SHALL print a message naming `mem_limit` and the plan section, and exit 1

### Requirement: Docker slot script identical to the POS copy
`scripts/with-docker-slot.sh <command> [args...]` SHALL behave as specified in requirement "Docker slot script" of `openspec/changes/pos-terminal-scaffold/specs/local-docker-environment/spec.md` (seven scenarios: takes and releases, exit code passed through, two slots in use, timeout with exit 75, stale slot, release on signal with exit 143, identical copy) and SHALL be byte-identical to `../CC_SUIT_POS/scripts/with-docker-slot.sh`. `db:up`, `db:migrate`, `test:db`, `test:isolation` and `check:image` SHALL run through it.

#### Scenario: Behaviour tests
- **WHEN** the seven scenarios of the POS change run against this copy, with `CC_DOCKER_SLOTS_DIR` in a temporary directory and `DOCKER_SLOT_POLL_S=1`
- **THEN** all SHALL pass

#### Scenario: Identical to the POS script
- **WHEN** `../CC_SUIT_POS/scripts/with-docker-slot.sh` exists
- **THEN** its SHA-256 SHALL equal that of this repository's copy, and `docs/docker-slots.md` SHALL state the hash

#### Scenario: POS script not built yet
- **WHEN** the sibling file does not exist
- **THEN** the test SHALL compare the hash of this copy with the one in `docs/docker-slots.md`, print a warning that the POS copy was not compared, and pass

#### Scenario: Shared budget across repositories
- **WHEN** one holder runs under the POS slot base directory and another under the MFL one with the default `CC_DOCKER_SLOTS_DIR`
- **THEN** both SHALL use the same `/tmp/cc-docker-slots` directory, so a third holder from either repository waits

### Requirement: Liquibase masters with reserved number ranges
Each of the four services SHALL have `db/changelog/db.changelog-master.yaml` that `includeAll` its folders (in the order listed, `errorIfMissingOrEmpty: false`) and a `ranges.json` next to it: `fiscal-config`: `core` 0001 to 0099, `numbering` 0100 to 0199, `provisioning` 0200 to 0299; `local-instance`: `core` 0001 to 0099, `audit` 0100 to 0199; `cloud-instance`: `core` 0001 to 0099, `audit` 0100 to 0199; `outbox`: `core` 0001 to 0099, `registry` 0100 to 0199 (9 folders). `npm run check:service-changelogs` SHALL fail on a file whose number is outside its folder's range, on a duplicate number inside one service, on an id that differs from the file name, on a missing rollback, and on `DROP TABLE` or `DROP COLUMN` without the label the shared script requires.

#### Scenario: Empty masters load
- **WHEN** `npm run db:migrate` runs for the four databases
- **THEN** all four SHALL exit 0 with 0 changesets applied

#### Scenario: Number outside its range
- **WHEN** a test adds `services/outbox/db/changelog/registry/0050-x.sql` in a temporary copy
- **THEN** the check SHALL exit 1 naming the file, the range 0100 to 0199, and the folder `registry`

#### Scenario: Duplicate number across folders
- **WHEN** a test adds `0001-a.sql` to `core` and `0001-b.sql` to `audit` of `local-instance`
- **THEN** the check SHALL exit 1 naming both files

#### Scenario: Compliant changeset passes
- **WHEN** a test adds `services/fiscal-config/db/changelog/core/0001-probe.sql` with the header, id `0001-probe`, a changeset and a rollback
- **THEN** the check SHALL exit 0

#### Scenario: Missing rollback
- **WHEN** the file has no rollback line
- **THEN** the check SHALL exit 1 naming the file

#### Scenario: Ranges and folders are what the plan says
- **WHEN** the test reads the four `ranges.json` files
- **THEN** they SHALL list 9 folders with the ranges above and the master of each SHALL include exactly those folders

### Requirement: Tenant isolation harness is wired
The shared tenant-isolation harness (`test-support/tenant-isolation/**`) SHALL run in `mfl_fiscal` against a probe table registered by a test-support file only, and the deliberately leaky canary SHALL be detected. No product table is created by this change.

#### Scenario: Canary detected
- **WHEN** `npm run test:isolation` runs through the slot script
- **THEN** it SHALL exit 0 and report that the leaky canary was detected

### Requirement: Docker memory budget is documented
`docs/docker-slots.md` SHALL state the 6 GB budget, the limits of at most 2 database lanes and 3 PostgreSQL containers, `jest --maxWorkers=2`, database tests `--runInBand`, and the SHA-256 of the slot script.

#### Scenario: Document matches the file
- **WHEN** the test recomputes the hash of `scripts/with-docker-slot.sh`
- **THEN** it SHALL equal the hash printed in `docs/docker-slots.md`
