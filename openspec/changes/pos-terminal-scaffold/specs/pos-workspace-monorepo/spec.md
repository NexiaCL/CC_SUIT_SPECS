# Capability: pos-workspace-monorepo

Root of `../CC_SUIT_POS`. Layout of `architecture.md` D-1. Counts below are the values expected on the day of writing (2026-12-04); the tests read the repository, not the literals, wherever a sibling is the source.

## ADDED Requirements

### Requirement: One npm-workspaces monorepo with globs
The repository SHALL be a private npm-workspaces monorepo on Node.js 22 and npm 10.9 whose root `package.json` declares exactly the workspace globs `apps/*`, `packages/*` and `services/*`, `engines.node` `>=22 <23`, and an `.nvmrc` identical to the one of `../CC_SUIT_MAESTRA`.

#### Scenario: Workspace list is complete
- **WHEN** the scaffold test runs `npm query .workspace` after `npm ci`
- **THEN** it SHALL list exactly 14 workspaces: `apps/terminal`; `packages/{pos-core,store-ports,store-sqlite,replica-client,sync-core,sync-store-pg,fiscal-client,device-ports,cloud-kit}`; `services/{sync,gateway,reporting,branch-server}`

#### Scenario: A new workspace needs no root edit
- **WHEN** a test creates `packages/probe-pkg/package.json` in a temporary copy of the repository and runs `npm query .workspace`
- **THEN** the result SHALL contain 15 entries and the root `package.json` SHALL be unchanged

#### Scenario: Wrong Node major stops verification
- **WHEN** `npm run verify` runs under Node major 18
- **THEN** it SHALL stop before any other step with a message naming the required major 22

### Requirement: Every package and service is a compilable stub
Each of the 13 package and service workspaces SHALL contain `package.json` named `@cc-suit/<directory>`, `tsconfig.json` extending `../../tsconfig.base.json` and `../../tsconfig.paths.json`, `README.md`, and `src/index.ts` with an empty barrel. Backend workspaces SHALL also contain `jest.config.cjs`. Services SHALL contain `.env.example`.

#### Scenario: All stubs type-check
- **WHEN** `npm run typecheck` runs on a fresh clone after `npm ci`
- **THEN** it SHALL exit 0 with 0 diagnostics in all 14 workspaces

#### Scenario: Every alias resolves
- **WHEN** the paths test reads `tsconfig.paths.json`
- **THEN** every `@cc-suit/<name>` alias for the 13 package and service workspaces SHALL resolve to an existing `<dir>/src/index.ts`, and the vendor aliases SHALL resolve to existing files once their vendor folder is populated. `tsconfig.paths.json` SHALL also hold the 4 subpath aliases of the conformance suites and fakes that other changes import: `@cc-suit/sync-core/conformance` (to `packages/sync-core/conformance/index.ts`, change `pos-sync-upload-contract`), `@cc-suit/store-ports/conformance` and `@cc-suit/device-ports/conformance` (to `packages/<name>/conformance/index.ts`) and `@cc-suit/device-ports/fakes` (to `packages/device-ports/src/fakes/index.ts`, change `pos-terminal-store-contract`); each target is a stub `export {}` file created here and filled by its owner change

#### Scenario: Conformance subpath aliases resolve
- **WHEN** the paths test resolves `@cc-suit/sync-core/conformance`, `@cc-suit/store-ports/conformance`, `@cc-suit/device-ports/conformance` and `@cc-suit/device-ports/fakes`
- **THEN** each SHALL resolve to an existing file, and `tsc --noEmit` on a fixture that imports all four SHALL exit 0

#### Scenario: Stub test runs
- **WHEN** `npm run test:unit` runs
- **THEN** every backend workspace SHALL run at least one test (a stub test importing its own barrel) and the root run SHALL use `--maxWorkers=2`

