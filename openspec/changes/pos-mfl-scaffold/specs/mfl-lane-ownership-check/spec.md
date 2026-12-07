# Capability: mfl-lane-ownership-check

`ownership.json` at the root of `../CC_SUIT_MFL` and `scripts/check-lane-ownership.mjs <lane>`. The data is the MFL table of `factory/jobs/027-phase2-pos-and-signing/parallel-plan.md` section 6 plus the amendments of `design.md` D9. Lanes run the check before their last commit and before merge (cross-lane rule 1). The format and the algorithm are those of capability `lane-ownership-check` of `pos-terminal-scaffold`, restated here because that change is not a contract of this one.

## ADDED Requirements

### Requirement: ownership.json is generated from the plan table
`ownership.json` SHALL list the 9 MFL lanes `0B`, `L3`, `L4`, `L6`, `L11`, `L12`, `L13`, `L14`, `L16` and the pseudo-lane `orchestrator`, each with `wave`, `changes`, `include` globs, optional `exclude` globs, optional `allowForbidden` paths and optional `amendment` marker, plus a `forbiddenForLanes` list. Waves SHALL be `0B`: 0, `L3`: 1, `L4`: 1, `L6`: 2, `L11`: 3, `L14`: 3, `L12`: 4, `L13`: 4, `L16`: 5. The file SHALL validate against `scripts/ownership.schema.json`.

#### Scenario: Lanes, waves and changes
- **WHEN** the ownership test reads the file
- **THEN** it SHALL find exactly the 10 lane ids above with the listed waves and these change ids: `0B` E6, E7, E7b; `L3` M01, M02; `L4` M03, M04; `L6` M05, M06; `L11` M07; `L14` M13; `L12` M09, M10; `L13` M08; `L16` M11, M12

#### Scenario: Every path of the plan table is owned
- **WHEN** the test iterates the fixture of section 6 (one representative path per row, for example `packages/signing-cl/src/index.ts` for L3, `services/fiscal-config/src/index.ts` for L4, `packages/mfl-core/src/engine/index.ts` for L6, `services/local-instance/src/extensions/standby/index.ts` for L13, `web/src/app/features/ledger/ledger.routes.ts` for L14, `services/outbox/src/index.ts` for L12, `packages/mfl-core/src/levels/index.ts` for L16)
- **THEN** each SHALL match the `include` and no `exclude` of exactly the lane that row names

#### Scenario: Schema violation
- **WHEN** a test removes `wave` from one lane in a temporary copy
- **THEN** schema validation SHALL fail naming the lane

#### Scenario: Amendments are marked
- **WHEN** the test lists the entries of `ownership.json` that go beyond the plan table
- **THEN** it SHALL find exactly four entries in three amendments, each entry with `"amendment": "OQ-E6-3"`: the `L16` include `services/fiscal-config/db/changelog/provisioning/**` and the matching `L4` exclude, the `L14` include `web/src/assets/i18n/**`, and the `0B` exclude `vendor/**`

### Requirement: At most one lane per wave owns a file
For every tracked file of the skeleton and every path of the section 6 fixture, at most one lane of the same wave SHALL own it. Excludes SHALL be used so that a broader glob (`services/local-instance/**` of L6) does not overlap a narrower one of the same wave.

#### Scenario: No same-wave overlap
- **WHEN** the overlap test evaluates all lanes of waves 1 to 5 over the tracked files and the fixture
- **THEN** every file SHALL have at most one owner per wave

#### Scenario: Overlap is detected
- **WHEN** the test adds `services/local-instance/src/extensions/**` to lane `L13` in a temporary copy (`L12`, same wave 4, owns `services/local-instance/src/extensions/registry-client/**`)
- **THEN** the overlap test SHALL fail naming both lanes and the file `services/local-instance/src/extensions/registry-client/index.ts`

#### Scenario: Later wave may reuse a path
- **WHEN** `L6` (wave 2, `services/local-instance/**` minus `src/extensions/**`) and `L12` (wave 4, `services/local-instance/src/extensions/registry-client/**`) are compared
- **THEN** the overlap test SHALL pass because the paths do not overlap, and `L4` (wave 1, `services/fiscal-config/**` minus `src/provisioning/**`) against `L16` (wave 5) SHALL pass because the waves differ

