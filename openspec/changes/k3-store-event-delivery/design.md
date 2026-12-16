## Context

The tenant admin writes every store change to an outbox (K3 events) inside the same transaction, and the relay (`k3Relay`, `rate(1 minute)`) reads the outbox with its own database role and hands each event to an `EventPublisher` (`publish(event)` resolves only after the event is durably handed over, at-least-once). Only a local adapter exists (a JSON-lines file, `npm run relay:once`); in AWS (`ADAPTERS=aws`) there is none, so the relay fails with `ConfigurationError` and the schedule of every customer is disabled.

The master has `eventConsumer`, an SQS handler that applies K1 and K3 events (`createSqsHandler`: the body of the message is the envelope; a transient failure, `UNKNOWN_STORE` and `UNKNOWN_TENANT` are reported so the queue redelivers; every other rejection is acknowledged). K3 is applied by source version (the highest wins, duplicates and reordering are tolerated). The consumer and its FIFO queue with a dead-letter queue exist in `serverless.yml`, but the customer template removes them (`customer-template.ts` drops every SQS statement because "the K1 consumer is not deployed"), and the K1 event reaches the master another way (`tenantBootstrap` reads it from SSM).

Each Lambda of a customer reads its own database role and its values from SSM at start (`customerEnvironmentFor(spec)`, with the specifications in `tenant-environment-spec.ts`): the master already has `maestraJobSpec('consumer')`; the relay has `TENANT_ADMIN_RELAY_SPEC`. The stack order of a run is `tenant-admin-api`, `tenant-admin-web`, `maestra-services`, `catalogue-web`, `smoke-checks`, `activate`: the tenant admin stack is deployed before the master one, so it cannot reference the queue of the master with `Ref`.

## Goals / Non-Goals

**Goals:**
- A store created, changed or closed in the tenant admin of any customer reaches the replica of the master of that customer with no manual step.
- Delivery fails closed and never crosses customers.
- The existing customer (`dealer`) receives its stores by being repinned.

**Non-Goals:**
- K1 (`tenant-activated`) delivery: it keeps its SSM path.
- A different transport (EventBridge, SNS): SQS FIFO is what the master already has.
- Alarms or dashboards on the dead-letter queue (noted as a follow-up).
- Delivery of other K3 events (devices, terminals) beyond what the master already consumes.

## Decisions

**D1. The tenant admin sends to the SQS queue of the master of the same customer.** One publisher, `SqsEventPublisher`, implements `EventPublisher` with `SendMessage` (`MessageGroupId` = store id, `MessageDeduplicationId` = event id, body = the envelope as JSON). A failure rejects, the relay stops at that event and the next run retries; the dedup id makes a repeat harmless. Alternative rejected: the master pulls from the tenant admin (a new inbound API and credentials between units).

**D2. The queue is deterministic and its URL is recorded by the run, read lazily.** The queue name is `<alias>-<env>-maestra-events.fifo`. The tenant admin stack is deployed first, so it takes no reference: the step `maestra-services` writes the URL (an output of the master stack) to `/ccsuite/<env>/tenants/<alias>/maestra/events-queue-url`, and the relay reads it at start through the same SSM loader as its other values (a new optional per-customer value in the specification). When the value is missing the relay publishes nothing and succeeds (D3). Alternative rejected: computing the URL from the account and the region in the relay (it would work, but it hides the dependency and breaks if the name changes); the recorded value is also what an operator reads.

**D3. A relay without a queue waits.** The schedule is enabled from the first minute of a customer. Until the parameter exists the relay logs `queue not configured` and returns `published: 0`. This avoids a step that enables the rule afterwards and a window of failing runs.

**D4. Least privilege.** The relay role gets `sqs:SendMessage` on `arn:aws:sqs:<region>:<account>:<alias>-<env>-*-events.fifo`-shaped ARN of its own customer; the consumer role gets receive, delete, change visibility and get attributes on its queue and the dead-letter queue. The customer template keeps dropping the packaged broad statements and adds these two exact ones; a test pins that no SQS statement allows `*`. The executor (`sqs:*` under the stack-name pattern) and the runtime boundary are checked by the existing policy tests, extended.

