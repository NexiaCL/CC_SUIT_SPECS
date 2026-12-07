VERDICT: CHANGES

QA of `pos-tenant-admin-store-registry` (job 006, repo `CC_SUIT_TENANT_ADMIN`, main at `7c146fa`), run together with job 007. All 79 tasks are ticked and every spec scenario maps to a passing test. The verdict is CHANGES for one input-handling defect (F1) found by probing, not for a spec scenario.

## Environment (how this was run)

- Fresh `git clone` of main to `/tmp/qa-TA`, `npm ci` on Node 22.22.3, no work in the primary checkout.
- Docker project `qa-ta-006`, DB host port 65434, PgBouncer host port 64434 (the requested 66434 is above 65535 and Docker refused it). Ports 55434 and 56434 were not touched.
- Port overrides exist only in the clone: `compose.yaml`, and the literals `55434`/`56434` in `src/app/runtime.db.test.ts`, `tests/db/roles.db.test.ts`, `tests/db/pooler.db.test.ts`. With the compose override alone, those three tests failed (3 failed of 280 DB tests) because they hard-code the default ports. After patching the literals, all pass. `runtime.db.test.ts` hard-codes `DB_PORT: '55434'`, so on a machine where another job holds 55434 it would talk to that job's database.
- Cleanup was done at the end (see the last section).

## Suite result

Command: `npm run verify` (node check, typecheck, lint, check:secrets, check:changelog, check-shared-drift, test:unit, test:db), with `COMPOSE_PROJECT_NAME=qa-ta-006 TEST_PG_PORT=65434 TEST_PGBOUNCER_PORT=64434 DB_PORT=65434`.

```
test:unit  Test Suites: 38 passed, 38 total   Tests: 395 passed, 395 total
test:db    Test Suites: 27 passed, 27 total   Tests: 280 passed, 280 total
exit 0
```

First attempt, before patching the hard-coded ports: `Test Suites: 3 failed, 24 passed`, `Tests: 3 failed, 277 passed` (`runtime.db`, `roles.db`, `pooler.db`). These were caused by the port override, not by the product.

## Pre-existing failures

None.

## Behaviour changes to existing tests

None in the repository. Only the three port literals above were edited in the throw-away clone.

## Criteria (scenario to test map)

Files are under `src/stores/` unless a path is given. "route" means `store-routes.db.test.ts`.

