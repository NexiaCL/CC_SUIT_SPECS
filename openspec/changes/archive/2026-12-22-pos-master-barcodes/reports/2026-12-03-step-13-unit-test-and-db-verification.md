# Step 13 Report - Unit Tests and Database Verification

- Date: 2026-12-03
- Change: pos-master-barcodes
- Agent: cc-maestra-agent (factory job 011-pos-master-barcodes)
- Worktree: `.factory-worktrees/011-pos-master-barcodes/CC_SUIT_MAESTRA`, branch `factory/011-pos-master-barcodes`

## Commands Executed

Environment: Node v22.22.3, `MAESTRA_DB_PORT=55433 MAESTRA_PGBOUNCER_PORT=56433 COMPOSE_PROJECT_NAME=job011-maestra`. Jest ran with `--maxWorkers=2` (unit) and `--runInBand` (db) because of the 6 GB Docker limit and one other job running.

- `git merge main` (price engine, job 012): conflicts in `eslint.domain.config.mjs`, `packages/domain` (`decimal.ts`, `index.ts`, README, rounding test), `serverless.yml`, `src/auth/permissions.ts`, `src/http/create-api.ts`, `src/http/openapi.test.ts`, `tests/isolation/maestra-registry.ts` resolved keeping both sides. Barcode changesets renumbered `0015`-`0019` to `0020`-`0024` (price uses `0015`-`0019`).
- `docker rm -f` of leftover `job011-maestra-*` containers and volume, then `npm run db:up`, `npm run db:migrate`
- `npm run typecheck`, `npm run lint` (ESLint and `lint:domain`), `npm run check:secrets`, `npm run check:changelog`, `npm run check:vectors`, `bash scripts/check-shared-drift.sh`
- Targeted: `npx jest --selectProjects unit --testPathPattern barcode/` (domain barcode tests, conformance runner, purity lint)
- Targeted: `npx jest --selectProjects db --runInBand --testPathPattern "src/barcodes|src/http/barcodes|tests/db/barcode-schema"`
- Full: `npx jest --selectProjects unit --maxWorkers=2` and `npx jest --selectProjects db --runInBand`
- Migration proof (9.9): `npm run db:migrate` a second time, then `rollback-count 5` with the Liquibase image and `npm run db:migrate` again
- `openspec validate pos-master-barcodes` (in `CC_SUIT_SPECS`): valid

## Unit Test Results

- Static checks: typecheck, ESLint, `lint:domain`, secrets, changelog, vectors ("compatible with the frozen baseline (package version 0.1.0)") passed. `check-shared-drift` warned that the siblings `CC_SUIT_ADMIN` and `CC_SUIT_TENANT_ADMIN` are not next to the worktree (skipped).
- Targeted domain barcode tests and vectors: all passed (types, GTIN, UPC-E with and without the rule flag, prefix, scale, resolve, vectors, purity lint).
- Targeted db tests (`src/barcodes`, `src/http/barcodes`): 57 passed in the run after the audit assertions were added.
- Full unit project: 73 suites, 968 passed, 0 failed, 14 skipped, 101 s (the 14 skipped are the K1 and K3 provider contract checks that need the sibling repositories).
- Full db project: 45 suites, 533 passed, 0 failed, 0 skipped, 534 s.
- Notes: a first full db run after the merge failed in `src/http/catalogue/api.db.test.ts` (route count 30 against 43), `src/http/catalogue/isolation.db.test.ts` (no seeded id for `/v1/barcodes/:id`) and `tests/isolation/maestra-harness.isolation.test.ts` (`barcode_prefix_rule` not allowlisted: my edit was lost when the registry conflict was resolved). Fixed: `isBarcodeRoute` (in `test-support/openapi-barcodes.ts`) excludes barcode routes from the catalogue sweeps next to `isPriceRoute`, and the allowlist entry was restored. One combined targeted db run showed the harness suite failing when run next to other suites in one invocation; run alone it passed, and the full run passed (no retry needed there).

## Database State Verification

- Pre-test baseline (freshly migrated database): `barcode` 0, `barcode_scale_pattern` 0, `tenant_barcode_setting` 0, `barcode_prefix_rule` 18, `presentation` 0, `DATABASECHANGELOG` 24.
- Post-test validation (after the full unit and db runs): `barcode` 0, `barcode_scale_pattern` 0, `tenant_barcode_setting` 0, `barcode_prefix_rule` 18, `presentation` 0, `tenant_ref` 0, `DATABASECHANGELOG` 24.
- Migration proof: second `update` run 0 changesets, 24 previously run. `rollback-count 5` removed the five barcode changesets (tables `barcode`, `barcode_scale_pattern`, `tenant_barcode_setting`, `barcode_prefix_rule` gone, `DATABASECHANGELOG` 19, price tables kept), `update` ran 5 again (24, 18 prefix rows, the seed is idempotent).
- State restored: Yes (the tests remove their tenants and the foreign keys cascade). The curl run used its own dump and restore (report of step 14).

