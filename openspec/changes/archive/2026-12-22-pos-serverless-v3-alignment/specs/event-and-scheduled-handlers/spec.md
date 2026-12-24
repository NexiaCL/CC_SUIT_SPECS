# Capability: event-and-scheduled-handlers

Lambda handlers for the queue consumers, relays and cleanups that the code of each repo already has. Handlers are
thin; the logic stays where it is.

## ADDED Requirements

### Requirement: Each existing consumer, relay and cleanup is a declared function
Each repo SHALL declare, as functions of `serverless.yml`, exactly the handlers of its inventory: MAESTRA
`eventConsumer` (SQS) and `profileLoad` (no event); ADMIN `k1Relay` (schedule); TENANT_ADMIN `k3Relay` (schedule),
`k1Consumer` (SQS) and `enrolmentCleanup` (schedule). Operator commands without a Lambda are listed in the
design and SHALL NOT be declared.

#### Scenario: Inventory matches
- **WHEN** the config test lists `functions` of each repo
- **THEN** the set of names SHALL equal the inventory of the design (`api`, `eventConsumer`, `profileLoad` for MAESTRA; `api`, `k1Relay` for ADMIN; `api`, `k3Relay`, `k1Consumer`, `enrolmentCleanup` for TENANT_ADMIN) and any other name SHALL fail the test until the inventory is updated

#### Scenario: Handler exists
- **WHEN** a function names `dist/src/handlers/relay.handler`
- **THEN** `src/handlers/relay.ts` SHALL exist and export `handler`

#### Scenario: Command-line tools stay commands
- **WHEN** the config test reads the functions
- **THEN** none SHALL point at `bootstrap-platform-user`, `k3-replay`, `seed-units` or `consume-local`

### Requirement: SQS consumers report partial batch failures
Every function with an `sqs` event SHALL set `functionResponseType: ReportBatchItemFailures` (Serverless v3 names the property in the singular and renders `FunctionResponseTypes: [ReportBatchItemFailures]`; a plural key is ignored with a warning) and its handler
SHALL return `{ batchItemFailures: [{ itemIdentifier }] }` listing only the failed records.

#### Scenario: Config
- **WHEN** the config test reads every `sqs` event
- **THEN** it SHALL have `batchSize` at most 10, `functionResponseType` equal to `ReportBatchItemFailures` and the queue ARN taken from a `${param:}`

#### Scenario: MAESTRA behaviour is unchanged
- **WHEN** the existing consumer tests run (`src/handlers/consumer.test.ts`)
- **THEN** they SHALL pass unchanged: a transient error, `UNKNOWN_STORE` and `UNKNOWN_TENANT` are reported as failed items, every other rejection is acknowledged

#### Scenario: TENANT_ADMIN K1 consumer maps records
- **WHEN** `k1Consumer` receives a batch of 3 SQS records, the second with broken JSON and the third for an unknown tenant
- **THEN** the second SHALL be recorded in `rejected_event` and acknowledged, the third SHALL be recorded and reported in `batchItemFailures` with its `messageId`, and the first SHALL be applied (the behaviour of `handleK1Batch`, reached through the Lambda handler)

#### Scenario: Database down
- **WHEN** the database is unavailable for a whole batch
- **THEN** every record SHALL be reported as failed and no exception text with a connection string SHALL be logged

#### Scenario: No HTTP route on a consumer
- **WHEN** a consumer function is inspected
- **THEN** it SHALL have no `httpApi` event

### Requirement: Scheduled relays publish one batch and report counts
`k1Relay` (ADMIN) and `k3Relay` (TENANT_ADMIN) SHALL publish one batch of pending outbox events using the
existing `publishPending` logic and SHALL return the counts, and SHALL NOT throw for an empty outbox.

#### Scenario: Declared schedule
- **WHEN** the config test reads the relay functions
- **THEN** each SHALL have one `schedule` event with a `rate(...)` expression and `enabled` true only for stages other than `local`

#### Scenario: Pending events are published
- **WHEN** the relay handler runs with 7 unpublished events and a fake publisher
- **THEN** the fake SHALL receive the 7 events in order and the result SHALL report `published: 7`

#### Scenario: Empty outbox
- **WHEN** the handler runs with no pending event
- **THEN** it SHALL return `published: 0` and SHALL NOT throw

#### Scenario: Publisher failure
- **WHEN** the publisher fails on the 3rd of 7 events
- **THEN** the handler SHALL stop, leave events 3 to 7 unpublished, report the failure by error type only, and throw so that the scheduler records a failed run

#### Scenario: Same logic as the command
- **WHEN** `npm run relay:once` and the Lambda handler run against the same fixture
- **THEN** both SHALL call the same `publishPending` function and produce the same published set

### Requirement: Scheduled cleanup
`enrolmentCleanup` (TENANT_ADMIN) SHALL run the existing cleanup of enrolment attempts and ended lockouts
older than `ENROL_ATTEMPT_RETENTION_DAYS` and SHALL return the deleted counts.

#### Scenario: Declared
- **WHEN** the config test reads the function
- **THEN** it SHALL have a daily `schedule` event, disabled for the stage `local`

#### Scenario: Retention applied
- **WHEN** the handler runs with attempts aged 6 and 8 days and the retention 7
- **THEN** the 8 day row SHALL be deleted, the 6 day row kept, the audit tables untouched, and the result SHALL report the counts

### Requirement: Profile loader is invoke-only
MAESTRA `profileLoad` SHALL have no event source and SHALL run the same `loadProfile` function as
`npm run profile:load`.

#### Scenario: No event
- **WHEN** the config test reads `functions.profileLoad`
- **THEN** it SHALL have no `events` entries

#### Scenario: Dry run
- **WHEN** the handler is invoked with `{ file, dryRun: true }` for a valid profile file
- **THEN** it SHALL return the load report and SHALL NOT write any row
