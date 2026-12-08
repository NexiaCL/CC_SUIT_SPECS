# Tasks: MFL scaffold (E6)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: a failing test, then the code, then the refactor. One small step at a time.
Target repo `../CC_SUIT_MFL`, agent `cc-mfl-agent`, lane 0B, wave 0 (first of E6, E7, E7b). Owned paths: see `proposal.md`.
Reports go to `openspec/changes/pos-mfl-scaffold/reports/` of the specs workspace, not to `CC_SUIT_MFL`.
Docker rules: every Docker run goes through `scripts/with-docker-slot.sh` once it exists (task 5.4); before that, only one Docker command at a time. Tests that run `git` drop every `GIT_*` variable from the child environment. Jest runs with `--maxWorkers=2`, database tests with `--runInBand`. End with `npm run db:destroy`.
Frozen inputs are read only: the sibling repositories, and (by name) changes `pos-mfl-fiscal-port`, `pos-device-credential-k2-extension` and `pos-terminal-scaffold`.
Key hygiene: no certificate, private key, CAF or `.env` is committed. Test helpers generate such files at run time in a temporary directory. Write the text markers of the key guard split in the source (for example `'-----' + 'BEGIN '`) so the repository's own secret scan does not flag the guard.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the feature branch the factory worktree provides (`factory/027-0B`); outside the factory create `feature/pos-mfl-scaffold` from `main` of `../CC_SUIT_MFL`. Do not create a second branch.
- [x] 0.2 Verify `git branch --show-current` and a clean `git status`
- [x] 0.3 Confirm the siblings are present and on `main`: `../CC_SUIT_MAESTRA`, `../CC_SUIT_ADMIN`, `../CC_SUIT_TENANT_ADMIN` (record the three commit ids for `docs/dev-environment.md`, task 12.3). `../CC_SUIT_POS` is optional (slot script identity, task 5.4)
- [x] 0.4 Run `docker ps` and confirm no container of another MFL lane runs; confirm ports 55436, 56436, 3400 to 3403 and 4204 are free (`nc -z 127.0.0.1 <port>` fails). `check-ports-free.mjs` does this from task 5.5 on

## 1. Root manifest, strictness and fixed scripts

- [x] 1.1 Write failing test `tests/scaffold/workspaces.test.ts`: `npm query .workspace` lists exactly the 11 workspaces of the spec; a temporary 12th workspace needs no root edit; no result starts with `web`
- [x] 1.2 Write failing test `tests/scaffold/scripts.test.ts`: the 29 script names exist and are non-empty
- [x] 1.3 Write failing test `tests/scaffold/strictness.test.ts`: TS7006 on implicit any; unchecked index access is an error
- [x] 1.4 Write `package.json` (private, workspaces `packages/*` and `services/*`, `engines`, `packageManager npm@10.9.x`), `.nvmrc` (copy of `../CC_SUIT_MAESTRA/.nvmrc`), `.gitignore` (`node_modules`, `dist*`, `coverage`, `.env`, `web/dist`, `web/node_modules`), `.env.example` skeleton (filled in task 5.2); make 1.1 to 1.3 pass
- [x] 1.5 Write failing test for the Node-major guard (`scripts/check-node-major.mjs` is not in the shared set: copy it and its test from `../CC_SUIT_MAESTRA`; it exits 1 naming 22 under Node major 18); wire it as the first step of `verify`
- [x] 1.6 Refactor: remove duplication between root and workspace configs; run `typecheck`, `lint`, `test:unit`

## 2. Shared files, hooks and secret scan

- [x] 2.1 Write failing test `tests/scaffold/shared-files.test.ts`: every file of the shared set (`test-support/tenant-isolation/**`, `scripts/check-commit-msg.mjs`, `check-secrets.sh`, `check-changelog.mjs`, `tsconfig.base.json`, `eslint.config.mjs`, `jest.config.base.cjs`, `.githooks/*`) exists and `bash scripts/check-shared-drift.sh ../CC_SUIT_MAESTRA ../CC_SUIT_ADMIN ../CC_SUIT_TENANT_ADMIN` exits 0 and prints `identical to` 3 times; the `check:shared-drift` script is `bash scripts/check-shared-drift.sh` with no argument (its default siblings are exactly those three paths; `check-secrets.sh` rejects `../` in `package.json`)
- [x] 2.2 Copy the shared set byte-identical from `../CC_SUIT_MAESTRA` (use `cp -p`, never an editor); copy `scripts/check-shared-drift.sh`; run `bash scripts/check-shared-drift.sh --write`; make 2.1 pass
- [x] 2.3 Write failing tests: a changed byte in `tsconfig.base.json` is reported (exit 1, file named); a missing sibling is a warning and exit 0
- [x] 2.4 Write failing hook test (temporary git repository, `GIT_*` dropped): a staged failing unit test makes the pre-commit refuse; `npm run prepare` sets `core.hooksPath` to `.githooks` (copy `scripts/install-hooks.mjs`)
- [x] 2.5 Write failing secret-scan tests with fixtures built at run time (AWS key shape, PEM header; clean tree); the shared script already passes them, so this task proves the copy works in MFL; wire `check:secrets` into `verify` and `.githooks/pre-commit`

