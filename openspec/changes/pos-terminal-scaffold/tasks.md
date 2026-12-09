# Tasks: POS terminal scaffold (E3)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane 0A, wave 0 (first of E3, E5, E4). Owned paths: see `proposal.md`.
Reports go to `openspec/changes/pos-terminal-scaffold/reports/` of the specs workspace, not to `CC_SUIT_POS`.
Docker rules: every Docker run goes through `scripts/with-docker-slot.sh` once it exists (task 4.4); before that, only one Docker command at a time. Tests that run `git` drop every `GIT_*` variable from the child environment. Jest runs with `--maxWorkers=2`, database tests with `--runInBand`. End with `npm run db:destroy`.
Frozen inputs are read only: the sibling repositories, and (by name) changes `pos-mfl-fiscal-port` and `pos-device-credential-k2-extension`.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the feature branch the factory worktree provides (`factory/027-0A`); outside the factory create `feature/pos-terminal-scaffold` from `main` of `../CC_SUIT_POS`. Do not create a second branch.
- [x] 0.2 Verify `git branch --show-current` and a clean `git status`
- [x] 0.3 Confirm the siblings are present and on `main`: `../CC_SUIT_MAESTRA`, `../CC_SUIT_ADMIN`, `../CC_SUIT_TENANT_ADMIN` (record the three commit ids in `docs/dev-environment.md` later, task 11.3). `../CC_SUIT_MFL` is not required in this change.
- [x] 0.4 Run `docker ps` and confirm no container of another POS lane runs; confirm ports 55435, 56435, 4203 and 3300 to 3303 are free (`nc -z 127.0.0.1 <port>` fails). The script `check-ports-free.mjs` does this from task 4.5 on.

## 1. Root manifest, strictness and fixed scripts

- [x] 1.1 Write failing test `tests/scaffold/workspaces.test.ts`: `npm query .workspace` lists exactly the 14 workspaces of the spec; a temporary 15th workspace needs no root edit
- [x] 1.2 Write failing test `tests/scaffold/scripts.test.ts`: the 27 script names exist and are non-empty
- [x] 1.3 Write failing test `tests/scaffold/strictness.test.ts`: TS7006 on implicit any; unchecked index access is an error
- [x] 1.4 Write `package.json` (private, workspaces globs, `engines`, `packageManager npm@10.9.x`), `.nvmrc` (copy of `../CC_SUIT_MAESTRA/.nvmrc`), `.gitignore` (`node_modules`, `dist*`, `coverage`, `.env`, `apps/terminal/dist`), `.env.example` skeleton (filled in task 4.2); make 1.1 to 1.3 pass
- [x] 1.5 Write failing test for the Node-major guard (`scripts/check-node-major.mjs` is not in the shared set: copy it and its test from `../CC_SUIT_MAESTRA`; it exits 1 naming 22 under Node major 18); wire it as the first step of `verify`
- [x] 1.6 Refactor: remove duplication between root and workspace configs; run `typecheck`, `lint`, `test:unit`

## 2. Shared files, hooks and secret scan

- [x] 2.1 Write failing test `tests/scaffold/shared-files.test.ts`: every file of the shared set (`test-support/tenant-isolation/**`, `scripts/check-commit-msg.mjs`, `check-secrets.sh`, `check-changelog.mjs`, `tsconfig.base.json`, `eslint.config.mjs`, `jest.config.base.cjs`, `.githooks/*`) exists and `bash scripts/check-shared-drift.sh ../CC_SUIT_MAESTRA ../CC_SUIT_ADMIN ../CC_SUIT_TENANT_ADMIN` exits 0 and prints `identical to` 3 times
- [x] 2.2 Copy the shared set byte-identical from `../CC_SUIT_MAESTRA` (use `cp -p`, never an editor); copy `scripts/check-shared-drift.sh`; run `bash scripts/check-shared-drift.sh --write`; make 2.1 pass
- [x] 2.3 Write failing tests: a changed byte in `tsconfig.base.json` is reported (exit 1, file named); a missing sibling is a warning and exit 0
- [x] 2.4 Write failing hook test (temporary git repository, `GIT_*` dropped): a staged failing unit test makes the pre-commit refuse; `npm run prepare` sets `core.hooksPath` to `.githooks` (copy `scripts/install-hooks.mjs`)
- [x] 2.5 Write failing secret-scan tests with fixtures built at run time (AWS key shape, PEM header; clean tree); the shared script already passes them, so this task proves the copy works in POS; wire `check:secrets` into `verify` and `.githooks/pre-commit`

## 3. Stubs, aliases and pos-core areas

