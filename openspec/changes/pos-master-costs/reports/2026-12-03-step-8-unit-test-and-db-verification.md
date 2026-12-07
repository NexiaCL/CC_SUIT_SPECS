# Step 8 Report - Unit Tests and Database Verification

- Date: 2026-12-03
- Change: pos-master-costs (factory job 015-pos-master-costs)
- Agent: cc-maestra-agent (builder)
- Repo and branch: `CC_SUIT_MAESTRA`, `factory/015-pos-master-costs`, worktree `/Users/adrianlogane/Desarrollo/06-ComercialCastro/.factory-worktrees/015-pos-master-costs/CC_SUIT_MAESTRA`
- Environment: Node v22.22.3, PostgreSQL `postgres:16.16-alpine` and PgBouncer in Docker, Liquibase `liquibase/liquibase:4.29.2` (repo compose file). `MAESTRA_DB_PORT=55433 MAESTRA_PGBOUNCER_PORT=56433 COMPOSE_PROJECT_NAME=job015-maestra`. Unit tests with `--maxWorkers=2`, database tests with `--runInBand` (Docker 6 GB, two other jobs running).

## Commands Executed

Targeted, while building (each run after the failing test was seen, then after the implementation):

- `npx jest --ci --selectProjects unit --maxWorkers=2 packages/domain/src/cost`
- `npx jest --ci --selectProjects db --runInBand tests/db/cost-schema tests/isolation`
- `npx jest --ci --selectProjects db --runInBand src/cost/events | src/cost/scope | src/cost/suppliers | src/cost/records | src/http/cost`

Full verification (same steps as `npm run verify`, run one by one so that the two jest invocations carry the required worker limits; script `/tmp/verify015/run.sh`, logs in `/tmp/verify015/`), at commit `18a9c36`:

1. `node scripts/check-node-major.mjs`: exit 0
2. `npm run typecheck`: exit 0
3. `npm run lint` (eslint plus `lint:domain`): exit 0, no warning
4. `npm run check:secrets`: `check-secrets: ok`
5. `npm run check:changelog`: `check-changelog: ok`
6. `npm run check:vectors`: `conformance vectors compatible with the frozen baseline (package version 0.1.0)`
7. `bash scripts/check-shared-drift.sh`: exit 0 with the warning `sibling ../CC_SUIT_ADMIN not found, skipped` and the same for `../CC_SUIT_TENANT_ADMIN` (the siblings are not next to the worktree, so the cross-repo drift comparison did not run; no shared file was edited in this change)
8. `npx jest --ci --selectProjects unit --maxWorkers=2`
9. `npx jest --ci --selectProjects db --runInBand`

After the full run one more test file was added (`src/cost/price-independence.db.test.ts`, commit `ade558f`). The cost related suites were re-run after it (see below).

## Unit Test Results

- Targeted (cost domain library, 4 files): 50 passed, 0 failed (`packages/domain/src/cost`)
- Full unit project: 89 suites passed, 1170 tests passed, 14 skipped (skipped before this change), 0 failed, 43 s
- Full database project: 59 suites passed, 716 tests passed, 0 failed, 712 s
- Re-run after the last commit: unit (`packages/domain/src/cost src/terminal src/http/openapi src/handlers`) 8 suites, 76 tests passed; database (`src/cost src/http/cost tests/db/cost-schema tests/isolation`) 11 suites, 120 tests passed
- Failing-first evidence: the domain tests failed with `Cannot find module './cost-calculation'` before the implementation; the harness run failed with 4 probe failures (`insert-for-other ... failed with 23514/23503, expected 42501`) until the scope triggers were made `AFTER` triggers; the first run of the event tests failed 13 of 31 (synchronous throw before the promise) until the services were made `async`. The schema changesets were written before their schema test file (not strictly test first); the test file was then run against them, and the AFTER trigger fix was driven by a failing test.
- Notes: no flaky test seen. No retry.

## Database State Verification

Baseline = the Docker database after the last `db:reset` and the last full test run (query `/tmp/baseline.sql`, `psql` as `postgres`):

| Item | Pre-test | Post-test |
|---|---|---|
| `supplier_ref` rows | 0 | 0 |
| `variant_supplier` rows | 0 | 0 |
| `cost_record` rows | 0 | 0 |
| `cost_event` rows | 0 | 0 |
| `tenant_cost_setting` rows | 0 | 0 |
| `audit_log` rows with `cost.%` actions | 0 | 0 |
| `tenant_ref` rows | 0 | 0 |
| `databasechangelog` rows | 31 | 31 |
| `databasechangelog` rows with `-cost-` in the id | 5 (0027 to 0031) | 5 |

