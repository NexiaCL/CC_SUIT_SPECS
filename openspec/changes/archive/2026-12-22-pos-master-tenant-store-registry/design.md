# Design: Tenant partition and store registry replica (roadmap 1.1)

Target repo: `../CC_SUIT_MAESTRA` (agent `cc-maestra-agent`). Sources: `docs/pos-platform/04-roadmap.md` section 5.1 (increment 1.1), `02-technical-architecture.md` sections 3.3 to 3.5 and 4.6 (K1, K3, ADR-001, ADR-006), `03-phase1-product-master-data-model.md` B1, B2, B3.2, `answers.md`.

## Context

The master holds tenant business data in a pooled PostgreSQL database with forced row-level security (accepted ADR-001). It does not own tenants (platform admin unit) or stores (store registry in `CC_SUIT_TENANT_ADMIN`, decision D-R1). It receives them as events, at-least-once, possibly out of order and duplicated (ADR-006, option X2). Contract rules that bind this change:

- Tenant ids are generated in the admin unit, store ids in the store registry of `CC_SUIT_TENANT_ADMIN`. Both are immutable (Document 3 section 3.3, rule 4).
- The master and the POS keep working with the last known tenant state if the admin unit is down. The admin unit is never in the sale path (rule 2).
- Entitlement limits are enforced by the registry at store creation and never block selling (rule 3).
- Events carry an id, a tenant id, a version and a schema version, and consumers are idempotent on the id (section 3.5).
- The tenant key always comes from a verified source (token for the API, the verified envelope for events), never from a request body (ADR-001 item 1).

## Goals / Non-Goals

**Goals**

- Create a tenant partition exactly once per tenant, from K1.
- Keep a faithful, read-only `store_ref` replica from K3, tolerant of duplicates and reordering.
- Put in place, once, the tenant-isolation base that every later table uses (`withTenant`, roles, forced RLS, cross-tenant harness).
- Be testable with no queue, no admin unit and no tenant administration unit (simulators as test doubles of the real contracts).

**Non-Goals**

- Creating or editing stores, legal entities, terminals (stores belong to `CC_SUIT_TENANT_ADMIN`).
- Enforcing entitlements (done at store creation in `CC_SUIT_TENANT_ADMIN`, `pos-tenant-admin-store-registry`). The master only records the snapshot and reports excess.
- Suspension, reactivation or deletion of tenants (open question OQ-R2).
- Fetching the full current tenant state from the K1 pull endpoint (OQ-R4).
- Catalogue, price, cost, feed, audit tables (later increments).
- The admin or POS side of K1/K3 (other changes).

## Decisions

### D1. Event-driven replica, handler decoupled from transport

A pure application service `applyTenantEvent(envelope)` and `applyStoreEvent(envelope)` hold all logic. A thin Lambda handler adapts an SQS batch to them. Tests call the services or the handler directly with envelopes built by simulators (test doubles of the K1 and K3 contracts). No test needs a queue. The queue itself (SQS/SNS on AWS, local emulation in Docker) is infrastructure from `pos-platform-dev-environment`. The handler returns `batchItemFailures` so one poison message does not block the batch.

### D2. What "tenant partition" means in a pooled database

With a shared schema and `tenant_id` on every row (B1, B2), a partition is not a physical object. It is:

1. one `tenant_ref` row (tenant id, country code, country profile version, entitlement snapshot, activated-at, source event id);
2. one `tenant_change_counter` row starting at 0, the per-tenant source of `row_version` values (B1). It is created here because every later table needs it. The `change_feed` that reads it is increment 1.7;
3. the registered partition-created hooks, run in the same transaction. Hooks are an in-process list. This change registers none. Increment 1.2 registers the unit-of-measure template seeding.

All three happen in one transaction with the inbox row, so a crash leaves nothing half-created, and a replay finds the inbox row and does nothing.

`tenant_ref` is tenant-scoped (RLS: a tenant sees only its own row). An event for an unknown tenant is detected by running the lookup under the claimed tenant: no row means unknown. No bypass of RLS is needed.

### D3. Tenant-scoped data access (ADR-001 items 1 to 3)

