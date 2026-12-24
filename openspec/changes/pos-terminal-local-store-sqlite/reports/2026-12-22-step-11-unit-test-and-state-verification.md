# Step 11 Report - Unit Tests and State Verification (sections 10 to 14)

- Date: 2026-12-22
- Change: pos-terminal-local-store-sqlite
- Agent: cc-pos-agent, lane par-ver (worktree `.factory-worktrees/par/ver/CC_SUIT_POS`, branch `par/ver`, head `4d2594d`)
- Two specs added in this lane sit in folders owned by other lanes (`features/checkout/` L7, `features/receipt/` L8): new files only, no edit of an existing file.
- Machine: shared with the three other parallel lanes; load average 55 to 75 during the runs. Node 22.22.3.

## Commands Executed
All from the worktree root, output redirected to files, tails read.
- `npm run check:store-migrations --workspace @cc-suit/store-sqlite`: `check-store-migrations: ok`
- `npm run test:crash --workspace @cc-suit/store-sqlite` (Jest `--maxWorkers=2`, project `crash`)
- `npx jest --selectProjects unit --maxWorkers=2` in `packages/store-sqlite` (the `unit` project of `npm run test:unit`)
- `npm run test:conformance --workspace @cc-suit/store-sqlite`
- `npm run test:stub-fails --workspace @cc-suit/store-sqlite`
- `npm run test:unit --workspace @cc-suit/pos-core`, `npm run test:unit --workspace @cc-suit/replica-client`, `npm run terminal:test` (the packages and the terminal that this change touches or that consume it)
- the parts of `npm run verify:fast` listed below; the chain as a whole was NOT run (the brief forbids the root `test:unit`, which chains every workspace)

`npm run test:unit --workspace @cc-suit/store-sqlite` is `check:store-migrations && test:crash && jest unit`: a crash failure stops it before the unit project, so its three parts were run on their own.

## Unit Test Results
| Run | Result | Time |
|---|---|---|
| `test:crash` | 4 suites: 3 passed, 1 failed; 9 tests: 8 passed, 1 failed, 0 skipped | 39 s |
| unit project of the store | 41 suites passed; 349 tests passed, 0 failed, 0 skipped | 26 s |
| `test:conformance` | 1 suite; 78 tests passed, 0 skipped | 5 s |
| `test:stub-fails` | 1 suite; 3 tests passed (the suite fails against the stubs, as it must) | 7 s |
| replica-client unit | 8 suites; 139 passed | 30 s |
| pos-core unit | 61 suites: 60 passed, 1 failed; 914 tests: 913 passed, 1 failed | 127 s |
| terminal (`terminal:test`) | 53 files; 508 tests passed, 0 failed (506 before the two files this lane added) | 36 s |

Failures, each classified:
1. **Known, not fixed** `packages/store-sqlite/tests/crash/migrate-kill.test.ts` "keeps each file whole after 50 kills...". Cause: its `CREATES` table lists only the files of this change, and since the till lane (L8, migration 301 to 320) and the identity lanes the store creates `till_session`, `till_one_open` and more. The diff shows `index:till_one_open` and `table:till_session` as unexpected objects in every run; the second expectation (`schema` `till: 0, identity: 0`) is stale for the same reason. The test is owned by this change but the files it misses belong to L8, L1 and L9; the lane brief says report, do not fix. One-line fix for the owner: derive the expected objects from the manifests instead of a literal table.
2. **Load-dependent, not a defect** `packages/pos-core/src/checkout/catalogue/search.test.ts` "answers 100 two-token queries on 50,000 presentations in under 50 ms each": 154 ms at a load average of 74 (four lanes running Jest). Re-run alone with `--runInBand` twice: 9 passed of 9 both times.
3. `lan-surface.test.ts` (the other known failure of the brief) did NOT fail in this worktree: it passed (why was not examined; the lane brief expected it to fail).