| Capability / scenario | Verdict | Evidence |
|---|---|---|
| **store-registry** Create a store | PASS | `create-store.db.test.ts` "returns the store with a generated id..."; route "creates a store: 201" |
| Identity fields cannot be supplied | PASS | route `it.each(['store_id','country_code','status','version'])` 422 UNKNOWN_FIELD |
| Code format (`s 01`, empty, 21 chars) | PASS | `validators.test.ts` rejects each (lines 31-33) |
| Code case-insensitive and unique | PASS | `create-store.db` "refuses a code already used, in any letter case"; route 409; `tests/db/store.db.test.ts` (unique on lower(code)) |
| Same code in two tenants | PASS | `create-store.db`, route, `tests/db/store.db.test.ts` |
| Name rules | PASS | `validators.test.ts` (empty after trim, 101 chars) |
| Database trigger on identity | PASS | `tests/db/store.db.test.ts` "immutability trigger": `tenant_id` (superuser), `store_id`, `country_code` |
| API cannot change identity | PASS | route PATCH "422 UNKNOWN_FIELD for country_code or store_id... unchanged" |
| Country follows tenant | PASS | `create-store.db` "takes the country from the snapshot (MX tenant gives MX)" |
| Rename | PASS | `change-close-store.db` "renames a store at version 1"; route PATCH |
| Stale version | PASS | `change-close-store.db` "refuses the same request again... 409 VERSION_CONFLICT"; `state-machine.test.ts` |
| Code change to used code | PASS | `change-close-store.db` "409 STORE_CODE_CONFLICT and writes nothing" |
| No-op change | PASS | `change-close-store.db` "no-op: 200, same version, no event, no audit row" |
| Close | PASS | `change-close-store.db` "closes at version 2 with version 3 and closed_at set"; route close |
| Closed store cannot change or reopen | PASS | `change-close-store.db` (change and second close, 409 STORE_CLOSED) |
| Closed code not reused | PASS | `create-store.db`, `change-close-store.db`, `tests/db/store.db.test.ts` |
| No delete route | PASS | route "no DELETE route: 405 and the row remains"; `tests/db/store.db` "no DELETE grant" |
| Unknown store | PASS | `change-close-store.db` 404 STORE_NOT_FOUND (change and close) |
| **tenant-entitlement-limit** Activation creates snapshot | PASS | `src/k1/k1-consumer.db.test.ts` "activation creates the snapshot" |
| Duplicate delivery | PASS | `k1-consumer.db` "delivering the same event twice..."; `tests/db/k1-inbox.db` |
| Stale event ignored | PASS | `k1-consumer.db` "version 2 or lower... recorded as STALE" |
| Limit change | PASS | `k1-consumer.db`, `decide-tenant-event.test.ts` |
| Suspension and reinstatement | PASS | `k1-consumer.db` |
| Unknown tenant (K1) | PASS | `k1-consumer.db` UNKNOWN_TENANT, no `tenant_ref` created |
| Unsupported schema version | PASS | `k1-consumer.db` UNSUPPORTED_SCHEMA_VERSION; `parse-k1-envelope.test.ts` |
| Fifth store refused | PASS | `create-store.db`; route 409 with limit in message |
| Closing frees a place | PASS | `create-store.db`; route "closing a store through the route frees a place" |
| Raised limit allows creation | PASS | `create-store.db`, route |
| Limit lowered below count | PASS | `create-store.db` "limit lowered to 2... closes nothing" |
| Concurrent creation at the boundary | PASS | `create-store-concurrency.db.test.ts` (3 active, 5 parallel: 1 success, 4 refused). **Mutation check below: fails without the row lock.** |
| Limit per tenant | PASS | `create-store.db` |
| Reads at the limit / when suspended | PASS | `store-read.db` "still lists when at its limit and when suspended"; K3 state read same |
| Suspended / no snapshot writes | PASS | `create-store.db`, route, `change-close-store.db` (403 TENANT_SUSPENDED, 409 TENANT_NOT_PROVISIONED) |
| **store-read-api** List, status filter, pagination (120 stores) | PASS | `store-read.db.test.ts` |
| Other tenant's store 404 identical to unknown | PASS | `store-read.db` ("identical to an unknown id, with no foreign data") |
| Tenant in query ignored | PASS | `store-read.db` |
| Full state read (3 stores, `last_event_seq` 5) | PASS | `store-read.db` |
| Unknown tenant 404 / wrong credentials 401 | PASS | `store-read.db` (also "does not echo the service key") |
| Error body / correlation id | PASS for the specified cases | route "carries X-Correlation-Id into the audit record"; see F1 for the unspecified cases |
| **store-access-and-audit** No token / expired / wrong key / audience / staff token | PASS | `verify-tenant-token.test.ts` (899 s ok, 900 s and 901 s rejected), route 401 cases |
| Role required to write | PASS | route 403; `store-read.db` "user without any role can read" |
| Tenant never from body | PASS | route 422 UNKNOWN_FIELD, nothing written for either tenant |
| Harness passes | PASS | `tests/isolation/tenant-admin-harness.isolation.test.ts` ("every planned probe once per (table, role) pair and all pass") |
| Missing tenant value gives 0 rows | PASS | `tests/db/*.db.test.ts` ("no row without a tenant value" for store, store_event, tenant_ref) |
| Concurrent tenants on one pool | PASS | `tests/isolation/store-registry-concurrent.isolation.test.ts` (200 requests, pool 10); `poc-2.isolation.test.ts` |
| Roles have no bypass | PASS | harness "role audit passes for tadmin_app and tadmin_relay"; `tests/db/relay-role.db.test.ts`; `roles.db.test.ts` |
| Audit: create, change with old/new, rejected writes nothing | PASS | route, `change-close-store.db`, `create-store.db` (WARN STORE_LIMIT_REACHED, no audit row) |
| Audit append-only | PASS | `tests/db/store-audit.db.test.ts`: app role UPDATE/DELETE/TRUNCATE refused (42501); migrator refused through a trigger |
| No secrets in audit | PASS | `src/audit/record-audit.test.ts` (password, token, email, nested, email-shaped values) |
| Audit visibility | PASS | `store-audit.db` (T-B sees no row of T-A); `audits.isolation.test.ts` |
| **store-events-k3** Created / changed / closed content | PASS | `append-store-event.test.ts`; `create-store.db`; `change-close-store.db` |
| Schema and examples agree; example without `countryCode` fails | PASS | `tests/contracts/k3-contract.test.ts` |
| No personal data in events | PASS | `k3-contract.test.ts` "no personal data or secret can travel in an event" (email-shaped name and code refused by schema) |
| One event per creation / none for rejected or no-op | PASS | `create-store.db`, `change-close-store.db` |
| Rollback leaves nothing | PASS | `create-store.db` "rollback" (fails after the event row is written: no store, event or audit row) |
| Per-tenant sequence without gaps | PASS | `change-close-store.db` "sequences 1,2,3 and 1"; `sequence-gaps.db.test.ts` |
| Version per store | PASS | `change-close-store.db` "versions per store" |
| Publish and mark / publisher failure / crash between publish and mark / ordering | PASS | `src/events/relay.test.ts` and `relay.db.test.ts` (real relay role) |
| Relay role is narrow | PASS | `tests/db/relay-role.db.test.ts`: read `store`, update `payload`, update `tenant_seq`, delete all give 42501 |
| Consumer replay kit | PASS | `test-support/k3/replay-kit.test.ts` |
| Pull from cursor / empty page / isolation / feed auth | PASS | `src/events/feed.db.test.ts` |
| Re-publish a range; empty range; audit `k3.replayed` | PASS | `src/events/replay.db.test.ts` (same event ids, no new `store_event` row, exit non-zero for empty range) |
| Events never deleted | PASS | `tests/db/store-event.db.test.ts` "append-only" (42501 for app role) |

