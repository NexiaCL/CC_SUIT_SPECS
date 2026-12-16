# Unit tests and database state (tasks 4.1, 5.1 and 5.2)

Date: 2026-12-15. Node 22.22.3. Branch `feature/k3-store-event-delivery` in the three repositories; nothing merged or deployed yet.

## Results

| Repository | What ran | Result |
|---|---|---|
| `CC_SUIT_TENANT_ADMIN/backend` | `npx jest --selectProjects unit`, `tsc`, `eslint src deploy` | 133 suites, 1750 tests passed (before: 1741), lint and types clean |
| `CC_SUIT_MAESTRA/backend` | `npm run test:unit`, `tsc`, `eslint src/handlers deploy/release` | 132 suites, 1733 passed, 10 skipped (before: 1716), clean |
| `CC_SUIT_ADMIN/backend` | `npx jest --selectProjects unit`, `--selectProjects db` of `src/provisioning`, `tsc`, `eslint` | unit 107 suites, 1296 passed (before: 1288); database 12 suites, 110 passed; clean |

## What the tests pin

- `SqsEventPublisher`: body is the envelope, group is the store, deduplication id is the event id, no secret in an error, the three store events are sent and the terminal events are resolved without a message.
- The environment loader reads one customer value (`maestra/events-queue-url`) by its full name and leaves the variable unset when it does not exist; only the relay asks for it.
- The relay container for AWS builds with and without the queue; the handler publishes nothing and succeeds while the queue is missing and drops its container so the next minute reads SSM again; a warm container with the queue reads SSM once.
- The customer template of the tenant admin turns the relay on and gives its role one `sqs:SendMessage` on `${Stage}-${Environment}-maestra-events.fifo`.
- The customer template of the master keeps the queue, the dead-letter queue and the consumer, names the queues by the customer, drops the policy and the subscription of the K1 topic, outputs `EventQueueUrl` and gives the role one scoped SQS statement. The consumer entry reads its role from SSM, composes once and drops a failed start. The consumer applies the envelope as the relay sends it.
- ADMIN: the step `maestra-services` records `events-queue-url` from the output and fails with `event_queue_missing`; the permissions boundary of the customer roles allows only the send and receive actions on `*-<env>-maestra-events*`; the stack deployment role may manage those queues and event source mappings of functions of the environment; the master contract test compares its template with that policy.

## Findings while building

- The boundary of the customer roles allowed only logs, SSM reads and network access, so the relay and the consumer would have been denied at run time even with their own statements (design D10).
- The stack deployment role could not create queues or event source mappings; the contract test of the master found it (design D10).
- The outbox also holds terminal events that the master does not consume; the publisher resolves them without sending (design D9).
- The relay container is composed once per Lambda container, which would have left a warm container without the queue for hours after the run recorded it; the opener drops the container while the queue is missing.
- The test fake of CloudFormation now answers the master stack with its `EventQueueUrl` by default, as the real stack does.
- The `CC_SUIT_TENANT_ADMIN` dependency `@aws-sdk/client-sqs` was added (`^3.1191.0`).

## Not done here

The rollout (ADMIN pipeline first, then the two units, then the repin of `dealer` and the three steps) and the checks in AWS and in the console need the authorization of the user.