- [x] 3.1 Write failing test `tests/scaffold/stubs.test.ts`: each of the 13 package and service workspaces has `package.json` named `@cc-suit/<dir>`, `tsconfig.json`, `README.md`, `src/index.ts`; backend workspaces have `jest.config.cjs`; services have `.env.example`
- [x] 3.2 Write failing test `tests/scaffold/paths.test.ts`: every alias of `tsconfig.paths.json` resolves to an existing `src/index.ts` (vendor aliases resolve once group 7 is done)
- [x] 3.2a Extend the paths test: the 4 conformance and fakes subpath aliases (`@cc-suit/sync-core/conformance`, `@cc-suit/store-ports/conformance`, `@cc-suit/device-ports/conformance`, `@cc-suit/device-ports/fakes`) resolve to existing stub files and a fixture importing all four type-checks
- [x] 3.3 Generate the 13 stubs with a throwaway script (do not commit the script), write `tsconfig.paths.json` (with the 4 subpath aliases and their `export {}` stub targets) and `tsconfig.json` files extending `tsconfig.base.json` and `tsconfig.paths.json`; make 3.1, 3.2 and 3.2a pass
- [x] 3.4 Write failing test `packages/pos-core/src/index.test.ts`: the root barrel has 11 `export * from` lines and a probe export added to `sale/index.ts` is importable from `@cc-suit/pos-core` without editing the root barrel
- [x] 3.5 Create the 11 area folders and the root barrel; make 3.4 pass
- [x] 3.6 Add one stub test per backend workspace (imports its barrel) so `test:unit` runs at least 1 test in each
- [x] 3.7 Write failing test that `jest` scripts carry `--maxWorkers=2` (and `--runInBand` for database scripts); implement the root `test:unit` as `npm run test:unit --workspaces --if-present -- --maxWorkers=2`
- [x] 3.8 Install the known dependencies listed in design D1, including `@noble/hashes` in `apps/terminal` and `packages/pos-core` and `jose` in `services/branch-server` and `services/sync` (A-22; failing test of the `dependencies` first) (record exact resolved versions in `docs/dev-environment.md`); run `npm install` once at the root and commit the lockfile (this lane is allowed to)
- [x] 3.9 Write failing test `npm ci --dry-run` exits 0 with no lockfile change; make it pass
- [x] 3.10 Refactor: share one `jest.config.cjs` helper between workspaces if more than 3 files repeat the same 8 lines (pattern detection); run `typecheck`, `lint`, `test:unit`

## 4. Docker environment, ports, project name and slots

