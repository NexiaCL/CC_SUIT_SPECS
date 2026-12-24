## Context

Nine independent Git repositories currently hold CC Suite backend Lambda code:

| Repo | Path | API folders | `.model.ts` count |
|---|---|---|---|
| `cc-opeaciones-services` | `01-CC_Operaciones/repos/` | `authorizer-api`, `servicios-api`, `notificaciones-api` | 22 |
| `cc-inventario-service` | `02-CC_Inventario/Repos/` | `authorizer-api`, `inventario-api` | 11 |
| `cc-service-import-sales` | `04-CC_Ventas/repos/` | `integracion-api`, `services-api`, `notificaciones-api` | 17 |
| `cc_maestra` | `05-CC_Maestra/repos/` | `integracion-api`, `services-api` | 18 |
| `cc-oc-services` | `07-CC-OC/repos/` | `services-api`, `makepdf-api` | 4 |
| `cc-recepcion-mercancia-service` | `08-Recepcion/Repos/` | `authorizer-api`, `mantenedor-api`, `recepcion-api` | 0 (JS, not TS models) |
| `cc-tm-services` | `09-TransferenciaMercaderia/repos/` | `services-api`, `makepdf-api` | 5 |
| `cc-mermas-services` | `10-Mermas/repos/` | `mermas-service` | 0 (JS, not TS models) |
| `cc-pos-sync` | `12-CC-POS-SYNC/repos/` | `integracion-api` | 18 |

Each repo has its own `layers/database/nodejs/node_modules/database/src/model/models/*.model.ts`, its own `layers/utils`, and its own `Database/script.sql` (Liquibase format, MySQL). Confirmed on disk (not from `docs/development_guide.md`, which describes SAM + PostgreSQL — that document appears to describe an aspirational/different target and is inconsistent with what every source repo actually runs: Serverless Framework, webpack, MySQL via `mysql-connector-java` + Liquibase). This design follows what exists on disk.

Four repos were evaluated and excluded from this consolidation (see Non-Goals): `cc-infraestructura`, `cc-wss`, `cc-integraciones`, `cc-auth-service`.

## Goals / Non-Goals

**Goals:**
- Produce one repository (`03-CC_SUITE_SERVICES` / interim `16-CC_SUITE_SERVICES`, see Decisions) holding a copy of every `*-api`/`*-service` folder from the 9 source repos.
- Produce one `layers/database` with every distinct model merged in, and one `layers/utils` with every distinct utility merged in.
- Produce one `Database/script.sql` that is the union of all 9 source changesets, changeset IDs preserved, nothing rewritten.
- Resolve folder-name collisions deterministically with a suffix rule so the copy step is safe to re-run and nothing is silently overwritten.
- Produce `docs/backend-standards_v2.md` describing the new repo's real structure and conventions.

