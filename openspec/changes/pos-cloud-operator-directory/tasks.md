# Tasks: POS cloud operator directory (P05)

Requirements live in `specs/*/spec.md`, rationale in `design.md`. TDD throughout: failing test, then code, then refactor. One small step at a time.
Target repo `../CC_SUIT_POS`, agent `cc-pos-agent`, lane L5 (order P12, P05, P13, P16), wave 2, after P12 `pos-sync-ingest-service` is merged into the lane branch (`cloud-kit`, `services/sync` wiring).
Reports go to `openspec/changes/pos-cloud-operator-directory/reports/` of the specs workspace.
Docker: database tests use the POS container, database `pos_sync`, through `scripts/with-docker-slot.sh`; Jest `--maxWorkers=2`, database tests `--runInBand`. Tests that run `git` drop every `GIT_*` variable. Ports bind to `127.0.0.1`; check `lsof -i :3300` before starting the dev server.
Run `node scripts/check-lane-ownership.mjs L5 --base <wave base>` before the last commit.

## 0. Setup: Create Feature Branch (MANDATORY - FIRST STEP)

- [x] 0.1 Use the branch of lane L5 that the factory worktree provides (P12 is merged there); outside the factory create `feature/pos-cloud-operator-directory` from the P12 branch. Do not create a second branch Build note 2026-12-12: lane branch `factory/027-L5`, no second branch.
- [ ] 0.2 Verify branch and clean status; run `npm run verify:fast` and confirm green before any change Not done 2026-12-21: `verify:fast` is not green for causes outside this change (section 8 of the report).
- [x] 0.3 Confirm `vendor/k2/` is populated (no `PENDING`; amendment A-20) and `packages/cloud-kit` exports the router, `withTenant`, the K2 verifier (user and device modes) and `signTestToken`; if a name differs, record it and adapt the tasks, never edit `cloud-kit` outside this change's owned paths (it is P12's)

## 1. PIN verifier (pure code, no database)

- [x] 1.1 Write failing tests: `deriveVerifier` vectors 1 and 2, the default-maxmem failure, 89 characters, `parseVerifier` on 4 invalid strings and 3 parameter limits, `verifyPin` match and mismatch
- [x] 1.2 Implement `services/sync/src/operators/verifier.ts` with `node:crypto`; make 1.1 pass
- [x] 1.3 Write failing tests for `checkPinRules` (the 9-row table) and implement it
- [x] 1.4 Write `services/sync/contracts/operator-verifier/vectors.json` and its contract test (version 1, 2 vectors, 4 invalid strings, recomputation equals stored)
- [x] 1.5 Lint test: no `===` or `==` between hash buffers or strings in `verifier.ts`
- [x] 1.6 Refactor: one place for the base64url helpers

## 2. Tables (failing DB test, changeset, harness registration for each)

- [x] 2.1 Write failing DB tests for `pos_operator` and `pos_operator_store`: columns and checks, unique `(tenant_id, operator_id)`, RLS forced, app role cannot read another tenant; add `operators/0200-pos-operator.sql` from `tenant-table.sql` with rollback; register both tables in the isolation harness of `services/sync`
- [x] 2.2 Same three-part task for `pos_role` (`0201`) and `pos_directory_state` (`0202`, one row per tenant created on first write by `INSERT ... ON CONFLICT DO NOTHING`)
- [x] 2.3 Same for `pos_operator_revocation` (`0203`) and `pos_device_revocation` (`0204`, index on `(tenant_id, store_id, version)`)
- [x] 2.4 Same for `pos_directory_audit` (`0205`) plus the trigger that refuses UPDATE and DELETE; test as the app role
- [x] 2.5 `npm run check:service-changelogs` passes (numbers inside 0200 to 0299, rollbacks present, ids equal file names); `npm run db:reset` then `db:migrate` twice is idempotent Build note: `check:service-changelogs` is ok; the `db:reset` and double `db:migrate` run is pending (the POS slot project collided on port 55435). Build note 2026-12-21: `db:reset` applied 12 sync changesets (0001 to 0004, 0200 to 0205, 0300, 0301) and 4 of the gateway; two `db:migrate` runs applied 0 and listed 12 and 4 as previously run (worktree `pos-sync-deploy`, project `pos-pos-sync-deploy`).
- [x] 2.6 Harness audit test: all 7 tables of this change appear as isolated and the leaky canary is still caught Build note 2026-12-21: `services/sync/src/operators/tables.isolation.test.ts` "passes the coverage audit and every probe: 7 of 7 operator tables"; the canary is `tests/isolation/pos-harness.isolation.test.ts` "detects the deliberately leaky canary"; both passed in the runs of 2026-12-21.

