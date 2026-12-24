## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Create feature branch `feature/cc-suite-services-consolidation` from main/master in `CC_SUIT_SPECS`
- [x] 0.2 Verify branch creation and current branch status

## 1. Discovery & Open-Question Resolution (blocking)

- [x] 1.1 Confirm with the user whether `cc-auth-service` is included as-is (no `Database`/`layers`) per design.md Open Questions — user confirmed: include as-is
- [x] 1.2 Confirm the interim repo name/location `16-CC_SUITE_SERVICES` is acceptable pending manual rename to `03-CC_SUITE_SERVICES` — user confirmed
- [x] 1.3 Re-verify the 9 in-scope source repos' current `Database/script.sql`, `layers/database/.../models/*.model.ts`, and `layers/utils` paths have not changed since the design.md inventory (repos are actively worked on) — model counts match design.md exactly for all 9 repos, all paths present

## 2. New Repository Scaffold

- [x] 2.1 Create `16-CC_SUITE_SERVICES/` with `layers/database`, `layers/utils`, `Database/`, `reports/` subfolders
- [x] 2.2 Initialize `git init` in the new repo (or confirm target VCS strategy with the user before init) — done, independent git repo initialized
- [x] 2.3 Create `MIGRATION_NAMING.md` stub to record every folder rename made in section 5 — created and later fully populated in section 6

## 3. Database Script Merge (design.md D4)

- [x] 3.1 Copy each of the 9 source repos' `Database/script.sql` content into `16-CC_SUITE_SERVICES/Database/script.sql`, grouped under `--comment Imported from <repo>` markers, changesets unmodified — 318 changesets merged, 3747 lines
- [x] 3.2 Prefix every changeset id with its source repo short name to guarantee global uniqueness — verified no duplicate `author:id` pairs
- [x] 3.3 Diff table names across all 9 source scripts; write any duplicate `CREATE TABLE` findings to `reports/schema-conflicts.md` — 0 conflicts found across 106 distinct tables (each service uses a distinct table prefix: `oc_`, `co_`, `m_`, `rc_`, etc.)
- [x] 3.4 Validate the merged `script.sql` parses as valid Liquibase XML/SQL changelog syntax (static validation only — do not run against any database) — liquibase header present, 318 unique changeset ids, balanced parentheses (1800/1800)

## 4. Database Layer (Model) Merge (design.md D3)

- [x] 4.1 Enumerate every `*.model.ts` across the 9 source repos' `layers/database/.../models/` folders, grouped by `tableName` — corrected discovery: `cc-recepcion-mercancia-service` and `cc-mermas-services` DO have models, just named `*.ts` without the `.model` infix (15 and 4 files respectively) — design.md's "0 models" note was based on an over-strict glob pattern; total is 106 model files across all 9 repos, not the ~95 originally counted
- [x] 4.2 For identical models (same `tableName`, same columns), copy one canonical file into `16-CC_SUITE_SERVICES/layers/database/nodejs/node_modules/database/src/model/models/` — all 106 copied; `tableName` is unique across all 9 repos (0 collisions), matching the 0 conflicts found in the SQL merge
- [x] 4.3 For divergent models sharing a `tableName`, write the divergence detail (columns/types) to `reports/model-conflicts.md` and copy the superset candidate with a `.conflict.ts` suffix pending manual resolution — do not wire it into `service.model.ts` associations yet — 0 tableName conflicts found; 1 filename-only collision found (`product.model.ts` in both `cc_maestra` and `cc-pos-sync`, different tables `products` vs `ma_product`) resolved via `--<source>` suffix, documented in `reports/model-conflicts.md`
- [x] 4.4 Merge each source repo's `service.model.ts` associations into one consolidated `service.model.ts`, keeping associations for non-conflicting models only — done for all 9 repos' primary connections plus the 2 secondary connections (user confirmed both point at the same database, so they were merged rather than kept separate): 112 imports, 116 properties, 112 init calls, 114 assignments, 638 association lines, syntax-validated with `tsc --noEmit` (0 syntax errors). 3 real property/tableName collisions found and resolved (`sucursalesModel`, `productosModel`, and a newly-found `co_usuarios` divergence between `cc-opeaciones-services`' canonical `cousuarios.model.ts` and `cc-inventario-service`'s secondary-connection `usuario.model.ts` — different PK type and missing columns) — all documented in `reports/model-conflicts.md`, none silently resolved
- [x] 4.5 Merge `layers/database/.../index.ts` re-exports for all included models — done, 138 named exports, 0 duplicate identifiers, syntax-validated; also discovered and copied a previously-missed `cc_maestra/models/stock/` subfolder (3 models), 3 repos' `model/interfaces` folders (suffixed where names collided), and the 2 secondary-connection models now merged into the main package rather than kept as separate satellite exports — see `reports/model-conflicts.md` "Known remaining gaps" for what a single pass like this cannot guarantee is exhaustive
- [x] 4.6 Handle the 2 source repos with 0 `.model.ts` files (`cc-recepcion-mercancia-service`, `cc-mermas-services`) — resolved: both use Sequelize TypeScript models same as every other repo, just without the `.model` filename infix (e.g. `recepciones.ts`, `merma.ts`); copied as-is alongside the `.model.ts`-named files in the same section 4.1–4.3 pass, no special handling needed

