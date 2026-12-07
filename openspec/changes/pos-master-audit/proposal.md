# POS Master: Audit (increment 1.6)

## Why

Price, cost and barcode changes, and configuration changes, affect money and stock. The master must
be able to say who changed what, when, why and with which before and after values, and nobody may
alter that record. Document 4 section B14 defines the audit rules, B3.12 the `audit_log` table, and
the roadmap (`docs/pos-platform/04-roadmap.md`, section 5.1) lists increment 1.6 with its tests.
Audit is a cross-cutting concern built in parallel with increments 1.2 to 1.5 and accepted
separately.

## What Changes

- **Target repo**: `../CC_SUIT_MAESTRA` (factory name `cc-suit-maestra`). **Domain agent**: `cc-maestra-agent`.
- **Depends on**: increment 1.2 (`pos-master-catalog-core`) for the entities and tenant partition,
  and transitively 1.0 and 1.1. Consumers of the audit port: increments 1.2 to 1.5
  (`pos-master-catalog-core`, `pos-master-barcodes`, `pos-master-price-engine`, `pos-master-costs`).
- New append-only table `audit_log` with forced RLS, a Liquibase changelog, and DB-level rejection of
  UPDATE and DELETE.
- An audit port (`recordAudit`) with a PostgreSQL implementation that writes in the **same
  transaction** as the audited change, plus an in-memory fake for other increments' tests.
- Audit coverage for catalogue, price, cost, barcode and configuration change categories, with a
  conformance test that lists the action codes each category must emit.
- Actor types USER, SERVICE, ADAPTER, SYSTEM and sources UI, API, ADAPTER, IMPORT, SYSTEM, reason rules,
  correlation id.
- Tenant-scoped audit query endpoints (by entity, by actor, by time range, by correlation id) with
  cursor paging.
- Audit rows are excluded from every terminal-facing output (C6).

### Out of scope

Tamper-evident hash chain (B14: not required for catalogue audit in Phase 1, can be added by an extra
column); retention purge jobs (policy is UNCONFIRMED per country); audit of fiscal events (POS and
signing module); platform audit of the admin unit (increment 1.0 owns it); an audit UI; export;
alerting on audit entries; SIEM shipping.

## Capabilities

### New Capabilities
- `audit-log`: append-only store, entry content, reason rules, coverage per change category, adapter and import entries, C6 exclusion.
- `audit-query`: tenant-scoped reads with filters and paging, role gate, isolation.

### Modified Capabilities
None.

## Impact

- Repo `../CC_SUIT_MAESTRA` only.
- Provides the audit port that `pos-master-costs` (task 3.6) and the other Phase 1 changes call.
- No shared contract changes. The audit table is flagged not terminal-visible, which feeds the C6
  test of `pos-master-terminal-feed`.
