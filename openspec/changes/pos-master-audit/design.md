# Design: POS Master Audit

## Context

Sources: Document 4 B3.12 (`audit_log`), B14 (rules), B5 index I17, B13.1 (not downloaded), B2
(multi-tenancy); roadmap 5.1 row 1.6. Document 3 ADR-001 (PostgreSQL forced RLS), ADR-002 (Node.js,
TypeScript, serverless). Standards: `docs/backend-standards.md`.

## Decisions

### D1. Table (from B3.12, no change)
`audit_log` (`tenant_id`, `id` PK; `occurred_at` server time; `actor_type` USER, SERVICE, ADAPTER,
SYSTEM; `actor_id`; `action`; `entity_type`; `entity_id`; `before_state`, `after_state` JSONB;
`reason`; `correlation_id`; `source` UI, API, ADAPTER, IMPORT, SYSTEM). Index I17 (`tenant_id`,
`entity_type`, `entity_id`, `occurred_at`). Added indexes proposed: (`tenant_id`, `actor_id`,
`occurred_at`) and (`tenant_id`, `correlation_id`) for the queries below. Document 4 does not list
those two; flagged OQ-A2.

### D2. Append-only enforced by the store, not by the application
Three layers, each with a test: (a) the application database role has INSERT and SELECT only, no
UPDATE, DELETE or TRUNCATE; (b) a trigger raises on UPDATE and DELETE for any role including the
owner; (c) the API has no route that edits or removes an entry. A migration that needs to change
history is out of scope and needs a documented, separately reviewed procedure (OQ-A3).

### D3. Same transaction as the audited change
The PostgreSQL implementation of the audit port takes the caller's transaction handle, so an entry
exists if and only if the change committed. Server time is taken from the database (`now()`), never
from the client. `before_state` and `after_state` hold the changed fields of the entity (a document,
not the whole database row), with decimals as strings (A4.3).

### D4. Reason rules (B14)
`reason` is required (non-empty) for: price version, price override, cost event of type MANUAL,
IMPORT or CORRECTION, barcode reassignment or reuse, retire and replace of a presentation, and any
lock change. The port validates by `action` code against a table of reason-required actions kept in
the code and covered by a test. For other actions the reason is optional.

### D5. Action catalogue and coverage
Action codes use `<domain>.<entity>.<verb>`, for example `price.version.add` (the example in B3.12).
Initial catalogue by category: catalogue (`catalogue.product.create|update|retire`, variant,
presentation, unit of measure, category, attribute), price (`price.list.*`, `price.version.add`,
`price.override.add`, `price.assignment.*`, `price.lock.change`), cost (`cost.event.MANUAL|IMPORT|CORRECTION`,
`cost.scope.change`, supplier reference changes), barcode (`barcode.create|retire|reassign`, scale
pattern), configuration (`config.*`, `variant_store_setting`, tenant settings). The exact list is
a reviewed constant. A conformance test fails when a registered audited-operation key has no entry
in the catalogue. Wiring each service to the port is done in the change of that service; this change
provides the port, the catalogue and the conformance test (OQ-A4).

### D6. Actor and source
`actor_id` is the user id from the token (K2), the service identity, or the adapter name. An import
writes `actor_type` ADAPTER, `source` IMPORT and the batch reference in `correlation_id` (OQ-A5: B14
says "batch reference", the table has no dedicated column, so the correlation id carries it).

### D7. Query API
`GET /v1/audit` with filters `entityType`, `entityId`, `actorId`, `action`, `from`, `to`,
`correlationId`; cursor paging ordered by (`occurred_at`, `id`); maximum page size 200. The tenant
comes from the token only. Visibility by role (functional section 10): proposed permission
`audit.read` (OQ-A1). No write route exists.

### D8. C6
`audit_log` is flagged not terminal-visible in the registry. Nothing about audit appears in the
change feed.

### D9. Retention
No purge in Phase 1. Retention is a tenant policy and a country rule, UNCONFIRMED per country (B14).

## Risks / Trade-offs

| Risk | Mitigation |
|---|---|
| Audit written outside the transaction, giving ghost or missing entries | Port takes the transaction handle. Test: rollback leaves no entry |
| Growth of `audit_log` | Index set kept small, partitioning deferred, size noted in report |
| Sensitive values in before and after (cost) | Query requires `audit.read`. Cost values are visible by role only (B14 visibility) |
| Scope creep to hash chain or UI | Out of scope list is a review checklist |

## Relation to legacy changes

The legacy changes `tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation` and `pos-punto-de-venta` are archived (decision round 4 of `answers.md`, 2026-12-03, under `openspec/changes/archive/2026-12-03-*`) and the platform is built from zero. This change does not edit them and shares no table, API or code with the old suite.

## Open questions

| Id | Question | Working assumption |
|---|---|---|
| OQ-A1 | Permission and role for reading audit | `audit.read`, mapped by the admin unit |
| OQ-A2 | Two extra indexes (actor, correlation) | Add them, measure |
| OQ-A3 | Procedure for a legally required correction of history | None in Phase 1 |
| OQ-A4 | Who wires each service to the port | Each owning change, checked by the conformance test |
| OQ-A5 | Where an import batch reference is stored | In `correlation_id` |
| OQ-A7 | Retention period per country | Not set. UNCONFIRMED |
| OQ-A8 | Is the platform audit of increment 1.0 the same table | No. Separate store in the admin unit |
| OQ-A10 | Price and barcode writes (added after apply, D5 wiring note) | The price engine and barcode ports take the open transaction and are served by `PriceAuditAdapter` and `BarcodeAuditAdapter`. Service-local codes map to the catalogue (`barcode.register` to `barcode.create`, `barcode.pattern.*` to `barcode.scale_pattern.change`, `barcode.settings.update` to `config.setting.change`); `price.list.publish`, `price.segment.create`, `price.segment.retire` and `price.assignment.rejected` were added to the catalogue. A refused assignment is recorded outside its rolled-back transaction |
| OQ-A11 | Price version without a reason code (OQ-P9 of the price engine) | Recorded with the reason `UNSPECIFIED` until the price API requires `reasonCode` |