## 3. Stubs, aliases and mfl-core areas

- [x] 3.1 Write failing test `tests/scaffold/stubs.test.ts`: each of the 11 workspaces has `package.json` with the name of design D1 (`@cc-suit/<dir>`, and `@cc-suit/mfl-signing-cl` for `signing-cl`), `tsconfig.json`, `jest.config.cjs`, `README.md`, `src/index.ts`; services have `.env.example` and `openapi/.gitkeep`
- [x] 3.2 Write failing test `tests/scaffold/paths.test.ts`: every alias of `tsconfig.paths.json` resolves to an existing `src/index.ts`; no vendor alias exists
- [x] 3.3 Generate the 11 stubs with a throwaway script (do not commit the script), write `tsconfig.paths.json` and `tsconfig.json` files extending `tsconfig.base.json` and `tsconfig.paths.json`; make 3.1 and 3.2 pass
- [x] 3.4 Write failing test `packages/mfl-core/src/index.test.ts`: the root barrel has 7 `export * from` lines and a probe export added to `engine/index.ts` is importable from `@cc-suit/mfl-core` without editing the root barrel
- [x] 3.5 Create the 7 area folders (the `ports` folder content is group 4) and the root barrel; make 3.4 pass
- [x] 3.6 Add one stub test per workspace (imports its barrel) so `test:unit` runs at least 1 test in each
- [x] 3.7 Write failing test that `jest` scripts carry `--maxWorkers=2` (and `--runInBand` for database scripts); implement the root `test:unit` as `npm run test:unit --workspaces --if-present -- --maxWorkers=2`
- [x] 3.8 Install the known dependencies (same versions as `../CC_SUIT_MAESTRA/package.json` for jest, ts-jest, typescript, eslint, ajv, ajv-formats, yaml; `express ^5`, `@types/express ^5`, `supertest ^7`, `serverless ^3.40.0`, `@apidevtools/swagger-parser ^13`, `picomatch`); record exact resolved versions in `docs/dev-environment.md` (task 12.3); run `npm install` once at the root and commit the lockfile (this lane is allowed to)
- [x] 3.9 Write failing test `npm ci --dry-run` exits 0 with no lockfile change at the root and in `web/`; make it pass (the `web/` part waits for group 10)
- [x] 3.10 Refactor: share one `jest.config.cjs` helper between workspaces if more than 3 files repeat the same 8 lines; run `typecheck`, `lint`, `test:unit`

## 4. Instance ports, fakes and the SigningStore conformance suite

- [x] 4.1 Write failing test `ports/types.test.ts` (compile-time and runtime): `IsoDateTime` helper accepts exactly three fraction digits; `KeyExistsError` and `LeaseOverlapError` carry their `code`; then write `types.ts`
- [x] 4.2 Write failing tests for the fake `Clock` (`now`, `set`, `advance`, `monotonicMs` never decreases); implement `clock.ts` and `fakes/fake-clock.ts`
- [x] 4.3 Write failing audit-chain tests: the vector of the spec (`examples/audit-vector.json`, computed in Node and in a bare `vm` context), genesis `previousHash` of 64 zeros, `verifyAuditChain` returns 2 for the tampered entry; implement `conformance/audit-chain.ts`
- [x] 4.4 Write the conformance runner `conformance/signing-store.conformance.ts` with the 16 cases `SS-1` to `SS-16` (all failing against an empty stub store); the suite uses only the port, `faults.failAfter(step)` and the fake clock
- [x] 4.5 Implement `fakes/in-memory-signing-store.ts` (mutex-serialised transactions, copy-on-write state, fault hooks) case by case until SS-1 to SS-16 pass; start the transactions of SS-3 and SS-11 in the same tick
- [x] 4.6 Write `mutants.ts` with the five mutants and a test that runs the suite programmatically against each and asserts the named case fails (`noRollback` SS-4, `overrun` SS-6, `dupKeys` SS-11, `unlinkedAudit` SS-15, `racyCounter` SS-3); a mutant that passes all 16 cases fails this test (built: the suite runs in a child Jest process through `conformance/conformance-harness.ts`, selected by `MFL_STORE`; the same harness also proves an empty stub store fails all 16 cases)
- [x] 4.7 Write failing tests for `KeyCustody` fake (`describe`, `open` with `KeyUnavailableError` codes, `install` from a `SealedPackage` manifest, `remove`), for the opaque `KeyHandle` (no own enumerable property; compile error reading a member) and for the no-key-in-fake scan; implement `key-custody.ts` and `fakes/fake-key-custody.ts` (built: the no-key scan covers the fake source and `v8.serialize` of its public `snapshot()`, not a full heap snapshot)
- [x] 4.8 Write failing tests for `Signer` fake (deterministic `fake-signed:<sha256>` bytes, same input same output) and implement `signer.ts`, `fakes/fake-signer.ts`
- [x] 4.9 Write failing tests for `Submitter` and `RegistryClient` fakes (scripted answers, order of acks, `unreachable` never rejects, and the `settings()` accessor of A-19: `null` before the first answer, the scripted `InstanceRegistrySettings` after `relay` or `publish`, method result types unchanged); implement `submitter.ts`, `registry-client.ts` and their fakes (built: a fake submitter scripted unreachable resolves with an empty ack list, because `RelayAck` has no unreachable outcome; M09 decides the real adapter)
- [x] 4.10 Write failing tests for `http-neutral.ts` types (compile) and `extension-host.ts` with `fakes/fake-extension-host.ts` (route recorded, duplicate route and double `provide` throw naming the route or port, lifecycle callbacks run in order)
- [x] 4.11 Write failing test `ports/no-export-members.test.ts` using the TypeScript compiler API over the port files (spec scenario "No exporting member"), with the two named exceptions; make it pass (built: the scan covers every interface of the port files, not only the six, so data types are checked too)
- [x] 4.12 Write the skipped parity test `conformance/fiscal-port-parity.test.ts` (reason and `UNSKIP-IN: pos-mfl-fiscal-port` marker); write failing scaffold test that every skipped test has an `UNSKIP-IN:` marker; make it pass (built: six `@ts-expect-error` lines are removed at the un-skip, task 18.1; one skipped test in `tests/scaffold/lockfile.test.ts` got its marker too; `src/index.test.ts` now compiles with the repository ambient types so the barrel can export the Jest runner)
- [x] 4.13 Write the barrel `ports/index.ts` (exports interfaces, fakes, the runner, `verifyAuditChain`) and run `typecheck`, `lint`, the whole `mfl-core` suite (record the runtime of the 16 cases, expected under 5 seconds)
- [x] 4.14 Refactor: remove duplication between fakes (pattern detection); keep every case green

