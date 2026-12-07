# Capability: master-country-profile-loader

Decision OQ-C10 (round 4): country profile and tax data are loaded from a file. The Chile and Mexico
files are test fixtures only. Their tax, currency and rounding values are UNCONFIRMED [U], except the
Mexico general rate of 0.160000, supported by S-MEX-05.

## ADDED Requirements

### Requirement: Versioned file format with schema validation
The master SHALL define the country profile file format `format_version` 1 as a JSON Schema in
`contracts/country-profile/`, covering the profile attributes of Document 4 B3.1, tax categories and
dated tax rates, with decimals as strings and a `source_note` on the profile, every category and every
rate. The loader SHALL validate every file against it before any write.

#### Scenario: Valid fixtures
- **WHEN** `test/fixtures/country-profiles/CL-v1.json` and `MX-v1.json` are validated
- **THEN** both SHALL pass, `CL` SHALL hold `STANDARD` (taxable, `"0.190000"`) and `EXEMPT`, and `MX` SHALL hold `STANDARD` (taxable, `"0.160000"`)

#### Scenario: Source tags in fixtures
- **WHEN** the `source_note` values of the fixtures are read
- **THEN** every Chile value and every Mexico value other than the general rate SHALL contain `UNCONFIRMED`, and the Mexico `STANDARD` rate SHALL contain `S-MEX-05`

#### Scenario: Rate as a number
- **WHEN** a file has `"rate": 0.19` as a JSON number
- **THEN** the load SHALL be rejected with a finding naming the path of the rate

#### Scenario: Unknown format version
- **WHEN** `format_version` is 2
- **THEN** the load SHALL be rejected with `UNSUPPORTED_FORMAT_VERSION`

#### Scenario: Missing source note
- **WHEN** a rate has no `source_note`
- **THEN** the load SHALL be rejected

### Requirement: Loaded by a command, never hard-coded
The master SHALL load profile data only through `npm run profile:load -- --file <path>` (and the same
function as a job entry point), SHALL connect as a dedicated role with `INSERT` and `SELECT` only on the
profile tables and the load log, and SHALL contain no changelog or code that inserts profile, category or
rate rows.

#### Scenario: Empty after migration
- **WHEN** the Liquibase changelogs run on an empty database
- **THEN** `country_profile`, `tax_category`, `tax_rate` and `country_profile_load` SHALL contain no rows

#### Scenario: Load a fixture
- **WHEN** `profile:load --file test/fixtures/country-profiles/CL-v1.json` runs
- **THEN** it SHALL exit 0 with outcome `LOADED`, and `country_profile` SHALL hold `CL` version 1, `tax_category` 2 rows and `tax_rate` 1 row (`EXEMPT` has no rate row)

#### Scenario: Loader role is narrow
- **WHEN** the loader role runs `UPDATE tax_rate` or `DELETE FROM country_profile`
- **THEN** the database SHALL refuse each, and tenant roles SHALL still have `SELECT` only

#### Scenario: No hard-coded data in the repository
- **WHEN** a repository test scans `db/changelog/` and `src/` for the strings `0.190000` and `0.160000`
- **THEN** it SHALL find none outside `test/fixtures/`

### Requirement: Idempotent load keyed by profile code and version
The loader SHALL identify a profile by `(profile_code, profile_version)` and a file by the SHA-256 of its
canonical form. The same key with the same checksum SHALL change nothing. The same key with a different
checksum SHALL be rejected. A new version SHALL be greater than the highest loaded version of the country
and have a later `valid_from`.

#### Scenario: Second run changes nothing
- **WHEN** `CL-v1.json` is loaded twice
- **THEN** the second run SHALL exit 0 with outcome `UNCHANGED`, row counts and contents SHALL be identical, and no profile row SHALL be written

#### Scenario: Formatting does not matter
- **WHEN** the same content is loaded with different whitespace and key order
- **THEN** the checksum SHALL be equal and the outcome SHALL be `UNCHANGED`

#### Scenario: Conflicting content for a loaded version
- **WHEN** `CL` version 1 is loaded and a file with `CL` version 1 and a different rate is loaded
- **THEN** it SHALL be rejected with `PROFILE_VERSION_CONFLICT` and the loaded values SHALL be unchanged

#### Scenario: New version
- **WHEN** `CL` version 2 with a later `valid_from` is loaded after version 1
- **THEN** it SHALL be `LOADED` and version 1 rows SHALL be unchanged

#### Scenario: Version out of order
- **WHEN** `CL` version 2 is loaded and then a new `CL` version 1 file with different content is loaded
- **THEN** it SHALL be rejected with `VERSION_OUT_OF_ORDER`

### Requirement: Rejection of invalid or conflicting content, atomic load
The loader SHALL validate the whole file first and report all findings, SHALL write profile, categories
and rates in one transaction, and SHALL leave no partial data when any step fails.

#### Scenario: Several findings reported together
- **WHEN** a file has `currency_minor_digits` 5, a duplicate category code and a rate for an unknown category
- **THEN** the report SHALL list all three findings and nothing SHALL be written

#### Scenario: Overlapping rate periods
- **WHEN** two rates of one category overlap in time
- **THEN** the load SHALL be rejected

#### Scenario: Period order
- **WHEN** a rate has `valid_to` equal to or before `valid_from`
- **THEN** the load SHALL be rejected

#### Scenario: Rollback on error
- **WHEN** the insert of the second rate fails inside the transaction (forced in a test)
- **THEN** no `country_profile`, `tax_category` or `tax_rate` row of that file SHALL exist and the exit code SHALL be non-zero

#### Scenario: Unreadable file
- **WHEN** the path does not exist, the file is not JSON, or it is larger than 1 MiB
- **THEN** the load SHALL be rejected with a clear finding and no database change

### Requirement: Dry-run
With `--dry-run` the loader SHALL run every check and report the outcome it would produce, and SHALL
write nothing, including the load log.

#### Scenario: Dry-run of a new file
- **WHEN** `profile:load --file CL-v1.json --dry-run` runs on an empty database
- **THEN** it SHALL report `WOULD_LOAD`, exit 0, and all tables including `country_profile_load` SHALL stay empty

#### Scenario: Dry-run of a conflicting file
- **WHEN** the file conflicts with a loaded version
- **THEN** the report SHALL show `PROFILE_VERSION_CONFLICT` and exit non-zero, and nothing SHALL be written

### Requirement: Audit entry for every real run
The loader SHALL write one append-only `country_profile_load` row for each non-dry-run execution with
profile code, version, checksum, file name, outcome (`LOADED`, `UNCHANGED`, `REJECTED`), reason codes,
the operator (`LOADED_BY` or the OS user) and the time. A rejected load SHALL still leave its entry.

#### Scenario: Loaded entry
- **WHEN** `CL-v1.json` is loaded by operator `ana`
- **THEN** one row SHALL exist with outcome `LOADED`, version 1, the checksum and `loaded_by` `ana`, written in the same transaction as the data

#### Scenario: Rejected entry survives rollback
- **WHEN** a conflicting file is rejected
- **THEN** a row with outcome `REJECTED` and reason `PROFILE_VERSION_CONFLICT` SHALL exist although no profile data changed

#### Scenario: Append-only log
- **WHEN** the loader role or the application role tries to update or delete a `country_profile_load` row
- **THEN** the database SHALL refuse it

#### Scenario: No secrets in report or log
- **WHEN** the loader prints its report or writes the log row
- **THEN** neither SHALL contain a connection string or password
