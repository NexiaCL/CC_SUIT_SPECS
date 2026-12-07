VERDICT: CHANGES

QA of `pos-master-tenant-store-registry` (job 007, repo `CC_SUIT_MAESTRA`, main at `2a8589d`), run together with job 006. Everything the job built passes. The verdict is CHANGES because two spec scenarios of `master-event-consumption` (provider K3 examples against the consumer copy, and K3 simulator equals the provider example) have no test in the repository: tasks 10.3 (K3 half) and 10.4 are still open, although the provider examples now exist on main. I ran the comparison myself and it passes (below), so the fix is to commit it.

## Environment (how this was run)

- Fresh `git clone` of main to `/tmp/qa-MA`, `npm ci` on Node 22.22.3, no work in the primary checkout.
- Docker project `qa-ma-007`, DB host port 65433, PgBouncer host port 64433 (66433 is above 65535). Ports 55433 and 56433 were not touched.
- Port overrides exist only in the clone: `compose.yaml`, and the literals in `tests/db/pooler.db.test.ts`, `tests/db/roles.db.test.ts`, `src/config/load-config.test.ts` (reads `DB_PORT` from a fixture, not from the environment) and the two compose expectations in `tests/scaffold/scripts.test.ts`. The first `verify` run failed 1 test (`tests/scaffold/scripts.test.ts`, which asserts the committed compose text `55433:5432`) because of my compose override. After patching the clone, it passed.
- The default `verify` run skips the K1 provider tests when `../CC_SUIT_ADMIN` is not a sibling. In `/tmp` it was absent, so 4 tests were skipped. I re-ran them with `CC_SUIT_ADMIN_CONTRACTS` pointing at the real `CC_SUIT_ADMIN/contracts` (read only).

## Suite result

Command: `npm run verify` with `COMPOSE_PROJECT_NAME=qa-ma-007 TEST_PG_PORT=65433 TEST_PGBOUNCER_PORT=64433 DB_PORT=65433`.

```
test:unit  Test Suites: 35 passed, 35 total   Tests: 4 skipped, 384 passed, 388 total
test:db    Test Suites: 21 passed, 21 total   Tests: 160 passed, 160 total
exit 0
```

K1 provider tests, with the sibling folder supplied: `CC_SUIT_ADMIN_CONTRACTS=<CC_SUIT_ADMIN>/contracts jest --selectProjects unit` gives `Test Suites: 35 passed, 35 total`, `Tests: 388 passed, 388 total` (0 skipped). The consumer copy of the K1 schema equals the provider schema, the provider example validates, parses, and the K1 simulator equals it field by field.

## Pre-existing failures

None.

## Behaviour changes to existing tests

None in the repository. Only port literals were edited in the throw-away clone.

## Criteria (scenario to test map)

