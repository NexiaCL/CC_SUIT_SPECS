# Tasks — Sequelize and layers for the ADMIN backend

Requirements live in `specs/admin-backend-data-layer/spec.md`; rationale in `design.md`. Repository: `../CC_SUIT_ADMIN`
(agent `cc-admin-agent`), folder `backend/`. TDD in strict order: failing test, implementation, refactor. One small step at
a time. Run commands from `backend/` with Node 22. Every group ends with `npm run test:unit`, `npm run test:db` and
`npm run test:isolation` green.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Work on `feature/tenant-provisioning-automation` of `CC_SUIT_ADMIN` (the open branch); do not create a second one
- [x] 0.2 Verify unit and database suites are green before any change (1016 unit, 590 database on 2026-12-11)

## 1. Layers and ServiceModel

- [x] 1.1 Write failing tests for the layer layout (both packages have `package.json`, `tsconfig.json`, `src/index.ts`; `main` is `dist/index.js`) and for module resolution of `database` and `utils` in Jest and `tsc` — `backend/tests/scaffold/layers.test.ts`, 8 red before 1.2
- [x] 1.2 Create `backend/layers/{database,utils}/nodejs/node_modules/<name>/`, add `paths` and `moduleNameMapper`, add `npm run build:layers`; make 1.1 pass — `utils` holds `ApiError`, `body`, `cors` moved from `src/http`; `database` is an empty index until 1.4. Resolution: `tsconfig` `paths` (source) and `tsconfig.build.json` `paths` (dist), Jest `moduleNameMapper` + `transformIgnorePatterns`, `file:` links for the runtime of `dist/`. `.gitignore` and `eslint.config.mjs` un-ignore `layers/*/nodejs/node_modules/` (the standard v2 path sits under `node_modules`). 90 unit suites, 1028 tests green
- [x] 1.3 Write failing DB tests for `ServiceModel`: role connections, `closeDb()`, pool settings from `DB_POOL_*` — `backend/tests/layers/service-model.db.test.ts`, 5 red first
- [x] 1.4 Implement `ServiceModel` (Sequelize, `dialect: 'postgres'`) in the `database` layer; add `sequelize`, `pg`, `pg-hstore` to the layer package — `layers/database/.../src/service.model.ts`; the model registry is added with group 2; 5 tests green
- [x] 1.5 Write failing tests for `withTenant` and `withPlatform` on Sequelize (tenant value local to the transaction, invalid id refused, rollback on failure); move the existing tests of `src/db/tenant-transaction.test.ts` — `backend/tests/layers/transactions.db.test.ts` (7 tests, red first); the old `pg` tests of `src/db/tenant-transaction*.test.ts` are replaced by it
- [x] 1.6 Implement both helpers in the layer with the `TenantQueryable` shim of design D4; `src/db` re-exports from `database`; the 30 consumers still pass — `layers/database/.../src/{transactions,tenant-id,rows,errors}.ts`; `src/db` re-exports from `database`, `createPool` returns a `ServiceModel` and `TenantPool` is an alias until 3.6; fakes of tests replaced by `test-support/database/model-doubles.ts`; the leak canary keeps a raw `pg` pool (`rawTenantPool`). 599 database tests and the isolation harness green
- [x] 1.7 Update the ESLint driver boundary (design D7) and its test `tests/shared/lint-boundaries.test.ts` — `eslint.config.mjs` `restrictedDrivers`; `src/db` keeps `pg` for the two administrative connections (design D7); 4 new cases in `tests/shared/lint-boundaries.test.ts`
- [x] 1.8 Add `backend/layers/serverless.yml` publishing `cc-suit-admin-layers-${stage}-database` and `-utils`; add a config test; reference the layers from the functions of `serverless.yml` and drop `sequelize` and `pg` from the function package patterns — `layers/serverless.yml`, `layers: ${param:layerArns}` on `api`, `k1Relay`, `provisioningRequeue`, `npm run package:layers`, Dockerfile of the worker carries the layers (design D8); `params.qa.yml` used the key `dev:` and now uses `qa:`; `src/handlers/layers-config.test.ts`. The image was not built (needs network and ECR)

## 2. Models of the platform tables

