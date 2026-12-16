## 0. Setup: create the feature branches (MANDATORY - FIRST STEP)

- [x] 0.1 Create `feature/k3-store-event-delivery` in `CC_SUIT_TENANT_ADMIN`, `CC_SUIT_MAESTRA` and `CC_SUIT_ADMIN` from `qa` before any code change
- [x] 0.2 Run the unit suites of the three repositories and record the counts (Node 22: `~/.nvm/versions/node/v22.22.3/bin`)

## 1. Tenant admin: the AWS publisher (CC_SUIT_TENANT_ADMIN/backend, red first)

- [x] 1.1 Failing tests for `SqsEventPublisher` with a fake SQS client: body is the envelope as JSON, group is the store, deduplication id is the event id, it resolves only after the send, a failure rejects with no secret in the message, a second publish of the same event sends the same ids, and a terminal event is resolved without a message (D9)
- [x] 1.2 Implement `src/adapters/sqs-event-publisher.ts` and the port it needs to the SQS client (injectable, no SDK in the domain)
- [x] 1.3 Failing tests, then the per-customer optional value in the environment specification: `/ccsuite/<env>/tenants/<alias>/maestra/events-queue-url` feeds `K3_EVENTS_QUEUE_URL` of the relay; a customer without it loads nothing and does not fail
- [x] 1.4 Failing tests, then the relay: with `ADAPTERS=aws` it composes `SqsEventPublisher` when the queue URL exists, and without it publishes 0 events, leaves the outbox untouched and succeeds with a message `queue not configured`
- [x] 1.5 Failing tests on the customer template: the relay role holds one `sqs:SendMessage` statement scoped to the queue of its own customer, no SQS on `*`, and the schedule of `k3Relay` is enabled
- [x] 1.6 Update `docs/` (`api.md`, `contracts.md`) with the AWS publisher and the parameter

## 2. Master: the queue and the consumer in the customer stack (CC_SUIT_MAESTRA/backend, red first)

- [x] 2.1 Failing tests on `toMaestraCustomerTemplate`: it keeps `EventQueue`, `EventDeadLetterQueue` and `eventConsumer`, names the queue `<Stage>-<Environment>-maestra-events.fifo`, outputs `EventQueueUrl`, and holds exactly one scoped SQS statement for the consumer and none on `*`
- [x] 2.2 Implement the template change in `customer-template.ts` and `maestra-customer-template.ts`, adjust the tests that pinned the removal
- [x] 2.3 Failing test, then `store-events.ts` reading its database role through `customerEnvironmentFor(maestraJobSpec('consumer'))` like `tenantBootstrap`, composed once per container
- [x] 2.4 Failing test of the consumer over a K3 `store-created` body in the shape the relay sends, including `UNKNOWN_TENANT` redelivery
- [x] 2.5 Update `docs/aws-runtime.md` (the "Not covered yet" paragraph) and `deploy/README.md`

## 3. ADMIN: the run records the queue URL (CC_SUIT_ADMIN/backend, red first)

- [x] 3.1 Failing tests on the step `maestra-services`: it writes `events-queue-url` from the output `EventQueueUrl`, fails with `event_queue_missing` when the stack does not report it, and a retry writes the same value
- [x] 3.2 Add the parameter to `TENANT_PARAMETERS` and implement it in `stack-steps.ts`
- [x] 3.3 Allow the queues in ADMIN (D10): `TenantRuntimeBoundary` (send, receive, delete, change visibility, get attributes on `*-<env>-maestra-events*`) and `StackDeploymentRole` (queue management on the same names and event source mappings of functions of the environment, with their tagging on `event-source-mapping:*`), each with a policy test; add `AWS::SQS::Queue` to the contract test of the master
- [x] 3.4 Failing contract test that the name of the parameter in ADMIN equals the one the relay reads, then pin the SQS and SSM permissions of the executor and the boundary in `executor-policy.test.ts`
- [x] 3.5 Update `docs/aws-deployment-and-liquibase.md` (step table) in `CC_SUIT_SPECS`

## 4. Verification, release and rollout to qa (each write to AWS needs the authorization of the user)

- [x] 4.1 Lint, typecheck and unit and database suites green in the three repositories
- [x] 4.2 Deploy ADMIN first (its pipeline), then merge the tenant admin and the master to `qa` and follow their pipelines
- [x] 4.3 Repin `dealer` with a manifest naming the new `tenant-admin-api` and `maestra`, snapshots first, re-run `tenant-admin-api`, `maestra-services` and `smoke-checks`, restore the run
- [x] 4.4 Verify in AWS: the queue and the consumer exist, the parameter holds the URL, the rule `k3Relay` is `ENABLED`, the backlog drains, the dead-letter queue is empty and `store_ref` of `dealer` holds its stores
- [x] 4.5 With the user in `https://catalogue.dealer.nexia.cl`: "Test a price" offers the stores of `dealer`; create a store in the tenant admin and see it appear within a few minutes

## 5. Mandatory steps

- [x] 5.1 Review and update the existing unit tests of the three repositories (MANDATORY)
- [x] 5.2 Run the unit tests, verify the database state and write the report in `reports/` (MANDATORY, the agent executes it)
- [ ] 5.3 Manual endpoint testing with curl against `maestra.dealer.nexia.cl` (`GET /v1/stores` with a token) (MANDATORY; needs a token from the user)
- [x] 5.4 Browser check of the selectors that were empty (MANDATORY; done with the user)
- [x] 5.5 Update the technical documentation of the three repositories and the state notes