## Mutation spot check by hand (task 10.3)
One edit of the source, the named test file or folder run, the file restored by copy. All restored (`git status` clean after each).
| # | Rule | Mutation | Run | Result |
|---|---|---|---|---|
| 1 | Replica applies only a newer row | `row_version >` to `>=` in `replica.sqlite.ts` | `tests/repositories/replica` | killed: 1 failed ("applies versions 4, 5, 6 over a held 5 as STALE, STALE, APPLIED") |
| 2 | Purge keeps quarantined entries | drop `state <> 'QUARANTINED'` in `purgeAcknowledged` | `tests/repositories/upload-queue` | killed: 1 failed |
| 3 | Claim waits for the retry time | `next_retry_at <= ?` to `< ?` in `claimBatch` | `tests/repositories/upload-queue` | SURVIVED the repository tests (7 passed); killed by the conformance suite: `upload-queue.claim-order-and-retry-time` and `upload-queue.retry-returns-an-in-flight-entry-to-pending` (2 failed). The shared suite is the test of record for this boundary |
| 4 | Wipe refuses an unsynced entry | `ack_level < 2` to `< 1` in `wipe.ts` | `tests/store/wipe` | killed: 1 failed |
| 5 | Migration runner refuses a late lower number | `file.number <` to `<=` | `tests/runner` | equivalent mutant, survives by construction: a file not yet applied cannot share its area and number with the highest applied file, so `<=` and `<` give the same answer for every input |
| 6 | same rule | drop the `MIGRATION_OUT_OF_ORDER` guard | `tests/runner` | killed: 1 failed ("refuses a late lower number with MIGRATION_OUT_OF_ORDER") |
| 7 | A completed sale is immutable | drop the `SALE_ALREADY_COMPLETED` guard in `sale.sqlite.ts` | `tests/repositories/sale` | killed: 1 failed |

## State Verification (no database; the store is a file in a temporary folder)
- Pre-test baseline: temporary store folders `p02-*` in the OS temp directory: 0. `schema_migrations` of a fresh store file: the table does not exist before the runner (0 rows); checked with the Node adapter on a new file before `migrate()`.
- Post-test: `p02-*` folders: 0; child processes of the crash tests left: 0 (`ps`); `git diff par/base -- vendor`: empty.
- **State was not equal to the baseline once.** The root unit project (`npx jest --selectProjects unit` at the repository root, run for the verify:fast component list) emitted 26 untracked `.js` files under `packages/cloud-kit/src/**` (19) and `vendor/k9/src/fleet-contract/**` (7). They were removed by name (the list is the output of `git status`), and `git status --short` is empty again. Nothing else changed.
- The same run also built git-ignored outputs: `services/gateway/dist`, `services/reporting/dist`, `services/reporting/.serverless`, `services/sync/dist`, `services/sync/.serverless` (they broke `npm run lint`: 515 errors on `dist/*.js`); removed, and `lint` is 0 again. `apps/terminal/dist` and `apps/terminal/android/app/src/main/assets` were also (re)created at the same minute and are git-ignored; they were left, because it could not be shown that they were absent before and neither affects lint, typecheck or `git status`.
- State restored: Yes (tracked and untracked files, and the services build outputs); the two ignored terminal folders above are the exception.