- A module `withTenant(tenantId, fn)` opens a transaction, runs `SET LOCAL app.tenant_id = '<uuid>'` (via `set_config(..., true)`), runs `fn`, commits. The value is transaction-local, so a pooled or proxied connection returns to the pool with no tenant value (PoC-2 concern, tested here against the real pool configuration chosen in PoC-2 once known).
- Policies compare `tenant_id` to `current_setting('app.tenant_id', true)::uuid`. An unset value yields NULL, so nothing matches (fail closed).
- Tables use `ENABLE` and `FORCE ROW LEVEL SECURITY`, so the table owner is also subject to policies.
- Three database roles, none with `BYPASSRLS`: `maestra_owner` (runs Liquibase, owns objects), `maestra_app` (API; DML on tenant tables), `maestra_consumer` (event consumers; DML on tenant tables plus `rejected_event`). Names are working names.
- `tenant_id` is the first column of every PK, unique constraint, foreign key and index (B1, B2). Unique constraints never span tenants.

### D4. Event envelope (consumer-side contract, X2)

```
{ eventId: uuid, eventType: string, tenantId: uuid, occurredAt: ISO-8601 UTC,
  version: integer >= 1, schemaVersion: integer >= 1, data: object }
```

- `version` is the per-aggregate version assigned by the producer: for a store, a counter that increases with each change of that store, starting at 1.
- Provider schemas live in the provider repositories (section 3.5): K1 in `CC_SUIT_ADMIN`, K3 in `CC_SUIT_TENANT_ADMIN` (`pos-tenant-admin-store-registry`, `contracts/k3/`). The master keeps a consumer-side copy under `contracts/consumed/k1/` and `contracts/consumed/k3/` and validates simulator output against it. A consumer-driven contract test asserts the copy matches what the consumer reads, and a second contract test validates the provider's golden examples against the consumer-side copy (task group 10). The simulator is the test double of the real K3 contract and must stay equal to the provider's examples.
- Only `schemaVersion` 1 is supported. Any other value is rejected and recorded (`UNSUPPORTED_SCHEMA_VERSION`).

Wire formats, aligned with the providers (job 007, resolves OQ-S1 of `pos-tenant-admin-store-registry`). The envelope above is the master's internal (canonical) form. The two providers publish different wire spellings and the consumer reads each as the provider publishes it, then maps it to the canonical form in one place (`src/events/envelope.ts`):

- **K1** (`CC_SUIT_ADMIN/contracts/k1/`, published, merged): snake_case envelope `event_id`, `event_type`, `schema_version`, `tenant_id`, `version`, `occurred_at`, and the body under `payload`. Payload of `tenant-activated`: `alias`, `country_code`, `country_profile_version`, `entitlements_version`, `entitlements` (flat keys with integer or boolean values, for example `max_stores`, `max_terminals`, `module.pos`). The master reads `country_code`, `country_profile_version` and `entitlements` only. `alias` and `entitlements_version` are not stored.
- **K3** (`CC_SUIT_TENANT_ADMIN/contracts/k3/`, `pos-tenant-admin-store-registry` D6): camelCase envelope as above, the body under `data`.

| Event | Body (canonical names) |
|---|---|
| `tenant-activated` (K1) | `countryCode`, `countryProfileVersion`, `entitlements` (object as received, for example `max_stores`, `max_terminals`) |
| `store-created` (K3) | `storeId`, `code`, `name`, `countryCode`, `legalEntityRef` (nullable) |
| `store-changed` (K3) | `storeId`, `code`, `name`, `countryCode`, `legalEntityRef` (full new state, not a patch) |
| `store-closed` (K3) | `storeId` |

Full state in `store-changed` makes replay and reordering safe: the highest `version` wins.

### D5. Idempotency and ordering

- `processed_event (tenant_id, event_id)` is the inbox, written in the same transaction as the effect. A second delivery finds the row and returns `DUPLICATE` with no change.
- For store events the effect is guarded by `source_version`: apply only when the incoming `version` is greater than `store_ref.source_version`. An older or equal version is recorded in the inbox with outcome `IGNORED_STALE` and changes nothing.
- A `store-changed` or `store-closed` that arrives before its `store-created` is rejected as `UNKNOWN_STORE` and recorded, and is not written to the inbox. A redelivery after the `store-created` has been applied then succeeds. The queue's retry and dead-letter policy is infrastructure (OQ-R5).
- `store-created` for an existing store id applies the same version rule (a replay is stale). A `store-created` whose `code` is already used by another store of the tenant is rejected `CODE_CONFLICT`.

### D6. Rejection record