## 5. Docker environment, ports, project name and slots

- [x] 5.1 Write failing tests `tests/docker/ports.test.ts`: `scripts/ports.json` has 7 variables, 18 reserved ports and 2 lane-reserved ports; no default collides; `.env.example` and `docs/dev-environment.md` match
- [x] 5.2 Write `scripts/ports.json`, fill `.env.example`; make 5.1 pass (the docs part is skipped with the marker `UNSKIP-IN: pos-mfl-scaffold task 12.3` until the doc exists) (docs part of the test is skipped with the marker as written; `laneReserved` is a third key of `ports.json`)
- [x] 5.3 Write failing tests for `scripts/compose-project-name.mjs` (explicit name, linked worktree `mfl-027-l4`, branch sanitising `mfl-feature-odd-name`, `GIT_DIR` set); implement (copy the E3 script if it exists in `../CC_SUIT_POS` and change the prefix); make pass (copied from the POS lane worktree `.factory-worktrees/027a-wave0-pos-skeleton/CC_SUIT_POS`, because `../CC_SUIT_POS/scripts` does not exist on main; prefix changed to `mfl-`)
- [x] 5.4 Write failing tests for `scripts/with-docker-slot.sh` (all 7 scenarios of the POS change, `CC_DOCKER_SLOTS_DIR` in a temporary directory, `DOCKER_SLOT_POLL_S=1`); if `../CC_SUIT_POS/scripts/with-docker-slot.sh` exists copy it with `cp -p` (OQ-E6-9), otherwise implement from the E3 spec with `mkdir`, PID file, `kill -0`, `trap` on EXIT INT TERM; add the identity test (hash equal to the POS file, or to `docs/docker-slots.md` with a warning when the POS file is absent) (copied with `cp -p` from the same POS lane worktree, SHA-256 908d6d8d...d404; `../CC_SUIT_POS/scripts/with-docker-slot.sh` is absent, so the identity test took the warning path)
- [x] 5.5 Write failing test for `scripts/check-ports-free.mjs` (port held by a test server, port free); implement; make pass
- [x] 5.6 Write failing database tests (project `db`): database healthy, role attributes of 5 roles, `CREATE TABLE` refused with 42501, cross-database connection refused for the 4 databases, loopback only, `db:destroy` leaves 0 containers and 0 volumes
- [x] 5.7 Write `compose.yaml` (db, pgbouncer, liquibase with `mem_limit: 512m` and `LIQUIBASE_JAVA_OPTS=-Xmx256m`, local-instance profile), `docker/initdb/01-roles.sql`, `docker/pgbouncer/`, `scripts/compose.sh`, `scripts/db-migrate.sh`, `scripts/db-reset.sh`; implement `db:up`, `db:down`, `db:destroy`, `db:migrate`, `db:reset` through the slot script; make 5.6 pass (the Liquibase service sets `JAVA_OPTS=-Xmx256m` as well as `LIQUIBASE_JAVA_OPTS`, because the image script only reads `JAVA_OPTS`; image `liquibase/liquibase:4.29`; `db:down`/`db:destroy` use no slot)
- [x] 5.8 Write failing test that `docker compose config --format json` shows every published port on `127.0.0.1` with the variable and default of `ports.json`, and that `MFL_DB_PORT=55999` changes it; make pass
- [x] 5.9 Measure Liquibase peak memory with `docker stats --no-stream` during `db:migrate`; record the number in the report; if exit code 137 appears, stop, raise the cap by a spec update (OQ-E6-7) and redo (measured: sampled peak 137 MiB of the 512 MiB cap over 4 migrations, no exit 137; `docker stats --no-stream` every ~0.5 s, so a shorter spike could be missed)
- [x] 5.10 Write failing test that `db:migrate` prints a message naming `mem_limit` on exit 137 (stub docker command on `PATH`); implement
- [x] 5.11 Write failing tests for `scripts/check-service-changelogs.mjs` (out of range, duplicate, id mismatch, missing rollback, destructive without label, compliant file, empty folders) using fixtures built at run time; copy the POS script if it exists, otherwise implement; wire `check:service-changelogs`
- [x] 5.12 Write the four `db.changelog-master.yaml` (`includeAll`, `errorIfMissingOrEmpty: false`) and the four `ranges.json` of the spec (9 folders, `.gitkeep` in each); failing test first that the ranges and folders match the spec table (format of `ranges.json`: `{service, database, folders: [{name, from, to}]}`; masters use `relativeToChangelogFile: true`)
- [x] 5.13 Write failing database test: `db:migrate` for the 4 databases exits 0 with 0 changesets; make pass (slot script)
- [x] 5.14 Register the shared isolation harness for a probe table in `mfl_fiscal` (test-support registration only) and run `npm run test:isolation`; the leaky canary must be detected (the probe table lives in a throwaway schema `iso_mfl_probe` of `mfl_fiscal` created by `tests/isolation/mfl-harness.isolation.test.ts`; registration in `tests/isolation/mfl-registry.ts`; canary detected, 41 isolation tests passed)
- [x] 5.15 Write `docs/docker-slots.md` (budget, limits, flags, SHA-256 of the slot script from `shasum -a 256`); add a test that the hash in the doc equals the file's hash