## 3. Directory logic (ports and in-memory fake first)

- [x] 3.1 Write failing tests for `OperatorDirectory` against an in-memory fake: create, list paging (120 operators, pages 50, 50, 20), patch with versions, reset PIN, deactivate and reactivate idempotence, version increments, limits (lowered), role checks
- [x] 3.2 Implement `src/operators/directory.ts` (pure rules) and the in-memory fake; make 3.1 pass
- [x] 3.3 Write failing DB tests for the PostgreSQL adapter with the same cases plus atomic rollback (fault after the first insert), concurrent `If-Match` (two parallel patches, one wins), and audit rows; implement `src/operators/pg-directory.ts` using `withTenant`; parameterised queries only Build note: DB tests pass in `pg-directory.db.test.ts` (22 DB tests with the isolation suite).
- [x] 3.4 Write failing tests for the snapshot builder (scope by store, expiry arithmetic 72 h, revoked within 30 days, roles used only, 5,000-operator size estimate below 4 MiB) and implement `src/operators/snapshot.ts`
- [x] 3.5 Type-level test: the snapshot (plus `receivedAt`, with `roleDefinitions`) is accepted by `createInMemoryStore().repositories.operator.replaceSnapshot` and `getRoleDefinitions()` returns the same definitions (amendment A-4)
- [x] 3.6 Write failing tests for the revocation list (create, lift idempotent, since, paging 250 entries, 30-day window, limit) and implement `src/operators/revocations.ts`

## 4. HTTP handlers and wiring

- [x] 4.1 Write failing handler tests (neutral request in, response out) for authentication: no token, expired, device token on an administrator route, user token on a device route, role missing, store mismatch, revoked generation
- [x] 4.2 Implement `src/operators/handlers.ts` (administrator and device handlers), using the verifier of `cloud-kit`; the tenant comes from the token only
- [x] 4.3 Write failing tests for body validation (closed bodies, ranges, 428 and 412, 304, 413 guard, role id pattern, every one of the 15 catalogue permissions accepted by the permission pattern (`return.retired-product` has a hyphen) and a malformed one refused, the closed set of 5 limit names with `LIMIT_NAME_UNKNOWN`, decimal-string limit values) and implement the validators Reopened 2026-12-22 (design OQ-P05-5, spec scenario "Every permission of the catalogue"): the first pattern refused the hyphen. Done 2026-12-22: `validators.ts` pattern `^[a-z][a-z0-9_.-]{1,63}$`; tests "accepts every permission of the catalogue, hyphen included" (red first) and five refused names in `validators.test.ts`; 108 tests of `src/operators` green.
- [x] 4.4 Add the 15 `httpApi` events to `services/sync/serverless.yml` and a test that counts them (13 administrator, 2 device) and checks CORS `exposedResponseHeaders` contains `ETag` Build note: the 15 events sit on the `api` function; `allowedMethods` gained PATCH, `etag` is exposed, `if-match` and `if-none-match` are allowed.
- [x] 4.5 Log hygiene test: capture logs during a create, a PIN reset, a snapshot read and an error; 0 occurrences of the PINs, `scrypt$`, the display name and the token Build note: covered by the log hygiene test in `handlers.test.ts` (PINs, verifier prefixes, name and token absent from the log).
- [x] 4.6 `serverless package` runs without credentials and the package patterns allow only `dist/src/**` (test reads the zip listing) Build note 2026-12-12: NOT done. `tsc -p tsconfig.build.json` fails with TS6059 (rootDir vs packages/cloud-kit) on the lane HEAD before this change too, so `tests/services/serverless-package.test.ts` fails for `sync`; to be fixed at the lane gate. Build note 2026-12-21: fixed by making `build` of `services/sync` run `scripts/bundle.mjs` (the esbuild bundle of design D8) and removing the unused `tsconfig.build.json`; `tests/services/serverless-package.test.ts` passes for `sync`. It still fails for `gateway` (same TS6059, not in the owned paths).
- [x] 4.7 Refactor: remove duplicated error mapping between handlers Build note: one `mapDirectoryErrors` wrapper in `handlers.ts`.

## 5. Review and Update Existing Unit Tests (MANDATORY)

- [x] 5.1 Run the unit tests of every workspace this change touches and of the E3 skeleton tests (`workspaces`, `scripts`, `stubs`, `paths`, `ownership`); update only the stub tests that this change legitimately outdates (a stub that became real), never a frozen contract test Build note 2026-12-21: results and the five failures outside this change in section 1 of `reports/2026-12-21-step-6-unit-test-and-db-verification.md`; `tests/services/serverless.test.ts` updated for `sync` only.
- [x] 5.2 Map every scenario of `specs/*/spec.md` of this change to a test (table in the report: scenario, test file, test name); add the missing tests before the code is considered done Build note 2026-12-21: 50 of 50 scenarios in section 2 of the report; one test added.
- [x] 5.3 Mutation spot check by hand for the three rules with the highest risk named in `design.md` (change the rule, see a test fail, restore) Build note 2026-12-21: 3 of 3 caught, files restored (section 3 of the report).

