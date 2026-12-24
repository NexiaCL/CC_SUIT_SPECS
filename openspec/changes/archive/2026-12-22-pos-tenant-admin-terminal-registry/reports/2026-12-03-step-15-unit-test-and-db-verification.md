# Step 15 Report - Unit Tests and Database Verification

- Date: 2026-12-03
- Change: pos-tenant-admin-terminal-registry
- Agent: cc-tenant-admin-agent (factory job 009-pos-tenant-admin-terminal-registry)
- Repository: `CC_SUIT_TENANT_ADMIN` worktree `.factory-worktrees/009-pos-tenant-admin-terminal-registry/CC_SUIT_TENANT_ADMIN`, branch `factory/009-pos-tenant-admin-terminal-registry`
- Environment: macOS, Node 22.22.3, Docker 27 with Compose v2, PostgreSQL 16.16 (`postgres:16.16-alpine`), PgBouncer, Liquibase 4.29.2, Compose project `job009-tadmin`, ports 55434 (db) and 56434 (pooler)

## Context of this run

An earlier build run was interrupted after its commits (`b7f074b` to `6d4b9b7`) but before it ticked any task or wrote any report. This run:

- recreated the job's containers and volume from scratch;
- checked each task of groups 1 to 13 against the code and the test names;
- ran the suites below;
- added the documentation of group 18 (`9fb7f1b`).

Docker Desktop was hung at the start of this run (API `_ping` timed out, and every forwarded port accepted connections but never answered). It was restarted. The containers of job 008 (`job008-maestra-*`), which were running before, were started again afterwards.

## Commands Executed

- `docker compose --profile pooler --profile migrate down -v` (old `job009-tadmin` volume removed), `npm run db:up`, `npm run db:migrate` (16 changesets: 0001 to 0008 of the earlier changes, 0009 to 0016 of this change)
- `npm run verify` (run 1, on the existing commits)
- `npm run test:isolation`
- `bash scripts/check-shared-drift.sh <CC_SUIT_ADMIN primary checkout> <CC_SUIT_MAESTRA primary checkout>` (task 14.4)
- `openspec validate pos-tenant-admin-terminal-registry --strict` (task 18.5)
- `npm run verify` (run 2, final, after the documentation commit)

## Unit Test Results

| Run | Project | Suites | Tests passed | Failed | Skipped | Runtime |
|---|---|---|---|---|---|---|
| verify run 1 | `test:unit` | 53 | 648 | 0 | 0 | 57.1 s |
| verify run 1 | `test:db` | 48 | 583 | 0 | 0 | 354.9 s (8 min 14 s for the whole verify) |
| targeted | `test:isolation` | 7 | 63 | 0 | 0 | 86 s |
| verify run 2 (final) | `test:unit` | 53 | 648 | 0 | 0 | 25.8 s |
| verify run 2 (final) | `test:db` | 48 | 583 | 0 | 0 | 142.0 s (224 s for the whole verify, exit 0) |

- Both verify runs also passed the Node major check, `tsc --noEmit`, ESLint, `check:secrets` and `check:changelog`.
- Inside the worktree the drift step of `verify` prints "sibling ../CC_SUIT_ADMIN not found, skipped", because the siblings sit next to the primary checkouts. Run by hand against the primary checkouts, the drift check printed "identical to CC_SUIT_ADMIN", "identical to CC_SUIT_MAESTRA", exit 0. This branch changes no shared file.
- `test:isolation` passed: `tenant-admin-harness.isolation.test.ts` (role audits of `tadmin_app`, `tadmin_relay` and `tadmin_enrol`, the allowlist of the three operations tables with a reason, the RLS coverage audit, all probes), `store-registry-concurrent.isolation.test.ts` (200 requests of two tenants through one pool of 10, terminal tables included), and the PoC-2, audit, probe, seeding and PIN-scan suites.
- `openspec validate --strict`: "Change 'pos-tenant-admin-terminal-registry' is valid".
- Flaky tests: none seen in the two full runs. The difference in db runtime (355 s against 142 s) is the Docker VM: run 1 came right after its restart.

## Database State Verification