**Non-Goals:**
- Not migrating `cc-infraestructura` (pure CloudFormation, no Lambda API code — nothing to consolidate).
- Not migrating `cc-wss` (has `centro-notificacion-cc-api` + `websocket/api`, but no `Database`/`layers` — a different physical layer, likely intentionally decoupled; migrating it would require inventing a layer/database story that doesn't exist today).
- Not migrating `cc-integraciones` (`bci-integration`, `datamart-integration`, `wms-integracion` are Docker-based adapters, not the Serverless Framework `*-api` pattern — different runtime, different deployment model).
- Not migrating `cc-auth-service` by default (has `auth-api` but no `Database`/`layers` folders — see Open Questions; this is flagged, not silently dropped).
- Not deploying anything. Not running the merged `script.sql` against any database. Not modifying the 9 source repos.
- Not resolving detected model/column conflicts automatically — conflicting definitions are flagged in a report for manual resolution, per the Column Verification Protocol precedent in this project's `CLAUDE.md`.
- Not fixing the stale SAM/PostgreSQL description in `docs/development_guide.md` — out of scope for this change; noted as a follow-up.

## Decisions

**D1 — New repo location and numbering.** The requested name `03-CC_SUITE_SERVICES` collides with the existing `03-microFront` prefix. Decision: create the repo directory as `16-CC_SUITE_SERVICES` (next free numeric prefix under `06-ComercialCastro/`, following the existing `00`…`15` sequence) with `README.md` noting the intended final name/number is pending your manual decision. Alternative considered: silently renumber `03-microFront` — rejected, too invasive and touches an unrelated, actively-used repo. Alternative considered: use `03b-CC_SUITE_SERVICES` — rejected, breaks the clean two-digit convention used everywhere else.

**D2 — Folder collision suffix rule.** When two source repos contribute an API folder with the same name (`services-api` ×4, `authorizer-api` ×3, `notificaciones-api` ×2, `integracion-api` ×3, `makepdf-api` ×2), the copy is named `<original-name>--<source-repo-short-name>`, e.g. `services-api--oc`, `services-api--maestra`, `services-api--tm`, `services-api--ventas`; `authorizer-api--operaciones`, `authorizer-api--inventario`, `authorizer-api--recepcion`. Short names come from the module directory (`CC_Ventas` → `ventas`, `CC-OC` → `oc`, etc.), documented in a `MIGRATION_NAMING.md` table at the new repo's root so the manual rename pass has a single reference. Alternative considered: numeric suffixes (`services-api-1`, `services-api-2`) — rejected, not identifiable without cross-referencing a separate log.

**D3 — Model merge strategy.** For `layers/database/.../models/*.model.ts`, group by `tableName` (the Sequelize `init()` second argument), not by file name — file names already vary slightly across repos for the same table. Where all copies of a table are byte-identical, keep one. Where they differ, keep the copy with the most columns (superset) as the working candidate and write every divergence (missing/extra/differently-typed columns) to `reports/model-conflicts.md` for manual review before any handler in the new repo relies on it — mirrors this project's existing Column Verification Protocol precedent. Never auto-merge conflicting column types.

**D4 — Database script merge.** Concatenate all 9 `Database/script.sql` files under one `Database/script.sql`, each source's changesets kept in their original relative order and grouped under a `--comment Imported from <repo>` marker, with changeset `id`s prefixed by source repo (e.g. `<author>:oc-1`, `<author>:maestra-1`) to guarantee global uniqueness in the Liquibase changelog. No changeset content is rewritten. Table-name collisions across repos (the same `dcom_<table>` created in two source scripts) are flagged in `reports/schema-conflicts.md` rather than deduplicated automatically — Liquibase will fail loudly on a real duplicate `CREATE TABLE`, which is the desired signal for manual review, not a silent skip.

**D5 — Utils layer merge.** Merge `layers/utils` by file name under `layers/utils/nodejs/node_modules/utils/src/`. Where the same filename (e.g. `JsonUtils.ts`, `HttpStatusCode.ts`, an `auth.ts`) exists in more than one source repo, diff the contents; identical files collapse to one, divergent files are kept side-by-side as `<name>--<source-repo>.ts` and flagged in `reports/utils-conflicts.md`, same treatment as models.

## Risks / Trade-offs

- [Risk] Copying 9 repos' `node_modules` bloats the new repo and can hide stale/vulnerable transitive deps. → Mitigation: copy only `src/`, `serverless.yml`, `webpack.config.js`, `tsconfig.json`, `package.json` per API folder and per layer; exclude `node_modules` from the copy, reinstall fresh in the new repo (task list should call this out explicitly).
- [Risk] Suffix-renamed folders (`services-api--oc`, etc.) are not final names — someone has to do the manual rename pass the user explicitly asked for, and until then the repo looks unfinished. → Mitigation: `MIGRATION_NAMING.md` makes the pending renames explicit and trackable; this is accepted, not something this change resolves.
- [Risk] `cc-auth-service` exclusion (D-non-goal) means the consolidated repo doesn't include the JWT-issuing service, so `docs/backend-standards_v2.md`'s auth section documents a pattern (`decodeToken`/`AUTH_ERRORS`) whose origin isn't physically inside the new repo. → Mitigation: called out explicitly in Open Questions; recommend including `cc-auth-service` even without `Database`/`layers`, copied as-is into its own folder, pending your confirmation.
- [Risk] Liquibase changeset ID prefixing (D4) changes IDs versus the originals, which could matter if any environment already has a Liquibase `DATABASECHANGELOG` table tracking the old IDs. → Mitigation: this merged script is for the new repo only; it is never run against a database that already tracked the old IDs — call this out in tasks.md as a hard constraint, not an incidental note.
- [Trade-off] Flagging every model/utils/schema conflict for manual review (D3–D5) instead of auto-resolving means the new repo is not immediately deployable — it needs a manual conflict-resolution pass. Accepted: this project's `CLAUDE.md` explicitly bans silent inference on column-level ambiguity (Column Verification Protocol), so the same conservatism applies here.

## Migration Plan

1. Create `16-CC_SUITE_SERVICES/` directory structure (`layers/database`, `layers/utils`, `Database/`, one folder per API, `reports/`).
2. Copy `Database/script.sql` from each of the 9 repos into `Database/script.sql` per D4; write `reports/schema-conflicts.md`.
3. Copy and merge `layers/database` models per D3; write `reports/model-conflicts.md`.
4. Copy and merge `layers/utils` per D5; write `reports/utils-conflicts.md`.
5. Copy each `*-api`/`*-service` folder (excluding `node_modules`) per D2's naming rule; write `MIGRATION_NAMING.md`.
6. Write `docs/backend-standards_v2.md`.
7. Manual step (outside this change): `npm install` fresh in each copied API folder and in `layers/`, resolve flagged conflicts, run `serverless offline` per API to smoke-test, then decide the final repo name/number and rename `cc-auth-service` inclusion.

Rollback: the new repo is additive and copy-only; rollback is `rm -rf 16-CC_SUITE_SERVICES` with no impact on the 9 source repos.

## Open Questions

- Should `cc-auth-service` be included despite missing `Database`/`layers` (copied as-is into its own folder, no merge), given it's the JWT source of truth referenced by every other service's `auth.ts`? Recommendation: yes, include as-is — resolve before `tasks.md` execution.
- Final name/number for the new repo (`03-CC_SUITE_SERVICES` requires resolving the `03-microFront` collision, or accepting the interim `16-CC_SUITE_SERVICES`) — you said you'll do this rename manually; confirming the interim name is acceptable to proceed.
- Should `cc-wss` and `cc-integraciones` get a second, later consolidation pass once their own layer/database story is defined, or do they stay permanently separate by design? Not blocking this change either way.
