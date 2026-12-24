# repo-scaffold Specification

## Purpose
TBD - created by archiving change pos-platform-dev-environment. Update Purpose after archive.
## Requirements
### Requirement: Strict TypeScript project on Node.js 22
Each scaffolded repository (`CC_SUIT_ADMIN`, `CC_SUIT_MAESTRA`, `CC_SUIT_TENANT_ADMIN`) SHALL be a Node.js 22 project whose
TypeScript configuration enables `strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`,
`noImplicitOverride` and `noFallthroughCasesInSwitch`, and SHALL declare the Node major in `engines`
and `.nvmrc`.

#### Scenario: Fresh scaffold type-checks
- **WHEN** `npm run typecheck` runs on a fresh clone after `npm ci`
- **THEN** it SHALL exit 0 with 0 diagnostics

#### Scenario: Implicit any is rejected
- **WHEN** the strictness test compiles the snippet `function f(x) { return x; }` with the project options
- **THEN** it SHALL report diagnostic TS7006

#### Scenario: Unchecked index access is rejected
- **WHEN** the strictness test compiles `const a: number[] = []; const n: number = a[0];`
- **THEN** it SHALL report a type error (the element type includes `undefined`)

#### Scenario: Wrong Node major stops verification
- **WHEN** `npm run verify` runs under Node major 18
- **THEN** it SHALL stop before any other step with a message naming the required major 22

### Requirement: Fixed script names
Each scaffolded repository SHALL expose exactly these npm scripts so that hooks, agents and a later
CI use one contract: `typecheck`, `lint`, `test:unit`, `test:db`, `test:isolation`, `test`, `db:up`,
`db:down`, `db:migrate`, `db:reset`, `check:changelog`, `check:secrets`, `verify`, `prepare`.

#### Scenario: Scripts exist
- **WHEN** the scaffold test reads `package.json`
- **THEN** every listed script name SHALL be present and no listed name SHALL be empty

#### Scenario: Unit tests need no database
- **WHEN** `npm run test:unit` runs with Docker stopped and no network
- **THEN** it SHALL pass

#### Scenario: Database tests fail, not skip, when the database is down
- **WHEN** `npm run test:db` runs while the Compose database is stopped
- **THEN** it SHALL exit non-zero with a message that names `npm run db:up`

### Requirement: Only the data-access module imports the database driver
Source code outside `src/db/` and `test-support/` SHALL NOT import `pg`, and no code SHALL issue a
session-level setting of the tenant value.

#### Scenario: Lint rejects a direct driver import
- **WHEN** a fixture file under `src/handlers/` contains `import { Pool } from 'pg'`
- **THEN** `npm run lint` SHALL fail with the restricted-import rule

#### Scenario: Lint rejects a session-level tenant setting
- **WHEN** a fixture contains the text `set_config('app.tenant_id'` with a third argument `false`
- **THEN** the lint or the unit guard test SHALL fail

### Requirement: Conventional commits enforced locally
The repository SHALL reject, in the `commit-msg` hook, any commit message whose first line is not a
Conventional Commit: type in `feat fix docs test refactor chore build ci perf revert`, optional
scope in parentheses, optional `!`, a colon and a space, and a subject; the first line SHALL be at
most 100 characters.

#### Scenario: Valid messages accepted
- **WHEN** the checker receives `feat(price): add quantity tiers`, `fix: reject empty tenant value`
  and `feat(db)!: rename tenant column`
- **THEN** it SHALL exit 0 for each

#### Scenario: Invalid message rejected
- **WHEN** the checker receives `Added stuff`
- **THEN** it SHALL exit 1 and print the accepted format

#### Scenario: Header too long
- **WHEN** the checker receives a valid-format header of 101 characters
- **THEN** it SHALL exit 1 and state the 100-character limit

#### Scenario: Git-generated messages pass
- **WHEN** the checker receives `Merge branch 'main' into feature/x` or `Revert "feat: x"`
- **THEN** it SHALL exit 0

### Requirement: Hooks gate commits and pushes
`npm run prepare` SHALL set `core.hooksPath` to `.githooks`. The `pre-commit` hook SHALL run
`typecheck`, `lint`, `check:secrets` and `test:unit`. The `pre-push` hook SHALL run `verify`.

#### Scenario: Failing unit test blocks the commit
- **WHEN** a fixture repository with the hooks installed stages a change that makes one unit test fail and runs `git commit`
- **THEN** the commit SHALL be refused and the failing test SHALL be named in the output

#### Scenario: Hooks are installed by prepare
- **WHEN** `npm run prepare` runs in a clone
- **THEN** `git config core.hooksPath` SHALL print `.githooks`

#### Scenario: Push is blocked when the database is down
- **WHEN** `git push` runs with the Compose database stopped
- **THEN** the `pre-push` hook SHALL fail with the message of the `test:db` scenario above

### Requirement: Typed configuration loader
Each repository SHALL load configuration once through `loadConfig(env)`, which validates the
environment against a schema and returns a frozen typed object. Errors SHALL name the variable and
SHALL NOT include its value.

