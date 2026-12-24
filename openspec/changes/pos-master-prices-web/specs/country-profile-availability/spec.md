## ADDED Requirements

### Requirement: A country profile can be loaded into the master of a customer in AWS
The master SHALL ship the country profiles it supports inside its release package, outside the test fixtures, and the loader function of a customer SHALL be able to read one of them by name. A profile loaded this way SHALL go through the same validation, checksum and append-only log as `npm run profile:load`, and a dry run SHALL report what would be loaded without writing.

#### Scenario: The package carries the Chile profile
- **WHEN** the package of the master is built
- **THEN** it holds the profile `CL` version 1 at a fixed path that the loader function can read

#### Scenario: Dry run
- **WHEN** the loader is invoked with that file and `dryRun` true
- **THEN** it answers with the profile code, version, checksum and counts, and no row is written

#### Scenario: Load
- **WHEN** the loader is invoked with that file and `dryRun` false
- **THEN** the profile, its tax categories and its rates are stored, a row of the load log records the checksum, and a second load of the same file is reported as already loaded and changes nothing

#### Scenario: A price list can then be created
- **WHEN** the profile of Chile is in force and the user creates a price list for `CL` without currency and tax mode
- **THEN** the list takes `CLP` and the tax mode of the profile

### Requirement: The profile that ships is a reviewed file of the repository
The profile of each country SHALL live in a versioned file of the repository, with its source note, and a test SHALL validate every shipped file with the same schema the loader uses, so a profile that the loader would reject cannot be released.

#### Scenario: Every shipped profile is valid
- **WHEN** the unit suite runs
- **THEN** every file under the profiles folder passes the loader validation and carries a source note