- State restored: Yes (identical, `diff` of the two outputs is empty). The suites delete their own tenants (foreign keys cascade, `cost_event` allows the cascade only) and the migration suite resets the database.
- Liquibase: `npm run db:migrate` applied the five cost changesets (`Rows affected: 5`); `db:reset` applied all 54 changesets of all contexts. Every changeset has a `--rollback` block. The rollbacks were not executed.

## Traceability (task 7.2): requirement and scenario to test

Abbreviations: `D` = `packages/domain/src/cost/`, `S` = `tests/db/cost-schema.db.test.ts`, `E` = `src/cost/events.db.test.ts`, `Sc` = `src/cost/scope.db.test.ts`, `Su` = `src/cost/suppliers.db.test.ts`, `R` = `src/cost/records.db.test.ts`, `A` = `src/http/cost/api.db.test.ts`, `I` = `src/http/cost/isolation.db.test.ts`, `H` = `tests/isolation/maestra-harness.isolation.test.ts`, `V` = `src/terminal/visibility-registry.test.ts`, `P` = `src/cost/price-independence.db.test.ts`, `O` = `src/http/openapi.test.ts`.

### cost-calculation

| Requirement and scenario | Test |
|---|---|
| CR-1: box of 12 at 7,000 gives 583.333333, 12 x = 6,999.999996, no residual stored | D `cost-calculation.test.ts` (receiptCostPerBase, "keeps no residual"), vector `CR1-BOX-12` |
| CR-1: tomato box 7,200, butter per kg, block of 10 kg | D `cost-calculation.test.ts` (it.each), vectors `CR1-TOMATO-BOX`, `CR1-BUTTER-KG`, `CR1-BLOCK-10` |
| CR-1: zero base quantity, negative price | D `cost-calculation.test.ts`, vectors `CR1-ZERO-QUANTITY`, `CR1-NEGATIVE-PRICE` |
| CR-2: last cost of a later event wins | E "moves the last cost on a later event and keeps the last cost of a later event (CR-2)" |
| CR-3: butter receipt (E1), tomato receipt, Mexico butter | D `cost-calculation.test.ts` (computeWeightedAverage it.each), vectors `CR3-*`. The numerator 348,000 and denominator 65.000 are not exposed by the function; they are checked only through the exact result 5,353.846154 and the "exact intermediates" test |
| CR-3: one rounding only | D "uses exact intermediates", "rounds half up once at the end" |
| CR-4: on hand zero, on hand negative | D `cost-calculation.test.ts`, vectors `CR4-*` |
| CR-5, CR-6: sale of 12 portions, count difference | D `issues-do-not-change-cost.test.ts` (export list has no issue function, average and last unchanged) |
| CR-9: 250 g from the average, from the receipt cost, pack of 6, tomato box and pack | D `cost-calculation.test.ts` (costPerPresentation), vectors `CR9-*`; R "derives the cost of each presentation from the average", "uses the last cost when no average exists"; A "records a MANUAL event, reads..." |
| Decimal arithmetic only, float contamination | D `purity-lint.test.ts` (float literal, Number, parseFloat, Math reported); A "requires costs as strings and refuses a JSON number..." |

### cost-records

