# tenantadmin-web-release-package Specification

## Purpose
TBD - created by archiving change tenantadmin-release-pipeline. Update Purpose after archive.
## Requirements
### Requirement: A release of the web console is complete only with its own objects
The publication of the unit `web` SHALL upload `web/<version>/template.yml` (the file `frontend/cloudformation/template.qa.yml`, unchanged) and the built console under `web/<version>/site/` with `index.html` last, and SHALL write `web/latest.json` as `{ "version": "<version>" }` last, only when those objects are in the bucket. It SHALL NOT write a pointer shared with another unit.

#### Scenario: Complete release
- **WHEN** the template and every file of the built console are uploaded
- **THEN** `web/latest.json` names the version

#### Scenario: Upload fails
- **WHEN** an upload fails before `index.html`
- **THEN** `web/latest.json` is not written and the previous release stays the newest

#### Scenario: Independent of the API unit
- **WHEN** the API build is red or has not run
- **THEN** the web pointer still moves with its own version

### Requirement: The published console carries no environment of its own
The release SHALL be built with `build:release`, SHALL NOT upload `config.json` (the run writes one per customer) and SHALL be refused when `index.html` carries its own `Content-Security-Policy` meta tag. The template SHALL be published byte for byte as it is in the repository.

#### Scenario: Config file present in the build
- **WHEN** the built folder holds `config.json`
- **THEN** it is not among the uploaded objects

#### Scenario: Page with its own policy
- **WHEN** `index.html` holds `http-equiv="content-security-policy"`
- **THEN** the publication fails and nothing is uploaded

#### Scenario: Template unchanged
- **WHEN** the release is built
- **THEN** `web/<version>/template.yml` equals `frontend/cloudformation/template.qa.yml`

### Requirement: The web release uses the same version rule as the API
The version of a web release SHALL be `<UTC yyyymmddThhmmss>-<sha7>` of the commit the build resolved, and a version that is not a valid object-key segment SHALL be rejected.

#### Scenario: Valid version
- **WHEN** the web build runs at a commit
- **THEN** its objects are under `web/<timestamp>-<sha7>/`

#### Scenario: Unsafe version
- **WHEN** a version contains a slash, a leading dot or `..`
- **THEN** nothing is published

