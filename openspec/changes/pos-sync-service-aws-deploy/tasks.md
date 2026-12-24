## 0. Branches and inputs (MANDATORY - FIRST STEP)

- [x] 0.1 Create `feature/pos-sync-service-aws-deploy` in `CC_SUIT_POS` from `factory/027-phase2-pos-and-signing` and in `CC_SUIT_ADMIN` from `origin/qa`, before any code change; use a worktree under `.factory-worktrees/pos-sync-deploy/` for each, never the main checkouts
- [x] 0.2 Record the baseline in each worktree: `npm run verify:fast` (POS) and the unit suite of `backend/` (ADMIN), with the failures already known (POS: `search.test.ts` timing, `lan-surface` Capacitor artifact); export `PATH` to Node 22 first (done 2026-12-22: POS `services/sync` 192, `cloud-kit` 69 + 1 skipped, `sync-store-pg` 57; ADMIN `src/provisioning` 405; all green; full `verify:fast` is left for step 7)
- [x] 0.3 Gate moved to 8.0: P05 (`pos-cloud-operator-directory`) is verified before any rollout, not before the code (decision of the user, 2026-12-22). The code of groups 1 to 7 does not depend on that verification; a route that P05 changes is re-checked in 9.2
- [x] 0.4 Read how the master's customer functions connect with TLS and write the setting into design D9 (done 2026-12-22: `PGSSLMODE=require` and `NODE_EXTRA_CA_CERTS=/var/runtime/ca-cert.pem` by environment, no pool code)
- [x] 0.5 Read `apps/terminal/capacitor.config.ts` (`androidScheme: 'https'`, so the Android WebView origin is `https://localhost`; iOS keeps `capacitor://localhost`); the `qa` list of design D8 stands (closes OQ-PS1)
- [x] 0.6 OQ-PS2 decided by the user on 2026-12-22: option A (the update plan adds `database` and `migrations` for the unit `pos-sync` only); written into design OQ-PS2 and D10

## 1. Changelog properties (CC_SUIT_POS)

- [x] 1.1 Tests first: `changelog-shared.test.ts` requires `${appRole}` and no literal role in the four `core` files; a new test in `services/sync` requires no literal `pos_sync_app` or `pos_migrator` in any changelog file and the three defaults in the root file
- [x] 1.2 Replace the role names with `${appRole}` and `${migratorRole}` in every file of `services/sync/db/changelog/**`; declare the defaults in `db.changelog-master.yaml`; `npm run check:service-changelogs` passes
- [x] 1.3 Reset the local database (`npm run db:reset` through the Docker slot) and run the database tests of `sync-store-pg` and `services/sync`; they pass with the default names (spec "Default properties give today's database")
- [x] 1.4 Database test: apply the changelog to an empty schema with `appRole` and `migratorRole` set to two other roles; every grant and policy names them and none names `pos_sync_app`
- [x] 1.5 Found at 8.5 (2026-12-21): `events/0301-k5-pending-function.sql` fixed `SET search_path = public`, so the `migrations` step of `dealer` failed (`relation "k5_outbox" does not exist`) with the tables in schema `possync`. Test first (the database test applies the changelog in a schema other than `public` and calls the function as the app role; a unit test refuses the word `public` outside the root file), then `SET search_path = ${schemaName}, pg_temp`. Needs a new release and a new update of `dealer` Done 2026-12-21: 0301 uses `${schemaName}`; the database test runs the changelog in schema `probe_schema` with per-role search_path and calls the function as the app role; unit test refuses `public` outside the root file; sync unit 313, db test, lint and typecheck green; local `db:migrate` keeps its checksums.

## 2. TLS to the database (CC_SUIT_POS)

- [x] 2.1 Test first in `packages/cloud-kit`: `createPool` builds its options with no `ssl` key, so the environment (`PGSSLMODE`) decides; no implementation change expected (design D9)

## 3. Customer runtime configuration (CC_SUIT_POS)

- [x] 3.1 Tests first for `loadSyncConfig`: `aws` accepted, an unknown value refused without echo, `local` and `dev` unchanged
- [x] 3.2 Copy `SsmParameterReader` and the tenant environment loader from `CC_SUIT_MAESTRA/backend/src/config/` into `services/sync/src/config/` with their tests (state the repeated pattern in the report); add `@aws-sdk/client-ssm` to `services/sync`
- [x] 3.3 Write `POSSYNC_ENVIRONMENT_SPEC` (unit `possync`, plain host/port/name, role `app` required, platform `k2-jwks-url` and `k2-issuer`); tests first for the mapping to `DB_*` and `K2_*`
- [x] 3.4 Tests first for the async start of `api` and `k5Relay`: one SSM read per cold start, a missing parameter answers 500 with no detail and is retried, no value in any log or body, `ADAPTERS=local` makes no SSM call
- [x] 3.5 Implement the async start in `src/handlers/api.ts` and `src/handlers/k5-relay.ts`; `health` stays synchronous
- [x] 3.6 Add the stage `release` to `params/` (no SSM lookup; placeholders the template replaces) and a test that `serverless package --stage release` runs without AWS credentials

