# Capability: shared-drift-consumer-dedup

The K9 section of `CC_SUIT_TENANT_ADMIN/scripts/check-shared-drift.sh` compares each consumer once. Rationale in `design.md` D3. The other two repositories have no K9 section and no change here.

## ADDED Requirements

### Requirement: A K9 consumer named twice is compared once
When the same real path is present in the sibling list and in `K9_DEFAULT_CONSUMERS`, the K9 section SHALL compare it once and print its line once, whether the list is the default or explicit.

#### Scenario: POS with a contracts/k9 folder, default list
- **WHEN** a test builds a TENANT_ADMIN repository with a `contracts/k9` folder and a sibling `CC_SUIT_POS` holding an identical `contracts/k9` copy, and runs the script with no arguments
- **THEN** stdout SHALL contain `K9 files identical to ../CC_SUIT_POS` exactly once

#### Scenario: Explicit list that includes POS
- **WHEN** the script runs with `../CC_SUIT_POS` as an explicit argument
- **THEN** the K9 line SHALL appear exactly once

#### Scenario: Differences are reported once
- **WHEN** the `CC_SUIT_POS` copy differs in one K9 file
- **THEN** stderr SHALL contain `K9 files differ from ../CC_SUIT_POS` exactly once and the script SHALL exit 1

#### Scenario: Same directory by two spellings
- **WHEN** the list holds `../CC_SUIT_POS` and `/abs/path/to/CC_SUIT_POS` for the same directory
- **THEN** the consumer SHALL be compared once (real-path de-duplication)

### Requirement: Behaviour for other siblings is unchanged
A sibling without a `contracts/k9` folder SHALL still be skipped silently in the K9 section, and a K9 section SHALL still be skipped when the repository has no `contracts/k9`. The existing scenarios of `check-shared-drift-k9.test.ts` SHALL pass unchanged.

#### Scenario: POS without contracts/k9 (the E3 layout)
- **WHEN** `CC_SUIT_POS` has `vendor/k9/` but no `contracts/k9` and the script runs with the default list
- **THEN** stderr SHALL have no K9 line for POS, stdout SHALL have no `K9 files identical to ../CC_SUIT_POS`, and the exit status SHALL depend only on the shared-set comparison

#### Scenario: Existing K9 tests
- **WHEN** `tests/shared/check-shared-drift-k9.test.ts` runs
- **THEN** every case of the file as of `main` SHALL pass without edits to those cases