## The components of `verify:fast` that were run (exit code)
Run at `af3b113`, and `typecheck` and `lint` run again at head `4d2594d` (only test files were added since): `check-node-major` 0; `typecheck` 0 (81 s, again 42 s); `lint` 0 (106 s, again 72 s after the cleanup above; 1 warning: unused `eslint-disable` at `apps/terminal/src/app/features/replica-status/replica-status-slot.component.spec.ts:111`, a P03 file); `check:secrets` 0; `check:service-changelogs` 0; `check:vendor` 0; `check:vectors` 0; `check:no-key-deps` 0; `check:i18n` 0; `check:shared-drift` **1**; `check:ownership` **1**; root `jest --selectProjects unit` **9 suites failed** (12 tests failed, 627 passed, 3 skipped). Not run: the `test:unit` of the other workspaces (sync-core, fiscal-client, cloud-kit, store-ports, device-ports, sync-store-pg, the services), by order of the lane.
Why the red ones are not from this branch (`git diff --stat par/base..HEAD` is 11 files, all tests or docs of P01 to P03 and two terminal specs, none in these suites):
- `check:shared-drift`: the manifest is stale for `.githooks/DISABLED`, `pre-commit`, `pre-push` (the qa base has the hooks disabled) and the three Phase 1 siblings are not at `../` of a worktree.
- `check:ownership`: `tests/ownership/ownership.test.ts` "has no same-wave overlap": `packages/store-sqlite/tests/repositories/device-credential.sqlite.test.ts` is owned by L1 and L2 in wave 1. For the orchestrator (15.1); the file came with the device-credential change.
- Root unit, 9 suites: `tests/ownership` (the same overlap); `tests/scaffold/workspaces` (reads `.factory-worktrees/CC_SUIT_MAESTRA/.nvmrc`, which a worktree does not have); `tests/services/serverless` (the gateway `serverless.yml` now lists `connect`, `disconnect`, `frame`, which the test does not expect); `tests/terminal/structure` (the enrolment feature route is no longer an empty array); `tests/shared/hooks`, `tests/shared/shared-files`, `tests/services/serverless-package`, `tests/services/check-service-changelogs`, `tests/docs/verify-chain`: causes not examined (the shared-drift output names the disabled hooks and the absent siblings, which probably explain the first two).

## Scenario to test map (task 10.2)
Mapping method: every scenario of `specs/*/spec.md` was matched to the test whose name and body best fit its WHEN and THEN lines (a scored name search, then by hand). Rows ending in `~` had a weak name match and were checked by hand against the WHEN/THEN text; the other rows were matched by name only and not re-read line by line. A scenario with no test of its own would be written `GAP`; there is none.

Rows where the first-pass name match was replaced by a hand-chosen test (11: Device run is not claimed, Fresh store, Lint, Range checker, Selection cannot be empty, Unique pair, Sequence under serial writers, Free pages do not keep the data, Closed store, Printed commits are durable, Cursor and records agree).