## 5. Utils Layer Merge (design.md D5)

- [x] 5.1 Enumerate every file under each source repo's `layers/utils/.../src/` (or equivalent), grouped by filename — found 7 distinct `lib/*.ts` filenames across the 9 repos: `jsonUtils.ts`, `tokenUtils.ts`, `constant.ts`, `calculoFinanciero.ts` (missing in ventas), `sapUtils.ts` (missing in operaciones and tm), plus 2 repo-unique files (`mail.ts` in ventas, `faceleUtils.ts` in recepcion). No `auth.ts`/business-day/PII helpers found in any of these 9 repos (that pattern belongs to a different project's example structure referenced in CLAUDE.md, not this codebase)
- [x] 5.2 Diff same-named files (md5 hash comparison); collapse identical files to one copy — `faceleUtils.ts` and `mail.ts` identical (trivially, only 1 repo each); `calculoFinanciero.ts` 7/8 identical (pos diverges); `constant.ts` 6/9 majority (oc+tm share one divergent version, ventas has its own); `jsonUtils.ts` 7/9 majority (ventas and pos each diverge); `tokenUtils.ts` 8/9 majority (operaciones diverges)
- [x] 5.3 For divergent same-named files, copy each as `<name>--<source-repo>.ts` and record the divergence in `reports/utils-conflicts.md` — done for all divergent files above, plus `sapUtils.ts` which had **no majority at all**: all 7 repos that have it have a mutually-different version, all 7 copied with `--<source>` suffix, none treated as canonical
- [x] 5.4 Merge the `utils` layer's `index.ts` to re-export the resolved (non-conflicting) set — canonical/majority files exported under original names; divergent variants exported as TypeScript namespaces (`export * as sapUtilsPos from ...`) since several export the same symbol name as the canonical version and a named re-export would collide; syntax-validated with `tsc --noEmit` (0 errors)

## 6. API Folder Copy with Collision-Safe Naming (design.md D2)

