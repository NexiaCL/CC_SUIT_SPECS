# Step 6 Report - Unit Tests and Database State Verification

- Date: 2026-12-03
- Change: pos-master-audit
- Agent: cc-maestra-agent (factory job 013-pos-master-audit)
- Worktree: `.factory-worktrees/013-pos-master-audit/CC_SUIT_MAESTRA`, branch `factory/013-pos-master-audit`
- Environment: Node v22.22.3, PostgreSQL 16 in Docker (`MAESTRA_DB_PORT=55453 MAESTRA_PGBOUNCER_PORT=56453 COMPOSE_PROJECT_NAME=job013-maestra`), Liquibase 4.29 in Docker.

## Merge of main (this run)

`main` had gained the price engine (changesets 0015 to 0019) and the barcodes (0020 to 0024). `git merge main` conflicted in eight files; each was resolved keeping both sides. The audit changesets were renumbered `0015-audit-log` to `0025-audit-log` and `0016-audit-log-append-only` to `0026-audit-log-append-only` (file names, changeset ids and `docs/audit.md`). No database had applied the old numbers: a leftover `job013-maestra` volume from before the merge failed with `relation "audit_log" already exists` and was recreated with `docker compose down -v`.

## Spec changes decided in this run

- The audit port now serves price and barcode writes (the audit spec requires price and barcode changes to be audited). `PriceAuditPort.record(entry, tx?)` and `BarcodeAuditPort.record(entry, tx)` take the open transaction, so the entry shares the transaction of the change (design D3). A refused assignment (`TENANT_LOCK_ACTIVE`) is recorded after its transaction ended, so `PriceAuditAdapter` opens a transaction of its own for it.
- `src/audit/adapters.ts` maps the service action codes onto the catalogue: `barcode.register` to `barcode.create`, `barcode.pattern.*` to `barcode.scale_pattern.change`, `barcode.settings.update` to `config.setting.change`. `price.list.publish`, `price.segment.create`, `price.segment.retire` and `price.assignment.rejected` had no catalogue entry and were added to `ACTION_CATALOGUE` (design D5 lists the catalogue as "a reviewed constant").
- The read permission is named `audit.read`, as `design.md` (OQ-A1) and task 4.4 say. It was `audit:read` in the earlier commits.
- OQ-P9 (price engine): `price_entry.reason_code` is optional but `price.version.add` needs a reason in the audit port (B14). A price version without a reason code is recorded with the reason `UNSPECIFIED` (`UNSPECIFIED_PRICE_REASON`). Open question for the owner: require the reason code in the price API, then this placeholder goes away.
- Test registry: the `AUDIT_LOG` harness row uses id kind 30, because `BARCODE` from main already used kind 8.

## Baseline (task 6.1)

Fresh volume, after `npm run db:migrate` and before any test: `audit_log` 0 rows; Liquibase ran 26 changesets (29 total, 3 filtered by context `test-seed`).

## Commands and results (tasks 6.2 and 6.5)

| Command | Result |
| --- | --- |
| `npm run typecheck` | exit 0 |
| `npm run lint` (eslint and `lint:domain`) | exit 0 |
| `npm run check:secrets`, `check:changelog`, `check:vectors` | ok |
| `bash scripts/check-shared-drift.sh` | ok (warnings: sibling repos `CC_SUIT_ADMIN` and `CC_SUIT_TENANT_ADMIN` not present in the worktree) |
| `npx jest --selectProjects unit --maxWorkers=2` | Test Suites: 85 passed, 85 total. Tests: 14 skipped, 1114 passed, 1128 total |
| `npx jest --selectProjects db --runInBand` | Test Suites: 52 passed, 52 total. Tests: 613 passed, 613 total (396 s) |

New in this run: `src/audit/adapters.test.ts` (unit, mapping of every price and barcode action to a catalogued code, reason rules through the port) and `src/audit/price-barcode-audit.db.test.ts` (7 tests against PostgreSQL through the real `PgAuditPort`):