`rejected_event (event_id, tenant_id_claimed, event_type, reason, first_rejected_at, last_rejected_at, attempts, resolved_at, raw_envelope)`, keyed on `event_id`, is upserted on every rejection. It is an operations table: `maestra_app` has no grant on it, and it carries no RLS because the claimed tenant may not exist. Only `maestra_consumer` and the owner can read it. It stores the envelope for diagnosis. Envelopes contain no secrets (assumption, OQ-R3). Reasons: `UNKNOWN_TENANT`, `UNKNOWN_STORE`, `UNSUPPORTED_SCHEMA_VERSION`, `INVALID_ENVELOPE`, `CODE_CONFLICT`, `IMMUTABLE_FIELD_CHANGE`, `STORE_RETIRED`.

### D7. Immutability of store identity

- `tenant_id` and `store_id` never change: a database trigger rejects any `UPDATE` that changes either, as a second wall behind the service.
- `country_code` of a store selects its country profile (B3.2) and prices are bound to the profile currency (V6, later). A `store-changed` that alters `country_code` is rejected `IMMUTABLE_FIELD_CHANGE` (assumption, OQ-R1).
- A `RETIRED` store is never removed (C4). It stays resolvable. A change event for a retired store is rejected `STORE_RETIRED` (assumption: no reopen, OQ-R1).

### D8. Store directory port

`StoreDirectory.getStore(tenantId, storeId)` returns the replica row or `NOT_FOUND`; `assertStoreAssignable(tenantId, storeId)` throws `STORE_NOT_FOUND` for an unknown or other-tenant id (same error, no existence leak) and `STORE_RETIRED` for a retired one. Increment 1.4 calls it when a price list is assigned to a store ("the store id in a price assignment must exist in the replica"). Nothing in this change creates price assignments, so the check is proven here at port level and again in 1.4.

### D9. Entitlements

The `entitlements` snapshot is stored on `tenant_ref` as received and is not interpreted, except one rule: if a `store-created` event brings the number of active `store_ref` rows above `entitlements.max_stores`, the master still applies it and writes a structured WARN log `ENTITLEMENT_EXCEEDED_OBSERVED` with tenant id, count and limit. The limit blocks creation at the registry. The master replica never blocks, and selling is never blocked (Document 3 section 3.3, rule 3).

### D10. Read API

`GET /v1/stores` (cursor pagination, `status` filter) and `GET /v1/stores/{storeId}` return replica rows to authorised tenant users. The tenant comes from the token claim. Another tenant's store id returns 404. There is no `POST`, `PUT`, `PATCH` or `DELETE` on stores. Response envelope per `docs/backend-standards.md`: `{ data, message }` and `{ message, code }`. Decimal or money fields do not occur here. Scope names (`catalogue:read`) are working names (OQ-R6).

### D11. Local and test environment

PostgreSQL in Docker and Liquibase come from `pos-platform-dev-environment`. Integration tests run against a real PostgreSQL (not mocks) because RLS, triggers and constraints are the subject. Each test file creates its own tenants with random UUIDs and cleans up by tenant. Unit tests of services use in-memory fakes of ports.

## Implementation notes (job 007, recorded per AGENTS.md section 7)

Where the build differs from the text above, the build follows the scaffold of `pos-platform-dev-environment` or the providers as published. None of these changes a requirement or a scenario.