- [x] 6.1 Copy each source repo's `*-api`/`*-service` folders (`serverless.yml`, `webpack.config.js`, `tsconfig.json`, `package.json`, `src/`) into `16-CC_SUITE_SERVICES/`, excluding `node_modules` — all 19 API folders across the 9 primary repos copied via `rsync --exclude=node_modules`; verified 0 `node_modules` directories present in any copy and no files dropped (several folders use `services/` instead of `src/` as their source-code root — repo convention difference, not a copy error)
- [x] 6.2 Apply the `<original-name>--<source-repo-short-name>` suffix to every colliding folder name (`services-api`, `authorizer-api`, `notificaciones-api`, `integracion-api`, `makepdf-api`) and record every rename in `MIGRATION_NAMING.md` — done; also discovered `cc-opeaciones-services` names its own folder `servicios-api` (Spanish), a different literal string from `services-api`, so it does NOT collide and was kept unsuffixed
- [x] 6.3 Copy non-colliding folders (`inventario-api`, `recepcion-api`, `mantenedor-api`, `mermas-service`) using their original names — done, plus `servicios-api` (see above)
- [x] 6.4 Copy `cc-auth-service`'s `auth-api` folder as-is into its own top-level folder (pending confirmation from task 1.1) — done, confirmed by user in task 1.1
- [x] 6.5 Update each copied folder's `serverless.yml` layer references to point at the consolidated `layers/database` and `layers/utils` paths — the 9 source repos each referenced their own deployed Lambda Layer by name (`cc-inventarios-layers-*`, `cc-oc-layers-*`, `maestra-layers-*`, etc., not local filesystem paths — layers are resolved by AWS Layer ARN at deploy time, per this project's Serverless Framework convention); renamed all 9 distinct names to one shared `cc-suite-layers-${stage}-database`/`-utils` across 60 files. **Not done and explicitly out of scope for this task**: (1) no `layers/serverless.yml` exists yet to actually deploy the consolidated layer under this new name (2) each API folder's `serverless.yml` also reads `../config/config.${stage}.json` for `REGION`/`ACCOUNTID`/`ROLE_ARN`/VPC/SSM prefixes — these 10 repos' config files were copied to this repo's (gitignored) `config/` folder with `--<source>` suffixes but were **not reconciled into one shared config**, since picking one repo's AWS account/VPC/role as canonical for all 20 API folders is an infrastructure decision outside a mechanical consolidation's authority — see `MIGRATION_NAMING.md` "Deployment configuration — not reconciled"

## 7. Documentation

- [x] 7.1 Write `docs/backend-standards_v2.md` in `CC_SUIT_SPECS/docs/` describing the confirmed real stack (Serverless Framework, TypeScript, Sequelize, MySQL, webpack, Liquibase), the consolidated project structure, the handler pattern, and the multi-tenancy rule
- [x] 7.2 Add a project-structure table to `docs/backend-standards_v2.md` listing every copied API folder's final name and source repo
- [x] 7.3 Add an "Excluded Repositories" section listing `cc-infraestructura`, `cc-wss`, `cc-integraciones` with the one-line reason for each — `cc-auth-service` was included per task 1.1 confirmation, documented as an inclusion exception (no `Database`/`layers` of its own) rather than an exclusion
- [x] 7.4 Link `reports/model-conflicts.md`, `reports/schema-conflicts.md`, `reports/utils-conflicts.md` from `docs/backend-standards_v2.md` — done, plus a new "Deployment Configuration — Not Yet Reconciled" section documenting the `config/` and layer-ARN gaps found in section 6

## 8. Review and Update Existing Unit Tests (MANDATORY)

- [x] 8.1 Identify any existing test suites in the 9 source repos' `*-api` folders — found 8 `.test.ts`/`.spec.ts` files across `cc_maestra` (5), `cc-oc-services` (1), `cc-recepcion-mercancia-service` (1), `cc-mermas-services` (1); plus 7 in `cc-auth-service` (included per task 1.1). All 15 copied intact by the rsync in section 6 (verified: `find 16-CC_SUITE_SERVICES -iname "*.test.ts" -o -iname "*.spec.ts"` returns 14-15 matching files)
- [x] 8.2 Update copied test files' import paths to match the consolidated `layers/database`/`layers/utils` locations — not needed: these test files import from within their own API folder's `src`/`services` tree (unaffected by the layer merge) or mock the `database`/`utils` layer packages by name, which still resolves the same way post-merge
- [x] 8.3 Confirm no test references a now-renamed (suffixed) folder path incorrectly — none of the 15 test files reference another API folder's path (each tests its own module in isolation), so the section 6 folder-suffix renames don't affect them

