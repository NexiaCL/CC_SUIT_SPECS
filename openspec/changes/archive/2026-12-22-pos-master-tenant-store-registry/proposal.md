## Why

The product master (`CC_SUIT_MAESTRA`) is a new, tenant-scoped service. Every later increment (catalogue, prices, costs, feed) needs two facts it does not own: which tenants exist, and which stores exist. Tenants come from the platform admin unit (contract K1) and stores from the store registry (contract K3). This change gives the master the minimum to hold both safely: a tenant partition created from K1 events, a read-only `store_ref` replica fed by K3 events, idempotent consumers, and the tenant-isolation base (RLS-forced data access) that every later table reuses. It is roadmap increment 1.1 (`docs/pos-platform/04-roadmap.md` section 5.1).

## What Changes

- **Tenant partition**: consuming a `tenant-activated` K1 event creates one `tenant_ref` row, one per-tenant change counter and runs the registered partition-created hooks, all in one transaction and idempotent on event id.
- **`store_ref` replica**: consuming `store-created`, `store-changed` and `store-closed` K3 events upserts a read-only replica of the registry. Store ids are immutable. The master never creates stores.
- **Idempotent, order-tolerant consumers**: an inbox table keyed on tenant and event id; a store event is applied only when its source version is greater than the stored one; events for an unknown tenant or store are rejected and recorded, never silently dropped.
- **Tenant-scoped data access** (ADR-001 items 1 to 3): a `withTenant` transaction wrapper that sets the tenant at transaction level, least-privilege database roles, forced row-level security on every tenant table added here, and a reusable cross-tenant test harness.
- **Store directory port** `StoreDirectory` so later increments (price assignments, increment 1.4) can check that a store id exists in the replica.
- **Read-only API** `GET /v1/stores` and `GET /v1/stores/{storeId}`. No write route exists for stores.
- **Test doubles** (simulators) for K1 and K3 events. The K3 publisher is `CC_SUIT_TENANT_ADMIN` (decision D-R1, `pos-tenant-admin-store-registry`) and the simulator is only the test double of that real contract. Unit and integration tests never need the real unit or a queue. Contract tests check the simulators and the consumer-side copy against the provider's published schemas and golden examples.
- Liquibase changelogs for every table, role grant and policy.

Not in this change: catalogue, units, barcodes, prices, costs, change feed, audit tables (increments 1.2 to 1.7), entitlement enforcement at store creation (that is the registry owner's rule), suspension and reactivation handling of tenants (open question).

## Capabilities

### New Capabilities
- `master-tenant-data-access`: tenant-scoped transactions, least-privilege roles, forced RLS and the cross-tenant test harness reused by every later master table.
- `master-tenant-partition`: creation of the tenant partition from the K1 `tenant-activated` event.
- `master-store-ref-replica`: the `store_ref` replica fed by K3 store events, immutable store ids, the store directory port and the read-only store API.
- `master-event-consumption`: the event envelope, inbox idempotency, ordering rule, rejection record and batch handling shared by both consumers.

### Modified Capabilities
<!-- None. The legacy changes are archived and are not modified. -->

## Impact

- **Target repo**: `../CC_SUIT_MAESTRA` (agent `cc-maestra-agent`), branch from `main`. Nothing outside `openspec/changes/pos-master-tenant-store-registry/` is touched in this specs repo.
- **Depends on**: `pos-platform-dev-environment` (repo scaffold, PostgreSQL in Docker, Liquibase runner, CI skeleton; owned by agent G1), `pos-admin-tenant-lifecycle` (provider of K1; soft dependency for unit tests, a simulator replaces it), `pos-tenant-admin-store-registry` (provider of K3 in `CC_SUIT_TENANT_ADMIN`, decision D-R1; needed for the contract tests of task group 10, not for the unit and integration tests).
- **Unblocks**: `pos-master-catalog-core` (uses `withTenant`, `tenant_ref`, the change counter and the partition-created hook), `pos-master-price-engine` (uses `StoreDirectory`), `pos-master-terminal-feed`.
- **Contracts touched**: K1 (consumed), K3 (consumed). Consumer-side contract copies and tests are added; provider schemas stay in the provider repositories (`CC_SUIT_ADMIN/contracts/k1/`, `CC_SUIT_TENANT_ADMIN/contracts/k3/`).
- **Data**: new tables `tenant_ref`, `tenant_change_counter`, `store_ref`, `processed_event` (tenant-scoped, RLS) and `rejected_event` (operations table, not exposed to tenant roles).