| Capability / scenario | Verdict | Evidence |
|---|---|---|
| **master-event-consumption** Missing field `eventId` | PASS | `src/events/envelope.test.ts` (invalid table); `repositories.db` "generates a key when the message has no event id" |
| Unsupported schema version | PASS | `envelope.test.ts`; `src/handlers/consumer.test.ts` |
| Unknown event type | PASS | `envelope.test.ts` |
| Effect and inbox row atomic | PASS | `consumer.db` "leaves neither the store row nor the inbox row when the work fails after the insert"; `repositories.db` "rolls the claim back with the transaction" |
| Concurrent duplicates | PASS | `consumer.db` "two consumers receive the same store event concurrently" (store and partition). **Mutation check below: fails without `ON CONFLICT`.** |
| Same event id in two tenants | PASS | `repositories.db` "keeps the same event id of two tenants independent" |
| Repeated rejection increments attempts | PASS | `consumer.db` "three deliveries of the same invalid event as one record with attempts 3"; `repositories.db` |
| Rejected events not in `processed_event` | PASS | `apply-store-event.test.ts` "records no inbox row for a rejected event"; `consumer.db` |
| One poison message / transient DB error | PASS | `src/handlers/consumer.test.ts` |
| Simulator output is valid | PASS | `tests/contracts/simulators.test.ts` |
| **Provider examples satisfy the consumer copy (K3)** | **UNMAPPED in the repo** | No test reads `CC_SUIT_TENANT_ADMIN/contracts/k3/examples/`. Task 10.3 is unticked. My script passes (see below). |
| **Simulator equals the provider example (K3)** | **UNMAPPED in the repo** | Task 10.4 is unticked. My script passes (see below). The K1 half exists (`provider-k1-examples.test.ts`). |
| Schema drift detected | PASS | `simulators.test.ts` "schema drift detection" (one per type) |
| Log inspection (no secrets) | PASS | `handlers/consumer.test.ts` "logs a rejected event with id, type, tenant and reason and nothing from an Authorization member" and "stores no credential member of a rejected message"; `redact.test.ts` |
| **master-tenant-partition** First activation | PASS | `consumer.db` "creates tenant_ref, the counter at 0 and the inbox row..."; `apply-tenant-event.test.ts` |
| Replay creates no second partition | PASS | `consumer.db`, `apply-tenant-event.test.ts` (no hook runs again) |
| Other event id for existing tenant: `IGNORED_EXISTING`, WARN | PASS | `consumer.db` |
| Failure inside a hook leaves nothing | PASS | `consumer.db` "leaves no tenant_ref, counter or inbox row when a hook throws" |
| Hooks in registration order | PASS | `apply-tenant-event.test.ts` |
| Counter strictly increasing / 20 concurrent distinct / unknown tenant | PASS | `src/tenants/next-row-version.db.test.ts` |
| Store event before activation: `UNKNOWN_TENANT` | PASS | `consumer.db` "rejects a store event of an unknown tenant" |
| Cross-tenant read of `tenant_ref` | PASS | `consumer.db` "isolation through the consumer pool"; `tests/db/tenant-partition-tables.db.test.ts` |
| **master-store-ref-replica** Store-created gives one row | PASS | `consumer.db`, `apply-store-event.test.ts` |
| Duplicate changes nothing (row_version, updated_at, counter) | PASS | `consumer.db` "a duplicate leaves the row... unchanged" |
| No write route | PASS | `src/http/api.test.ts`, `api.db.test.ts` (POST, PUT, PATCH, DELETE); `serverless-config.test.ts` |
| Database rejects an id update | PASS | `tests/db/store-ref.db.test.ts` (`store_id` and `country_code` updates, trigger `store_ref_identity_immutable`) |
| Country change rejected and recorded | PASS | `consumer.db`, `apply-store-event.test.ts` |
| Newer change applies | PASS | `apply-store-event.test.ts` |
| Out-of-order 1,3,2 ends at "C", v2 `IGNORED_STALE` | PASS | `consumer.db`, `decide-store-event.test.ts` (all delivery orders) |
| Change before create, then redelivery resolves the rejection | PASS | `consumer.db`, `apply-store-event.test.ts` |
| Code conflict; same code in two tenants | PASS | `consumer.db` (also concurrent same-code creations: one store, one `CODE_CONFLICT`) |
| Store closed gives `RETIRED`, readable | PASS | `consumer.db`, `api.db.test.ts` "returns a retired store by id" |
| Change for retired store: `STORE_RETIRED` | PASS | `consumer.db` |
| Third store with limit 2: WARN `ENTITLEMENT_EXCEEDED_OBSERVED` count 3, limit 2 | PASS | `consumer.db`, `apply-store-event.test.ts` |
| Catalogue reads unaffected over the limit | PASS | `api.db.test.ts` "still answers 200 with every row when over its store limit" |
| Store directory: exists / unknown / other tenant / retired | PASS | `src/stores/store-directory.db.test.ts` (other tenant gives the same `STORE_NOT_FOUND`) |
| List, status filter, cross-tenant 404, 401/403 | PASS | `api.test.ts`, `api.db.test.ts`, `openapi.test.ts` |
| Cross-tenant read by SQL on `store_ref` | PASS | `tests/db/store-ref.db.test.ts`, `consumer.db` |
| **master-tenant-data-access** Tenant value does not survive the transaction | PASS | `src/db/tenant-transaction.db.test.ts` (commit and rollback), `tenant-transaction.test.ts` (no session-level setting) |
| Unset tenant fails closed (read 0, insert rejected) | PASS | `tests/db/tenant-data-access.db.test.ts` (including empty string) |
| Body tenant id ignored | PASS (indirect) | The API has only GET routes and the adapter "never reads the body" (`serverless-config.test.ts`); tenant comes from the token (`api.db.test.ts`, query `tenantId` ignored). There is no body path to test. |
| Cross-tenant read / write rejected | PASS | `consumer.db` isolation, `store-ref.db`, harness |
| Owner is also subject to policy | PASS | `tests/db/tenant-partition-tables.db.test.ts` "subjects the table owner to the policies" |
| Structural rule checked automatically | PASS | `tests/db/tenant-table-rules.db.test.ts` (bad fixture tables fail by name) |
| App role cannot read `rejected_event` | PASS | `tests/db/event-tables.db.test.ts` (42501) |
| No role bypasses RLS | PASS | `tests/db/roles.db.test.ts`; `tests/isolation/maestra-harness.isolation.test.ts` |
| Harness fails on a table without RLS | PASS | `tests/isolation/assert-tenant-isolation.isolation.test.ts` "fails for a table without row-level security" |