**D5. The master template keeps the queue and the consumer.** `toMaestraCustomerTemplate` stops removing `EventQueue`, `EventDeadLetterQueue` and `eventConsumer`, renames the queue by the customer (`<Stage>-<Environment>-maestra-events.fifo`), gives the consumer the consumer database role (`maestraJobSpec('consumer')` through `customerEnvironmentFor`, like `tenantBootstrap`, not `process.env`), the layers and the VPC settings, and adds the output `EventQueueUrl`. The existing tests of the template, which pin what is removed, change with it.

**D6. FIFO is kept.** The master queue is FIFO because K1 comes from a FIFO topic. K3 events apply by version so order is not required, but the queue already exists and ordering per store is a free guarantee; the group is the store id so stores do not block each other.

**D7. Replay of the backlog.** The outbox keeps what was never published (the relay failed since the customer was created). When the queue appears the relay drains it in batches (`RELAY_BATCH_SIZE`) and the master applies each event; `UNKNOWN_TENANT` is redelivered until the partition exists, so the order of the steps of a run does not matter.

**D8. One rollout order.** ADMIN first (the step that records the URL), then `tenant-admin-api` and `maestra`, then the three steps of `dealer` in order `tenant-admin-api`, `maestra-services`, `smoke-checks`, because `maestra-services` creates the queue and records it and the relay of the tenant admin only needs the queue to exist.

**D9. Only the events the master consumes go to its queue.** The outbox also holds terminal events (`terminal-created`, `terminal-changed`, `terminal-retired`) and the master has no consumer for them: sent to its queue they would be rejected as invalid and recorded as rejected rows for ever. The publisher therefore forwards the three store events and resolves, without sending, any other type, so the relay marks it published; the log counts them. Nothing is lost for good: the replay command republishes an event from the state when a consumer for terminals exists. Alternative rejected: sending everything and letting the master discard it (noise in `rejected_event` and one message per terminal event).

**D10. The permissions boundary and the deployment role must allow the queues.** The boundary of every role of a customer (`TenantRuntimeBoundary` of ADMIN) allowed only logs, SSM reads and network access, so the roles of the relay and the consumer would be denied even with their own statements; and the role CloudFormation assumes (`StackDeploymentRole`) could not create queues or event source mappings. ADMIN adds both, and the tagging of the event source mapping that CloudFormation does when it creates one (`lambda:TagResource`, `UntagResource` and `ListTags` on `event-source-mapping:*`; found in the first rollout, which rolled back with a tagging permission error), scoped to `*-<env>-maestra-events*` and to the functions of the environment, with a test for each; a contract test of the master compares its template with that policy.

## Risks / Trade-offs

- [The relay sends before the consumer exists] → the queue is created by the same stack as the consumer; messages wait in it and the consumer drains them.
- [A poison message] → after the configured receives it goes to the dead-letter queue; nothing alerts on it yet (follow-up).
- [IAM for a name pattern is too wide or too narrow] → tests on the generated policies and a real check in `qa` that a send to another customer's queue is denied.
- [Two units change a shared concept (a per-customer SSM value)] → the specification type gets one optional field with its own test in each repo; the name of the parameter is a constant of ADMIN and a constant of the tenant admin that a contract test compares.
- [The customer template drops what it should keep] → the template tests enumerate the resources and the statements.
- [A late or duplicated event changes the replica] → the apply rule by source version already ignores both (tested in the master).

## Migration Plan

1. Deploy ADMIN with the step that records the URL (its pipeline).
2. Merge the tenant admin and the master changes to `qa`; both pipelines publish.
3. Repin `dealer` and re-run `tenant-admin-api`, `maestra-services` and `smoke-checks`; the queue and the consumer appear, the URL is recorded, the relay publishes the backlog.
4. Check in the console that the stores of `dealer` appear in "Test a price".
5. Rollback: repin to the previous manifest and re-run the steps; the outbox keeps the events, nothing is lost.

## Open Questions

- **OQ-K3-1**: whether a standard queue is enough and FIFO only costs throughput; FIFO is kept because it already exists (D6).
- **OQ-K3-2**: who watches the dead-letter queue (a follow-up change with an alarm).
- **OQ-K3-3**: the relay schedule `rate(1 minute)` is a working value (OQ-SA5); a store appears in the master within about a minute.
