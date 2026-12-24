# Step 12 Report - Unit Tests and Database Verification

- Date: 2026-12-03
- Change: pos-tenant-admin-store-registry
- Agent: cc-tenant-admin-agent (factory job 006-pos-tenant-admin-store-registry)
- Repository: `CC_SUIT_TENANT_ADMIN` worktree, branch `factory/006-pos-tenant-admin-store-registry`
- Environment: Node 22.22.3, PostgreSQL 16.16 (Compose project `job006-tadmin`, host port 55434, PgBouncer 56434)

## Commands Executed

- `npm ci`, `npm run db:up`, `npm run db:migrate`
- `npm run verify` before the first change (task 0.2): green, 66 database tests, 0 failures
- `npm run db:reset` then `/tmp/dbstate.sh` (baseline, task 12.1)
- `npm run test:unit`, `npm run test:db`, `npm run test:isolation` (task 12.2)
- `npm run verify` (task 12.3)
- `/tmp/dbstate.sh` and a `diff` against the baseline (task 12.4)
- `bash scripts/check-shared-drift.sh <primary ADMIN checkout> <primary MAESTRA checkout>` (task 11.3)

The recreated volume: the relay role is created by `docker/initdb/02-relay-role.sql`, which runs only on the
first start of a data volume, so the volume was recreated once (`docker compose --profile pooler --profile
migrate down -v`, then `npm run db:up`) before the relay tests. A developer with an old volume must do the same.

## Unit Test Results

- Targeted `npm run test:unit`: 395 passed, 0 failed, 0 skipped (38 suites), 22 s
- Targeted `npm run test:db`: 280 passed, 0 failed, 0 skipped (27 suites), 1 min 50 s
- Targeted `npm run test:isolation`: 56 passed, 0 failed, 0 skipped (6 suites), 57 s
- Full `npm run verify` (node major, typecheck, lint, secret scan, changelog check, shared drift check, unit, db): exit 0, 395 unit and 280 database tests passed, 0 failed, 0 skipped, runtime 2 min 36 s
- Flaky tests: none seen in the final runs. Two defects were found while writing the tests and fixed before commit:
  - the concurrency test of the limit passed without the row lock because the five requests did not overlap (connections were still being opened). It now opens the five connections first and stalls the clock 25 ms between the limit check and the insert; with `FOR UPDATE` removed it fails with five successes, with it it passes (mutation check done by hand, then restored);
  - a path id that is not a UUID reached PostgreSQL and gave a 500; the routes now answer 404 `STORE_NOT_FOUND`.
- Mutation check of the role guard: removing the `tenant_admin` check makes 3 route tests fail.
- Shared drift check against the primary checkouts of ADMIN and MAESTRA: identical, exit 0. (The default sibling paths `../CC_SUIT_ADMIN` do not exist inside a factory worktree, so the check was run with the absolute paths.)
- Contract cross-check: the three K3 golden examples validate against the master's consumer-side schemas (`CC_SUIT_MAESTRA/contracts/consumed/k3/`, job 007 worktree): all VALID.
- Extra tests beyond the task list: K1 consumer against the database, runtime wiring over real HTTP (`src/app/runtime.db.test.ts`), tenant isolation of the five tables through a shared pool of 10 (`tests/isolation/store-registry-concurrent.isolation.test.ts`).

## Database State Verification

- Pre-test baseline (after `npm run db:reset`, superuser counts):
  - `tenant_ref` 0, `processed_event` 0, `rejected_event` 0, `store` 0, `store_event` 0, `store_audit` 0
  - `databasechangelog`: 8 rows (`0001-baseline`, `0002-tenant-ref`, `0003-processed-event`, `0004-rejected-event`, `0005-store`, `0006-store-event`, `0007-relay-policy`, `0008-store-audit`)
  - Roles: `tadmin_app`, `tadmin_migrator`, `tadmin_relay`, all LOGIN, NOSUPERUSER, NOBYPASSRLS
  - Tables in `public`: the six above plus the two Liquibase tables
- Post-test validation (after `npm run verify`): identical output, `diff` empty
- State restored: Yes. The isolation suites that leave rows in append-only tables reset the database themselves (`db:reset`), and `globalTeardown` resets it when test-seed fixtures were applied.
- Restoration actions: none needed after the final run.

## Scenario mapping (task 11.2)

Test files: `RT` = `src/stores/store-routes.db.test.ts`, `CS` = `src/stores/create-store.db.test.ts`, `CC` = `src/stores/change-close-store.db.test.ts`, `CONC` = `src/stores/create-store-concurrency.db.test.ts`, `RD` = `src/stores/store-read.db.test.ts`, `ST` = `tests/db/store.db.test.ts`, `SE` = `tests/db/store-event.db.test.ts`, `SA` = `tests/db/store-audit.db.test.ts`, `RR` = `tests/db/relay-role.db.test.ts`, `KC` = `src/k1/k1-consumer.db.test.ts`, `FD` = `src/events/feed.db.test.ts`, `RP` = `src/events/replay.db.test.ts`, `RL` = `src/events/relay.test.ts` and `relay.db.test.ts`, `K3C` = `tests/contracts/k3-contract.test.ts`, `ISO` = `tests/isolation/*.isolation.test.ts`.

