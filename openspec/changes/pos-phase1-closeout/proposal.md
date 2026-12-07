# Phase 1 closeout (E0): green gate, Document 4 cost fields, runtime decision, blocked walk-throughs

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change E0 of `architecture.md`. Gate change before Phase 2.

- **Target repos**: the specs workspace (bookkeeping and documents, written by the orchestrator) and, read only, `../CC_SUIT_ADMIN`, `../CC_SUIT_TENANT_ADMIN`, `../CC_SUIT_MAESTRA` (verification runs). Domain agents for the verification runs: `cc-admin-agent`, `cc-tenant-admin-agent`, `cc-maestra-agent`. No application code is written.
- **Roadmap increment**: gate before 2.1 (`04-roadmap.md` section 4, Phase 0 gate, and the final QA of the Phase 1 build, `factory/jobs/final-integration-qa.md`).
- **Wave**: 0, lane 0C, first change (E0, then E1, then E2). **Depends on**: none. **Depended on by**: E1 (starts from a green baseline), E2, E8.
- **Frozen inputs** (read only): `factory/jobs/final-integration-qa.md` (required fixes 1 to 4), `openspec/changes/pos-serverless-v3-alignment/reports/2026-12-04-summary.md`, `openspec/changes/pos-master-costs/` (design D6, OQ-C3, `tasks.md` 11.4), `../CC_SUIT_MAESTRA/db/changelog/changes/0027` to `0031` (the cost tables as built), `docs/pos-platform/03-phase1-product-master-data-model.md` (Document 4, B3.8, CR-7, CR-11). No S-1 contract change is used or touched.
- **Owned paths** (`parallel-plan.md` section 6, row E0, amended below): in the specs workspace only: `docs/pos-platform/03-phase1-product-master-data-model.md` (sections B3.8, B10 notes CR-7 and CR-11 and the change log of the document), `openspec/changes/pos-master-costs/tasks.md`, `openspec/changes/pos-serverless-v3-alignment/{design.md,tasks.md}`, `openspec/changes/pos-master-catalogue-web/tasks.md`, `openspec/changes/pos-tenant-admin-console-web/tasks.md`, `openspec/changes/pos-phase1-closeout/reports/**`. **Plan amendment**: the plan row also lists `web/scripts/check-core-drift.mjs` and `web/README.md` of ADMIN and TENANT_ADMIN. Job 026 already made that change (commits `9625711`, `071a649`, `6a7c32bc` on `main`; the canonical set is TENANT_ADMIN plus MAESTRA, ADMIN excluded). E0 therefore owns no path in the three repos, and the plan row should be narrowed to the paths above.

## Why

The final QA of the Phase 1 build (jobs 004 to 026) ended with VERDICT CHANGES. It named four required fixes. Two (the core-drift policy of the three web consoles) were fixed by job 026 after the report. Two are still open: the `nodejs22.x` schema warning decision, and the OpenSpec bookkeeping (task 11.4 of `pos-master-costs` and the three blocked Playwright MCP walk-throughs). Phase 2 adds five repositories and 48 changes; starting it with an undecided runtime, an open conditional task that is in fact known to be needed, and a green claim nobody re-measured after job 026 would carry the doubt into every lane.

Task 11.4 of `pos-master-costs` says: if `corrects_event_id` or any rule changed Document 4, raise a spec update before coding. The code was written. The built tables differ from Document 4 section B3.8 in four places (see `design.md`, D2), so the condition is true and the update is owed, not optional.

## What Changes

1. **Green gate** (measure, do not assume): `npm run verify` at the root and `npm --prefix web run verify` in each of the three repos, with the three repos side by side, `serverless package --stage local` with no AWS credentials, and the e2e suites, on `main` after job 026. The numbers are recorded in a report. Any failure is a defect of E0 to report, not to patch in place (E0 owns no code path).
2. **Document 4 update** (task 11.4): B3.8 gets `cost_event.corrects_event_id`, the `tenant_cost_setting` table, `retired_at` on `supplier_ref` and `variant_supplier`, and the guard behaviours; CR-7 and CR-11 get a pointer; the document's change log gets one row. `pos-master-costs/tasks.md` 11.4 is ticked with the pointer.
3. **Runtime decision**: keep `provider.runtime: nodejs22.x` and accept the Serverless 3.40 schema warning (default of `architecture.md`, "Gates and defaults"). Recorded as OQ-SA10 in `pos-serverless-v3-alignment/design.md`. The condition to revisit is written: a sandbox `serverless deploy` before any non-local stage.
4. **Blocked walk-throughs stay blocked**: `pos-master-catalogue-web` 17.3 and 17.4 and `pos-tenant-admin-console-web` 14.3 stay unticked with a dated note naming the cause (Playwright MCP tools were not available to the builder) and the owner (a human, or P23's web suite run in wave 6 when the tools exist). They do not block Phase 2.
5. **Bookkeeping**: nothing else in the unticked list of the final QA remains (`pos-serverless-v3-alignment` X0.1 to X0.5 are ticked and `reports/2026-12-04-summary.md` exists). E0 re-checks that and records it.

## Capabilities

### New Capabilities

- `phase1-green-gate`: the measured baseline Phase 2 starts from.
- `phase1-bookkeeping-closure`: Document 4 update, runtime decision, blocked walk-throughs, final state of the unticked list.

### Modified Capabilities

None.

## Impact

- Specs workspace only. No repository source, no database, no contract.
- Phase 2 contracts: none changed. E8 later edits the sibling lists in the same three repos.
- Risk: the green gate fails on a Docker or memory limit and not on a defect. Mitigation in `design.md` D1 (one database at a time, `--maxWorkers=2`, `--runInBand` for db).