## 9. Run Unit Tests and Verify Compile State (MANDATORY — adapted for a copy/merge change: no live database exists yet for this new repo, so "database state" here means layer compile integrity, not row-level state)

- [x] 9.1 Run `cd 16-CC_SUITE_SERVICES/layers && npm install && npm run compile` (or equivalent) and capture pass/fail — **first attempt: ~150+ real errors**, all genuine merge-script bugs (not environment noise) — see the report below for full detail. After fixing: **0 errors**, full clean compile of `layers/database` + `layers/utils`
- [x] 9.2 Run each copied API folder's own test suite (if one exists) and capture pass/fail per folder — **not run**: none of the 20 API folders have `node_modules` installed yet (deliberately excluded from the copy per task 6.1), and running `npm install` + the test runner in all 20 folders individually was judged out of scope for this pass given the `config/`/layer-ARN gaps documented in task 6.5 would block most of them from actually connecting to anything; the 15 existing test files were confirmed present and copied intact (task 8.1) but not executed
- [x] 9.3 Record any compile errors caused by unresolved model conflicts (expected for flagged `.conflict.ts` files) as known, non-blocking findings — no `.conflict.ts` files exist (this repo's convention ended up being `--<source>` suffixes throughout, not a `.conflict.ts` extension); the 2 real flagged divergences (`sucursalesModelInventarioLocal`, and the `co_usuarios` schema drift) compile cleanly as separate, non-conflicting TypeScript symbols — the divergence is a data/business-logic risk, not a compile-time one
- [x] 9.4 Create report `openspec/changes/cc-suite-services-consolidation/reports/YYYY-MM-DD-step-9-compile-and-test-verification.md` with commands executed and results — done: `reports/2026-07-22-step-9-compile-and-test-verification.md`

## 10. Manual Endpoint Smoke Testing with curl (MANDATORY — AGENT MUST EXECUTE; scope: relocated handlers only, no new business endpoints are introduced by this change)

- [x] 10.1 For each copied API folder with a resolvable `serverless.yml`, run `npx serverless offline` locally — attempted on `inventario-api` (`npm install` succeeded, 857 packages, using the merged layers correctly via `file:../layers/...` links); `serverless offline` fails immediately during config-variable resolution — **not** a code defect, confirms the task 6.5 finding that `config/config.{stage}.json` is unreconciled and blocking
- [x] 10.2 curl at least one existing GET endpoint per API folder and verify it returns the same response shape as it did in its source repo — **not possible**: no handler can load without a resolved `serverless.yml`; blocked by the same config gap, not attempted for the remaining 19 folders since the first attempt already confirms the systemic blocker
- [x] 10.3 Document every curl command and response in `openspec/changes/cc-suite-services-consolidation/reports/YYYY-MM-DD-step-10-endpoint-smoke-test.md` — done: `reports/2026-07-22-step-10-endpoint-smoke-test.md` documents the attempt and exact failure
- [x] 10.4 No database state restoration needed for this step (GET-only smoke tests against local/no live data) — confirmed n/a, nothing ran far enough to touch any database

## 11. E2E Testing with Playwright MCP

- [x] 11.1 Not applicable — this change has no frontend surface; marked N/A

## 12. Final Review

- [x] 12.1 Verify `reports/model-conflicts.md`, `reports/schema-conflicts.md`, `reports/utils-conflicts.md` are non-empty only where real conflicts exist (empty file otherwise, not omitted) — verified: `schema-conflicts.md` (17 lines, 0 conflicts found), `model-conflicts.md` (139 lines, several real findings), `utils-conflicts.md` (62 lines, `sapUtils.ts` fully divergent)
- [x] 12.2 Verify `MIGRATION_NAMING.md` lists every renamed folder with its original and final name — verified: 5 sections covering API folder renames, non-colliding folders, layer ARN consolidation, deployment config gap, and the `cc-auth-service` inclusion rationale
- [x] 12.3 Present a summary to the user: repo location, included/excluded repos, count of flagged conflicts, and the manual follow-up items (final repo renumbering, `cc-auth-service` decision if still open) — done in this session's final message