| Capability | Scenario | Test (file:line, test name) |
|---|---|---|
| sqlite-driver-and-migrations | Pragmas | `packages/store-sqlite/tests/driver/driver-contract.ts:20` "sets WAL on both connections, synchronous FULL on the writer and foreign keys on both" |
| sqlite-driver-and-migrations | Reader sees only committed rows | `packages/store-sqlite/tests/driver/driver-contract.ts:29` "does not show uncommitted rows to the reader, and shows them after COMMIT" |
| sqlite-driver-and-migrations | Bound parameters only | `packages/store-sqlite/tests/static-checks.test.ts:45` "has no template literal with ${ as the first argument of run, all or get" |
| sqlite-driver-and-migrations | No Node in the browser entry | `packages/store-sqlite/tests/static-checks.test.ts:63` "imports no node:* module and no Node built-in" |
| sqlite-driver-and-migrations | Contract test with the fake plugin | `packages/store-sqlite/tests/driver/capacitor-sqlite.driver.test.ts:74` "maps BEGIN, COMMIT and ROLLBACK to the transaction calls of the plugin and uses the reader connection read-onl" |
| sqlite-driver-and-migrations | Key is not kept | `packages/store-sqlite/tests/driver/capacitor-sqlite.driver.test.ts:48` "keeps no copy of the key: the serialised driver and its own enumerable and symbol properties hold no encoding " |
| sqlite-driver-and-migrations | Device run is not claimed | `packages/store-sqlite/tests/conformance/conformance-pattern.test.ts:16` "registers exactly the implemented blocks (the six of this change, device-credential from lane L1, till and tender from lane L8)" |
| sqlite-driver-and-migrations | Fresh store | `packages/store-sqlite/tests/store/sqlite-store.test.ts:18` "runs the runner and reports the schema of every area" (16 files, base numbers) and `packages/store-sqlite/tests/runner/migration-runner.test.ts:31` "applies every file of a fresh store and reports the highest number per area" (synthetic files); spec note added |
| sqlite-driver-and-migrations | Second run | `packages/store-sqlite/tests/runner/migration-runner.test.ts:54` "applies nothing on a second run" ~ |
| sqlite-driver-and-migrations | Changed file | `packages/store-sqlite/tests/runner/migration-runner.test.ts:61` "refuses a changed applied file with MIGRATION_CHECKSUM_MISMATCH naming area and number" |
| sqlite-driver-and-migrations | Failing file | `packages/store-sqlite/tests/runner/migration-runner.test.ts:90` "rolls back a failing file, names area and number and does not leak the SQL" ~ |
| sqlite-driver-and-migrations | Late file | `packages/store-sqlite/tests/runner/migration-runner.test.ts:72` "refuses a late lower number with MIGRATION_OUT_OF_ORDER" |
| sqlite-driver-and-migrations | Other lanes' folders are read | `packages/store-sqlite/tests/runner/migration-runner.test.ts:110` "reads the folders of other lanes as well" |
| sqlite-driver-and-migrations | Lint | `packages/store-sqlite/tests/migration-files.test.ts:24` "follow the lint rules" |
| sqlite-driver-and-migrations | Range checker | `packages/store-sqlite/tests/check-store-migrations.test.ts:41` "passes on a migration inside its range" |
| sqlite-driver-and-migrations | Same list | `packages/store-sqlite/tests/runner/migration-sources.test.ts:46` "both sources give the same list for the same content" ~ |
| sqlite-driver-and-migrations | Id outside every range | `packages/store-sqlite/tests/runner/migration-sources.test.ts:41` "the bundled source refuses an id outside every area range" |
| sqlite-repositories | Blocks green | `packages/store-sqlite/tests/conformance/conformance-pattern.test.ts:20` "has a name pattern that matches every id of the implemented blocks and no id of another block" ~ |
| sqlite-repositories | Selection cannot be empty | `packages/store-sqlite/tests/conformance/conformance-pattern.test.ts:20` "has a name pattern that matches every id of the implemented blocks and no id of another block" |
| sqlite-repositories | Same answers as the fake | `packages/store-sqlite/tests/conformance/differential.test.ts:195` "gives the same answer and the same code for 125 seeded %s operations" |
| sqlite-repositories | Rollback releases nothing | `packages/store-sqlite/tests/repositories/sale.sqlite.test.ts:19` "releases nothing when a transaction rolls back after createDraft" |
| sqlite-repositories | Two terminals | `packages/store-sqlite/tests/repositories/sale.sqlite.test.ts:31` "gives two terminals sequences 1 to 10 each without gaps" |
| sqlite-repositories | Completed sale is immutable | `packages/store-sqlite/tests/repositories/sale.sqlite.test.ts:41` "throws SALE_ALREADY_COMPLETED on a second complete and SALE_IMMUTABLE on an update after it" |
| sqlite-repositories | Unique pair | `packages/store-sqlite/tests/schema/sale-schema.test.ts:34` "refuses a second sale with the same terminal and sequence, and a repeated sale id" |
| sqlite-repositories | Raw update refused | `packages/store-sqlite/tests/schema/log-schema.test.ts:40` "aborts a raw UPDATE and a raw DELETE with EVENT_LOG_APPEND_ONLY" |
| sqlite-repositories | Chain detects tampering | `packages/store-sqlite/tests/repositories/event-log.sqlite.test.ts:52` "reports the tampered sequence when the payload of event 3 is changed behind the port" |
| sqlite-repositories | Same event again | `packages/store-sqlite/tests/repositories/event-log.sqlite.test.ts:25` "returns the stored entry from append and the same entry for the same event again" |
| sqlite-repositories | Sequence under serial writers | `packages/store-sqlite/tests/repositories/event-log.sqlite.test.ts:58` "gives sequences 1 to 50 and a verified chain to 50 concurrent appends" |
| sqlite-repositories | Level 1 is not claimed again | `packages/store-sqlite/tests/repositories/upload-queue.sqlite.test.ts:19` "does not claim a level-1 entry again and lists it as PENDING at level 1" |
| sqlite-repositories | Purge keeps what matters | `packages/store-sqlite/tests/repositories/upload-queue.sqlite.test.ts:41` "purges only the old level-2 entry that is not quarantined and returns 1" |
| sqlite-repositories | Counts | `packages/store-sqlite/tests/repositories/upload-queue.sqlite.test.ts:36` "counts {pending 1, inFlight 0, awaitingCloud 1, quarantined 1, acknowledged 2}" |
| sqlite-repositories | Restart after a crash | `packages/store-sqlite/tests/repositories/upload-queue.sqlite.test.ts:48` "returns two IN_FLIGHT entries to PENDING after a reopen and reports 2" |
| sqlite-repositories | Known key, same body | `packages/store-sqlite/tests/repositories/upload-queue.sqlite.test.ts:58` "returns the first entry for a known key and the same body, and refuses a different body" |
| sqlite-repositories | Wipe of synced data | `packages/store-sqlite/tests/store/wipe.test.ts:49` "empties every table except schema_migrations, keeps the schema, and restarts the sequences" |
| sqlite-repositories | Unsynced entry blocks the wipe | `packages/store-sqlite/tests/store/wipe.test.ts:70` "refuses a level-1 entry and then a quarantined level-2 entry with counts only, and deletes nothing" |
| sqlite-repositories | Forced wipe | `packages/store-sqlite/tests/store/wipe.test.ts:82` "wipes unsynced entries when forced" |
| sqlite-repositories | Triggers survive | `packages/store-sqlite/tests/store/wipe.test.ts:88` "keeps the append-only triggers after a wipe and after a failed wipe" |
| sqlite-repositories | Failure is atomic | `packages/store-sqlite/tests/store/wipe.test.ts:101` "is atomic: a raising trigger on one table leaves every aggregate with its rows" |
| sqlite-repositories | Free pages do not keep the data | `packages/store-sqlite/tests/store/wipe.test.ts:110` "leaves no marker in the database file or the WAL file" |
| sqlite-repositories | Closed store | `packages/store-sqlite/tests/store/sqlite-store.test.ts:59` "rejects with STORE_CLOSED after close, for every kind of call" |
| sqlite-repositories | Wiring file untouched | `packages/store-sqlite/tests/repositories/device-credential.sqlite.test.ts:233` "keeps src/adapter/repositories.ts equal to the wave 1 base (A-10)" |
| sqlite-repositories | Stubs of the other five aggregates | `packages/store-sqlite/src/repositories/not-implemented.test.ts:68` "cover the 9 aggregates of the port" |
| sqlite-repositories | Replica cursor carries the applied sequence | `packages/store-sqlite/tests/repositories/replica.sqlite.test.ts:23` "round-trips the cursor state with appliedSeq and keeps it after reopen" |
| sqlite-repositories | Stale and equal | `packages/store-sqlite/tests/repositories/replica.sqlite.test.ts:51` "applies versions 4, 5, 6 over a held 5 as STALE, STALE, APPLIED" |
| sqlite-repositories | Tombstone blocks resurrection | `packages/store-sqlite/tests/repositories/replica.sqlite.test.ts:57` "keeps a tombstone that an older upsert cannot resurrect" |
| sqlite-repositories | Page and cursor together | `packages/store-sqlite/tests/crash/replica-kill.test.ts:23` "holds the previous state or the new one, never a mix, after ${RUNS} kills, and ends at the new cursor when the" |
| sqlite-repositories | Paging | `packages/store-sqlite/tests/repositories/replica.sqlite.test.ts:89` "pages 120 records as 50, 50, 20 in entity_id order without a repeat" |
| sqlite-repositories | Limit bounds | `packages/store-sqlite/tests/repositories/replica.sqlite.test.ts:101` "refuses limit 0 and 1,001 and accepts 1,000" ~ |
| sqlite-repositories | Query plans | `packages/store-sqlite/tests/repositories/query-plans.test.ts:52` "claimBatch and list(state) use upload_by_state in the A-7 order without a temporary sort, over 10,000 entries" |
| store-crash-safety | Invariants after each of 100 kills | `packages/store-sqlite/tests/crash/migrate-kill.test.ts:36` "keeps each file whole after ${RUNS} kills and finishes the rest on the next migrate" |
| store-crash-safety | The kill lands inside transactions | `packages/store-sqlite/tests/crash/kill.test.ts:37` "keeps the invariants after ${RUNS} kills with seed ${SEED}, and at least ${MIN_KILLED_INSIDE} land inside a tr" |
| store-crash-safety | Printed commits are durable | `packages/store-sqlite/tests/crash/kill.test.ts:37` "keeps the invariants after ${RUNS} kills with seed ${SEED}, and at least ${MIN_KILLED_INSIDE} land inside a transaction" |
| store-crash-safety | Cursor and records agree | `packages/store-sqlite/tests/crash/replica-kill.test.ts:23` "holds the previous state or the new one, never a mix, after ${RUNS} kills, and ends at the new cursor when the page is applied again" |
| store-crash-safety | Reopen and continue | `packages/store-sqlite/tests/crash/replica-kill.test.ts:23` "holds the previous state or the new one, never a mix, after ${RUNS} kills, and ends at the new cursor when the page is applied again" |
| store-crash-safety | Partial migration | `packages/store-sqlite/tests/crash/migrate-kill.test.ts:36` "keeps each file whole after ${RUNS} kills and finishes the rest on the next migrate" |
| store-crash-safety | Cleanup | `packages/store-sqlite/tests/crash/cleanup.test.ts:6` "leaves no child process, no run folder and no temporary root after a killed run" |
| store-encryption-binding | Node adapter with the production policy | `packages/store-sqlite/tests/encryption/open-sqlite-store.test.ts:68` "refuses the Node adapter under the production policy: ENCRYPTION_REQUIRED, driver closed, no schema written" |
| store-encryption-binding | Node adapter with the development policy | `packages/store-sqlite/tests/encryption/open-sqlite-store.test.ts:77` "opens the Node adapter under the development policy with an unencrypted status and never asks for a key" |
| store-encryption-binding | Capacitor adapter with the fake plugin | `packages/store-sqlite/tests/driver/capacitor-sqlite.driver.test.ts:34` "hands the key to the plugin once, before any connection is opened, and reports an encrypted status" |
| store-encryption-binding | Key store down | `packages/store-sqlite/tests/encryption/open-sqlite-store.test.ts:112` "rejects with KEY_STORE_UNAVAILABLE and creates no database file when the key store is down" |
| store-encryption-binding | File scan | `packages/store-sqlite/tests/encryption/no-key-at-rest.test.ts:49` "finds none of the three encodings in any file of the store directory after writes, a wipe and a close" |
| store-encryption-binding | Error scan | `packages/store-sqlite/tests/encryption/no-key-at-rest.test.ts:71` "finds none of them in the serialised error of a migration that fails during an encrypted open, or in the log l" |
| store-encryption-binding | Schema info | `packages/store-sqlite/tests/store/sqlite-store.test.ts:18` "runs the runner and reports the schema of every area" |