Unmapped scenarios: the two K3-provider scenarios in `master-event-consumption` (see F1).

## Targeted checks requested

| Check | Result |
|---|---|
| Isolation tests and negative controls | PASS. Negative controls: harness variant without FORCE fails naming the table; migrator registered as an app role fails the role audit; `assertTenantIsolation` fails on a table without RLS; deliberately bad fixture tables name their broken rule; leaky runner and BYPASSRLS canaries in `poc-2.isolation.test.ts`; unset or empty tenant value reads 0 rows and refuses inserts. |
| Idempotent consumer | PASS. Inbox key `(tenant_id, event_id)` with `INSERT ... ON CONFLICT DO NOTHING` in the same transaction as the effect (`src/events/pg-inbox-repository.ts`). Mutation below. |
| K3 outbox atomicity | The outbox is in 006 (checked there). From 007's side, a rejected or failed event writes no inbox row, and `UNKNOWN_STORE` redelivery applies later. |
| Store id immutability | PASS. DB trigger rejects `store_id`, `country_code` (and `tenant_id`) updates; `store_ref` has no DELETE grant for any application role. |
| No cross-tenant reads | PASS (see isolation rows). `store_ref` PK is `(tenant_id, store_id)`, the same store id can exist in two tenants. |
| Parameterized SQL only | PASS. In `src/` (non-test) the only `${...}` inside SQL strings is `${COLUMNS}`, a module constant in `pg-store-repository.ts`. Every value uses `$n`. `parseTenantId` also rejects non-UUID input (including `x' OR '1'='1`) before any query. |
| Secrets not logged | PASS. Rejection records pass through `redactSecrets`; `handlers/consumer.test.ts` asserts that an `Authorization` member does not reach the log or the stored record, and that a transient database error logs no error text (`reason: 'TRANSIENT_ERROR'` only). `serverless-config.test.ts` asserts passwords come from the parameter store. |
| Audit append-only | Not in scope of 007 (no audit table). |

### Mutation check: inbox idempotency

Change made in the clone only: removed `ON CONFLICT (tenant_id, event_id) DO NOTHING` from `src/events/pg-inbox-repository.ts`. Run: `jest --selectProjects db --runInBand --testPathPattern "src/events/(consumer|repositories)"`.

```
Tests: 5 failed, 28 passed, 33 total
  inbox and rejection repositories › inbox › records an event once and reports the second insert as a duplicate
  consumer › store replica › a duplicate leaves the row (row_version, updated_at) and the counter unchanged
  consumer › store replica › applies exactly once when two consumers receive the same store event concurrently
  consumer › tenant partition › applies exactly once when the same event is delivered by two concurrent consumers
  consumer › tenant partition › creates tenant_ref, the counter at 0 and the inbox row, and answers DUPLICATE to a replay
error: duplicate key value violates unique constraint "processed_event_pkey"
```

The tests fail without the clause. The file was restored and `git diff` on `src/events` was empty.

## K3 provider golden examples (006) against the consumer copy (007): comparison run

Tasks 10.3 (K3 half) and 10.4 are marked deferred in `pos-master-tenant-store-registry/tasks.md` (lines 127-128), and `contracts/consumed/OPEN_ITEMS.md` still says OQ-K3-1 "Not yet merged". No repository test compares them, so I wrote and ran a script.

Script (kept for the follow-up): `factory/jobs/007-pos-master-tenant-store-registry/qa-scripts/k3-provider-comparison.test.ts`. It is a jest db-project test dropped into a clone of `CC_SUIT_MAESTRA` as `tests/contracts/qa-k3-provider-comparison.db.test.ts`. Run:

```
K3_PROVIDER=<clone of CC_SUIT_TENANT_ADMIN>/contracts/k3 \
K1_PROVIDER=<CC_SUIT_ADMIN>/contracts/k1 \
COMPOSE_PROJECT_NAME=qa-ma-007 TEST_PG_PORT=65433 TEST_PGBOUNCER_PORT=64433 DB_PORT=65433 \
npx jest --selectProjects db --runInBand tests/contracts/qa-k3
```

Result: `Test Suites: 1 passed, 1 total`, `Tests: 17 passed, 17 total`. Exactly what passed:

