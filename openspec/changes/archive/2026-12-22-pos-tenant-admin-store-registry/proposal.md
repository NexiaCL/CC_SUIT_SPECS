# Tenant Administration Store Registry (Stores as an Attribute of the Tenant)

## Why

Decision D-R1 (`factory/jobs/003-pos-platform-discovery/answers.md`, decisions round 4, 2026-12-03):
stores (sucursales) are an attribute of each customer and live in `CC_SUIT_TENANT_ADMIN`. That unit owns
the store registry and publishes the store events of contract K3. Customers create their own stores
through the platform (OQ-1, self-service). The product master (`pos-master-tenant-store-registry`,
roadmap increment 1.1) and later the POS consume those events and need a read API and a way to recover
missed events.

This change delivers the store registry backend of `CC_SUIT_TENANT_ADMIN` and nothing else of that
unit: self-service store creation, immutable store ids, store states and country binding, the check of
the store limit against the K1 entitlements (the limit is enforced here, never in the master), K3 events
through a transactional outbox, a read API and a replayable event feed, per-tenant authorization and
audit. It is the provider side of the contract whose consumer side is increment 1.1.

## What Changes

- **Store registry**: a store belongs to one tenant, has a server-generated immutable id, a code unique
  per tenant, a name, the country of the tenant and a state `active` or `closed`. Created, renamed and
  closed by the tenant's own administrator. No store is ever deleted.
- **Entitlement limit**: a `tenant_ref` snapshot fed by K1 events (`tenant-activated`,
  `tenant-suspended`, `tenant-reinstated`, `tenant-entitlements-changed`) holds `max_stores`. Creating a
  store is refused when the number of `active` stores equals the limit. The check and the insert are
  serialised per tenant so concurrent requests cannot exceed the limit. The limit never blocks reads.
- **K3 events**: `store-created`, `store-changed`, `store-closed` written to an outbox in the same
  transaction as the change, published at-least-once in order per tenant, idempotent on event id, with
  versioned JSON schemas and golden examples in `contracts/k3/` and a replay kit for consumers.
- **Replay**: the event log is never deleted. A per-tenant feed with a cursor and an operator command
  that re-publishes a range with the original event ids let consumers recover missed events.
- **Read API**: `GET /v1/stores` and `GET /v1/stores/{storeId}` for tenant users, and a service-key read
  of the full store state of a tenant for the master and the POS.
- **Per-tenant authorization**: the tenant comes only from the verified K2 token. Writes need the role
  `tenant_admin`. Forced row-level security on every tenant table, isolation tests from the harness.
- **Audit**: append-only store audit written in the same transaction as the change.
- **Liquibase** changesets for every table, local Docker PostgreSQL, TDD tasks.

Out of scope, listed as later changes in the open questions of `design.md`: the Angular console (change `pos-tenant-admin-console-web`), users
and roles administration, legal entity and its
binding to a store, store attributes beyond code, name and country (address, time zone, opening hours),
billing and metering, AWS deployment. The terminal registry and terminal enrolment are no longer open:
round 5 of `answers.md` (2026-12-03) places them in this same unit and they are specified in the change
`pos-tenant-admin-terminal-registry`, which depends on this one (see Impact).

## Capabilities

### New Capabilities

- `store-registry`: store record, immutable id, code and name rules, states, country binding.
- `tenant-entitlement-limit`: the K1-fed tenant snapshot and the store limit check.
- `store-events-k3`: event envelope, outbox, relay, schemas, replay feed and replay command.
- `store-read-api`: tenant read API and the service read of full state.
- `store-access-and-audit`: token verification, roles, tenant isolation and the append-only audit.

### Modified Capabilities

None.

## Impact

- **Target repository**: `../CC_SUIT_TENANT_ADMIN`, domain agent `cc-tenant-admin-agent`. Branch `main`.
- **Depends on**: `pos-platform-dev-environment` (task groups 1 to 8 and tasks 10.6 to 10.11: scaffold,
  roles, harness and data-access module for `CC_SUIT_TENANT_ADMIN`) and `pos-admin-tenant-lifecycle`
  (provider of K1 events and of the K2 token and key set).
- **Depended on by**: `pos-master-tenant-store-registry` (consumes K3; its contract tests run against
  this change's schemas and examples), `pos-tenant-admin-terminal-registry` (terminals belong to a store;
  it reuses `tenant_ref`, the K1 consumer, the outbox and relay pattern, the roles and the harness, and adds
  `max_terminals` to the K1 snapshot), `pos-tenant-admin-fleet-dashboard` (stores of the fleet view), and later
  the POS unit and the Angular console.
- **Contracts published**: K3 (store events and pull). **Consumed**: K1, K2.
- **Data**: new tables `tenant_ref`, `store`, `store_event`, `store_audit`, `processed_event` (tenant
  scoped, RLS) and `rejected_event` (operations table).
- **Legacy**: the legacy changes are archived and the platform is built from zero. Nothing outside
  `openspec/changes/pos-tenant-admin-store-registry/` is touched in this specs repository.