### Requirement: The check fails any diff outside the lane's owned paths
`node scripts/check-lane-ownership.mjs <lane> [--base <ref>]` SHALL collect the paths of `git diff --name-status --no-renames <base>..HEAD` plus staged, unstaged and untracked paths of `git status --porcelain=v1 -uall`, and SHALL exit 0 only when every path matches an `include` glob of the lane, matches no `exclude` glob, and either matches none of `forbiddenForLanes` or is named literally in the lane's `allowForbidden`. The base SHALL be `--base`, else the environment variable `LANE_BASE`, else the tag `027-wave-<wave of the lane>-base`. Globs use `picomatch` with `dot: true`.

#### Scenario: Clean lane
- **WHEN** lane `L12` has changed only `services/outbox/src/index.ts` and `services/outbox/src/hold/hold.ts`
- **THEN** the check SHALL exit 0 and print `2 paths checked, 0 outside`

#### Scenario: File outside the lane
- **WHEN** lane `L12` also changed `services/fiscal-config/src/index.ts`
- **THEN** the check SHALL exit 1 and print that path once with the reason `not owned`

#### Scenario: Excluded path
- **WHEN** lane `L6` changed `services/local-instance/src/extensions/standby/index.ts`
- **THEN** the check SHALL exit 1 with the reason `excluded`

#### Scenario: Lockfile and vendor
- **WHEN** lane `L4` changed `package-lock.json` and `vendor/k2/README.md`
- **THEN** the check SHALL exit 1 listing both with the reason `forbidden`

#### Scenario: Frozen contract folders
- **WHEN** lane `L14` changed `services/outbox/openapi/outbox.v1.yaml` and lane `L6` changed `packages/mfl-core/src/ports/signing-store.ts`
- **THEN** each check SHALL exit 1 with the reason `forbidden` (or `not owned` where the lane's globs do not reach the path)

#### Scenario: Literal exception for L3
- **WHEN** lane `L3` changed `scripts/check-bridge-parity.sh` and `scripts/generate-bridge-vectors.mjs`
- **THEN** the check SHALL exit 0, and it SHALL exit 1 with `forbidden` for `scripts/check-secrets.sh`

#### Scenario: Rename counts both ends
- **WHEN** lane `L12` renamed `services/outbox/src/a.ts` to `services/fiscal-config/src/a.ts`
- **THEN** the check SHALL exit 1 naming the new path

#### Scenario: Uncommitted and untracked files are checked
- **WHEN** lane `L12` has a clean history but an untracked file `web/src/app/features/outbox/x.ts`
- **THEN** the check SHALL exit 1 naming that file

#### Scenario: Orchestrator and lane 0B
- **WHEN** the lane is `orchestrator` or `0B` and the diff holds `package-lock.json`, `scripts/check-lane-ownership.mjs` and `packages/fiscal-port/src/index.ts`
- **THEN** the check SHALL exit 0 in both cases, and for `0B` a change of `vendor/k2/README.md` SHALL exit 1 with the reason `excluded` while for `orchestrator` it SHALL exit 0

#### Scenario: Missing base
- **WHEN** no `--base`, no `LANE_BASE` and no tag `027-wave-4-base` exist for lane `L12`
- **THEN** the check SHALL exit 2 naming the three ways to give a base

#### Scenario: Unknown lane
- **WHEN** the lane argument is `L99`
- **THEN** the check SHALL exit 2 and list the valid lane ids

#### Scenario: Empty diff
- **WHEN** nothing changed since the base
- **THEN** the check SHALL exit 0 and print `0 paths checked, 0 outside`

#### Scenario: Output is safe
- **WHEN** the check prints a failure
- **THEN** it SHALL print paths and reasons only, never file contents or diff hunks

### Requirement: The check does not depend on the caller's git environment
The script and its tests SHALL work when the process environment contains `GIT_DIR`, `GIT_WORK_TREE` or `GIT_INDEX_FILE` (set by hooks and factory worktrees): the script SHALL remove every variable starting with `GIT_` from the environment of the git commands it runs, and the tests SHALL do the same for the processes they spawn.

#### Scenario: Hook environment
- **WHEN** the check runs with `GIT_DIR` pointing at another repository
- **THEN** it SHALL still inspect the repository in its own working directory and not the other one

### Requirement: The ownership self-run is part of verify
`npm run check:ownership` SHALL validate the schema, run the overlap test and run the script for the lane `orchestrator` once as a self-test; it SHALL be the 10th step of `verify` and `verify:fast`.

#### Scenario: Self-test is green
- **WHEN** `npm run check:ownership` runs on the finished skeleton
- **THEN** it SHALL exit 0 and print the number of lanes checked (10)