- Pre-test baseline (after migration, captured with `psql` as `postgres`):
  - roles `tadmin_app`, `tadmin_enrol`, `tadmin_migrator`, `tadmin_relay`
  - `databasechangelog`: 16 rows
  - row counts 0 in `enrolment_attempt`, `processed_event`, `rejected_event`, `source_lockout`, `store`, `store_audit`, `store_event`, `tenant_ref`, `terminal`, `terminal_audit`, `terminal_event`, `terminal_pin_lookup`
- Post-test validation (after the final verify): identical to the baseline (`diff` of the two captures is empty).
- After the curl run of step 16: `npm run db:reset`, then the same capture, again identical.
- State restored: Yes. The tests clean up their own rows.
- Restoration actions: `db:reset` only after the manual curl run (step 16.8).

## Task reconciliation (groups 0 to 14)

Each ticked task was checked against its code and the test names that cover it, and the tests ran green above:

- 0.1: the factory branch is the feature branch.
- 0.2: verify run 1 was green.
- 0.3: 0008 was the highest changeset; this change uses 0009 to 0016.
- 1 to 13: see the mapping below.
- 14.1: test review. The names state input and result. Clocks are fakes (`test-support/fakes/clock.ts`), randomness is `ScriptedRandomSource`, `check:secrets` passes, and the illustrative PIN appears only in tests.
- 14.2: the K1 consumer and `tenant_ref` tests were extended for `max_terminals` and `terminal_event_seq` in `b7f074b`.
- 14.3: the mapping below.
- 14.4: the drift check above.

## Scenario to test mapping (task 14.3)

The mapping covers every scenario of the five capability specs. Paths are relative to `CC_SUIT_TENANT_ADMIN`, and the quoted text is the start of the test name. No scenario is without a test.

### terminal-registry

| Scenario | Test |
|---|---|
| Create a terminal | `src/terminals/create-terminal.db.test.ts` "returns a generated id, the store of the path, pending_enrolment, version 1 and a PIN of 10 digits"; `terminal-routes.db.test.ts` "creates a terminal: 201" |
| Identity fields cannot be supplied | `src/terminals/validators.test.ts` "rejects %s in the body with 422 UNKNOWN_FIELD" (terminal_id, tenant_id, store_id, status, version, pin, credential_generation) |
| Code format | `validators.test.ts` "rejects %s with 422 VALIDATION_FAILED" (`c 01`, empty, 21 characters, symbol), "keeps the code in upper case" |
| Name rules | `validators.test.ts` (empty name, 101 characters, email-shaped), "trims the name" |
| Code unique per store, case-insensitive | `tests/db/terminal.db.test.ts` "refuses the same code in another letter case"; `create-terminal.db.test.ts` "answers 409 TERMINAL_CODE_CONFLICT"; route test (lower case) |
| Same code in another store or tenant | `terminal.db.test.ts` "allows the same code in two stores of one tenant and in two tenants"; `create-terminal.db.test.ts` "allows the same code in another store" |
| Store of another tenant | `create-terminal.db.test.ts` "answers 404 STORE_NOT_FOUND for a store of another tenant"; route test "answers 404 for a store of another tenant" |
| Closed store | `create-terminal.db.test.ts` "answers 409 STORE_CLOSED" |
| Database trigger | `terminal.db.test.ts` `it.each(['tenant_id', 'terminal_id', 'store_id'])` (immutable identity) |
| No move between stores | `change-terminal.db.test.ts` "keeps the identity"; route test "answers 422 UNKNOWN_FIELD for store_id" |
| Identifier is never reused | `retire-terminal.db.test.ts` "keeps the retired terminal readable and its code reserved"; `terminal.db.test.ts` "keeps a retired terminal code reserved" |
| Enrolment changes the state | `src/terminals/enrolment/exchange.db.test.ts` "marks the terminal enrolled at version 2"; `state-machine.test.ts` decideEnrol |
| Rename | `change-terminal.db.test.ts` "renames a pending terminal", "writes one terminal-changed event" |
| Stale version | `change-terminal.db.test.ts` "refuses a stale expected_version"; `state-machine.test.ts` |
| No-op change | `change-terminal.db.test.ts` "treats the current name as a no-op"; `state-machine.test.ts` |
| Retire | `retire-terminal.db.test.ts` "retires a pending terminal at version 2", "retires an enrolled terminal at version 3" |
| Retired terminal cannot change | `change-terminal.db.test.ts` "refuses a retired terminal"; `reissue-pin.db.test.ts`, `retire-terminal.db.test.ts` (409 TERMINAL_RETIRED) |
| Limit reached | `create-terminal.db.test.ts` "refuses the terminal after the limit with TERMINAL_LIMIT_REACHED, writes no terminal and no event" |
| Retirement frees a place | `retire-terminal.db.test.ts` "frees a place under the limit" |
| Raised limit | `create-terminal.db.test.ts` "accepts creations up to a raised limit after a K1 event" |
| Limit lowered below the count | same test, "and refuses them after a lowered one without touching the terminals" |
| Limit per tenant | `create-terminal.db.test.ts` "is per tenant", "counts the terminals of every store of the tenant against one limit" |
| Concurrent creations | `create-terminal-concurrency.db.test.ts` "with 22 terminals and a limit of 24, five parallel creations give exactly 2 successes" |
| Limit not yet known | `create-terminal.db.test.ts` "answers 409 TENANT_NOT_PROVISIONED when the snapshot has no max_terminals" and "for a tenant without any snapshot" |
| Suspended tenant | `create-terminal.db.test.ts` "answers 403 TENANT_SUSPENDED"; change, reissue and retire tests |
| K1 consumer carries the limit | `src/k1/decide-tenant-event.test.ts` "max_terminals (terminal registry)"; `k1-consumer.db.test.ts` "activation stores max_terminals 24, a limit change to 30 updates it"; `parse-k1-envelope.test.ts` "max_terminals"; `tests/db/tenant-ref-terminals.db.test.ts` |
| List a store's terminals | `terminal-routes.db.test.ts` "lists the terminals of a store ordered by code with status, version, has_valid_pin and pin_expires_at" |
| Filter by status | `terminal-routes.db.test.ts` "filters by status and pages with a keyset cursor" |
| Another tenant's terminal | `terminal-routes.db.test.ts` "reads one terminal, and answers 404 for the terminal of another tenant identical to an unknown id" |
| No secret in any read | `terminal-routes.db.test.ts` "never shows a PIN, a hash, a public key, a credential or a generation in any read (scan)" |
| Service read of full state | `terminal-routes.db.test.ts` "GET /k3/tenants/:tenantId/terminals" (both tests) |

