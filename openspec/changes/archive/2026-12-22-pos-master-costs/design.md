# Design: POS Master Costs

## Context

Sources: Document 4 sections A7, A7.1, B3.8, B7 (V12), B10, B11.1, B13.1, B14, B16.2; roadmap 5.1
row 1.5. Architecture: Document 3 ADR-001 (PostgreSQL, forced RLS), ADR-002 (Node.js, TypeScript,
serverless), ADR-006 (contracts). Standards: `docs/backend-standards.md`, `docs/base-standards.md`.

## Goals / Non-goals

Goals: store the current cost and the cost history per variant and scope; make the cost arithmetic
a tested pure function; keep cost off terminals.
Non-goals: anything in the "Out of scope" list of `proposal.md`.

## Decisions

### D1. The average is recorded here and computed by the inventory module later
The roadmap test "the weighted average at a receipt follows CR-3" is met by a **pure function**
`computeWeightedAverage(onHandBefore, averageBefore, receiptQty, receiptCostPerBase)` in the domain
library. In Phase 1 no endpoint accepts a `RECEIPT` event, because `RECEIPT` is reserved for the
inventory module (B3.8) and the on-hand quantity is supplied by the caller only. Phase 1 writes
`MANUAL`, `IMPORT` and `CORRECTION` events, which set values directly (CR-7). The function is
exercised by tests and by a future caller. `average_before` and `average_after` columns exist so the
function result can be stored by that caller without a schema change.

### D2. Arithmetic
All cost arithmetic uses a decimal library, never binary floating point (A4.3). Intermediates are
exact; one rounding at the end to 6 digits, half up (CR-1, CR-3). Cost per presentation is derived
and shown rounded to 4 digits half up (CR-9). It is not stored. Storage types follow B3.8:
`DECIMAL(19,6)` costs, `DECIMAL(18,6)` quantities. Transport as strings.

### D3. Tables (from B3.8, no change)
`cost_record` PK (`tenant_id`, `variant_id`, `cost_scope_type`, `cost_scope_id`); `cost_event`
append-only (no UPDATE, no DELETE privilege for the application role, plus a trigger that raises on
UPDATE or DELETE); `supplier_ref`; `variant_supplier` with unique (`tenant_id`, `variant_id`,
`supplier_id`, `purchase_presentation_id`) and a partial unique index allowing one
`is_preferred = true` per (`tenant_id`, `variant_id`). Every FK includes `tenant_id` (B2.1 rule 2).
`cost_record.cost_scope_id` is the tenant id when scope is `TENANT`, otherwise a `store_ref` of the
same tenant.

### D4. Costing scope (OQ-D4-5, CR-11)
Tenant setting `costing_scope` in {`STORE` (default), `TENANT`}. Assumption: Phase 1 allows changing
it only while the tenant has no `cost_record` rows. After that the change is rejected with a
message that a migration is needed. The migration tool itself is not built. See open question OQ-C1.

### D5. Permission and reason (CR-7)
`MANUAL`, `IMPORT` and `CORRECTION` require a permission and a non-empty reason. Assumption: the
permission code is `cost.write`, carried in token claims of K2. The role-to-permission mapping is
owned by the platform admin unit. See OQ-C2. An `IMPORT` event is written only by the import
increment 1.8 (not built here and not in the MVP) but the validation rules are the same and are tested here with a
service actor.

### D6. Correction
A `CORRECTION` event references the event it replaces (`corrects_event_id`, new nullable column on
`cost_event`, a small addition to B3.8 needed to express "replaces the effect of an earlier event").
It recomputes `cost_record` from the corrected values supplied by the caller and writes a new row.
Nothing is edited. Flagged as OQ-C3 because B3.8 does not list this column.

### D7. Supplier reference with no supplier module
`supplier_ref` and `variant_supplier` are reference data. The API offers create, read, retire for
suppliers and set, change, retire for the variant link, including marking the preferred supplier.
Purchase price per purchase presentation stays in `last_purchase_price`; the receipt cost per base
unit is computed (CR-1), never stored on the link. No endpoint creates purchase documents.

### D8. C6 and CR-10
Cost tables and supplier tables are registered as **not terminal-visible**. No cost write appends to
the change feed. The terminal snapshot test of C6 is finished in increment 1.7. This change adds the
registry flag and the test that a cost write appends no feed entry (see tasks section 9).

### D9. Audit
Every manual cost change calls an audit port with action `cost.event.<type>`, before and after
state, reason, source and correlation id. Increment 1.6 (`pos-master-audit`) provides the store.
Until it lands, tests use an in-memory fake of the port. See OQ-C4 for the build order.

## Risks / Trade-offs

| Risk | Mitigation |
|---|---|
| Rounding drift | Single rounding rule, table-driven tests with the B11 and B21.3 numbers |
| Cost leakage to terminals | Registry flag, no-feed-entry test, C6 test in 1.7 |
| Scope creep into inventory | The "must not do" list of B16.2 is a review checklist for this change |
| Residual of 0.000004 on a box (valuation note) | Documented, not tracked as a separate amount (B10 valuation note) |

## Relation to legacy changes

The legacy changes `tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation` and `pos-punto-de-venta` are archived (decision round 4 of `answers.md`, 2026-12-03, under `openspec/changes/archive/2026-12-03-*`) and the platform is built from zero. This change does not edit them and shares no table, API or code with the old suite.

## Open questions

| Id | Question | Working assumption |
|---|---|---|
| OQ-C1 | Can the costing scope change after cost records exist, and who builds the migration? (OQ-D4-5, CR-11) | Rejected once any `cost_record` exists. No migration tool in Phase 1. |
| OQ-C2 | Permission code and role mapping for cost writes and cost reads | `cost.write` and `cost.read`, mapped by the admin unit |
| OQ-C3 | Add `corrects_event_id` to `cost_event` for `CORRECTION` | Yes, nullable FK within the tenant |
| OQ-C4 | Build order against increment 1.6 (audit port) | Port interface defined in 1.6 first, or fake until it lands |
| OQ-C6 | Is `IMPORT` allowed before increment 1.8 exists | Validation implemented and tested here, no import endpoint |
| OQ-C7 | Cost read visibility by role (functional section 10) | Role with `cost.read` only |
| OQ-C8 | Is a cost admin screen part of Phase 1? | No UI here. API only. |
