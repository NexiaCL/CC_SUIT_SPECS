# Step 12 Report - Unit Tests and Database Verification

- Date: 2026-12-03
- Change: pos-master-price-engine
- Agent: cc-maestra-agent (factory job 012-pos-master-price-engine)
- Worktree: `.factory-worktrees/012-pos-master-price-engine/CC_SUIT_MAESTRA`, branch `factory/012-pos-master-price-engine`

## Commands Executed

Environment for every command: Node v22.22.3, `MAESTRA_DB_PORT=55443 MAESTRA_PGBOUNCER_PORT=56443 COMPOSE_PROJECT_NAME=job012-maestra`.
Jest ran with `--maxWorkers=2` (unit) or `--runInBand` (db, one worker) because of the 6 GB Docker limit.

- `npm run db:up` then `npm run db:migrate` (19 changesets run, 3 filtered by context)
- `node scripts/check-node-major.mjs && npm run typecheck && npm run lint && npm run check:secrets && npm run check:changelog && npm run check:vectors && bash scripts/check-shared-drift.sh` (the static part of `npm run verify`)
- Targeted: `npx jest --selectProjects unit --maxWorkers=2 packages/domain/src/pricing packages/domain/src/decimal-rounding`
- Targeted: `npx jest --selectProjects db --runInBand src/pricing src/http/pricing tests/db/price-schema`
- Full: `npx jest --selectProjects unit --maxWorkers=2` and `npx jest --selectProjects db --runInBand` (the test part of `npm run verify`)

## Unit Test Results

- Static checks: all passed (typecheck, ESLint including `lint:domain`, secrets, changelog, vectors "compatible with the frozen baseline (package version 0.1.0)"). `check-shared-drift` warned that the sibling repos are absent from the worktree folder and skipped the comparison.
- Targeted domain pricing tests (B9.2 table, steps, totals, Mexico and property test, purity, static, vectors, three-build runner): 12 suites, 171 passed, 0 failed, 0 skipped, 4.7 s.
- Targeted service, repository, schema, handler, contract and isolation tests: 6 suites, 108 passed, 0 failed, 0 skipped, 60.8 s.
- Full unit project: 65 suites, 752 passed, 0 failed, 14 skipped, 30.6 s.
- Full db project (integration against PostgreSQL in Docker, real roles, PgBouncer where the tests require it): 40 suites, 421 passed, 0 failed, 0 skipped, 5 min 13.6 s.
- Notes: the 14 skipped unit tests are the K1 and K3 provider contract checks, which need the sibling repositories `CC_SUIT_ADMIN` and `CC_SUIT_TENANT_ADMIN` next to the checkout (absent in a factory worktree). They are not price tests.
- The first full db run of this session failed 3 tests in `src/http/catalogue/api.db.test.ts` and `src/http/catalogue/isolation.db.test.ts`: those increment 1.2 tests counted every router route and so broke when the price routes were added. Fixed in commit 4263a19 (see section 11 below). No retries, no flaky tests.

## Database State Verification

- Pre-test baseline (freshly migrated database, before the test runs):
  - `customer_segment`: 0, `price_list`: 0, `price_list_assignment`: 0, `price_entry`: 0, `price_override`: 0
  - `presentation`: 0, `tenant_ref`: 0
  - `DATABASECHANGELOG`: 19
- Post-test validation (after the full unit and db runs):
  - `customer_segment`: 0, `price_list`: 0, `price_list_assignment`: 0, `price_entry`: 0, `price_override`: 0
  - `presentation`: 0, `tenant_ref`: 0
  - `DATABASECHANGELOG`: 19
- State restored: Yes (no residue: the tests remove their tenants, and the foreign keys cascade to the price tables).
- Restoration actions (if any): none needed.

## Liquibase changesets of this change

`db/changelog/changes/0015-price-customer-segment.sql`, `0016-price-list.sql`, `0017-price-list-assignment.sql`,
`0018-price-entry.sql`, `0019-price-override.sql` (changeset ids carry the `price-` prefix, author `maestra`).

## Section 11: reviewed and changed tests of increments 1.0 to 1.3