### terminal-pin

| Scenario | Test |
|---|---|
| Format | `src/terminals/pin.test.ts` "always returns exactly 10 digits", "keeps leading zeros" |
| Uniform digits | `pin.test.ts` "accepts 0 and 9,999,999,999 unchanged", "discards a value above the range and draws again (no modulo bias)" |
| Collision is retried | `pin.test.ts` generateUniquePin; `create-terminal.db.test.ts` "is drawn again when the first draw is already taken" |
| Never chosen by a user | `validators.test.ts` "rejects a PIN chosen by the caller" (reissue), `pin` in the create body (UNKNOWN_FIELD) |
| Uniqueness across tenants | `create-terminal.db.test.ts` "is different for two tenants, enforced by the primary key"; `tests/db/enrolment-tables.db.test.ts` "makes the PIN unique across tenants" |
| No plain PIN in the database | `create-terminal.db.test.ts` "is nowhere in the database ... (scan)"; `test-support/security/pin-scan.db.test.ts` |
| Hash depends on the key | `pin.test.ts` "is keyed: the same PIN hashed under two keys gives two hashes"; `create-terminal.db.test.ts` "stores the keyed hash of the PIN with its key id" |
| Key rotation | `pin.test.ts` "after a rotation finds a PIN hashed with the previous key"; `exchange.db.test.ts` "key rotation"; `create-terminal.db.test.ts` "writes one lookup row per active key during a rotation" |
| Lookup row holds no secret | `enrolment-tables.db.test.ts` "holds only the hash, the key id, the target tenant id, the terminal id and the expiry" |
| Creation response | `terminal-routes.db.test.ts` "creates a terminal: 201 with { data, message }, the generated id, the PIN once, and Cache-Control no-store" |
| Later reads | `terminal-routes.db.test.ts` "never shows a PIN ... in any read (scan)" |
| Never in logs, events or audit | `create-terminal.db.test.ts` (scan), route test "never puts the PIN in a log line, an event or an audit record", `exchange.db.test.ts` and `device-route.db.test.ts` (scan), `tests/scaffold/enrolment-no-body-logging.test.ts` |
| Never in error messages | `pin.test.ts` "never repeats the rejected value in the error message"; `enrolment-body.test.ts` "never repeats the PIN"; `record-terminal-audit.test.ts` "does not repeat a rejected value" |
| Valid inside the window | `exchange.db.test.ts` "accepts the PIN at 71 hours"; `create-terminal.db.test.ts` "sets pin_expires_at 72 hours after the clock" |
| Expired | `exchange.db.test.ts` "refuses an expired PIN at 73 hours and records terminal.enrolment_rejected with PIN_EXPIRED" |
| Reads after expiry | `terminal-routes.db.test.ts` "shows has_valid_pin false after the PIN expired, with status pending_enrolment" |
| Reissue on a pending terminal | `reissue-pin.db.test.ts` "returns a new PIN, replaces the lookup row, keeps the status and the version and writes no event", "writes one terminal.pin_reissued audit record" |
| Reissue on an enrolled terminal | `reissue-pin.db.test.ts` "returns it to pending_enrolment at version 3, raises the credential generation and calls the issuer revoke" |
| Retired terminal | `reissue-pin.db.test.ts` "refuses a retired terminal with 409 TERMINAL_RETIRED" |
| Role required | `terminal-routes.db.test.ts` "answers 403 FORBIDDEN without the role" (reissue) |
| Reissue clears a lock | `reissue-pin.db.test.ts` "clears the terminal lock and the failed-request counter"; `limits.db.test.ts` "is cleared by a reissue" |

