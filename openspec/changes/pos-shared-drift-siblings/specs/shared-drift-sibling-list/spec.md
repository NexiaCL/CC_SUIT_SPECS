# Capability: shared-drift-sibling-list

The default sibling list of `scripts/check-shared-drift.sh` in `CC_SUIT_ADMIN`, `CC_SUIT_TENANT_ADMIN` and `CC_SUIT_MAESTRA`. Rationale in `design.md` D1, D2, D4, D5. Tests use temporary repositories built by the existing test helper (`createRepository`), never the real checkouts.

## ADDED Requirements

### Requirement: Five default siblings, self skipped
In each of the three repositories the script SHALL use as its default sibling list, in this order, `../CC_SUIT_ADMIN`, `../CC_SUIT_MAESTRA`, `../CC_SUIT_TENANT_ADMIN`, `../CC_SUIT_POS`, `../CC_SUIT_MFL`. The repository's own entry SHALL be skipped by real path. Explicit arguments SHALL replace the list.

#### Scenario: Five repositories side by side
- **WHEN** a test creates five repositories named as above with identical shared sets and runs the script of `CC_SUIT_ADMIN` with no arguments
- **THEN** it SHALL exit 0 and print `identical to ../CC_SUIT_MAESTRA`, `../CC_SUIT_TENANT_ADMIN`, `../CC_SUIT_POS` and `../CC_SUIT_MFL` and no line for itself

#### Scenario: The same in each of the three repositories
- **WHEN** the same test runs with the script of `CC_SUIT_TENANT_ADMIN` and of `CC_SUIT_MAESTRA` as the repository under test
- **THEN** each SHALL print `identical to` for the other four

#### Scenario: Only the Phase 1 repositories exist
- **WHEN** only the three Phase 1 repositories exist
- **THEN** the script SHALL exit 0, print `identical to` twice, and print on stderr one warning for `../CC_SUIT_POS` and one for `../CC_SUIT_MFL` containing `not found, skipped`

#### Scenario: A lone checkout still verifies
- **WHEN** a repository has no sibling at all
- **THEN** the script SHALL exit 0 with four warnings

#### Scenario: Explicit arguments override
- **WHEN** the script runs with the single argument `../CC_SUIT_MAESTRA`
- **THEN** it SHALL compare only that sibling and print no warning for POS or MFL

### Requirement: Drift in POS or MFL fails the Phase 1 repository
A shared file that differs in POS or MFL, is missing there, or exists there but not in the own manifest SHALL make the script exit 1 and name the file and the sibling.

#### Scenario: Byte changed in POS
- **WHEN** one byte of `tsconfig.base.json` differs in `CC_SUIT_POS`
- **THEN** the script SHALL exit 1 and print `shared files differ from ../CC_SUIT_POS` and `tsconfig.base.json`

#### Scenario: File missing in MFL
- **WHEN** `scripts/check-secrets.sh` is missing in `CC_SUIT_MFL`
- **THEN** the script SHALL exit 1 naming that file and `../CC_SUIT_MFL`

#### Scenario: Extra hook in POS only
- **WHEN** `.githooks/pre-push-lanes` exists in `CC_SUIT_POS` and in no other repository
- **THEN** the script SHALL exit 1 printing `.githooks/pre-push-lanes (only in ../CC_SUIT_POS)` and the line `a shared file is added to all five repositories together`

#### Scenario: Extra tenant-isolation file in MFL only
- **WHEN** `test-support/tenant-isolation/extra.ts` exists in `CC_SUIT_MFL` only
- **THEN** the script SHALL exit 1 naming it with `(only in ../CC_SUIT_MFL)`

#### Scenario: Per-repository files are not shared
- **WHEN** POS has `scripts/check-lane-ownership.mjs` and MFL has `scripts/check-no-key-deps.mjs` and no other repository has them
- **THEN** the script SHALL exit 0 (they are outside the shared set)

#### Scenario: The real five repositories
- **WHEN** the wave 5 gate runs `bash scripts/check-shared-drift.sh --require-all` in each of the three real repositories with all five on their integration branches
- **THEN** each SHALL exit 0 and print four `identical to` lines (recorded in the report)

### Requirement: --require-all turns a missing sibling into an error
With `--require-all` the script SHALL exit 1 with `required sibling not found: <path>` for any listed sibling that is not a directory, for the default list and for an explicit list. Without the flag a missing sibling SHALL remain a warning. `--write` with `--require-all` SHALL exit 2 with a usage message. The flag SHALL be accepted before or after the sibling arguments. `npm run verify` SHALL NOT pass the flag.

#### Scenario: Missing MFL with the flag
- **WHEN** `--require-all` runs and `../CC_SUIT_MFL` does not exist
- **THEN** the script SHALL exit 1 and print `required sibling not found: ../CC_SUIT_MFL`

#### Scenario: All present with the flag
- **WHEN** `--require-all` runs with the five repositories present and identical
- **THEN** the script SHALL exit 0

#### Scenario: Explicit list with the flag
- **WHEN** `--require-all ../CC_SUIT_MAESTRA ../nope` runs
- **THEN** the script SHALL exit 1 naming `../nope`

#### Scenario: Flag position
- **WHEN** the flag comes after the sibling arguments
- **THEN** the result SHALL be the same as with the flag first

#### Scenario: Write is refused with the flag
- **WHEN** `--write --require-all` runs
- **THEN** the script SHALL exit 2, print a usage line, and leave `test-support/SHARED_MANIFEST.sha256` unchanged

#### Scenario: Verify does not use the flag
- **WHEN** a test reads the `verify` and `check:shared-drift` script entries of `package.json`
- **THEN** neither SHALL contain `--require-all`

### Requirement: Documentation states the list and the rule
`docs/dev-environment.md` of each of the three repositories SHALL state the five-entry default list, that a missing sibling is a warning, `--require-all`, and that a shared file is added to all five repositories together.

#### Scenario: Doc check
- **WHEN** a test reads the "Shared files" section of `docs/dev-environment.md`
- **THEN** it SHALL contain `CC_SUIT_POS`, `CC_SUIT_MFL`, `--require-all` and the phrase `all five repositories`