## 4. Release package and pipeline (CC_SUIT_POS)

- [x] 4.1 Tests first for the customer template builder (`services/sync/deploy/release/customer-template.ts`): parameters, removed variables, `ADAPTERS=aws`, `PGSSLMODE=require`, `NODE_EXTRA_CA_CERTS`, SSM policy on the two `possync` paths only, names with `<alias>-<env>-pos-sync`, custom domain and record, CORS list without wildcard, `k5Relay` rule `DISABLED`, no layer
- [x] 4.2 Implement the builder by copying and adapting the master's `customer-template.ts` (report the repeated pattern)
- [x] 4.3 Tests first for the publication: object keys, version shape, pointer written last, a failed upload moves no pointer, writes only under `pos-sync/`
- [x] 4.4 Implement `deploy/release/publish-release.ts` and the `release:publish` script (run only by the pipeline)
- [x] 4.5 Write `deploy/release-pipeline/buildspec.release.yaml` and `template-release.yml` (CodePipeline + CodeBuild on `qa`, role limited to `pos-sync/`), with the structure tests the master has for its pipeline files
- [x] 4.6 Found at 8.5 (2026-12-21): the stack `dealer-qa-pos-sync` rolled back because the export `dealer-qa-HttpApiUrl` already belongs to `dealer-qa-tenant-admin-api`; the function `dealer-qa-api`, the role `dealer-qa-lambda-role` and the API `dealer-qa-http-api` collide too. Tests first (names and exports carry `possync`), then the builder uses the prefix `<Stage>-<Environment>-possync`; new release, new update of `dealer` Done 2026-12-22: `NAME_PREFIX` of the builder is `${Stage}-${Environment}-possync`; expectations of `customer-template.test.ts` updated and a collision test added in `sync-customer-template.test.ts`; sync unit 314, lint and typecheck green. The ADMIN step already replaces a stack left in ROLLBACK_COMPLETE.

## 5. Provisioning (CC_SUIT_ADMIN)

- [x] 5.1 Tests first in `release-layout.test.ts`: `pos-sync` optional service unit, its keys, id of a manifest without it unchanged (`m-44fbb06ec14b7735` case), id changes when named, no `layers.json` required
- [x] 5.2 Implement in `release-layout.ts` and `release-catalogue.ts` (newest-release path, `assertComplete`)
- [x] 5.3 Tests first and implementation: `database-naming.ts` unit `possync` (roles `migrator`, `app`, changelog properties), acted on only when the manifest names `pos-sync`; `database-step` and `migrations-step` database tests for creation and idempotence
- [x] 5.4 `endpoint-names.ts` exposes `pos`; `stack-names.ts` accepts `pos-sync`; tests first
- [x] 5.5 Tests first for `createPosSyncStep`: success, `pos_sync_not_released`, missing zone or certificate, CORS list from `terminal-origins` plus the admin console, stack rollback; implement in `steps/stack-steps.ts` reusing the stack helpers
- [x] 5.6 Add `pos-sync` to `PROVISIONING_STEP_KEYS` after `catalogue-web` and to the release update table; update the tests that pin the list and the order; i18n label `provisioning.step.pos-sync` (es-CL, en) in the ADMIN console and its fixtures; the Versiones panel of the console lists `pos-sync` as a fifth release unit (`RELEASE_UNITS`, default choice `latest`, label `release.unit.pos-sync`) so the staff can request the unit from the console, with its specs; the update plan adds `database` and `migrations` for `pos-sync` only (option A of OQ-PS2): tests first for `planUpdate`, a new ADMIN changeset that extends the allowed update step keys (the database refuses any other key, changeset 0023), and a test that no other unit adds `database`
- [x] 5.7 `smoke-checks-step`: `GET https://pos.<zone>/health` = 200 when the manifest names the unit; tests first
- [x] 5.8 `platform-parameters.ts`: `possync` `k2-jwks-url`, `k2-issuer` and `terminal-origins`; tests first for the plan output
- [x] 5.9 Executor policy (`deploy/provisioning-executor.yml`) covers `<alias>-<env>-pos-sync` and its resources; its test
- [x] 5.10 Found at 8.5 (2026-12-21): the API role of `serverless.yml` lists the release prefixes it may read and `pos-sync/*` was missing, so the console answered `RELEASE_UNAVAILABLE`. Test first (the prefixes of both statements equal the release units), then add `pos-sync/*` to `ReadReleaseObjects` and `ListReleasePrefixes`, read-only Done 2026-12-21: `serverless.yml` (both statements), `aws-roles.test.ts` lists, new `release-read-policy.test.ts` derived from the release units; handler tests 229 green. The executor role reads the whole bucket, so it needed nothing.

