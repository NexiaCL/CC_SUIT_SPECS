## ADDED Requirements

### Requirement: K1 events are published to an SNS FIFO topic, ordered per tenant
`SnsEventPublisher.publish(event)` SHALL publish the envelope as a JSON message to the topic of `K1_EVENTS_TOPIC_ARN` with `MessageGroupId` equal to `tenant_id`, `MessageDeduplicationId`
equal to `event_id` and the message attribute `event_type`, and SHALL resolve only after SNS accepted it, so `publishPending` marks the event published only then (at-least-once, design D7 of the
admin unit).

#### Scenario: One event
- **WHEN** an envelope of tenant `T` and event id `E` is published
- **THEN** SNS receives one message with group `T`, deduplication id `E` and the envelope as body

#### Scenario: The topic refuses
- **WHEN** SNS rejects the message
- **THEN** `publish` rejects, the relay stops and the event stays unpublished

#### Scenario: The same event twice
- **WHEN** the relay publishes an event whose mark failed
- **THEN** it is sent again with the same deduplication id, so the topic delivers it once inside its five-minute window

### Requirement: The topic is owned by the stage template
`template-<stage>.yml` SHALL create the FIFO topic `ccsuite-<stage>-admin-k1-events.fifo` and write its ARN to `/ccsuite/<stage>/admin/k1-events-topic-arn`, which `params.<stage>.yml` reads.

#### Scenario: Owner of the parameter
- **WHEN** the SSM names read by the params files are checked
- **THEN** `k1-events-topic-arn` is created by the template and the ownership test passes