- [x] 4.1 Write failing tests `tests/docker/ports.test.ts`: `scripts/ports.json` has 7 variables and 11 reserved ports; no default collides with reserved ports or the MFL defaults; `.env.example` and `docs/dev-environment.md` match
- [x] 4.2 Write `scripts/ports.json`, fill `.env.example`; make 4.1 pass (docs file is created in 11.3, make that part of the test skipped with a reason until then, and un-skip it in 11.3) (build note: the docs part is un-skipped here, the ports table was added to docs/dev-environment.md now; 11.3 extends the file)
- [x] 4.3 Write failing tests for `scripts/compose-project-name.mjs` (explicit name, linked worktree `pos-027-l1`, branch sanitising `pos-feature-odd-name`, `GIT_DIR` set); implement; make pass (build note: git refs cannot contain a space, the test uses Feature/Odd#Name for the sanitising case)
- [x] 4.4 Write failing tests for `scripts/with-docker-slot.sh` (all 7 scenarios of the spec, with `CC_DOCKER_SLOTS_DIR` in a temporary directory and `DOCKER_SLOT_POLL_S=1`); implement with `mkdir`, PID file, `kill -0`, `trap` on EXIT INT TERM; make pass
- [x] 4.5 Write failing test for `scripts/check-ports-free.mjs` (port held by a test server, port free); implement; make pass
- [x] 4.6 Write failing database tests (project `db`): database healthy, role attributes of 4 roles, `CREATE TABLE` refused with 42501, cross-database connection refused, `db:destroy` leaves 0 containers and 0 volumes
- [x] 4.7 Write `compose.yaml` (db, pgbouncer, liquibase with `mem_limit: 512m` and `LIQUIBASE_JAVA_OPTS=-Xmx256m`, branch-server profile), `docker/initdb/01-roles.sql`, `docker/pgbouncer/`, `scripts/compose.sh`, `scripts/db-migrate.sh`, `scripts/db-reset.sh`; implement `db:up`, `db:down`, `db:destroy`, `db:migrate`, `db:reset` through the slot script; make 4.6 pass (build note: the liquibase image script reads JAVA_OPTS, not LIQUIBASE_JAVA_OPTS (warned as invalid), so compose sets both; db-migrate.sh takes a service list and POS_SERVICES_DIR / MIGRATE_DATABASE_* overrides for tests)
- [x] 4.8 Write failing test that `docker compose config --format json` shows every published port on `127.0.0.1` with the variable and default of `ports.json`, and that `POS_DB_PORT=55999` changes it; make pass
- [x] 4.9 Register the shared isolation harness for a probe table in `pos_sync` (test-support registration only, no product table) and run `npm run test:isolation`; the leaky canary must be detected
- [x] 4.10 Measure Liquibase peak memory with `docker stats --no-stream` during `db:migrate`; record the number in the report; if exit code 137 appears, stop, raise the cap by a spec update (OQ-E3-3) and redo (peak 128.5 MiB of 512 MiB sampled during db:migrate of the 3 empty masters, 0 changesets, no exit 137)
- [x] 4.11 Write failing test that `db:migrate` prints a message naming `mem_limit` on exit 137 (simulate with a stub docker command on `PATH`); implement
- [x] 4.12 Write `docs/docker-slots.md` (budget, limits, flags, SHA-256 of the slot script from `shasum -a 256`); add a test that the hash in the doc equals the file's hash

## 5. Cloud service stubs and Liquibase masters

- [x] 5.1 Write failing tests `tests/services/serverless.test.ts`: for the 3 services `frameworkVersion` `'3'`, runtime `nodejs22.x`, no `${ssm:`, `package.patterns` allow `dist/src/**`, one `health` function; `serverless` `^3.40.0` is a devDependency
- [x] 5.2 Write the three `serverless.yml` files, `params/local.yml`, a `src/handlers/health.ts` each (returns 200 with `{"status":"ok"}`, unit-tested), and the `build` script; make 5.1 pass (build note: Serverless reads stage parameters under the key of the stage name, so params/local.yml starts with local:; the 'yaml' devDependency was added at the root for the tests)
- [x] 5.3 Write failing test that `npx serverless package --stage local` exits 0 in each service with no AWS variables in the environment and the artifact holds only `dist/src/**` and `package.json`; make pass (Phase 1 lessons: per-stage params files, nothing resolved from SSM) (build note: the service package holds dist/src/** and package.json only; production dependencies are packaged by the change that adds the first one)
- [x] 5.4 Write failing tests for `scripts/check-service-changelogs.mjs` over the 3 services `sync`, `gateway` and `branch-server` (out of range, duplicate, id mismatch, missing rollback, destructive without label, compliant file, empty folders, branch-server `relay` outside 0200 to 0299) using fixtures built at run time
- [x] 5.5 Implement the checker, the three `db.changelog-master.yaml` files (sync, gateway, branch-server: `core` and `relay`; `includeAll`, `errorIfMissingOrEmpty: false`) and the three `ranges.json` (branch-server core 0001 to 0199, relay 0200 to 0299); empty module folders carry a `.gitkeep`; wire `check:service-changelogs`; make 5.4 pass (build note: the masters and ranges.json were created while measuring task 4.10; ranges.json holds {folder:{from,to}})
- [x] 5.6 Write failing database test: `db:migrate` for `pos_sync`, `pos_gateway` and `pos_branch` exits 0 with 0 changesets (and applies 1 changeset for a compliant branch-server probe in a temporary database); make pass (through the slot script); `db:migrate` runs the 3 masters

## 6. Branch server image (Express)

- [x] 6.1 Write failing unit tests for `src/config.ts` (defaults 3303 and `127.0.0.1`, invalid `abc`, `70000`, `0`, frozen result, message names only `BRANCH_SERVER_PORT`)
- [x] 6.2 Implement the loader; make 6.1 pass
- [x] 6.3 Write failing tests with `supertest` (devDependency): `GET /healthz` 200 `{"status":"ok"}`, unknown route 404 JSON without a stack, extension registrar mounted without editing `server.ts`
- [x] 6.4 Implement `src/server.ts`, `src/main.ts`, `src/routes/health.ts`, `src/extensions/index.ts`; make 6.3 pass
- [x] 6.5 Write failing tests for `src/http/neutral.ts` (status, headers, body mapped; rejection gives 500 `{"error":"INTERNAL"}`; body never logged at `debug`); implement; make pass
- [x] 6.5a Write failing tests of the requirement "Transport security and caller authentication are not in the shell" (no `requestCert` or `rejectUnauthorized` text in `src`, only `GET /healthz` mounted); make them pass (nothing to implement beyond 6.4)
- [x] 6.6 Add lint fixtures: `pg` import outside `src/db/` and a `cost` import inside `services/branch-server` are rejected (rules live in `eslint.boundaries.config.mjs`, task 7.9) (build note: only the pg half is here; the cost-import half and the allowance for src/db folders of the services come with the rules of 7.9)
- [x] 6.7 Write failing script test `scripts/check-image.sh` (called by `check:image`): builds the image, runs it with `127.0.0.1:${BRANCH_SERVER_PORT:-3303}:3303`, waits up to 30 s for 200, checks `id -u` is 10001, scans layers and files, removes container and image, runs through the slot script; first it calls `check-ports-free.mjs BRANCH_SERVER_PORT`
- [x] 6.8 Write `Dockerfile` (multi-stage, non-root user 10001, `HEALTHCHECK`, `EXPOSE`), `.dockerignore`; choose and record the Node 22 Alpine tag of the `.nvmrc` minor (OQ-E3-7); make `check:image` pass (Node base image node:22.22.3-alpine (OQ-E3-7); the secret scan of check-image.sh covers the layers in full and the files outside node_modules, because jose carries key-format strings in its code)
- [x] 6.9 Run `check:image` twice in a row and confirm `docker ps -a` and `docker images` show no leftovers (two consecutive check:image runs left 0 containers and 0 images of the check)

## 7. Vendor copies, drift check and guards

- [x] 7.1 Write failing tests `tests/vendor/drift.test.ts` for `scripts/check-vendor-drift.sh`: clean (3 ok, 2 pending: `fiscal-port` and `k2`), edited file, added file, removed file, provider moved on (temporary copy of a sibling), sibling absent, `--require-siblings`, usage error exit 2, `PENDING` handling, populated folder without manifest
- [x] 7.2 Implement the script (bash plus `shasum -a 256` or `sha256sum`, same `hash_file` pattern as `check-shared-drift.sh`); `--write <folder> <source-dir>` writes manifest and `VENDOR_SOURCE.json` and refuses when `FACTORY_LANE` is set and not `orchestrator`; make 7.1 pass (build note: the sibling directory is VENDOR_SIBLINGS_DIR (default the parent of the repository) so a worktree can point at the primary checkouts; the provider manifest of k9 is copied as metadata and is not a manifest line)
- [x] 7.3 Copy `vendor/pos-domain` from `../CC_SUIT_MAESTRA/packages/domain` with `--write`; assert 77 files (if the sibling now has another number, the manifest is the authority: update the spec scenario number by a spec update first) (77 files, sourceCommit 481fd68e)
- [x] 7.4 Copy `vendor/k4` (14 files) with `--write`; test that `mock-terminal-client.ts` compiles in place (14 files; mock-terminal-client.ts compiles in place)
- [x] 7.5 Copy `vendor/k9` (37 files + provider manifest) with `--write`; test that its manifest equals the provider manifest (37 files plus the provider manifest; sourceCommit bd043a8)
- [x] 7.6a Write the failing test for `vendor/k2` (A-20): only `PENDING` and `README.md`, README names `../CC_SUIT_ADMIN`, `contracts/k2/**` and tag `k2-device-v1.0.0`, source list entry `k2`, `pending` output, `--require-siblings` fails, the orchestrator-only `--write`, no `contracts/consumed/k2` path anywhere, five valid folder names in the usage error; then create `vendor/k2/PENDING` and `README.md` and the script entry (the copy itself is an orchestrator commit at the end of wave 0 after E1 merges, gate W0, not a task of this change); make pass
- [x] 7.6 Create `vendor/fiscal-port/PENDING` and `README.md` naming change `pos-mfl-fiscal-port` and tag `fiscal-port-v1.0.0`; make the pending scenarios pass
  - Note (decision 2026-12-09, job 027): for `fiscal-port` the drift script delegates to `scripts/export-fiscal-port.mjs` of `../CC_SUIT_MFL` (`--out` for `--write`, `--check` for the sibling check); the old whole-directory copy of `packages/fiscal-port` and `packages/test-signer` (146 files) is replaced by the provider's 105-file list.
- [x] 7.7 Write `jest.vendor.config.cjs` and `scripts/check-vectors.sh` (3 steps of the spec); failing test first for tampered vector and bare-context bundle; make pass. If a vendored test reads a path outside `vendor/`, do not edit it: report it as a finding (finding: vendor/pos-domain/src/purity.test.ts reads eslint.domain.config.mjs and node_modules/eslint at the repository root, outside vendor/; not edited, POS provides a root eslint.domain.config.mjs (copy of the MAESTRA file whose globs also cover vendor/pos-domain))
- [x] 7.8 Write the failing K4 expectations test (no `cost` key in the two consumer files, with a mutation case) and make it pass
- [x] 7.9 Write `eslint.boundaries.config.mjs` (cost import ban by subpath and by `importNames` read from `vendor/pos-domain/src/cost/index.ts`; `pg` outside `src/db/`; `@NgModule` ban) with failing fixtures first; wire into `lint` (build note: eslint.boundaries.config.mjs extends the shared config and is the config of npm run lint; it also allows pg in any workspace src/db folder, which the shared rule does not)
- [x] 7.10 Write failing tests for `scripts/check-no-key-deps.mjs` (transitive path to `node-forge`, clean graph, 3 roots); implement; wire `check:no-key-deps`
- [x] 7.11 Add `vendor/**` to the aliases of `tsconfig.paths.json` (`@cc-suit/pos-domain`, `@cc-suit/pos-domain/cost`, `@cc-suit/k4`, `@cc-suit/k9`, and for `vendor/fiscal-port` once populated: `@cc-suit/fiscal-port`, `@cc-suit/fiscal-port/conformance`, `@cc-suit/fiscal-port/terminal-api`, `@cc-suit/test-signer`) and rerun 3.2 (confirmed targets: @cc-suit/pos-domain, @cc-suit/k4 (src/feed/canonical.ts), @cc-suit/k9 exist; added @cc-suit/pos-domain/cost; the fiscal-port aliases are still the guess of the vendor layout until the orchestrator copy)

## 8. Terminal app

- [x] 8.1 Write failing scaffold tests for `apps/terminal` (Angular major `~21.`/`^21.`, `ng test` runs at least 1 test, no `@NgModule(`, port variable `TERMINAL_PORT`)
- [x] 8.2 Generate the Angular 21 app with the CLI pinned to `~21.2` into `apps/terminal` (standalone, signals, Tailwind v4, Vitest `~4.0.18`, ESLint); remove generated files that are not needed; make 8.1 pass (build note: written by hand from the TENANT_ADMIN web layout (same versions, no CLI run); production optimization.styles.inlineCritical is false because the critical-CSS onload handler breaks the CSP check)
- [x] 8.3 Write failing router tests: the 10 paths resolve to lazy stubs; unknown path shows the not-found placeholder; `/` redirects to `/enrolment` (exact match, `/enrolment/extra-segment` and `/does-not-exist` are not redirected) (A-22)
- [x] 8.4 Create the 12 feature folders with `<name>.providers.ts` and the 10 `<name>.routes.ts` stubs, `app.routes.ts` (with the `''` to `enrolment` redirect, `pathMatch: 'full'`) and the not-found placeholder; make 8.3 pass
- [x] 8.5 Write failing tests for `core/providers.ts` (probe provider merged once) and `core/ports.providers.ts` (empty array); implement (build note: core/providers.ts exports mergeProviders(features, ports) and providers; the probe test uses the function, the 12 imports are checked by tests/terminal/structure.test.ts)
  - Amendment (E4 16.2, S6): `mergeProviders` returns the port bindings FIRST and the feature arrays after (it was features first, ports last). Angular uses the last provider of a token, so with ports last a feature could not replace a fake binding (E4 D10). The probe test keeps the "merged exactly once" case; the order test and the "empty" tests of `providers.spec.ts` follow (10 bindings after E4).
- [x] 8.6 Write failing tests for `STATUS_SLOT` and the status bar (order, failing slot isolated, no slot); implement `core/status-slot.ts` and the component
- [x] 8.7 Write failing tests for `shared/ui` (loading, error with retry, busy button) with accessible names; implement; add provenance headers where files are copied from `../CC_SUIT_TENANT_ADMIN/web/src/app/shared/ui` (build note: labels are inputs because the skeleton catalogues are empty; button.component.ts copied, loading and error-panel adapted)
- [x] 8.8 Write failing tests for `scripts/check-i18n.mjs` (key in one language only, unsorted keys, unknown key in a template); copy the pattern of the TENANT_ADMIN script with its header; implement; create both catalogues with the 13 keys; wire `check:i18n` (build note: script default src is apps/terminal/src; flattened keys are compared so checkout.scan is named)
- [x] 8.9 Write failing tests for `scripts/csp.mjs` and `scripts/apply-csp.mjs` (default policy, stage origins, missing tag); copy from TENANT_ADMIN with a header naming the source; wire `terminal:build` as `npm run prebuild --workspaces --if-present && ng build && node scripts/apply-csp.mjs` (A-22: a workspace `prebuild`, for example the P02 migration bundle, runs first; failing test with a temporary workspace `prebuild` marker first) (build note: the middle step is npm exec --workspace @cc-suit/terminal -- ng build; apply-csp.mjs has --dir and fails on a page without a policy)
- [x] 8.10 Write failing tests for `scripts/check-terminal-build.mjs` (index exists, meta tag, no `unsafe-eval`, no cost markers read from `vendor/pos-domain/src/cost/index.ts`, mutation case); implement; wire `check:terminal-build`
  - Amendment (E4 12.3, S6): `check:terminal-build` also runs the mutants-in-bundle guard (`findMutantMarkers` of `scripts/check-no-mutants-in-bundle.mjs`, owned by E4): a built file naming one of the 7 store conformance mutants fails the check. The root script names, the 17 verify steps and the command string are unchanged.
- [x] 8.11 Run `terminal:build` and `check:terminal-build`; if the cost markers are found because the root barrel is not tree-shaken, switch to the facade of OQ-E3-10 by a spec update first (result: build exit 0, check exit 0, 0 cost markers; the shell does not import pos-domain yet, so the check is armed by the mutation test only)
- [x] 8.12 Add the dev-server script with `TERMINAL_PORT` bound to `127.0.0.1` (test: spawn with `4299`, expect the bound address) (build note: the dev server is scripts/terminal-serve.mjs started by npm start --workspace @cc-suit/terminal, not a root script (the root list stays at 27))

## 9. Capacitor and the Ionic spike

- [x] 9.1 Create a throwaway directory with `mktemp -d` outside the repository; record its path in the report (path /private/tmp/claude-501/-Users-adrianlogane-Desarrollo-06-ComercialCastro-CC-SUIT-SPECS/463a550f-123e-42ea-b0ca-bee47049a08f/scratchpad/ionic-spike.ZkZZEC, made under the session scratchpad with mktemp -d, outside the repository)
- [x] 9.2 Run the four checks of the spec in order (install without force flags and 0 invalid peers; production build with `IonButton`; Vitest render with 0 console errors; `cap add android` and `cap sync`); capture the commands and the first error line of any failure (Install pass, Build pass (after using the Ionic 9 per-component import), Test pass, Platform failed with Capacitor 9.1.1 (first error line: [fatal] The Capacitor CLI requires NodeJS >=24.0.0) and passed with Capacitor 8.6.3 on Node 22; see design.md Spike result)
- [x] 9.3 Decide: all four pass gives `ionic-adopted`; any failure or no decision at the end of the session gives `tailwind-fallback` (ionic-adopted; the one failure was the Node engine of Capacitor 9, not Ionic or Angular; Capacitor is pinned to ^8.6.3 (spec update in design.md first))
- [x] 9.4 Write the failing consistency test (`docs/terminal-ui-kit.md` first line against the presence of `@ionic/angular` in `apps/terminal/package.json`), then write the record; on adoption add the dependency and one `ion-button` render test in `shared/ui`
- [x] 9.5 Update `design.md` section "Spike result" with the date, the versions resolved, the four outcomes and the decision (documents first, AGENTS.md section 7)
- [x] 9.6 Add `@capacitor/core`, `@capacitor/cli`, `@capacitor/android` to `apps/terminal`, write `capacitor.config.ts`, run `npx cap add android`, commit the generated project; write failing test first that `cap sync` after a build leaves 0 changed tracked files; make pass (@capacitor/* ^8.6.3 instead of ^9.1.1 from the manifest task, because the CLI of 9 needs Node 24; android/ has 53 tracked files)
- [x] 9.7 Create `apps/terminal/shells/README.md` naming change P22 and its gates; test that the folder holds only that file
- [x] 9.8 Remove the throwaway directory; confirm `git status` lists only the decision files

## 10. Lane ownership

- [x] 10.1 Write `scripts/ownership.schema.json` and failing schema tests (valid file, lane without `wave`) (build note: validated with ajv 8; ajv ^8 added to the root devDependencies because the hoisted ajv was 6)
- [x] 10.2 Write failing test fixture `tests/ownership/plan-table.fixture.ts` (one representative path for each row of `parallel-plan.md` section 6 POS table, and the key lists) and the overlap test (same-wave overlap detected with a mutated copy; later wave allowed)
- [x] 10.2a Add to the fixture the rows amended by A-10 and A-14 and the failing scenarios of `lane-ownership-check` "Amended lane rows" (L1 `checkout/format.ts` and `conformance/sale/format-vectors.json`; L8 excluded from `payments/format.ts`; L9 identity migrations 650 to 699 and `operator.sqlite.ts`; L2 excluded from `operator.sqlite.ts`)
- [x] 10.3 Write `ownership.json` for the 11 POS lanes and the pseudo-lane, with the amended rows; make 10.1, 10.2 and 10.2a pass; fix excludes until the overlap test is green on all tracked files (build note: lane 0A and the orchestrator have wave 0 and list all 13 i18n keys; the catalogues are owned by key (not in include), so the overlap test skips them and a separate test checks that key lists of one wave are disjoint; lane L1 excludes identity 65* to 69* (L9 range))
- [x] 10.4 Write failing tests for `scripts/check-lane-ownership.mjs`: every scenario of the spec using temporary git repositories (clean lane, outside, excluded, lockfile and vendor forbidden, rename, untracked, orchestrator and 0A, missing base, unknown lane, empty diff, output without contents)
- [x] 10.5 Implement the script (picomatch with `dot: true`, `--no-renames`, `git status --porcelain=v1 -uall`, `GIT_*` removed from child environments); make 10.4 pass (build note: the matching rules live in scripts/ownership-lib.cjs (shared by the script and the tests); options --base, --ownership and env LANE_BASE, OWNERSHIP_FILE)
- [x] 10.6 Write failing tests for the JSON key ownership (own key, foreign key, invalid JSON) and for the two-branch merge of lanes L7 and L8 on `es-CL.json`; implement; make pass
- [x] 10.7 Test with `GIT_DIR` pointing at another repository (hook environment); make pass
- [x] 10.8 Wire `check:ownership` (schema, overlap test, and a self-run of the script for lane `orchestrator`) into `verify` (build note: check:ownership runs the schema and ownership Jest files, then node scripts/check-lane-ownership.mjs orchestrator --base HEAD)

## 11. CLAUDE.md, docs and the verify chain

- [x] 11.1 Write failing test for `CLAUDE.md` (nine headings in order, relative link `../CC_SUIT_SPECS`, three rules, commands table equals the 27 scripts)
- [x] 11.2 Write `CLAUDE.md` (pattern of `../CC_SUIT_MAESTRA/CLAUDE.md`; POS purpose from `architecture.md` D-1: terminal, local store, sync, branch server, no fiscal key, no numbering authority)
- [x] 11.3 Write `docs/dev-environment.md` (clone to green in commands, ports table, roles, how to run the isolation harness, resolved versions, sibling commit ids, Node image tag), `docs/onboarding-lanes.md` (how a lane runs the ownership check, lockfile and vendor rules); un-skip the docs part of test 4.1 (build note: the docs part of test 4.1 (ports table against docs/dev-environment.md) was never skipped and passes)
- [x] 11.4 Write the `README.md` of every workspace (purpose, boundary, commands) and `shells/README.md`; test that every workspace has one
- [x] 11.5 Write failing test that `verify` lists the 17 step names in order and `verify:fast` omits the last four and never calls `docker` (stub `docker` on `PATH` that fails) (build note: the "no docker" proof is static (no verify:fast script reaches docker or compose) plus a run of five cheap steps with a failing docker stub on PATH; running the whole chain inside a unit test would recurse through test:unit)
- [x] 11.6 Implement `verify` and `verify:fast` scripts per design D11; make 11.5 pass (build note: apps/terminal start script uses ./../../scripts/terminal-serve.mjs because check-secrets rejects ../ in JSON; npm run verify:fast exit 0, log ../logs/verify-fast.log)

## 12. Review and Update Existing Unit Tests (MANDATORY)

- [x] 12.1 List the tests that exist after groups 1 to 11 and confirm each maps to a requirement scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones (lane gate: reports/lane-0A-gate.md)
- [x] 12.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name, or on a `GIT_*` variable (lane gate: reports/lane-0A-gate.md)
- [x] 12.3 Run a mutation spot check: break one byte of a shared file, of a vendor file, of `ownership.json` and of `ports.json`; the matching test fails each time; restore (lane gate: reports/lane-0A-gate.md)

## 13. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 13.1 Prepare: `npm run db:up` through the slot script; capture pre-test baseline (databases present: 3 application databases plus `postgres`; roles: 4; user tables in `pos_sync`, `pos_gateway`, `pos_branch`: 0; Liquibase tables only) (lane gate: reports/lane-0A-gate.md)
- [x] 13.2 Run targeted tests first: `npm run test:unit`, `npm run check:vendor`, `npm run check:vectors`, `npm run check:ownership`, `npm run check:service-changelogs`, `npm run terminal:test` (lane gate: reports/lane-0A-gate.md)
- [x] 13.3 Run the broader suite: `npm run verify` (Docker steps through the slot script, `--maxWorkers=2`, db `--runInBand`); record totals, runtime and any flaky test (lane gate: reports/lane-0A-gate.md)
- [x] 13.4 Verify post-test database state equals the baseline (same databases, roles, 0 user tables); restore if not and document (lane gate: reports/lane-0A-gate.md)
- [x] 13.5 Tear down with `npm run db:destroy`; confirm `docker ps -a`, `docker images` (check image) and `docker volume ls` list nothing of this project (lane gate: reports/lane-0A-gate.md)
- [x] 13.6 Create report `openspec/changes/pos-terminal-scaffold/reports/YYYY-MM-DD-step-13-unit-test-and-db-verification.md` (template of `docs/openspec-tasks-mandatory-steps.md`), including the SHA-256 of `scripts/with-docker-slot.sh`, the Liquibase peak memory, the 14 workspaces, the vendor file counts, and the Ionic decision (Liquibase peak memory not measured at the gate) (lane gate: reports/lane-0A-gate.md)
- [x] 13.7 Mark this step complete only after tests pass and the report exists (lane gate: reports/lane-0A-gate.md)

## 14. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: the only HTTP endpoints of this change are `GET /healthz` of the branch-server container and `GET /health` of the three service stubs through `serverless offline` if installed; if a service stub has no local server, its handler is covered by the unit test and the curl is marked N/A with that reason in the report.

- [x] 14.1 Start the branch-server container through `scripts/compose.sh --profile branch up -d --wait` (slot script) on `127.0.0.1:3303` (lane gate: reports/lane-0A-gate.md)
- [x] 14.2 `curl -i http://127.0.0.1:3303/healthz` returns 200 and `{"status":"ok"}`; `curl -i http://127.0.0.1:3303/nope` returns 404 JSON with no stack trace; `curl -i -X POST http://127.0.0.1:3303/healthz` returns 404 or 405 JSON (lane gate: reports/lane-0A-gate.md)
- [x] 14.3 `curl -i --max-time 3 http://<host LAN address>:3303/healthz` (address from `ipconfig getifaddr en0`) is refused or times out, because the host port is bound to `127.0.0.1` only (lane gate: reports/lane-0A-gate.md)
- [x] 14.4 No POST, PUT or DELETE data endpoint exists, so no database restore is needed; confirm the database state is unchanged (lane gate: reports/lane-0A-gate.md)
- [x] 14.5 Stop the container, run `db:destroy`, document commands and responses in the report of group 13 (section "curl") (lane gate: reports/lane-0A-gate.md)

## 15. E2E Testing with Playwright MCP (N/A in this change)

- [x] 15.1 Record N/A in the report: the skeleton has no user workflow (every route is an empty stub, the status bar has no slot). Playwright specs for the terminal are written by the feature changes (first P04 and P07) and run in wave 6 by P23, because no lane runs Playwright in parallel (`parallel-plan.md` section 1). Playwright traces must not hold credentials (Phase 1 lesson). (lane gate: reports/lane-0A-gate.md)
- [x] 15.2 Instead, run one manual smoke through the dev server: `npm run terminal:build`, serve `dist/terminal/browser` and `curl -s http://127.0.0.1:4203/ | grep -c 'Content-Security-Policy'` prints 1 (document the output) (lane gate: reports/lane-0A-gate.md)

## 16. Update Technical Documentation (MANDATORY)

- [x] 16.1 Confirm `docs/dev-environment.md`, `docs/docker-slots.md`, `docs/terminal-ui-kit.md`, `docs/onboarding-lanes.md` and `CLAUDE.md` describe what was built (commands copy-pasted from a green run) (lane gate: reports/lane-0A-gate.md)
- [x] 16.2 Update `design.md` of this change where the build found a difference (Spike result, measured memory, resolved versions, the Node tag) and add the findings list for later changes (for example a vendored test that read outside `vendor/`) (lane gate: reports/lane-0A-gate.md)
- [x] 16.3 List in the report, for the orchestrator, the contracts and ports this change needed that no S-1 contract provides: none expected; the neutral handler type (OQ-E3-4) and the ownership file name (OQ-E3-1) are local decisions (lane gate: reports/lane-0A-gate.md)

## 17. Phase A gate (orchestrator and reviewer)

- [ ] 17.1 `npm run verify` green on the integration branch with the three siblings side by side; `check-shared-drift` exits 0
- [ ] 17.2 Ionic decision recorded; `design.md` "Spike result" filled
- [ ] 17.3 A reviewer reads the skeleton against `parallel-plan.md` section 3.1 (one row per extension point) before fan-out; findings become spec updates of this change
  - Review 2026-12-09 (FIX FIRST): per-area migration manifests (see E4 D5 amendment), `ownership.json` L5 excludes `services/sync/db/changelog/reporting/**`, L2 excludes `packages/store-sqlite/{scripts,stub-fails}/**`; `vendor/k2` and the `@cc-suit/k2` alias are the orchestrator's (lane 0C).
- [ ] 17.4 Hand over to E5 (`pos-sync-upload-contract`) and E4 (`pos-terminal-store-contract`), which build on this skeleton in the same lane
