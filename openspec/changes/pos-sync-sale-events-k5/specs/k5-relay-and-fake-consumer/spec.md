# Capability: k5-relay-and-fake-consumer

Publication of outbox rows and the in-repository consumer that proves the contract. Design D6.

## ADDED Requirements

### Requirement: Publish then mark, stop at the first failure
`publishPending` SHALL read up to `batchSize` rows of one tenant that are `PENDING` and unpublished in ascending `outbox_id`, call `EventPublisher.publish` for each in order, and set `published_at` only after the call returned. On the first failure it SHALL increment `publish_attempts` of that row, stop, and rethrow. It SHALL return the count published.

#### Scenario: Ordered publication
- **WHEN** 5 rows are pending and the publisher succeeds
- **THEN** the publisher SHALL receive the 5 envelopes in `outbox_id` order and `published_at` SHALL be set on all 5

#### Scenario: Stop at the first failure
- **WHEN** the publisher fails on the third row
- **THEN** rows 1 and 2 SHALL be published, row 3 SHALL have `publish_attempts` 1 and no `published_at`, rows 4 and 5 SHALL be untouched, and the error SHALL be rethrown

#### Scenario: Failed mark leads to a repeat with the same id
- **WHEN** the publisher succeeds for row 1 but the mark update fails, then the relay runs again
- **THEN** row 1 SHALL be published a second time with the same `eventId` and content

### Requirement: Cross-tenant discovery without bypassing RLS
`k5_tenants_with_pending(limit)` SHALL be a `SECURITY DEFINER` function owned by the migrator, executable by the application role, that returns at most `limit` tenant ids having at least one `PENDING` unpublished row and returns no other column. The relay SHALL read event content only inside `withTenant` of one tenant.

#### Scenario: Function leaks nothing else
- **WHEN** the application role runs the function with 3 tenants pending
- **THEN** it SHALL return 3 uuids and a direct `SELECT` on `k5_outbox` without a tenant value SHALL return 0 rows

#### Scenario: Tenants are processed separately
- **WHEN** tenant A has a failing publisher row and tenant B has a good row
- **THEN** one pass SHALL publish B's row and report A's failure

### Requirement: Schedule and local run
`services/sync/serverless.yml` SHALL declare a function `k5Relay` with `schedule: rate(1 minute)` that processes at most 20 tenants and 100 rows per tenant per invocation, and `npm run k5:relay` SHALL run one pass against the local database with the in-memory publisher printing counts only. Both SHALL log counts and the age in seconds of the oldest pending row, and no payload.

#### Scenario: Pass limits
- **WHEN** 25 tenants have pending rows and one pass runs
- **THEN** 20 tenants SHALL be processed and the next pass SHALL process the rest

#### Scenario: Backlog age is logged
- **WHEN** the oldest pending row is 90 seconds old
- **THEN** the log line SHALL contain `oldestPendingSeconds` 90 and no payload text

#### Scenario: Backlog age is logged when the publisher fails
- **WHEN** the oldest pending row is 90 seconds old and the publisher fails for its tenant (the broker is down, or the function has no broker adapter)
- **THEN** the log line SHALL still contain `oldestPendingSeconds` 90, because a failing publisher is the case in which the backlog grows

### Requirement: Fake consumer
`services/sync/src/events/fake-consumer.ts` SHALL implement the `EventPublisher` port as an in-memory consumer that validates each envelope against the K5 schemas and the consumer expectations, stores the first delivery of each `eventId`, counts duplicates, and refuses an envelope that fails validation.

#### Scenario: Idempotent consumption
- **WHEN** the relay delivers 10 events and a failed mark causes 3 of them to be delivered twice
- **THEN** the fake consumer SHALL hold 10 distinct events and report 3 duplicates

#### Scenario: Chaos over 200 sales
- **WHEN** 200 scripted sales are uploaded through the chaos transport and the relay runs with a publisher that fails every 7th call
- **THEN** after the passes complete the fake consumer SHALL hold exactly 200 distinct `pos.sale.completed` events (the scripted sales are of kind `SALE`; a second run with every 10th item of kind `RETURN` SHALL hold 180 `pos.sale.completed` and 20 `pos.return.completed` events), one per sale key

#### Scenario: Invalid envelope refused
- **WHEN** a hand-made envelope with an extra member is delivered
- **THEN** the fake consumer SHALL refuse it with the member named

### Requirement: Retention
Each pass SHALL delete published rows whose `published_at` is more than 30 days old, at most 1,000 per tenant per pass.

#### Scenario: Retention pass
- **WHEN** 1,200 rows were published 40 days ago
- **THEN** one pass SHALL delete 1,000 and the next the remaining 200