- a price version with reason `SUPPLIER_INCREASE` writes one `price.version.add` entry with actor, reason and the changed price;
- a price version without a reason is recorded with `UNSPECIFIED`;
- segment, list, assignment, override and retire writes appear in order under catalogued actions;
- a refused assignment (tenant lock) is recorded once as `price.assignment.rejected` and leaves no assignment row;
- a failing audit insert leaves no price version and no entry;
- register, retire (with reason), settings and scale-pattern writes of barcodes are audited under `barcode.create`, `barcode.retire`, `config.setting.change`, `barcode.scale_pattern.change`;
- a failing audit insert leaves no barcode (the same code registers afterwards).

## Database state after the tests (tasks 6.3)

The database suite ends with `db:reset` (`test-support/db-jest/global-teardown.ts`), which rebuilds the schema, so audit rows written by the tests do not survive. Observed afterwards: `audit_log` 0 rows, 26 changesets. Audit rows cannot be deleted by any role, which is why the curl run (step 7) restores a dump instead.

## Task 0.3: modules of increments 1.0 to 1.2

Tenant partition and token claims: `src/auth/token-verifier.ts`, `src/auth/permissions.ts`. Row-level security helper: `src/db/tenant-transaction.ts` (`withTenant`). Isolation harness: `tests/isolation/maestra-registry.ts`. Mutation observer: `src/observer/mutation-observer.ts`.

## Traceability (task 5.2)

| Requirement and scenario | Tests |
| --- | --- |
| audit-log: edit of an entry fails; delete fails; application role has insert only | `tests/db/audit-log.db.test.ts` (append-only: grants, UPDATE, DELETE, TRUNCATE for the app role and the trigger for the owner) |
| audit-log: no edit or delete route | `src/http/audit/api.db.test.ts` (PUT, PATCH, DELETE answer 405; entry path 404); `src/http/openapi.test.ts` (no DELETE method) |
| audit-log: price change writes one entry | `src/audit/pg-audit-port.db.test.ts` (task 2.5 example); `src/audit/price-barcode-audit.db.test.ts` (through the price service) |
| audit-log: server time is used | `tests/db/audit-log.db.test.ts` (ignores `occurred_at`); `src/audit/pg-audit-port.db.test.ts` (database clock) |
| audit-log: invalid actor type | `src/audit/entry.test.ts` (ROBOT) |
| audit-log: decimals travel as strings | `src/audit/state.test.ts` |
| audit-log: rolled back change leaves no entry; audit failure blocks the change | `src/audit/pg-audit-port.db.test.ts`; `src/audit/price-barcode-audit.db.test.ts` (price and barcode) |
| audit-log: reason rules (override, barcode reassign, product update) | `src/audit/reason-rules.test.ts`; `src/audit/entry.test.ts`; `src/audit/adapters.test.ts` |
| audit-log: coverage (cost import, barcode retire, configuration change, unregistered operation) | `src/audit/audit-port.contract.ts` (run for the real port and the fake), `src/audit/action-catalogue.test.ts`, `src/audit/operations/operations.test.ts`, `src/audit/price-barcode-audit.db.test.ts` |
| audit-log: system job entry | `src/audit/audit-port.contract.ts` |
| audit-log: registry flag; audit write adds no feed entry | `src/audit/terminal-exclusion.db.test.ts`, `src/terminal/visibility-registry.test.ts` |
| audit-log: tenant isolation (cross-tenant read, no tenant setting, write for another tenant) | `tests/db/audit-log.db.test.ts` (real pool), `tests/isolation/` (harness registry entry `AUDIT_LOG`) |
| audit-query: entity history; filter by actor and time; by correlation id; paging; page size above limit | `src/audit/audit-query.db.test.ts`, `src/http/audit/api.db.test.ts` |
| audit-query: cross-tenant returns nothing; tenant parameter ignored | `src/audit/audit-query.db.test.ts`, `src/http/audit/api.db.test.ts` (unknown `tenantId` gives 400) |
| audit-query: caller without permission; missing token | `src/http/audit/api.db.test.ts` (403, 401) |
| audit-query: query writes nothing | `src/audit/audit-query.db.test.ts`, `src/http/audit/api.db.test.ts` |

## Result

Tests pass and the report exists: task 6.5 satisfied.