### store-registry

| Scenario | Test |
|---|---|
| Create a store | RT "creates a store: 201 with { data, message }..."; CS "returns the store with a generated id, the tenant country..." |
| Identity fields cannot be supplied | RT "answers 422 UNKNOWN_FIELD when the body supplies store_id / country_code / status / version"; `src/stores/validators.test.ts` |
| Code format | RT "answers 422 VALIDATION_FAILED for a code with a space / empty / 21 characters"; validators test |
| Code is case-insensitive and unique per tenant | RT "answers 409 STORE_CODE_CONFLICT for the same code in lower case"; CS "refuses a code already used, in any letter case"; ST "refuses the same code in another letter case" |
| Same code in two tenants | RT "lets two tenants each create code S01"; CS "the same code in two tenants gives two stores"; ST "allows the same code in two tenants" |
| Name rules | RT (empty name, 101 characters); validators test; ST name check |
| Database trigger | ST "immutability trigger" (store_id, country_code by owner, tenant_id by superuser) |
| API cannot change them | RT "answers 422 UNKNOWN_FIELD for country_code or store_id in the body and leaves the store unchanged" |
| Country follows the tenant | CS "takes the country from the snapshot (MX tenant gives MX)" |
| Rename | CC "renames a store at version 1"; RT "renames at expected_version 1" |
| Stale version | CC "refuses the same request again"; RT same |
| Code change to a used code | CC "refuses a change to a code used by another store" |
| No-op change | CC "treats repeating the current name and code as a no-op" |
| Close | CC "closes at version 2 with version 3 and closed_at set..."; RT "closes: 200..." |
| Closed store cannot change or reopen | CC "refuses a change of a closed store", "refuses a second close"; RT same |
| Closed code is not reused | CC "keeps the code of a closed store reserved"; CS "refuses the code of a closed store"; ST "keeps a closed store code reserved" |
| No delete route | RT "has no DELETE route: 405 METHOD_NOT_ALLOWED and the row remains"; ST "has no DELETE grant" |
| Unknown store | CC "answers 404 STORE_NOT_FOUND..."; RT same; RD "answers 404 for an id that is not a uuid" |

### tenant-entitlement-limit

| Scenario | Test |
|---|---|
| Activation creates the snapshot | KC "activation creates the snapshot"; `decide-tenant-event.test.ts` |
| Duplicate delivery | KC "delivering the same event twice..." |
| Stale event ignored | KC "an entitlements event with version 2 or lower..." |
| Limit change | KC "a limit change to 5..." |
| Suspension and reinstatement | KC "suspension then reinstatement..." |
| Unknown tenant | KC "a suspension for a tenant with no snapshot writes rejected_event UNKNOWN_TENANT..." |
| Unsupported schema version | KC "schema_version 2 is rejected as UNSUPPORTED_SCHEMA_VERSION" |
| Fifth store refused | CS "refuses the fifth store with STORE_LIMIT_REACHED naming the limit..."; RT "answers 409 STORE_LIMIT_REACHED for the fifth store" |
| Closing frees a place | CS "a closed store frees a place"; RT "closing a store through the route frees a place" |
| Raised limit allows creation | CS "a raised limit (K1 entitlements event to 5)..."; RT "a raised limit allows the fifth store" |
| Limit lowered below the count | CS "a limit lowered to 2 below the 4 existing stores closes nothing..." |
| Concurrent creation at the boundary | CONC "with 3 active stores and a limit of 4, five parallel creations..." |
| Limit is per tenant | CS "the limit is per tenant" |
| Reads at the limit / when suspended | RD "still lists when the tenant is at its limit and when it is suspended"; "still answers 200 with all stores when the tenant is at its limit and when suspended" |
| Suspended | CS "a suspended tenant gets 403 TENANT_SUSPENDED"; RT same; CC change and close variants |
| No snapshot | CS and RT "TENANT_NOT_PROVISIONED" |

### store-events-k3