- [x] 2.1 Write the failing model-versus-changelog test of design D5 (`information_schema.columns`), one `describe` per table group below — `backend/tests/layers/models-follow-changelog.db.test.ts`: names, types, nullability and primary key of every table against `information_schema`; red first (19 tables), and a mutation of one attribute makes it fail
- [x] 2.2 Models and service classes for tenants, change requests, invitations (`init<Name>` + class, standard v2) — `tenant`, `change_request`, `invitation`: `layers/database/.../src/models/*.model.ts` with `init<Name>`, typed attributes and creation attributes, registered in `ServiceModel` (`tenantModel`, …). Attributes keep the column names (snake_case), so the stores can return the same row shapes. Service-class methods are written in group 3 with the store that needs them, not in advance
- [x] 2.3 Models for entitlements, country profiles, support access grants — `country_profile`, `entitlement_definition`, `plan`, `plan_entitlement`, `tenant_entitlement`, `support_access_grant`
- [x] 2.4 Models for audit, outbox events, signing keys, refresh tokens, identity users, sign-in throttle — `platform_audit`, `outbox_event`, `signing_key`, `refresh_token`, `identity_user`, `signin_throttle`, `platform_user`, `platform_user_role`; `seq` of `platform_audit` and `outbox_event` is `GENERATED ALWAYS AS IDENTITY`: `autoIncrement`, optional on create
- [x] 2.5 Models for provisioning (`provisioning_run`, `provisioning_step`, `tenant_database`, fleet migration) — `provisioning_run`, `provisioning_step`, `tenant_database`, `fleet_migration_run`, `fleet_migration_result`. 2.3 to 2.5 were generated from `information_schema` in the same style as 2.2 and checked by the test of 2.1

## 3. Stores move to models (one group per task, suites green after each)

- [x] 3.1 `src/tenants` and `src/country-profiles` — `TransactionUnit` now carries `models` (layer test added); `store.ts` (tenant, change_request) and `catalogue.ts` (country_profile) use `findOne`/`findAll`/`create` with `{ transaction }` and `raw: true`; `greaterThan` helper keeps `sequelize` imports inside the layer; `complete-activation.ts` and `lifecycle.ts` take `TransactionUnit`. Unit 1035 and database 622 tests green on Node 22
- [x] 3.2 `src/entitlements` and `src/support-grants` — `tenant_entitlement` upsert through `upsert`, plan snapshot through `findAll` + `bulkCreate`; version bump through `increment` (the tenant row is locked and its version checked first); grants through `findOne` with `LOCK.UPDATE`, `create`, `update`. `plainRow`/`plainRows` in the layer narrow `raw: true` results
- [x] 3.3 `src/audit`, `src/events` — audit insert with `returning: false` (the tenant role may insert audit rows but not read them); keyset page through `anyOf`/`lessThan` operators of the layer; `event_seq` bump through `update` with `returning`; relay and K1 pull through models. The statement double of tests reads `{ query }` objects too
- [x] 3.4 `src/issuer`, `src/auth`, `src/staff`, `src/tenant-self` — case-insensitive matches through `lowerEquals`; advisory locks through `unit.advisoryLock(key)`; the sign-in counter upsert stays one named statement in the layer (`touchSigninCounter`, design D4); tenant-self reads keep no `where` on purpose (row-level security filters)
- [x] 3.5 `src/provisioning` — runs, steps, fleet migration, tenant database and bootstrap through models; the join of fleet migration became two reads; `COALESCE` and `attempt + 1` through `fn`/`literal`
- [x] 3.6 Delete the `TenantQueryable` shim and the `TenantPool` alias; no `tx.query` is left outside tests — `grep -rn "tx.query" src` is empty. `client.query` remains only in `src/db` and the database step: they are the administrative connections of design D7, not models. `TransactionUnit.query` stays as the layer's own escape hatch

## 4. Review and Update Existing Unit Tests (MANDATORY)

- [x] 4.1 Review every test touched by groups 1 to 3 for names, fakes and fixtures that still speak of `pg` or pools — `TenantQueryable` and `TenantPool` removed; `tenantPool`/`platformPool` renamed to `tenantDb`/`platformDb` and `createPool` to `createServiceModel` (44 files); the audit unit test uses a fake unit with `platformAuditModel.create`; the statement double reads `{ query }` objects

## 5. Run Unit Tests and Verify Database State (MANDATORY)

- [x] 5.1 Run `npm run verify`; capture row counts of the platform tables before and after; report in `reports/2026-12-11-step-5-unit-test-and-db-verification.md` (unit 1035, db 622, isolation 65; row counts equal; the drift gate against sibling repos is the accepted exception)

## 6. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 6.1 Start `npm run dev` over the migrated database and call sign-in, tenant list, tenant create and the K1 pull with curl; record the results in `reports/` — `reports/2026-12-11-step-6-curl-endpoint-testing.md`: 25 calls including create, approve, K1 pull, invitation accept, tenant sign-in and refresh, entitlement edit and its version conflict; all as expected

## 7. E2E Testing with Playwright (MANDATORY if applicable)

- [x] 7.1 Run `npm run e2e` of `frontend/` against the dev server (platform console flows) and record the result in `reports/` — `reports/2026-12-11-step-7-e2e-browser-verification.md`: 22 passed; the teardown script was repointed to `backend/`, and the stale `web/` expectation of a frontend script test was fixed

## 8. Update Technical Documentation (MANDATORY)

- [x] 8.1 Update `CC_SUIT_ADMIN/CLAUDE.md` (layout, commands, database rules), `docs/backend-standards_v2.md` (ADMIN uses PostgreSQL + Sequelize) and `docs/pos-platform/02-technical-architecture.md` if the data-access section changes