### Requirement: pos-core areas are pre-created behind a root barrel
`packages/pos-core/src/` SHALL contain the 11 area folders `sale`, `checkout`, `idempotency`, `permissions`, `operators`, `identity`, `till`, `payments`, `receipt`, `returns`, `reporting`, each with an `index.ts`, and a root `src/index.ts` that already re-exports all 11, so no area owner edits the root barrel.

#### Scenario: Root barrel exports every area
- **WHEN** the test reads `packages/pos-core/src/index.ts`
- **THEN** it SHALL contain one `export * from './<area>'` line per area, 11 in total, and compile

#### Scenario: Adding an export in an area does not touch the root
- **WHEN** a test appends `export const probe = 1;` to `packages/pos-core/src/sale/index.ts` in a temporary copy
- **THEN** `import { probe } from '@cc-suit/pos-core'` SHALL compile and `git diff --name-only` SHALL list only the area file

### Requirement: Strict TypeScript and fixed script names
The repository SHALL enable `strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `noImplicitOverride` and `noFallthroughCasesInSwitch` through the shared `tsconfig.base.json`, and SHALL expose exactly these root npm scripts: `typecheck`, `lint`, `test:unit`, `test:db`, `test:isolation`, `test`, `db:up`, `db:down`, `db:destroy`, `db:migrate`, `db:reset`, `check:service-changelogs`, `check:secrets`, `check:vendor`, `check:vectors`, `check:no-key-deps`, `check:shared-drift`, `check:ownership`, `check:ports`, `check:i18n`, `check:image`, `terminal:test`, `terminal:build`, `check:terminal-build`, `verify`, `verify:fast`, `prepare` (27 names).

#### Scenario: Scripts exist
- **WHEN** the scaffold test reads the root `package.json`
- **THEN** all 27 names SHALL be present and none SHALL be empty

#### Scenario: Implicit any is rejected
- **WHEN** the strictness test compiles `function f(x) { return x; }` with the project options
- **THEN** it SHALL report diagnostic TS7006

#### Scenario: Unit tests need no database
- **WHEN** `npm run test:unit` runs with Docker stopped and no network
- **THEN** it SHALL pass

#### Scenario: Database tests fail when the database is down
- **WHEN** `npm run test:db` runs while the Compose database is stopped
- **THEN** it SHALL exit non-zero with a message that names `npm run db:up`

### Requirement: Shared files are byte-identical with the Phase 1 repositories
The repository SHALL contain the shared set of `../CC_SUIT_MAESTRA/scripts/check-shared-drift.sh` (`test-support/tenant-isolation/**`, `scripts/check-commit-msg.mjs`, `scripts/check-secrets.sh`, `scripts/check-changelog.mjs`, `tsconfig.base.json`, `eslint.config.mjs`, `jest.config.base.cjs`, `.githooks/*`) byte-identical, and a `test-support/SHARED_MANIFEST.sha256` produced by that script. POS-only needs SHALL live in other files (`tsconfig.paths.json`, `eslint.boundaries.config.mjs`, `scripts/check-service-changelogs.mjs`).

#### Scenario: Drift check passes with the three siblings
- **WHEN** `bash scripts/check-shared-drift.sh ../CC_SUIT_MAESTRA ../CC_SUIT_ADMIN ../CC_SUIT_TENANT_ADMIN` runs with the siblings on `main`
- **THEN** it SHALL print `identical to` once per sibling and exit 0

#### Scenario: A shared file edited in POS alone
- **WHEN** a test changes one byte of `tsconfig.base.json` in a temporary copy
- **THEN** the check SHALL exit 1 and name `tsconfig.base.json`

#### Scenario: Missing sibling is a warning
- **WHEN** the check runs with a sibling path that does not exist
- **THEN** it SHALL print a warning naming the sibling, skip it, and exit 0 if the others match

### Requirement: Secret and commit gates
The repository SHALL run the shared secret scan and commit-message check through tracked hooks (`core.hooksPath` is `.githooks` after `npm run prepare`). The secret scan SHALL print file and line and never the matched value.

#### Scenario: Secret shape is blocked
- **WHEN** a test builds, at run time, a temporary file containing an AWS access key shape and stages it
- **THEN** `npm run check:secrets` SHALL exit non-zero, print the file and line, and not print the value

#### Scenario: Hooks installed
- **WHEN** `npm run prepare` runs
- **THEN** `git config core.hooksPath` SHALL print `.githooks`

#### Scenario: Tests that run git are isolated
- **WHEN** a test spawns `git` or a script that spawns `git`
- **THEN** the child environment SHALL contain no variable starting with `GIT_`

### Requirement: CLAUDE.md states the unit boundaries and the lane rules
`CLAUDE.md` at the root SHALL have the nine headings `Purpose and boundaries`, `Where the specifications live`, `Working rules`, `Commands`, `Workspace layout`, `Vendor rules`, `Lane rules`, `Docker and ports`, `Security rules`, SHALL link `../CC_SUIT_SPECS` relatively, and SHALL state that the terminal and the branch server hold no fiscal key, that nobody edits `vendor/**` in a lane, and that only the orchestrator commits `package-lock.json`.

#### Scenario: Headings and rules present
- **WHEN** the test reads `CLAUDE.md`
- **THEN** it SHALL find the nine headings in that order, the relative link, and the three rules

#### Scenario: Commands table matches scripts
- **WHEN** the test compares the commands table with the root scripts
- **THEN** every script of the fixed list of 27 SHALL appear in the table

### Requirement: Verify script runs the whole chain
`npm run verify` SHALL run in order: Node major check, typecheck, lint, secret scan, service changelog check, vendor drift check, vector check, key-dependency check, shared drift check, ownership self-test, i18n check, workspace unit tests, terminal tests, terminal build, terminal build check, image check, database tests. `npm run verify:fast` SHALL run the same chain without the last four steps (terminal build, terminal build check, image check, database tests) and without Docker.

#### Scenario: verify is green on the skeleton
- **WHEN** `npm run verify` runs on the finished skeleton with Docker available and the siblings present
- **THEN** it SHALL exit 0 and its output SHALL list each of the 17 steps by name

#### Scenario: verify:fast needs no Docker
- **WHEN** `npm run verify:fast` runs with the Docker daemon stopped
- **THEN** it SHALL exit 0 and SHALL NOT call `docker`

#### Scenario: A failing step stops the chain
- **WHEN** the vector check fails
- **THEN** `verify` SHALL exit non-zero before the shared drift check runs

### Requirement: Lockfile and dependency policy
One `package-lock.json` SHALL describe all 14 workspaces. Known dependencies of the planned lanes SHALL be installed by this change, among them (amendment A-22) `@noble/hashes` in `apps/terminal` and `packages/pos-core` (the scrypt of the operator verifier, P06) and `jose` in `services/branch-server` and `services/sync` (P12, P15). A workspace SHALL NOT depend on `signing-cl`, `@cc-suit/mfl-signing-cl`, `node-forge` or `xml-crypto`.

#### Scenario: Noble hashes and jose are installed
- **WHEN** the scaffold test reads the `dependencies` of `apps/terminal`, `packages/pos-core`, `services/branch-server` and `services/sync`
- **THEN** `@noble/hashes` SHALL be present in the first two, `jose` SHALL be present in the last two, and `npm ls @noble/hashes jose` SHALL exit 0

#### Scenario: Lockfile is consistent
- **WHEN** `npm ci --dry-run` runs
- **THEN** it SHALL exit 0 and report no change to the lockfile

#### Scenario: Banned key dependency reached through a transitive path
- **WHEN** a test adds `node-forge` as a dependency of a package that `apps/terminal` depends on, in a temporary copy
- **THEN** `npm run check:no-key-deps` SHALL exit 1 and print the path from `apps/terminal` to `node-forge`

#### Scenario: Clean graph
- **WHEN** `npm run check:no-key-deps` runs on the skeleton
- **THEN** it SHALL exit 0 and report 3 roots checked: `apps/terminal`, `packages/fiscal-client`, `services/branch-server`
