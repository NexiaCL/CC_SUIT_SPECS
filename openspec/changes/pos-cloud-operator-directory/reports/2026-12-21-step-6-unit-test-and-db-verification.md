# Step 6: unit tests, database state and scenario map (pos-cloud-operator-directory)

Status: sections 1 and 2 (tasks 5.1, 5.2) written 2026-12-21; later sections are added as steps 5.3 and 6 run.

Paths: `S/` = `CC_SUIT_POS/services/sync/src/operators/`, run in the worktree `pos-sync-deploy` of the change `pos-sync-service-aws-deploy` (same code as the lane branch, Node 22.22.3). `contract` = `S/directory-contract.ts`, the suite that runs against the in-memory directory and against PostgreSQL (`pg-directory.db.test.ts`).

## 1. Unit tests and skeleton tests (task 5.1)

- `services/sync` unit: 300 passed (29 suites) after the tests of 2026-12-21.
- E3 skeleton tests (`tests/scaffold`, `tests/ownership`, `tests/services`, `tests/scripts`): 362 passed, 7 failed. None of the failures is caused by this change:
  - `tests/services/serverless.test.ts`: the sync expectations were outdated by this lane (the service has `api`, `k5Relay`, `health` and a bundle build); updated for `sync` only (functions list, `build` script `node scripts/bundle.mjs`). The `gateway` entry fails because the gateway became real in `6a19c27` (another lane): left as is.
  - `tests/services/check-service-changelogs.test.ts` (3): its fixture copies the real `services/sync/db`, which holds `core/0001-sync-terminal.sql` since the P12 commit `e74ba0c`, so the probe `0001-probe.sql` is a duplicate number.
  - `tests/services/serverless-package.test.ts` for `gateway`: `tsc` TS6059 on its build; `sync` passes since task 4.6.
  - `tests/ownership/ownership.test.ts`: lanes L1 and L2 overlap on `packages/store-sqlite/tests/repositories/device-credential.sqlite.test.ts`.
  - `tests/scaffold/workspaces.test.ts`: reads `../CC_SUIT_MAESTRA/.nvmrc`, not present in the worktree layout.

## 2. Scenario map (task 5.2)

50 scenarios of four specs. File names relative to `S/` unless a path is given.

### device-revocation-list (9)

| Scenario | File | Test |
|---|---|---|
| Create | `handlers.test.ts`, `directory-contract.ts` | creates, lists since a version and lifts a device revocation; creates and lifts device revocations idempotently, reads since a version, per store, with the 30-day window |
| Lift is idempotent | `directory-contract.ts` | creates and lifts device revocations idempotently, ... |
| Limit | `directory-contract.ts` | limits active revocations and pages 250 entries as 200 with hasMore then 50 |
| Body validation | `validators.test.ts` | parseDeviceRevocation: accepts the closed body; refuses generation 0, node type server, reason of 121 characters, extra member |
| Incremental read | `directory-contract.ts` | creates and lifts device revocations idempotently, reads since a version, ... |
| Paging | `directory-contract.ts` | limits active revocations and pages 250 entries as 200 with hasMore then 50 |
| Other store's entries | `directory-contract.ts` | ... per store ... |
| Lifted entry old enough | `directory-contract.ts` | ... with the 30-day window |
| Cross-tenant read | `directory-contract.ts` | is isolated by tenant |

### operator-directory-api (20)

| Scenario | File | Test |
|---|---|---|
| Device token on an administrator route | `handlers.test.ts` | answers 401 without a token and with a device token on an administrator route |
| User without the role | `handlers.test.ts` | answers 403 for a user token without the administrator role |
| Tenant isolation | `handlers.test.ts`, `directory-contract.ts`, `tables.isolation.test.ts` | takes the tenant from the token only: another tenant sees nothing; is isolated by tenant; a transaction of tenant B reads 0 rows of tenant A from each operator table |
| Successful create | `handlers.test.ts`, `directory-contract.ts` | creates with 201, reads with an ETag and never returns a PIN or verifier; creates an operator with version 1 and moves the snapshot version and the audit |
| Unknown role | `handlers.test.ts`, `directory-contract.ts` | maps directory errors: 422 ROLE_UNKNOWN, 400 PIN_REJECTED, 404; refuses an unknown role, a bad PIN, ... and writes nothing |
| Extra member | `validators.test.ts` | trims the name and accepts the closed body; accepts a subset and refuses an empty patch or other members |
| Operator limit | `directory-contract.ts` | enforces the operator limit |
| Atomic write | `pg-directory.db.test.ts` | rolls back the operator, its stores and the version when the audit insert fails |
| Paging | `directory-contract.ts`, `handlers.test.ts` | pages 120 operators as 50, 50 and 20 without repeats or gaps; lists with paging |
| Concurrent update | `pg-directory.db.test.ts` | two parallel patches with the same If-Match: exactly one wins |
| Missing precondition | `handlers.test.ts`, `validators.test.ts` | requires If-Match on patch: 428, then 412 on mismatch, then 200; requires If-Match: 428 without it, 412 when malformed |
| New salt on every derivation | `verifier.test.ts`, `pg-directory.db.test.ts` | uses a new random salt each time; stores verifiers in the scrypt format with a new salt each time, and never in an answer |
| Supervisor PIN equal to the login PIN | `directory-contract.ts`, `pg-directory.db.test.ts` | resets a PIN: ... a distinct supervisor PIN ...; a supervisor PIN equal to the stored login PIN is refused by deriving with the stored salt |
| Idempotent deactivation | `directory-contract.ts`, `handlers.test.ts` | deactivation and reactivation are idempotent and move the snapshot version once; resets a PIN with 204 and deactivates then reactivates |
| Limit names and values | `validators.test.ts` | accepts decimal string limits from the closed set; answers LIMIT_NAME_UNKNOWN for another name and VALIDATION_FAILED for a number value |
| Role id pattern | `validators.test.ts` | accepts role id (3 cases); refuses role id (5 cases) |
| Settings range | `validators.test.ts` | accepts 1, 72, 720; refuses 0, 721, 1.5, '72', null |
| Default settings | `directory-contract.ts` | puts roles with the role limit and settings with a default that creates no row on read |
| Audit is append-only | `tables.isolation.test.ts` | refuses an audit row update and removal by trigger and leaves it unchanged |
| No secret in logs | `handlers.test.ts` | writes no PIN, verifier, name or token to the log |

