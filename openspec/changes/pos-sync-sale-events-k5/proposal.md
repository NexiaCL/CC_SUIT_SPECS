# POS sync sale events K5 (P13): K5 schema, golden examples, outbox in the ingest transaction, fake consumer

Job 027 (`factory/jobs/027-phase2-pos-and-signing`), change P13 of `architecture.md`. Roadmap increment 2.4 (events of C7 and C8). S-2 group B. Contract K5 `pos-sale-events` (`factory/config.yaml`, owner `cc-suit-pos`, consumer `cc-suit-maestra`).

- **Target repo**: `../CC_SUIT_POS` (domain agent `cc-pos-agent`).
- **Roadmap increment**: 2.4.
- **Wave**: 2, lane L5, second step after P12 and P05 (lane order P12, P05, P13, P16).
- **Depends on**: P12 `pos-sync-ingest-service` (the `onAccepted` hook of `createPgSyncReceiver`, `cloud-kit`, the `services/sync` composition).
- **Depended on by**: P20 (reads the same sale body paths), P23.
- **Frozen inputs** (consumed, never edited here):
  - `openspec/changes/pos-sync-upload-contract` (E5): design D4 (key string, kinds), D4a (S-1 amendment A-12: the `SALE` body root member `kind` is `SALE` or `RETURN`, `SALE_BODY_KINDS`), D5 (answers), D9 (acceptance matrix, so events are written only for newly accepted items), `packages/sync-core/src/contract` (`keyString`, kinds).
  - `openspec/changes/pos-terminal-store-contract` (E4): `EventLogEntry` shape (`seq`, `eventId`, `type`, `at`, `payload`) and `containsCardData`, because `AUDIT_EVENT` bodies are event log entries (E5 D4).
  - `openspec/changes/pos-device-credential-k2-extension` (E1): none beyond what P12 already uses; the relay is a service job with no caller token.
  - Provider code on `main`, read only, pattern to follow: `../CC_SUIT_TENANT_ADMIN/src/events/{relay.ts,pg-outbox-store.ts}` and `src/ports` `K3Envelope`, `EventPublisher`, `OutboxStore` (the K3 outbox relay with publish-then-mark, at-least-once), and `../CC_SUIT_TENANT_ADMIN/contracts/k9/schema-hashes.json` (drift pattern of schema hashes).
- **Owned paths** (lane L5, `parallel-plan.md` section 6): `contracts/k5/**`, `services/sync/src/events/**`, `services/sync/db/changelog/events/**` (range 0300 to 0399), `services/sync/tests/events/**`, and, as L5 owns the service, the wiring line in `services/sync/src/core/compose.ts` and the `k5Relay` function entry in `services/sync/serverless.yml`.

## Why

Sale events (C7), return events (A-12) and unknown-code events (C8) are the extension point for inventory, loyalty, ERP and catalogue data quality, with no coupling to the checkout. If events are written outside the ingest transaction a sale can be stored without its event, or an event can exist for a sale that rolled back. Writing the outbox row in the same transaction as the item makes the pair atomic, and the at-least-once relay with deterministic event ids makes consumers idempotent.

## What Changes

- **`contracts/k5/`**: envelope schema, three event schemas (`pos.sale.completed` for a body `kind` `SALE`, `pos.return.completed` for a body `kind` `RETURN`, and `pos.unknown-code.scanned`, version 1), golden examples, consumer expectations, the sale-body expectation (finding F-1, the single source that P01's tests also read), schema hashes and a README. Closed schemas, base-unit quantities (C5), decimals as strings, no card data.
- **Outbox in the ingest transaction**: table `k5_outbox`, a mapper from accepted `SALE` items (branching on the body root `kind`) and `AUDIT_EVENT` items to events, written through the `onAccepted` hook of P12. A sale that cannot be mapped is still accepted and leaves an `UNMAPPABLE` row with a reason.
- **Relay and fake consumer**: `publishPending` (publish then mark, stop at the first failure), a Lambda entry on a schedule and a CLI, an `EventPublisher` port with an in-memory fake and a fake consumer that is idempotent on `eventId` and checks the consumer expectations. No SNS or SQS adapter.

No change in the master, no new route, no UI.

## Capabilities

### New Capabilities

- `k5-event-contract`: schemas, ids, examples, consumer expectations, privacy.
- `k5-outbox-in-ingest`: table, mapper, atomicity with the item write, unmappable rows.
- `k5-relay-and-fake-consumer`: relay semantics, schedule, fake consumer, retention.

### Modified Capabilities

None.

## Impact

- `services/sync` gains 1 table and 1 scheduled function. `services/sync` already depends on `pg`. No new dependency (UUID v5 is `node:crypto` SHA-1; SHA-1 is used only to derive a name-based id, as RFC 4122 defines, not for security).
- `factory/config.yaml` already lists `pos-sale-events` with consumer `cc-suit-maestra`; no edit.
- Tax and SII statements: none.

## Open questions and findings (defaults in `design.md`)

OQ-P13-1 event id derivation; OQ-P13-2 which upload kinds produce events; OQ-P13-3 unknown-code event name and producer; OQ-P13-4 outbox retention; OQ-P13-5 returns (resolved by A-12: `pos.return.completed`). Findings F-1 to F-4: the sale body paths (P01), the unknown-code producer (P07), the platform-scoped relay read, the missing publisher adapter.