| Scenario | Test |
|---|---|
| Created event content | CS "writes exactly one store-created event with version 1..."; `append-store-event.test.ts` |
| Changed event carries full state | CC "writes a store-changed event with version 2 and the full state" |
| Closed event | CC "writes a store-closed event with version 3 that carries only the store id" |
| Schema and examples agree | K3C "the golden example of ... validates", "fails a store-created example without countryCode", "the examples are what the code produces" |
| Contains no personal data | K3C "no personal data or secret can travel in an event"; validators test (email-shaped name) |
| One event per creation | CS (one event row) |
| Rollback leaves nothing | CS "leaves no store, no event and no audit row when the transaction fails after the event row is written" |
| Rejected request writes no event | CS "refuses the fifth store..." (event count unchanged) |
| Per-tenant sequence without gaps | CC "creates, changes and closes for one tenant with a second tenant in between: sequences 1,2,3 and 1"; `sequence-gaps.db.test.ts` |
| Version per store | CC "the second store starts at version 1 while the rename of the first is version 2" |
| Publish and mark | RL unit "publishes 2 unpublished events..."; RL db "publishes the events of two tenants..." |
| Publisher failure | RL unit and db |
| Crash between publish and mark | RL unit "publishes the event again with identical id and content when the mark failed"; RL db "keeps the published event id and content identical" |
| Ordering per tenant | RL unit "keeps increasing tenant_seq per tenant when two tenants are interleaved" |
| Relay role is narrow | RR (store, store_audit, tenant_ref reads, payload update, tenant_seq update, delete, insert, truncate all 42501) |
| Consumer replay kit | `test-support/k3/replay-kit.test.ts` |
| Pull from a cursor | FD "returns the events after the cursor 1 in order..." |
| Empty page | FD "answers an empty page with 200 and the same next_after" |
| Re-publish a range | RP "republishes the 3 stored events with identical event ids..." |
| Replay of a range with no events | RP "exits non-zero, publishes nothing and writes no audit record for a range with no events" |
| Events are never deleted | SE "append-only" (app role privilege, owner trigger) |
| Tenant isolation of the feed | FD "contains no event of another tenant" |
| Feed authentication | FD "answers 401 for a missing or wrong service key and for a tenant access token, and never echoes the key" |

### store-read-api

| Scenario | Test |
|---|---|
| List | RD "lists the three stores in code order with the documented fields" |
| Status filter | RD "filters by status" |
| Pagination | RD "pages 120 stores with a page size of 100" |
| Other tenant's store | RD "answers 404 STORE_NOT_FOUND for another tenant's store, identical to an unknown id" |
| Tenant in query is ignored | RD "ignores a tenant_id in the query" |
| Full state | RD "returns all 3 stores of every state and last_event_seq 5..." |
| Unknown tenant | RD "answers 404 TENANT_NOT_FOUND..." |
| Wrong credentials | RD "answers 401 for a missing or wrong service key and for a tenant access token" |
| Error body | RT "answers 409 STORE_LIMIT_REACHED for the fifth store, naming the limit and no other tenant data" |
| Correlation id | RT "carries X-Correlation-Id into the audit record and back in the response header" |

### store-access-and-audit

| Scenario | Test |
|---|---|
| No token | RT "answers 401 UNAUTHENTICATED with { message, code } when there is no token"; `verify-tenant-token.test.ts` |
| Expired or wrongly signed token | RT "a token used 901 s after issue", "signed by an unknown key"; verifier unit tests (899 s ok, 900 s and 901 s expired) |
| Wrong audience | RT "another audience and a platform staff token"; verifier unit |
| Role required to write | RT "answers 403 FORBIDDEN to a user without the tenant_admin role and writes nothing"; RD "lets a user without any role read" |
| Staff token | RT (same test); verifier unit |
| Tenant never from the body or query | RT "answers 422 UNKNOWN_FIELD when the body names a tenant_id of another tenant, and writes nothing for either tenant"; RD "ignores a tenant_id in the query" |
| Harness passes | `npm run test:isolation` with `tenant_ref`, `store`, `store_event`, `store_audit`, `processed_event` registered: 56 passed |
| Missing tenant value | harness `no-tenant-value` probes; `tenant-ref.db.test.ts`, ST, SE |
| Concurrent tenants on one pool | `store-registry-concurrent.isolation.test.ts` (202 requests per table through a pool of 10) |
| Roles have no bypass | harness "role audit passes for tadmin_app and tadmin_relay"; RR "exists with LOGIN and without SUPERUSER, BYPASSRLS..." and "owns no table" |
| Create audited | CS "writes exactly one store-created event... and one audit row" |
| Change audited with old and new | CC "writes a store-changed event... and an audit row with the old and new name" |
| Rejected request is not an audit record | CS "refuses the fifth store..." (audit unchanged) and "writes a structured WARN STORE_LIMIT_REACHED..." |
| Append-only | SA (app role and migrator, update, delete, truncate) |
| No secrets or personal data | `record-audit.test.ts` |
| Audit visibility | SA "shows the app role under the tenant value of T-B no audit row of T-A" |

Scenarios without a test: none.

## Outcome

- Step 12 status: PASS
- Blocking issues: none