### terminal-enrolment-exchange

| Scenario | Test |
|---|---|
| Successful exchange | `exchange.db.test.ts` "answers enrolled with the ids of the registry", "marks the terminal enrolled at version 2, spends the PIN"; `device-route.db.test.ts` "exchanges the PIN: 201" |
| PIN cannot be used twice | `exchange.db.test.ts` "refuses the same PIN a second time and requests no second credential" |
| Two parallel exchanges | `exchange.db.test.ts` "give one enrolment and one refusal for one PIN, and the issuer is called once" |
| Credential is bound to the terminal | `exchange.db.test.ts` "calls the issuer with the tenant, store, terminal, key and next generation taken from the registry"; `device-route.db.test.ts` "answers 422 UNKNOWN_FIELD for a tenant, terminal or store id in the body" |
| After enrolment the PIN is not needed | `exchange.db.test.ts` (spent PIN refused); `terminal-routes.db.test.ts` "routes that must not exist" (no other route accepts a PIN); the contract is written in `docs/contracts.md` (issuer port) |
| Reasons look the same | `uniform-failure.test.ts` (all four); `exchange.db.test.ts` "answers the same 401 for an unknown PIN, an expired PIN, a spent PIN, an old reissued PIN and a wrong expected store" |
| Reason is kept for the operator | `exchange.db.test.ts` "writes an attempt row with the reason for an unknown PIN", the closed store and expired cases (audit reason) |
| Timing does not separate unknown from known | `exchange.db.test.ts` "does the same database calls for an unknown PIN and an expired one before answering" |
| Body shape is validated first | `device-route.db.test.ts` "answers 422 VALIDATION_FAILED for a 9-digit PIN and for a missing key, whether or not a PIN exists"; `enrolment-body.test.ts` |
| Expected store matches | `exchange.db.test.ts` "succeeds when the expected store is the store of the terminal" |
| Expected store differs | `exchange.db.test.ts` "keeps the PIN valid after a wrong expected store and counts the request against the terminal" |
| Closed store | `exchange.db.test.ts` "refuses a closed store and records the reason in the audit, without calling the issuer" |
| Suspended tenant | `exchange.db.test.ts` "refuses a suspended tenant without calling the issuer" |
| Within the limit | `limits.db.test.ts` "processes 10 attempts in a minute" |
| Above the limit | same test, "answers the 11th with a wait and does not look the PIN up"; "tells the source to wait until its oldest counted attempt leaves the minute" |
| Other sources are not affected | `limits.db.test.ts` "does not affect another source" |
| Source is opaque | `limits.db.test.ts` "stores an opaque key, never the address"; `enrolment-tables.db.test.ts` "hold no address and no PIN" |
| Source locked | `limits.db.test.ts` "locks a source after 5 failures in 10 minutes for 15 minutes: even a correct PIN answers a wait and is not consumed" |
| Lock grows | `limits.db.test.ts` "doubles the lock the second time (30 minutes)", "caps the lock at 24 hours" |
| Unlock after the time | `limits.db.test.ts` "unlocks the source after the time, and the PIN that was not consumed then works" |
| Terminal lock on repeated bad requests | `limits.db.test.ts` "lock of a terminal" (four tests) |
| Counters survive a rolled-back exchange | `limits.db.test.ts` "counts the failure of an exchange that rolled back"; `exchange.db.test.ts` "records the rolled-back exchange as an attempt with outcome error" |
| Threshold crossed | `failure-alarm.test.ts` "stays normal at 100 failures in a minute and tightens at 101", "writes one WARN log ... never a PIN"; `limits.db.test.ts` "global failure alarm" |
| Back to normal | `failure-alarm.test.ts` "returns to normal after the rate stayed below the threshold for a full minute" |
| Issuer unavailable | `exchange.db.test.ts` "answers 503 ISSUER_UNAVAILABLE, keeps the terminal pending with its lookup row and writes no event", "answers 503 when the issuer takes longer than its time limit" |
| Retry after the issuer recovers | same test, "then a retry succeeds"; `device-route.db.test.ts` "answers 503 ... and a retry succeeds" |
| Issuer called with the row locked | `exchange.db.test.ts` "make the second one wait for the lock while the issuer is slow, and then refuse it" |
| Retire an enrolled terminal | `retire-terminal.db.test.ts` "retires an enrolled terminal at version 3 and calls the issuer revoke with its terminal id and generation" |
| Retire a pending terminal | `retire-terminal.db.test.ts` "retires a pending terminal at version 2 ... no credential revoked" |

