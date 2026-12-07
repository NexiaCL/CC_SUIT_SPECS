# Capability: phase1-green-gate

The measured baseline Phase 2 starts from. Rationale and the command table are in `design.md` D1 and D5.

## ADDED Requirements

### Requirement: The three Phase 1 repositories verify green side by side
Before E1 starts, `npm run verify` at the root and `npm --prefix web run verify` SHALL exit 0 in `../CC_SUIT_ADMIN`, `../CC_SUIT_TENANT_ADMIN` and `../CC_SUIT_MAESTRA` on `main`, run with the three repositories in sibling folders so that every sibling check has a real sibling. The run SHALL be recorded in a report of this change with the command, exit code and summary line of each step.

#### Scenario: Root verify passes with siblings present
- **WHEN** `npm run verify` runs in each repository with the other two beside it
- **THEN** each SHALL exit 0 and the output of `check-shared-drift` SHALL contain `identical to` once per sibling (two lines per repository)

#### Scenario: Web verify passes with siblings present
- **WHEN** `npm --prefix web run verify` runs in each repository with the other two beside it
- **THEN** each SHALL exit 0 (this is the step that failed in the final QA with 42 problems in ADMIN and a manifest mismatch in TENANT_ADMIN)

#### Scenario: Excluded console is reported as excluded
- **WHEN** `node web/scripts/check-core-drift.mjs` runs in `../CC_SUIT_ADMIN`
- **THEN** it SHALL exit 0 and print that the console is excluded from the canonical set and only its own manifest is checked

#### Scenario: Canonical consoles compare with each other
- **WHEN** `node web/scripts/check-core-drift.mjs` runs in `../CC_SUIT_TENANT_ADMIN` and in `../CC_SUIT_MAESTRA`
- **THEN** each SHALL compare its manifest with the other and exit 0

#### Scenario: A drift in a canonical console is caught
- **WHEN** a temporary copy of `../CC_SUIT_MAESTRA/web` has one byte changed in `src/app/core/` and the script runs against it as sibling of `../CC_SUIT_TENANT_ADMIN/web` (a throwaway copy, never the real checkout)
- **THEN** the script SHALL exit 1 and name the file

### Requirement: Packaging and end-to-end suites are part of the baseline
`npx serverless package --stage local` SHALL exit 0 in each repository with no AWS credential available (`HOME` pointing to an empty folder, no `AWS_*` credential variable), and `npm --prefix web run e2e` SHALL pass in each, one repository at a time.

#### Scenario: Package without credentials
- **WHEN** `npx serverless package --stage local` runs with an empty `HOME`
- **THEN** it SHALL exit 0 and print `Framework Core: 3.40.0` and `Service packaged`

#### Scenario: End-to-end counts are not below the final QA
- **WHEN** the e2e suite of each console runs
- **THEN** it SHALL report no failure and at least 18 passed in ADMIN, 23 in TENANT_ADMIN and 21 in MAESTRA (the counts of the final QA; a lower count needs an explanation in the report)

#### Scenario: Test totals are not below the final QA
- **WHEN** the root unit and db suites run
- **THEN** passed tests SHALL be at least 609 and 457 in ADMIN, 1381 and 822 in TENANT_ADMIN, 1445 and 767 in MAESTRA, or the report SHALL explain the difference

### Requirement: The run leaves no trace and edits no source
The gate SHALL leave no container or volume of its compose projects, SHALL remove generated test credentials and Playwright output, and SHALL NOT edit any tracked file of the three repositories. A failing step SHALL be reported with its output and the orchestrator SHALL NOT start E1.

#### Scenario: Clean machine afterwards
- **WHEN** the gate has finished
- **THEN** `docker ps -a` and `docker volume ls` SHALL show no resource whose name starts with `e0-` and `git status --porcelain` SHALL be empty in each repository

#### Scenario: Failure stops the wave lane
- **WHEN** any step of design D1 fails
- **THEN** the report SHALL state the step, the output and "E1 not started", and no file of the three repositories SHALL have been changed to make it pass