Findings of the map:
- Spec bug, edited first (CLAUDE.md section 7): the scenarios "Schema info" (`store-encryption-binding`), "Partial migration" (`store-crash-safety`) and "Fresh store" (`sqlite-driver-and-migrations`) pinned `till 0, identity 0` (and 10 files), the numbers of this change alone. On the base the registry holds till up to 320, identity up to 651 and 16 files, and `tests/store/sqlite-store.test.ts` pins that. A note naming the base numbers was added to the three scenarios in the spec files.
- Other edits found in the change folder that this lane did not make: `design.md` (D3, the open question OQ-P02-2 and the A-22 note: migrations are TypeScript modules the compiler bundles, no generated file and no `prebuild`) and `specs/sqlite-driver-and-migrations/spec.md` (the "Deterministic" scenario replaced by "Id outside every range", and the bundled-source requirement rewritten). They are uncommitted work of the P02 build session, consistent with the code and with `adapter.md`; left as found.
- "Device run is not claimed" is satisfied by this report and by the section "PoC-8 device checklist (not executed)" of `packages/store-sqlite/docs/adapter.md`, not by a test.
- No scenario had to be added by this lane for P02 (the earlier commit `a5565dc` added "Key is not kept").

## Curl (12.1) and E2E (13.1)
- 12.1 N/A: this change adds no HTTP endpoint, handler or server. The store is an in-process library. No `curl` was run.
- 13.1 N/A: this change has no screen. The screens that use it are written by other changes and run in P23. No lane runs Playwright before wave 6.

