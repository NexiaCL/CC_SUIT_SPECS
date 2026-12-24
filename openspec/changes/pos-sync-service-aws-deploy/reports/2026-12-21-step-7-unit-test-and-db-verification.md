# Step 7: unit tests, database state and scenario map (pos-sync-service-aws-deploy)

Status: section 1 (task 6.2) written 2026-12-21; the sections for tasks 7.x are added when step 7 runs.

Paths: `POS/` = `CC_SUIT_POS` worktree `feature/pos-sync-service-aws-deploy`, `ADMIN/` = `CC_SUIT_ADMIN/backend` worktree `feature/admin-pos-sync-deploy`. Test titles are shortened to their distinctive part.

## 1. Scenario map (task 6.2)

31 scenarios of three specs. "Live" means the scenario also needs the deployed service and is checked in step 9 or 10; the test column covers what can be proved without AWS.

### pos-sync-customer-provisioning

| Scenario | File | Test |
|---|---|---|
| Existing pin keeps its id | `ADMIN/src/provisioning/release-layout.test.ts` (id `m-44fbb06ec14b7735` at lines 170 and 224) | keeps the id of a manifest that does not name it, and changes it when named |
| New run includes the unit | `release-layout.test.ts` | names the unit in the manifest when its pointer exists, with no layers file |
| Schema and roles created | `ADMIN/src/provisioning/steps/database-step.db.test.ts`, `migrations-step.test.ts` | creates its schema owned by its migrator, its two roles and its connection when the release names pos-sync; migrates it last, as its own migrator, with the roles and the schema of the customer |
| Second run changes nothing | `database-step.db.test.ts`, `migrations-step.test.ts` | can be run again: nothing fails and the stored passwords stay valid and unchanged; can run again |
| Stack deployed | `ADMIN/src/provisioning/steps/stack-steps.test.ts`, `full-run.db.test.ts` | deploys the template of the unit at pos.<alias> with the regional certificate and the zone, and no layers; the full run lists `<alias>-<env>-pos-sync`. Live: 9.1 |
| Not released | `stack-steps.test.ts` | fails with pos_sync_not_released and deploys nothing when the pinned release does not name the unit |
| Wildcard origin refused | `stack-steps.test.ts` | `it.each(['*', 'https://localhost,*', 'https://*.nexia.cl'])` |
| Smoke check fails | `ADMIN/src/provisioning/steps/smoke-checks-step.test.ts` | fails naming the host when the health route answers 502 |
| Platform parameters planned | `ADMIN/src/provisioning/platform-parameters.test.ts` (lines 32, 33, 55, 59) | plans them without writing when apply is off |
| Update of dealer | `ADMIN/src/provisioning/release-update/plan.test.ts`, `preview.test.ts` | plans the data unit, its migration and its stack for a pos-sync change, and nothing else; adds the pos-sync unit to a customer whose release did not name it; warns the same for pos-sync. Live: 8.5, 9.2 |

### pos-sync-customer-release-package

| Scenario | File | Test |
|---|---|---|
| A complete release | `POS/services/sync/src/release/release-publication.test.ts` | holds the package, the template and the changelog under pos-sync/<version>/, with the master file as the root the run reads; uploads every object and moves the pointer last |
| A failed upload moves no pointer | `release-publication.test.ts` | moves no pointer when an upload fails; moves no pointer when an object of the release is missing after the upload |
| Red suite | `POS/services/sync/src/release/buildspec.release.test.ts` | stops at the first failing command, so a red suite publishes nothing; runs the unit suites of the three workspaces, and only then publishes |
| Packaging needs no credentials of a customer | `sync-customer-template.test.ts` (runs `serverless package --stage release` with `PATH` only), `serverless-config.test.ts` | has no SSM lookup in the params of the stage release |
| No secret in the template | `sync-customer-template.test.ts`, `customer-template.test.ts` | gives every function the aws adapter set, TLS to the database and no database or token variable; keeps no secret and no database value in the environment of a function |
| Least-privilege SSM read | `sync-customer-template.test.ts`, `customer-template.test.ts` | reads only the possync parameters of its customer and of the platform, and decrypts through SSM |
| Preflight from a listed origin | `sync-customer-template.test.ts`, `customer-template.test.ts` | allows the origins of the parameter and keeps the sync headers. Live: 9.3 |
| Wildcard refused | `sync-customer-template.test.ts`, `config.test.ts`, `serverless-config.test.ts` | refuses a wildcard origin in the packaged stage and names the setting; no wildcard origin in any params file |
| Relay off | `sync-customer-template.test.ts` | keeps the K5 relay schedule disabled |

### pos-sync-customer-runtime-config

