# Step 23 Report - Unit Tests and Database Verification

- Date: 2026-12-03
- Change: pos-master-catalog-core
- Agent: cc-maestra-agent (Software Factory job 008-pos-master-catalog-core)
- Repository: CC_SUIT_MAESTRA, worktree `.factory-worktrees/008-pos-master-catalog-core/CC_SUIT_MAESTRA`, branch `factory/008-pos-master-catalog-core`
- Environment: macOS, Node 22.22.3, Docker Compose project `job008-maestra`, PostgreSQL 16.16 on port 55433, PgBouncer on 56433, Liquibase 4.29.2 (container)

## Commands Executed

- `npm run db:up && npm run db:migrate` (reused the `job008-maestra` containers left by the interrupted run)
- Baseline and post-test state: a read-only script running `select count(*)` on every `public` table, plus `pg_roles` for the `maestra_*` roles, through `docker exec job008-maestra-db-1 psql -U postgres`
- `npm run verify` (node major check, typecheck, lint, lint:domain, check:secrets, check:changelog, check:vectors, shared drift check, test:unit, test:db)
- `npm --prefix packages/domain test` and `npm run check:vectors` (library and vectors)
- `CC_SUIT_ADMIN_CONTRACTS=<primary CC_SUIT_ADMIN checkout>/contracts npx jest --selectProjects unit` (re-run of the unit project with the K1 provider examples present)
- `npx jest --selectProjects db --runInBand src/catalogue src/http/catalogue src/profiles src/units src/cli tests/db/catalogue-schema tests/db/platform-reference` (targeted)
- `docker compose --profile migrate run --rm -T liquibase rollback-count --count=10`, then `npm run db:migrate`
- `npm run db:reset`, then `npm run profile:load` with the CL and MX fixtures, a second CL run and a conflicting CL file

## Unit Test Results

- Library (`npm --prefix packages/domain test`): 6 suites, 103 tests passed, 0 failed. This includes `vectors.test.ts` (Node runtime) and `second-environment.test.ts`, which runs the 59 conformance vectors of `conformance/unit-conversion.v1.json` in a bare `node:vm` context with no `process`, `Buffer`, timers or `require` (the second environment of task 4.13). Both environments give the same outcomes.
- `npm run check:vectors`: `conformance vectors compatible with the frozen baseline (package version 0.1.0)`.
- Unit project inside `npm run verify`: 48 suites passed; 532 tests passed, 4 skipped, 0 failed; 59.0 s. The 4 skipped tests are the K1 provider examples, skipped because the worktree folder has no sibling `CC_SUIT_ADMIN`. Re-run with `CC_SUIT_ADMIN_CONTRACTS` pointing at the primary checkout: 48 suites, 536 passed, 0 skipped, 31.9 s.
- Targeted integration tests (13 suites of the changed modules): 151 passed, 0 failed, 116.9 s.
- Full database project inside `npm run verify`: 34 suites, 313 tests passed, 0 failed, 381.8 s. It includes the structural schema check (`tests/db/catalogue-schema.db.test.ts` runs `assertTenantTableRules` on the whole `public` schema; `tests/db/tenant-table-rules.db.test.ts`), the isolation harness (`tests/isolation/maestra-harness.isolation.test.ts`), the HTTP isolation sweep (`src/http/catalogue/isolation.db.test.ts`) and the pooler tests.
- `npm run verify` total: exit code 0, 9 min 20 s wall time (the host load average was above 20 during the run because of parallel jobs).
- Notes: `check-shared-drift` printed `warning: sibling ../CC_SUIT_ADMIN not found, skipped` and the same for `CC_SUIT_TENANT_ADMIN`, because the factory worktree has no sibling repositories. No flaky test, no retry.

## Database State Verification

- Pre-test baseline (after `db:migrate`):
  - attribute_definition: 0
  - country_profile: 0
  - country_profile_load: 0
  - databasechangelog: 14
  - presentation: 0
  - processed_event: 0
  - product: 0
  - product_category: 0
  - product_tax_assignment: 0
  - rejected_event: 0
  - store_ref: 0
  - tax_category: 0
  - tax_rate: 0
  - tenant_change_counter: 0
  - tenant_ref: 0
  - unit_of_measure: 0
  - unit_of_measure_template: 5
  - variant: 0
  - roles: maestra_app(bypassrls=false,super=false) maestra_consumer(bypassrls=false,super=false) maestra_loader(bypassrls=false,super=false) maestra_migrator(bypassrls=false,super=false)
- Post-test validation (after `npm run verify`): identical to the baseline (`diff` empty). After the targeted run: identical again. The tests clean up by tenant id.
- Liquibase rollback of this change (changelogs `0005` to `0014`; the tasks call them 010 to 060, 011 and 012, the repository numbers changelogs gapless as `NNNN-slug.sql` per its `check:changelog` convention, so `0005-platform-reference` = 010, `0006-country-profile-load` = 011, `0007-unit-template-data` = 012, `0008-unit-of-measure` = 020, `0009-product-category` = 030, `0010-attribute-definition` = 040, `0011-product` = 050, `0012-variant` = 051, `0013-presentation` = 052, `0014-product-tax-assignment` = 060):