Unmapped scenarios: none.

## Targeted checks requested

| Check | Result |
|---|---|
| Isolation tests with negative controls | PASS. The harness has negative controls: the migrator registered as an app role fails the role audit; a template variant without FORCE fails the coverage audit naming the table; a leaky runner leaks and `assertNoLeak` throws `CROSS_TENANT_LEAK`; a BYPASSRLS role fails the read probe. |
| K3 outbox atomicity | PASS. Event row, store row and audit row are written in one `withTenant` transaction. `create-store.db` "rollback" forces a failure after the event row is written and finds no store, event or audit row, and the next event is still number 1. `sequence-gaps.db` repeats it for create, change and a refused creation. |
| Idempotent consumer (K1 inbox) | PASS. `k1-consumer.db` and `tests/db/k1-inbox.db` (primary key `(tenant_id, event_id)`, duplicate gives one row and equal state). |
| Store id immutability | PASS. `tests/db/store.db.test.ts`: trigger rejects `tenant_id`, `store_id`, `country_code` updates even for the superuser; app role has column grants that exclude identity columns; API 422. |
| Entitlement limit under concurrency | PASS, and the test is capable of failing. See the mutation result below. |
| No cross-tenant reads | PASS. RLS forced on `tenant_ref`, `store`, `store_event`, `store_audit`, `processed_event`; cross-tenant read and insert probes in each `tests/db/*.db.test.ts` and the harness; HTTP 404 identical for foreign and unknown ids. |
| Parameterized SQL only | PASS. Review of `src/` (non-test): every `${...}` inside SQL is `STORE_COLUMNS`, a module constant (`src/stores/store-view.ts`). All values go through `$n` parameters, including the cursor, status and limit in `read-stores.ts`. |
| Secrets not logged | PASS with F1 caveat. The router logs only the error `name` (`router.ts:85-90`). The service key is compared with `timingSafeEqual` on SHA-256 digests and tests assert it never appears in an error body or log (`store-read.db`, `feed.db`). `create-store.ts` WARN logs tenant id, count, limit and correlation id only. |
| Audit append-only | PASS (see audit rows above). |

### Mutation check: the row lock

Change made in the clone only: in `src/stores/tenant-guard.ts` the query `SELECT status, country_code, max_stores FROM tenant_ref WHERE tenant_id = $1 FOR UPDATE` was changed to the same query without `FOR UPDATE`. Run: `jest --selectProjects db --runInBand src/stores/create-store-concurrency src/events/sequence-gaps`.

```
● createStore under concurrency ... › with 3 active stores and a limit of 4, five parallel creations give exactly one success and four STORE_LIMIT_REACHED
    Expected length: 1
    Received length: 5     (all five creations "fulfilled", N1..N5)
Tests: 1 failed, 4 passed, 5 total
```

