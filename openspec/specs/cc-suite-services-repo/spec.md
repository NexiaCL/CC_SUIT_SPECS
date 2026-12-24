# cc-suite-services-repo Specification

## Purpose
TBD - created by archiving change cc-suite-services-consolidation. Update Purpose after archive.
## Requirements
### Requirement: Single consolidated repository structure
The new repository SHALL contain one `layers/database` Lambda layer, one `layers/utils` Lambda layer, one `Database/script.sql`, one folder per source API group copied from the 9 in-scope source repos (`cc-opeaciones-services`, `cc-inventario-service`, `cc-service-import-sales`, `cc_maestra`, `cc-oc-services`, `cc-recepcion-mercancia-service`, `cc-tm-services`, `cc-mermas-services`, `cc-pos-sync`), and a `reports/` folder holding conflict reports.

#### Scenario: Repository created with expected top-level layout
- **WHEN** the consolidation is executed
- **THEN** the new repository root contains `layers/database`, `layers/utils`, `Database/script.sql`, `reports/`, `MIGRATION_NAMING.md`, and one directory per copied API folder

#### Scenario: Source repositories remain untouched
- **WHEN** the consolidation is executed
- **THEN** none of the 9 source repositories under `06-ComercialCastro/*/repos/` have any file added, modified, or deleted

### Requirement: Deterministic collision-safe folder naming
Every API folder copied from a source repo whose base name collides with an API folder from a different source repo SHALL be renamed to `<original-name>--<source-repo-short-name>` at copy time, and every such rename SHALL be recorded in `MIGRATION_NAMING.md`.

#### Scenario: Colliding folder names are suffixed, not overwritten
- **WHEN** two or more source repos each contain an API folder with the same base name (e.g. `services-api`)
- **THEN** each copy is written to its own `<original-name>--<source-repo-short-name>` directory in the new repo and no copy overwrites another

#### Scenario: Non-colliding folder names are preserved as-is
- **WHEN** a source repo's API folder base name does not collide with any other source repo's API folder name
- **THEN** the folder is copied using its original name, unsuffixed

### Requirement: Model layer merge with conflict flagging
Sequelize model files from all 9 source repos' `layers/database/.../models/*.model.ts` SHALL be merged into the new repo's single `layers/database` layer, grouped by the model's `tableName`, and any two source models sharing a `tableName` with differing column definitions SHALL be recorded in `reports/model-conflicts.md` rather than silently merged.

#### Scenario: Identical models across repos collapse to one
- **WHEN** two or more source repos define a model with the same `tableName` and identical column definitions
- **THEN** the merged layer contains exactly one copy of that model file

#### Scenario: Divergent models are flagged, not auto-resolved
- **WHEN** two source repos define a model with the same `tableName` but different columns or types
- **THEN** `reports/model-conflicts.md` lists the table name, the source repos involved, and the specific column differences, and no handler code in the new repo is generated against the unresolved model

### Requirement: Database script merge without changeset rewriting
`Database/script.sql` in the new repository SHALL contain every Liquibase changeset from all 9 source repos' `Database/script.sql`, each changeset's original content preserved verbatim, changeset IDs made globally unique via a source-repo prefix, and any duplicate `CREATE TABLE` for the same table name across source repos recorded in `reports/schema-conflicts.md`.

#### Scenario: All source changesets are present in the merged script
- **WHEN** the merge is executed
- **THEN** every `--changeset` block from each of the 9 source `script.sql` files appears in the merged `Database/script.sql` with unmodified SQL content

#### Scenario: Changeset IDs are globally unique after merge
- **WHEN** two source repos used the same Liquibase changeset `author:id` pair
- **THEN** the merged script assigns each a source-repo-prefixed id so no two changesets in the merged file share the same `author:id`

#### Scenario: Duplicate table creation across repos is flagged
- **WHEN** two source repos each contain a changeset that creates a table with the same name
- **THEN** `reports/schema-conflicts.md` records both source repos and changeset locations for manual resolution before the merged script is ever run against a database

