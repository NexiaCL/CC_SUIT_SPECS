# Design: Phase 1 closeout (E0)

Sources: `factory/jobs/final-integration-qa.md` ("Required fixes" 1 to 4 and the unticked-task table), `openspec/changes/pos-serverless-v3-alignment/reports/2026-12-04-summary.md`, `openspec/changes/pos-master-costs/design.md` (D3, D4, D6, OQ-C1 to OQ-C3), `../CC_SUIT_MAESTRA/db/changelog/changes/0027-cost-supplier-ref.sql` to `0031-cost-event.sql`, `../CC_SUIT_MAESTRA/docs/cost.md`, `docs/pos-platform/03-phase1-product-master-data-model.md`, `architecture.md` ("Gates and defaults for open blockers", row "Serverless `nodejs22.x` schema warning"). No tax or SII statement is made in this change.

## Context

State of the four required fixes of the final QA, checked on `main` on 2026-12-04:

| Fix | State | Evidence |
|---|---|---|
| 1 One core-drift policy for the three consoles | Done by job 026 | In each repo `git log` shows `fix(web): one core-drift policy, canonical set is tenant console and maestra, admin console excluded`. `node web/scripts/check-core-drift.mjs` exits 0 in ADMIN (prints "this console is excluded from the canonical set, own manifest only"), TENANT_ADMIN and MAESTRA. The three `web/README.md` files carry the same "Policy (job 026)" paragraph. |
| 2 `web verify` stops at the drift step | Follows from 1 | Re-measured by the gate in D1 |
| 3 `nodejs22.x` schema warning | Open | `pos-serverless-v3-alignment` summary, "Other findings": "Not decided here" |
| 4 OpenSpec bookkeeping | Partly open | X0.1 to X0.5 ticked, summary written. `pos-master-costs` 11.4 unticked. Three Playwright MCP tasks unticked |

## Goals / Non-goals

Goals: a measured green baseline; Document 4 true to the built cost tables; one recorded runtime decision; an honest state for the three blocked walk-throughs.
Non-goals: any application code; converging the ADMIN console core (OQ-A3 of `pos-admin-console-web` stays a follow-up); running a `serverless deploy`; running Playwright MCP (the tools are not available to the builder, see D4); changing a cost rule (this change only describes what was built).

## D1. The green gate

Run in this order, one repo at a time, with `COMPOSE_PROJECT_NAME=e0-<repo>` and the default ports of each repo (ADMIN 55432 and 56432, TENANT_ADMIN 55434 and 56434, MAESTRA 55433 and 56433). The three repos sit side by side so the sibling checks run against real siblings (the failure of the final QA only appeared in that layout).

| Step | Command | Pass condition |
|---|---|---|
| 1 | `npm ci` in the root, `npm ci` in `web/` (ADMIN web: `npx npm@11 install`, its README says `npm install` fails on npm 10.9) | exit 0 |
| 2 | `npm run verify` in the root | exit 0. It includes `check-shared-drift` with the three siblings (`identical to ...` twice) |
| 3 | `npm --prefix web run verify` | exit 0, and for TENANT_ADMIN and MAESTRA the line of the core-drift check names the sibling it compared |
| 4 | `npx serverless package --stage local` with `HOME` set to an empty folder and no `AWS_*` credential variable | exit 0, `Framework Core: 3.40.0` |
| 5 | `npm --prefix web run e2e` | all specs pass (the final QA counts are the baseline: ADMIN 18, TENANT_ADMIN 23, MAESTRA 21) |
| 6 | `docker compose ... down -v` for the project | no container or volume of the project remains |

Jest runs with `--maxWorkers=2` for unit and `--runInBand` for db (Docker has 6 GB). Playwright runs here, alone, because wave 0 has no other Playwright lane. Test counts are compared with the final QA numbers (unit 609, 1381 and 1445 passed; db 457, 822 and 767 passed) as a floor: fewer passed tests than the floor is a failure to explain, more is recorded. Nothing in E0 edits a file of the three repos, so a failure is reported to the orchestrator with its output and E1 does not start.

## D2. What differs between Document 4 and the built cost tables

`03-phase1-product-master-data-model.md` section B3.8 lists the columns. The built changesets (`../CC_SUIT_MAESTRA/db/changelog/changes/`) differ in four places. These are the "new cost fields" of task 11.4:

| # | Built (changeset) | Document 4 today | Update to write |
|---|---|---|---|
| 1 | `cost_event.corrects_event_id uuid` nullable, foreign key `(tenant_id, corrects_event_id)` to `cost_event (tenant_id, id)`, check `(event_type = 'CORRECTION') = (corrects_event_id IS NOT NULL)` (0031) | `cost_event` has no such column. CR-7 says a correction "replaces the effect of an earlier event with a new row" without naming how | Add the column row to the `cost_event` table of B3.8 with the check, and one sentence to CR-7. The rule itself does not change |
| 2 | Table `tenant_cost_setting` (`tenant_id` primary key, `costing_scope` in `STORE`, `TENANT` default `STORE`, `row_version`, `created_at`, `updated_at`), and a trigger that refuses a change of scope once the tenant has a `cost_record`, SQLSTATE `55000` (0029) | CR-11 and OQ-D4-5 call it "a tenant setting"; no table | Add the table to B3.8 (or the tenant settings section) and tie CR-11 to the trigger: the change is refused, the migration tool is still not built |
| 3 | `supplier_ref.retired_at` and `variant_supplier.retired_at` (timestamp), check `(status = 'RETIRED') = (retired_at IS NOT NULL)`; `variant_supplier` check `NOT is_preferred OR status = 'ACTIVE'` and a partial unique index of one preferred active link per variant (0027, 0028) | Both tables have `status` and "timestamps" only; "one preferred supplier per variant" without the active condition | Add `retired_at` and the two constraints |
| 4 | `cost_event.created_by` has a length check 1 to 100; `cost_event` is protected by a trigger that refuses UPDATE, DELETE and TRUNCATE for every role, with one exception: a cascade from `tenant_ref` removal (0031) | "Append-only ... No update" | One sentence on the tenant-removal exception, because a reader of Document 4 would otherwise think no delete can ever happen |

Where the repo file `../CC_SUIT_MAESTRA/docs/cost.md` already describes an item (it names `corrects_event_id`), Document 4 only gains the same words. Document 4 keeps being "engine-neutral" (its header says no SQL): the update uses attribute types (`UUID`, `ENUM`) and rules, not DDL.

The change log of Document 4 gets one row "B3.8 aligned with the built cost tables (job 027, E0)". Nothing else in the document moves, and section numbers stay.

## D3. Runtime decision (`nodejs22.x`)

Options: (a) keep `nodejs22.x` and accept the warning; (b) use `nodejs20.x`; (c) prove with a sandbox `serverless deploy` first.

Decision: **(a)**. Reasons: the warning is a Serverless 3.40 schema list that omits `nodejs22.x`, packaging succeeds and the rendered template holds `nodejs22.x` (summary of 2026-12-04); AWS Lambda lists Node.js 22 as supported (UNCONFIRMED here, no source id in `sources.md`; the claim to check in (c)); every Phase 2 service is already specified on Node.js 22 (round 7 answers); choosing (b) would change three repos and make five repos run a different Node than the one the toolchain and CI use. Reversible by one parameter. The revisit condition is (c): a sandbox `serverless deploy` of one service before any non-local stage. This is the default of `architecture.md`, so no user question is raised.

Where it is recorded: a new row OQ-SA10 in `pos-serverless-v3-alignment/design.md` ("Keep `nodejs22.x`, accept the schema warning; revisit with a sandbox deploy before any non-local stage"), and a line in the E0 report. New services of Phase 2 (POS, MFL) copy the setting.

## D4. The three blocked Playwright MCP tasks

`pos-master-catalogue-web` 17.3 and 17.4 and `pos-tenant-admin-console-web` 14.3 need Playwright MCP tools, which were not available to the builders. The scripted Playwright suites of those changes ran and passed (final QA: MAESTRA 21, TENANT_ADMIN 23). Decision: they stay unticked, because ticking a task that was not executed breaks the rule of `docs/openspec-tasks-mandatory-steps.md` ("tasks can only be marked as completed after the agent has executed them"). E0 adds one dated line under each task: "Blocked: Playwright MCP tools unavailable to the builder. Scripted specs cover the flows (see final QA). Owner: a session that has the MCP tools; P23 (`pos-phase2-acceptance`) task group 12 runs the same flows if the tools exist in wave 6." Archiving those changes is not E0's decision.

## D5. What the report holds

`reports/2026-12-04-step-N-green-gate.md` in this change folder: per repo the command, exit code, summary line, test totals compared with the floor, the sibling lines of the drift checks, the package result, the e2e count, the cleanup. A final table lists the four required fixes of the final QA with their state. The numbers come from the run, not from this document.

## Risks and trade-offs

| Risk | Mitigation |
|---|---|
| A test flakes on the Liquibase start under load (job 023 saw one) | Re-run alone, record both results, do not hide the first |
| ADMIN web install fails on npm 10.9 | The README workaround is part of step 1 |
| Document 4 is "accepted" and a change to it looks like a rule change | The update describes the built tables and changes no rule; the report names each row of D2 |
| Someone reads "decision (a)" as a statement that Node 22 is supported on Lambda | The text says UNCONFIRMED and names the check |

## Open questions

| Id | Question | Default |
|---|---|---|
| OQ-E0-1 | Should the plan row E0 be narrowed now that job 026 did the drift work | Yes, reported to the orchestrator; no path in the three repos is owned |
| OQ-E0-2 | Does the user want the three MCP walk-throughs run by a human before Phase 2 ends | Not required; they stay blocked and do not gate Phase 2 |
| OQ-E0-3 | Is Node.js 22 on Lambda confirmed by a source id | No. UNCONFIRMED until the sandbox deploy of D3 (c) |