## Review of existing tests (tasks 12.1 to 12.3)

Reviewed and changed:

- `tests/isolation/maestra-registry.ts`: barcode registrations kept next to the price ones (kind numbers 8 and 9 for barcode, 20 to 24 for price), allowlist entry for `barcode_prefix_rule`.
- `src/http/catalogue/api.db.test.ts`, `src/http/catalogue/isolation.db.test.ts`: barcode routes are not catalogue routes.
- `src/http/openapi.test.ts`: 32 routes of `master.v1.yaml`, 13 of `barcodes.v1.yaml` (merged into the master document for the contract), 19 of `price.v1.yaml`.
- `src/barcodes/replica.db.test.ts`, `src/http/barcodes/api.db.test.ts`: the diagnostic now uses the real price port, so a tenant without prices answers `NO_PRICE`. The equivalence test uses `priceCheck: 'SKIP'`.
- `packages/domain/src/barcode/gtin.test.ts`, `resolve.test.ts`: eight-digit UPC-E only with the rule flag.
- Not affected: the migration order does not matter to any test (each test runs on the migrated schema), and the lint rule of 2.5 does not flag existing library code (`lint:domain` passes).

## Traceability: acceptance tests of increment 1.3 (roadmap section 5.1)

| Acceptance statement | Test file and test name |
|---|---|
| Second active barcode with the same namespace and normalised code in one tenant is rejected (V8, BC-1) | `tests/db/barcode-schema.db.test.ts` "rejects a second active row of one code and tenant (23505), allows it in another tenant"; `src/barcodes/barcodes.db.test.ts` "conflicts for another presentation and names the owner (BC-3)" |
| The same code in two tenants is accepted | `src/barcodes/barcodes.db.test.ts` "accepts the same code in two tenants and keeps the conflict body free of the other tenant" |
| A UPC-E string expands to its UPC-A and resolves to the same presentation | `packages/domain/conformance/barcode.vectors.json` RES-UPC-E and RES-UPC-A-OF-UPC-E, run by `resolve.test.ts` "vector %s" (steps 2 to 4) |
| EAN-13 with a wrong check digit: `BAD_CHECK_DIGIT` under `STRICT`, a flag under `WARN` | vectors RES-CHECK-STRICT-BAD and RES-CHECK-WARN, `resolve.test.ts` "makes no lookup under STRICT with a bad digit" |
| Scale string 2000123012506 gives item 00123 and 1.250 kg | vector RES-SCALE-WEIGHT; `src/barcodes/resolution-price.db.test.ts` "prices the weight label 2000123012506 at 1.250 kg: line amount 7,488" |
| Price-pattern example gives 0.499 kg and the embedded total | vector RES-SCALE-PRICE; `src/barcodes/resolution-price.db.test.ts` "derives 0.499 kg from the price label 2100123029907 and finds the engine amount 2,989" |
| An exact registered code that starts with the scale prefix is found before the pattern | vector RES-EXACT-BEFORE-PATTERN; `resolve.test.ts` "reads no pattern when an exact code matched" |
| A retired code returns `RETIRED_CODE` | vectors RES-RETIRED, RES-RETIRED-MOST-RECENT, RES-ACTIVE-WINS-OVER-RETIRED |
| An unknown code returns `UNKNOWN_CODE` and emits one unknown-code event | vector RES-UNKNOWN-CODE; `resolve.test.ts` "keeps the scanned string in the event, with the scanner affixes removed" |
| Resolution runs with no network access | `resolve.test.ts` "touches no network or file system global"; `packages/domain/src/barcode/purity-lint.test.ts` |
| Prerequisite: GS1 rules verified (OQ-D4-16) | `reports/2026-12-03-gs1-verification.md`, source `S-GS1-01` in `docs/pos-platform/sources.md` |

## Outcome

- Step 13 status: PASS
- Blocking issues: none. See the final report of the job for open items (UNCONFIRMED GS1 rules kept off, price-engine and tenant settings interplay, K1 and K3 provider checks skipped).
