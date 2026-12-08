# Capability: mfl-workspace-monorepo

Root of `../CC_SUIT_MFL`. Layout of `design.md` D1. Counts below are the values expected on the day of writing (2026-12-04); the tests read the repository, not the literals, wherever a sibling is the source.

## ADDED Requirements

### Requirement: One npm-workspaces monorepo with globs
The repository SHALL be a private npm-workspaces monorepo on Node.js 22 and npm 10.9 whose root `package.json` declares exactly the workspace globs `packages/*` and `services/*`, `engines.node` `>=22 <23`, and an `.nvmrc` identical to the one of `../CC_SUIT_MAESTRA`. The directory `web/` SHALL NOT be a workspace.

#### Scenario: Workspace list is complete
- **WHEN** the scaffold test runs `npm query .workspace` after `npm ci`
- **THEN** it SHALL list exactly 11 workspaces: `packages/{fiscal-port,test-signer,signing-cl,numbering,mfl-core,country-cl,cloud-kit}` and `services/{fiscal-config,local-instance,cloud-instance,outbox}`

#### Scenario: A new workspace needs no root edit
- **WHEN** a test creates `packages/probe-pkg/package.json` in a temporary copy of the repository and runs `npm query .workspace`
- **THEN** the result SHALL contain 12 entries and the root `package.json` SHALL be unchanged

#### Scenario: Wrong Node major stops verification
- **WHEN** `npm run verify` runs under Node major 18
- **THEN** it SHALL stop before any other step with a message naming the required major 22

#### Scenario: The console is not hoisted into the backend tree
- **WHEN** the test reads the root `package.json` and `web/package.json`
- **THEN** the root workspaces SHALL not match `web`, and `web/package.json` SHALL name `@angular/core` with a major of 21

### Requirement: Every package and service is a compilable stub
Each of the 11 workspaces SHALL contain `package.json` with the name given in design D1 (`@cc-suit/<directory>`, except `packages/signing-cl` which is `@cc-suit/mfl-signing-cl`), `tsconfig.json` extending the root `tsconfig.base.json` and `tsconfig.paths.json` (spelled `./../../tsconfig.base.json` and `./../../tsconfig.paths.json`, the same files, because the shared `check-secrets.sh` rejects a quote followed by `../` in a JSON file), `README.md`, `jest.config.cjs` and `src/index.ts` with an empty barrel. Services SHALL also contain `.env.example` and `openapi/.gitkeep`.

#### Scenario: All stubs type-check
- **WHEN** `npm run typecheck` runs on a fresh clone after `npm ci`
- **THEN** it SHALL exit 0 with 0 diagnostics in the 11 workspaces and in `web/`

#### Scenario: Every alias resolves
- **WHEN** the paths test reads `tsconfig.paths.json`
- **THEN** each of the 11 `@cc-suit/<name>` aliases SHALL resolve to an existing `<dir>/src/index.ts`, and there SHALL be no alias for a vendor folder (`vendor/k1/` and `vendor/k2/` are read by path, not by alias)

#### Scenario: Stub test runs
- **WHEN** `npm run test:unit` runs
- **THEN** every workspace SHALL run at least one test (a stub test importing its own barrel) and the run SHALL use `--maxWorkers=2`

#### Scenario: Package names
- **WHEN** the stub test reads the 11 `package.json` files
- **THEN** 10 names SHALL equal `@cc-suit/<directory>` and `packages/signing-cl` SHALL be named `@cc-suit/mfl-signing-cl`

### Requirement: mfl-core areas are pre-created behind a root barrel
`packages/mfl-core/src/` SHALL contain the 7 area folders `ports`, `engine`, `audit`, `limits`, `pg`, `standby`, `levels`, each with an `index.ts` (`ports` holds the content of capability `mfl-instance-ports`, the other six are empty barrels), and a root `src/index.ts` that already re-exports all 7, so no area owner edits the root barrel.

#### Scenario: Root barrel exports every area
- **WHEN** the test reads `packages/mfl-core/src/index.ts`
- **THEN** it SHALL contain one `export * from './<area>'` line per area, 7 in total, and compile

#### Scenario: Adding an export in an area does not touch the root
- **WHEN** a test appends `export const probe = 1;` to `packages/mfl-core/src/engine/index.ts` in a temporary copy
- **THEN** `import { probe } from '@cc-suit/mfl-core'` SHALL compile and `git diff --name-only` SHALL list only the area file

