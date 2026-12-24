# cc-suite-backend-standard-v2 Specification

## Purpose
TBD - created by archiving change cc-suite-services-consolidation. Update Purpose after archive.
## Requirements
### Requirement: Backend standard v2 document reflects the actual consolidated repo
`docs/backend-standards_v2.md` SHALL describe the technology stack, project structure, handler pattern, layer usage, naming conventions, and multi-tenancy rule of the new consolidated repository, based on what is actually present in the 9 source repos (Serverless Framework, TypeScript, Sequelize, MySQL, webpack, Liquibase) rather than the SAM/PostgreSQL description in `docs/development_guide.md`.

#### Scenario: Document describes the confirmed real stack
- **WHEN** `docs/backend-standards_v2.md` is created
- **THEN** it states Serverless Framework, MySQL, Sequelize, webpack, and Liquibase as the backend stack, matching what is present on disk in the source repos' `serverless.yml`, `Database/liquibase-*`, and `layers/database` folders

#### Scenario: Document lists every API folder and its collision-resolved name
- **WHEN** `docs/backend-standards_v2.md` is created
- **THEN** it includes a project structure table listing each copied API folder's final (possibly suffixed) name and which source repo it came from

### Requirement: Document flags unresolved conflicts and excluded repos
`docs/backend-standards_v2.md` SHALL include a section listing the repos excluded from consolidation (`cc-infraestructura`, `cc-wss`, `cc-integraciones`, `cc-auth-service`) with the reason for each exclusion, and SHALL reference `reports/model-conflicts.md`, `reports/schema-conflicts.md`, and `reports/utils-conflicts.md` as required reading before extending any flagged model.

#### Scenario: Excluded repos are documented with reasons
- **WHEN** `docs/backend-standards_v2.md` is created
- **THEN** each of the 4 excluded repos is listed by name with a one-line reason matching the exclusion rationale in `design.md`

#### Scenario: Conflict reports are referenced, not duplicated
- **WHEN** `docs/backend-standards_v2.md` is created
- **THEN** it links to `reports/model-conflicts.md`, `reports/schema-conflicts.md`, and `reports/utils-conflicts.md` rather than re-listing their contents inline