```text
$ docker compose --profile migrate run --rm -T liquibase rollback-count --count=10
Rolling Back Changeset: changelog/changes/0014-product-tax-assignment.sql::0014-product-tax-assignment::maestra
Rolling Back Changeset: changelog/changes/0013-presentation.sql::0013-presentation::maestra
Rolling Back Changeset: changelog/changes/0012-variant.sql::0012-variant::maestra
Rolling Back Changeset: changelog/changes/0011-product.sql::0011-product::maestra
Rolling Back Changeset: changelog/changes/0010-attribute-definition.sql::0010-attribute-definition::maestra
Rolling Back Changeset: changelog/changes/0009-product-category.sql::0009-product-category::maestra
Rolling Back Changeset: changelog/changes/0008-unit-of-measure.sql::0008-unit-of-measure::maestra
Rolling Back Changeset: changelog/changes/0007-unit-template-data.sql::0007-unit-template-data::maestra
Rolling Back Changeset: changelog/changes/0006-country-profile-load.sql::0006-country-profile-load::maestra
Rolling Back Changeset: changelog/changes/0005-platform-reference.sql::0005-platform-reference::maestra
Liquibase command 'rollback-count' was executed successfully.
--- after rollback
databasechangelog,databasechangeloglock,processed_event,rejected_event,store_ref,tenant_change_counter,tenant_ref
4
maestra_migrator,maestra_app,maestra_consumer,maestra_loader
$ npm run db:migrate
Run:                         10
Previously run:               4
Filtered out:                 3
Context mismatch:             3
Liquibase command 'update' was executed successfully.
--- after re-apply
14
attribute_definition,country_profile,country_profile_load,databasechangelog,databasechangeloglock,presentation,processed_event,product,product_category,product_tax_assignment,rejected_event,store_ref,tax_category,tax_rate,tenant_change_counter,tenant_ref,unit_of_measure,unit_of_measure_template,variant
5
```

  The rollback removes every table of this change and keeps the four tables of earlier changes; the re-apply restores 14 changesets and the 5 template units. The `maestra_loader` role stays after the rollback because it is created by the per-repository bootstrap (`docker/initdb`), as task 5.5 requires, not by a changelog.

- Empty database: `npm run db:reset` dropped and recreated `cc_maestra` and applied 14 changesets. Loader run on it:

```text
$ npm run db:reset
Run:                         14
Liquibase command 'update' was executed successfully.
--- empty database after apply
country_profile: 0
tax_category: 0
tax_rate: 0
country_profile_load: 0
unit_of_measure_template: 5
$ npm run profile:load -- --file test/fixtures/country-profiles/CL-v1.json --dry-run
outcome: WOULD_LOAD (dry run, nothing written)
file: CL-v1.json
profile: CL version 1
checksum: 2058ce148d8c493c9bd728a305ab9d7d00c9d5ec28e249bed15b61d3490fc90f
rows: profiles 1, categories 2, rates 1
exit=0
country_profile_load rows: 0
$ npm run profile:load -- --file test/fixtures/country-profiles/CL-v1.json
outcome: LOADED
file: CL-v1.json
profile: CL version 1
checksum: 2058ce148d8c493c9bd728a305ab9d7d00c9d5ec28e249bed15b61d3490fc90f
rows: profiles 1, categories 2, rates 1
exit=0
$ (second run) npm run profile:load -- --file test/fixtures/country-profiles/CL-v1.json
outcome: UNCHANGED
file: CL-v1.json
profile: CL version 1
checksum: 2058ce148d8c493c9bd728a305ab9d7d00c9d5ec28e249bed15b61d3490fc90f
rows: profiles 0, categories 0, rates 0
exit=0
$ npm run profile:load -- --file test/fixtures/country-profiles/MX-v1.json
outcome: LOADED
file: MX-v1.json
profile: MX version 1
checksum: e9921f46065784ed83c42fba5a5cae42fd1e54451f7fa37a8a8eb7d6b00d5506
rows: profiles 1, categories 1, rates 1
exit=0
$ npm run profile:load -- --file /tmp/CL-v1-conflict.json --dry-run
outcome: REJECTED (dry run, nothing written)
file: CL-v1-conflict.json
profile: CL version 1
checksum: 83290e748655d0fdc48f175f0d2bef22e1330d4b0b1fbc70402bdd63a2dc01bc
rows: profiles 0, categories 0, rates 0
finding: PROFILE_VERSION_CONFLICT: version 1 of CL is loaded with different content; a loaded version is immutable
exit=1
$ npm run profile:load -- --file /tmp/CL-v1-conflict.json
outcome: REJECTED
file: CL-v1-conflict.json
profile: CL version 1
checksum: 83290e748655d0fdc48f175f0d2bef22e1330d4b0b1fbc70402bdd63a2dc01bc
rows: profiles 0, categories 0, rates 0
finding: PROFILE_VERSION_CONFLICT: version 1 of CL is loaded with different content; a loaded version is immutable
exit=1
--- state
country_profile: 2
tax_category: 3
tax_rate: 2
CL|1|LOADED|adrianlogane
CL|1|UNCHANGED|adrianlogane
MX|1|LOADED|adrianlogane
CL|1|REJECTED|adrianlogane
CL|STANDARD|0.190000|2020-01-01 00:00:00+00
MX|STANDARD|0.160000|2020-01-01 00:00:00+00
```

  `CL-v1-conflict.json` is a copy of `CL-v1.json` with the `STANDARD` rate changed from "0.190000" to "0.180000" (same profile code and version). After that run the database was reset again (`npm run db:reset`) and its state compared with the baseline: identical.

- State restored: Yes
- Restoration actions: `npm run db:reset` after the loader checks (the profile tables and the load log are append-only, so a reset is the only way back to the baseline with no profile rows).

## Outcome

- Step 23 status: PASS
- Blocking issues: none
