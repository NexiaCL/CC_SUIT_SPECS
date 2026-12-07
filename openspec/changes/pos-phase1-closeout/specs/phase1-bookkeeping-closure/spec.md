# Capability: phase1-bookkeeping-closure

Document 4 update owed by task 11.4 of `pos-master-costs`, the runtime decision, the blocked walk-throughs and the final state of the unticked-task list. Details are in `design.md` D2 to D4.

## ADDED Requirements

### Requirement: Document 4 describes the built cost tables
`docs/pos-platform/03-phase1-product-master-data-model.md` SHALL list in section B3.8: `cost_event.corrects_event_id` (UUID, nullable, same-tenant reference to `cost_event`, present exactly when `event_type` is `CORRECTION`); the table `tenant_cost_setting` (`tenant_id`, `costing_scope` `STORE` or `TENANT` default `STORE`, `row_version`, timestamps) with the rule that the scope cannot change once a `cost_record` exists; `retired_at` on `supplier_ref` and `variant_supplier` with the rule that a retired row has `retired_at` and an active one does not; the rule that a preferred link is active and at most one preferred active link exists per variant; and the statement that `cost_event` is append-only for every role except the removal of a whole tenant. CR-7 SHALL name `corrects_event_id` and CR-11 SHALL name the guard. No cost rule SHALL change meaning, no SQL statement SHALL appear in the document, and section numbers SHALL not change.

#### Scenario: Every item of the built schema is in the document
- **WHEN** a test script reads the column names of `cost_event`, `tenant_cost_setting`, `supplier_ref` and `variant_supplier` from `../CC_SUIT_MAESTRA/db/changelog/changes/0027` to `0031` and searches section B3.8
- **THEN** each of those column names SHALL appear in B3.8 (the four items of design D2 included)

#### Scenario: The document stays engine-neutral
- **WHEN** the same script scans the document for the SQL keywords `CREATE TABLE`, `ALTER TABLE`, `SELECT ... FROM`, `INSERT INTO`
- **THEN** none SHALL be found outside Mermaid fences, and the count of lines starting with `## ` SHALL equal its count before the edit

#### Scenario: Task 11.4 is closed by a pointer
- **WHEN** `openspec/changes/pos-master-costs/tasks.md` is read after the update
- **THEN** task 11.4 SHALL be ticked and followed by one line naming this change and the sections of Document 4 that changed

### Requirement: The runtime decision is recorded once
`openspec/changes/pos-serverless-v3-alignment/design.md` SHALL hold an open-question row OQ-SA10 with the decision "keep `nodejs22.x`, accept the Serverless 3.40 schema warning", the reason, the UNCONFIRMED marker for Lambda support of Node.js 22 and the revisit condition (a sandbox `serverless deploy` before any non-local stage). The decision SHALL NOT change any `serverless.yml`.

#### Scenario: Decision row present
- **WHEN** the design file is searched for `OQ-SA10`
- **THEN** the row SHALL exist and mention `nodejs22.x`, the warning and the sandbox deploy condition

#### Scenario: No runtime edit
- **WHEN** `provider.runtime` is read in the three `serverless.yml` files after E0
- **THEN** each SHALL still be `nodejs22.x`

### Requirement: Blocked walk-throughs stay unticked and explained
Tasks 17.3 and 17.4 of `pos-master-catalogue-web` and 14.3 of `pos-tenant-admin-console-web` SHALL remain unticked and SHALL carry a dated line stating the cause (Playwright MCP tools not available to the builder), the evidence that scripted specs cover the flows, and the owner. They SHALL NOT be ticked without an executed walk-through.

#### Scenario: Note present, box unticked
- **WHEN** the three tasks are read after E0
- **THEN** each SHALL begin with `- [ ]` and be followed by the dated blocked note

#### Scenario: They do not gate Phase 2
- **WHEN** the E0 report is read
- **THEN** it SHALL state that the three tasks do not gate Phase 2 and that group 12 of `pos-phase2-acceptance` runs the same flows when the MCP tools exist

### Requirement: The final QA list is empty or explained
After E0, every task listed in the "Unticked tasks" table of `factory/jobs/final-integration-qa.md` SHALL be either ticked (X0.1 to X0.5, 11.4) or blocked with a note (the three walk-throughs). The E0 report SHALL repeat that table with the state of each row.

#### Scenario: All rows have a state
- **WHEN** the report table is compared with the table of the final QA
- **THEN** all 9 rows SHALL be present with state `ticked` or `blocked` and none SHALL be missing