### terminal-events-k3

| Scenario | Test |
|---|---|
| Created event content | `src/events/append-terminal-event.test.ts` "builds terminal-created with the full state"; `tests/contracts/k3-terminal-contract.test.ts` |
| Changed event carries full state | `append-terminal-event.test.ts` "terminal-changed carries the full state"; `change-terminal.db.test.ts` "carries status enrolled in the event" |
| Retired event | `append-terminal-event.test.ts` "terminal-retired carries the ids only"; `retire-terminal.db.test.ts` "writes one terminal-retired event carrying the ids only" |
| Return to pending after reissue | `reissue-pin.db.test.ts` "writes a terminal-changed event with status pending_enrolment and version 3" |
| No secret in any event | `append-terminal-event.test.ts` "no secret field is possible"; `k3-terminal-contract.test.ts` "no secret can travel in a terminal event"; `relay-terminal.db.test.ts` "publishes a terminal event whose payload carries no secret" |
| Schema and examples agree | `k3-terminal-contract.test.ts` "the golden example of %s validates", "the examples are what the code produces", "fails a terminal-created example without storeId" |
| One event per creation | `create-terminal.db.test.ts` "writes one terminal-created event (version 1, tenant_seq 1), one terminal.created audit record and one lookup row, in one commit" |
| Rollback leaves nothing | `create-terminal.db.test.ts` "rolls everything back when a step after the event fails" |
| Rejected request writes no event | `create-terminal.db.test.ts` (limit, closed store); `change-terminal.db.test.ts` (stale version) |
| Reissue on a pending terminal | `reissue-pin.db.test.ts` "... writes no event" |
| Separate sequence without gaps | `src/events/terminal-sequence-gaps.db.test.ts` (both tests) |
| Version per terminal | `create-terminal.db.test.ts` (version 1), `change-terminal.db.test.ts` (rename version 2); `state-machine.test.ts` "raises the version by exactly 1" |
| Publish and mark | `src/events/relay-terminal.test.ts` "publishes 2 unpublished terminal events of one tenant in order and marks both published"; `relay-terminal.db.test.ts` |
| Crash between publish and mark | `relay-terminal.test.ts` "publishes the event again with identical content after a crash between publish and mark" |
| Relay role is narrow | `tests/db/relay-role.db.test.ts` "relay role tadmin_relay on terminal_event"; `tests/db/privilege-matrix.db.test.ts` |
| Consumer replay kit | `test-support/k3/replay-kit.test.ts` "delivers the golden terminal-created example twice" |
| Consumer meets a terminal before its store | `replay-kit.test.ts` "provides the case of a terminal event that arrives before the event of its store", "hold and retry" |
| Pull from a cursor | `src/events/terminal-feed.db.test.ts` "returns the events after the cursor 1 in order with their original event ids" and the paging tests |
| Re-publish a range | `src/events/terminal-replay.db.test.ts` "republishes the 3 stored terminal events with identical ids, writes no new row and one k3.replayed audit record" |
| Replay of an empty range | `terminal-replay.db.test.ts` "exits non-zero, publishes nothing and writes no audit record for a range with no events" |
| Events are never deleted | `tests/db/terminal-event.db.test.ts` "append-only" (app role delete and payload update refused, owner only published fields) |
| Tenant isolation of the feed | `terminal-feed.db.test.ts` "does not contain the store events of the tenant or any event of another tenant" |
| Feed authentication | `terminal-feed.db.test.ts` "answers 401 for no key, a wrong key and a tenant access token, and never prints the key" |

