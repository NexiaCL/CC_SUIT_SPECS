# country-profile-selection Specification

## Purpose
TBD - created by archiving change pos-admin-tenant-lifecycle. Update Purpose after archive.
## Requirements
### Requirement: Catalogue of country profile versions
The unit SHALL hold a catalogue of country profile versions with `country_code`, `version`, `status`
(`draft`, `published`, `retired`) and an optional `content_hash`, seeded with Chile version 1 as
published through a `reference-data` changeset. It SHALL hold no profile content (currency, rounding,
tax categories): the administrator pins a profile code and version, and the content comes from the
loaded country profile file of the master (how consumers obtain it is open, OQ-A3).

#### Scenario: Seed present
- **WHEN** `GET /platform/country-profiles` is called after migration with reference data
- **THEN** the response SHALL list exactly `CL` version 1 with status `published`

#### Scenario: No Mexico row
- **WHEN** a tenant is created with country `MX`
- **THEN** the response SHALL be 422 `UNKNOWN_COUNTRY_PROFILE`

#### Scenario: Draft profile cannot be selected
- **WHEN** a `draft` profile `XX` version 1 exists in the test seed and a tenant is created with country `XX`
- **THEN** the response SHALL be 422 `PROFILE_NOT_PUBLISHED`

### Requirement: Published version is pinned at activation
The unit SHALL write the highest published version of the tenant's country onto the tenant at
activation and SHALL NOT change it afterwards in 1.0.

#### Scenario: Pin at activation
- **WHEN** profile `CL` has published versions 1 and 2 at the moment of approval
- **THEN** the tenant SHALL have `country_profile_version` 2 and the `tenant-activated` event SHALL carry 2

#### Scenario: Profile retired before activation
- **WHEN** no published version of the tenant's country exists at approval time
- **THEN** the approval SHALL fail with 409 `PROFILE_NOT_PUBLISHED`, the tenant SHALL stay `pending` and the request SHALL stay `open`

#### Scenario: Later versions do not move the tenant
- **WHEN** version 3 of `CL` is published after activation
- **THEN** the tenant SHALL still show `country_profile_version` 2

### Requirement: Country cannot change after creation
The unit SHALL NOT offer an operation that changes `country_code` of an existing tenant in 1.0.

#### Scenario: No endpoint
- **WHEN** a `PUT` or `PATCH` on a tenant is attempted with a different country
- **THEN** the response SHALL be 404 or 405 and the tenant SHALL be unchanged