| File | Reviewed for | Change |
|---|---|---|
| `src/http/catalogue/api.db.test.ts` | route count of the catalogue API | Counts catalogue routes only: excludes routes declared in `openapi/price.v1.yaml` (`isPriceRoute`). Commit 4263a19 |
| `src/http/catalogue/isolation.db.test.ts` | generated cross-tenant sweep over id routes | Sweeps catalogue routes only. The price routes have their own sweep. Commit 4263a19 |
| `src/http/pricing/isolation.db.test.ts` | new | Generated sweep: every price route with a path parameter answers 404 to tenant B with tenant A ids and changes nothing; the route list must equal the parameter paths of `openapi/price.v1.yaml`. Commit 4263a19 |
| `test-support/price-openapi.ts` | shared helper | `toOpenApiPath`, `isPriceRoute`. Commit 4263a19 |
| `src/http/openapi.test.ts` | router versus OpenAPI documents | Extended earlier in this change to check the price fragment too |
| `tests/isolation/maestra-registry.ts` | RLS harness registry | Registers the five price tables (earlier commit of this change) |
| `eslint.domain.config.mjs` | lint rules of the domain library | `no-restricted-imports` and clock and float rules for `packages/domain/src/pricing/` (earlier commit) |
| `tests/db/migrations.db.test.ts`, `tests/db/tenant-table-rules.db.test.ts`, `tests/db/roles.db.test.ts` | migration order, tenant column rules, roles | Reviewed, pass unchanged with changesets 0015 to 0019 |
| `packages/domain/src/purity.test.ts`, `second-environment.test.ts`, `vector-compatibility.test.ts` | domain purity and vectors of 1.2 | Reviewed, pass unchanged |
| `src/catalogue/presentations.db.test.ts`, `tests/db/store-ref.db.test.ts`, `src/profiles/load-profile.db.test.ts` | `presentation`, `store_ref`, `country_profile` | Reviewed, pass unchanged (the price tables only reference them) |
| `src/pricing/entries-overrides-quote.db.test.ts` | task 11.2 | "prices barcode weight and price labels through the real port adapter on the PostgreSQL snapshot (task 11.2)": 7,488 for 1.250 and 2,989 for 0.499 of `CHE-D-KG` |

Task 11.2 is only partly possible in this branch: the barcode resolution code and its `PRICE_STUB` tests
(`packages/domain/src/barcode/scale.test.ts`) live on `factory/011-pos-master-barcodes`, which is not merged into
this branch or `main`. The real adapter is proven on the PostgreSQL snapshot with the two label amounts. Wiring it
into one barcode resolution integration test has to happen when both branches are merged. The two `PriceQuotePort`
shapes are structurally identical (`quote(presentationId, quantity): { unitPrice, lineAmount } | null`).

## Traceability: acceptance tests of increment 1.4 (`docs/pos-platform/04-roadmap.md` section 5.1)

| Acceptance test | Test file | Test name |
|---|---|---|
| The worked example of B9.2 becomes a table-driven test and each step passes | `packages/domain/src/pricing/b92.test.ts` | `worked example B9.2 (task 7.1)` › `case N step 2..7` (30 rows) and `records the identifiers of case 2 (step 10)` |
| A terminal-scoped list outranks a store list outranks the tenant list | `packages/domain/src/pricing/steps-1-3.test.ts` | `step 2: candidate lists` › `terminal outranks store outranks tenant, base price 1650` |
| A segment list outranks the store list (OQ-D4-17 default) | `packages/domain/src/pricing/steps-1-3.test.ts` | `segment outranks store (OQ-D4-17 default)` |
| A locked tenant assignment makes only that list a candidate | `packages/domain/src/pricing/steps-1-3.test.ts` | `a locked tenant assignment leaves only the locked list`; API: `src/http/pricing/api.db.test.ts` `assigns, lists by scope, locks, rejects a lower scope with 409 and retires` |
| A missing price in the first list falls through to the next | `packages/domain/src/pricing/steps-1-3.test.ts` | `falls through a list without an entry`, `skips a list that has only a higher tier` |
| A quantity tier of 6 units applies at 6 and not at 5 | `packages/domain/src/pricing/steps-1-3.test.ts` | `quantity 5 uses the tier price 1690, line amount 8450 before override` and `quantity 6 uses the tier price 1590, line amount 9540 before override` |
| An override replaces the base price and two overrides never stack | `packages/domain/src/pricing/steps-4-7.test.ts` | `the more specific scope wins and nothing stacks (1,500, not 1,350 and not 1,611)` |
| An inclusive price rounds the gross first and derives net and tax | `packages/domain/src/pricing/steps-4-7.test.ts` | `inclusive: gross is the paid amount, net 1,320 and tax 251`, `rounds at LINE once: 9,423, not 9,426` |
| Line and document rounding give the results of the profile | `packages/domain/src/pricing/totals.test.ts` | `inclusive: LINE gives 3,142 / 2,640 / 502 and DOCUMENT 3,141 / 2,639 / 502`, `exclusive: LINE gives 3,490 / 664 / 4,154 and DOCUMENT 3,490 / 663 / 4,153` |
| Same output in the cloud, branch-server and terminal builds (conformance vectors) | `packages/domain/src/pricing/bundles.test.ts`, `vectors.test.ts` | `three builds agree on the price vectors (task 7.5)` › `the branch-server bundle passes every vector with the same text as the source`, `the browser-target bundle passes every vector in a context without Node globals` |
| A price list with a currency different from the country profile is rejected (V6) | `src/pricing/lists.db.test.ts` | `rejects a currency different from the profile (V6) and an unknown profile` |
| A tenant default list that misses a sellable presentation fails publish (V7) | `src/pricing/lists.db.test.ts` | `publish (task 9.7)` › `blocks a default list that misses a sellable presentation and lists it, then publishes when complete` |
| A future-dated version is not used before its `valid_from` | `packages/domain/src/pricing/steps-1-3.test.ts` | `versions in force` › `does not use a future-dated version before its valid_from` |

## Outcome

- Step 12 status: PASS
- Blocking issues: none for this step. Task 11.2 is partial (see section 11).
