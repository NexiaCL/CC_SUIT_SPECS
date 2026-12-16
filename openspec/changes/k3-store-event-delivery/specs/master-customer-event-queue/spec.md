## ADDED Requirements

### Requirement: Each customer stack of the master has an event queue and a consumer
The customer stack of the master SHALL contain a FIFO queue named `<alias>-<environment>-maestra-events.fifo` with a dead-letter queue, and the function `eventConsumer` reading it, with the consumer database role. The consumer SHALL apply the K1 and K3 events it receives with the rules it already has, report only the failed records of a batch and leave the other messages acknowledged. The stack SHALL output the URL of the queue.

#### Scenario: The stack deploys
- **WHEN** the customer stack of the master is deployed
- **THEN** the queue, its dead-letter queue and the function `eventConsumer` exist and the output `EventQueueUrl` is set

#### Scenario: A store event is applied
- **WHEN** a `store-created` message reaches the queue of a customer whose partition exists
- **THEN** the store appears in `store_ref` of that customer and the message is deleted

#### Scenario: The partition does not exist yet
- **WHEN** a store message arrives before the tenant partition exists
- **THEN** the record is reported as failed, the queue redelivers it, and after the partition exists it is applied

#### Scenario: A message that cannot be applied
- **WHEN** a message is rejected for a reason a retry cannot fix
- **THEN** it is recorded as rejected and acknowledged, and a message that keeps failing goes to the dead-letter queue after the configured receives

### Requirement: The consumer reads its own queue only
The role of the consumer function SHALL allow receiving, deleting, changing visibility and reading attributes of the event queue of its own customer, and no other SQS resource. The customer template SHALL keep dropping the broad SQS statements of the packaged stage and add exactly this one.

#### Scenario: Template check
- **WHEN** the customer template is generated
- **THEN** its role holds one SQS statement scoped to the event queue and its dead-letter queue, and no SQS statement on `*`

### Requirement: The run records the queue URL
After the stack of the master is deployed, the step `maestra-services` SHALL write the URL of the event queue to `/ccsuite/<environment>/tenants/<alias>/maestra/events-queue-url` and SHALL fail with a clear code when the stack does not report it. A retry SHALL write the same value again.

#### Scenario: Recording
- **WHEN** the stack reports `EventQueueUrl`
- **THEN** the parameter holds that URL

#### Scenario: A stack without the output
- **WHEN** the stack of the master has no `EventQueueUrl`
- **THEN** the step fails with `event_queue_missing` and the customer is not activated