| Topic | Text above | As built | Reason |
|---|---|---|---|
| Owner role (D3) | `maestra_owner` | `maestra_migrator` | The scaffold already names the owner and migrator role this way. `maestra_app` and `maestra_consumer` as written. |
| Role creation (D3, task 1.2) | Changelog `001-roles.sql` | `docker/initdb/01-roles.sql` (local) or the infrastructure bootstrap (cloud) | The changelog runs as the migrator, which cannot create roles. Passwords stay out of code and changelogs. |
| Changelog numbering | `001` to `004` | `0002-tenant-ref`, `0003-event-tables`, `0004-store-ref` after `0001-baseline` | Repository changelog convention (four digits, gapless). |
| Wire names (D4) | camelCase and `data` for both contracts | K1 snake_case with `payload` and flat entitlement keys (`max_stores`), K3 camelCase with `data` | The K1 provider is merged and publishes those names. The update is in D4, D9 and the specs above. |
| Foreign keys | FK of `store_ref` to `tenant_ref` | The FKs of `tenant_change_counter`, `processed_event` and `store_ref` to `tenant_ref` cascade on delete | Lets a test or an operator remove a tenant by id as the owner. No application role holds `DELETE`. |
| Inbox write (D5) | Insert, effect | `claim` first (`INSERT ... ON CONFLICT DO NOTHING`, so a concurrent duplicate waits and then reports `DUPLICATE`), then `setOutcome` for `IGNORED_STALE` and `IGNORED_EXISTING`. `maestra_consumer` holds `UPDATE (outcome)`. | Makes the concurrent-duplicate scenario hold. A rejection rolls the transaction back, so rejected events never reach the inbox. |
| Tenant creation (D2) | Check then insert | `INSERT ... ON CONFLICT DO NOTHING` on `tenant_ref`; the inbox row is written after it (its FK) | Same concurrency reason. |
| Immutability trigger (D7) | Trigger on `UPDATE` | `AFTER UPDATE` row trigger | The row-level security check of a cross-tenant move reports first (SQLSTATE 42501), the trigger reports identity and country changes (55000). |
| Rejection record (D6) | Raw envelope stored | Raw envelope stored after redacting members named like authorization, token, password, secret, credential, key | Spec: no secrets in records. Messages over 32 KB keep a 2 KB preview. |
| Read API (D10, task 8.6) | Scope `catalogue:read` | K2 tenant tokens have `roles` and `scopes` of type tenant, store or terminal, and no permission claim. Roles `tenant-owner`, `catalogue-manager`, `catalogue-reader` grant the working permission `catalogue:read` (`src/auth/permissions.ts`). | See `contracts/consumed/OPEN_ITEMS.md`, OQ-K1-3. |
| Read API shape | `{ data, message }` | Lists add a sibling `pagination: { limit, nextCursor }` (backend standards). Write methods on the two paths answer 405 with `Allow: GET`. Other paths answer 404 `NOT_FOUND`. | Spec allows 404 or 405. |
| Local invocation (task 9.5, 13.2) | `serverless invoke local` | `npm run simulate` and `npm run consume:local` run the same SQS handler; `serverless.yml` is declarative and tested | The Serverless Framework is not a dependency of the scaffold. |
| Contract tests 10.3 and 10.4 | Against the K3 provider examples | Deferred to the integration step (`pos-tenant-admin-store-registry` runs in parallel). The K1 half is done (`tests/contracts/provider-k1-examples.test.ts`). | Dependency order. |

## Relation to legacy changes

The legacy changes `tenant-users-centralization`, `cc-suite-tenant-identity`, `saas-platform-foundation` and `pos-punto-de-venta` are archived and the platform is built from zero. This change is in a separate repository with its own PostgreSQL database and shares no code, schema or tenant table with the old suite. The archived changes are not edited.

## Risks and trade-offs

| Risk | Mitigation |
|---|---|
| Events authenticity: a forged event could create a tenant | The queue is reachable only by the producer role through IAM. Event signing is an open question (OQ-R3). The master ignores any tenant id in an API request body. |
| `tenant_change_counter` row becomes a write hotspot | Acceptable for the example scale. Measured in increment 1.9. Alternative (sequence per tenant) is rejected because sequences cannot be created per tenant cheaply. Revisit in 1.7. |
| Provider and consumer drift apart (K3 provider is `CC_SUIT_TENANT_ADMIN`, decision D-R1) | The consumer depends only on the K3 envelope. Contract tests run against the provider's golden examples. The simulator is the only producer in unit and integration tests and is the test double of the real contract. |
| `SET LOCAL` pattern unsafe behind some proxies | Covered by the transaction-leak test and by PoC-2. |

## Open questions

| Id | Question | Default used here |
|---|---|---|
| OQ-R1 | Can a store change country or be reopened after closing? | No to both. Rejected and recorded. |
| OQ-R2 | What does the master do on tenant suspension, reactivation or closure events? | Not handled. Only `tenant-activated` exists in this change. |
| OQ-R3 | Exact K1 and K3 payloads, event authenticity (signing), absence of secrets in envelopes | Shapes of D4. Consumer-side copy of the schema. No signing. |
| OQ-R4 | Is the K1 pull endpoint (full current state) needed at start-up or for recovery of missed events? | Not used. |
| OQ-R5 | Retry count and dead-letter policy of the queues | Infrastructure default of `pos-platform-dev-environment`. |
| OQ-R6 | Permission names and roles able to read stores (OQ-D4-23) | `catalogue:read` scope, working name. |
| D-R1 (decided) | Where the store registry lives | `CC_SUIT_TENANT_ADMIN` owns it and publishes K3 (decision round 4). Dependency: `pos-tenant-admin-store-registry` for contract tests. |