## 6. Local instance (Express, Docker image)

- [x] 6.1 Write failing unit tests for `services/local-instance/src/config.ts` (defaults 3401 and `127.0.0.1`, invalid `abc`, `70000`, `0`, frozen result, message names only `LOCAL_INSTANCE_PORT`)
- [x] 6.2 Implement the loader; make 6.1 pass
- [x] 6.3 Write failing tests with `supertest`: `GET /healthz` 200 `{"status":"ok"}` with no version or tenant data, unknown route 404 JSON without a stack
- [x] 6.4 Implement `src/server.ts`, `src/main.ts`, `src/routes/health.ts`; make 6.3 pass
- [x] 6.5 Write failing tests for `src/http/express-adapter.ts` (status, headers, body mapped; rejection gives 500 `{"error":"INTERNAL"}`; body never logged at `debug`); implement; make pass
- [x] 6.6 Write failing tests for the extension composition (task 7.4 shares the fixtures): a probe registrar in `extensions/standby/index.ts` mounts `GET /probe` with `server.ts` byte-identical; order `standby`, `registry-client`, `provisioning`; a capability added by a registrar is on the host (build note: the extension host is mfl-core's recording host `createFakeExtensionHost`; `createServer` returns `{ app, host }` and accepts injected registrars)
- [x] 6.7 Implement `src/extensions/{standby,registry-client,provisioning}/index.ts` (empty registrars) and `src/extensions/index.ts` with `registerExtensions`; wire the host into `server.ts`; make 6.6 pass
- [x] 6.8 Write failing script test for `scripts/check-image.sh` (called by `check:image`): first `check-ports-free.mjs LOCAL_INSTANCE_PORT`, builds the image, runs it on `127.0.0.1:${LOCAL_INSTANCE_PORT:-3401}:3401`, waits up to 30 s for 200, checks `id -u` is 10001, scans layers and files with `scripts/lib/scan-artifacts.mjs` (task 9.6), removes container and image, runs through the slot script (build note: a core `scripts/lib/scan-artifacts.mjs` (names, markers, `--ignore`, `--layers`, `--profile image`) was created here with tests in `tests/docker/scan-artifacts.test.ts`; 9.6 extends it. Spec text vs code: the image profile flags private-key PEM blocks (design D5 form), not any `-----BEGIN `, because the base image CA bundle and the node binary hold public `-----BEGIN CERTIFICATE-----`; base-image public paths (`etc/ssl/`, `usr/local/bin/node`, npm docs, CA dirs) are ignored)
- [x] 6.9 Write `Dockerfile` (multi-stage, non-root user 10001, `HEALTHCHECK`, `EXPOSE 3401`) and `.dockerignore`; choose and record the Node 22 Alpine tag of the `.nvmrc` minor (OQ-E6-8); make `check:image` pass (Node tag `node:22.22-alpine` (OQ-E6-8, minor of .nvmrc 22.22.3); build note: `express` moved from root devDependencies to a dependency of `services/local-instance` (lockfile regenerated), `tsconfig.build.json` compiles the service and mfl-core, the runtime stage installs the compiled mfl-core as a real package; `check:image` wired through the slot script)
- [x] 6.10 Run `check:image` twice in a row and confirm `docker ps -a` and `docker images` show no leftovers (two consecutive runs exit 0; no container or image of the check remains)

## 7. Serverless stubs and the cloud extension folders

- [x] 7.1 Write failing tests `tests/services/serverless.test.ts`: for the 3 services `frameworkVersion` `'3'`, runtime `nodejs22.x`, no `${ssm:`, `package.patterns` allow `dist/src/**`, CORS with `exposedResponseHeaders`, one `health` function; `serverless` `^3.40.0` is a devDependency
- [x] 7.2 Write the three `serverless.yml` files, `params/local.yml`, a `src/handlers/health.ts` each (200 with `{"status":"ok"}`, unit-tested) and the `build` script; make 7.1 pass (build note: HTTP API (`httpApi`) as in the MAESTRA sibling; params file keyed by stage (`params: ${file(./params/${sls:stage}.yml)}`); `build` runs `scripts/build-service.mjs`, which compiles with tsc from the repo root and flattens the output to `dist/src`, because type-only imports of `@cc-suit/mfl-core` reach outside the service)
- [x] 7.3 Write failing test that `npx serverless package --stage local` exits 0 in each service with no AWS variables and the artifact holds only `dist/src/**` and `package.json`, and that the unpacked artifacts pass the key-material scan; make pass (Phase 1 lessons: per-stage params files, nothing resolved from SSM) (tests/services/serverless-package.test.ts runs the build, the package and the scan; it uses the section 6 core of `scan-artifacts.mjs` (9.6 extends it); package.json is listed in the allow list)
- [x] 7.4 Write failing tests for `toLambdaHandler` (API Gateway event to `NeutralRequest`, result mapping, 500 on throw, body not logged) in each of the 3 services, then implement `src/http/lambda-adapter.ts` once and copy it (pattern detection: three copies of one file; note in the report that M03 may move it to `cloud-kit`) (three copies of `src/http/lambda-adapter.ts`; M03 may move it to `cloud-kit`. It accepts HTTP API v2 and REST v1 events and answers 400 for a body that is not JSON)
- [x] 7.5 Write failing tests and implement `services/cloud-instance/src/extensions/{registry-check,provisioning}/index.ts`, `src/extensions/index.ts` and the handler composition file (same scenarios as 6.6, order `registry-check`, `provisioning`) (build note: handler composition file is `services/cloud-instance/src/compose.ts` (`composeCloudInstance` with a route dispatcher over mfl-core's recording host; `{name}` segments match any value, no parameter extraction yet); the composed handler is not wired in `serverless.yml`, M07 adds its events)
- [x] 7.6 Add `src/index.ts` barrels and `README.md` text for each service naming its port, database, owner lane and the extension rule

## 8. OpenAPI folders and lint

- [x] 8.1 Write failing tests for `scripts/lint-openapi.mjs` with fixtures built at run time (every scenario of the spec: valid, invalid OpenAPI, missing `operationId`, duplicate `operationId` across two files, `privateKey` property, allow-listed property with and without a reason of 20 characters, allow-listed request schema reachable from a response, `application/x-pkcs12`, no files)
- [x] 8.2 Implement the lint with `@apidevtools/swagger-parser` and `yaml`; create `scripts/openapi-keyword-allowlist.json` as an empty list with its schema; make 8.1 pass (build note: the allow list is a JSON array (`[]`) with `scripts/openapi-keyword-allowlist.schema.json`; the lint also accepts `--allowlist <file>` for tests)
- [x] 8.3 Wire `check:openapi` over `services/*/openapi/*.yaml` (0 files is a pass and prints `0 files checked`); confirm the four `openapi/.gitkeep` exist (build note: `check:openapi` is `node scripts/lint-openapi.mjs --all`, which discovers the files itself (`--root` for tests); prints `0 files checked` today)

## 9. Key guard, import boundaries and the scan helper

- [ ] 9.1 Write failing tests for `scripts/check-no-key-deps.mjs` (every scenario of the spec: clean, direct banned package, transitive path, devDependency, unlisted runtime dependency with and without `reason`, PEM marker written at run time, code marker, lower-case phrase allowed, mutation spot check); build temporary copies of the repository tree with fixtures
- [ ] 9.2 Implement the three checks (closure over workspace graph and lockfile, source markers with file and line only, `assertShippable`); create `scripts/shippable-allowlist.json` with the two entries; make 9.1 pass
- [ ] 9.3 Write failing tests for the `assertShippable` examples of the spec (5 paths); make pass
- [ ] 9.4 Write failing lint fixtures (`eslint.boundaries.config.mjs`): signing library from `test-signer` (rejected) and from `country-cl` (accepted); `pg` outside its folders; relative import across workspaces; console isolation
- [ ] 9.5 Write `eslint.boundaries.config.mjs` (the five rules) and wire it into `lint`; make 9.4 pass
- [ ] 9.6 Write `scripts/lib/scan-artifacts.mjs` (file-name patterns and the two text markers; paths and markers only in output) with tests for the three artifact kinds (image layer listing fixture, unpacked serverless zip, web dist); use it from `check-image.sh`, from task 7.3 and from `check:web-build`
- [ ] 9.7 Write `scripts/check-bridge-parity.sh` stub (prints `PENDING: M01 (pos-mfl-signing-library-extraction)`, exit 0), script `check:bridge-parity`, and the failing test first; wire `check:no-key-deps` and `check:bridge-parity` into `verify` in that order
- [ ] 9.8 Run `check:no-key-deps` on the skeleton; record the closure size (2) in the report
- [ ] 9.9 Write failing tests `tests/vendor/drift.test.ts` for `scripts/check-vendor-drift.sh` (A-20): both folders pending (exit 0 with warning, exit 1 with `--require-siblings`), placeholders exactly `PENDING` plus an empty manifest, K1 copy equals the sibling `contracts/k1/**` (read from `../CC_SUIT_ADMIN`; confirm the path exists there, else use the real K1 path and record it), K2 copy read at tag `k2-device-v1.0.0` through `git` (build a temporary sibling with the tag and a later commit), missing tag warning, edited, added and removed file, provider moved on, sibling absent, `--write` output (manifest sorted with `LC_ALL=C`, `VENDOR_SOURCE.json` fields), no `.DS_Store`, exit code 2 on usage error, contents never printed
- [ ] 9.10 Write `scripts/check-vendor-drift.sh` with the two entries and the root script `check:vendor-drift`; create `vendor/k1/` and `vendor/k2/` with `PENDING` and an empty `VENDOR_MANIFEST.sha256`; commit the placeholders with the lane identity `orchestrator` (lane `0B` excludes `vendor/**`) and run `check:ownership` for `orchestrator` on that commit; make 9.9 pass. Do not run `--write` here: the copy commit belongs to the orchestrator at the end of wave 0 (task 18.5)
- [ ] 9.11 Write failing test that the repository has no path `contracts/consumed/k2` and no alias for `vendor/k1` or `vendor/k2`; make pass

## 10. Fiscal console shell (`web/`)

- [ ] 10.1 Write failing scaffold tests for `web/` (Angular major 21, Vitest `~4.0.18`, no `@NgModule(`, `web:test` runs at least 1 test, port variable `FISCAL_CONSOLE_PORT`, not a workspace)
- [ ] 10.2 Generate the Angular 21 app with the CLI pinned to `~21.2` into `web/` (standalone, signals, Tailwind v4, Vitest, ESLint); copy `src/app/core/**` and `src/app/shared/ui/**` from `../CC_SUIT_TENANT_ADMIN/web/src/app` with `cp -p`; adapt `core/auth/auth.service.ts` with a provenance header; make 10.1 pass
- [ ] 10.3 Write failing router tests: the 9 paths resolve to lazy stubs, `/` redirects to `/legal-entities`, an unknown path shows the not-found placeholder, a signed-out user is redirected to `/sign-in`
- [ ] 10.4 Create the 9 `features/<area>/<area>.routes.ts` stubs with placeholder pages, `app.routes.ts` and the not-found placeholder; make 10.3 pass; confirm that adding a child route changes only the area file (test in a temporary copy)
- [ ] 10.5 Write failing tests for `scripts/check-i18n.mjs` and `check-sources.mjs` (copied from the sibling with provenance headers: key in one language only, literal text in a template); create `es-CL.json` and `en.json` with the 9 area keys sorted; add the two-branch merge test; wire `check:i18n`
- [ ] 10.6 Write failing tests for `scripts/csp.mjs` and `scripts/apply-csp.mjs` (copied with a header naming the source): three local origins in `index.html`, stage origins swapped in, path or wildcard or non-local `http` refused, config and policy agree; wire `web:build` as `ng build && node scripts/apply-csp.mjs`
- [ ] 10.7 Write failing tests for `scripts/check-build.mjs` (index exists, one meta tag, no `unsafe-eval`, key-material scan through `scan-artifacts.mjs`, mutation case); wire `check:web-build`; run `web:build` and `check:web-build`
- [ ] 10.8 Write failing tests for `web/scripts/check-core-sibling-drift.mjs` (every scenario of the spec: identical, one byte, extra local file with and without `core-local-additions.json`, sibling moved on, sibling absent with and without `--require-sibling`, sibling untouched); implement; run `--write`; wire `check:core-drift`
- [ ] 10.9 Add the dev-server script bound to `127.0.0.1` with `FISCAL_CONSOLE_PORT` (test: spawn with `4299`, expect the bound address); write `web/public/config.json` with the three base URLs
- [ ] 10.10 Write failing test that `web/package-lock.json` holds none of the 13 banned names (reuses the key guard function); make pass; `npm ci --dry-run` in `web/` (task 3.9)

## 11. Lane ownership

- [ ] 11.1 Write `scripts/ownership.schema.json` and failing schema tests (valid file, lane without `wave`, `allowForbidden` not an array)
- [ ] 11.2 Write failing test fixture `tests/ownership/plan-table.fixture.ts` (one representative path for each row of `parallel-plan.md` section 6 MFL table and the amendments) and the overlap test (same-wave overlap detected with a mutated copy; later wave allowed)
- [ ] 11.3 Write `ownership.json` for the 9 lanes and the pseudo-lane with the include and exclude globs of design D9, the `forbiddenForLanes` list and the four amendment entries marked `OQ-E6-3`; make 11.1 and 11.2 pass; fix excludes until the overlap test is green on all tracked files
- [ ] 11.4 Write failing tests for `scripts/check-lane-ownership.mjs`: every scenario of the spec using temporary git repositories (clean lane, outside, excluded, lockfile and vendor forbidden, frozen contract folders, literal exception for `L3`, rename, untracked, orchestrator and `0B` including the `vendor/**` exclude, missing base, unknown lane, empty diff, output without contents)
- [ ] 11.5 Implement the script (picomatch with `dot: true`, `--no-renames`, `git status --porcelain=v1 -uall`, `GIT_*` removed from child environments, `allowForbidden` literal match); copy the POS script if it exists and adapt only the file name and the `allowForbidden` rule; make 11.4 pass
- [ ] 11.6 Test with `GIT_DIR` pointing at another repository (hook environment); make pass
- [ ] 11.7 Wire `check:ownership` (schema, overlap test, one self-run for lane `orchestrator`, prints `10 lanes`) into `verify`

## 12. CLAUDE.md, docs and the verify chain

- [ ] 12.1 Write failing test for `CLAUDE.md` (nine headings in order, relative link `../CC_SUIT_SPECS`, the four rules, commands table equals the 29 scripts)
- [ ] 12.2 Write `CLAUDE.md` (pattern of `../CC_SUIT_MAESTRA/CLAUDE.md`; MFL purpose from `architecture.md` D-1; the key-bearing warning; Serverless v3 rules of the Phase 1 lessons: per-stage params, `functionResponseType`, `exposedResponseHeaders`)
- [ ] 12.3 Write `docs/dev-environment.md` (clone to green in commands, ports table, roles, how to run the isolation harness, resolved versions, sibling commit ids, Node image tag) and `docs/onboarding-lanes.md` (how a lane runs the ownership check, lockfile rule, frozen folders); un-skip the docs part of test 5.1
- [ ] 12.4 Write the `README.md` of every workspace and of `web/` (purpose, boundary, commands); test that every workspace has one
- [ ] 12.5 Write failing test that `verify` lists the 19 step names in order and `verify:fast` lists the first 15 and never calls `docker` (stub `docker` on `PATH` that fails); `vendor-drift` is step 13 of `verify:fast`
- [ ] 12.6 Implement `verify` and `verify:fast`; make 12.5 pass; `verify:fast` is the pre-commit gate with `typecheck`, `lint`, `check:secrets`, `test:unit`

## 13. Review and Update Existing Unit Tests (MANDATORY)

- [ ] 13.1 List the tests that exist after groups 1 to 12 and confirm each maps to a requirement scenario of `specs/*/spec.md` (table in the report: scenario, test file); add the missing ones
- [ ] 13.2 Check that no test depends on test order, on a fixed port other than the default, on the current branch name, or on a `GIT_*` variable
- [ ] 13.3 Run a mutation spot check: break one byte of a shared file, of `ownership.json`, of `ports.json`, of a port in `signing-store.ts` semantics (the `overrun` mutant) and of `shippable-allowlist.json`; the matching test fails each time; restore

## 14. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [ ] 14.1 Prepare: `npm run db:up` through the slot script; capture the pre-test baseline (databases present: 4 application databases plus `postgres`; roles: 5; user tables in the four databases: 0 apart from the probe table registered in 5.14, which the harness drops; Liquibase tables only)
- [ ] 14.2 Run targeted tests first: `npm run test:unit`, `npm run check:no-key-deps`, `npm run check:openapi`, `npm run check:ownership`, `npm run check:service-changelogs`, `npm run check:core-drift`, `npm run web:test`
- [ ] 14.3 Run the broader suite: `npm run verify` (Docker steps through the slot script, `--maxWorkers=2`, db `--runInBand`); record totals, runtime and any flaky test
- [ ] 14.4 Verify post-test database state equals the baseline (same databases, roles, 0 user tables); restore if not and document
- [ ] 14.5 Tear down with `npm run db:destroy`; confirm `docker ps -a`, `docker images` (check image) and `docker volume ls` list nothing of this project
- [ ] 14.6 Create report `openspec/changes/pos-mfl-scaffold/reports/YYYY-MM-DD-step-14-unit-test-and-db-verification.md` (template of `docs/openspec-tasks-mandatory-steps.md`), including the SHA-256 of `scripts/with-docker-slot.sh` and whether it was compared with the POS copy, the Liquibase peak memory, the 11 workspaces, the key-guard closure size, the 16 conformance cases and their runtime, and the Node image tag
- [ ] 14.7 Mark this step complete only after tests pass and the report exists

## 15. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

Scope: the only HTTP endpoint served by a process of this change is `GET /healthz` of the local-instance container. The `health` function of the three Serverless stubs has no local server in this change (the dev servers come with M04, M07 and M09) and is covered by unit tests; the curl for them is marked N/A with that reason in the report.

- [ ] 15.1 Start the container through `scripts/compose.sh --profile local up -d --wait` (slot script) on `127.0.0.1:3401`
- [ ] 15.2 `curl -i http://127.0.0.1:3401/healthz` returns 200 and `{"status":"ok"}`; `curl -i http://127.0.0.1:3401/nope` returns 404 JSON with no stack trace; `curl -i -X POST http://127.0.0.1:3401/healthz` returns 404 or 405 JSON
- [ ] 15.3 `curl -i --max-time 3 http://<host LAN address>:3401/healthz` (address from `ipconfig getifaddr en0`) is refused or times out, because the host port is bound to `127.0.0.1` only
- [ ] 15.4 No POST, PUT or DELETE data endpoint exists, so no database restore is needed; confirm the database state is unchanged
- [ ] 15.5 Stop the container, run `db:destroy`, document commands and responses in the report of group 14 (section "curl")

## 16. E2E Testing with Playwright MCP (N/A in this change)

- [ ] 16.1 Record N/A in the report: the shell has no user workflow (every route is an empty placeholder). Playwright specs of the console are written by M13 (`web/e2e/**`) and run in wave 6 by P23, because no lane runs Playwright in parallel (`parallel-plan.md` section 1). Playwright traces must not hold credentials (Phase 1 lesson)
- [ ] 16.2 Instead, run one manual smoke: `npm run web:build`, serve `web/dist/**/browser` and `curl -s http://127.0.0.1:4204/ | grep -c 'Content-Security-Policy'` prints 1 (document the output)

## 17. Update Technical Documentation (MANDATORY)

- [ ] 17.1 Confirm `docs/dev-environment.md`, `docs/docker-slots.md`, `docs/onboarding-lanes.md` and `CLAUDE.md` describe what was built (commands copy-pasted from a green run)
- [ ] 17.2 Update `design.md` of this change where the build found a difference (measured memory, resolved versions, the Node tag, the closure size) and add the findings list for later changes
- [ ] 17.3 List in the report, for the orchestrator, the contracts and ports this change needed that no S-1 contract provides: the shape of `KeyHandle` and `Signer` (OQ-E6-4), the extension host (OQ-E6-5), the three ownership amendments (OQ-E6-3), the ninth console area (OQ-E6-10), the `settings()` accessor of the registry ports (A-19), the K1 and K2 vendor mechanism and the ownership remark on `vendor/**` (A-20), and findings F-1 to F-7 of `design.md`

## 18. Phase A gate (orchestrator and reviewer)

- [ ] 18.1 After E7 is built in the same lane: un-skip the parity test of task 4.12 and run it; commit the un-skip with the `UNSKIP-IN` marker removed
- [ ] 18.2 `npm run verify` green on the integration branch with the three siblings side by side; `check-shared-drift` and `check:core-drift` exit 0
- [ ] 18.3 A reviewer reads the skeleton against `parallel-plan.md` section 3.2 (one row per extension point: workspaces, instance ports, service extension folders, OpenAPI folders, web shell, vendored, Phase A gate) before fan-out; findings become spec updates of this change
- [ ] 18.4 Hand over to E7 (`pos-mfl-fiscal-port`) and E7b (`pos-mfl-admin-api-contracts`), which build on this skeleton in the same lane
- [ ] 18.5 After E1 `pos-device-credential-k2-extension` has merged and the tag `k2-device-v1.0.0` exists on `../CC_SUIT_ADMIN` (end of wave 0, gate W0): the orchestrator runs `bash scripts/check-vendor-drift.sh --write vendor/k2 ../CC_SUIT_ADMIN` and `--write vendor/k1 ../CC_SUIT_ADMIN`, removes both `PENDING` markers, runs `npm run check:vendor-drift` (exit 0, no `pending`) and `npm run check:ownership` for `orchestrator`, and commits the two folders in one commit with the lane identity `orchestrator`. No lane does this
