# fleet-ingestion Specification

## Purpose
TBD - created by archiving change pos-tenant-admin-fleet-dashboard. Update Purpose after archive.
## Requirements
### Requirement: A revoked credential never verifies again
The unit SHALL accept a heartbeat only when the generation of the credential equals the current credential generation of the terminal and the credential carries a key binding.

#### Scenario: Old generation after a new enrolment
- **WHEN** terminal `T-03` enrolled (generation 1), was reissued and enrolled again (generation 2), and a heartbeat arrives with the generation 1 credential
- **THEN** the response SHALL be 401 and no state SHALL change

#### Scenario: Credential without key binding
- **WHEN** a credential has no `cnf` claim
- **THEN** the response SHALL be 401