## Documentation (14.1 to 14.3)
- 14.1 `packages/store-sqlite/docs/adapter.md` (commit `b8a95e3`) was checked against the code before ticking: `busy_timeout = 5000`, `synchronous = FULL` on the writer and `foreign_keys = ON` (`node-sqlite.driver.ts` lines 73 to 76); the factories `createNodeSqliteAdapter`, `createCapacitorSqliteAdapter`, `createBundledMigrationSource`, `createFsMigrationSource`, `createMigrationRunner`; the wiring file `src/adapter/repositories.ts` has exactly 9 import lines; the area ranges equal `AREAS` of `store-ports`; the crash table equals the four test files and their run counts (100, 50, 50, 2 tests).
- 14.2 Note to the owners of the other aggregates (P04, P06, P09, P10, P24): each replaces only its own `src/repositories/<aggregate>.sqlite.ts` in place, keeps the exported name `create<Aggregate>Repository(database)`, adds migrations only in its own range with its own manifest, and edits no wiring (`src/adapter/repositories.ts` and `src/migrations/index.ts`, amendment A-10). On the base the stub that remains is `fiscal-journal.sqlite.ts` (P24); `markInDoubt` and the state `IN_DOUBT` are P24's SQLite work, and `payments-200.sqlite.test.ts` holds a test that fails the day the journal exists. Whoever adds migration files must also update `tests/crash/migrate-kill.test.ts` (the failure above is that rule broken).
- 14.3 `design.md` of this change already carries the build's difference (migrations as TypeScript modules; the uncommitted edit above); this verification found no further difference and did not edit it. The three spec scenarios above were edited.

## Outcome
- Step 11 status: FAIL as the task defines completion (11.8 open): `migrate-kill` fails and `verify:fast` is red in components outside this branch. The unit project (349), conformance (78) and the other crash tests pass.
- Tasks ticked: 10.1, 10.2, 10.3, 11.1, 11.2, 11.3, 11.4, 11.6, 11.7, 12.1, 13.1, 14.1, 14.2, 14.3.
- Left open on purpose: **11.5** (`verify:fast` was run as the components above, not as a chain, and two of them are red for reasons outside this branch), **11.8** (completion needs the tests to pass; `migrate-kill` fails, and the red `verify:fast` components are not approved exceptions). Section 15 belongs to the orchestrator; the ownership overlap above is its input.
- Blocking issues: `migrate-kill.test.ts` stale on the base (owner: the lanes that added till and identity migrations).