| Scenario | File | Test |
|---|---|---|
| A cold start reads SSM once | `POS/services/sync/src/handlers/start.test.ts`, `tenant-start.test.ts`, `once.test.ts` | reads SSM once for a container that handles two starts; reads once per container: the second call reuses the first result |
| The values reach the runtime | `start.test.ts`, `tenant-environment.test.ts` | hands the configuration read from SSM to the composition (host, JWKS URL and issuer asserted); turns the connection parameters into the variables the configuration reads |
| A parameter is missing | `start.test.ts`, `tenant-start.test.ts`, `POS/packages/cloud-kit/src/lambda/api-handler.test.ts:64` | names the missing parameter and shows no value; drops a failed start and tries again on the next call; answers 500 INTERNAL_ERROR without the cause and retries the start on the next call |
| A value never appears in a message | `start.test.ts`, `config.test.ts` | names the variable and never the value of an invalid parameter; names the variable and never the value of a missing or invalid one (`DB_PORT` = `abc`) |
| aws is accepted | `config.test.ts`, `core/compose.test.ts` (added in this step) | accepts the aws adapter set; routes /sync/v1/* and /pos/v1/* once the configuration is complete |
| A non-https JWKS URL is refused | `core/compose.test.ts` (added in this step), `cloud-kit/src/auth/key-set.test.ts:31` | refuses a non-https JWKS URL and names K2_JWKS_URL, never the URL |
| Local start reads no SSM | `start.test.ts`, `tenant-start.test.ts` | makes no SSM call without a customer alias; returns the environment untouched and creates no reader without a customer alias |
| Customer stack uses TLS | `sync-customer-template.test.ts` | gives every function the aws adapter set, TLS to the database and no database or token variable (`PGSSLMODE`, `NODE_EXTRA_CA_CERTS`) |
| Local default has no TLS | `POS/packages/cloud-kit/src/db/pool.test.ts` | sets no ssl option, so the environment decides whether the connection uses TLS |
| Default properties give today's database | `POS/services/sync/src/changelog-roles.test.ts`; database tests of `services/sync` and `sync-store-pg` (run in 7.2) | declares the three properties with the names of today as defaults in the root file |
| Customer properties | `POS/tests/db/changelog-roles.db.test.ts` (run in 7.2) | applies every changeset and names only the roles it was given |
| Shared files keep their header | `POS/packages/sync-store-pg/src/changelog-shared.test.ts` | carries the shared header and no object beyond its own |

### Tests added by 6.2

- `POS/services/sync/src/core/compose.test.ts`: two tests under "with the aws adapter set of a customer stack". The scenarios "aws is accepted" (routing) and "A non-https JWKS URL is refused" had a test only for `dev` or `local`, never for `aws`. Both pass with no code change: the code already refused it.

### Left to step 9 or 10 (not provable offline)

Health 200 at `pos.dealer.nexia.cl`, operator snapshot answers, real preflight, the terminal screen.

## 2. Mutation spot check (task 6.3)

Each mutation was applied by hand to one source file, the narrow suite was run, then the file was restored from a copy and compared byte for byte (md5 of the four files identical before and after). The suite failed each time.

| Mutation | File changed | Failing tests |
|---|---|---|
| Allow a wildcard origin | `POS/services/sync/src/release/sync-customer-template.ts` (`=== '*'` made never true) | `toSyncCustomerTemplate` refuses a wildcard origin in the packaged stage and names the setting |
| Enable the relay rule | same file (`'DISABLED'` to `'ENABLED'`) | `toSyncCustomerTemplate` keeps the K5 relay schedule disabled |
| Cache a failed start | `POS/services/sync/src/handlers/once.ts` (the rejected start is no longer dropped) | `once` drops a rejected start and tries again on the next call; `createEnvironmentSource` drops a failed start and tries again on the next call |
| Literal `pos_sync_app` in a changelog | `POS/services/sync/db/changelog/core/0002-sync-item.sql` (`TO ${appRole}` made literal) | `changelog role properties` core/0002-sync-item.sql names no role literally |
| Hash `pos-sync` into the id of a manifest that does not name it | `ADMIN/src/provisioning/release-layout.ts` (`manifestIdOf` hashes every optional unit) | three tests: keeps the id of a manifest that does not name it, and changes it when named; keeps the id of a manifest that names catalogue-web only, and hashes pos-sync after it; keeps the id of a manifest of three units and changes it when the unit is named |

## 3. Baseline of the local databases (task 7.1)

Both Docker projects are mine (`pos-pos-sync-deploy`, `admin-pos-sync-deploy`) and were already up. Snapshot script: databases, non-system roles, schemas, exact `count(*)` of every base table.

| Database | Content before the tests |
|---|---|
| POS `pos_sync` | schema `public`; `databasechangelog` 12 rows; every other table 0 rows (`k5_outbox`, `pos_*`, `sync_*`) |
| POS `pos_gateway` | `databasechangelog` 4; `gateway_poller_lease` 1; other tables 0 |
| POS `pos_branch` | `databasechangelog` 0 |
| POS roles | `pos_branch_app`, `pos_gateway_app`, `pos_migrator`, `pos_sync_app` |
| ADMIN `cc_admin` | schema `public`; `databasechangelog` 26; `country_profile` 1, `entitlement_definition` 4, `plan` 1, `plan_entitlement` 4; every other table 0 |
| ADMIN roles | `admin_app_platform`, `admin_app_tenant`, `admin_migrator` |

## 4. Tests run (tasks 7.2 and 7.3)

Node 22.22.3. The ADMIN reset script finds its database through `docker compose`, so the ADMIN database runs set `COMPOSE_PROJECT_NAME=admin-pos-sync-deploy` (a first run without it failed 157 tests with "the local database is not running"; that was the setup, not the code).

### Targeted (7.2)

| Suite | Passed | Failed | Skipped |
|---|---|---|---|
| POS `services/sync` unit | 300 | 0 | 0 |
| POS `packages/cloud-kit` unit | 71 | 0 | 1 |
| POS `packages/sync-store-pg` unit | 57 | 0 | 0 |
| ADMIN backend unit | 1804 | 0 | 4 |
| POS root `db` project (`tests/db`, 9 suites, 103 s) | 52 | 0 | 0 |
| POS `services/sync` db (6 suites, 54 s) | 42 | 0 | 0 |
| POS `packages/cloud-kit` db | 2 | 0 | 0 |
| POS `packages/sync-store-pg` db (6 suites, 112 s) | 119 | 1 | 0 |
| ADMIN `src/provisioning` and `tests/db/migrations` db (18 suites, 362 s) | 235 | 0 | 0 |

The one failure, `sync-store-pg` `tables.isolation.test.ts` "reports 4 of 4 tables isolated by the coverage audit", lists the eight operator-directory tables as `UNREGISTERED_TENANT_TABLE`. It audits the whole `pos_sync` database against a registration of the four core tables, and the operator tables came with commit `c6e39bd`, after the test (`e74ba0c`). This change only changed role names and added three properties in the changelog (checked in the diff), so it does not cause the failure; it appears whenever `pos_sync` holds the full changelog.

### Broader (7.3)

| Suite | Result |
|---|---|
| ADMIN backend db, full (70 suites, 1029 s) | 894 passed, 0 failed |
| POS `verify:fast`: `typecheck`, `lint`, `check:secrets`, `check:service-changelogs` | pass (lint: 0 errors, 1 old warning in `replica-status-slot.component.spec.ts`) |
| POS `check:vendor` | FAIL: `vendor/k2/contracts/k2/*` "file is gone from CC_SUIT_ADMIN" |
| POS `check:vectors`, `check:no-key-deps`, `check:i18n` (run one by one, since `verify:fast` stops at the first failure) | pass (vectors: 18 tests) |
| POS `check:shared-drift`, `check:ownership` | FAIL |
| POS root `test:unit` (269 s of the chain) | 627 passed, 12 failed, 3 skipped of 642 (8 suites) |
| POS `terminal:test` (57 s) | 343 passed, 4 failed of 347 (12 files) |

Generated folders: lint first failed with 476 errors in `services/sync/dist/src/**`, the bundle that my own `npm run build:bundle` (release dry run) left behind. The root ESLint ignore lists `dist/**` for the root only. I removed `dist` and `dist-release` (git-ignored, regenerated by `build:bundle` and `build:release`) and lint was clean. Trap for later: run `build:bundle` only in the pipeline or delete `services/sync/dist` before `verify:fast`.

### Failures outside this change (attributed by reading each cause; no clean-tree run)

| Failure | Cause |
|---|---|
| `check:vendor`, `verify chain` (calls it), `check:shared-drift`, `shared files`, `npm workspaces` (`.nvmrc` of `CC_SUIT_MAESTRA`) | They read sibling repositories. In the worktree layout the siblings are the other worktrees; `CC_SUIT_MAESTRA` is not there, and `CC_SUIT_ADMIN` (branch `qa`, also in the main checkout) has no `contracts/k2` |
| `ownership` "no same-wave overlap" | Lanes L1 and L2 both own `packages/store-sqlite/tests/repositories/device-credential.sqlite.test.ts`; no file of this change |
| `check-service-changelogs` x3 | The fixture copies the real `services/sync/db`, which already holds `core/0001-sync-terminal.sql`, so the probe `0001-probe.sql` is a duplicate number; the core files date from `e74ba0c` |
| `serverless package of services/sync` and `services/gateway` | `npm run build` (`tsc -p tsconfig.build.json`) fails with TS6059 (`rootDir`); the gateway fails the same way and `tsconfig.build.json` is not modified here. The release pipeline uses `build:bundle` (esbuild), so it does not depend on it |
| `services/sync/serverless.yml` and `services/gateway/serverless.yml` "exactly one function, health" | The assertion predates the functions `api` and `k5Relay`; `serverless.yml` of the sync service is not modified here |
| `terminal feature skeleton` (route stubs) | The enrolment feature has routes; no file of this change |
| `terminal:test` (12 files, 4 tests) | `Cannot find module packages/device-ports/src/types`; nothing in `apps/` or `packages/device-ports` is modified here |
| `sync-store-pg` `tables.isolation` | See above |

## 5. State after the tests (task 7.4)

The same snapshot after all runs equals the baseline of section 3: same databases, roles, schemas and row counts (POS and ADMIN, `diff` exit 0). The four local containers were stopped afterwards (`docker stop`, no removal).

## 6. Status of the step

7.1 to 7.6 done. The changed code passes everywhere (unit and database). `verify:fast` of POS does not pass as a whole because of the failures of section 4, which this change does not cause; on 2026-12-21 the user chose to record them as known failures.