### Requirement: Strict TypeScript and fixed script names
The repository SHALL enable `strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `noImplicitOverride` and `noFallthroughCasesInSwitch` through the shared `tsconfig.base.json`, and the root `package.json` SHALL expose at least these 29 scripts, none empty: `typecheck`, `lint`, `test:unit`, `test:db`, `test:isolation`, `test`, `db:up`, `db:down`, `db:destroy`, `db:migrate`, `db:reset`, `check:service-changelogs`, `check:secrets`, `check:openapi`, `check:shared-drift`, `check:no-key-deps`, `check:bridge-parity`, `check:ownership`, `check:ports`, `check:i18n`, `check:core-drift`, `check:vendor-drift`, `check:image`, `web:test`, `web:build`, `check:web-build`, `verify`, `verify:fast`, `prepare`.

#### Scenario: Scripts exist
- **WHEN** the scaffold test reads the root `package.json`
- **THEN** all 29 names SHALL be present and none SHALL be empty

#### Scenario: Implicit any is rejected
- **WHEN** the strictness test compiles `function f(x) { return x; }` with the project options
- **THEN** it SHALL report diagnostic TS7006

#### Scenario: Unit tests need no database
- **WHEN** `npm run test:unit` runs with Docker stopped and no network
- **THEN** it SHALL pass

#### Scenario: Database tests fail when the database is down
- **WHEN** `npm run test:db` runs while the Compose database is stopped
- **THEN** it SHALL exit non-zero with a message that names `npm run db:up`

#### Scenario: Jest flags
- **WHEN** the scaffold test parses the scripts of the root and of the workspaces that call `jest`
- **THEN** each database script SHALL contain `--runInBand` and each other script SHALL contain `--maxWorkers=2`

### Requirement: Secret and commit gates
The repository SHALL run the shared secret scan and commit-message check through tracked hooks (`core.hooksPath` is `.githooks` after `npm run prepare`). The secret scan SHALL print file and line and never the matched value.

#### Scenario: Secret shape is blocked
- **WHEN** a test builds, at run time, a temporary file containing an AWS access key shape and stages it
- **THEN** `npm run check:secrets` SHALL exit non-zero, print the file and line, and not print the value

#### Scenario: A PEM block is blocked
- **WHEN** a test builds, at run time, a staged file whose first line is a PEM private-key header
- **THEN** `npm run check:secrets` SHALL exit non-zero and print the file and line only

#### Scenario: Hooks installed
- **WHEN** `npm run prepare` runs
- **THEN** `git config core.hooksPath` SHALL print `.githooks`

#### Scenario: Tests that run git are isolated
- **WHEN** a test spawns `git` or a script that spawns `git`
- **THEN** the child environment SHALL contain no variable starting with `GIT_`

### Requirement: CLAUDE.md states the unit boundaries and the lane rules
`CLAUDE.md` at the root SHALL have the nine headings `Purpose and boundaries`, `Where the specifications live`, `Working rules`, `Commands`, `Workspace layout`, `Vendor rules`, `Lane rules`, `Docker and ports`, `Security rules`, SHALL link `../CC_SUIT_SPECS` relatively, and SHALL state that this repository holds key-bearing code, that `packages/fiscal-port` and `packages/test-signer` must not import it, that no key, certificate, CAF or `.env` file is ever committed, that nobody edits `vendor/**` in a lane (the `Vendor rules` section SHALL name `vendor/k1/` and `vendor/k2/`, their sources and that the orchestrator copy commit happens at the end of wave 0), and that only the orchestrator commits the two lockfiles.

#### Scenario: Headings and rules present
- **WHEN** the test reads `CLAUDE.md`
- **THEN** it SHALL find the nine headings in that order, the relative link, and the four rules by text

#### Scenario: Commands table matches scripts
- **WHEN** the test compares the commands table with the root scripts
- **THEN** every script of the fixed list of 29 SHALL appear in the table

### Requirement: Verify script runs the whole chain
`npm run verify` SHALL run in this order: node major check, typecheck, lint, secret scan, service changelog check, OpenAPI lint, shared drift check, key guard, bridge parity, ownership self-test, i18n check, core drift check, vendor drift check, workspace unit tests, web tests, web build, web build check, image check, database tests (19 steps). `npm run verify:fast` SHALL run the first 15 steps (up to and including the web tests) and SHALL NOT call `docker`.

#### Scenario: verify is green on the skeleton
- **WHEN** `npm run verify` runs on the finished skeleton with Docker available and the siblings present
- **THEN** it SHALL exit 0 and its output SHALL list each of the 19 steps by name

#### Scenario: verify:fast needs no Docker
- **WHEN** `npm run verify:fast` runs with the Docker daemon stopped and a stub `docker` command on `PATH` that fails
- **THEN** it SHALL exit 0, list 15 steps and never call the stub

#### Scenario: A failing step stops the chain
- **WHEN** the key guard fails
- **THEN** `verify` SHALL exit non-zero before the bridge parity step runs

### Requirement: Lockfile and install policy
The repository SHALL have two lockfiles, `package-lock.json` (11 workspaces) and `web/package-lock.json`. Known dependencies of the planned lanes SHALL be installed by this change. After this change only the orchestrator commits either lockfile (they are in `forbiddenForLanes`).

#### Scenario: Lockfiles are consistent
- **WHEN** `npm ci --dry-run` runs at the root and in `web/`
- **THEN** both SHALL exit 0 and report no change to the lockfile

#### Scenario: A lane commit of a lockfile is refused
- **WHEN** the ownership check runs for lane `L4` over a diff that contains `package-lock.json`
- **THEN** it SHALL exit 1 with the reason `forbidden`