| Requirement and scenario | Test |
|---|---|
| Cost record created by a manual event, no quantity column | E "creates the cost record and one event, and the record holds no quantity"; S "holds no quantity column on the cost record (D1)" |
| Unsupported cost method FIFO, STANDARD | E rejection paths (FIFO, STANDARD, message); A error cases |
| Scope id must be a store of the tenant | E "unknown store"; S "rejects a scope type or id that does not fit the tenant" |
| Update of a cost event is rejected, delete is rejected | S "rejects an UPDATE and a DELETE of a cost event for the application role (42501), the owner and the superuser (55000)", `H` (append-only probes on `cost_event`) |
| RECEIPT is reserved | E "RECEIPT type", message check; A error cases (422) |
| Manual cost without permission | E "no permission" (no row, no audit entry); A "401 ... 403" |
| Manual cost without reason | E "empty reason", "names the reason field"; A error cases |
| Every manual change writes an audit entry | E "calls the port once per accepted event with before 5,200, after 5,600, actor, reason and correlation id", "stores the entry for real in audit_log", "a failing port leaves no cost row"; A "records a MANUAL event ... audits it" |
| Import event records its source | E "records the batch reference and audits source IMPORT with actor type ADAPTER", "requires a batch reference and a service actor" |
| Correct a wrong manual cost | E "adds a new row, leaves the original byte-identical and sets the record to the right value", "leaves the record alone when the corrected event is older"; A "corrects an event with a new row" |
| Correction of an event of another tenant | E "requires the corrected event and answers as if it does not exist for another tenant" |
| Negative cost rejected, zero cost accepted | E "negative cost", "accepts a zero cost"; S "rejects a negative cost on the record and the event (23514, V12)"; A error cases |
| Price change leaves cost unchanged (CR-8) | P both tests (price entry and list changes write no cost row; a cost event writes no price row); E "keeps the cost services free of any import from the price services" |
| Cost write adds no feed entry | E "reports no cost entity to the mutation observer", "moves the tenant counter only by the row versions of the two cost rows and, when a change_feed table exists, adds no cost entry to it" (the `change_feed` table does not exist yet: the check is a no-op until increment 1.7) |
| Registry flags cost entities | V "flags cost_record, cost_event, supplier_ref, variant_supplier, tenant_cost_setting as not terminal-visible" |
| Cross-tenant read | R "returns an empty list ... NOT_FOUND for an unknown or foreign variant"; A "answers 404 for a variant of another tenant"; I sweep; S "tenant A reads no row of tenant B" |
| Cross-tenant reference | S "refuses a cross-tenant composite foreign key in cost_event (23503)"; `H` insert-for-other probes |
| Missing tenant context | S isolation `it.each` ("no tenant means no rows"), `H` |

### costing-scope

| Requirement and scenario | Test |
|---|---|
| Default scope | Sc "defaults to STORE for a tenant without a setting row"; S "defaults to STORE and accepts only STORE and TENANT"; A "reads the default" |
| Store scope keeps one record per store | Sc "keeps one cost record per store when the scope is STORE" |
| Tenant scope keeps one record per tenant | Sc "keeps one cost record per tenant when the scope is TENANT" |
| Event scope must match the setting | Sc "rejects an event whose scope type differs from the setting, in both directions"; S "lets a TENANT record in only after the setting says TENANT" |
| Change before any cost exists, audited | Sc "accepts a scope change before any cost exists and audits it"; A "reads the default, changes it..." |
| Change after costs exist | Sc "rejects a scope change after a cost record exists, names the migration and keeps the setting"; S "refuses a scope change once a record exists (55000)", "refuses a first TENANT row once a STORE record exists" |
| Setting is tenant-isolated | Sc "does not touch the scope of another tenant"; S isolation (`tenant_cost_setting`); `H` |

### supplier-reference

| Requirement and scenario | Test |
|---|---|
| Create a supplier reference | Su "creates a supplier reference, active, and audits it"; A "creates a supplier, links it..." |
| Duplicate code in one tenant | Su "rejects a duplicate code in one tenant"; S "keeps the supplier code unique per tenant (23505)" |
| Same code in two tenants | Su "accepts the same code in two tenants and does not reveal the other one" |
| No purchase endpoints | A "has no route for stock, purchase orders, goods receipts, payments, RECEIPT events or DELETE"; `O` "documents exactly the routes the API registers" (cost.v1.yaml has no such path) |
| Link with a purchase presentation (tomato, 600.000000, not stored) | Su "links TOM-D to Foods B with presentation T12 at 7,200 and computes 600.000000 without storing it" |
| Presentation of another variant | Su "rejects a presentation of another variant..."; S "refuses a purchase presentation of another variant or tenant" |
| Duplicate link | Su same test (`LINK_EXISTS`); S "allows one preferred active link per variant and refuses a second" (unique key) |
| Negative purchase price | Su same test (`NEGATIVE_COST`); S (23514) |
| Preferred supplier changes | Su "leaves exactly one preferred link when the preferred supplier changes", "creating a new preferred link clears the previous one", "rolls the change back when the audit port fails" |
| Database blocks two preferred links | S "allows one preferred active link per variant and refuses a second (23505)" |
| Preferred supplier does not change cost | Su "... and changes no cost row" |
| Retire a referenced supplier | Su "retires a supplier that a cost event references and the event still resolves it", "offers no delete" |
| Registry flag | V (same test as above) |
| Cross-tenant supplier read | Su "accepts the same code in two tenants...", A "answers 404 to another tenant for a supplier and a link", I sweep, S isolation |

Not covered by an automated test: the Liquibase `--rollback` blocks were not run; the shared drift check could not compare siblings (not present).

## Outcome
- Step 8 status: PASS
- Blocking issues: none
