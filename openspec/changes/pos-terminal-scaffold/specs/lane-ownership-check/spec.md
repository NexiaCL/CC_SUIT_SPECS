# Capability: lane-ownership-check

`ownership.json` at the root of `../CC_SUIT_POS` and `scripts/check-lane-ownership.mjs <lane>`. The data is the POS table of `factory/jobs/027-phase2-pos-and-signing/parallel-plan.md` section 6. Lanes run the check before their last commit and before merge (cross-lane rule 1).

## ADDED Requirements

### Requirement: ownership.json is generated from the plan table
`ownership.json` SHALL list the 11 POS lanes `0A`, `L1`, `L2`, `L5`, `L7`, `L8`, `L9`, `L10`, `L15`, `L17`, `L18` and the pseudo-lane `orchestrator`, each with `wave`, `changes`, `include` globs, optional `exclude` globs and optional `jsonKeys`, plus a `forbiddenForLanes` list. Waves SHALL be 0A: 0, L1: 1, L2: 1, L5: 2, L7: 2, L8: 2, L9: 3, L10: 3, L15: 4, L17: 5, L18: 5. The file SHALL validate against `scripts/ownership.schema.json`.

#### Scenario: Lanes and waves
- **WHEN** the ownership test reads the file
- **THEN** it SHALL find exactly the 12 lane ids above with the listed waves and the change ids of the plan (0A: E3, E4, E5; L1: P01, P04; L2: P02, P03; L5: P12, P05, P13, P16; L7: P07, P08; L8: P09, P10, P11; L9: P14, P18, P06; L10: P15, P17; L15: P24, P25, P19; L17: P20; L18: P22)

#### Scenario: Every path of the plan table is owned
- **WHEN** the test iterates the fixture of section 6 (one representative path per row of the table, for example `packages/pos-core/src/sale/index.ts` for L1, `services/branch-server/src/extensions/index.ts` for L10, `packages/store-sqlite/src/migrations/till/0300-x.sql` for L8)
- **THEN** each SHALL match the `include` and no `exclude` of exactly the lane that row names

#### Scenario: Schema violation
- **WHEN** a test removes `wave` from one lane in a temporary copy
- **THEN** schema validation SHALL fail naming the lane

### Requirement: Amended lane rows (S-1 amendments A-10, A-14 and the identity migration split)
The `include` and `exclude` globs of `ownership.json` SHALL reflect these rows of the plan table, in addition to the rows already listed: lane `L1` (wave 1, changes P01 and P04) owns `packages/pos-core/src/checkout/**`, which includes the file `packages/pos-core/src/checkout/format.ts` (the shared amount formatter `formatDecimal`, owner P01, A-14), and the file `packages/pos-core/conformance/sale/format-vectors.json`; lane `L9` (wave 3) owns `packages/store-sqlite/src/migrations/identity/65*` to `69*` (the migration numbers 650 to 699 of the identity area) and the repository file `packages/store-sqlite/src/repositories/operator.sqlite.ts`; lane `L8` (wave 2) owns `packages/pos-core/src/{till,payments,receipt,returns}/**` except `packages/pos-core/src/payments/format.ts`, which L8 no longer owns (the formatter moved to P01). Lane `L2` SHALL exclude `operator.sqlite.ts` and the identity migration numbers 650 to 699 as it already excludes the till, identity and fiscal files.

#### Scenario: L1 owns the formatter and its vectors
- **WHEN** lane `L1` changed `packages/pos-core/src/checkout/format.ts` and `packages/pos-core/conformance/sale/format-vectors.json`
- **THEN** the check SHALL exit 0 and print `2 paths checked, 0 outside`

#### Scenario: L8 no longer owns the payments formatter
- **WHEN** lane `L8` changed `packages/pos-core/src/payments/format.ts`
- **THEN** the check SHALL exit 1 with the reason `excluded`, and the same lane changing `packages/pos-core/src/payments/index.ts` SHALL exit 0

#### Scenario: L9 owns operator migrations and its repository file
- **WHEN** lane `L9` changed `packages/store-sqlite/src/migrations/identity/650-create-operator.sql` and `packages/store-sqlite/src/repositories/operator.sqlite.ts`
- **THEN** the check SHALL exit 0, and a change of `packages/store-sqlite/src/migrations/identity/640-x.sql` by lane `L9` SHALL exit 1 with the reason `not owned`

#### Scenario: L2 does not own the operator repository
- **WHEN** lane `L2` changed `packages/store-sqlite/src/repositories/operator.sqlite.ts`
- **THEN** the check SHALL exit 1 with the reason `excluded`

### Requirement: At most one lane per wave owns a file
For every tracked file of the skeleton and every path of the section 6 fixture, at most one lane of the same wave SHALL own it. Excludes SHALL be used so that a broader glob (L2: `packages/store-sqlite/**`) does not overlap a narrower one of the same wave.

#### Scenario: No same-wave overlap
- **WHEN** the overlap test evaluates all lanes of waves 1, 2, 3, 4 and 5 over the tracked files
- **THEN** every file SHALL have at most one owner per wave

#### Scenario: Overlap is detected
- **WHEN** the test adds `packages/pos-core/**` to lane L7 in a temporary copy (L8, same wave 2, owns `packages/pos-core/src/{till,payments,receipt,returns}/**`)
- **THEN** the overlap test SHALL fail naming both lanes and the file `packages/pos-core/src/till/index.ts`