### operator-pin-verifier (7)

| Scenario | File | Test |
|---|---|---|
| Vector 1 | `verifier.test.ts` | vector 1 has 89 characters and equals the contract value |
| Vector 2 | `verifier.test.ts` | vector 2 through the low-level function |
| Default maxmem would fail | `verifier.test.ts` | proves that the default maxmem would fail |
| Invalid strings | `verifier.test.ts` | refuses %s (4 invalid strings); refuses parameters outside the limits |
| Match and mismatch | `verifier.test.ts` | matches and mismatches; refuses an invalid verifier string |
| Table of PINs | `verifier.test.ts` | `checkPinRules` (the 9-row table, line 76) |
| File content | `verifier.test.ts` | is version 1 with 2 vectors and 4 invalid strings, recomputes to the stored values ...; is the only member of its folder |

### operator-snapshot-api (14)

| Scenario | File | Test |
|---|---|---|
| Store mismatch | `handlers.test.ts` | answers 403 STORE_MISMATCH when the token store differs from the path |
| Revoked device | `handlers.test.ts` | answers 401 for a revoked generation and 200 for the next one |
| User token | `handlers.test.ts` | answers 401 for a user token on a device route |
| Scope by store | `directory-contract.ts` | builds the snapshot source by store scope, roles used only and revocations of the last 30 days |
| Expiry arithmetic | `snapshot.test.ts` | computes issuedAt and expiresAt as now plus the tenant lifetime in hours |
| Deactivated operator | `snapshot.test.ts`, `directory-contract.ts` | marks every returned operator active and keeps the revoked ids and the roles; deactivation and reactivation are idempotent ... |
| Shape equals E4 | `handlers.test.ts` | answers the E4 shape with no-store, then 304 for the same ETag |
| Roles used only | `directory-contract.ts` | builds the snapshot source by store scope, roles used only ... |
| Role definition shape | `snapshot.test.ts`, `handlers.test.ts` | is accepted by the terminal store and its role definitions read back equal (A-4); the E4 shape test (roleDefinitions) |
| Definitions accepted by the store | `snapshot.test.ts` | is accepted by the terminal store and its role definitions read back equal (A-4) |
| 304 | `handlers.test.ts`, `snapshot.test.ts` | answers the E4 shape ... then 304 for the same ETag; is the quoted version and store id |
| Version moves after a PIN reset | `handlers.test.ts` | answers 200 with a higher version after a PIN reset, and only that operator verifier differs (added 2026-12-21: before it only the directory-level version was tested) |
| Guard with a lowered limit | `snapshot.test.ts`, `handlers.test.ts` | refuses a body above the guard with SnapshotTooLargeError; answers 413 SNAPSHOT_TOO_LARGE above the guard |
| Log scan | `handlers.test.ts` | writes no PIN, verifier, name or token to the log (now also reads another store, 2026-12-21) |

### Tests added by 5.2

- `handlers.test.ts`: "answers 200 with a higher version after a PIN reset, and only that operator verifier differs"; the log-hygiene test also reads the snapshot of a store the token does not belong to. 17 tests of the file pass.

## 3. Mutation spot check (task 5.3)

Three rules of the highest risk: the store scope of the snapshot, the refusal of a revoked device generation, the 30-day window of revocations. Each was changed by hand in the in-memory directory or the handler, `src/operators` was run, the file was restored from a copy and the md5 of the three files compared (identical). The PostgreSQL adapter is covered by the same `directory-contract` suite in the database tests (step 6).

