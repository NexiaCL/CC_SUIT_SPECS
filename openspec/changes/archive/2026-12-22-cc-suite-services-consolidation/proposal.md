## Why

Backend Lambda services for CC Suite are currently spread across 9 independent repositories (`cc-opeaciones-services`, `cc-inventario-service`, `cc-service-import-sales`, `cc_maestra`, `cc-oc-services`, `cc-recepcion-mercancia-service`, `cc-tm-services`, `cc-mermas-services`, `cc-pos-sync`), each with its own copy of the `layers/database` and `layers/utils` Lambda layers and its own `Database/script.sql`. This duplication means the same Sequelize model (e.g. `dcom_empresas`, `dcom_usuarios`) has drifted into slightly different shapes across repos, schema changes have to be applied N times, and there is no single source of truth for either the data model or the shared utils (JSON response helpers, auth helpers, business-day/PII helpers). Consolidating into one repository with one `layers` tree and one merged `database.sql` removes this drift and matches the target architecture already documented as the standard for CC Suite backend services.

## What Changes

- Create a new repository `03-CC_SUITE_SERVICES` (folder-numbering conflict with existing `03-microFront` — placeholder prefix used, see Impact) containing one folder per existing API group, copied from the 9 source repos.
- Merge all `layers/database/.../model/models/*.model.ts` files from the 9 source repos into a single `layers/database` Lambda layer. Where the same table/model already exists in more than one source repo, keep one canonical copy and flag divergences for manual review (do not silently pick a winner on conflicting column definitions).
- Merge all `layers/utils` sources (JsonUtils, HttpStatusCode, auth/JWT helpers, and any repo-specific utils such as business-day or PII helpers found only in some repos) into a single `layers/utils` Lambda layer.
- Merge all `Database/script.sql` Liquibase changesets from the 9 source repos into one `Database/script.sql`, preserving existing changeset IDs/authors and ordering them so no changeset is rewritten (append-only per repo, then interleave by author/date where determinable).
- Copy each source repo's `*-api` / `*-service` handler folders into the new repo as siblings (`serverless.yml`, `webpack.config.js`, `tsconfig.json`, `src/` unchanged). **BREAKING (naming):** folder names that collide across source repos (`services-api` used by 4 repos, `authorizer-api` used by 3 repos, `notificaciones-api` used by 2 repos, `integracion-api` used by 3 repos, `makepdf-api` used by 2 repos) are copied with a source-derived suffix (e.g. `services-api--maestra`, `services-api--oc`) so no folder is silently overwritten; you rename these manually afterward.
- Author `docs/backend-standards_v2.md` describing the new repo's structure, conventions, and layer/handler patterns, modeled on the reference standard provided, adapted to what is actually present in the 9 source repos (Serverless Framework + MySQL/Sequelize/Liquibase — confirmed on disk, not the SAM/PostgreSQL description currently in `docs/development_guide.md`, which appears stale).
- Out of scope for this change (excluded from the merge, flagged for a manual follow-up decision): `cc-infraestructura` (CloudFormation only, no API code), `cc-wss` (has `centro-notificacion-cc-api` but no `Database`/`layers` folders), `cc-integraciones` (docker-based integration adapters, not the `*-api` serverless pattern), and `cc-auth-service` (has `auth-api` but no `Database`/`layers` folders — flagged specially since it is the JWT-issuing service and its absence from the shared layer means other services keep validating tokens against a copy of `layers/utils` that doesn't originate from it).

## Capabilities

### New Capabilities
- `cc-suite-services-repo`: the new consolidated repository's structure — one `layers/database`, one `layers/utils`, one `Database/script.sql`, and per-module API folders copied from the source repos, with a documented collision-resolution naming rule.
- `cc-suite-backend-standard-v2`: `docs/backend-standards_v2.md`, the standard that documents the consolidated repo's handler pattern, layer usage, naming conventions, and multi-tenancy rule for all API folders going forward.

### Modified Capabilities
(none — this project's `openspec/specs/` has no existing capability specs for backend services; nothing is being changed in place, only newly consolidated)

## Impact

- **New repository**: `03-CC_SUITE_SERVICES` is created as a sibling of the other `06-ComercialCastro/*` module folders. The `03-` prefix is already used by `03-microFront`; this proposal uses `03-CC_SUITE_SERVICES` as the literal name you requested, created under the next free numeric prefix (`16-CC_SUITE_SERVICES`) pending your manual rename/renumber — see `design.md` for the exact resolution.
- **Source repos untouched**: this is a copy-and-merge operation; the 9 source repos are read-only inputs, nothing is deleted or moved out of them.
- **Database**: the merged `Database/script.sql` is a superset of all 9 source scripts' changesets; it does not run against any live database as part of this change — that is a separate, manual migration step against each environment.
- **Documentation**: new `docs/backend-standards_v2.md` in this specs repo (`CC_SUIT_SPECS`), cross-referenced from `CLAUDE_base.md`/`docs/development_guide.md` once validated.
- **No CI/CD changes**: `codebuild/` pipelines are copied as-is per API folder; wiring them to build the new repo is out of scope for this change.