#### Scenario: Later wave may reuse a path
- **WHEN** L2 (wave 1, `packages/store-sqlite/**` minus the till, identity and fiscal files) and L8 (wave 2, `packages/store-sqlite/src/repositories/{till,tender}.sqlite.ts`) are compared
- **THEN** the overlap test SHALL pass because the waves differ

### Requirement: The check fails any diff outside the lane's owned paths
`node scripts/check-lane-ownership.mjs <lane> [--base <ref>]` SHALL collect the paths of `git diff --name-status --no-renames <base>..HEAD` plus staged, unstaged and untracked paths of `git status --porcelain=v1 -uall`, and SHALL exit 0 only when every path matches an `include` glob of the lane, matches no `exclude` glob, and matches no `forbiddenForLanes` glob. The base SHALL be `--base`, else the environment variable `LANE_BASE`, else the tag `027-wave-<wave of the lane>-base`.

#### Scenario: Clean lane
- **WHEN** lane `L7` has changed only `apps/terminal/src/app/features/checkout/checkout.routes.ts` and `apps/terminal/src/app/features/checkout/scan.component.ts`
- **THEN** the check SHALL exit 0 and print `2 paths checked, 0 outside`

#### Scenario: File outside the lane
- **WHEN** lane `L7` also changed `apps/terminal/src/app/features/till/till.routes.ts`
- **THEN** the check SHALL exit 1 and print that path once with the reason `not owned`

#### Scenario: Excluded path
- **WHEN** lane `L2` changed `packages/store-sqlite/src/repositories/till.sqlite.ts`
- **THEN** the check SHALL exit 1 with the reason `excluded`

#### Scenario: Lockfile and vendor
- **WHEN** lane `L5` changed `package-lock.json` and `vendor/k9/contracts/k9/hint.v1.schema.json`
- **THEN** the check SHALL exit 1 listing both with the reason `forbidden`

#### Scenario: Rename counts both ends
- **WHEN** lane `L7` renamed `apps/terminal/src/app/features/checkout/a.ts` to `apps/terminal/src/app/features/till/a.ts`
- **THEN** the check SHALL exit 1 naming the new path

#### Scenario: Uncommitted and untracked files are checked
- **WHEN** lane `L7` has a clean history but an untracked file `services/sync/src/x.ts`
- **THEN** the check SHALL exit 1 naming that file

#### Scenario: Orchestrator and lane 0A
- **WHEN** the lane is `orchestrator` or `0A` and the diff holds `package-lock.json`, `vendor/k4/VENDOR_MANIFEST.sha256` and `scripts/check-lane-ownership.mjs`
- **THEN** the check SHALL exit 0 in both cases, because both are exempt from `forbiddenForLanes` and `0A` owns the root, `vendor/**` and `scripts/**` (plan section 6, row 0A)

#### Scenario: Missing base
- **WHEN** no `--base`, no `LANE_BASE` and no tag `027-wave-2-base` exist for lane `L7`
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

### Requirement: Shared JSON files are owned by key
For each path listed in a lane's `jsonKeys` (the two i18n catalogues `apps/terminal/src/assets/i18n/es-CL.json` and `en.json`), the check SHALL parse the file at the base and now, compute the top-level keys whose values differ (added, removed or changed), and fail when one is not in the lane's key list. A lane that lists no keys for the file SHALL be treated as not owning it. The key lists SHALL follow the plan: L7 `checkout`; L8 `till`, `tender`, `receipt`, `returns`; L9 `sync`, `operator`, `fleet`; L1 `enrolment`; L2 `replica`; L15 `reports`, `supervisor`; `0A` and `orchestrator` all keys.

#### Scenario: Own key
- **WHEN** lane `L7` adds `"checkout": {"scan": "Escanear"}` content to both catalogues
- **THEN** the check SHALL pass for those two files

#### Scenario: Foreign key
- **WHEN** lane `L7` changes the value of `till` in `en.json`
- **THEN** the check SHALL exit 1 with the reason `json key` naming `en.json` and the key `till`

#### Scenario: Same file, two lanes, same wave
- **WHEN** lanes `L7` and `L8` (wave 2) each change only their own keys of `es-CL.json` and the two branches are merged by `git merge`
- **THEN** the merge SHALL complete without a textual conflict in the skeleton layout (top-level keys sorted alphabetically, one block per key, at least one unchanged key between the keys of the two lanes), proven by a test that performs the merge in a temporary repository

#### Scenario: Invalid JSON
- **WHEN** a lane leaves `en.json` unparsable
- **THEN** the check SHALL exit 1 with the reason `json invalid`

### Requirement: The check does not depend on the caller's git environment
The script and its tests SHALL work when the process environment contains `GIT_DIR`, `GIT_WORK_TREE` or `GIT_INDEX_FILE` (set by hooks and factory worktrees): the script SHALL remove every variable starting with `GIT_` from the environment of the git commands it runs, and the tests SHALL do the same for the processes they spawn.

#### Scenario: Hook environment
- **WHEN** the check runs with `GIT_DIR` pointing at another repository
- **THEN** it SHALL still inspect the repository in its own working directory and not the other one