| Mutation | File | Failing tests |
|---|---|---|
| Every active operator in every store (`storeIds` scope removed) | `in-memory-directory.ts` | directory contract builds the snapshot source by store scope, roles used only and revocations of the last 30 days |
| Revoked generation no longer refused | `handlers.ts` | authentication answers 401 for a revoked generation and 200 for the next one |
| Window of 300 days instead of 30 | `rules.ts` | the snapshot-source test above and creates and lifts device revocations ... with the 30-day window |

## 4. Baseline, test runs and state (tasks 6.1 to 6.4)

Docker project `pos-pos-sync-deploy` (mine), database after `db:reset` and one `db:migrate`: `pos_sync` with 12 changesets applied (0001 to 0004, 0200 to 0205, 0300, 0301), every table of this change at 0 rows, `pos_gateway` 4 changesets, `pos_branch` 0; roles `pos_branch_app`, `pos_gateway_app`, `pos_migrator`, `pos_sync_app`.

| Run | Passed | Failed | Skipped |
|---|---|---|---|
| `services/sync` unit (29 suites, 13 s) | 301 | 0 | 0 |
| `packages/cloud-kit` unit | 71 | 0 | 1 (known) |
| `services/sync` db, `--runInBand` through the slot (6 suites, 39 s) | 42 | 0 | 0 |
| root `db` project, through the slot (9 suites, 131 s) | 52 | 0 | 0 |
| `typecheck`, `lint` (0 errors, 1 old warning), `check:service-changelogs`, `check:secrets` | pass | | |

Task 6.3 asks for `npm run verify`. It runs `verify:fast` first, which stops at `check:vendor`: the K2 contracts of the sibling `CC_SUIT_ADMIN` are not present in the worktree layout nor in the main checkout (branch `qa`). The remaining checks and root unit tests were run one by one on 2026-12-21; their failures are listed in section 1 and in the step 7 report of `pos-sync-service-aws-deploy`; none belongs to this change. Docker image and terminal build steps of `verify` were not run.

State after the runs: `sync_terminal` and `sync_item` held 1 fixture row each (tenant `a0000000-0000-4000-8000-000000000001`, dated 2026-12-04), left by a database test of the root project because `sync_item` is immutable for the app role. They were removed with `TRUNCATE` (the same statement the `sync-store-pg` tests use); every other count equals the baseline. After that the snapshot equals the baseline.

## 5. Destruction (task 6.5)

`npm run db:destroy`: container, volume `pos-pos-sync-deploy_db-data` and network removed; `docker ps -a` and `docker volume ls` list 0 items of the project.

## 6. Status

Step 6 done on 2026-12-21 with the limits above: `verify` as a whole was not run to green for reasons outside this change.

## 7. Documentation and findings (tasks 9.1 to 9.5)

- 9.1: section "Operator directory" in `services/sync/README.md` (routes, verifier format, snapshot, revocation list, limits). The service has no `CLAUDE.md`, so no lines were added there.
- 9.2: `services/sync/docs/operator-directory.md` documents the 7 tables, the 15 routes and the unconfirmed defaults (72 hours, PIN rules, scrypt cost, store scope, names, source of revocations) with their question ids OQ-P05-1 to OQ-P05-6.
- 9.3: P06 must vendor `services/sync/contracts/operator-verifier/vectors.json` (version 1, 2 vectors, 4 invalid strings) as a frozen input. The K2 fixtures were read from `vendor/k2/` (amendment A-20); the folder is populated and holds no `PENDING` marker, and the golden tokens are used by the tests of `cloud-kit`.
- 9.4: the build found no difference with `design.md` (routes, numbers, names, codes, headers all match; checked by the curl run of step 7). Two names in the text of `tasks.md` differ from the code and are not in `design.md`: the pure rules live in `rules.ts` and `in-memory-directory.ts` (not `directory.ts`), and the revocation list logic lives in the directory and in `pg-directory.ts` (no `revocations.ts`). No artifact was changed.
- 9.5: the inputs no frozen contract provides: F-1 (P12 dependency): `cloud-kit` and the handler wiring were present on the lane branch, nothing was moved; F-3 (source of device revocations): the administrator routes 12 and 13, a K3 consumer stays a follow-up (OQ-P05-6); F-4 (verifier contract with P06): `vectors.json` plus the format of `design.md` D4.

## 8. Not done (tasks 0.2, 10.1, 10.2)

- 0.2 and 10.2 ask for `npm run verify:fast` green. It is not green in this worktree for causes outside this change (sibling repositories, stale E3 tests, the terminal tests); see section 1 here and section 4 of the step 7 report of `pos-sync-service-aws-deploy`.
- 10.1 compares the written paths with the owned paths of lane L5 against a wave base. This worktree also holds the changes of `pos-sync-service-aws-deploy`, so the check would report paths that are not P05's; it was not run. Paths written for P05 in this session: `services/sync/package.json` and `tsconfig.build.json` (task 4.6), `services/sync/README.md`, `services/sync/docs/`, `services/sync/src/operators/handlers.test.ts`, `tests/services/serverless.test.ts` (task 5.1, outside the owned paths, as the task allows for outdated stub tests).