## 6. Review and Update Existing Unit Tests (MANDATORY)

- [x] 6.1 Run the unit suites of every workspace touched in both repositories; fix each test that fails only because a name or a signature moved here (documents first when the cause is a requirement) (done 2026-12-21: POS `services/sync` 298, `cloud-kit` 71 + 1 skipped, `sync-store-pg` 57; ADMIN backend unit 1804 + 4 skipped; no test needed a change)
- [x] 6.2 Map every scenario of `specs/*/spec.md` to a test in the report (scenario, file, test name); add the missing tests (done 2026-12-21: map in section 1 of `reports/2026-12-21-step-7-unit-test-and-db-verification.md`; 31 of 31 scenarios mapped; two tests added in `services/sync/src/core/compose.test.ts`, services/sync now 300)
- [x] 6.3 Mutation spot check by hand: allow a wildcard origin, enable the relay rule, cache a failed start, leave a literal `pos_sync_app` in a changelog, hash `pos-sync` into the id of a manifest that does not name it; the suite fails each time; restore (done 2026-12-21: five of five caught, files restored byte for byte; see section 2 of the step 7 report)

## 7. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 7.1 Prepare: start the local databases through the Docker slot of each repository; record the baseline (schemas, roles, row counts of the tables the tests touch)
- [x] 7.2 Run targeted tests: `services/sync`, `packages/cloud-kit`, `packages/sync-store-pg` (POS) and the provisioning tests (ADMIN), unit and database; record passed, failed, skipped
- [x] 7.3 Run the broader suites: `npm run verify:fast` (POS) and the full unit and database suites of ADMIN `backend/`; record totals and runtime (done 2026-12-21: ADMIN db 894 green; POS `verify:fast` fails on causes outside this change, listed in the report)
- [x] 7.4 Verify the post-test state equals the baseline; restore if not; stop the local databases
- [x] 7.5 Create `reports/YYYY-MM-DD-step-7-unit-test-and-db-verification.md` with the commands, counts, the scenario map of 6.2 and the state comparison (done 2026-12-21: sections 3 to 6 of the report)
- [x] 7.6 Mark this step complete only after the tests pass and the report exists (closed 2026-12-21 by the user: the POS failures outside this change are recorded as known in section 4 of the report)

## 8. Release and rollout to qa (each AWS write authorized by the user)