#### Scenario: Valid environment
- **WHEN** `loadConfig` receives all required variables of `.env.example`
- **THEN** it SHALL return an object whose `db.poolMax` is the number 10 when `DB_POOL_MAX` is unset

#### Scenario: Missing required variable
- **WHEN** `DB_HOST` is missing
- **THEN** `loadConfig` SHALL throw an error whose message contains `DB_HOST`

#### Scenario: Invalid pool size
- **WHEN** `DB_POOL_MAX` is `0` or `abc`
- **THEN** `loadConfig` SHALL throw an error naming `DB_POOL_MAX`

#### Scenario: Secret value never in the error
- **WHEN** `DB_PASSWORD` is set to `s3cret-value` and another variable is invalid
- **THEN** the thrown error message and the logged output SHALL NOT contain `s3cret-value`

### Requirement: No secrets in the repository
`.env` SHALL be gitignored, `.env.example` SHALL contain only development placeholders, and
`scripts/check-secrets.sh` SHALL fail when the tracked tree contains a secret pattern.

#### Scenario: Clean tree passes
- **WHEN** `npm run check:secrets` runs on the scaffold
- **THEN** it SHALL exit 0

#### Scenario: AWS access key shape detected
- **WHEN** a fixture file contains a string of `AKIA` followed by 16 upper-case letters or digits
- **THEN** the scan SHALL exit 1 and print the file and line but not the matched value

#### Scenario: Private key header detected
- **WHEN** a fixture file contains `-----BEGIN PRIVATE KEY-----`
- **THEN** the scan SHALL exit 1

#### Scenario: Parent-relative path in configuration
- **WHEN** a tracked config file contains a path starting with `../` that is not inside `docs` or a markdown file
- **THEN** the scan SHALL exit 1 stating that parent folders must not be read

### Requirement: CLAUDE.md in every scaffolded repository
Each scaffolded repository SHALL contain a `CLAUDE.md` with the sections: Purpose and boundaries,
Where the specifications live, Working rules, Commands, Database rules, Security rules, Commit rules
and Must not do.

#### Scenario: Required sections present
- **WHEN** the scaffold test reads `CLAUDE.md`
- **THEN** it SHALL find all eight headings and a relative link to `../CC_SUIT_SPECS`

#### Scenario: Key rules stated
- **WHEN** the scaffold test reads the Database rules and Security rules sections
- **THEN** it SHALL find the statements: never connect as the owner role, tenant value comes from the token and never from the request body, schema changes only through Liquibase

### Requirement: Shared files stay identical across repositories
The files listed as shared in design D1 SHALL be byte-identical in `CC_SUIT_ADMIN`,
`CC_SUIT_MAESTRA` and `CC_SUIT_TENANT_ADMIN`, and a drift check SHALL report differences.

#### Scenario: Identical copies
- **WHEN** `scripts/check-shared-drift.sh ../CC_SUIT_MAESTRA` runs in `CC_SUIT_ADMIN` after replication
- **THEN** it SHALL exit 0

#### Scenario: Identical copies in the tenant administration repository
- **WHEN** `scripts/check-shared-drift.sh ../CC_SUIT_TENANT_ADMIN` runs in `CC_SUIT_ADMIN` after replication
- **THEN** it SHALL exit 0

#### Scenario: Modified copy
- **WHEN** one shared file differs in the other repository
- **THEN** the script SHALL exit 1 and list that file

#### Scenario: Sibling absent
- **WHEN** the sibling path does not exist
- **THEN** the script SHALL exit 0 with a warning, so a single clone can still run `verify`

### Requirement: Onboarding note for the POS repository
The change SHALL leave a written note (in each scaffolded repository under `docs/onboarding-new-unit.md`)
that tells `CC_SUIT_POS` what to copy unchanged and what differs. The change SHALL NOT create scaffold
files in `CC_SUIT_POS`.

#### Scenario: Note content
- **WHEN** the note is read
- **THEN** it SHALL list the shared files, the roles to define, the commands, and at least these differences: Ionic project, SQLite local store on the terminal, and no cloud database for the terminal package

#### Scenario: No files created in the POS repository
- **WHEN** this change is complete
- **THEN** `CC_SUIT_POS` SHALL still contain only its original `README.md`

### Requirement: Tenant administration backend scaffold
`CC_SUIT_TENANT_ADMIN` SHALL receive the same backend scaffold as the other two repositories
(decision D-R1: it owns the store registry). The scaffold SHALL NOT include an Angular project.

#### Scenario: Backend scaffold present
- **WHEN** `npm run verify` runs in `CC_SUIT_TENANT_ADMIN` after replication
- **THEN** it SHALL pass, and `CLAUDE.md` SHALL state that the unit owns the store registry and publishes the K3 store events

#### Scenario: No Angular project
- **WHEN** this change is complete
- **THEN** `CC_SUIT_TENANT_ADMIN` SHALL contain no Angular workspace file (`angular.json`)