The concurrency test fails without the lock, so it does guard the limit. The file was restored afterwards and `git diff` on `src/stores` was empty. Note that the other concurrency tests (same code, event numbers 1..N) still pass without the lock: the unique index and the atomic `UPDATE ... event_seq` carry them. Only the limit test depends on the lock.

## K1/K3 envelope naming gap

Confirmed as documented and handled explicitly, not a defect in this unit.

- K1 (provider `CC_SUIT_ADMIN`): `event_id`, `event_type`, `schema_version`, `tenant_id`, `occurred_at`, body under `payload`, flat keys such as `payload.entitlements.max_stores`.
- K3 (this unit): `eventId`, `eventType`, `schemaVersion`, `tenantId`, `occurredAt`, body under `data`.
- This unit reads K1 as published: `src/k1/parse-k1-envelope.test.ts` "rejects the camelCase shape of the master consumer copy as INVALID_ENVELOPE (OQ-S1: no silent mapping)" and "rejects an entitlements object without max_stores". `src/k1/k1-contract.test.ts` validates the four K1 examples (vendored under `test-support/fixtures/k1/`) against the provider schemas. I diffed those vendored copies against `CC_SUIT_ADMIN/contracts/k1/` (commit `a9b2043`): all four examples and four schemas are byte-identical.
- Open question OQ-S1 asks the owners to confirm that two spellings are intended. It is listed in `design.md` D5 and in 007's `OPEN_ITEMS.md`. No decision is recorded yet. This is a decision for the owner, not a code fix. It is listed under "Decisions needed".

## Findings and required fixes

### F1 (required): `X-Correlation-Id` is used without validation

Probe (temporary test in the clone, since removed): `POST /v1/stores` as a valid `tenant_admin` with different `x-correlation-id` values.

```
empty                -> 500 {"message":"Unexpected error","code":"INTERNAL_ERROR"}
500 chars            -> 201
chars  a"}\u2028 {"level":"FAKE"  -> 201
```

Cause: `src/http/router.ts:62` uses `request.headers['x-correlation-id'] ?? this.deps.ids.next()`. An empty header value is not nullish, so it reaches `store_audit.correlation_id`, which has `CHECK (correlation_id <> '')` (`db/changelog/changes/0008-store-audit.sql:13`). The transaction aborts and the client sees a 500 for a valid write. Any other client-supplied string, of any length and with any characters, is written to the audit table and interpolated into the router error log line (`router.ts:86`) and the response header.

Required fix (small): in `router.ts`, accept the header only if it matches a bounded pattern (for example `^[A-Za-z0-9._-]{1,128}$`) and otherwise generate a new id. Add a failing test first for the empty header (expect 201, generated id) and for a 500-character value (expect a generated id). Amend the `store-read-api` spec (Requirement "Response and error format") with the scenario before coding (AGENTS.md section 7).

### Observations (not blocking)

- O1. Tests that hard-code the default ports (`runtime.db.test.ts` `DB_PORT: '55434'`, `roles.db.test.ts`, `pooler.db.test.ts`) make the suite fail or hit another job's database when the ports are overridden. `runtime.db.test.ts` should read `LOCAL_DATABASE.port`.
- O2. The K1 fixtures are vendored copies. No test compares them with `CC_SUIT_ADMIN/contracts/k1/` (007 has such a test for its own copy). Drift would go unnoticed until someone re-copies.

## Tests added

None in the repository. QA used only throw-away probes in the clone: the correlation-id probe above and the lock mutation. The cross-unit contract script is stored with job 007 (`factory/jobs/007-pos-master-tenant-store-registry/qa-scripts/k3-provider-comparison.test.ts`). It runs the real 006 K3 examples through 007's consumer: all 17 checks passed (details in the 007 report).

## Manual verification needed

None. The curl checks of the original job are recorded in `openspec/changes/pos-tenant-admin-store-registry/reports/2026-12-03-step-13-curl-verification.md`. I did not repeat them; the HTTP behaviour was exercised by the route tests above.

## Cleanup

`docker compose -p qa-ta-006 --profile pooler --profile migrate down -v` run, clone `/tmp/qa-TA` removed. See the status line in the final message.