1. The three provider examples `store-created.json`, `store-changed.json`, `store-closed.json` (from 006 main, `7c146fa`) validate against 007's consumer schema copies `contracts/consumed/k3/*.v1.schema.json` (Ajv, strict mode, uuid and date-time formats checked). Task 10.3.
2. The same three examples also validate against the provider's own schemas (sanity check that the script reads the right files).
3. `parseEnvelope` (the master's real parser) accepts all three examples as `ok` with the matching `eventType`.
4. Negative controls: removing `data.storeId` or `eventId` from each example makes the consumer copy fail. So the schema check can fail.
5. The events embedded in the provider's `store-event-page.json` (shape `{ tenantSeq, event }`) validate against the consumer copy for their type.
6. The K3 simulators (`storeCreated`, `storeChanged`, `storeClosed`), given the values of each example (event id, tenant id, store id, version, time, code, name, country, legal entity ref), return objects `toEqual` to the provider examples. Task 10.4.
7. Reverse direction: default simulator output validates against the provider schemas (which are stricter: `additionalProperties: false`, code pattern `^[A-Z0-9-]{1,20}$`, no email-shaped name).
8. End to end against PostgreSQL through `applyEvent` and the consumer role: the K1 provider example `tenant-activated` (tenant `5b1f3c2e-...-000000000001`, the same tenant as the K3 examples), then K3 created, changed, closed. All four results are `APPLIED`; replaying all four gives `DUPLICATE`. Resulting row: `store_ref` code `S01`, name `Centro Norte`, status `RETIRED`, source_version 3, country `CL`.

No field-name or type difference exists, so nothing needs to be added to `OPEN_ITEMS.md` as a difference. The consumer copy is a tolerant subset of the provider schema (it omits `additionalProperties: false` and the code pattern), which is intended by design D4.

## K1/K3 envelope naming gap

Confirmed and handled in this unit. The master reads K1 as published (snake_case, body under `payload`: `event_id`, `event_type`, `tenant_id`, `occurred_at`, `schema_version`, `payload.country_code`, flat `payload.entitlements.max_stores`) and K3 as published (camelCase, body under `data`). `envelope.test.ts` "reads a K1 tenant-activated event (snake_case, payload) as provided by CC_SUIT_ADMIN" and "reads a K3 store-closed event" cover both, and my script covers the real 006 examples. Both spellings are recorded as OQ-S1 in `OPEN_ITEMS.md` ("confirm this is intended"). No owner decision is recorded yet.

## Findings and required fixes

### F1 (required): commit the K3 provider contract tests (tasks 10.3 and 10.4)

The sibling now exists, so the spec rule "never skip when it exists" applies to K3 too.

1. Add `tests/contracts/provider-k3-examples.test.ts` modelled on `provider-k1-examples.test.ts`, reading `../CC_SUIT_TENANT_ADMIN/contracts/k3/` (override variable such as `CC_SUIT_TENANT_ADMIN_CONTRACTS`), with the checks of items 1, 3, 5 and 6 above (use the script as the starting point).
2. Tick 10.3 and 10.4 in `tasks.md` (only after the tests exist and pass).
3. Update `contracts/consumed/OPEN_ITEMS.md`: OQ-K3-1 should say the K3 examples were merged and compared with no difference.
4. Remember (see F2) that the guard must not hide an absent sibling in CI.

### F2 (required, small): provider tests skip silently when the sibling folder is absent

`provider-k1-examples.test.ts` uses `it.skip` when `../CC_SUIT_ADMIN` is missing. The default run in a clone outside the workspace folder reports `4 skipped` and `verify` stays green with nothing compared. The same would happen for the new K3 test. Add a CI or `verify` option that fails when the provider path is required (for example an environment flag `REQUIRE_PROVIDER_CONTRACTS=1`), and set it in the integration step. Not a spec scenario, but the contract guarantee depends on it.

### Observations (not blocking)

- O1. `tests/db/roles.db.test.ts`, `pooler.db.test.ts`, `src/config/load-config.test.ts` and `tests/scaffold/scripts.test.ts` hard-code the default ports, so overriding ports for a parallel run fails the suite. Reading `LOCAL_DATABASE` would avoid this.
- O2. `test-support/database/commands.ts` `migrateWithTestSeed()` starts `docker compose` with the ambient project name. A jest run without `COMPOSE_PROJECT_NAME` creates a project named `cc-suit-maestra`. This happened once during this QA (stray container, network and volume with no data), and I removed those three objects by name. Nothing of other jobs was touched.

## Tests added

None in the repository. The throw-away script is saved at `factory/jobs/007-pos-master-tenant-store-registry/qa-scripts/k3-provider-comparison.test.ts` (it is a candidate for F1, not a committed repo test).

## Manual verification needed

None.

## Cleanup

`docker compose -p qa-ma-007 --profile pooler --profile migrate down -v` run, clone `/tmp/qa-MA` removed. See the status line in the final message.