- [x] 8.0 Gate: `pos-cloud-operator-directory` groups 5 to 7 are done (its reports exist: unit and database tests, curl of its routes). If not, stop here and report; do not release Done 2026-12-21: P05 is at 48 of 51, its groups 5 to 9 are done and its reports exist (step 6 and step 7 curl); open there: 0.2, 10.1, 10.2, outside the gate.
- [x] 8.1 Merge the POS feature branch into `factory/027-phase2-pos-and-signing`; create `qa` in `CC_SUIT_POS` from it and push (authorized) Done 2026-12-21: commit 9f0ad7a (hooks skipped by the user), `factory/027-phase2-pos-and-signing` fast-forwarded locally in the 027-integration worktree (not pushed), `qa` created on origin and pushed by the user: 9a9f6ad..9f0ad7a.
- [x] 8.2 Create the release pipeline stack from `template-release.yml` with profile `nexiaProd` (authorized); push to `qa`; confirm the build is green and `pos-sync/latest.json` exists Done 2026-12-21 with the user authorization: stack `ccsuite-possync-qa` CREATE_COMPLETE (bucket, 2 roles, CodeBuild, CodePipeline); first run on qa 9f0ad7a Succeeded; `pos-sync/latest.json` = 20261221T233444-9f0ad7a with package.zip, template.json and the changelog (template checked: no DB_* or K2_* variable, relay DISABLED, no layers).
- [x] 8.3 Write the platform parameters of `possync` for `qa` with the script: plan first, then apply (authorized) Done 2026-12-21 with the user authorization: plan first (3 to create, 5 kept), then `--yes`: created `/ccsuite/qa/platform/possync/k2-jwks-url`, `k2-issuer` and `terminal-origins` (read back: the first two equal the maestra values).
- [x] 8.4 Merge the ADMIN feature branch into `qa` and push (authorized); follow its pipeline to green Done 2026-12-21 with the user authorization (RDS ccsuite-admin-qa started by the user first): ADMIN qa fast-forwarded 79b92b9..3b3e560; backend pipeline (Executor, Bootstrap, Layers, Functions) and frontend pipeline Succeeded; the executor stack ccsuite-qa-admin-executor updated and its template names pos-sync.
- [x] 8.5 Check that the RDS of ADMIN is available (starting it is the user's action); request the release update of `dealer` with preview first (it must list `pin-release`, `database`, `migrations`, `pos-sync`, `smoke-checks`), then apply (authorized) Done 2026-12-22 by the user in the console (three attempts: migrations 0301 fixed by 1.5, stack names by 4.6, CORS origin capacitor://localhost removed from the platform parameter); stack `dealer-qa-pos-sync` CREATE_COMPLETE.

## 9. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 9.1 `curl -i https://pos.dealer.nexia.cl/health` = 200 Done 2026-12-22: 200 (body `null`, see the report).
- [ ] 9.2 `GET /pos/v1/stores/<storeId>/operator-snapshot` without a token = 401; with a device token of the enrolled terminal = 200 (or the documented empty-directory answer); with a token of another store = 403 Partly done 2026-12-22 (the 200 path is shown by the terminal call of 10.2, the 403 is not): 401 without and with an invalid token; the 200 and the 403 need a real device token, taken from the terminal in 10.2.
- [x] 9.3 Preflight `OPTIONS` from `http://127.0.0.1:4203` and from an unlisted origin: the first allowed, the second refused Done 2026-12-22: listed origins allowed, unlisted one gets no allow-origin.
- [ ] 9.4 `POST /sync/v1/uploads` with an empty or invalid body and the device token: the validation answer of the contract (no row written); state that a real sale upload is exercised from the terminal in 10.2 Open 2026-12-22: needs a real device token; the validation answer is exercised from the terminal in 10.2 and by the local run of P05.
- [x] 9.5 Document every command and answer in `reports/YYYY-MM-DD-step-9-curl-verification.md`, tokens replaced by `<token>` Done 2026-12-22: `reports/2026-12-22-step-9-curl-verification.md`.

## 10. E2E check with the terminal (MANDATORY - AGENT MUST EXECUTE)

- [x] 10.1 Allow `https://pos.dealer.nexia.cl` in the CSP of the terminal build used for the check (local `index.html`, not committed) and set "Sincronización en la nube" of the enrolled terminal to it Done 2026-12-22: CSP of the local index.html of the 027-L9 worktree (not committed); the user checked the cloud sync address.
- [x] 10.2 With Playwright (or the Chrome tools when the Playwright server is not connected), open `/operator-login` of the terminal and record that the snapshot request answers 200 and the screen no longer shows "Aún no hay operadores. Conecta el terminal..." when the directory has operators, or shows the empty-directory text otherwise; record the result in `reports/YYYY-MM-DD-step-10-e2e.md` with no credential in any trace Done 2026-12-22 by the user (Playwright and the Chrome extension were not connected): the terminal called the snapshot route, 1 request, 0 4xx, 0 5xx, empty-directory text; `reports/2026-12-22-step-10-e2e.md`.

## 11. Update Technical Documentation (MANDATORY)

- [x] 11.1 `services/sync/README.md`: section "Deployed per customer" (SSM paths, `ADAPTERS=aws`, `PGSSLMODE`, release unit, pipeline, host)
- [x] 11.2 `CC_SUIT_ADMIN/backend/deploy/README.md` and the provisioning docs: the step `pos-sync`, the data unit, the platform parameters Done 2026-12-21: `CC_SUIT_ADMIN/docs/deploy.md` (new section; `backend/deploy/README.md` does not exist) and the unit list of `docs/api.md`.
- [x] 11.3 `docs/pos-platform/02-technical-architecture.md`: the cloud sync service per customer at `pos.<alias>.<base domain>`
- [x] 11.4 Update `design.md` with every difference the build found (a name, a parameter, a code), documents first, and list them in the report Done 2026-12-21: section "Differences found by the build" of `design.md`.
- [x] 11.5 Update the memory file of the session state (what is deployed, what is left) Done 2026-12-22: memory file `pos-sync-deploy-state.md` rewritten with the final state.