### terminal-access-and-audit

| Scenario | Test |
|---|---|
| No token | `terminal-routes.db.test.ts` "answers 401 UNAUTHENTICATED without a token", "answers 401 without a token" (reads) |
| Role required to write | `terminal-routes.db.test.ts` 403 tests for create, PATCH, reissue and retire |
| Tenant never from the body or query | `terminal-routes.db.test.ts` "takes the tenant from the token: a tenant_id in the query is ignored and a body tenant_id is refused" |
| No delete route | `terminal-routes.db.test.ts` "has no DELETE route for a terminal: 405", "registers no DELETE route and no PUT route at all"; `terminal.db.test.ts` "has no DELETE grant for the app role" |
| Device route needs no user token but is limited | `device-route.db.test.ts` "ignores a user access token: the exchange rules apply as for any caller", "answers 429 TOO_MANY_ATTEMPTS" |
| Cross-tenant probes | `tests/isolation/tenant-admin-harness.isolation.test.ts` "runs every planned probe once per (table, role) pair and all pass"; cross-tenant tests in `terminal.db.test.ts`, `terminal-event.db.test.ts`, `terminal-audit.db.test.ts` |
| No tenant setting | `terminal.db.test.ts` "none without a tenant value"; `terminal-event.db.test.ts` "a session without a tenant value no event"; harness coverage audit |
| Application role has no bypass | `tenant-admin-harness.isolation.test.ts` role audits for `tadmin_app`, `tadmin_relay` and `tadmin_enrol`; `privilege-matrix.db.test.ts` "gives no role BYPASSRLS or SUPERUSER" |
| Enrolment role privileges | `enrolment-tables.db.test.ts` "tadmin_enrol privileges"; `privilege-matrix.db.test.ts` |
| Application role cannot read the hash | `enrolment-tables.db.test.ts` "lets the app role select tenant and terminal ids and refuses to select the hash, with SELECT * as well" |
| API role cannot read the other operations tables | `privilege-matrix.db.test.ts` "keeps the application role away from pin_hash and from the attempt and lockout tables altogether" |
| Allowlist carries a reason | `tenant-admin-harness.isolation.test.ts` "allowlists the three operations tables with the reason" |
| Audit written with the change | `create-terminal.db.test.ts` (one terminal.created record, in one commit); `record-terminal-audit.test.ts` "inserts one terminal_audit row with the actor, the terminal, the changes and the correlation id" |
| Audit cannot be edited | `tests/db/terminal-audit.db.test.ts` "refuses %s by the app role" and "refuses %s by the migrator through a trigger" |
| Reissue is audited | `reissue-pin.db.test.ts` "writes one terminal.pin_reissued audit record with the actor and no PIN" |
| Forbidden keys | `record-terminal-audit.test.ts` "rejects a sensitive key nested in the changes and an email address as a value" |
| Attributable enrolment failures | `exchange.db.test.ts` (audit `terminal.enrolment_rejected` with reason: expired, closed store); `record-terminal-audit.test.ts` "accepts a reason code for an enrolment rejection, with the actor device" |
| Retention of attempts | `limits.db.test.ts` "cleanup of old attempts" (both tests); `cleanup-command.test.ts` |

## Outcome

- Step 15 status: PASS
- Blocking issues: none
