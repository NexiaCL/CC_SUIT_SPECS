## Why

The stores of a customer are created in the tenant admin (`CC_SUIT_TENANT_ADMIN`) and the product master (`CC_SUIT_MAESTRA`) keeps a read-only replica of them (`store_ref`), fed by the K3 events `store-created`, `store-changed` and `store-closed`. In AWS that delivery does not exist: the relay of the tenant admin (`k3Relay`) has no publisher for AWS (`ADAPTERS=aws` fails with `ConfigurationError`, its schedule is disabled), and the customer stack of the master drops its event queue and its consumer on purpose. So the master of `dealer` knows no store, and every place that needs one is empty: the store selector of "Test a price", the store scope of price-list assignments and overrides, and the store scope of barcodes and scale patterns. The user reported it on 2026-12-15 and chose the lasting fix over a one-off seed (OQ-1 of `qa-release-and-platform-state`, now decided).

## What Changes

- **An AWS publisher for the relay (tenant admin).** `SqsEventPublisher` implements the `EventPublisher` port: it sends each K3 envelope as the body of a message to the event queue of the same customer, with the store id as message group and the event id as deduplication id, and resolves only when SQS accepted it (at-least-once, as the port requires). Without the queue configured the relay publishes nothing and says so, instead of failing every minute.
- **The event queue and its consumer in the customer stack (master).** The customer template keeps the FIFO queue with its dead-letter queue and the function `eventConsumer`, with the permissions of the queue only and the consumer database role; their names follow the customer (`<alias>-<env>-maestra-events.fifo`). The stack outputs the queue URL.
- **The run records where the queue is.** After the stack of the master is deployed, the step `maestra-services` writes the queue URL under `/ccsuite/<env>/tenants/<alias>/maestra/events-queue-url`; the relay reads it at start like its other values. The relay runs from the first minute and publishes nothing until the parameter exists.
- **Permissions.** The role of the relay may `sqs:SendMessage` on the event queue of its own customer only; the role of the consumer may read and delete from its own queue only; the executor and the runtime boundary already allow SQS and SSM under the environment, which a test pins.
- **The schedule is enabled** in the customer stack of the tenant admin; the backlog of the outbox flows when the queue appears and the master applies it by source version, so a duplicate or a late event changes nothing.
- **Rollout to `dealer`.** A manifest with the new `tenant-admin-api` and `maestra` versions, the steps `tenant-admin-api` and `maestra-services` re-run (and `smoke-checks`), and a check that the stores of `dealer` appear in "Test a price". The same happens for any later customer with no manual step.
- **Not changed**: the K3 event format and its schemas, the apply rules of the master, K1 (the `tenant-activated` event still reaches the master by `tenantBootstrap`), the console, the price and barcode APIs.

## Capabilities

### New Capabilities
- `k3-aws-event-publisher`: how the relay of the tenant admin publishes K3 events to the event queue of its customer in AWS.
- `master-customer-event-queue`: the event queue, the dead-letter queue and the consumer of the master inside each customer stack, and the recording of the queue URL by the run.
- `store-replica-delivery`: the end-to-end behaviour: a store created, changed or closed in the tenant admin reaches the replica of the master and its consoles.

### Modified Capabilities
<!-- None in openspec/specs: the capabilities this builds on (K3 outbox and relay of the tenant admin, store replica of the master, tenant provisioning run) are still change deltas that are not archived. -->

## Impact

- `CC_SUIT_TENANT_ADMIN/backend`: a new adapter `src/adapters/sqs-event-publisher.ts` and its composition for `ADAPTERS=aws`, the config of the queue, the relay handler, the customer template (IAM statement, enabled schedule), tests and docs.
- `CC_SUIT_MAESTRA/backend`: the customer template keeps the queue, the dead-letter queue and `eventConsumer` and their IAM, `serverless.yml` outputs, the consumer environment, tests and `docs/aws-runtime.md`.
- `CC_SUIT_ADMIN/backend`: the step `maestra-services` records the queue URL (`TENANT_PARAMETERS`), the executor policy test, the docs.
- AWS (`qa`): one FIFO queue pair and one Lambda per customer for the master; SQS sends from the relay role. No new account-level resource.
- Customers: stores that exist already reach the master when the customer is repinned; no data migration.
