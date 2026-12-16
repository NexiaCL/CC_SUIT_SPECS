## ADDED Requirements

### Requirement: The relay publishes K3 events to the queue of its customer
In AWS (`ADAPTERS=aws`) the relay of the tenant admin SHALL publish each K3 event of the outbox by sending its envelope, as JSON, as the body of a message to the event queue of the same customer. The message group SHALL be the store of the event and the deduplication id SHALL be the id of the event. The publisher SHALL resolve only after SQS accepted the message, and an event SHALL be marked published only then.

#### Scenario: An event is published
- **WHEN** the outbox holds a `store-created` event and the queue is configured
- **THEN** one message with the envelope as its body is sent with the store as group and the event id as deduplication id, and the event is marked published

#### Scenario: SQS refuses or does not answer
- **WHEN** the send fails
- **THEN** the event stays unpublished, the run stops at that event, only the type of the error is logged and the next run tries again

#### Scenario: The same event is sent twice
- **WHEN** a run is repeated after a failure that came after SQS accepted the message
- **THEN** the deduplication id lets the queue drop the second copy and the master applies it once

### Requirement: Only the events the master consumes are sent
The publisher SHALL send the store events (`store-created`, `store-changed`, `store-closed`) and SHALL resolve, without sending a message, any other event type, so that the relay marks it published and the master queue holds only what the master can apply. The publisher SHALL not be the reason an event is lost: the replay command republishes events when a consumer of another type exists.

#### Scenario: A terminal event
- **WHEN** the outbox holds a `terminal-created` event
- **THEN** no message is sent for it and it is marked published

#### Scenario: A store event next to a terminal event
- **WHEN** the batch holds both
- **THEN** only the store event is sent, in order

### Requirement: Without a queue the relay waits, it does not fail
The relay SHALL read the URL of the event queue at start from the parameter the run records for the customer. When the parameter does not exist the relay SHALL publish nothing, leave every event in the outbox and finish with a message that says the queue is not configured yet, and SHALL NOT fail the invocation.

#### Scenario: The customer has no master stack yet
- **WHEN** the relay runs before the step `maestra-services` has recorded the queue
- **THEN** it publishes 0 events, the outbox is untouched and the run succeeds

#### Scenario: The queue appears
- **WHEN** the parameter exists on the next run
- **THEN** the backlog of the outbox is published in order

### Requirement: The relay may send to its own customer's queue only
The role of the relay SHALL allow `sqs:SendMessage` on the event queue of its own customer and no other SQS action or queue.

#### Scenario: Another customer's queue
- **WHEN** the relay of one customer is given the URL of the queue of another
- **THEN** the send is denied by IAM and nothing is published