## 6. Run Unit Tests and Verify Database State (MANDATORY - AGENT MUST EXECUTE)

- [x] 6.1 Prepare: `npm run db:up` through `scripts/with-docker-slot.sh` (project `COMPOSE_PROJECT_NAME=027-cc-suit-pos`); capture the baseline of the databases this change touches (user table count, row counts of its tables, role list)
- [x] 6.2 Run targeted tests (`npm run test:unit --workspace <workspace>` with `--maxWorkers=2`, database tests with `--runInBand`); record passed, failed, skipped (0 skipped expected)
- [x] 6.3 Run the broader suite `npm run verify` (Docker steps through the slot script); record totals and runtime Build note 2026-12-21: `verify` stops at the known `check:vendor` failure; see section 4 of the report.
- [x] 6.4 Verify the post-test database state equals the baseline (test data is removed by the tests; no leftover rows); restore if not
- [x] 6.5 `npm run db:destroy`; confirm `docker ps` and `docker volume ls` list nothing of the project Build note 2026-12-21: done, project `pos-pos-sync-deploy`.
- [x] 6.6 Create `openspec/changes/pos-cloud-operator-directory/reports/YYYY-MM-DD-step-6-unit-test-and-db-verification.md` with the template of `docs/openspec-tasks-mandatory-steps.md`
- [x] 6.7 Mark this step complete only after the tests pass and the report exists

## 7. Manual Endpoint Testing with curl (MANDATORY - AGENT MUST EXECUTE)

- [x] 7.1 Start the service from the built output on its dev port (check `lsof -i :<port>` first); use tokens made by the test issuer helper, never a real credential, and keep them out of the report
- [x] 7.2 `curl` every GET route of this change (200 path, 401 without a token, 403 with a token of another store or tenant, 404 where the design says so) and verify status and body shape
- [x] 7.3 `curl` every POST, PUT, PATCH route (success, 422 or 400 validation, 409 where the design says so); after each write restore the database state (delete the rows through the test cleanup script or the rollback of the fixture) and verify the row counts equal the baseline
- [x] 7.4 Check response headers named in the specs (`X-Sync-*`, `Cache-Control`, `Retry-After` where applicable) and that no body or token appears in the service log
- [x] 7.5 Document every command and response (with tokens replaced by `<token>`) in `reports/YYYY-MM-DD-step-7-curl.md`

## 8. E2E Testing with Playwright (N/A with reason, AGENT MUST DOCUMENT)

- [x] 8.1 Record N/A in the report: this change has no UI or screen. Playwright runs in wave 6 only Done 2026-12-21: recorded in the curl report (no UI).

## 9. Update Technical Documentation (MANDATORY)

- [x] 9.1 Add `services/sync/README.md` section "Operator directory" (routes, verifier format, snapshot, revocation list, limits) and the two lines to `CLAUDE.md` of the service if it exists (L5 owns `services/sync/**`)
- [x] 9.2 Document the 7 tables and the 15 routes in `services/sync/docs/` (owned) and state the UNCONFIRMED defaults (72 h, PIN rules, scrypt cost) with their open question ids
- [x] 9.3 State in the report that P06 must vendor `services/sync/contracts/operator-verifier/vectors.json` and that the K2 fixtures were read from `vendor/k2/` (amendment A-20; if the folder still holds only `PENDING` at build time, stop and report to the orchestrator, do not create it)
- [x] 9.4 If the build finds a difference with `design.md` (a route, a number, a name), update the OpenSpec artifacts first (AGENTS.md section 7), name the change in the report and continue only after the orchestrator confirms the edit touches no frozen contract
- [x] 9.5 In the report list every input this change needed that no frozen contract provides (the list in `design.md` "Needed but not in a frozen input": F-1, F-3, F-4) and what was done about each

## 10. Lane gate

- [ ] 10.1 `node scripts/check-lane-ownership.mjs L5 --base <wave base>` exits 0 (only the owned paths of `proposal.md` were written; no `vendor/**`, no lockfile) Not done 2026-12-21: see section 8 of the report.
- [ ] 10.2 `npm run verify:fast` green; `git status` shows no secret, certificate, key or token file Not done 2026-12-21: see section 8 of the report.

